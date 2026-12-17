import AppKit

/// Route mouse events before WindowServer hit-testing. The visible pointer stays in
/// physical display coordinates. Keyboard events are not part of this event mask.
final class PointerMapping {
    private let projection: Projection
    private let display: CGRect
    private var port: CFMachPort?
    private var source: CFRunLoopSource?
    private var last: CGPoint?
    private var generation = 0
    private var heldButtons = Set<Int64>()
    private var ignoredButtons = Set<Int64>()
    var offset: CGPoint = .zero
    var interrupted: (() -> Void)?

    init(projection:Projection, display:CGRect) {
        self.projection = projection
        self.display = display
    }

    func start() -> Bool {
        let types: [CGEventType] = [.mouseMoved,.leftMouseDown,.leftMouseUp,.rightMouseDown,.rightMouseUp,
                                    .otherMouseDown,.otherMouseUp,.leftMouseDragged,.rightMouseDragged,
                                    .otherMouseDragged,.scrollWheel]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << $1.rawValue) }
        guard let port = CGEvent.tapCreate(tap:.cgSessionEventTap, place:.tailAppendEventTap,
                    options:.defaultTap,eventsOfInterest:mask,callback:{ _,type,event,context in
            guard let context else { return Unmanaged.passUnretained(event) }
            let mapping = Unmanaged<PointerMapping>.fromOpaque(context).takeUnretainedValue()
            if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
                DispatchQueue.main.async { [weak mapping] in mapping?.interrupted?() }
                return Unmanaged.passUnretained(event)
            }
            return mapping.route(event,type) ? Unmanaged.passUnretained(event) : nil
        }, userInfo:Unmanaged.passUnretained(self).toOpaque()) else { return false }
        self.port = port
        source = CFMachPortCreateRunLoopSource(nil,port,0)
        CFRunLoopAddSource(CFRunLoopGetMain(),source,.commonModes)
        CGEvent.tapEnable(tap:port,enable:true)
        return true
    }

    private func route(_ event:CGEvent,_ type:CGEventType) -> Bool {
        guard port != nil else { return true }
        let pos = event.location
        let button = event.getIntegerValueField(.mouseEventButtonNumber)
        let down = type == .leftMouseDown || type == .rightMouseDown || type == .otherMouseDown
        let up = type == .leftMouseUp || type == .rightMouseUp || type == .otherMouseUp
        let drag = type == .leftMouseDragged || type == .rightMouseDragged || type == .otherMouseDragged
        if up && ignoredButtons.remove(button) != nil { return false }
        if drag && ignoredButtons.contains(button) { return false }
        let held = heldButtons.contains(button)
        if up { heldButtons.remove(button) }
        guard display.contains(pos) || ((drag || up) && held) else {
            generation &+= 1
            last = nil
            return true
        }
        let local = CGPoint(x:pos.x-display.minX,y:pos.y-display.minY)
        if !projection.destination.contains(local) {
            if down { ignoredButtons.insert(button); return false }
            if type == .scrollWheel { return false }
        }
        if down { heldButtons.insert(button) }
        let p = projection.unproject(local)
        let mapped = CGPoint(x:p.x+offset.x,y:p.y+offset.y)
        last = mapped
        event.location = mapped
        // Mouse movement updates the hardware position as well as the event. Restore
        // only that position after delivery, without posting a second mouse event.
        generation &+= 1
        guard type == .mouseMoved || drag else { return true }
        let id = generation
        DispatchQueue.main.async { [weak self] in
            guard let self, self.port != nil, id == self.generation else { return }
            CGWarpMouseCursorPosition(pos)
        }
        return true
    }

    func stop() {
        if let source { CFRunLoopRemoveSource(CFRunLoopGetMain(),source,.commonModes) }
        if let port { CFMachPortInvalidate(port) }
        port = nil
        source = nil
        if let last { CGWarpMouseCursorPosition(last) }
    }
    deinit { if port != nil { stop() } }
}
