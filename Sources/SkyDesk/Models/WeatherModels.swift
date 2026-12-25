import Foundation

public struct City: Identifiable, Codable, Equatable, Hashable {
    public let id: String
    public let nameCN: String
    public let nameEN: String
    public let region: String
    public let latitude: Double
    public let longitude: Double
    public let timeZoneIdentifier: String

    public init(
        id: String,
        nameCN: String,
        nameEN: String,
        region: String,
        latitude: Double,
        longitude: Double,
        timeZoneIdentifier: String
    ) {
        self.id = id
        self.nameCN = nameCN
        self.nameEN = nameEN
        self.region = region
        self.latitude = latitude
        self.longitude = longitude
        self.timeZoneIdentifier = timeZoneIdentifier
    }

    public var displayName: String {
        nameCN == nameEN ? nameCN : "\(nameCN) · \(nameEN)"
    }

    public var shortName: String {
        nameCN
    }

    public var timeZone: TimeZone {
        TimeZone(identifier: timeZoneIdentifier) ?? .current
    }
}

public enum WeatherKind: String, CaseIterable, Codable, Identifiable {
    case sunny
    case partlyCloudy
    case cloudy
    case rain
    case storm
    case snow
    case windLeaves
    case fog
    case clearNight

    public var id: String { rawValue }

    public var titleCN: String {
        switch self {
        case .sunny: return "晴朗阳光"
        case .partlyCloudy: return "多云微风"
        case .cloudy: return "阴云漫步"
        case .rain: return "细雨微澜"
        case .storm: return "雷阵雨"
        case .snow: return "飘雪积霜"
        case .windLeaves: return "风起落叶"
        case .fog: return "轻雾朦胧"
        case .clearNight: return "星月晴夜"
        }
    }

    public var sfSymbol: String {
        switch self {
        case .sunny: return "sun.max.fill"
        case .partlyCloudy: return "cloud.sun.fill"
        case .cloudy: return "cloud.fill"
        case .rain: return "cloud.rain.fill"
        case .storm: return "cloud.bolt.rain.fill"
        case .snow: return "snowflake"
        case .windLeaves: return "wind"
        case .fog: return "cloud.fog.fill"
        case .clearNight: return "moon.stars.fill"
        }
    }

    public var shortHint: String {
        switch self {
        case .sunny: return "阳光正好，适合抬头看看窗外"
        case .partlyCloudy: return "云影轻飘，体感舒适"
        case .cloudy: return "云层偏厚，光线柔和"
        case .rain: return "窗外有雨，出门记得带伞"
        case .storm: return "雷雨天气，注意避雨关窗"
        case .snow: return "正在下雪，拖动窗口可抖落积雪"
        case .windLeaves: return "风力较大，鼠标可吹散落叶"
        case .fog: return "能见度低，滑过鼠标拨开迷雾"
        case .clearNight: return "夜空晴朗，偶有流星划过"
        }
    }
}

public enum VisualTheme: String, CaseIterable, Codable, Identifiable {
    case realistic
    case cozyToy

    public var id: String { rawValue }

    public var titleCN: String {
        switch self {
        case .realistic: return "写实光影"
        case .cozyToy: return "治愈彩蛋"
        }
    }

    public var subtitleCN: String {
        switch self {
        case .realistic: return "克制优雅的苹果质感"
        case .cozyToy: return "含铲雪车/飘落花瓣/萌趣装饰"
        }
    }
}

public enum EffectIntensity: String, CaseIterable, Codable, Identifiable {
    case subtle
    case balanced
    case vivid

    public var id: String { rawValue }

    public var titleCN: String {
        switch self {
        case .subtle: return "极简"
        case .balanced: return "标准"
        case .vivid: return "沉浸"
        }
    }

    public var particleMultiplier: Double {
        switch self {
        case .subtle: return 0.45
        case .balanced: return 1.0
        case .vivid: return 1.7
        }
    }

    public var alphaMultiplier: Double {
        switch self {
        case .subtle: return 0.65
        case .balanced: return 0.92
        case .vivid: return 1.0
        }
    }
}

public enum WeatherSourceMode: String, CaseIterable, Codable, Identifiable {
    case live
    case sandbox

    public var id: String { rawValue }

    public var titleCN: String {
        switch self {
        case .live: return "实况天气"
        case .sandbox: return "心情沙盒"
        }
    }
}

public enum SeasonalLeafStyle: String, CaseIterable, Codable, Identifiable {
    case auto
    case sakura
    case maple
    case ginkgo

    public var id: String { rawValue }

    public var titleCN: String {
        switch self {
        case .auto: return "随季节"
        case .sakura: return "樱花"
        case .maple: return "红枫"
        case .ginkgo: return "银杏"
        }
    }

    public func resolved(for date: Date = Date()) -> SeasonalLeafStyle {
        guard self == .auto else { return self }
        let month = Calendar.current.component(.month, from: date)
        switch month {
        case 3...5: return .sakura
        case 9...11: return .maple
        default: return .ginkgo
        }
    }
}

public struct WeatherSnapshot: Codable, Equatable {
    public let city: City
    public let kind: WeatherKind
    public let temperatureC: Double
    public let apparentTemperatureC: Double
    public let humidityPercent: Int
    public let windSpeedKmh: Double
    public let windDirectionDeg: Double
    public let uvIndex: Double
    public let isDay: Bool
    public let wmoCode: Int
    public let precipitationNextHourMM: Double
    public let precipitationProbabilityNextHour: Int
    public let sunriseISO: String?
    public let sunsetISO: String?
    public let updatedAt: Date
    public let providerName: String

    /// True when it's not actively raining/snowing now, yet rain is forecasted in the next 60 minutes.
    public var hasUpcomingRainAlert: Bool {
        let activelyPrecipitating = (kind == .rain || kind == .storm || kind == .snow)
        return !activelyPrecipitating && (precipitationNextHourMM >= 0.2 || precipitationProbabilityNextHour >= 55)
    }

    public var formattedTemp: String {
        "\(Int(round(temperatureC)))°"
    }

    public func solarProgress(at date: Date = Date()) -> Double {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = city.timeZone
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        let hours = Double(comps.hour ?? 12) + Double(comps.minute ?? 0) / 60.0
        let sunrise = 6.2
        let sunset = 18.5
        return max(0.0, min(1.0, (hours - sunrise) / (sunset - sunrise)))
    }

    public func isGoldenHour(at date: Date = Date()) -> Bool {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = city.timeZone
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        let hours = Double(comps.hour ?? 12) + Double(comps.minute ?? 0) / 60.0
        return (hours >= 6.0 && hours <= 7.4) || (hours >= 16.8 && hours <= 18.8)
    }

    public static func moonPhaseFraction(for date: Date = Date()) -> Double {
        let ref = Date(timeIntervalSince1970: 947182440)
        let synodicMonth = 29.53058867 * 86400.0
        let elapsed = date.timeIntervalSince(ref)
        let phase = (elapsed.truncatingRemainder(dividingBy: synodicMonth)) / synodicMonth
        return phase < 0 ? phase + 1.0 : phase
    }
}

public struct AppSettings: Codable, Equatable {
    public var isEnabled: Bool = true
    public var sourceMode: WeatherSourceMode = .live
    public var sandboxWeather: WeatherKind = .snow
    public var visualTheme: VisualTheme = .cozyToy
    public var intensity: EffectIntensity = .balanced
    public var leafStyle: SeasonalLeafStyle = .auto
    public var edgeOnlyMode: Bool = false
    public var mouseInteractionEnabled: Bool = true
    public var clickEffectsEnabled: Bool = false // Keep normal clicks clean unless Option-click or explicitly enabled
    public var hideInScreenSharing: Bool = true  // Invisible in Zoom/Lark screen share & screenshots
    public var windowPhysicsEnabled: Bool = true
    public var pauseInFullscreen: Bool = true
    public var soundEnabled: Bool = false
    public var soundVolume: Double = 0.25
    public var allowLightningFlash: Bool = true
    public var selectedCityId: String = "beijing"
    public var companionCityId: String? = "tokyo"
    public var viewingCompanionCity: Bool = false

    public init() {}

    // Backward-compatible decoding when upgrading from older saved settings
    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        isEnabled = try c.decodeIfPresent(Bool.self, forKey: .isEnabled) ?? true
        sourceMode = try c.decodeIfPresent(WeatherSourceMode.self, forKey: .sourceMode) ?? .live
        sandboxWeather = try c.decodeIfPresent(WeatherKind.self, forKey: .sandboxWeather) ?? .snow
        visualTheme = try c.decodeIfPresent(VisualTheme.self, forKey: .visualTheme) ?? .cozyToy
        intensity = try c.decodeIfPresent(EffectIntensity.self, forKey: .intensity) ?? .balanced
        leafStyle = try c.decodeIfPresent(SeasonalLeafStyle.self, forKey: .leafStyle) ?? .auto
        edgeOnlyMode = try c.decodeIfPresent(Bool.self, forKey: .edgeOnlyMode) ?? false
        mouseInteractionEnabled = try c.decodeIfPresent(Bool.self, forKey: .mouseInteractionEnabled) ?? true
        clickEffectsEnabled = try c.decodeIfPresent(Bool.self, forKey: .clickEffectsEnabled) ?? false
        hideInScreenSharing = try c.decodeIfPresent(Bool.self, forKey: .hideInScreenSharing) ?? true
        windowPhysicsEnabled = try c.decodeIfPresent(Bool.self, forKey: .windowPhysicsEnabled) ?? true
        pauseInFullscreen = try c.decodeIfPresent(Bool.self, forKey: .pauseInFullscreen) ?? true
        soundEnabled = try c.decodeIfPresent(Bool.self, forKey: .soundEnabled) ?? false
        soundVolume = try c.decodeIfPresent(Double.self, forKey: .soundVolume) ?? 0.25
        allowLightningFlash = try c.decodeIfPresent(Bool.self, forKey: .allowLightningFlash) ?? true
        selectedCityId = try c.decodeIfPresent(String.self, forKey: .selectedCityId) ?? "beijing"
        companionCityId = try c.decodeIfPresent(String?.self, forKey: .companionCityId) ?? "tokyo"
        viewingCompanionCity = try c.decodeIfPresent(Bool.self, forKey: .viewingCompanionCity) ?? false
    }
}
