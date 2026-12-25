import AppKit
import Combine
import SwiftUI

@main
struct SkyDeskAppEntry {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory) // Menu bar app, never clutters the Dock
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var state: SkyDeskState!
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private var hotkeyManager: GlobalHotkeyManager?
    private var cancellables = Set<AnyCancellable>()
    private var eventMonitor: Any?

    func applicationDidFinishLaunching(_ notification: Notification) {
        state = SkyDeskState()

        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        if let button = statusItem.button {
            button.target = self
            button.action = #selector(togglePopover(_:))
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
            updateStatusButton()
        }

        popover = NSPopover()
        popover.contentSize = NSSize(width: 348, height: 530)
        popover.behavior = .transient
        popover.animates = true
        popover.contentViewController = NSHostingController(rootView: ControlPanelView(state: state))

        // Keep menubar temperature & weather icon live-updated
        state.objectWillChange
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                DispatchQueue.main.async {
                    self?.updateStatusButton()
                }
            }
            .store(in: &cancellables)

        // Cmd + Shift + W toggles overlay cleanly from anywhere
        hotkeyManager = GlobalHotkeyManager { [weak self] in
            Task { @MainActor in
                self?.state.toggleEnabled()
            }
        }

        // Open control popover briefly on first launch so user immediately sees where the menubar controls live
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.35) { [weak self] in
            self?.showPopover()
        }
    }

    private func updateStatusButton() {
        guard let button = statusItem?.button else { return }
        let symbolConfig = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
        if let img = NSImage(systemSymbolName: state.menuBarSymbol, accessibilityDescription: "SkyDesk")?
            .withSymbolConfiguration(symbolConfig) {
            img.isTemplate = true
            button.image = img
        }
        button.imagePosition = .imageLeading
        button.title = " " + state.menuBarTitle
    }

    @objc private func togglePopover(_ sender: AnyObject?) {
        if let event = NSApp.currentEvent, event.type == .rightMouseUp {
            let menu = NSMenu()
            let toggleItem = NSMenuItem(
                title: state.settings.isEnabled ? "暂停桌面天气 (⌃⌥W)" : "开启桌面天气 (⌃⌥W)",
                action: #selector(menuToggleEnabled),
                keyEquivalent: ""
            )
            toggleItem.target = self
            menu.addItem(toggleItem)

            let plowItem = NSMenuItem(title: "召唤铲雪车", action: #selector(menuTriggerPlow), keyEquivalent: "")
            plowItem.target = self
            menu.addItem(plowItem)

            let gustItem = NSMenuItem(title: "吹一阵大风", action: #selector(menuTriggerGust), keyEquivalent: "")
            gustItem.target = self
            menu.addItem(gustItem)

            let refreshItem = NSMenuItem(title: "刷新实况天气", action: #selector(menuRefreshWeather), keyEquivalent: "")
            refreshItem.target = self
            menu.addItem(refreshItem)

            menu.addItem(NSMenuItem.separator())
            let quitItem = NSMenuItem(title: "退出 SkyDesk", action: #selector(menuQuit), keyEquivalent: "q")
            quitItem.target = self
            menu.addItem(quitItem)

            statusItem.menu = menu
            statusItem.button?.performClick(nil)
            statusItem.menu = nil
            return
        }
        if popover.isShown {
            popover.performClose(sender)
        } else {
            showPopover()
        }
    }

    private func showPopover() {
        guard let button = statusItem.button else { return }
        NSApp.activate(ignoringOtherApps: true)
        popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
        popover.contentViewController?.view.window?.makeKey()
    }

    @objc private func menuToggleEnabled() { state.toggleEnabled() }
    @objc private func menuTriggerPlow() { state.triggerSnowPlow() }
    @objc private func menuTriggerGust() { state.triggerGust() }
    @objc private func menuRefreshWeather() { Task { await state.refreshAllWeather() } }
    @objc private func menuQuit() { NSApplication.shared.terminate(nil) }
}
