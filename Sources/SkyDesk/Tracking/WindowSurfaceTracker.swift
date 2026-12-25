import AppKit
import CoreGraphics
import Foundation

/// A visible horizontal ledge (an exposed portion of a window's top edge or Dock top edge)
/// expressed in the target screen's local AppKit coordinates (origin at bottom-left of screen).
public struct SurfaceLedge: Equatable {
    public let id: String
    public let windowId: CGWindowID
    public let xStart: CGFloat
    public let xEnd: CGFloat
    public let yTop: CGFloat
    public let ownerFrame: CGRect
    public let vx: CGFloat
    public let vy: CGFloat
    public let isDock: Bool

    public var width: CGFloat { max(0, xEnd - xStart) }
}

public struct WindowTrackingSnapshot {
    public let ledges: [SurfaceLedge]
    public let isFullscreenAppActive: Bool
    public let dockTopY: CGFloat
}

/// Zero-permission window geometry & occlusion tracker using CoreGraphics kCGWindowBounds.
/// Never queries kCGWindowName of third-party apps so Screen Recording / Accessibility permissions are NOT required.
public final class WindowSurfaceTracker {
    private struct PreviousState {
        let frame: CGRect
        let timestamp: CFTimeInterval
    }

    private var previousFrames: [CGWindowID: PreviousState] = [:]
    private let ownPID = ProcessInfo.processInfo.processIdentifier

    public init() {}

    public func poll(for screen: NSScreen) -> WindowTrackingSnapshot {
        let now = CACurrentMediaTime()
        let screenFrame = screen.frame
        let primaryScreenHeight = NSScreen.screens.first?.frame.height ?? screenFrame.height
        let menuBarHeight = max(24, screenFrame.maxY - screen.visibleFrame.maxY)

        let dockHeight = max(0, screen.visibleFrame.minY - screenFrame.minY)
        let dockTopY: CGFloat = dockHeight >= 20 ? dockHeight : 0

        let options: CGWindowListOption = [.optionOnScreenOnly, .excludeDesktopElements]
        guard let rawList = CGWindowListCopyWindowInfo(options, kCGNullWindowID) as? [[String: Any]] else {
            return WindowTrackingSnapshot(ledges: [], isFullscreenAppActive: false, dockTopY: dockTopY)
        }

        // True macOS native fullscreen hides the menu bar (menuBarHeight < 10) OR covers full screenFrame height
        // including the menu bar strip. Maximized desktop windows stop below the menu bar and above the Dock,
        // so they must NOT falsely trigger fullscreen pause!
        var occluders: [CGRect] = []
        var ledges: [SurfaceLedge] = []
        var seenIDs = Set<CGWindowID>()
        var isFullscreen = false

        let ignoredOwners: Set<String> = [
            "Finder", "访达", "Dock", "程序坞", "Window Server", "WindowManager", "墙纸", "Wallpaper"
        ]

        for info in rawList {
            guard
                let layer = info[kCGWindowLayer as String] as? Int,
                layer == 0,
                let ownerPID = info[kCGWindowOwnerPID as String] as? pid_t,
                ownerPID != ownPID,
                let alpha = info[kCGWindowAlpha as String] as? Double,
                alpha > 0.15,
                let widNum = info[kCGWindowNumber as String] as? NSNumber,
                let boundsDict = info[kCGWindowBounds as String] as? NSDictionary,
                let quartzRect = CGRect(dictionaryRepresentation: boundsDict)
            else {
                continue
            }

            let ownerName = (info[kCGWindowOwnerName as String] as? String) ?? ""
            if ignoredOwners.contains(ownerName) { continue }

            // Filter out offscreen/sentinel/Stage-Manager mini thumbnails
            if quartzRect.origin.x > 100_000 || quartzRect.origin.y > 100_000 { continue }
            if quartzRect.width < 180 || quartzRect.height < 100 { continue }

            let appKitGlobalY = primaryScreenHeight - (quartzRect.origin.y + quartzRect.height)
            let globalRect = CGRect(
                x: quartzRect.origin.x,
                y: appKitGlobalY,
                width: quartzRect.width,
                height: quartzRect.height
            )

            let clippedGlobal = globalRect.intersection(screenFrame)
            if clippedGlobal.isNull || clippedGlobal.width < 150 || clippedGlobal.height < 80 {
                continue
            }

            let localRect = CGRect(
                x: clippedGlobal.origin.x - screenFrame.origin.x,
                y: clippedGlobal.origin.y - screenFrame.origin.y,
                width: clippedGlobal.width,
                height: clippedGlobal.height
            )

            // True fullscreen check: window covers >=99% of width AND >=99% of ENTIRE display height (including menubar)
            if localRect.width >= screenFrame.width * 0.99 && localRect.height >= screenFrame.height * 0.99 {
                isFullscreen = true
            }

            let wid = CGWindowID(widNum.uint32Value)
            seenIDs.insert(wid)

            var vx: CGFloat = 0
            var vy: CGFloat = 0
            if let prev = previousFrames[wid] {
                let dt = max(0.016, now - prev.timestamp)
                vx = (localRect.origin.x - prev.frame.origin.x) / CGFloat(dt)
                vy = (localRect.maxY - prev.frame.maxY) / CGFloat(dt)
            }
            previousFrames[wid] = PreviousState(frame: localRect, timestamp: now)

            let topY = localRect.maxY
            // Allow even maximized windows (whose top edge touches right below the menu bar) to catch snow/rain!
            // Only skip windows whose top is completely off the top of the physical display.
            let maxAllowedTopY = screenFrame.height - 2
            if topY <= maxAllowedTopY && topY > 24 {
                // If window is flush right beneath the menu bar, draw the snow ledge along its top bezel (shifted down 2pt so snow peeks cleanly below menubar)
                let isFlushUnderMenuBar = topY >= (screenFrame.height - menuBarHeight - 8)
                let effectiveYTop = isFlushUnderMenuBar ? (screenFrame.height - menuBarHeight - 4) : topY

                let visibleSegments = computeVisibleIntervals(
                    xStart: localRect.minX + 12,
                    xEnd: localRect.maxX - 12,
                    yTop: effectiveYTop,
                    occluders: occluders
                )
                for (segIdx, seg) in visibleSegments.enumerated() where (seg.1 - seg.0) >= 48 {
                    ledges.append(
                        SurfaceLedge(
                            id: "win_\(wid)_\(segIdx)",
                            windowId: wid,
                            xStart: seg.0,
                            xEnd: seg.1,
                            yTop: effectiveYTop,
                            ownerFrame: localRect,
                            vx: vx,
                            vy: vy,
                            isDock: false
                        )
                    )
                }
            }

            occluders.append(localRect)
        }

        if previousFrames.count > seenIDs.count + 16 {
            previousFrames = previousFrames.filter { seenIDs.contains($0.key) }
        }

        // Add Dock surface ledge on screens that have a visible bottom Dock, otherwise screen bottom floor ledge
        if dockTopY >= 24 {
            let dockMargin: CGFloat = screenFrame.width * 0.14
            let dockStart = dockMargin
            let dockEnd = screenFrame.width - dockMargin
            ledges.append(
                SurfaceLedge(
                    id: "dock_surface",
                    windowId: 0,
                    xStart: dockStart,
                    xEnd: dockEnd,
                    yTop: dockTopY,
                    ownerFrame: CGRect(x: dockStart, y: 0, width: dockEnd - dockStart, height: dockTopY),
                    vx: 0,
                    vy: 0,
                    isDock: true
                )
            )
        } else {
            ledges.append(
                SurfaceLedge(
                    id: "screen_floor",
                    windowId: 0,
                    xStart: 12,
                    xEnd: screenFrame.width - 12,
                    yTop: 4,
                    ownerFrame: CGRect(x: 12, y: 0, width: screenFrame.width - 24, height: 4),
                    vx: 0,
                    vy: 0,
                    isDock: true
                )
            )
        }

        return WindowTrackingSnapshot(
            ledges: ledges,
            isFullscreenAppActive: isFullscreen,
            dockTopY: dockTopY
        )
    }

    private func computeVisibleIntervals(
        xStart: CGFloat,
        xEnd: CGFloat,
        yTop: CGFloat,
        occluders: [CGRect]
    ) -> [(CGFloat, CGFloat)] {
        guard xEnd > xStart else { return [] }
        var segments: [(CGFloat, CGFloat)] = [(xStart, xEnd)]
        for rect in occluders {
            if rect.minY <= yTop + 12 && rect.maxY >= yTop - 6 {
                var next: [(CGFloat, CGFloat)] = []
                for (a, b) in segments {
                    if rect.maxX <= a || rect.minX >= b {
                        next.append((a, b))
                    } else {
                        if rect.minX > a {
                            next.append((a, rect.minX))
                        }
                        if rect.maxX < b {
                            next.append((rect.maxX, b))
                        }
                    }
                }
                segments = next
                if segments.isEmpty { break }
            }
        }
        return segments
    }
}
