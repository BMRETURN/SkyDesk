import AppKit
import CoreGraphics
import Foundation

/// High-performance, zero-dependency 2D weather physics & rendering engine designed for transparent macOS overlay windows.
/// Uses screen-local AppKit coordinates (origin at bottom-left, Y increases upward).
public final class WeatherSimulationEngine {
    public struct SnowFlake {
        var x: CGFloat
        var y: CGFloat
        var vx: CGFloat
        var vy: CGFloat
        var radius: CGFloat
        var depth: CGFloat // 0.35 (far) ... 1.0 (near foreground)
        var alpha: CGFloat
        var phase: CGFloat
        var angle: CGFloat
        var spin: CGFloat
        var isCrystal: Bool
        var isAvalanche: Bool
    }

    public struct RainDrop {
        var x: CGFloat
        var y: CGFloat
        var vx: CGFloat
        var vy: CGFloat
        var length: CGFloat
        var alpha: CGFloat
        var thickness: CGFloat
        var depth: CGFloat
    }

    public struct SplashParticle {
        var x: CGFloat
        var y: CGFloat
        var vx: CGFloat
        var vy: CGFloat
        var radius: CGFloat
        var life: CGFloat
        var maxLife: CGFloat
        var isSnow: Bool
    }

    public struct SplashRing {
        var x: CGFloat
        var y: CGFloat
        var radius: CGFloat
        var maxRadius: CGFloat
        var life: CGFloat
        var maxLife: CGFloat
    }

    public struct WindowBead {
        var windowId: CGWindowID
        var relativeX: CGFloat
        var radius: CGFloat
        var falling: Bool
        var x: CGFloat
        var y: CGFloat
        var vy: CGFloat
    }

    public struct LeafParticle {
        var x: CGFloat
        var y: CGFloat
        var vx: CGFloat
        var vy: CGFloat
        var size: CGFloat
        var angle: CGFloat
        var angularVel: CGFloat
        var flipPhase: CGFloat
        var flutterPhase: CGFloat
        var colorIndex: Int
        var perchedWindowId: CGWindowID?
        var perchedOffsetX: CGFloat
        var perchedTime: CGFloat
    }

    public struct DustMote {
        var x: CGFloat
        var y: CGFloat
        var vx: CGFloat
        var vy: CGFloat
        var radius: CGFloat
        var phase: CGFloat
        var alpha: CGFloat
    }

    public struct CloudPuff {
        var x: CGFloat
        var y: CGFloat
        var width: CGFloat
        var height: CGFloat
        var speed: CGFloat
        var alpha: CGFloat
        var isDarkAlert: Bool
    }

    public struct StarPoint {
        var xNorm: CGFloat
        var yNorm: CGFloat
        var radius: CGFloat
        var twinklePhase: CGFloat
        var twinkleSpeed: CGFloat
        var isBright: Bool
    }

    public struct ShootingStar {
        var x: CGFloat
        var y: CGFloat
        var vx: CGFloat
        var vy: CGFloat
        var life: CGFloat
        var maxLife: CGFloat
    }

    public struct FogWisp {
        var x: CGFloat
        var y: CGFloat
        var radiusX: CGFloat
        var radiusY: CGFloat
        var vx: CGFloat
        var baseAlpha: CGFloat
        var displacedAlpha: CGFloat
    }

    public struct SnowPlowToy {
        var active: Bool = false
        var targetLedgeId: String = ""
        var x: CGFloat = 0
        var y: CGFloat = 0
        var direction: CGFloat = 1
        var speed: CGFloat = 135
        var wheelPhase: CGFloat = 0
    }

    public struct SleighToy {
        var active: Bool = false
        var x: CGFloat = -160
        var y: CGFloat = 0
        var speed: CGFloat = 115
        var bobPhase: CGFloat = 0
    }

    public struct SnowBall {
        var x: CGFloat
        var y: CGFloat
        var vx: CGFloat
        var vy: CGFloat
        var radius: CGFloat
        var life: CGFloat
    }

    public struct WindowSnowman {
        let id: UUID = UUID()
        let ledgeId: String
        let windowId: CGWindowID
        var relativeX: CGFloat
        var x: CGFloat
        var y: CGFloat
        var scale: CGFloat
        var popProgress: CGFloat
        var scarfColorIndex: Int
        var wobblePhase: CGFloat
        var wobbleAmplitude: CGFloat
        var falling: Bool = false
        var vx: CGFloat = 0
        var vy: CGFloat = 0
        var angle: CGFloat = 0
        var life: CGFloat = 65.0
    }

    public struct ClickRipple {
        var x: CGFloat
        var y: CGFloat
        var radius: CGFloat
        var maxRadius: CGFloat
        var life: CGFloat
        var maxLife: CGFloat
        var color: NSColor
    }

    public struct WishMeteor {
        var x: CGFloat
        var y: CGFloat
        var vx: CGFloat
        var vy: CGFloat
        var life: CGFloat
        var maxLife: CGFloat
        var gold: Bool
    }

    public struct SnowBank {
        let windowId: CGWindowID
        var xStart: CGFloat
        var xEnd: CGFloat
        var yTop: CGFloat
        var bins: [CGFloat]
        var icicles: [CGFloat] // tiny icicle lengths hanging gently off deep snowdrifts
        var lastSeenTime: CFTimeInterval

        static let binWidth: CGFloat = 7.0
        static let maxHeight: CGFloat = 24.0
    }

    public private(set) var bounds: CGRect = .zero
    public var activeWeather: WeatherKind = .snow
    public var snapshot: WeatherSnapshot?
    public var settings: AppSettings = AppSettings()

    private var ledges: [SurfaceLedge] = []
    private var time: CGFloat = 0
    private var windX: CGFloat = 18

    private var snowflakes: [SnowFlake] = []
    private var snowBanks: [String: SnowBank] = [:]
    private var raindrops: [RainDrop] = []
    private var splashes: [SplashParticle] = []
    private var splashRings: [SplashRing] = []
    private var beads: [WindowBead] = []
    private var leaves: [LeafParticle] = []
    private var dustMotes: [DustMote] = []
    private var clouds: [CloudPuff] = []
    private var stars: [StarPoint] = []
    private var shootingStars: [ShootingStar] = []
    private var fogWisps: [FogWisp] = []

    private var snowPlow = SnowPlowToy()
    private var sleigh = SleighToy()
    private var snowballs: [SnowBall] = []
    private var snowmen: [WindowSnowman] = []
    private var clickRipples: [ClickRipple] = []
    private var wishMeteors: [WishMeteor] = []
    private var prismAlpha: CGFloat = 0
    private var lightningAlpha: CGFloat = 0
    private var lightningBoltX: CGFloat = 0.5
    private var nextLightningIn: CGFloat = 5.0
    private var nextMeteorIn: CGFloat = 3.5
    private var rainbowAlpha: CGFloat = 0
    private var gustImpulse: CGFloat = 0

    // Cursor shake detector (left-right reversals within short window -> triggers playful gust/avalanche/prism burst!)
    private var lastMouseDirX: CGFloat = 0
    private var shakeFlipTimestamps: [CFTimeInterval] = []
    private var lastShakeTriggeredAt: CFTimeInterval = 0
    private var prevMouseButtons: UInt = 0
    private var cursorInBounds: Bool = false

    private var mousePos: CGPoint = CGPoint(x: -1000, y: -1000)
    private var prevMousePos: CGPoint = CGPoint(x: -1000, y: -1000)
    private var mouseVel: CGVector = .zero
    private var umbrellaVisualAlpha: CGFloat = 0

    public var globalFadeAlpha: CGFloat = 1.0

    public init() {
        generateStars()
    }

    public func resize(to newBounds: CGRect) {
        guard newBounds.width > 10, newBounds.height > 10 else { return }
        let changed = abs(newBounds.width - bounds.width) > 1 || abs(newBounds.height - bounds.height) > 1
        bounds = newBounds
        if changed {
            reseedAmbientElements()
        }
    }

    public func updateMouse(localPoint: CGPoint, pressedButtons: UInt = 0, modifiers: NSEvent.ModifierFlags = [], dt: CGFloat) {
        prevMousePos = mousePos
        mousePos = localPoint
        cursorInBounds = bounds.contains(localPoint)

        if dt > 0.001 && prevMousePos.x > -500 {
            let rawVx = (mousePos.x - prevMousePos.x) / dt
            let rawVy = (mousePos.y - prevMousePos.y) / dt
            mouseVel = CGVector(
                dx: mouseVel.dx * 0.55 + rawVx * 0.45,
                dy: mouseVel.dy * 0.55 + rawVy * 0.45
            )

            // 1. Deliberate shake-cursor gesture (requires 5 rapid high-velocity horizontal reversals within 0.55s
            //    so normal mouse movement / drag-selecting / gaming never triggers it accidentally)
            if settings.mouseInteractionEnabled && cursorInBounds && pressedButtons == 0 && abs(rawVx) > 850 {
                let dir: CGFloat = rawVx > 0 ? 1 : -1
                if lastMouseDirX != 0 && dir != lastMouseDirX {
                    let now = CACurrentMediaTime()
                    shakeFlipTimestamps.append(now)
                    shakeFlipTimestamps = shakeFlipTimestamps.filter { now - $0 < 0.55 }
                    if shakeFlipTimestamps.count >= 5 && (now - lastShakeTriggeredAt) > 2.4 {
                        lastShakeTriggeredAt = now
                        shakeFlipTimestamps.removeAll()
                        handleCursorShakeGesture()
                    }
                }
                lastMouseDirX = dir
            }
        }

        // 2. Global click interaction:
        //    - Never fires during regular work clicks unless user holds Option (⌥) OR explicitly enables clickEffectsEnabled!
        //    - That way clicking browser tabs, Close buttons, or IDE text NEVER spawns accidental snowmen or distracting rings.
        let leftDown = (pressedButtons & 1) != 0
        let prevLeftDown = (prevMouseButtons & 1) != 0
        prevMouseButtons = pressedButtons
        let optionOnly = modifiers.contains(.option) && !modifiers.contains(.command)
        if leftDown && !prevLeftDown && cursorInBounds && settings.mouseInteractionEnabled {
            if optionOnly || settings.clickEffectsEnabled {
                handleGlobalClick(at: localPoint, optionHeld: optionOnly)
            }
        }
    }

    private func handleCursorShakeGesture() {
        switch activeWeather {
        case .snow:
            // Shake cursor -> gentle snow blizzard burst + wobble snowmen!
            triggerGustOfWind()
            for i in snowmen.indices {
                snowmen[i].wobbleAmplitude = min(0.32, snowmen[i].wobbleAmplitude + 0.24)
            }
            spawnClickRipple(at: mousePos, color: NSColor(calibratedWhite: 1.0, alpha: 0.7), maxR: 65)
        case .rain, .storm:
            // Shake cursor -> shake water off your invisible umbrella!
            for _ in 0..<18 where splashes.count < 200 {
                let a = CGFloat.random(in: 0...(2 * .pi))
                let sp = CGFloat.random(in: 120...280)
                splashes.append(SplashParticle(x: mousePos.x, y: mousePos.y + 16, vx: cos(a) * sp, vy: sin(a) * sp + 60, radius: CGFloat.random(in: 1.4...2.6), life: 0.42, maxLife: 0.42, isSnow: false))
            }
            spawnClickRipple(at: mousePos, color: NSColor(calibratedRed: 0.75, green: 0.92, blue: 1.0, alpha: 0.75), maxR: 72)
        case .sunny, .partlyCloudy:
            // Shake cursor in sunlight -> magical rainbow prism burst!
            triggerRainbowMoment()
            spawnClickRipple(at: mousePos, color: NSColor(calibratedRed: 1.0, green: 0.88, blue: 0.45, alpha: 0.75), maxR: 76)
        case .windLeaves:
            // Shake cursor -> golden whirlwind tornado swirl!
            triggerGustOfWind()
            for i in leaves.indices {
                let dx = leaves[i].x - mousePos.x
                let dy = leaves[i].y - mousePos.y
                let dist = max(25, hypot(dx, dy))
                if dist < 260 {
                    // Tangential swirl velocity
                    leaves[i].vx += (-dy / dist) * 260
                    leaves[i].vy += (dx / dist) * 220 + 60
                    leaves[i].angularVel = CGFloat.random(in: -9...9)
                }
            }
        case .clearNight:
            // Shake cursor at night -> shower of 3 golden wish meteors!
            for k in 0..<3 {
                spawnWishMeteor(near: CGPoint(x: mousePos.x + CGFloat(k - 1) * 90, y: min(bounds.height - 40, mousePos.y + 120 + CGFloat(k) * 35)), gold: true)
            }
        default:
            triggerGustOfWind()
        }
    }

    private func handleGlobalClick(at pt: CGPoint, optionHeld: Bool) {
        switch activeWeather {
        case .snow:
            // Option+Click near window top -> build snowman; Option+Click elsewhere -> throw snowball!
            if let ledge = ledges.first(where: { abs(pt.y - $0.yTop) < 30 && pt.x >= $0.xStart + 24 && pt.x <= $0.xEnd - 24 }) {
                spawnSnowman(on: ledge, atX: pt.x)
            } else if optionHeld {
                let throwVx = max(-420, min(420, mouseVel.dx * 0.45 + (mouseVel.dx >= 0 ? 180 : -180)))
                let throwVy = max(140, min(420, mouseVel.dy * 0.35 + 240))
                if snowballs.count < 16 {
                    snowballs.append(SnowBall(x: pt.x, y: pt.y, vx: throwVx, vy: throwVy, radius: CGFloat.random(in: 5.5...8.0), life: 4.5))
                }
            } else {
                spawnClickRipple(at: pt, color: NSColor(calibratedRed: 0.90, green: 0.96, blue: 1.0, alpha: 0.42), maxR: 28)
            }
        case .rain, .storm:
            spawnClickRipple(at: pt, color: NSColor(calibratedRed: 0.78, green: 0.92, blue: 1.0, alpha: 0.58), maxR: 44)
            for _ in 0..<5 where splashes.count < 180 {
                splashes.append(SplashParticle(x: pt.x, y: pt.y, vx: CGFloat.random(in: -75...75), vy: CGFloat.random(in: 40...120), radius: CGFloat.random(in: 1.2...2.2), life: 0.34, maxLife: 0.34, isSnow: false))
            }
        case .sunny, .partlyCloudy:
            spawnClickRipple(at: pt, color: NSColor(calibratedRed: 1.0, green: 0.90, blue: 0.55, alpha: 0.50), maxR: 40)
            for _ in 0..<6 where dustMotes.count < 90 {
                dustMotes.append(DustMote(x: pt.x + CGFloat.random(in: -12...12), y: pt.y + CGFloat.random(in: -12...12), vx: CGFloat.random(in: -50...50), vy: CGFloat.random(in: 15...65), radius: CGFloat.random(in: 2.0...3.8), phase: CGFloat.random(in: 0...6.28), alpha: 0.68))
            }
        case .windLeaves:
            spawnClickRipple(at: pt, color: NSColor(calibratedRed: 1.0, green: 0.80, blue: 0.60, alpha: 0.48), maxR: 46)
            for i in leaves.indices {
                let dx = leaves[i].x - pt.x
                let dy = leaves[i].y - pt.y
                let dist = hypot(dx, dy)
                if dist < 130 && dist > 1 {
                    leaves[i].perchedWindowId = nil
                    leaves[i].vx += (dx / dist) * 180
                    leaves[i].vy += (dy / dist) * 140 + 80
                    leaves[i].angularVel = CGFloat.random(in: -7...7)
                }
            }
        case .clearNight:
            spawnWishMeteor(near: pt, gold: true)
            spawnClickRipple(at: pt, color: NSColor(calibratedRed: 1.0, green: 0.95, blue: 0.72, alpha: 0.60), maxR: 36)
        default:
            break
        }
    }

    public func triggerSnowman() {
        let bestLedge = ledges.first(where: { !$0.isDock }) ?? ledges.first
        guard let ledge = bestLedge else { return }
        let x = CGFloat.random(in: (ledge.xStart + 38)...max(ledge.xStart + 40, ledge.xEnd - 38))
        spawnSnowman(on: ledge, atX: x)
    }

    public func triggerSnowballVolley() {
        guard bounds.width > 100 else { return }
        for k in 0..<5 {
            let fromLeft = k % 2 == 0
            let startX: CGFloat = fromLeft ? 20 : bounds.width - 20
            let startY: CGFloat = bounds.height * CGFloat.random(in: 0.35...0.65)
            let vx: CGFloat = (fromLeft ? 1 : -1) * CGFloat.random(in: 240...420)
            let vy: CGFloat = CGFloat.random(in: 180...310)
            snowballs.append(SnowBall(x: startX, y: startY, vx: vx, vy: vy, radius: CGFloat.random(in: 6.0...8.5), life: 4.5))
        }
    }

    public func triggerWishMeteorShower() {
        guard bounds.width > 100 else { return }
        for k in 0..<5 {
            let pt = CGPoint(x: bounds.width * CGFloat.random(in: 0.35...0.92), y: bounds.height * CGFloat.random(in: 0.68...0.94))
            spawnWishMeteor(near: pt, gold: k % 2 == 0)
        }
    }

    private func spawnSnowman(on ledge: SurfaceLedge, atX x: CGFloat) {
        if snowmen.count >= 6 {
            snowmen.removeFirst()
        }
        let clampedX = max(ledge.xStart + 24, min(ledge.xEnd - 24, x))
        snowmen.append(
            WindowSnowman(
                ledgeId: ledge.id,
                windowId: ledge.windowId,
                relativeX: clampedX - ledge.xStart,
                x: clampedX,
                y: ledge.yTop,
                scale: CGFloat.random(in: 0.90...1.15),
                popProgress: 0.05,
                scarfColorIndex: Int.random(in: 0..<3),
                wobblePhase: 0,
                wobbleAmplitude: 0.22
            )
        )
        // Little celebratory puff of snow
        for _ in 0..<8 where splashes.count < 180 {
            splashes.append(SplashParticle(x: clampedX, y: ledge.yTop + 8, vx: CGFloat.random(in: -70...70), vy: CGFloat.random(in: 45...115), radius: CGFloat.random(in: 1.8...3.4), life: 0.55, maxLife: 0.55, isSnow: true))
        }
    }

    private func spawnClickRipple(at pt: CGPoint, color: NSColor, maxR: CGFloat) {
        if clickRipples.count >= 18 { clickRipples.removeFirst() }
        clickRipples.append(ClickRipple(x: pt.x, y: pt.y, radius: 4, maxRadius: maxR, life: 0.55, maxLife: 0.55, color: color))
    }

    private func spawnWishMeteor(near pt: CGPoint, gold: Bool) {
        let startX = min(bounds.width - 20, pt.x + CGFloat.random(in: 120...260))
        let startY = min(bounds.height - 20, max(bounds.height * 0.72, pt.y + CGFloat.random(in: 80...180)))
        wishMeteors.append(
            WishMeteor(
                x: startX,
                y: startY,
                vx: -CGFloat.random(in: 420...620),
                vy: -CGFloat.random(in: 180...280),
                life: 0.95,
                maxLife: 0.95,
                gold: gold
            )
        )
    }

    public func updateLedges(_ newLedges: [SurfaceLedge]) {
        let now = CACurrentMediaTime()
        let oldBanks = snowBanks
        var updatedBanks: [String: SnowBank] = [:]

        for ledge in newLedges {
            let binCount = max(4, Int(ceil(ledge.width / SnowBank.binWidth)))
            if var existing = oldBanks[ledge.id] {
                let dx = ledge.xStart - existing.xStart
                let dy = ledge.yTop - existing.yTop

                let moveSpeed = hypot(ledge.vx, ledge.vy)
                let jumpDist = hypot(dx, dy)
                if settings.windowPhysicsEnabled && (moveSpeed > 80 || jumpDist > 5) {
                    shedSnowFromBank(&existing, vx: ledge.vx, vy: ledge.vy, intensity: min(1.0, max(moveSpeed / 480.0, jumpDist / 40.0)))
                }

                if existing.bins.count != binCount {
                    var resized = [CGFloat](repeating: 0, count: binCount)
                    var resizedIcicles = [CGFloat](repeating: 0, count: binCount)
                    let limit = min(existing.bins.count, binCount)
                    for i in 0..<limit {
                        resized[i] = existing.bins[i]
                        if i < existing.icicles.count {
                            resizedIcicles[i] = existing.icicles[i]
                        }
                    }
                    existing.bins = resized
                    existing.icicles = resizedIcicles
                }

                existing.xStart = ledge.xStart
                existing.xEnd = ledge.xEnd
                existing.yTop = ledge.yTop
                existing.lastSeenTime = now
                updatedBanks[ledge.id] = existing
            } else {
                var initialBins = [CGFloat](repeating: 0, count: binCount)
                // When already snowing, seed a tiny natural frost dusting so newly opened windows feel alive right away
                if activeWeather == .snow {
                    for i in 0..<binCount {
                        let edgeTaper = min(1.0, min(CGFloat(i) / 4.0, CGFloat(binCount - 1 - i) / 4.0))
                        initialBins[i] = (0.6 + 0.5 * sin(CGFloat(i) * 0.45)) * edgeTaper
                    }
                }
                updatedBanks[ledge.id] = SnowBank(
                    windowId: ledge.windowId,
                    xStart: ledge.xStart,
                    xEnd: ledge.xEnd,
                    yTop: ledge.yTop,
                    bins: initialBins,
                    icicles: [CGFloat](repeating: 0, count: binCount),
                    lastSeenTime: now
                )
            }
        }

        if settings.windowPhysicsEnabled {
            for (id, var vanished) in oldBanks where updatedBanks[id] == nil {
                shedSnowFromBank(&vanished, vx: 0, vy: -80, intensity: 1.0)
            }
        }

        snowBanks = updatedBanks
        ledges = newLedges
    }

    // MARK: - Interactive Toys

    public func triggerSnowPlow() {
        let bestLedge = ledges.max { lhs, rhs in
            let lSum = snowBanks[lhs.id]?.bins.reduce(0, +) ?? 0
            let rSum = snowBanks[rhs.id]?.bins.reduce(0, +) ?? 0
            return lSum < rSum
        } ?? ledges.first

        guard let ledge = bestLedge else { return }
        // Make sure there is satisfying snow to plow if user triggers it immediately
        if var bank = snowBanks[ledge.id] {
            let avg = bank.bins.reduce(0, +) / CGFloat(max(1, bank.bins.count))
            if avg < 4.5 {
                for i in bank.bins.indices {
                    let edge = min(1.0, min(CGFloat(i) / 5.0, CGFloat(bank.bins.count - 1 - i) / 5.0))
                    bank.bins[i] = max(bank.bins[i], (7.5 + 3.2 * sin(CGFloat(i) * 0.32)) * edge)
                }
                snowBanks[ledge.id] = bank
            }
        }

        snowPlow = SnowPlowToy(
            active: true,
            targetLedgeId: ledge.id,
            x: ledge.xStart - 28,
            y: ledge.yTop,
            direction: 1,
            speed: 145,
            wheelPhase: 0
        )
    }

    public func triggerGustOfWind() {
        gustImpulse = 280
        for i in leaves.indices {
            leaves[i].perchedWindowId = nil
            leaves[i].vx += CGFloat.random(in: 150...280)
            leaves[i].vy += CGFloat.random(in: 45...130)
        }
        for key in Array(snowBanks.keys) {
            if var bank = snowBanks[key] {
                shedSnowFromBank(&bank, vx: 190, vy: 45, intensity: 0.42)
                snowBanks[key] = bank
            }
        }
    }

    public func triggerRainbowMoment() {
        rainbowAlpha = 1.0
    }

    public func triggerSleighFlyby() {
        guard bounds.width > 100 else { return }
        sleigh = SleighToy(
            active: true,
            x: -190,
            y: bounds.height * CGFloat.random(in: 0.72...0.85),
            speed: 135,
            bobPhase: 0
        )
    }

    public func clearAllSnow() {
        for key in Array(snowBanks.keys) {
            if var bank = snowBanks[key] {
                shedSnowFromBank(&bank, vx: 0, vy: -40, intensity: 1.0)
                bank.bins = [CGFloat](repeating: 0, count: bank.bins.count)
                bank.icicles = [CGFloat](repeating: 0, count: bank.icicles.count)
                snowBanks[key] = bank
            }
        }
    }

    public func configure(weather: WeatherKind, snapshot: WeatherSnapshot?, settings: AppSettings) {
        let weatherChanged = (weather != self.activeWeather)
        self.activeWeather = weather
        self.snapshot = snapshot
        self.settings = settings

        if let snap = snapshot, settings.sourceMode == .live {
            let dirRad = CGFloat(snap.windDirectionDeg) * .pi / 180.0
            let sign: CGFloat = sin(dirRad) >= 0 ? 1.0 : -1.0
            windX = sign * min(105, max(12, CGFloat(snap.windSpeedKmh) * 2.4))
        } else {
            switch weather {
            case .snow: windX = 18
            case .rain: windX = -52
            case .storm: windX = -115
            case .windLeaves: windX = 110
            default: windX = 14
            }
        }

        if weatherChanged {
            reseedAmbientElements()
            if weather != .snow {
                for key in Array(snowBanks.keys) {
                    if var bank = snowBanks[key] {
                        bank.bins = bank.bins.map { $0 * 0.45 }
                        bank.icicles = bank.icicles.map { $0 * 0.3 }
                        snowBanks[key] = bank
                    }
                }
            }
        }
    }

    // MARK: - Step Simulation

    public func step(dt rawDt: CGFloat) {
        let dt = min(0.05, max(0.001, rawDt))
        time += dt
        guard bounds.width > 10, bounds.height > 10 else { return }

        gustImpulse *= pow(0.18, dt)
        if rainbowAlpha > 0 {
            rainbowAlpha = max(0, rainbowAlpha - dt * 0.065)
        }

        let effectiveWind = windX + gustImpulse
        let mult = CGFloat(settings.intensity.particleMultiplier)
        let showPreRainCloud = (settings.sourceMode == .live) && (snapshot?.hasUpcomingRainAlert ?? false)

        if activeWeather == .cloudy || activeWeather == .partlyCloudy || activeWeather == .storm || showPreRainCloud {
            stepClouds(dt: dt, wind: effectiveWind, alertMode: showPreRainCloud)
        }

        switch activeWeather {
        case .snow:
            stepSnow(dt: dt, wind: effectiveWind, mult: mult)
            stepSnowPlow(dt: dt)
            stepSleigh(dt: dt)
        case .rain:
            stepRain(dt: dt, wind: effectiveWind, mult: mult, isStorm: false)
        case .storm:
            stepRain(dt: dt, wind: effectiveWind, mult: mult * 1.4, isStorm: true)
            stepLightning(dt: dt)
        case .sunny:
            stepDustMotes(dt: dt, wind: effectiveWind, mult: mult)
        case .partlyCloudy:
            stepDustMotes(dt: dt, wind: effectiveWind, mult: mult * 0.55)
        case .cloudy:
            if showPreRainCloud {
                stepRain(dt: dt, wind: effectiveWind * 0.4, mult: 0.18, isStorm: false)
            }
        case .windLeaves:
            stepLeaves(dt: dt, wind: effectiveWind, mult: mult)
        case .fog:
            stepFog(dt: dt, wind: effectiveWind)
        case .clearNight:
            stepNight(dt: dt)
        }

        stepSplashes(dt: dt)
        stepSplashRings(dt: dt)
        stepWindowBeads(dt: dt)
        stepSnowballs(dt: dt)
        stepSnowmen(dt: dt)
        stepClickRipples(dt: dt)
        stepWishMeteors(dt: dt)
        stepSunPrism(dt: dt)
        if activeWeather != .snow {
            meltResidualSnow(dt: dt)
            if !snowflakes.isEmpty {
                stepResidualSnowflakes(dt: dt, wind: effectiveWind)
            }
        }
    }

    private func stepSnowballs(dt: CGFloat) {
        var i = snowballs.count - 1
        while i >= 0 {
            var b = snowballs[i]
            b.life -= dt
            let prevY = b.y
            b.vy -= 520 * dt
            b.x += b.vx * dt
            b.y += b.vy * dt

            var splatted = false
            // Hit a snowman? Knock its hat/wobble or topple!
            for sIdx in snowmen.indices where !snowmen[sIdx].falling {
                if hypot(b.x - snowmen[sIdx].x, b.y - (snowmen[sIdx].y + 18)) < 24 {
                    snowmen[sIdx].wobbleAmplitude = 0.45
                    splatted = true
                    break
                }
            }
            // Hit a window ledge -> splat into snowy explosion + deposit snow pile!
            if !splatted && b.vy < 0 {
                for ledge in ledges {
                    if b.x >= ledge.xStart && b.x <= ledge.xEnd && prevY >= ledge.yTop && b.y <= ledge.yTop + 4 {
                        addSnow(to: ledge.id, at: b.x, amount: 7.5)
                        splatted = true
                        break
                    }
                }
            }

            if splatted {
                for _ in 0..<14 where splashes.count < 220 {
                    let a = CGFloat.random(in: 0...(.pi))
                    let sp = CGFloat.random(in: 60...190)
                    splashes.append(SplashParticle(x: b.x, y: b.y + 3, vx: cos(a) * sp + b.vx * 0.2, vy: sin(a) * sp + 40, radius: CGFloat.random(in: 2.0...4.4), life: 0.65, maxLife: 0.65, isSnow: true))
                }
                snowballs.remove(at: i)
            } else if b.life <= 0 || b.y < -30 || b.x < -50 || b.x > bounds.width + 50 {
                snowballs.remove(at: i)
            } else {
                snowballs[i] = b
            }
            i -= 1
        }
    }

    private func stepSnowmen(dt: CGFloat) {
        var i = snowmen.count - 1
        while i >= 0 {
            var sm = snowmen[i]
            sm.popProgress = min(1.0, sm.popProgress + dt * 4.5)
            sm.wobblePhase += dt * 7.5
            sm.wobbleAmplitude *= pow(0.28, dt)
            sm.life -= dt

            // Melting when not snowing
            if activeWeather != .snow {
                sm.life -= dt * 8.0
            }

            if sm.falling {
                sm.vy -= 560 * dt
                sm.x += sm.vx * dt
                sm.y += sm.vy * dt
                sm.angle += (sm.vx >= 0 ? 4.5 : -4.5) * dt
                if sm.y < -50 {
                    snowmen.remove(at: i)
                    i -= 1
                    continue
                }
            } else if let ledge = ledges.first(where: { $0.id == sm.ledgeId }) {
                sm.x = ledge.xStart + sm.relativeX
                sm.y = ledge.yTop
                let speed = hypot(ledge.vx, ledge.vy)
                if speed > 280 {
                    // Rapid window shake topples the snowman playfully!
                    sm.falling = true
                    sm.vx = -ledge.vx * 0.25 + CGFloat.random(in: -50...50)
                    sm.vy = 130
                } else if speed > 60 {
                    sm.wobbleAmplitude = max(sm.wobbleAmplitude, min(0.32, speed / 500.0))
                }
                // Cursor pokes snowman -> happy wobble
                if settings.mouseInteractionEnabled && hypot(mousePos.x - sm.x, mousePos.y - (sm.y + 18)) < 26 && hypot(mouseVel.dx, mouseVel.dy) > 80 {
                    sm.wobbleAmplitude = max(sm.wobbleAmplitude, 0.28)
                }
            } else {
                // Window closed or minimized -> snowman tumbles down!
                sm.falling = true
                sm.vx = CGFloat.random(in: -40...40)
                sm.vy = 60
            }

            if sm.life <= 0 {
                snowmen.remove(at: i)
            } else {
                snowmen[i] = sm
            }
            i -= 1
        }
    }

    private func stepClickRipples(dt: CGFloat) {
        var i = clickRipples.count - 1
        while i >= 0 {
            clickRipples[i].life -= dt
            let p = 1.0 - max(0, clickRipples[i].life / clickRipples[i].maxLife)
            let eased = 1.0 - pow(1.0 - p, 2.2)
            clickRipples[i].radius = 4 + (clickRipples[i].maxRadius - 4) * eased
            if clickRipples[i].life <= 0 {
                clickRipples.remove(at: i)
            }
            i -= 1
        }
    }

    private func stepWishMeteors(dt: CGFloat) {
        var i = wishMeteors.count - 1
        while i >= 0 {
            wishMeteors[i].x += wishMeteors[i].vx * dt
            wishMeteors[i].y += wishMeteors[i].vy * dt
            wishMeteors[i].life -= dt
            if wishMeteors[i].life <= 0 {
                wishMeteors.remove(at: i)
            }
            i -= 1
        }
    }

    private func stepSunPrism(dt: CGFloat) {
        let shouldShowPrism: Bool
        if (activeWeather == .sunny || activeWeather == .partlyCloudy) && settings.mouseInteractionEnabled && cursorInBounds {
            let progress = CGFloat(snapshot?.solarProgress() ?? 0.25)
            let sunX = bounds.width * (0.14 + progress * 0.72)
            let sunY = bounds.height - 54
            let dx = mousePos.x - sunX
            let dy = mousePos.y - sunY
            // Cursor is inside the sunlit cone below the sun
            shouldShowPrism = dy < -20 && dy > -bounds.height * 0.65 && abs(dx) < abs(dy) * 0.95
        } else {
            shouldShowPrism = false
        }
        let target: CGFloat = shouldShowPrism ? 1.0 : 0.0
        prismAlpha += (target - prismAlpha) * min(1.0, dt * 4.5)
    }

    // MARK: - Snow Physics

    private func stepSnow(dt: CGFloat, wind: CGFloat, mult: CGFloat) {
        let targetCount = Int(155 * mult)
        while snowflakes.count < targetCount {
            snowflakes.append(spawnSnowflake(randomY: snowflakes.count < targetCount / 2))
        }
        if snowflakes.count > targetCount + 140 {
            snowflakes.removeFirst(snowflakes.count - (targetCount + 140))
        }

        let mouseSpeed = hypot(mouseVel.dx, mouseVel.dy)
        let cursorInteract = settings.mouseInteractionEnabled

        var i = snowflakes.count - 1
        while i >= 0 {
            var f = snowflakes[i]
            f.phase += dt * (1.3 + f.depth * 0.9)
            f.angle += f.spin * dt
            let sway = sin(f.phase) * (f.isAvalanche ? 12 : 24 * f.depth)
            f.vx += ((wind * f.depth + sway) - f.vx) * min(1.0, dt * 2.2)
            f.vy += (f.isAvalanche ? -240 : 0) * dt

            if cursorInteract {
                let dx = f.x - mousePos.x
                let dy = f.y - mousePos.y
                let distSq = dx * dx + dy * dy
                if distSq < 6400 && distSq > 1 {
                    let dist = sqrt(distSq)
                    let push = (1.0 - dist / 80.0) * min(260, 85 + mouseSpeed * 0.28)
                    f.vx += (dx / dist) * push * dt * 6.0 + mouseVel.dx * 0.045 * dt
                    f.vy += (dy / dist) * push * dt * 4.5
                }
            }

            let prevY = f.y
            f.x += f.vx * dt
            f.y += f.vy * dt

            if f.x < -14 { f.x = bounds.width + 12 }
            if f.x > bounds.width + 14 { f.x = -12 }

            let allowLanding = !settings.edgeOnlyMode || isInEdgeZone(x: f.x, y: f.y)

            var landed = false
            if settings.windowPhysicsEnabled && allowLanding && f.vy < 0 && f.depth > 0.45 {
                for ledge in ledges {
                    if f.x >= ledge.xStart && f.x <= ledge.xEnd {
                        let bankHeight = snowHeightAt(ledgeId: ledge.id, x: f.x)
                        let surfaceY = ledge.yTop + bankHeight * 0.70
                        if prevY >= surfaceY - 4 && f.y <= surfaceY + 2 {
                            // Generous accumulation factor so windows build plush visible snowdrifts in ~8-12 seconds
                            addSnow(to: ledge.id, at: f.x, amount: f.radius * 1.15)
                            landed = true
                            break
                        }
                    }
                }
            }

            if landed || f.y < -14 {
                if f.isAvalanche {
                    snowflakes.remove(at: i)
                } else {
                    snowflakes[i] = spawnSnowflake(randomY: false)
                }
            } else {
                snowflakes[i] = f
            }
            i -= 1
        }

        // Gentle relaxation (avalanching of overly steep snow mounds for organic rounded pillow curves)
        smoothSnowBanks(dt: dt)

        if cursorInteract && mouseSpeed > 55 {
            brushSnowWithMouse(speed: mouseSpeed)
        }

        if settings.visualTheme == .cozyToy && !sleigh.active && Int.random(in: 0..<2400) == 0 {
            triggerSleighFlyby()
        }
    }

    private func smoothSnowBanks(dt: CGFloat) {
        let rate = min(0.25, dt * 3.5)
        for key in Array(snowBanks.keys) {
            guard var bank = snowBanks[key], bank.bins.count >= 3 else { continue }
            var changed = false
            for i in 1..<(bank.bins.count - 1) {
                let avg = (bank.bins[i - 1] + bank.bins[i + 1]) * 0.5
                let diff = bank.bins[i] - avg
                if abs(diff) > 1.2 {
                    bank.bins[i] -= diff * rate
                    bank.bins[i - 1] += diff * rate * 0.5
                    bank.bins[i + 1] += diff * rate * 0.5
                    changed = true
                }
                // Slowly grow delicate miniature icicles under deep snowdrifts (every ~6th bin)
                if i % 6 == 2 && bank.bins[i] > 11.0 && bank.icicles[i] < 10.0 {
                    bank.icicles[i] = min(10.0, bank.icicles[i] + dt * 0.35)
                    changed = true
                }
            }
            // Taper ends softly so snow hugs rounded macOS window corners naturally
            bank.bins[0] = min(bank.bins[0], bank.bins[1] * 0.55)
            bank.bins[bank.bins.count - 1] = min(bank.bins[bank.bins.count - 1], bank.bins[bank.bins.count - 2] * 0.55)
            if changed {
                snowBanks[key] = bank
            }
        }
    }

    private func stepResidualSnowflakes(dt: CGFloat, wind: CGFloat) {
        var i = snowflakes.count - 1
        while i >= 0 {
            snowflakes[i].x += (wind + sin(time + snowflakes[i].phase) * 18) * dt
            snowflakes[i].y += snowflakes[i].vy * dt
            snowflakes[i].alpha -= dt * 0.55
            if snowflakes[i].y < -10 || snowflakes[i].alpha <= 0.02 {
                snowflakes.remove(at: i)
            }
            i -= 1
        }
    }

    private func spawnSnowflake(randomY: Bool) -> SnowFlake {
        let depth = CGFloat.random(in: 0.38...1.0)
        let isWetSnow = (snapshot?.temperatureC ?? -2) > -1.5
        let baseRadius = isWetSnow ? CGFloat.random(in: 1.8...5.2) : CGFloat.random(in: 1.4...4.2)
        let radius = baseRadius * (0.55 + depth * 0.55)
        var x = CGFloat.random(in: 0...max(1, bounds.width))
        if settings.edgeOnlyMode && Bool.random() {
            x = Bool.random()
                ? CGFloat.random(in: 0...(bounds.width * 0.18))
                : CGFloat.random(in: (bounds.width * 0.82)...bounds.width)
        }
        return SnowFlake(
            x: x,
            y: randomY ? CGFloat.random(in: 0...max(1, bounds.height)) : bounds.height + CGFloat.random(in: 4...45),
            vx: windX * depth * CGFloat.random(in: 0.6...1.2),
            vy: -CGFloat.random(in: 24...66) * (0.55 + depth * 0.55),
            radius: radius,
            depth: depth,
            alpha: (0.45 + depth * 0.52),
            phase: CGFloat.random(in: 0...(2 * .pi)),
            angle: CGFloat.random(in: 0...(2 * .pi)),
            spin: CGFloat.random(in: -1.8...1.8),
            isCrystal: radius >= 3.2 && Int.random(in: 0..<3) == 0,
            isAvalanche: false
        )
    }

    private func snowHeightAt(ledgeId: String, x: CGFloat) -> CGFloat {
        guard let bank = snowBanks[ledgeId], !bank.bins.isEmpty else { return 0 }
        let idx = Int((x - bank.xStart) / SnowBank.binWidth)
        guard idx >= 0 && idx < bank.bins.count else { return 0 }
        return bank.bins[idx]
    }

    private func addSnow(to ledgeId: String, at x: CGFloat, amount: CGFloat) {
        guard var bank = snowBanks[ledgeId], !bank.bins.isEmpty else { return }
        let idx = max(0, min(bank.bins.count - 1, Int((x - bank.xStart) / SnowBank.binWidth)))
        let kernel: [(Int, CGFloat)] = [(-2, 0.25), (-1, 0.6), (0, 1.0), (1, 0.6), (2, 0.25)]
        for (offset, weight) in kernel {
            let kIdx = idx + offset
            if kIdx >= 0 && kIdx < bank.bins.count {
                bank.bins[kIdx] = min(SnowBank.maxHeight, bank.bins[kIdx] + amount * weight)
            }
        }
        snowBanks[ledgeId] = bank
    }

    private func shedSnowFromBank(_ bank: inout SnowBank, vx: CGFloat, vy: CGFloat, intensity: CGFloat) {
        let clamped = max(0.18, min(1.0, intensity))
        for i in bank.bins.indices {
            let h = bank.bins[i]
            if h > 1.0 {
                let removed = h * clamped * CGFloat.random(in: 0.45...0.95)
                bank.bins[i] = max(0, h - removed)
                if i < bank.icicles.count {
                    bank.icicles[i] *= (1.0 - clamped * 0.8)
                }
                let spawnCount = min(3, max(1, Int(removed / 2.8)))
                let worldX = bank.xStart + (CGFloat(i) + 0.5) * SnowBank.binWidth
                for _ in 0..<spawnCount {
                    if snowflakes.count < 450 {
                        snowflakes.append(
                            SnowFlake(
                                x: worldX + CGFloat.random(in: -4...4),
                                y: bank.yTop + CGFloat.random(in: 1...max(2, h)),
                                vx: -vx * 0.28 + CGFloat.random(in: -48...48),
                                vy: max(-60, vy * 0.15) + CGFloat.random(in: 12...60),
                                radius: CGFloat.random(in: 2.0...4.5),
                                depth: 0.9,
                                alpha: CGFloat.random(in: 0.78...1.0),
                                phase: CGFloat.random(in: 0...6.28),
                                angle: 0,
                                spin: CGFloat.random(in: -3...3),
                                isCrystal: false,
                                isAvalanche: true
                            )
                        )
                    }
                }
            }
        }
    }

    private func brushSnowWithMouse(speed: CGFloat) {
        for (key, var bank) in snowBanks {
            if abs(mousePos.y - (bank.yTop + 8)) < 26 && mousePos.x >= bank.xStart - 16 && mousePos.x <= bank.xEnd + 16 {
                let centerBin = Int((mousePos.x - bank.xStart) / SnowBank.binWidth)
                var touched = false
                for offset in -3...3 {
                    let idx = centerBin + offset
                    if idx >= 0 && idx < bank.bins.count && bank.bins[idx] > 0.6 {
                        let cleared = bank.bins[idx] * 0.7
                        bank.bins[idx] -= cleared
                        if idx < bank.icicles.count { bank.icicles[idx] = 0 }
                        touched = true
                        let worldX = bank.xStart + (CGFloat(idx) + 0.5) * SnowBank.binWidth
                        if splashes.count < 180 {
                            splashes.append(
                                SplashParticle(
                                    x: worldX,
                                    y: bank.yTop + bank.bins[idx] + 2,
                                    vx: mouseVel.dx * 0.20 + CGFloat.random(in: -45...45),
                                    vy: CGFloat.random(in: 50...130),
                                    radius: CGFloat.random(in: 1.8...3.8),
                                    life: 0.65,
                                    maxLife: 0.65,
                                    isSnow: true
                                )
                            )
                        }
                    }
                }
                if touched {
                    snowBanks[key] = bank
                }
            }
        }
    }

    private func meltResidualSnow(dt: CGFloat) {
        for key in Array(snowBanks.keys) {
            guard var bank = snowBanks[key] else { continue }
            var any = false
            for i in bank.bins.indices where bank.bins[i] > 0 {
                bank.bins[i] = max(0, bank.bins[i] - dt * 1.8)
                if i < bank.icicles.count && bank.icicles[i] > 0 {
                    bank.icicles[i] = max(0, bank.icicles[i] - dt * 2.5)
                }
                any = true
            }
            if any { snowBanks[key] = bank }
        }
    }

    private func stepSnowPlow(dt: CGFloat) {
        guard snowPlow.active else { return }
        guard let ledge = ledges.first(where: { $0.id == snowPlow.targetLedgeId }) ?? ledges.first else {
            snowPlow.active = false
            return
        }
        snowPlow.y = ledge.yTop
        snowPlow.x += snowPlow.direction * snowPlow.speed * dt
        snowPlow.wheelPhase += dt * 16

        if var bank = snowBanks[ledge.id] {
            let bladeX = snowPlow.x + (snowPlow.direction > 0 ? 28 : -28)
            let binIdx = Int((bladeX - bank.xStart) / SnowBank.binWidth)
            for k in -1...2 {
                let idx = binIdx + k
                if idx >= 0 && idx < bank.bins.count && bank.bins[idx] > 0.3 {
                    let amt = bank.bins[idx]
                    bank.bins[idx] = 0
                    if idx < bank.icicles.count { bank.icicles[idx] = 0 }
                    for _ in 0..<min(4, Int(amt / 2.2) + 1) {
                        splashes.append(
                            SplashParticle(
                                x: bladeX,
                                y: ledge.yTop + CGFloat.random(in: 2...10),
                                vx: snowPlow.direction * CGFloat.random(in: 65...155),
                                vy: CGFloat.random(in: 70...160),
                                radius: CGFloat.random(in: 2.0...4.2),
                                life: 0.75,
                                maxLife: 0.75,
                                isSnow: true
                            )
                        )
                    }
                }
            }
            snowBanks[ledge.id] = bank
        }

        if snowPlow.x > ledge.xEnd + 45 {
            snowPlow.active = false
        }
    }

    private func stepSleigh(dt: CGFloat) {
        guard sleigh.active else { return }
        sleigh.x += sleigh.speed * dt
        sleigh.bobPhase += dt * 3.5
        if sleigh.x > bounds.width + 220 {
            sleigh.active = false
        }
    }

    // MARK: - Rain & Storm Physics

    private func stepRain(dt: CGFloat, wind: CGFloat, mult: CGFloat, isStorm: Bool) {
        let targetCount = Int((isStorm ? 210 : 140) * mult)
        while raindrops.count < targetCount {
            raindrops.append(spawnRaindrop(randomY: raindrops.count < targetCount / 2, isStorm: isStorm))
        }
        if raindrops.count > targetCount {
            raindrops.removeLast(raindrops.count - targetCount)
        }

        let umbrellaEnabled = settings.mouseInteractionEnabled
        var umbrellaHitThisFrame = false
        let umbrellaRadius: CGFloat = 56
        let umbrellaCenterY = mousePos.y + 18

        for i in raindrops.indices {
            var d = raindrops[i]
            let prevY = d.y
            d.x += d.vx * dt
            d.y += d.vy * dt

            if umbrellaEnabled {
                let dx = d.x - mousePos.x
                let dy = d.y - umbrellaCenterY
                if dy > -6 && dy < umbrellaRadius && abs(dx) < umbrellaRadius {
                    let dist = hypot(dx, dy)
                    if dist < umbrellaRadius && dist > 1 {
                        umbrellaHitThisFrame = true
                        let side: CGFloat = dx >= 0 ? 1 : -1
                        d.x = mousePos.x + side * (umbrellaRadius + 2)
                        d.vx = side * CGFloat.random(in: 95...165)
                        d.vy *= 0.60
                        if splashes.count < 140 && Int.random(in: 0..<3) == 0 {
                            splashes.append(
                                SplashParticle(
                                    x: d.x,
                                    y: d.y,
                                    vx: side * CGFloat.random(in: 35...90),
                                    vy: CGFloat.random(in: 25...75),
                                    radius: CGFloat.random(in: 1.0...1.8),
                                    life: 0.24,
                                    maxLife: 0.24,
                                    isSnow: false
                                )
                            )
                        }
                    }
                }
            }

            var hitLedge = false
            if settings.windowPhysicsEnabled && d.depth > 0.45 && (!settings.edgeOnlyMode || isInEdgeZone(x: d.x, y: d.y)) {
                for ledge in ledges {
                    if d.x >= ledge.xStart && d.x <= ledge.xEnd && prevY >= ledge.yTop && d.y <= ledge.yTop {
                        hitLedge = true
                        if splashes.count < 160 {
                            for _ in 0..<2 {
                                splashes.append(
                                    SplashParticle(
                                        x: d.x,
                                        y: ledge.yTop + 1,
                                        vx: CGFloat.random(in: -60...60) + ledge.vx * 0.15,
                                        vy: CGFloat.random(in: 45...105),
                                        radius: CGFloat.random(in: 1.0...1.9),
                                        life: 0.28,
                                        maxLife: 0.28,
                                        isSnow: false
                                    )
                                )
                            }
                        }
                        if splashRings.count < 36 {
                            splashRings.append(
                                SplashRing(
                                    x: d.x,
                                    y: ledge.yTop + 1,
                                    radius: 2.0,
                                    maxRadius: CGFloat.random(in: 8...15),
                                    life: 0.26,
                                    maxLife: 0.26
                                )
                            )
                        }
                        if !ledge.isDock && beads.count < 44 && Int.random(in: 0..<18) == 0 {
                            beads.append(
                                WindowBead(
                                    windowId: ledge.windowId,
                                    relativeX: d.x - ledge.xStart,
                                    radius: CGFloat.random(in: 1.8...3.4),
                                    falling: false,
                                    x: d.x,
                                    y: ledge.yTop,
                                    vy: 0
                                )
                            )
                        }
                        break
                    }
                }
            }

            if hitLedge || d.y < -25 || d.x < -80 || d.x > bounds.width + 80 {
                raindrops[i] = spawnRaindrop(randomY: false, isStorm: isStorm)
            } else {
                raindrops[i] = d
            }
        }

        let targetUmbrellaAlpha: CGFloat = umbrellaHitThisFrame ? 0.68 : 0.0
        umbrellaVisualAlpha += (targetUmbrellaAlpha - umbrellaVisualAlpha) * min(1.0, dt * 6.5)
    }

    private func spawnRaindrop(randomY: Bool, isStorm: Bool) -> RainDrop {
        let depth = CGFloat.random(in: 0.38...1.0)
        var x = CGFloat.random(in: -60...(bounds.width + 60))
        if settings.edgeOnlyMode && Bool.random() {
            x = Bool.random()
                ? CGFloat.random(in: 0...(bounds.width * 0.20))
                : CGFloat.random(in: (bounds.width * 0.80)...bounds.width)
        }
        let speed = (isStorm ? CGFloat.random(in: 660...920) : CGFloat.random(in: 480...720)) * (0.65 + depth * 0.45)
        return RainDrop(
            x: x,
            y: randomY ? CGFloat.random(in: 0...max(1, bounds.height)) : bounds.height + CGFloat.random(in: 10...95),
            vx: windX * 1.65 * (0.65 + depth * 0.45) + CGFloat.random(in: -14...14),
            vy: -speed,
            length: (isStorm ? CGFloat.random(in: 24...42) : CGFloat.random(in: 18...32)) * (0.6 + depth * 0.5),
            alpha: (0.22 + depth * 0.46),
            thickness: (isStorm ? 1.5 : 1.15) * (0.65 + depth * 0.5),
            depth: depth
        )
    }

    private func stepLightning(dt: CGFloat) {
        if lightningAlpha > 0 {
            lightningAlpha = max(0, lightningAlpha - dt * 2.6)
        }
        guard settings.allowLightningFlash else { return }
        nextLightningIn -= dt
        if nextLightningIn <= 0 {
            lightningAlpha = CGFloat.random(in: 0.20...0.32)
            lightningBoltX = CGFloat.random(in: 0.15...0.85)
            nextLightningIn = CGFloat.random(in: 6.5...14.0)
        }
    }

    private func stepSplashes(dt: CGFloat) {
        var i = splashes.count - 1
        while i >= 0 {
            splashes[i].life -= dt
            splashes[i].x += splashes[i].vx * dt
            splashes[i].y += splashes[i].vy * dt
            splashes[i].vy -= (splashes[i].isSnow ? 240 : 450) * dt
            if splashes[i].life <= 0 {
                splashes.remove(at: i)
            }
            i -= 1
        }
    }

    private func stepSplashRings(dt: CGFloat) {
        var i = splashRings.count - 1
        while i >= 0 {
            splashRings[i].life -= dt
            let progress = 1.0 - max(0, splashRings[i].life / splashRings[i].maxLife)
            splashRings[i].radius = 2.0 + (splashRings[i].maxRadius - 2.0) * progress
            if splashRings[i].life <= 0 {
                splashRings.remove(at: i)
            }
            i -= 1
        }
    }

    private func stepWindowBeads(dt: CGFloat) {
        var i = beads.count - 1
        while i >= 0 {
            var b = beads[i]
            if b.falling {
                b.vy -= 480 * dt
                b.y += b.vy * dt
                if b.y < -10 {
                    beads.remove(at: i)
                } else {
                    beads[i] = b
                }
            } else if let ledge = ledges.first(where: { $0.windowId == b.windowId }) {
                b.x = ledge.xStart + b.relativeX
                b.y = ledge.yTop
                if hypot(ledge.vx, ledge.vy) > 85 || b.radius > 3.6 {
                    b.falling = true
                    b.vy = -20
                } else if activeWeather == .rain || activeWeather == .storm {
                    b.radius += dt * 0.08
                } else {
                    b.radius -= dt * 0.25
                    if b.radius <= 0.4 {
                        beads.remove(at: i)
                        i -= 1
                        continue
                    }
                }
                beads[i] = b
            } else {
                b.falling = true
                beads[i] = b
            }
            i -= 1
        }
    }

    // MARK: - Sunny Dust Motes

    private func stepDustMotes(dt: CGFloat, wind: CGFloat, mult: CGFloat) {
        let targetCount = Int(42 * mult)
        while dustMotes.count < targetCount {
            dustMotes.append(
                DustMote(
                    x: CGFloat.random(in: 0...max(1, bounds.width)),
                    y: CGFloat.random(in: (bounds.height * 0.30)...max(1, bounds.height)),
                    vx: CGFloat.random(in: -8...12),
                    vy: CGFloat.random(in: -6...6),
                    radius: CGFloat.random(in: 1.6...4.2),
                    phase: CGFloat.random(in: 0...6.28),
                    alpha: CGFloat.random(in: 0.26...0.62)
                )
            )
        }
        if dustMotes.count > targetCount {
            dustMotes.removeLast(dustMotes.count - targetCount)
        }

        let mouseSpeed = hypot(mouseVel.dx, mouseVel.dy)
        for i in dustMotes.indices {
            var m = dustMotes[i]
            m.phase += dt * 1.15
            m.vx += (sin(m.phase) * 9 + wind * 0.12 - m.vx) * dt * 1.5
            m.vy += (cos(m.phase * 0.8) * 6 - m.vy) * dt * 1.5

            if settings.mouseInteractionEnabled && mouseSpeed > 22 {
                let dx = m.x - mousePos.x
                let dy = m.y - mousePos.y
                let dist = hypot(dx, dy)
                if dist < 105 && dist > 1 {
                    let swirl = (1.0 - dist / 105.0) * min(175, mouseSpeed * 0.32)
                    m.vx += (dx / dist) * swirl * dt * 3.8 + mouseVel.dx * 0.05 * dt
                    m.vy += (dy / dist) * swirl * dt * 3.8 + mouseVel.dy * 0.05 * dt
                }
            }

            m.x += m.vx * dt
            m.y += m.vy * dt
            if m.x < -10 { m.x = bounds.width + 8 }
            if m.x > bounds.width + 10 { m.x = -8 }
            if m.y < bounds.height * 0.25 { m.y = bounds.height - 10 }
            if m.y > bounds.height + 10 { m.y = bounds.height * 0.35 }
            dustMotes[i] = m
        }
    }

    // MARK: - Wind & Seasonal Petals / Leaves

    private func stepLeaves(dt: CGFloat, wind: CGFloat, mult: CGFloat) {
        let targetCount = Int(52 * mult)
        while leaves.count < targetCount {
            leaves.append(spawnLeaf(randomPos: leaves.count < targetCount / 2))
        }
        if leaves.count > targetCount {
            leaves.removeLast(leaves.count - targetCount)
        }

        let mouseSpeed = hypot(mouseVel.dx, mouseVel.dy)
        for i in leaves.indices {
            var leaf = leaves[i]

            if let perchedId = leaf.perchedWindowId {
                if let ledge = ledges.first(where: { $0.windowId == perchedId }) {
                    leaf.x = ledge.xStart + leaf.perchedOffsetX
                    leaf.y = ledge.yTop + 4
                    leaf.perchedTime += dt
                    let distToMouse = hypot(leaf.x - mousePos.x, leaf.y - mousePos.y)
                    let shaken = hypot(ledge.vx, ledge.vy) > 60
                    let blownByCursor = settings.mouseInteractionEnabled && distToMouse < 75 && mouseSpeed > 30
                    if shaken || blownByCursor || leaf.perchedTime > 9.0 {
                        leaf.perchedWindowId = nil
                        leaf.vx = (blownByCursor ? mouseVel.dx * 0.35 : wind) + CGFloat.random(in: -35...105)
                        leaf.vy = CGFloat.random(in: 50...125)
                        leaf.angularVel = CGFloat.random(in: -6...6)
                    }
                    leaves[i] = leaf
                    continue
                } else {
                    leaf.perchedWindowId = nil
                }
            }

            leaf.flutterPhase += dt * 3.6
            leaf.flipPhase += dt * 2.8
            let prevY = leaf.y
            leaf.vx += ((wind * 0.85 + sin(leaf.flutterPhase) * 38) - leaf.vx) * dt * 1.8
            leaf.vy += (-36 + cos(leaf.flutterPhase * 1.3) * 18 - leaf.vy) * dt * 1.6
            leaf.angle += leaf.angularVel * dt

            if settings.mouseInteractionEnabled && mouseSpeed > 25 {
                let dx = leaf.x - mousePos.x
                let dy = leaf.y - mousePos.y
                let dist = hypot(dx, dy)
                if dist < 100 && dist > 1 {
                    let f = (1.0 - dist / 100.0) * min(280, mouseSpeed * 0.48)
                    leaf.vx += (dx / dist) * f * dt * 5.0 + mouseVel.dx * 0.08 * dt
                    leaf.vy += (dy / dist) * f * dt * 5.0 + 65 * dt
                    leaf.angularVel += CGFloat.random(in: -5...5) * dt
                }
            }

            leaf.x += leaf.vx * dt
            leaf.y += leaf.vy * dt

            if settings.windowPhysicsEnabled && leaf.vy < 0 && (!settings.edgeOnlyMode || isInEdgeZone(x: leaf.x, y: leaf.y)) {
                for ledge in ledges where !ledge.isDock {
                    if leaf.x >= ledge.xStart + 8 && leaf.x <= ledge.xEnd - 8 && prevY >= ledge.yTop && leaf.y <= ledge.yTop + 4 {
                        if Int.random(in: 0..<3) == 0 {
                            leaf.perchedWindowId = ledge.windowId
                            leaf.perchedOffsetX = leaf.x - ledge.xStart
                            leaf.perchedTime = 0
                            break
                        }
                    }
                }
            }

            if leaf.x > bounds.width + 45 || leaf.x < -45 || leaf.y < -35 {
                leaves[i] = spawnLeaf(randomPos: false)
            } else {
                leaves[i] = leaf
            }
        }
    }

    private func spawnLeaf(randomPos: Bool) -> LeafParticle {
        let fromLeft = windX >= 0
        let x: CGFloat = randomPos
            ? CGFloat.random(in: 0...max(1, bounds.width))
            : (Bool.random() ? CGFloat.random(in: 0...max(1, bounds.width)) : (fromLeft ? -20 : bounds.width + 20))
        let y: CGFloat = randomPos
            ? CGFloat.random(in: 0...max(1, bounds.height))
            : CGFloat.random(in: (bounds.height * 0.45)...(bounds.height + 24))
        return LeafParticle(
            x: x,
            y: y,
            vx: windX * CGFloat.random(in: 0.6...1.2),
            vy: -CGFloat.random(in: 24...54),
            size: CGFloat.random(in: 10.0...17.5),
            angle: CGFloat.random(in: 0...6.28),
            angularVel: CGFloat.random(in: -3.0...3.0),
            flipPhase: CGFloat.random(in: 0...6.28),
            flutterPhase: CGFloat.random(in: 0...6.28),
            colorIndex: Int.random(in: 0..<3),
            perchedWindowId: nil,
            perchedOffsetX: 0,
            perchedTime: 0
        )
    }

    // MARK: - Clouds, Fog & Starry Night

    private func stepClouds(dt: CGFloat, wind: CGFloat, alertMode: Bool) {
        let desired = activeWeather == .cloudy || activeWeather == .storm ? 5 : (alertMode ? 2 : 3)
        if clouds.count < desired {
            for idx in clouds.count..<desired {
                clouds.append(
                    CloudPuff(
                        x: CGFloat(idx) * (bounds.width / CGFloat(max(1, desired))) + CGFloat.random(in: -40...40),
                        y: bounds.height - CGFloat.random(in: 48...112),
                        width: CGFloat.random(in: 220...380),
                        height: CGFloat.random(in: 62...98),
                        speed: CGFloat.random(in: 6...16),
                        alpha: alertMode ? 0.36 : (activeWeather == .storm ? 0.42 : 0.25),
                        isDarkAlert: alertMode || activeWeather == .storm
                    )
                )
            }
        } else if clouds.count > desired {
            clouds.removeLast(clouds.count - desired)
        }

        let dir: CGFloat = wind >= 0 ? 1 : -1
        for i in clouds.indices {
            clouds[i].x += dir * (clouds[i].speed + abs(wind) * 0.12) * dt
            clouds[i].isDarkAlert = alertMode || activeWeather == .storm
            if clouds[i].x > bounds.width + clouds[i].width * 0.6 {
                clouds[i].x = -clouds[i].width * 0.6
            } else if clouds[i].x < -clouds[i].width * 0.6 {
                clouds[i].x = bounds.width + clouds[i].width * 0.6
            }
        }
    }

    private func stepFog(dt: CGFloat, wind: CGFloat) {
        if fogWisps.isEmpty {
            for i in 0..<8 {
                let onBottom = i < 4
                fogWisps.append(
                    FogWisp(
                        x: CGFloat.random(in: 0...max(1, bounds.width)),
                        y: onBottom ? CGFloat.random(in: 20...140) : CGFloat.random(in: (bounds.height - 150)...(bounds.height - 30)),
                        radiusX: CGFloat.random(in: 220...390),
                        radiusY: CGFloat.random(in: 80...145),
                        vx: CGFloat.random(in: 8...22) * (i % 2 == 0 ? 1 : -1),
                        baseAlpha: CGFloat.random(in: 0.14...0.24),
                        displacedAlpha: 1.0
                    )
                )
            }
        }

        for i in fogWisps.indices {
            fogWisps[i].x += (fogWisps[i].vx + wind * 0.15) * dt
            if fogWisps[i].x > bounds.width + fogWisps[i].radiusX {
                fogWisps[i].x = -fogWisps[i].radiusX
            } else if fogWisps[i].x < -fogWisps[i].radiusX {
                fogWisps[i].x = bounds.width + fogWisps[i].radiusX
            }

            if settings.mouseInteractionEnabled {
                let dist = hypot(mousePos.x - fogWisps[i].x, mousePos.y - fogWisps[i].y)
                if dist < fogWisps[i].radiusX * 0.65 {
                    fogWisps[i].displacedAlpha = max(0.12, fogWisps[i].displacedAlpha - dt * 2.0)
                } else {
                    fogWisps[i].displacedAlpha = min(1.0, fogWisps[i].displacedAlpha + dt * 0.35)
                }
            }
        }
    }

    private func stepNight(dt: CGFloat) {
        nextMeteorIn -= dt
        if nextMeteorIn <= 0 {
            shootingStars.append(
                ShootingStar(
                    x: CGFloat.random(in: (bounds.width * 0.32)...(bounds.width * 0.90)),
                    y: CGFloat.random(in: (bounds.height * 0.72)...(bounds.height * 0.95)),
                    vx: -CGFloat.random(in: 360...520),
                    vy: -CGFloat.random(in: 140...230),
                    life: 0.95,
                    maxLife: 0.95
                )
            )
            nextMeteorIn = CGFloat.random(in: 4.5...11.0)
        }

        var i = shootingStars.count - 1
        while i >= 0 {
            shootingStars[i].x += shootingStars[i].vx * dt
            shootingStars[i].y += shootingStars[i].vy * dt
            shootingStars[i].life -= dt
            if shootingStars[i].life <= 0 {
                shootingStars.remove(at: i)
            }
            i -= 1
        }
    }

    private func generateStars() {
        stars = (0..<52).map { idx in
            StarPoint(
                xNorm: CGFloat.random(in: 0.03...0.97),
                yNorm: CGFloat.random(in: 0.65...0.97),
                radius: idx < 10 ? CGFloat.random(in: 1.8...2.8) : CGFloat.random(in: 0.9...1.8),
                twinklePhase: CGFloat.random(in: 0...6.28),
                twinkleSpeed: CGFloat.random(in: 1.1...3.4),
                isBright: idx < 10
            )
        }
    }

    private func reseedAmbientElements() {
        clouds.removeAll()
        fogWisps.removeAll()
        if activeWeather == .snow {
            snowflakes.removeAll()
        } else if activeWeather == .rain || activeWeather == .storm {
            raindrops.removeAll()
        } else if activeWeather == .windLeaves {
            leaves.removeAll()
        }
    }

    private func isInEdgeZone(x: CGFloat, y: CGFloat) -> Bool {
        let edgeW = bounds.width * 0.19
        let edgeH = bounds.height * 0.16
        return x < edgeW || x > bounds.width - edgeW || y < edgeH || y > bounds.height - edgeH
    }

    // MARK: - CoreGraphics High-Craft Render Pipeline

    public func draw(in ctx: CGContext) {
        guard globalFadeAlpha > 0.01, bounds.width > 10, bounds.height > 10 else { return }

        ctx.saveGState()
        let masterAlpha = globalFadeAlpha * CGFloat(settings.intensity.alphaMultiplier)
        ctx.setAlpha(masterAlpha)

        switch activeWeather {
        case .sunny:
            drawSunlightAndRays(in: ctx, strength: 1.0)
            drawDustMotes(in: ctx)
        case .partlyCloudy:
            drawSunlightAndRays(in: ctx, strength: 0.58)
            drawClouds(in: ctx)
            drawDustMotes(in: ctx)
        case .cloudy:
            drawClouds(in: ctx)
        case .storm:
            drawClouds(in: ctx)
            if lightningAlpha > 0.01 {
                drawLightningEdgeFlash(in: ctx)
            }
        case .fog:
            drawFog(in: ctx)
        case .clearNight:
            drawNightSky(in: ctx)
        default:
            if settings.sourceMode == .live && (snapshot?.hasUpcomingRainAlert ?? false) {
                drawClouds(in: ctx)
            }
        }

        if settings.sourceMode == .live && (snapshot?.hasUpcomingRainAlert ?? false) {
            drawUpcomingRainHint(in: ctx)
        }

        if rainbowAlpha > 0.01 {
            drawRainbowArc(in: ctx, alpha: rainbowAlpha)
        }

        drawSnowBanks(in: ctx)

        if !snowflakes.isEmpty {
            drawSnowflakes(in: ctx)
        }

        if activeWeather == .rain || activeWeather == .storm || (activeWeather == .cloudy && (snapshot?.hasUpcomingRainAlert ?? false)) {
            drawRain(in: ctx)
            drawSplashRings(in: ctx)
            drawWindowBeads(in: ctx)
            if umbrellaVisualAlpha > 0.02 {
                drawCursorUmbrellaHalo(in: ctx)
            }
        }

        if activeWeather == .windLeaves {
            drawLeaves(in: ctx)
        }

        drawSplashes(in: ctx)

        if snowPlow.active {
            drawSnowPlow(in: ctx)
        }
        if sleigh.active {
            drawSleigh(in: ctx)
        }

        // Viral delight layers: window snowmen, parabolic snowballs, sun prism, click ripples & wish meteors
        if !snowmen.isEmpty {
            drawSnowmen(in: ctx)
        }
        if !snowballs.isEmpty {
            drawSnowballs(in: ctx)
        }
        if prismAlpha > 0.02 {
            drawCursorPrismSpectrum(in: ctx, alpha: prismAlpha)
        }
        if !clickRipples.isEmpty {
            drawClickRipples(in: ctx)
        }
        if !wishMeteors.isEmpty {
            drawWishMeteors(in: ctx)
        }

        ctx.restoreGState()
    }

    // MARK: - Individual High-Craft Renderers

    private func drawSunlightAndRays(in ctx: CGContext, strength: CGFloat) {
        let progress = CGFloat(snapshot?.solarProgress() ?? 0.25)
        let isGolden = snapshot?.isGoldenHour() ?? false
        let sunX = bounds.width * (0.14 + progress * 0.72)
        let sunY = bounds.height - 54 // Clear below macOS menu bar!

        let cs = CGColorSpaceCreateDeviceRGB()

        // Wide atmospheric warm bloom
        let coreCol: NSColor = isGolden
            ? NSColor(calibratedRed: 1.0, green: 0.66, blue: 0.26, alpha: 0.48 * strength)
            : NSColor(calibratedRed: 1.0, green: 0.94, blue: 0.68, alpha: 0.42 * strength)
        let midCol: NSColor = isGolden
            ? NSColor(calibratedRed: 1.0, green: 0.56, blue: 0.20, alpha: 0.16 * strength)
            : NSColor(calibratedRed: 1.0, green: 0.88, blue: 0.52, alpha: 0.13 * strength)
        let clearCol = coreCol.withAlphaComponent(0)

        if let grad = CGGradient(colorsSpace: cs, colors: [coreCol.cgColor, midCol.cgColor, clearCol.cgColor] as CFArray, locations: [0, 0.35, 1]) {
            ctx.drawRadialGradient(
                grad,
                startCenter: CGPoint(x: sunX, y: sunY),
                startRadius: 0,
                endCenter: CGPoint(x: sunX, y: sunY),
                endRadius: min(bounds.width, bounds.height) * 0.52,
                options: [.drawsBeforeStartLocation]
            )
        }

        // Feather-soft Tyndall light beams (drawn with feathered overlapping soft cones, no harsh hard edges)
        ctx.saveGState()
        let beamAngles: [CGFloat] = [-2.22, -1.96, -1.70, -1.42, -1.16, -0.92]
        for (idx, baseA) in beamAngles.enumerated() {
            let angle = baseA + sin(time * 0.32 + CGFloat(idx) * 1.1) * 0.035
            let beamLen = bounds.height * (0.58 + CGFloat(idx % 2) * 0.14)
            let pulse = 0.62 + 0.38 * sin(time * 0.55 + CGFloat(idx) * 1.5)

            for layerIdx in 0..<2 {
                let spread: CGFloat = layerIdx == 0 ? 0.075 : 0.032
                let alpha = (layerIdx == 0 ? 0.065 : 0.095) * strength * pulse
                let path = CGMutablePath()
                path.move(to: CGPoint(x: sunX, y: sunY))
                path.addLine(to: CGPoint(x: sunX + cos(angle - spread) * beamLen, y: sunY + sin(angle - spread) * beamLen))
                path.addLine(to: CGPoint(x: sunX + cos(angle + spread) * beamLen, y: sunY + sin(angle + spread) * beamLen))
                path.closeSubpath()

                ctx.saveGState()
                ctx.addPath(path)
                ctx.clip()
                let rayStart = coreCol.withAlphaComponent(alpha)
                if let rayGrad = CGGradient(colorsSpace: cs, colors: [rayStart.cgColor, clearCol.cgColor] as CFArray, locations: [0, 1]) {
                    ctx.drawLinearGradient(
                        rayGrad,
                        start: CGPoint(x: sunX, y: sunY),
                        end: CGPoint(x: sunX + cos(angle) * beamLen, y: sunY + sin(angle) * beamLen),
                        options: []
                    )
                }
                ctx.restoreGState()
            }
        }
        ctx.restoreGState()

        // Delicate cinematic lens-flare bokeh rings along diagonal opposite sun
        let centerScreen = CGPoint(x: bounds.width * 0.5, y: bounds.height * 0.5)
        let dx = centerScreen.x - sunX
        let dy = centerScreen.y - sunY
        let flareFactors: [(CGFloat, CGFloat, CGFloat)] = [(0.35, 16, 0.10), (0.62, 26, 0.07), (0.95, 12, 0.09)]
        for (f, rad, alpha) in flareFactors {
            let fx = sunX + dx * f
            let fy = sunY + dy * f
            ctx.setFillColor(coreCol.withAlphaComponent(alpha * strength).cgColor)
            ctx.fillEllipse(in: CGRect(x: fx - rad, y: fy - rad, width: rad * 2, height: rad * 2))
        }

        // Luminous gradient sun orb (replaces flat yellow circle)
        let orbR: CGFloat = settings.visualTheme == .cozyToy ? 24 : 18
        let orbInner = NSColor(calibratedRed: 1.0, green: 0.99, blue: 0.90, alpha: 0.96 * strength).cgColor
        let orbOuter = (isGolden
            ? NSColor(calibratedRed: 1.0, green: 0.68, blue: 0.24, alpha: 0.85 * strength)
            : NSColor(calibratedRed: 1.0, green: 0.88, blue: 0.36, alpha: 0.82 * strength)).cgColor
        let orbHalo = coreCol.withAlphaComponent(0).cgColor
        if let orbGrad = CGGradient(colorsSpace: cs, colors: [orbInner, orbOuter, orbHalo] as CFArray, locations: [0, 0.55, 1.0]) {
            ctx.drawRadialGradient(
                orbGrad,
                startCenter: CGPoint(x: sunX, y: sunY),
                startRadius: 0,
                endCenter: CGPoint(x: sunX, y: sunY),
                endRadius: orbR * 2.0,
                options: [.drawsBeforeStartLocation]
            )
        }

        // Warm golden sunlight rim highlight on exposed window top edges
        if settings.windowPhysicsEnabled {
            ctx.saveGState()
            ctx.setLineWidth(2.4)
            ctx.setLineCap(.round)
            let rimCol = isGolden
                ? NSColor(calibratedRed: 1.0, green: 0.74, blue: 0.34, alpha: 0.52 * strength)
                : NSColor(calibratedRed: 1.0, green: 0.95, blue: 0.72, alpha: 0.42 * strength)
            ctx.setStrokeColor(rimCol.cgColor)
            for ledge in ledges where !ledge.isDock {
                ctx.move(to: CGPoint(x: ledge.xStart + 8, y: ledge.yTop + 1))
                ctx.addLine(to: CGPoint(x: ledge.xEnd - 8, y: ledge.yTop + 1))
            }
            ctx.strokePath()
            ctx.restoreGState()
        }
    }

    private func drawDustMotes(in ctx: CGContext) {
        ctx.saveGState()
        for m in dustMotes {
            let twinkle = 0.5 + 0.5 * sin(m.phase * 1.5)
            let a = m.alpha * twinkle
            // Soft outer glow
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.93, blue: 0.65, alpha: a * 0.3).cgColor)
            ctx.fillEllipse(in: CGRect(x: m.x - m.radius * 2.0, y: m.y - m.radius * 2.0, width: m.radius * 4.0, height: m.radius * 4.0))
            // Bright dust core
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.98, blue: 0.86, alpha: a).cgColor)
            ctx.fillEllipse(in: CGRect(x: m.x - m.radius, y: m.y - m.radius, width: m.radius * 2, height: m.radius * 2))
        }
        ctx.restoreGState()
    }

    private func drawSnowBanks(in ctx: CGContext) {
        let cs = CGColorSpaceCreateDeviceRGB()
        for bank in snowBanks.values {
            guard bank.bins.count >= 2 else { continue }
            var maxH: CGFloat = 0
            for h in bank.bins { if h > maxH { maxH = h } }
            guard maxH > 0.5 else { continue }

            // 1. Batch all icicles for this bank into a single CGMutablePath (1 draw call instead of dozens)
            let iciclesPath = CGMutablePath()
            var hasIcicles = false
            for i in bank.icicles.indices where bank.icicles[i] > 1.2 {
                let ix = bank.xStart + (CGFloat(i) + 0.5) * SnowBank.binWidth
                let len = bank.icicles[i]
                let w: CGFloat = max(1.6, len * 0.28)
                iciclesPath.move(to: CGPoint(x: ix - w, y: bank.yTop + 1))
                iciclesPath.addLine(to: CGPoint(x: ix + w, y: bank.yTop + 1))
                iciclesPath.addLine(to: CGPoint(x: ix, y: bank.yTop - len))
                iciclesPath.closeSubpath()
                hasIcicles = true
            }
            if hasIcicles {
                ctx.setFillColor(NSColor(calibratedRed: 0.84, green: 0.95, blue: 1.0, alpha: 0.72).cgColor)
                ctx.addPath(iciclesPath)
                ctx.fillPath()
            }

            // 2. Plush pillowy snowdrift body
            let path = CGMutablePath()
            path.move(to: CGPoint(x: bank.xStart, y: bank.yTop - 1.5))

            for i in bank.bins.indices {
                let x = bank.xStart + (CGFloat(i) + 0.5) * SnowBank.binWidth
                let h = bank.bins[i]
                if i == 0 {
                    path.addLine(to: CGPoint(x: bank.xStart, y: bank.yTop + h * 0.4))
                }
                let prevX = i == 0 ? bank.xStart : bank.xStart + (CGFloat(i) - 0.5) * SnowBank.binWidth
                let prevH = i == 0 ? h * 0.4 : bank.bins[i - 1]
                let midX = (prevX + x) * 0.5
                let midY = bank.yTop + (prevH + h) * 0.5
                path.addQuadCurve(to: CGPoint(x: midX, y: midY), control: CGPoint(x: prevX, y: bank.yTop + prevH))
            }

            let lastH = bank.bins.last ?? 0
            path.addLine(to: CGPoint(x: bank.xEnd, y: bank.yTop + lastH * 0.4))
            path.addLine(to: CGPoint(x: bank.xEnd, y: bank.yTop - 1.5))
            path.closeSubpath()

            // Crisp soft drop-shadow strip (much faster than Gaussian setShadow on full screen!)
            ctx.saveGState()
            ctx.translateBy(x: 0, y: -2.0)
            ctx.addPath(path)
            ctx.setFillColor(NSColor(calibratedRed: 0.10, green: 0.20, blue: 0.36, alpha: 0.26).cgColor)
            ctx.fillPath()
            ctx.restoreGState()

            ctx.saveGState()
            ctx.addPath(path)
            ctx.clip()

            let topCol = NSColor(calibratedRed: 1.0, green: 1.0, blue: 1.0, alpha: 0.98).cgColor
            let midCol = NSColor(calibratedRed: 0.93, green: 0.97, blue: 1.0, alpha: 0.96).cgColor
            let botCol = NSColor(calibratedRed: 0.78, green: 0.88, blue: 0.98, alpha: 0.95).cgColor
            if let grad = CGGradient(colorsSpace: cs, colors: [botCol, midCol, topCol] as CFArray, locations: [0, 0.45, 1]) {
                ctx.drawLinearGradient(
                    grad,
                    start: CGPoint(x: bank.xStart, y: bank.yTop - 2),
                    end: CGPoint(x: bank.xStart, y: bank.yTop + maxH + 2),
                    options: []
                )
            }
            ctx.restoreGState()

            ctx.saveGState()
            ctx.addPath(path)
            ctx.setStrokeColor(NSColor(calibratedWhite: 1.0, alpha: 0.85).cgColor)
            ctx.setLineWidth(1.0)
            ctx.strokePath()
            ctx.restoreGState()
        }
    }

    private static let flakeSpriteImage: CGImage = {
        let size = 24
        let cs = CGColorSpaceCreateDeviceRGB()
        let ctx = CGContext(
            data: nil, width: size, height: size, bitsPerComponent: 8, bytesPerRow: size * 4,
            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        let center = CGPoint(x: 12, y: 12)
        let cols = [
            NSColor(calibratedWhite: 1.0, alpha: 0.98).cgColor,
            NSColor(calibratedRed: 0.95, green: 0.98, blue: 1.0, alpha: 0.85).cgColor,
            NSColor(calibratedRed: 0.90, green: 0.96, blue: 1.0, alpha: 0.20).cgColor,
            NSColor(calibratedWhite: 1.0, alpha: 0.0).cgColor
        ] as CFArray
        let grad = CGGradient(colorsSpace: cs, colors: cols, locations: [0, 0.42, 0.72, 1.0])!
        ctx.drawRadialGradient(grad, startCenter: center, startRadius: 0, endCenter: center, endRadius: 11.5, options: [.drawsBeforeStartLocation])
        return ctx.makeImage()!
    }()

    private func drawSnowflakes(in ctx: CGContext) {
        // Ultra-fast bitmap sprite blitting for soft circular snowflakes (avoids full-screen vector AA scanline rasterization!)
        let sprite = Self.flakeSpriteImage
        let crystalPath = CGMutablePath()

        ctx.saveGState()
        for f in snowflakes {
            let r = f.radius
            if f.isCrystal {
                let armLen = r * 1.35
                for arm in 0..<3 {
                    let a = f.angle + CGFloat(arm) * (.pi / 3.0)
                    let dx = cos(a) * armLen
                    let dy = sin(a) * armLen
                    crystalPath.move(to: CGPoint(x: f.x - dx, y: f.y - dy))
                    crystalPath.addLine(to: CGPoint(x: f.x + dx, y: f.y + dy))
                }
            } else {
                let d = r * 3.1
                ctx.setAlpha(f.alpha)
                ctx.draw(sprite, in: CGRect(x: f.x - d * 0.5, y: f.y - d * 0.5, width: d, height: d))
            }
        }
        ctx.setAlpha(1.0)
        if !crystalPath.isEmpty {
            ctx.setStrokeColor(NSColor(calibratedWhite: 1.0, alpha: 0.90).cgColor)
            ctx.setLineWidth(1.0)
            ctx.setLineCap(.round)
            ctx.addPath(crystalPath)
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    private func drawRain(in ctx: CGContext) {
        // Batch all rain streaks into 2 aggregate CGPaths (tails + bright tips)
        let tailPath = CGMutablePath()
        let headPath = CGMutablePath()

        for d in raindrops {
            let speed = max(1, hypot(d.vx, d.vy))
            let dx = (d.vx / speed) * d.length
            let dy = (d.vy / speed) * d.length
            let head = CGPoint(x: d.x, y: d.y)
            let tail = CGPoint(x: d.x - dx, y: d.y - dy)
            let mid = CGPoint(x: d.x - dx * 0.35, y: d.y - dy * 0.35)

            tailPath.move(to: tail)
            tailPath.addLine(to: head)
            headPath.move(to: mid)
            headPath.addLine(to: head)
        }

        ctx.saveGState()
        ctx.setLineCap(.round)
        if !tailPath.isEmpty {
            ctx.setLineWidth(1.1)
            ctx.setStrokeColor(NSColor(calibratedRed: 0.78, green: 0.91, blue: 1.0, alpha: 0.36).cgColor)
            ctx.addPath(tailPath)
            ctx.strokePath()
        }
        if !headPath.isEmpty {
            ctx.setLineWidth(1.45)
            ctx.setStrokeColor(NSColor(calibratedRed: 0.92, green: 0.97, blue: 1.0, alpha: 0.76).cgColor)
            ctx.addPath(headPath)
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    private func drawSplashRings(in ctx: CGContext) {
        ctx.saveGState()
        for r in splashRings {
            let p = max(0, r.life / r.maxLife)
            ctx.setStrokeColor(NSColor(calibratedRed: 0.84, green: 0.95, blue: 1.0, alpha: p * 0.65).cgColor)
            ctx.setLineWidth(1.2)
            let rect = CGRect(x: r.x - r.radius, y: r.y - r.radius * 0.28, width: r.radius * 2, height: r.radius * 0.56)
            ctx.strokeEllipse(in: rect)
        }
        ctx.restoreGState()
    }

    private func drawWindowBeads(in ctx: CGContext) {
        ctx.saveGState()
        for b in beads {
            let rect = CGRect(x: b.x - b.radius, y: b.y - b.radius * 0.4, width: b.radius * 2, height: b.radius * 1.55)
            ctx.setFillColor(NSColor(calibratedRed: 0.82, green: 0.93, blue: 1.0, alpha: 0.72).cgColor)
            ctx.fillEllipse(in: rect)
            ctx.setFillColor(NSColor(calibratedWhite: 1.0, alpha: 0.90).cgColor)
            ctx.fillEllipse(in: CGRect(x: b.x - b.radius * 0.45, y: b.y + b.radius * 0.25, width: b.radius * 0.55, height: b.radius * 0.45))
        }
        ctx.restoreGState()
    }

    private func drawCursorUmbrellaHalo(in ctx: CGContext) {
        ctx.saveGState()
        let r: CGFloat = 52
        let center = CGPoint(x: mousePos.x, y: mousePos.y + 18)
        ctx.setStrokeColor(NSColor(calibratedRed: 0.80, green: 0.94, blue: 1.0, alpha: umbrellaVisualAlpha * 0.75).cgColor)
        ctx.setLineWidth(2.2)
        ctx.setLineCap(.round)
        ctx.addArc(center: center, radius: r, startAngle: 0.14 * .pi, endAngle: 0.86 * .pi, clockwise: false)
        ctx.strokePath()
        ctx.restoreGState()
    }

    private func drawSplashes(in ctx: CGContext) {
        ctx.saveGState()
        for s in splashes {
            let progress = max(0, s.life / s.maxLife)
            if s.isSnow {
                ctx.setFillColor(NSColor(calibratedWhite: 1.0, alpha: progress * 0.94).cgColor)
            } else {
                ctx.setFillColor(NSColor(calibratedRed: 0.86, green: 0.95, blue: 1.0, alpha: progress * 0.78).cgColor)
            }
            ctx.fillEllipse(in: CGRect(x: s.x - s.radius, y: s.y - s.radius, width: s.radius * 2, height: s.radius * 2))
        }
        ctx.restoreGState()
    }

    private func drawLeaves(in ctx: CGContext) {
        let style = settings.leafStyle.resolved()
        let palette: [NSColor]
        switch style {
        case .sakura:
            palette = [
                NSColor(calibratedRed: 1.0, green: 0.76, blue: 0.86, alpha: 0.94),
                NSColor(calibratedRed: 1.0, green: 0.88, blue: 0.93, alpha: 0.90),
                NSColor(calibratedRed: 0.98, green: 0.62, blue: 0.76, alpha: 0.92)
            ]
        case .maple:
            palette = [
                NSColor(calibratedRed: 0.93, green: 0.28, blue: 0.18, alpha: 0.94),
                NSColor(calibratedRed: 0.98, green: 0.50, blue: 0.16, alpha: 0.94),
                NSColor(calibratedRed: 0.80, green: 0.18, blue: 0.14, alpha: 0.92)
            ]
        case .ginkgo, .auto:
            palette = [
                NSColor(calibratedRed: 0.99, green: 0.83, blue: 0.22, alpha: 0.95),
                NSColor(calibratedRed: 0.95, green: 0.72, blue: 0.16, alpha: 0.92),
                NSColor(calibratedRed: 1.0, green: 0.90, blue: 0.42, alpha: 0.92)
            ]
        }

        for leaf in leaves {
            ctx.saveGState()
            ctx.translateBy(x: leaf.x, y: leaf.y)
            ctx.rotate(by: leaf.angle)
            // 3D tumbling perspective foreshortening
            let flipScale = 0.48 + 0.52 * abs(cos(leaf.flipPhase))
            ctx.scaleBy(x: 1.0, y: flipScale)

            let s = leaf.size
            ctx.setFillColor(palette[leaf.colorIndex % palette.count].cgColor)

            let path = CGMutablePath()
            switch style {
            case .sakura:
                path.move(to: CGPoint(x: 0, y: -s * 0.55))
                path.addCurve(to: CGPoint(x: s * 0.15, y: s * 0.52), control1: CGPoint(x: s * 0.68, y: -s * 0.15), control2: CGPoint(x: s * 0.58, y: s * 0.48))
                path.addLine(to: CGPoint(x: 0, y: s * 0.30))
                path.addLine(to: CGPoint(x: -s * 0.15, y: s * 0.52))
                path.addCurve(to: CGPoint(x: 0, y: -s * 0.55), control1: CGPoint(x: -s * 0.58, y: s * 0.48), control2: CGPoint(x: -s * 0.68, y: -s * 0.15))
                path.closeSubpath()
            case .maple:
                // Iconic 5-lobe maple leaf silhouette
                path.move(to: CGPoint(x: 0, y: -s * 0.55))
                path.addLine(to: CGPoint(x: s * 0.18, y: -s * 0.25))
                path.addLine(to: CGPoint(x: s * 0.62, y: -s * 0.20))
                path.addLine(to: CGPoint(x: s * 0.34, y: s * 0.05))
                path.addLine(to: CGPoint(x: s * 0.54, y: s * 0.38))
                path.addLine(to: CGPoint(x: s * 0.18, y: s * 0.28))
                path.addLine(to: CGPoint(x: 0, y: s * 0.65))
                path.addLine(to: CGPoint(x: -s * 0.18, y: s * 0.28))
                path.addLine(to: CGPoint(x: -s * 0.54, y: s * 0.38))
                path.addLine(to: CGPoint(x: -s * 0.34, y: s * 0.05))
                path.addLine(to: CGPoint(x: -s * 0.62, y: -s * 0.20))
                path.addLine(to: CGPoint(x: -s * 0.18, y: -s * 0.25))
                path.closeSubpath()
            case .ginkgo, .auto:
                // Authentic fan-shaped ginkgo biloba leaf with center notch
                path.move(to: CGPoint(x: 0, y: -s * 0.55))
                path.addCurve(to: CGPoint(x: s * 0.65, y: s * 0.28), control1: CGPoint(x: s * 0.15, y: -s * 0.20), control2: CGPoint(x: s * 0.55, y: -s * 0.05))
                path.addQuadCurve(to: CGPoint(x: s * 0.06, y: s * 0.42), control: CGPoint(x: s * 0.38, y: s * 0.62))
                path.addLine(to: CGPoint(x: 0, y: s * 0.18))
                path.addLine(to: CGPoint(x: -s * 0.06, y: s * 0.42))
                path.addQuadCurve(to: CGPoint(x: -s * 0.65, y: s * 0.28), control: CGPoint(x: -s * 0.38, y: s * 0.62))
                path.addCurve(to: CGPoint(x: 0, y: -s * 0.55), control1: CGPoint(x: -s * 0.55, y: -s * 0.05), control2: CGPoint(x: -s * 0.15, y: -s * 0.20))
                path.closeSubpath()
            }

            ctx.addPath(path)
            ctx.fillPath()

            // Delicate central stem / midrib vein
            ctx.setStrokeColor(NSColor(calibratedWhite: 1.0, alpha: 0.32).cgColor)
            ctx.setLineWidth(0.8)
            ctx.move(to: CGPoint(x: 0, y: -s * 0.72))
            ctx.addLine(to: CGPoint(x: 0, y: s * 0.22))
            ctx.strokePath()

            ctx.restoreGState()
        }
    }

    private func drawClouds(in ctx: CGContext) {
        let cs = CGColorSpaceCreateDeviceRGB()
        for c in clouds {
            let baseColor: NSColor = c.isDarkAlert
                ? NSColor(calibratedRed: 0.40, green: 0.46, blue: 0.58, alpha: c.alpha)
                : NSColor(calibratedRed: 0.96, green: 0.98, blue: 1.0, alpha: c.alpha)
            let clear = baseColor.withAlphaComponent(0)

            let offsets: [(CGFloat, CGFloat, CGFloat)] = [
                (-c.width * 0.24, -4, c.height * 0.85),
                (-c.width * 0.08, 7, c.height * 1.1),
                (c.width * 0.10, 5, c.height * 1.05),
                (c.width * 0.26, -3, c.height * 0.80)
            ]
            for (ox, oy, rad) in offsets {
                let center = CGPoint(x: c.x + ox, y: c.y + oy)
                if let grad = CGGradient(colorsSpace: cs, colors: [baseColor.cgColor, clear.cgColor] as CFArray, locations: [0, 1]) {
                    ctx.drawRadialGradient(grad, startCenter: center, startRadius: 0, endCenter: center, endRadius: rad, options: [.drawsBeforeStartLocation])
                }
            }
        }
    }

    private func drawUpcomingRainHint(in ctx: CGContext) {
        guard let prob = snapshot?.precipitationProbabilityNextHour else { return }
        let pillWidth: CGFloat = 186
        let pillHeight: CGFloat = 28
        let rect = CGRect(x: bounds.width - pillWidth - 20, y: bounds.height - 66, width: pillWidth, height: pillHeight)

        ctx.saveGState()
        let path = CGPath(roundedRect: rect, cornerWidth: 14, cornerHeight: 14, transform: nil)
        ctx.addPath(path)
        ctx.setFillColor(NSColor(calibratedRed: 0.10, green: 0.16, blue: 0.26, alpha: 0.72).cgColor)
        ctx.fillPath()
        ctx.addPath(path)
        ctx.setStrokeColor(NSColor(calibratedRed: 0.58, green: 0.85, blue: 1.0, alpha: 0.35).cgColor)
        ctx.setLineWidth(1.0)
        ctx.strokePath()

        let text = "未来1小时有雨 · \(prob)% 记得带伞" as NSString
        let attrs: [NSAttributedString.Key: Any] = [
            .font: NSFont.systemFont(ofSize: 11.5, weight: .medium),
            .foregroundColor: NSColor(calibratedRed: 0.88, green: 0.96, blue: 1.0, alpha: 0.96)
        ]
        let size = text.size(withAttributes: attrs)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx, flipped: false)
        text.draw(at: CGPoint(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2 + 1), withAttributes: attrs)
        NSGraphicsContext.restoreGraphicsState()
        ctx.restoreGState()
    }

    private func drawFog(in ctx: CGContext) {
        let cs = CGColorSpaceCreateDeviceRGB()
        for w in fogWisps {
            let alpha = w.baseAlpha * w.displacedAlpha
            let col = NSColor(calibratedRed: 0.88, green: 0.91, blue: 0.96, alpha: alpha)
            let clear = col.withAlphaComponent(0)
            ctx.saveGState()
            ctx.translateBy(x: w.x, y: w.y)
            ctx.scaleBy(x: 1.0, y: w.radiusY / max(1, w.radiusX))
            if let grad = CGGradient(colorsSpace: cs, colors: [col.cgColor, clear.cgColor] as CFArray, locations: [0, 1]) {
                ctx.drawRadialGradient(grad, startCenter: .zero, startRadius: 0, endCenter: .zero, endRadius: w.radiusX, options: [.drawsBeforeStartLocation])
            }
            ctx.restoreGState()
        }
    }

    private func drawNightSky(in ctx: CGContext) {
        ctx.saveGState()
        for s in stars {
            let twinkle = 0.35 + 0.65 * (0.5 + 0.5 * sin(time * s.twinkleSpeed + s.twinklePhase))
            let x = s.xNorm * bounds.width
            let y = s.yNorm * bounds.height
            let a = 0.80 * twinkle
            ctx.setFillColor(NSColor(calibratedRed: 0.92, green: 0.96, blue: 1.0, alpha: a).cgColor)
            ctx.fillEllipse(in: CGRect(x: x - s.radius, y: y - s.radius, width: s.radius * 2, height: s.radius * 2))

            // 4-point star sparkle flare on hero stars
            if s.isBright {
                let arm = s.radius * 3.2 * twinkle
                ctx.setStrokeColor(NSColor(calibratedRed: 0.90, green: 0.96, blue: 1.0, alpha: a * 0.65).cgColor)
                ctx.setLineWidth(0.9)
                ctx.move(to: CGPoint(x: x - arm, y: y))
                ctx.addLine(to: CGPoint(x: x + arm, y: y))
                ctx.move(to: CGPoint(x: x, y: y - arm))
                ctx.addLine(to: CGPoint(x: x, y: y + arm))
                ctx.strokePath()
            }
        }

        // Luminous moon with subtle craters and accurate phase illumination
        let moonCenter = CGPoint(x: bounds.width - 82, y: bounds.height - 82)
        let moonR: CGFloat = 24
        let cs = CGColorSpaceCreateDeviceRGB()
        let glowCol = NSColor(calibratedRed: 0.80, green: 0.89, blue: 1.0, alpha: 0.28)
        if let grad = CGGradient(colorsSpace: cs, colors: [glowCol.cgColor, glowCol.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1]) {
            ctx.drawRadialGradient(grad, startCenter: moonCenter, startRadius: 0, endCenter: moonCenter, endRadius: moonR * 4.2, options: [.drawsBeforeStartLocation])
        }

        let phase = WeatherSnapshot.moonPhaseFraction()
        ctx.saveGState()
        ctx.addEllipse(in: CGRect(x: moonCenter.x - moonR, y: moonCenter.y - moonR, width: moonR * 2, height: moonR * 2))
        ctx.clip()

        let moonLight = NSColor(calibratedRed: 1.0, green: 0.98, blue: 0.88, alpha: 0.95).cgColor
        let moonEdge = NSColor(calibratedRed: 0.88, green: 0.86, blue: 0.74, alpha: 0.92).cgColor
        if let mGrad = CGGradient(colorsSpace: cs, colors: [moonLight, moonEdge] as CFArray, locations: [0, 1]) {
            ctx.drawRadialGradient(
                mGrad,
                startCenter: CGPoint(x: moonCenter.x - moonR * 0.25, y: moonCenter.y + moonR * 0.25),
                startRadius: 0,
                endCenter: moonCenter,
                endRadius: moonR,
                options: [.drawsBeforeStartLocation, .drawsAfterEndLocation]
            )
        }

        // Subtle lunar mare craters for realistic texture
        ctx.setFillColor(NSColor(calibratedRed: 0.76, green: 0.75, blue: 0.66, alpha: 0.35).cgColor)
        ctx.fillEllipse(in: CGRect(x: moonCenter.x - 10, y: moonCenter.y + 3, width: 9, height: 8))
        ctx.fillEllipse(in: CGRect(x: moonCenter.x + 2, y: moonCenter.y - 8, width: 11, height: 9))
        ctx.fillEllipse(in: CGRect(x: moonCenter.x - 4, y: moonCenter.y - 12, width: 6, height: 6))

        let shadowShift = CGFloat((phase - 0.5) * 2.0) * moonR * 1.9
        if abs(phase - 0.5) > 0.08 {
            ctx.setFillColor(NSColor(calibratedRed: 0.08, green: 0.11, blue: 0.20, alpha: 0.72).cgColor)
            ctx.fillEllipse(in: CGRect(x: moonCenter.x - moonR + shadowShift, y: moonCenter.y - moonR, width: moonR * 2, height: moonR * 2))
        }
        ctx.restoreGState()

        // Night constellation lines: minimal elegant chain (nearest 5 stars connected cleanly like a true constellation)
        if settings.mouseInteractionEnabled && cursorInBounds {
            var candidates: [(CGPoint, CGFloat)] = []
            for s in stars {
                let sx = s.xNorm * bounds.width
                let sy = s.yNorm * bounds.height
                let d = hypot(sx - mousePos.x, sy - mousePos.y)
                if d < 175 {
                    candidates.append((CGPoint(x: sx, y: sy), d))
                }
            }
            candidates.sort { $0.1 < $1.1 }
            let picked = Array(candidates.prefix(5))
            if picked.count >= 2 {
                ctx.saveGState()
                ctx.setLineCap(.round)
                // Build a clean minimal spanning chain from cursor through the nearest stars
                for idx in 0..<(picked.count - 1) {
                    let p1 = picked[idx].0
                    let p2 = picked[idx + 1].0
                    let d = hypot(p1.x - p2.x, p1.y - p2.y)
                    if d < 150 {
                        let alpha = (1.0 - picked[idx].1 / 175.0) * 0.58
                        ctx.setStrokeColor(NSColor(calibratedRed: 0.84, green: 0.93, blue: 1.0, alpha: alpha).cgColor)
                        ctx.setLineWidth(1.0)
                        ctx.move(to: p1)
                        ctx.addLine(to: p2)
                        ctx.strokePath()
                    }
                }
                // Highlight constellation vertices softly
                for (pt, dist) in picked {
                    let a = (1.0 - dist / 175.0) * 0.85
                    ctx.setFillColor(NSColor(calibratedRed: 0.94, green: 0.98, blue: 1.0, alpha: a).cgColor)
                    ctx.fillEllipse(in: CGRect(x: pt.x - 2.4, y: pt.y - 2.4, width: 4.8, height: 4.8))
                }
                ctx.restoreGState()
            }
        }

        // Shooting stars with glowing gradient tails
        for m in shootingStars {
            let p = max(0, m.life / m.maxLife)
            let tailLen: CGFloat = 95
            let speed = max(1, hypot(m.vx, m.vy))
            let tx = m.x - (m.vx / speed) * tailLen
            let ty = m.y - (m.vy / speed) * tailLen

            ctx.setLineCap(.round)
            ctx.setLineWidth(2.4)
            ctx.setStrokeColor(NSColor(calibratedRed: 0.90, green: 0.96, blue: 1.0, alpha: p * 0.45).cgColor)
            ctx.move(to: CGPoint(x: m.x, y: m.y))
            ctx.addLine(to: CGPoint(x: tx, y: ty))
            ctx.strokePath()

            // Bright star head
            ctx.setFillColor(NSColor(calibratedWhite: 1.0, alpha: p * 0.96).cgColor)
            ctx.fillEllipse(in: CGRect(x: m.x - 2.4, y: m.y - 2.4, width: 4.8, height: 4.8))
        }
        ctx.restoreGState()
    }

    private func drawLightningEdgeFlash(in ctx: CGContext) {
        let cs = CGColorSpaceCreateDeviceRGB()
        let col = NSColor(calibratedRed: 0.85, green: 0.92, blue: 1.0, alpha: lightningAlpha)
        if let grad = CGGradient(colorsSpace: cs, colors: [col.cgColor, col.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1]) {
            ctx.drawLinearGradient(
                grad,
                start: CGPoint(x: bounds.midX, y: bounds.height),
                end: CGPoint(x: bounds.midX, y: bounds.height * 0.45),
                options: []
            )
        }

        // Subtle forked distant lightning silhouette near top edge
        let bx = bounds.width * lightningBoltX
        let by = bounds.height - 24
        ctx.saveGState()
        ctx.setStrokeColor(NSColor(calibratedRed: 0.92, green: 0.96, blue: 1.0, alpha: min(0.85, lightningAlpha * 2.8)).cgColor)
        ctx.setLineWidth(2.0)
        ctx.setLineJoin(.round)
        ctx.move(to: CGPoint(x: bx, y: by))
        ctx.addLine(to: CGPoint(x: bx - 14, y: by - 46))
        ctx.addLine(to: CGPoint(x: bx + 8, y: by - 58))
        ctx.addLine(to: CGPoint(x: bx - 18, y: by - 122))
        ctx.strokePath()
        ctx.restoreGState()
    }

    private func drawRainbowArc(in ctx: CGContext, alpha: CGFloat) {
        let colors: [NSColor] = [
            NSColor(calibratedRed: 1.0, green: 0.35, blue: 0.35, alpha: 0.28 * alpha),
            NSColor(calibratedRed: 1.0, green: 0.65, blue: 0.25, alpha: 0.28 * alpha),
            NSColor(calibratedRed: 1.0, green: 0.92, blue: 0.35, alpha: 0.26 * alpha),
            NSColor(calibratedRed: 0.38, green: 0.86, blue: 0.55, alpha: 0.26 * alpha),
            NSColor(calibratedRed: 0.35, green: 0.72, blue: 1.0, alpha: 0.28 * alpha),
            NSColor(calibratedRed: 0.62, green: 0.46, blue: 0.98, alpha: 0.26 * alpha)
        ]
        let center = CGPoint(x: bounds.width * 0.5, y: bounds.height * 0.08)
        let baseRadius = min(bounds.width, bounds.height) * 0.82
        ctx.saveGState()
        for (idx, col) in colors.enumerated() {
            ctx.setStrokeColor(col.cgColor)
            ctx.setLineWidth(11)
            ctx.addArc(center: center, radius: baseRadius - CGFloat(idx) * 11, startAngle: 0.12 * .pi, endAngle: 0.88 * .pi, clockwise: false)
            ctx.strokePath()
        }
        ctx.restoreGState()
    }

    // MARK: - Upgraded Vector Cozy Toys

    private func drawSnowPlow(in ctx: CGContext) {
        ctx.saveGState()
        ctx.translateBy(x: snowPlow.x, y: snowPlow.y)
        ctx.scaleBy(x: 1.28, y: 1.28) // Crisp larger silhouette matching desktop scale

        // Subtle contact shadow
        ctx.setFillColor(NSColor(calibratedWhite: 0.0, alpha: 0.28).cgColor)
        ctx.fillEllipse(in: CGRect(x: -20, y: -2, width: 46, height: 5))

        // Headlight warm beam ahead of plow
        let cs = CGColorSpaceCreateDeviceRGB()
        let beamPath = CGMutablePath()
        beamPath.move(to: CGPoint(x: 14, y: 13))
        beamPath.addLine(to: CGPoint(x: 68, y: 26))
        beamPath.addLine(to: CGPoint(x: 68, y: 1))
        beamPath.closeSubpath()
        ctx.saveGState()
        ctx.addPath(beamPath)
        ctx.clip()
        let hlStart = NSColor(calibratedRed: 1.0, green: 0.94, blue: 0.65, alpha: 0.42).cgColor
        let hlEnd = NSColor(calibratedRed: 1.0, green: 0.94, blue: 0.65, alpha: 0.0).cgColor
        if let grad = CGGradient(colorsSpace: cs, colors: [hlStart, hlEnd] as CFArray, locations: [0, 1]) {
            ctx.drawLinearGradient(grad, start: CGPoint(x: 14, y: 12), end: CGPoint(x: 68, y: 12), options: [])
        }
        ctx.restoreGState()

        // Caterpillar tracks
        ctx.setFillColor(NSColor(calibratedRed: 0.16, green: 0.18, blue: 0.22, alpha: 0.98).cgColor)
        ctx.addPath(CGPath(roundedRect: CGRect(x: -19, y: 0, width: 35, height: 8.5), cornerWidth: 4.2, cornerHeight: 4.2, transform: nil))
        ctx.fillPath()

        // Rotating wheel hubs
        ctx.setFillColor(NSColor(calibratedRed: 0.78, green: 0.80, blue: 0.84, alpha: 0.96).cgColor)
        for wx in [-13, -5, 3, 11] {
            ctx.fillEllipse(in: CGRect(x: CGFloat(wx) - 2.3, y: 2.0, width: 4.6, height: 4.6))
        }

        // Red chassis & engine hood
        ctx.setFillColor(NSColor(calibratedRed: 0.88, green: 0.18, blue: 0.16, alpha: 0.98).cgColor)
        ctx.addPath(CGPath(roundedRect: CGRect(x: -19, y: 6.5, width: 33, height: 11), cornerWidth: 3, cornerHeight: 3, transform: nil))
        ctx.fillPath()
        // Metallic silver bumper stripe
        ctx.setFillColor(NSColor(calibratedWhite: 0.92, alpha: 0.85).cgColor)
        ctx.fill(CGRect(x: -17, y: 8.5, width: 29, height: 2.0))

        // Exhaust stack behind cab
        ctx.setFillColor(NSColor(calibratedWhite: 0.30, alpha: 0.95).cgColor)
        ctx.fill(CGRect(x: -14, y: 17, width: 2.8, height: 10))

        // Operator cab
        ctx.setFillColor(NSColor(calibratedRed: 0.92, green: 0.22, blue: 0.18, alpha: 0.98).cgColor)
        ctx.addPath(CGPath(roundedRect: CGRect(x: -10, y: 15.5, width: 17, height: 12), cornerWidth: 3, cornerHeight: 3, transform: nil))
        ctx.fillPath()

        // Warm lit cab window
        ctx.setFillColor(NSColor(calibratedRed: 0.84, green: 0.95, blue: 1.0, alpha: 0.95).cgColor)
        ctx.addPath(CGPath(roundedRect: CGRect(x: -6, y: 18, width: 10, height: 7.5), cornerWidth: 1.5, cornerHeight: 1.5, transform: nil))
        ctx.fillPath()

        // Pulsing amber roof beacon with glow
        let beaconAlpha = 0.55 + 0.45 * sin(time * 16)
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.78, blue: 0.18, alpha: beaconAlpha * 0.35).cgColor)
        ctx.fillEllipse(in: CGRect(x: -9, y: 24, width: 15, height: 13))
        ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.82, blue: 0.20, alpha: 0.98).cgColor)
        ctx.fillEllipse(in: CGRect(x: -4, y: 27, width: 5.5, height: 4.5))

        // Curved yellow steel plow blade
        ctx.setStrokeColor(NSColor(calibratedRed: 0.98, green: 0.76, blue: 0.16, alpha: 0.98).cgColor)
        ctx.setLineWidth(4.5)
        ctx.setLineCap(.round)
        ctx.move(to: CGPoint(x: 16, y: 1.5))
        ctx.addQuadCurve(to: CGPoint(x: 26, y: 16.5), control: CGPoint(x: 27, y: 6.5))
        ctx.strokePath()

        ctx.restoreGState()
    }

    private func drawSleigh(in ctx: CGContext) {
        ctx.saveGState()
        let bob = sin(sleigh.bobPhase) * 6.5
        ctx.translateBy(x: sleigh.x, y: sleigh.y + bob)
        ctx.scaleBy(x: 1.22, y: 1.22)

        // Stardust sparkle trail
        for k in 1...8 {
            let sx = -CGFloat(k) * 14
            let sy = sin(sleigh.bobPhase - CGFloat(k) * 0.55) * 5
            let sz = max(1.6, 4.2 - CGFloat(k) * 0.35)
            ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.93, blue: 0.62, alpha: max(0.1, 0.85 - CGFloat(k) * 0.09)).cgColor)
            ctx.fillEllipse(in: CGRect(x: sx, y: sy, width: sz, height: sz))
        }

        // Santa sleigh body + Santa hat silhouette
        ctx.setFillColor(NSColor(calibratedRed: 0.86, green: 0.16, blue: 0.18, alpha: 0.95).cgColor)
        ctx.addPath(CGPath(roundedRect: CGRect(x: -17, y: 3, width: 35, height: 12), cornerWidth: 5, cornerHeight: 5, transform: nil))
        ctx.fillPath()
        // White trim & Santa silhouette
        ctx.setFillColor(NSColor(calibratedWhite: 0.98, alpha: 0.95).cgColor)
        ctx.fillEllipse(in: CGRect(x: -5, y: 14, width: 9, height: 8))
        ctx.setFillColor(NSColor(calibratedRed: 0.88, green: 0.14, blue: 0.16, alpha: 0.95).cgColor)
        ctx.fillEllipse(in: CGRect(x: -6, y: 19, width: 9, height: 6))

        // Gold sleigh runner
        ctx.setStrokeColor(NSColor(calibratedRed: 1.0, green: 0.84, blue: 0.32, alpha: 0.98).cgColor)
        ctx.setLineWidth(2.3)
        ctx.move(to: CGPoint(x: -19, y: 0))
        ctx.addLine(to: CGPoint(x: 22, y: 0))
        ctx.addQuadCurve(to: CGPoint(x: 28, y: 7), control: CGPoint(x: 28, y: 0))
        ctx.strokePath()

        // Reins
        ctx.setStrokeColor(NSColor(calibratedWhite: 1.0, alpha: 0.50).cgColor)
        ctx.setLineWidth(1.0)
        ctx.move(to: CGPoint(x: 18, y: 9))
        ctx.addLine(to: CGPoint(x: 84, y: 13))
        ctx.strokePath()

        // Three galloping reindeer with antlers
        for rIdx in 0..<3 {
            let rx = CGFloat(38 + rIdx * 23)
            let ry = CGFloat(7 + sin(sleigh.bobPhase * 1.4 + CGFloat(rIdx) * 1.1) * 2.5)
            ctx.setFillColor(NSColor(calibratedRed: 0.58, green: 0.38, blue: 0.22, alpha: 0.95).cgColor)
            ctx.fillEllipse(in: CGRect(x: rx, y: ry, width: 13, height: 6.5))
            ctx.fillEllipse(in: CGRect(x: rx + 9.5, y: ry + 4.5, width: 6.5, height: 5))
            // Tiny antlers
            ctx.setStrokeColor(NSColor(calibratedRed: 0.82, green: 0.70, blue: 0.52, alpha: 0.9).cgColor)
            ctx.setLineWidth(1.1)
            ctx.move(to: CGPoint(x: rx + 12, y: ry + 9))
            ctx.addLine(to: CGPoint(x: rx + 10, y: ry + 14))
            ctx.move(to: CGPoint(x: rx + 12, y: ry + 9))
            ctx.addLine(to: CGPoint(x: rx + 15, y: ry + 13.5))
            ctx.strokePath()

            if rIdx == 2 {
                // Rudolph's glowing red nose
                ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.22, blue: 0.20, alpha: 0.45).cgColor)
                ctx.fillEllipse(in: CGRect(x: rx + 13, y: ry + 3.5, width: 7.5, height: 7.5))
                ctx.setFillColor(NSColor(calibratedRed: 1.0, green: 0.24, blue: 0.20, alpha: 0.98).cgColor)
                ctx.fillEllipse(in: CGRect(x: rx + 15, y: ry + 5.5, width: 3.6, height: 3.6))
            }
        }

        ctx.restoreGState()
    }

    // MARK: - Viral Delight Micro-Interaction Renderers

    private func drawSnowmen(in ctx: CGContext) {
        let scarfColors: [NSColor] = [
            NSColor(calibratedRed: 0.92, green: 0.22, blue: 0.24, alpha: 0.96),
            NSColor(calibratedRed: 0.20, green: 0.62, blue: 0.92, alpha: 0.96),
            NSColor(calibratedRed: 0.22, green: 0.74, blue: 0.46, alpha: 0.96)
        ]

        for sm in snowmen {
            ctx.saveGState()
            let pop = 1.0 - pow(1.0 - sm.popProgress, 3.0)
            let bounceScale = sm.scale * (pop < 0.85 ? pop * 1.12 : 0.95 + 0.05 * sin(sm.popProgress * .pi))
            ctx.translateBy(x: sm.x, y: sm.y)
            if sm.falling {
                ctx.rotate(by: sm.angle)
            } else {
                ctx.rotate(by: sin(sm.wobblePhase) * sm.wobbleAmplitude)
            }
            ctx.scaleBy(x: bounceScale, y: bounceScale)

            // Subtle drop shadow
            ctx.setFillColor(NSColor(calibratedWhite: 0, alpha: 0.25).cgColor)
            ctx.fillEllipse(in: CGRect(x: -12, y: -2, width: 24, height: 5))

            // Bottom body snowball
            ctx.setFillColor(NSColor(calibratedRed: 0.96, green: 0.98, blue: 1.0, alpha: 0.98).cgColor)
            ctx.fillEllipse(in: CGRect(x: -11, y: 0, width: 22, height: 20))
            // Coal buttons
            ctx.setFillColor(NSColor(calibratedWhite: 0.16, alpha: 0.95).cgColor)
            ctx.fillEllipse(in: CGRect(x: -1.4, y: 12, width: 2.8, height: 2.8))
            ctx.fillEllipse(in: CGRect(x: -1.4, y: 6.5, width: 2.8, height: 2.8))

            // Twig arms
            ctx.setStrokeColor(NSColor(calibratedRed: 0.46, green: 0.30, blue: 0.18, alpha: 0.95).cgColor)
            ctx.setLineWidth(1.6)
            ctx.setLineCap(.round)
            ctx.move(to: CGPoint(x: -9.5, y: 13))
            ctx.addLine(to: CGPoint(x: -17, y: 19))
            ctx.move(to: CGPoint(x: 9.5, y: 13))
            ctx.addLine(to: CGPoint(x: 17, y: 19))
            ctx.strokePath()

            // Head snowball
            ctx.setFillColor(NSColor(calibratedWhite: 1.0, alpha: 0.99).cgColor)
            ctx.fillEllipse(in: CGRect(x: -8, y: 17.5, width: 16, height: 15.5))

            // Colorful cozy scarf
            let scarfCol = scarfColors[sm.scarfColorIndex % scarfColors.count].cgColor
            ctx.setFillColor(scarfCol)
            ctx.addPath(CGPath(roundedRect: CGRect(x: -8.5, y: 16.5, width: 17, height: 3.8), cornerWidth: 1.8, cornerHeight: 1.8, transform: nil))
            ctx.fillPath()
            ctx.addPath(CGPath(roundedRect: CGRect(x: 3.5, y: 10.5, width: 3.8, height: 7.5), cornerWidth: 1.4, cornerHeight: 1.4, transform: nil))
            ctx.fillPath()

            // Eyes
            ctx.setFillColor(NSColor(calibratedWhite: 0.12, alpha: 0.98).cgColor)
            ctx.fillEllipse(in: CGRect(x: -4.2, y: 26, width: 2.4, height: 2.4))
            ctx.fillEllipse(in: CGRect(x: 1.8, y: 26, width: 2.4, height: 2.4))

            // Orange carrot nose
            let nose = CGMutablePath()
            nose.move(to: CGPoint(x: 0, y: 25.2))
            nose.addLine(to: CGPoint(x: 0, y: 22.8))
            nose.addLine(to: CGPoint(x: 7.5, y: 23.8))
            nose.closeSubpath()
            ctx.setFillColor(NSColor(calibratedRed: 0.98, green: 0.46, blue: 0.12, alpha: 0.98).cgColor)
            ctx.addPath(nose)
            ctx.fillPath()

            // Little winter top hat
            ctx.setFillColor(NSColor(calibratedWhite: 0.16, alpha: 0.96).cgColor)
            ctx.addPath(CGPath(roundedRect: CGRect(x: -9.5, y: 31.5, width: 19, height: 2.8), cornerWidth: 1.2, cornerHeight: 1.2, transform: nil))
            ctx.fillPath()
            ctx.addPath(CGPath(roundedRect: CGRect(x: -6.2, y: 33.5, width: 12.4, height: 8.5), cornerWidth: 1.8, cornerHeight: 1.8, transform: nil))
            ctx.fillPath()
            ctx.setFillColor(scarfCol)
            ctx.fill(CGRect(x: -6.2, y: 34.0, width: 12.4, height: 2.0))

            ctx.restoreGState()
        }
    }

    private func drawSnowballs(in ctx: CGContext) {
        ctx.saveGState()
        for b in snowballs {
            // Soft motion trail
            ctx.setStrokeColor(NSColor(calibratedWhite: 1.0, alpha: 0.35).cgColor)
            ctx.setLineWidth(b.radius * 0.9)
            ctx.setLineCap(.round)
            ctx.move(to: CGPoint(x: b.x, y: b.y))
            ctx.addLine(to: CGPoint(x: b.x - b.vx * 0.04, y: b.y - b.vy * 0.04))
            ctx.strokePath()

            // Snowball body
            ctx.setFillColor(NSColor(calibratedRed: 0.96, green: 0.98, blue: 1.0, alpha: 0.96).cgColor)
            ctx.fillEllipse(in: CGRect(x: b.x - b.radius, y: b.y - b.radius, width: b.radius * 2, height: b.radius * 2))
            ctx.setFillColor(NSColor(calibratedWhite: 1.0, alpha: 0.95).cgColor)
            ctx.fillEllipse(in: CGRect(x: b.x - b.radius * 0.45, y: b.y + b.radius * 0.1, width: b.radius * 0.65, height: b.radius * 0.65))
        }
        ctx.restoreGState()
    }

    private func drawCursorPrismSpectrum(in ctx: CGContext, alpha: CGFloat) {
        let spectrum: [NSColor] = [
            NSColor(calibratedRed: 1.0, green: 0.32, blue: 0.32, alpha: 0.24 * alpha),
            NSColor(calibratedRed: 1.0, green: 0.66, blue: 0.22, alpha: 0.24 * alpha),
            NSColor(calibratedRed: 1.0, green: 0.92, blue: 0.30, alpha: 0.22 * alpha),
            NSColor(calibratedRed: 0.34, green: 0.88, blue: 0.52, alpha: 0.22 * alpha),
            NSColor(calibratedRed: 0.34, green: 0.72, blue: 1.0, alpha: 0.24 * alpha),
            NSColor(calibratedRed: 0.68, green: 0.44, blue: 1.0, alpha: 0.22 * alpha)
        ]

        let progress = CGFloat(snapshot?.solarProgress() ?? 0.25)
        let sunX = bounds.width * (0.14 + progress * 0.72)
        let sunY = bounds.height - 54
        let baseAngle = atan2(mousePos.y - sunY, mousePos.x - sunX)

        ctx.saveGState()
        let cs = CGColorSpaceCreateDeviceRGB()
        for (idx, col) in spectrum.enumerated() {
            let offset = (CGFloat(idx) - 2.5) * 0.068
            let rayAngle = baseAngle + offset
            let len: CGFloat = 195
            let spread: CGFloat = 0.036

            let path = CGMutablePath()
            path.move(to: mousePos)
            path.addLine(to: CGPoint(x: mousePos.x + cos(rayAngle - spread) * len, y: mousePos.y + sin(rayAngle - spread) * len))
            path.addLine(to: CGPoint(x: mousePos.x + cos(rayAngle + spread) * len, y: mousePos.y + sin(rayAngle + spread) * len))
            path.closeSubpath()

            ctx.saveGState()
            ctx.addPath(path)
            ctx.clip()
            if let grad = CGGradient(colorsSpace: cs, colors: [col.withAlphaComponent(0.32 * alpha).cgColor, col.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1]) {
                ctx.drawLinearGradient(grad, start: mousePos, end: CGPoint(x: mousePos.x + cos(rayAngle) * len, y: mousePos.y + sin(rayAngle) * len), options: [])
            }
            ctx.restoreGState()
        }

        // Tiny glowing diamond sparkle at cursor refraction point
        ctx.setFillColor(NSColor(calibratedWhite: 1.0, alpha: 0.72 * alpha).cgColor)
        ctx.fillEllipse(in: CGRect(x: mousePos.x - 4, y: mousePos.y - 4, width: 8, height: 8))
        ctx.restoreGState()
    }

    private func drawClickRipples(in ctx: CGContext) {
        ctx.saveGState()
        for r in clickRipples {
            let p = max(0, r.life / r.maxLife)
            ctx.setStrokeColor(r.color.withAlphaComponent(r.color.alphaComponent * p).cgColor)
            ctx.setLineWidth(1.6)
            ctx.strokeEllipse(in: CGRect(x: r.x - r.radius, y: r.y - r.radius, width: r.radius * 2, height: r.radius * 2))
            if r.radius > 14 {
                let inner = r.radius * 0.58
                ctx.setStrokeColor(r.color.withAlphaComponent(r.color.alphaComponent * p * 0.55).cgColor)
                ctx.setLineWidth(1.0)
                ctx.strokeEllipse(in: CGRect(x: r.x - inner, y: r.y - inner, width: inner * 2, height: inner * 2))
            }
        }
        ctx.restoreGState()
    }

    private func drawWishMeteors(in ctx: CGContext) {
        ctx.saveGState()
        for m in wishMeteors {
            let p = max(0, m.life / m.maxLife)
            let tailLen: CGFloat = 130
            let speed = max(1, hypot(m.vx, m.vy))
            let tx = m.x - (m.vx / speed) * tailLen
            let ty = m.y - (m.vy / speed) * tailLen

            let col: NSColor = m.gold
                ? NSColor(calibratedRed: 1.0, green: 0.90, blue: 0.52, alpha: p * 0.85)
                : NSColor(calibratedRed: 0.86, green: 0.95, blue: 1.0, alpha: p * 0.82)

            ctx.setLineCap(.round)
            ctx.setLineWidth(3.0)
            ctx.setStrokeColor(col.withAlphaComponent(p * 0.45).cgColor)
            ctx.move(to: CGPoint(x: m.x, y: m.y))
            ctx.addLine(to: CGPoint(x: tx, y: ty))
            ctx.strokePath()

            ctx.setLineWidth(1.4)
            ctx.setStrokeColor(NSColor(calibratedWhite: 1.0, alpha: p * 0.95).cgColor)
            ctx.move(to: CGPoint(x: m.x, y: m.y))
            ctx.addLine(to: CGPoint(x: m.x - (m.vx / speed) * 45, y: m.y - (m.vy / speed) * 45))
            ctx.strokePath()

            // Glowing star head
            ctx.setFillColor(col.withAlphaComponent(p * 0.5).cgColor)
            ctx.fillEllipse(in: CGRect(x: m.x - 6, y: m.y - 6, width: 12, height: 12))
            ctx.setFillColor(NSColor(calibratedWhite: 1.0, alpha: p).cgColor)
            ctx.fillEllipse(in: CGRect(x: m.x - 2.6, y: m.y - 2.6, width: 5.2, height: 5.2))
        }
        ctx.restoreGState()
    }
}
