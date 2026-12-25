import AppKit
import Combine
import Foundation
import ServiceManagement
import SwiftUI

/// Central observable state coordinator bridging WeatherService, OverlayWindowController, Audio, and MenuBar UI.
@MainActor
public final class SkyDeskState: ObservableObject {
    @Published public var settings: AppSettings {
        didSet {
            saveSettings()
            syncEngines()
        }
    }

    @Published public var primaryCity: City
    @Published public var companionCity: City?
    @Published public var primarySnapshot: WeatherSnapshot?
    @Published public var companionSnapshot: WeatherSnapshot?
    @Published public var isLoadingWeather: Bool = false
    @Published public var lastErrorMessage: String?
    @Published public var customCities: [City] = []
    @Published public var selectedPanelTab: Int = 0
    @Published public var citySearchQuery: String = ""
    @Published public var remoteSearchResults: [City] = []
    @Published public var isSearchingRemote: Bool = false
    @Published public var editingCompanionCity: Bool = false
    @Published public var launchAtLogin: Bool = false

    public let overlayController = OverlayWindowController()
    public let soundEngine = AmbientSoundEngine()
    private let weatherProvider: WeatherProvider = OpenMeteoWeatherProvider()
    private let locationManager = LocationManager()
    private let remoteSearcher = RemoteCitySearcher()

    private var refreshTimer: Timer?
    private let settingsKey = "SkyDesk.AppSettings.v1"
    private let customCitiesKey = "SkyDesk.CustomCities.v1"

    public init() {
        let loadedSettings: AppSettings
        if let data = UserDefaults.standard.data(forKey: settingsKey),
           let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            loadedSettings = decoded
        } else {
            loadedSettings = AppSettings()
        }

        let loadedCustom: [City]
        if let data = UserDefaults.standard.data(forKey: customCitiesKey),
           let decoded = try? JSONDecoder().decode([City].self, from: data) {
            loadedCustom = decoded
        } else {
            loadedCustom = []
        }

        self.customCities = loadedCustom
        self.settings = loadedSettings
        self.primaryCity = Self.resolveCity(id: loadedSettings.selectedCityId, custom: loadedCustom)
        if let compId = loadedSettings.companionCityId {
            self.companionCity = Self.resolveCity(id: compId, custom: loadedCustom)
        } else {
            self.companionCity = nil
        }

        syncEngines()
        startAutoRefresh()
        refreshLaunchAtLoginStatus()

        // Sleep/wake observer: refresh weather automatically after Mac wakes from sleep
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didWakeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                await self?.refreshAllWeather()
            }
        }

        Task {
            await refreshAllWeather()
        }
    }

    public var activeCity: City {
        if settings.viewingCompanionCity, let comp = companionCity {
            return comp
        }
        return primaryCity
    }

    public var activeSnapshot: WeatherSnapshot? {
        if settings.viewingCompanionCity, companionCity != nil {
            return companionSnapshot
        }
        return primarySnapshot
    }

    public var effectiveWeather: WeatherKind {
        switch settings.sourceMode {
        case .live:
            return activeSnapshot?.kind ?? .partlyCloudy
        case .sandbox:
            return settings.sandboxWeather
        }
    }

    public var menuBarTitle: String {
        guard settings.isEnabled else { return "已暂停" }
        if settings.sourceMode == .sandbox {
            return String(settings.sandboxWeather.titleCN.prefix(2))
        }
        if let snap = activeSnapshot {
            return "\(activeCity.shortName) \(snap.formattedTemp)"
        }
        return activeCity.shortName
    }

    public var menuBarSymbol: String {
        guard settings.isEnabled else { return "sparkles.slash" }
        return effectiveWeather.sfSymbol
    }

    public func toggleEnabled() {
        settings.isEnabled.toggle()
    }

    public func refreshLaunchAtLoginStatus() {
        let status = SMAppService.mainApp.status
        launchAtLogin = (status == .enabled)
    }

    public func setLaunchAtLogin(_ enabled: Bool) {
        do {
            if enabled {
                if SMAppService.mainApp.status != .enabled {
                    try SMAppService.mainApp.register()
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                }
            }
            lastErrorMessage = nil
        } catch {
            lastErrorMessage = "开机自启设置失败（请将 SkyDesk.app 移至「应用程序」文件夹后重试）"
        }
        refreshLaunchAtLoginStatus()
    }

    public func selectPrimaryCity(_ city: City) {
        rememberCityIfCustom(city)
        primaryCity = city
        settings.selectedCityId = city.id
        settings.viewingCompanionCity = false
        settings.sourceMode = .live
        Task { await refreshPrimaryWeather() }
    }

    public func selectCompanionCity(_ city: City) {
        rememberCityIfCustom(city)
        companionCity = city
        settings.companionCityId = city.id
        settings.viewingCompanionCity = true
        settings.sourceMode = .live
        Task { await refreshCompanionWeather() }
    }

    public func switchViewingCity(companion: Bool) {
        guard !companion || companionCity != nil else { return }
        settings.viewingCompanionCity = companion
        settings.sourceMode = .live
        if companion && companionSnapshot == nil {
            Task { await refreshCompanionWeather() }
        }
    }

    public func locateCurrentCity() {
        isLoadingWeather = true
        lastErrorMessage = nil
        locationManager.requestCurrentCity { [weak self] result in
            Task { @MainActor in
                guard let self = self else { return }
                switch result {
                case .success(let city):
                    self.selectPrimaryCity(city)
                case .failure(let error):
                    self.isLoadingWeather = false
                    self.lastErrorMessage = error.localizedDescription
                }
            }
        }
    }

    public func performRemoteCitySearch() {
        let q = citySearchQuery.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 2 else { return }
        isSearchingRemote = true
        Task {
            let results = await remoteSearcher.search(query: q)
            remoteSearchResults = results
            isSearchingRemote = false
        }
    }

    public func refreshAllWeather() async {
        await refreshPrimaryWeather()
        if companionCity != nil {
            await refreshCompanionWeather()
        }
    }

    public func refreshPrimaryWeather() async {
        isLoadingWeather = true
        lastErrorMessage = nil
        do {
            let snap = try await weatherProvider.fetchWeather(for: primaryCity)
            primarySnapshot = snap
            isLoadingWeather = false
            syncEngines()
        } catch {
            isLoadingWeather = false
            lastErrorMessage = error.localizedDescription
        }
    }

    public func refreshCompanionWeather() async {
        guard let comp = companionCity else { return }
        do {
            let snap = try await weatherProvider.fetchWeather(for: comp)
            companionSnapshot = snap
            syncEngines()
        } catch {
            // Keep prior cached snapshot quietly
        }
    }

    public func triggerSnowPlow() {
        if effectiveWeather != .snow {
            settings.sourceMode = .sandbox
            settings.sandboxWeather = .snow
        }
        overlayController.triggerSnowPlow()
    }

    public func triggerSnowman() {
        if effectiveWeather != .snow {
            settings.sourceMode = .sandbox
            settings.sandboxWeather = .snow
        }
        overlayController.triggerSnowman()
    }

    public func triggerSnowballVolley() {
        if effectiveWeather != .snow {
            settings.sourceMode = .sandbox
            settings.sandboxWeather = .snow
        }
        overlayController.triggerSnowballVolley()
    }

    public func triggerWishMeteorShower() {
        if effectiveWeather != .clearNight {
            settings.sourceMode = .sandbox
            settings.sandboxWeather = .clearNight
        }
        overlayController.triggerWishMeteorShower()
    }

    public func triggerGust() {
        overlayController.triggerGustOfWind()
    }

    public func triggerRainbow() {
        overlayController.triggerRainbow()
    }

    public func triggerSleigh() {
        if effectiveWeather != .snow {
            settings.sourceMode = .sandbox
            settings.sandboxWeather = .snow
        }
        overlayController.triggerSleigh()
    }

    public func clearSnow() {
        overlayController.clearSnow()
    }

    private func syncEngines() {
        overlayController.configure(
            weather: effectiveWeather,
            snapshot: activeSnapshot,
            settings: settings
        )
        soundEngine.update(
            enabled: settings.isEnabled && settings.soundEnabled,
            weather: effectiveWeather,
            volume: settings.soundVolume
        )
    }

    private func startAutoRefresh() {
        refreshTimer?.invalidate()
        refreshTimer = Timer.scheduledTimer(withTimeInterval: 1800, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.refreshAllWeather()
            }
        }
    }

    private func saveSettings() {
        if let data = try? JSONEncoder().encode(settings) {
            UserDefaults.standard.set(data, forKey: settingsKey)
        }
    }

    private func rememberCityIfCustom(_ city: City) {
        guard !CityCatalog.all.contains(where: { $0.id == city.id }) else { return }
        if let idx = customCities.firstIndex(where: { $0.id == city.id }) {
            customCities[idx] = city
        } else {
            customCities.insert(city, at: 0)
            if customCities.count > 12 { customCities.removeLast() }
        }
        if let data = try? JSONEncoder().encode(customCities) {
            UserDefaults.standard.set(data, forKey: customCitiesKey)
        }
    }

    private static func resolveCity(id: String, custom: [City]) -> City {
        if let c = custom.first(where: { $0.id == id }) { return c }
        return CityCatalog.city(byId: id)
    }
}
