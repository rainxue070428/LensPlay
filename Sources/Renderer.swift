import AppKit
import Metal
import ScreenCaptureKit

struct LensError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

final class FrameRenderer: NSObject, SCStreamOutput, SCStreamDelegate {
    let layer = CAMetalLayer()
    let queue = DispatchQueue(label: "LensPlay.frames", qos: .userInteractive)
    let device: MTLDevice
    let commands: MTLCommandQueue
    let pipeline: MTLRenderPipelineState
    let projection: Projection
    let viewport: MTLViewport
    private var cache: CVMetalTextureCache!
    private let slots = DispatchSemaphore(value: 2)
    private var first = true
    var onFirst: (() -> Void)?
    var onStop: ((String) -> Void)?
    private static let shader = """
    #include <metal_stdlib>
    using namespace metal;
    struct V { float4 pos [[position]]; float2 uv; };
    vertex V fullscreen(uint id [[vertex_id]], constant float4 &crop [[buffer(0)]]) {
        float2 p = float2((id << 1) & 2, id & 2);
        return {float4(p.x * 2 - 1, 1 - p.y * 2, 0, 1), crop.xy + p * crop.zw};
    }
    fragment half4 sampleGame(V v [[stage_in]], texture2d<half> frame [[texture(0)]]) {
        constexpr sampler s(coord::normalized, address::clamp_to_edge, filter::linear);
        return half4(frame.sample(s, v.uv).rgb, 1);
    }
    """

    init(projection: Projection, size: CGSize, scale: CGFloat) throws {
        guard let device = MTLCreateSystemDefaultDevice(), let commands = device.makeCommandQueue() else {
            throw LensError("无法启动 Metal 图形设备。")
        }
        self.device = device
        self.commands = commands
        self.projection = projection
        let d = projection.destination
        viewport = MTLViewport(originX: d.minX*scale, originY: d.minY*scale, width: d.width*scale, height: d.height*scale, znear: 0, zfar: 1)
        let lib = try device.makeLibrary(source: Self.shader, options: nil)
        let desc = MTLRenderPipelineDescriptor()
        desc.vertexFunction = lib.makeFunction(name: "fullscreen")
        desc.fragmentFunction = lib.makeFunction(name: "sampleGame")
        desc.colorAttachments[0].pixelFormat = .bgra8Unorm
        pipeline = try device.makeRenderPipelineState(descriptor: desc)
        super.init()
        guard CVMetalTextureCacheCreate(nil, nil, device, nil, &cache) == kCVReturnSuccess else {
            throw LensError("无法创建视频纹理缓存。")
        }
        layer.device = device
        layer.frame = CGRect(origin: .zero, size: size)
        layer.contentsScale = scale
        layer.drawableSize = CGSize(width: size.width*scale, height: size.height*scale)
        layer.colorspace = CGColorSpace(name: CGColorSpace.sRGB)
        layer.pixelFormat = .bgra8Unorm
        layer.maximumDrawableCount = 3
        layer.isOpaque = true
    }

    func stream(_ stream: SCStream, didStopWithError error: Error) {
        let message = error.localizedDescription
        DispatchQueue.main.async { self.onStop?(message) }
    }

    func stream(_ stream: SCStream, didOutputSampleBuffer sampleBuffer: CMSampleBuffer, of type: SCStreamOutputType) {
        guard type == .screen, sampleBuffer.isValid,
              let fields = CMSampleBufferGetSampleAttachmentsArray(sampleBuffer, createIfNecessary: false) as? [[SCStreamFrameInfo: Any]],
              let n = fields.first?[.status] as? Int, n == SCFrameStatus.complete.rawValue,
              let buffer = sampleBuffer.imageBuffer else { return }
        draw(buffer)
    }

    func draw(_ buffer: CVPixelBuffer) {
        guard slots.wait(timeout: .now()) == .success else { return }
        var submitted = false
        defer { if !submitted { slots.signal() } }
        var ref: CVMetalTexture?
        guard CVMetalTextureCacheCreateTextureFromImage(nil, cache, buffer, nil, .bgra8Unorm,
                  CVPixelBufferGetWidth(buffer), CVPixelBufferGetHeight(buffer), 0, &ref) == kCVReturnSuccess,
              let ref, let texture = CVMetalTextureGetTexture(ref), let drawable = layer.nextDrawable(),
              let cmd = commands.makeCommandBuffer() else { return }
        let pass = MTLRenderPassDescriptor()
        pass.colorAttachments[0].texture = drawable.texture
        pass.colorAttachments[0].loadAction = .clear
        pass.colorAttachments[0].clearColor = MTLClearColorMake(0,0,0,1)
        pass.colorAttachments[0].storeAction = .store
        guard let encoder = cmd.makeRenderCommandEncoder(descriptor: pass) else { return }
        var uv = projection.uv
        encoder.setViewport(viewport)
        encoder.setRenderPipelineState(pipeline)
        encoder.setVertexBytes(&uv, length: MemoryLayout.size(ofValue: uv), index: 0)
        encoder.setFragmentTexture(texture, index: 0)
        encoder.drawPrimitives(type: .triangle, vertexStart: 0, vertexCount: 3)
        encoder.endEncoding()
        cmd.present(drawable)
        let initial = first
        first = false
        cmd.addCompletedHandler { [self,ref,buffer] result in
            _ = withExtendedLifetime((ref,buffer)) { slots.signal() }
            if result.status == .error {
                DispatchQueue.main.async { self.onStop?("Metal 渲染中断。") }
            } else if initial {
                DispatchQueue.main.async { self.onFirst?() }
            }
        }
        submitted = true
        cmd.commit()
    }
}
