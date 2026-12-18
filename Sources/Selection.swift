import AppKit
import ScreenCaptureKit

extension NSScreen {
    var displayID: CGDirectDisplayID { (deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as! NSNumber).uint32Value }
    var quartz: CGRect { CGDisplayBounds(displayID) }
}

struct Target {
    let screen: NSScreen
    let rect: CGRect
    let window: SCWindow?
    let pid: pid_t?
}

func orderedWindows() -> [[String: Any]] {
    CGWindowListCopyWindowInfo([.optionOnScreenOnly,.excludeDesktopElements], kCGNullWindowID) as? [[String:Any]] ?? []
}

func boundsOf(_ item: [String:Any]) -> CGRect? {
    guard let dict = item[kCGWindowBounds as String] as? NSDictionary else { return nil }
    return CGRect(dictionaryRepresentation: dict)
}

final class SelectionPanel: NSPanel {
    override var canBecomeKey: Bool { true }
}

final class SelectionView: NSView {
    let screen: NSScreen
    let candidates: [SCWindow]
    let region: Bool
    let profile: WindowProfile
    let centered: Bool
    let shortcut: String
    let completion: (Target?) -> Void
    var origin: CGPoint?
    var hover: SCWindow?
    var box: CGRect?
    var error: String?
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    init(screen: NSScreen, windows: [SCWindow], region: Bool, profile: WindowProfile, centered: Bool, shortcut: String, completion: @escaping (Target?) -> Void) {
        self.screen = screen
        self.candidates = windows
        self.profile = profile
        self.centered = centered
        self.region = region
        self.shortcut = shortcut
        self.completion = completion
        super.init(frame: CGRect(origin: .zero, size: screen.frame.size))
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.activeAlways,.mouseMoved,.mouseEnteredAndExited,.inVisibleRect], owner: self))
    }
    required init?(coder: NSCoder) { fatalError() }
    override func resetCursorRects() { addCursorRect(bounds, cursor: .crosshair) }

    func local(_ frame: CGRect) -> CGRect {
        frame.offsetBy(dx: -screen.quartz.minX, dy: -screen.quartz.minY)
    }
    func update(at p: CGPoint) {
        error = nil
        if region {
            if let origin {
                let drag = CGRect(x: origin.x, y: origin.y, width: p.x-origin.x, height: p.y-origin.y).standardized
                box = drag.intersection(bounds).integral
            }
        } else {
            hover = candidates.first { local($0.frame).contains(p) }
            box = hover.map { local($0.frame) }
            if let box, !bounds.contains(box) { error = "请将整个窗口移入同一块屏幕，或改用框选区域" }
        }
        needsDisplay = true
    }

    override func mouseEntered(with event: NSEvent) { update(at: convert(event.locationInWindow, from: nil)) }
    override func mouseMoved(with event: NSEvent) { update(at: convert(event.locationInWindow, from: nil)) }
    override func mouseExited(with event: NSEvent) {
        if origin == nil { hover = nil; box = nil; needsDisplay = true }
    }
    override func mouseDown(with event: NSEvent) {
        origin = convert(event.locationInWindow, from: nil)
        update(at: origin!)
    }
    override func mouseDragged(with event: NSEvent) { update(at: convert(event.locationInWindow, from: nil)) }
    override func mouseUp(with event: NSEvent) {
        update(at: convert(event.locationInWindow, from: nil))
        origin = nil
        guard let box, error == nil, box.width >= 32, box.height >= 32 else {
            if error == nil { error = region ? "请拖出至少 32 × 32 的区域" : "这里没有可选窗口" }
            needsDisplay = true
            return
        }
        let source = box.offsetBy(dx: screen.quartz.minX, dy: screen.quartz.minY)
        let owner = hover ?? candidates.first { $0.frame.contains(CGPoint(x: source.midX, y: source.midY)) }
        completion(Target(screen: screen, rect: source, window: hover, pid: owner?.owningApplication?.processID))
    }
    override func rightMouseDown(with event: NSEvent) { completion(nil) }
    override func cancelOperation(_ sender: Any?) { completion(nil) }
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { completion(nil) } else { super.keyDown(with: event) }
    }

    override func draw(_ dirtyRect: NSRect) {
        NSColor.black.withAlphaComponent(0.43).setFill()
        bounds.fill()
        let preview = box.flatMap { $0.isEmpty ? nil : profile.content(in:$0,window:!region,centered:centered) }
        if let box = preview {
            // WindowServer routes clicks through pixels whose alpha is zero.
            NSColor.black.withAlphaComponent(0.025).setFill()
            box.fill(using: .copy)
            let path = NSBezierPath(rect: box.insetBy(dx: -1, dy: -1))
            NSColor(red: 0.35, green: 0.94, blue: 1, alpha: 1).setStroke()
            path.lineWidth = 2
            path.stroke()
            NSColor.white.setFill()
            for x in [box.minX,box.maxX] {
                for y in [box.minY,box.maxY] { NSBezierPath(ovalIn: CGRect(x:x-4,y:y-4,width:8,height:8)).fill() }
            }
        }
        let label = region ? "拖动框选，松开后放大" : (hover?.owningApplication?.applicationName ?? "点按要放大的窗口")
        let dim = preview.map { "  ·  \(Int($0.width.rounded())) × \(Int($0.height.rounded())) pt" } ?? ""
        let text = "\(error ?? (label + dim + (preview != nil && preview != box ? " · 已裁切" : "")))     |     Esc 取消     \(shortcut) 退出全屏" as NSString
        let attrs: [NSAttributedString.Key:Any] = [.font:NSFont.systemFont(ofSize:14,weight:.medium),.foregroundColor:NSColor.white]
        let size = text.size(withAttributes: attrs)
        let y = (box?.minY ?? 0) > 110 ? 56.0 : bounds.height-88
        let rect = CGRect(x: bounds.midX-size.width/2-20, y: y, width:size.width+40,height:44)
        NSColor(calibratedWhite:0.08,alpha:0.93).setFill()
        NSBezierPath(roundedRect: rect, xRadius:22,yRadius:22).fill()
        text.draw(at: CGPoint(x:rect.minX+20,y:rect.midY-size.height/2), withAttributes:attrs)
    }
}
