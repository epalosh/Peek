import AppKit
import Carbon

/// A system-wide keyboard shortcut. Uses the Carbon hot key API, which needs no permissions.
final class HotKey {
    private static var handlers: [UInt32: () -> Void] = [:]
    private static var installed = false
    private var ref: EventHotKeyRef?

    /// ⌘⇧6, next to the Mac's own ⌘⇧3, ⌘⇧4 and ⌘⇧5 screenshot shortcuts.
    static func commandShift6(_ handler: @escaping () -> Void) -> HotKey {
        HotKey(keyCode: UInt32(kVK_ANSI_6), modifiers: UInt32(cmdKey | shiftKey), id: 1, handler: handler)
    }

    init(keyCode: UInt32, modifiers: UInt32, id: UInt32, handler: @escaping () -> Void) {
        Self.installHandlerIfNeeded()
        Self.handlers[id] = handler
        let hotKeyID = EventHotKeyID(signature: OSType(0x5045_454B), id: id)  // 'PEEK'
        let status = RegisterEventHotKey(keyCode, modifiers, hotKeyID, GetApplicationEventTarget(), 0, &ref)
        if status != noErr { NSLog("Peek: could not register shortcut (%d)", status) }
    }

    deinit {
        if let ref { UnregisterEventHotKey(ref) }
    }

    private static func installHandlerIfNeeded() {
        guard !installed else { return }
        installed = true
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, _ in
            var id = EventHotKeyID()
            GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID),
                              nil, MemoryLayout<EventHotKeyID>.size, nil, &id)
            let handler = HotKey.handlers[id.id]
            DispatchQueue.main.async { handler?() }
            return noErr
        }, 1, &spec, nil, nil)
    }
}
