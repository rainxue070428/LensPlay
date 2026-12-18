import AppKit
import Carbon.HIToolbox

struct Shortcut: Codable, Equatable {
    let code: UInt32
    let flags: UInt32
    let key: String
    static let standard = Shortcut(code: UInt32(kVK_ANSI_X), flags: UInt32(controlKey | optionKey), key: "X")
    static let backup = Shortcut(code: UInt32(kVK_ANSI_X), flags: UInt32(controlKey | optionKey | cmdKey), key: "X")
    var display: String {
        [(controlKey,"⌃"),(optionKey,"⌥"),(shiftKey,"⇧"),(cmdKey,"⌘")].reduce("") {
            $0 + (flags & UInt32($1.0) != 0 ? $1.1 : "")
        } + key
    }
    static func read(_ e: NSEvent) -> Shortcut? {
        let modifiers: [(NSEvent.ModifierFlags, Int)] = [(.control,controlKey),(.option,optionKey),(.shift,shiftKey),(.command,cmdKey)]
        let f = modifiers.reduce(UInt32(0)) { $0 | (e.modifierFlags.contains($1.0) ? UInt32($1.1) : 0) }
        let functionCodes = [122,120,99,118,96,97,98,100,101,109,103,111,105,107,113,106,64,79,80,90]
        let names = [49:"空格",36:"↩",123:"←",124:"→",125:"↓",126:"↑",51:"⌫",48:"⇥"]
        let code = Int(e.keyCode)
        let key: String
        if let i = functionCodes.firstIndex(of: code) { key = "F\(i+1)" }
        else {
            guard f & UInt32(controlKey | optionKey | cmdKey) != 0 else { return nil }
            if let name = names[code] { key = name }
            else if let chars = e.characters(byApplyingModifiers: [])?.uppercased(),
                    chars.count == 1, let v = chars.unicodeScalars.first, (33...126).contains(v.value) { key = chars }
            else { return nil }
        }
        return Shortcut(code: UInt32(code), flags: f, key: key)
    }
}

// Carbon hot keys work when the game owns keyboard focus. No global key logger.
final class ExitKeys {
    private var handler: EventHandlerRef?
    private var keys: [EventHotKeyRef] = []
    private var callbacks: [UInt32: () -> Void] = [:]
    private var nextID: UInt32 = 0
    var onExit: (() -> Void)?
    init() {
        var spec = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, data in
            guard let data, let event else { return OSStatus(eventNotHandledErr) }
            var id = EventHotKeyID()
            guard GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                                    MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr,
                  id.signature == 0x4C504C59 else { return OSStatus(eventNotHandledErr) }
            Unmanaged<ExitKeys>.fromOpaque(data).takeUnretainedValue().callbacks[id.id]?()
            return noErr
        }, 1, &spec, Unmanaged.passUnretained(self).toOpaque(), &handler)
    }
    func add(_ shortcut: Shortcut, action: (() -> Void)? = nil) -> Bool {
        guard handler != nil else { return false }
        var ref: EventHotKeyRef?
        nextID &+= 1
        let id = EventHotKeyID(signature: 0x4C504C59, id: nextID)
        guard RegisterEventHotKey(shortcut.code, shortcut.flags, id, GetApplicationEventTarget(), 0, &ref) == noErr,
              let ref else { return false }
        callbacks[nextID] = action ?? { [weak self] in self?.onExit?() }
        keys.append(ref)
        return true
    }
    func checkpoint() -> (Int, UInt32) { (keys.count, nextID) }
    func rollback(_ mark: (Int,UInt32)) {
        while keys.count > mark.0 { UnregisterEventHotKey(keys.removeLast()) }
        callbacks = callbacks.filter { $0.key <= mark.1 }
    }
    func clear() {
        for key in keys { UnregisterEventHotKey(key) }
        keys.removeAll()
        callbacks.removeAll()
    }
    deinit {
        clear()
        if let handler { RemoveEventHandler(handler) }
    }
}
