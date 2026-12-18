import AppKit

/// Hit-test presses at the source window, but never transform the system's
/// movement stream. Remap motion only after it has been routed to the game.
final class PointerMapping {
    private let projection: Projection
    private let display: CGRect
    private let pid: pid_t?
    private let primaryHeight = CGDisplayBounds(CGMainDisplayID()).height
    var windowOrigins = [Int: CGPoint]()
    private var taps: [(CFMachPort, CFRunLoopSource)] = []
    private var heldButtons = Set<Int64>()
    private var ignoredButtons = Set<Int64>()
    let sourceCorrection: CGPoint
    var calibration = MouseCalibration()
    var offset: CGPoint = .zero
    var interrupted: (() -> Void)?

    init(projection:Projection, display:CGRect, pid:pid_t?, sourceCorrection: CGPoint = .zero) {
        self.projection = projection
        self.display = display
        self.pid = pid
        self.sourceCorrection = sourceCorrection
    }

    // No mouseMoved or dragged events at the session tap. Rewriting these here
    // feeds the smaller window coordinates back into subsequent physical moves.
    static let actions: [CGEventType] = [.leftMouseDown,.leftMouseUp,.rightMouseDown,.rightMouseUp,
                                          .otherMouseDown,.otherMouseUp,.scrollWheel]
    static let drags: [CGEventType] = [.leftMouseDragged,.rightMouseDragged,.otherMouseDragged]
    private static let callback: CGEventTapCallBack = { _,type,event,context in
        guard let context else { return Unmanaged.passUnretained(event) }
        let mapping = Unmanaged<PointerMapping>.fromOpaque(context).takeUnretainedValue()
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput {
            DispatchQueue.main.async { [weak mapping] in mapping?.interrupted?() }
            return Unmanaged.passUnretained(event)
        }
        guard !mapping.taps.isEmpty else { return Unmanaged.passUnretained(event) }
        if type == .mouseMoved || drags.contains(type) {
            return mapping.deliverMotion(event,type)
        }
        return mapping.route(event,type) ? Unmanaged.passUnretained(event) : nil
    }

    func start() -> Bool {
        guard taps.isEmpty else { return true }
        let context = Unmanaged.passUnretained(self).toOpaque()
        func mask(_ types:[CGEventType]) -> CGEventMask {
            types.reduce(0) { $0 | (1 << $1.rawValue) }
        }
        func install(_ port: CFMachPort?) -> Bool {
            guard let port, let source = CFMachPortCreateRunLoopSource(nil,port,0) else { return false }
            taps.append((port,source))
            CFRunLoopAddSource(CFRunLoopGetMain(),source,.commonModes)
            CGEvent.tapEnable(tap:port,enable:true)
            return CGEvent.tapIsEnabled(tap:port)
        }
        let actions = CGEvent.tapCreate(tap:.cgSessionEventTap,place:.tailAppendEventTap,
            options:.defaultTap,eventsOfInterest:mask(Self.actions),callback:Self.callback,userInfo:context)
        guard install(actions) else { stop(); return false }

        if let pid, pid > 0 {
            let motion = CGEvent.tapCreateForPid(pid:pid,place:.tailAppendEventTap,options:.defaultTap,
                eventsOfInterest:mask(Self.drags + [.mouseMoved]),callback:Self.callback,userInfo:context)
            guard install(motion) else { stop(); return false }
        }
        return true
    }

    /// At the process tap WindowServer has already filled in window-local
    /// coordinates. Setting event.location here invalidates those coordinates.
    /// Build the receiver's motion event without touching the physical cursor.
    private func deliverMotion(_ original:CGEvent,_ type:CGEventType) -> Unmanaged<CGEvent>? {
        let unchanged = Unmanaged.passUnretained(original)
        let button = original.getIntegerValueField(.mouseEventButtonNumber)
        if type != .mouseMoved {
            if ignoredButtons.contains(button) { return nil }
            guard heldButtons.contains(button) else { return unchanged }
        } else if !display.contains(original.location) { return unchanged }
        guard let input = NSEvent(cgEvent:original),
              let origin = windowOrigins[input.windowNumber] else { return unchanged }
        let local = CGPoint(x:original.location.x-display.minX,y:original.location.y-display.minY)
        let p = mappedPoint(local)
        // An NSWindow belonging to another process has no local NSWindow object.
        // AppKit serializes the supplied point relative to the primary screen.
        let point = CGPoint(x:p.x-origin.x,y:primaryHeight-(p.y-origin.y))
        guard let result = NSEvent.mouseEvent(with:input.type,location:point,modifierFlags:input.modifierFlags,
            timestamp:input.timestamp,windowNumber:input.windowNumber,context:nil,eventNumber:input.eventNumber,
            clickCount:input.clickCount,pressure:input.pressure)?.cgEvent else { return unchanged }
        result.flags = original.flags
        result.timestamp = original.timestamp
        for field in [CGEventField.mouseEventButtonNumber,.mouseEventDeltaX,.mouseEventDeltaY,
                      .mouseEventWindowUnderMousePointer,.mouseEventWindowUnderMousePointerThatCanHandleThisEvent] {
            result.setIntegerValueField(field,value:original.getIntegerValueField(field))
        }
        return Unmanaged.passRetained(result)
    }

    func mappedPoint(_ local:CGPoint) -> CGPoint {
        let adjusted = calibration.corrected(local,in:projection.destination)
        let p = projection.unproject(adjusted, sourceCorrection: sourceCorrection)
        return CGPoint(x:p.x+offset.x,y:p.y+offset.y)
    }

    func route(_ event:CGEvent,_ type:CGEventType) -> Bool {
        guard Self.actions.contains(type) else { return true }
        let pos = event.location
        let button = event.getIntegerValueField(.mouseEventButtonNumber)
        let down = type == .leftMouseDown || type == .rightMouseDown || type == .otherMouseDown
        let up = type == .leftMouseUp || type == .rightMouseUp || type == .otherMouseUp
        if up && ignoredButtons.remove(button) != nil { return false }
        let held = heldButtons.contains(button)
        if up { heldButtons.remove(button) }
        if up && !held { return true }
        guard display.contains(pos) || (up && held) else { return true }
        let local = CGPoint(x:pos.x-display.minX,y:pos.y-display.minY)
        if !projection.destination.contains(local) {
            if down { ignoredButtons.insert(button); return false }
            if type == .scrollWheel { return false }
        }
        if down { heldButtons.insert(button) }
        event.location = mappedPoint(local)
        return true
    }

    func stop() {
        for (port,source) in taps {
            CFRunLoopRemoveSource(CFRunLoopGetMain(),source,.commonModes)
            CFMachPortInvalidate(port)
        }
        taps.removeAll()
        heldButtons.removeAll()
        ignoredButtons.removeAll()
    }
    deinit { stop() }
}
