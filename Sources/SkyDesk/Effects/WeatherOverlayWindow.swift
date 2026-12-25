import AppKit
import Foundation

/// Transparent, click-through overlay view using a dedicated CALayerDelegate (`WeatherDrawLayer`)
/// so CoreAnimation genuinely honors 1x backing scale (4x smaller IOSurfaces on Retina displays)
/// and draws via a direct CGContext without AppKit's extra NSView backing-store copy.
public final class WeatherDrawLayer: CALayer {
    public weak var engine: WeatherSimulationEngine?

    public override func draw(in ctx: CGContext) {
        ctx.clear(bounds)
        engine?.draw(in: ctx)
    }
}

public final class WeatherOverlayView: NSView {
    public let engine: WeatherSimulationEngine
    private let drawLayer = WeatherDrawLayer()

    public init(frame frameRect: NSRect, engine: WeatherSimulationEngine) {
        self.engine = engine
        super.init(frame: frameRect)
        wantsLayer = true
        let rootLayer = CALayer()
        rootLayer.backgroundColor = NSColor.clear.cgColor
        rootLayer.isOpaque = false
        self.layer = rootLayer

        drawLayer.engine = engine
        drawLayer.frame = NSRect(origin: .zero, size: frameRect.size)
        drawLayer.isOpaque = false
        drawLayer.backgroundColor = NSColor.clear.cgColor
        drawLayer.contentsScale = 1.0
        drawLayer.actions = ["contents": NSNull(), "bounds": NSNull(), "position": NSNull()]
        rootLayer.addSublayer(drawLayer)

        engine.resize(to: frameRect)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    public override var isOpaque: Bool { false }

    public override func setFrameSize(_ newSize: NSSize) {
        super.setFrameSize(newSize)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        drawLayer.frame = NSRect(origin: .zero, size: newSize)
        CATransaction.commit()
        engine.resize(to: bounds)
    }

    public func requestRedraw() {
        drawLayer.setNeedsDisplay()
    }
}

/// Manages one full-screen, click-through, multi-Space overlay window per connected display.
/// Optimized for ultra-low CPU/battery impact and zero interference with daily work or screen sharing.
public final class OverlayWindowController {
    private final class DisplayOverlay {
        let screen: NSScreen
        let window: NSWindow
        let view: WeatherOverlayView
        let engine: WeatherSimulationEngine
        let tracker: WindowSurfaceTracker
        var pausedForFullscreen: Bool = false
        var hasClearedAfterFade: Bool = false

        init(screen: NSScreen, window: NSWindow, view: WeatherOverlayView, engine: WeatherSimulationEngine, tracker: WindowSurfaceTracker) {
            self.screen = screen
            self.window = window
            self.view = view
            self.engine = engine
            self.tracker = tracker
        }
    }

    private var overlays: [DisplayOverlay] = []
    private var frameTimer: Timer?
    private var lastFrameTime: CFTimeInterval = CACurrentMediaTime()
    private var lastWindowPollTime: CFTimeInterval = 0
    private var tickCounter: Int = 0
    private var currentWeather: WeatherKind = .snow
    private var currentSnapshot: WeatherSnapshot?
    private var currentSettings: AppSettings = AppSettings()
    private var currentFrameInterval: TimeInterval = 1.0 / 30.0
    private var isScreenAsleep: Bool = false
    private var isLowPowerMode: Bool = ProcessInfo.processInfo.isLowPowerModeEnabled

    public init() {
        rebuildWindowsForCurrentScreens()

        let nc = NotificationCenter.default
        nc.addObserver(self, selector: #selector(screensChanged), name: NSApplication.didChangeScreenParametersNotification, object: nil)
        nc.addObserver(self, selector: #selector(powerStateChanged), name: Notification.Name.NSProcessInfoPowerStateDidChange, object: nil)

        let ws = NSWorkspace.shared.notificationCenter
        ws.addObserver(self, selector: #selector(screenDidSleep), name: NSWorkspace.screensDidSleepNotification, object: nil)
        ws.addObserver(self, selector: #selector(screenDidWake), name: NSWorkspace.screensDidWakeNotification, object: nil)

        adjustAdaptiveFrameRate()
    }

    deinit {
        frameTimer?.invalidate()
        NotificationCenter.default.removeObserver(self)
        NSWorkspace.shared.notificationCenter.removeObserver(self)
    }

    @objc private func screensChanged() {
        rebuildWindowsForCurrentScreens()
        applyConfigToAllEngines()
    }

    @objc private func powerStateChanged() {
        DispatchQueue.main.async { [weak self] in
            self?.isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled
            self?.adjustAdaptiveFrameRate()
        }
    }

    @objc private func screenDidSleep() {
        isScreenAsleep = true
        frameTimer?.invalidate()
        frameTimer = nil
    }

    @objc private func screenDidWake() {
        isScreenAsleep = false
        adjustAdaptiveFrameRate()
    }

    public func configure(weather: WeatherKind, snapshot: WeatherSnapshot?, settings: AppSettings) {
        self.currentWeather = weather
        self.currentSnapshot = snapshot
        self.currentSettings = settings
        applyConfigToAllEngines()
        applySharingType()
        adjustAdaptiveFrameRate()
    }

    public func triggerSnowPlow() {
        activeMouseOverlay?.engine.triggerSnowPlow()
    }

    public func triggerSnowman() {
        activeMouseOverlay?.engine.triggerSnowman()
    }

    public func triggerSnowballVolley() {
        activeMouseOverlay?.engine.triggerSnowballVolley()
    }

    public func triggerWishMeteorShower() {
        activeMouseOverlay?.engine.triggerWishMeteorShower()
    }

    public func triggerGustOfWind() {
        overlays.forEach { $0.engine.triggerGustOfWind() }
    }

    public func triggerRainbow() {
        overlays.forEach { $0.engine.triggerRainbowMoment() }
    }

    public func triggerSleigh() {
        activeMouseOverlay?.engine.triggerSleighFlyby()
    }

    private var activeMouseOverlay: DisplayOverlay? {
        let loc = NSEvent.mouseLocation
        return overlays.first(where: { $0.screen.frame.contains(loc) }) ?? overlays.first
    }

    public func clearSnow() {
        overlays.forEach { $0.engine.clearAllSnow() }
    }

    private func rebuildWindowsForCurrentScreens() {
        overlays.forEach { $0.window.orderOut(nil) }
        overlays.removeAll()

        for screen in NSScreen.screens {
            let engine = WeatherSimulationEngine()
            let view = WeatherOverlayView(frame: NSRect(origin: .zero, size: screen.frame.size), engine: engine)
            let window = NSWindow(
                contentRect: screen.frame,
                styleMask: [.borderless],
                backing: .buffered,
                defer: false
            )
            window.setFrame(screen.frame, display: false)
            window.isOpaque = false
            window.backgroundColor = .clear
            window.hasShadow = false
            window.ignoresMouseEvents = true
            window.level = .floating
            // Exclude from Zoom / Lark / Teams screen sharing & system screenshots when enabled
            window.sharingType = currentSettings.hideInScreenSharing ? .none : .readOnly
            window.collectionBehavior = [
                .canJoinAllSpaces,
                .stationary,
                .ignoresCycle,
                .fullScreenAuxiliary
            ]
            window.contentView = view
            window.orderFrontRegardless()

            overlays.append(
                DisplayOverlay(
                    screen: screen,
                    window: window,
                    view: view,
                    engine: engine,
                    tracker: WindowSurfaceTracker()
                )
            )
        }
    }

    private func applySharingType() {
        let type: NSWindow.SharingType = currentSettings.hideInScreenSharing ? .none : .readOnly
        for item in overlays {
            item.window.sharingType = type
        }
    }

    private func applyConfigToAllEngines() {
        for item in overlays {
            item.engine.configure(weather: currentWeather, snapshot: currentSnapshot, settings: currentSettings)
        }
    }

    private func adjustAdaptiveFrameRate() {
        guard !isScreenAsleep else { return }

        // Smart FPS budget: silky smooth on multi-display Retina Macs while keeping CPU ultra-low
        let desiredFPS: Double
        if !currentSettings.isEnabled {
            desiredFPS = 4.0 // Just enough to finish fade-out cleanly, then timer suspends completely!
        } else {
            let baseFPS: Double
            switch currentWeather {
            case .snow, .rain, .storm, .windLeaves:
                baseFPS = 30.0
            case .sunny, .partlyCloudy, .cloudy, .fog, .clearNight:
                baseFPS = 18.0
            }
            desiredFPS = isLowPowerMode ? max(12.0, baseFPS * 0.65) : baseFPS
        }

        let newInterval = 1.0 / desiredFPS
        if frameTimer == nil || abs(newInterval - currentFrameInterval) > 0.002 {
            currentFrameInterval = newInterval
            startRenderLoop()
        }
    }

    private func startRenderLoop() {
        frameTimer?.invalidate()
        lastFrameTime = CACurrentMediaTime()
        let timer = Timer(timeInterval: currentFrameInterval, repeats: true) { [weak self] _ in
            self?.tick()
        }
        timer.tolerance = currentFrameInterval * 0.15 // Allows macOS timer coalescing for battery savings
        RunLoop.main.add(timer, forMode: .common)
        frameTimer = timer
    }

    private func tick() {
        let now = CACurrentMediaTime()
        let dt = CGFloat(min(0.05, max(0.001, now - lastFrameTime)))
        lastFrameTime = now

        // If disabled and all overlays have finished fading to zero, completely stop timer (true 0.0% CPU!)
        if !currentSettings.isEnabled && overlays.allSatisfy({ $0.hasClearedAfterFade }) {
            frameTimer?.invalidate()
            frameTimer = nil
            return
        }

        // Poll window bounds at 15Hz (every 66ms) only when enabled — cuts CGWindowList overhead in half
        // while keeping snowdrifts smoothly locked to dragged windows.
        let shouldPollWindows = currentSettings.isEnabled && ((now - lastWindowPollTime) >= 0.066)
        if shouldPollWindows {
            lastWindowPollTime = now
        }

        let globalMouse = NSEvent.mouseLocation
        let pressedButtons = UInt(NSEvent.pressedMouseButtons)
        let modifiers = NSEvent.modifierFlags
        tickCounter &+= 1

        for item in overlays {
            let isActiveMouseDisplay = item.screen.frame.contains(globalMouse)
            let localMouse = CGPoint(
                x: globalMouse.x - item.screen.frame.origin.x,
                y: globalMouse.y - item.screen.frame.origin.y
            )
            item.engine.updateMouse(
                localPoint: localMouse,
                pressedButtons: pressedButtons,
                modifiers: modifiers,
                dt: dt
            )

            if shouldPollWindows {
                let snap = item.tracker.poll(for: item.screen)
                item.engine.updateLedges(snap.ledges)
                item.pausedForFullscreen = currentSettings.pauseInFullscreen && snap.isFullscreenAppActive
            }

            let targetFade: CGFloat = (currentSettings.isEnabled && !item.pausedForFullscreen) ? 1.0 : 0.0
            item.engine.globalFadeAlpha += (targetFade - item.engine.globalFadeAlpha) * min(1.0, dt * 7.0)

            if item.engine.globalFadeAlpha > 0.01 {
                item.hasClearedAfterFade = false
                item.engine.step(dt: dt)
                // Active screen renders every frame; secondary displays without mouse render at half-rate to save GPU/CPU bandwidth
                if isActiveMouseDisplay || (tickCounter % 2 == 0) {
                    item.view.requestRedraw()
                }
            } else if !item.hasClearedAfterFade {
                item.hasClearedAfterFade = true
                item.engine.globalFadeAlpha = 0.0
                item.view.requestRedraw()
            }
        }
    }
}
