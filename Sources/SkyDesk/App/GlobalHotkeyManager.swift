import Carbon
import Foundation

/// Zero-permission global hotkey manager using Carbon RegisterEventHotKey (Control + Option + W).
/// Avoids conflicting with Cmd+Shift+W (Close Window / Close All Tabs in Chrome, Safari, VS Code, Finder).
public final class GlobalHotkeyManager {
    private var hotKeyRef: EventHotKeyRef?
    private var eventHandlerRef: EventHandlerRef?
    private let onTrigger: () -> Void

    public init(onTrigger: @escaping () -> Void) {
        self.onTrigger = onTrigger
        register()
    }

    deinit {
        if let hk = hotKeyRef {
            UnregisterEventHotKey(hk)
        }
        if let eh = eventHandlerRef {
            RemoveEventHandler(eh)
        }
    }

    private func register() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )

        let selfPtr = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())

        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, userData -> OSStatus in
                guard let userData = userData else { return noErr }
                let mgr = Unmanaged<GlobalHotkeyManager>.fromOpaque(userData).takeUnretainedValue()
                DispatchQueue.main.async {
                    mgr.onTrigger()
                }
                return noErr
            },
            1,
            &eventType,
            selfPtr,
            &eventHandlerRef
        )

        let hotKeyID = EventHotKeyID(signature: OSType(0x534B5944), id: 1) // 'SKYD'
        // Key code 13 = 'W', modifiers = controlKey + optionKey (⌃⌥W, never conflicts with browser/IDE Cmd+Shift+W)
        RegisterEventHotKey(
            UInt32(kVK_ANSI_W),
            UInt32(controlKey | optionKey),
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &hotKeyRef
        )
    }
}
