import AppKit
import ScreenCaptureKit

/// A non-activating pass-through surface. Neither the stream nor the layer draws a pointer.
final class Magnifier {
    let target: Target
    let pointer: PointerMode
    let renderer: FrameRenderer
    let overlay: NSPanel
    private let sourceCorrection: CGPoint
    private var mapping: PointerMapping?
    private var stream: SCStream?
    private var hud: LiveCalibration?
    var onMapped: ((PointerMapping, NSView) -> LiveCalibration?)?
    private var health: Timer?
    private var timeout: DispatchWorkItem?
    private var ended = false
    private var offset = CGPoint.zero
    var onEnd: ((String?) -> Void)?

    init(_ target: Target, scaling: Scaling, pointer: PointerMode, profile: WindowProfile, centered: Bool, usePresetCorrection: Bool = true) throws {
        self.target = target
        self.pointer = pointer
        let screen = target.screen
        let size = screen.frame.size
        let content = profile.content(in:target.rect,window:target.window != nil,centered:centered)
        guard content.width >= 16, content.height >= 16 else {
            throw LensError("裁切区域太小，请选取更大的范围或切回通用软件。")
        }
        let projection = Projection(source: target.rect, screen: size, mode: scaling, content: content)
        sourceCorrection = usePresetCorrection
            ? profile.pointerCorrection(for: projection, scaling: scaling, isWindow: target.window != nil)
            : .zero
        renderer = try FrameRenderer(projection: projection, size: size, scale: screen.backingScaleFactor)
        overlay = NSPanel(contentRect: screen.frame, styleMask: [.borderless,.nonactivatingPanel],
                          backing: .buffered, defer: false)
        overlay.isReleasedWhenClosed = false
        overlay.hidesOnDeactivate = false
        overlay.ignoresMouseEvents = true
        // Keep WindowServer from marking the game occluded when we cover it.
        overlay.backgroundColor = .clear
        overlay.isOpaque = false
        overlay.alphaValue = 0.996
        overlay.hasShadow = false
        overlay.level = .screenSaver
        overlay.collectionBehavior = [.fullScreenAuxiliary,.stationary,.ignoresCycle]
        overlay.setFrame(screen.frame, display: false)
        let view = NSView(frame: CGRect(origin: .zero, size: size))
        view.wantsLayer = true
        view.layer!.addSublayer(renderer.layer)
        overlay.contentView = view
        renderer.onFirst = { [weak self] in self?.present() }
        renderer.onStop = { [weak self] message in self?.onEnd?(message) }
    }

    @MainActor func start(content: SCShareableContent) async throws {
        guard !ended else { return }
        let filter: SCContentFilter
        let config = SCStreamConfiguration()
        if let window = target.window {
            filter = SCContentFilter(desktopIndependentWindow: window)
            config.ignoreShadowsSingleWindow = true
        } else {
            guard let display = content.displays.first(where: { $0.displayID == target.screen.displayID }),
                  let own = content.applications.first(where: { $0.processID == getpid() }) else {
                throw LensError("找不到选定的显示器或无法排除自身窗口，请重新选择。")
            }
            filter = SCContentFilter(display:display, excludingApplications:[own], exceptingWindows:[])
            config.sourceRect = target.rect.offsetBy(dx: -target.screen.quartz.minX, dy: -target.screen.quartz.minY)
        }
        let scale = CGFloat(filter.pointPixelScale)
        config.width = max(2, Int((target.rect.width*scale).rounded()))
        config.height = max(2, Int((target.rect.height*scale).rounded()))
        config.pixelFormat = kCVPixelFormatType_32BGRA
        config.colorSpaceName = CGColorSpace.sRGB
        config.showsCursor = false
        config.capturesAudio = false
        config.queueDepth = 3
        config.scalesToFit = true
        config.preservesAspectRatio = false
        config.minimumFrameInterval = CMTime(value:1, timescale:Int32(max(60,min(120,target.screen.maximumFramesPerSecond))))
        let s = SCStream(filter: filter, configuration:config, delegate:renderer)
        try s.addStreamOutput(renderer, type:.screen, sampleHandlerQueue:renderer.queue)
        stream = s
        let timeout = DispatchWorkItem { [weak self] in self?.onEnd?("没有收到可显示的画面，请检查录屏权限和游戏窗口。") }
        self.timeout = timeout
        DispatchQueue.main.asyncAfter(deadline:.now()+7,execute:timeout)
        try await s.startCapture()
        if ended { try? await s.stopCapture() }
    }

    private func present() {
        guard !ended else { return }
        timeout?.cancel()
        guard validate() else { return }
        if pointer == .arrow {
            let mapping = PointerMapping(projection: renderer.projection, display: target.screen.quartz,
                                         pid: target.pid, sourceCorrection: sourceCorrection)
            mapping.offset = offset
            updateOrigins(mapping,orderedWindows())
            mapping.interrupted = { [weak self] in self?.onEnd?("鼠标映射已中断，请检查辅助功能权限。") }
            guard mapping.start() else {
                onEnd?("请允许 LensPlay 使用辅助功能，或选择「游戏原生」。")
                return
            }
            self.mapping = mapping
        }
        overlay.orderFrontRegardless()
        if let mapping, let view = overlay.contentView { hud = onMapped?(mapping,view) }
        let health = Timer(timeInterval:0.25, repeats:true) { [weak self] _ in _ = self?.validate() }
        RunLoop.main.add(health, forMode:.common)
        self.health = health
    }

    private func updateOrigins(_ mapping:PointerMapping,_ list:[[String:Any]]) {
        guard let pid = target.pid else { return }
        var origins = [Int:CGPoint]()
        for entry in list where entry[kCGWindowOwnerPID as String] as? pid_t == pid {
            guard let id = entry[kCGWindowNumber as String] as? Int,
                  let origin = boundsOf(entry)?.origin else { continue }
            origins[id] = origin
        }
        mapping.windowOrigins = origins
    }

    private func validate() -> Bool {
        if target.window == nil && mapping == nil { return true }
        let list = orderedWindows()
        if let mapping { updateOrigins(mapping,list) }
        guard let window = target.window else { return true }
        guard let i = list.firstIndex(where: { ($0[kCGWindowNumber as String] as? CGWindowID) == window.windowID }),
              let frame = boundsOf(list[i]) else { onEnd?(nil); return false }
        guard abs(frame.width-target.rect.width)<1, abs(frame.height-target.rect.height)<1, target.screen.quartz.contains(frame) else {
            onEnd?("窗口大小或所在屏幕已改变，请重新选取。")
            return false
        }
        // A front window could consume a click hidden by the independent window stream.
        if list[..<i].contains(where: { entry in
            guard let level = entry[kCGWindowLayer as String] as? Int, level == 0,
                  let pid = entry[kCGWindowOwnerPID as String] as? pid_t, pid != getpid(),
                  let rect = boundsOf(entry), rect.width > 20, rect.height > 20 else { return false }
            let overlap = rect.intersection(frame)
            return overlap.width > 8 && overlap.height > 8
        }) {
            onEnd?("另一个窗口挡住了目标。请将游戏置顶，或框选区域以同时显示弹窗。")
            return false
        }
        offset = CGPoint(x: frame.minX-target.rect.minX, y: frame.minY-target.rect.minY)
        mapping?.offset = offset
        return true
    }

    func stop() {
        guard !ended else { return }
        ended = true
        hud?.stop()
        hud = nil
        mapping?.stop()
        mapping = nil
        health?.invalidate()
        timeout?.cancel()
        overlay.orderOut(nil)
        if let stream { stream.stopCapture { _ in } }
        stream = nil
    }
}
