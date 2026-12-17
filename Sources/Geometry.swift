import Foundation
import CoreGraphics

enum Scaling: String, CaseIterable {
    case stretch, fill, fit
    var title: String {
        switch self {
        case .stretch: return "拉伸铺满"
        case .fill: return "等比铺满"
        case .fit: return "完整显示"
        }
    }
    var hint: String {
        switch self {
        case .stretch: return "保留全部画面，无黑边，比例可能改变"
        case .fill: return "保持原比例，居中裁掉超出屏幕的部分"
        case .fit: return "保持原比例，空白处以黑色填充"
        }
    }
}

enum PointerMode: String, CaseIterable {
    case arrow, raw
    var title: String {
        switch self {
        case .arrow: return "单指针映射"
        case .raw: return "游戏原生"
        }
    }
    var hint: String {
        switch self {
        case .arrow: return "将系统指针的点击位置换算回原画面"
        case .raw: return "适合游戏自绘光标或锁定视角，不限制鼠标"
        }
    }
}

// All coordinates here are logical points with a top-left origin.
// Source is in global Quartz space. Destination is local to the output display.
struct Projection {
    let source: CGRect
    let destination: CGRect
    let visibleSource: CGRect

    init(source: CGRect, screen: CGSize, mode: Scaling) {
        self.source = source
        let x = screen.width / source.width, y = screen.height / source.height
        let scale = mode == .fill ? max(x,y) : min(x,y)
        let w = mode == .stretch ? screen.width : min(screen.width, source.width * scale)
        let h = mode == .stretch ? screen.height : min(screen.height, source.height * scale)
        destination = CGRect(x: (screen.width-w)/2, y: (screen.height-h)/2, width: w, height: h)
        let cw = mode == .fill ? w / scale : source.width
        let ch = mode == .fill ? h / scale : source.height
        visibleSource = CGRect(x: source.midX-cw/2, y: source.midY-ch/2, width: cw, height: ch)
    }

    func clamp(_ p: CGPoint) -> CGPoint {
        CGPoint(x: min(max(p.x,visibleSource.minX),visibleSource.maxX-1),
                y: min(max(p.y,visibleSource.minY),visibleSource.maxY-1))
    }

    func project(_ p: CGPoint) -> CGPoint {
        CGPoint(x: destination.minX + (p.x-visibleSource.minX)*destination.width/visibleSource.width,
                y: destination.minY + (p.y-visibleSource.minY)*destination.height/visibleSource.height)
    }

    func unproject(_ point: CGPoint) -> CGPoint {
        let x = visibleSource.minX + (point.x - destination.minX) * visibleSource.width / destination.width
        let y = visibleSource.minY + (point.y - destination.minY) * visibleSource.height / destination.height
        return clamp(CGPoint(x:x,y:y))
    }

    var uv: SIMD4<Float> {
        SIMD4(Float((visibleSource.minX-source.minX)/source.width),
              Float((visibleSource.minY-source.minY)/source.height),
              Float(visibleSource.width/source.width), Float(visibleSource.height/source.height))
    }
}
