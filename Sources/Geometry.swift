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
        case .raw: return "不换算点击位置，仅建议用于锁定视角"
        }
    }
}

// All coordinates here are logical points with a top-left origin.
// Source is in global Quartz space. Destination is local to the output display.
struct Projection {
    let source: CGRect
    let destination: CGRect
    let visibleSource: CGRect

    init(source capture: CGRect, screen: CGSize, mode: Scaling, content: CGRect? = nil) {
        self.source = capture
        let source = content ?? capture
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

    func unproject(_ point: CGPoint, sourceCorrection: CGPoint = .zero) -> CGPoint {
        let x = visibleSource.minX + (point.x - destination.minX) * visibleSource.width / destination.width
        let y = visibleSource.minY + (point.y - destination.minY) * visibleSource.height / destination.height
        return clamp(CGPoint(x:x+sourceCorrection.x,y:y+sourceCorrection.y))
    }

    var uv: SIMD4<Float> {
        SIMD4(Float((visibleSource.minX-source.minX)/source.width),
              Float((visibleSource.minY-source.minY)/source.height),
              Float(visibleSource.width/source.width), Float(visibleSource.height/source.height))
    }
}

/// A profile describes the content rectangle inside the captured surface.
/// Work in logical points. A preset never forces a game to a pixel resolution.
enum WindowProfile: String, CaseIterable {
    case desktop, automatic, classic, wide, retro, rpg, square, ultraHD, ultra, portrait

    var name: String {
        switch self {
        case .desktop: return "通用软件 · 整个窗口"
        case .automatic: return "游戏 · 自动识别"
        case .classic: return "经典 GAL / 演示 · 4:3"
        case .wide: return "宽屏视觉小说 · 16:9"
        case .retro: return "PC-98 / 宽屏 · 16:10"
        case .rpg: return "RPG Maker · 17:13"
        case .square: return "传统桌面 · 5:4"
        case .ultraHD: return "超宽屏 · 2560×1080"
        case .ultra: return "超宽屏 · 3440×1440"
        case .portrait: return "竖屏游戏 · 9:16"
        }
    }
    var samples: [(Int,Int)] {
        switch self {
        case .desktop, .automatic: return []
        case .classic: return [(640,480),(800,600),(1024,768),(1280,960),(1600,1200)]
        case .wide: return [(1280,720),(1600,900),(1920,1080),(960,540),(1024,576),(2560,1440),(3840,2160)]
        case .retro: return [(640,400),(1280,800),(1440,900),(1680,1050),(1920,1200),(2560,1600)]
        case .rpg: return [(544,416),(816,624)]
        case .square: return [(1280,1024)]
        case .ultraHD: return [(2560,1080)]
        case .ultra: return [(3440,1440)]
        case .portrait: return [(540,960),(720,1280),(1080,1920)]
        }
    }
    var hint: String {
        switch self {
        case .desktop: return "按实际窗口尺寸，保留工具栏和边框"
        case .automatic: return "仅点选窗口时按常见尺寸识别标题栏"
        default: return samples.prefix(3).map { "\($0.0)×\($0.1)" }.joined(separator:"  ·  ")
        }
    }
    var isFixed: Bool { !samples.isEmpty }

    /// Median of the complete five-point trials, reversed to correct the error.
    /// These are source-window points. They are independent of manual calibration.
    func pointerCorrection(for projection: Projection, scaling: Scaling, isWindow: Bool) -> CGPoint {
        guard scaling == .fit, isWindow else { return .zero }
        let window = projection.source
        let content = projection.visibleSource
        // The measurements used a 32-point top bar with the content flush at the bottom.
        guard abs(content.minY - window.minY - 32) < 1,
              abs(content.maxY - window.maxY) < 1,
              abs(content.width - window.width) < 1 else { return .zero }
        switch self {
        case .desktop: return .zero
        case .automatic: return CGPoint(x: -0.1, y: -0.7)
        case .classic: return CGPoint(x: -0.45, y: -0.7)
        case .wide: return CGPoint(x: -0.6, y: -0.8)
        case .retro: return CGPoint(x: -0.5, y: -0.2)
        case .rpg: return CGPoint(x: 0.2, y: -0.3)
        case .square: return CGPoint(x: -0.4, y: -0.6)
        case .ultraHD: return CGPoint(x: -0.5, y: -1.0)
        case .ultra: return CGPoint(x: -0.5, y: -0.9)
        case .portrait: return CGPoint(x: -0.6, y: -1.3)
        }
    }

    private static let knownSizes = (Self.allCases.flatMap(\.samples) + [(1366,768)]).flatMap { w, h in
        [0.5,1.0,2.0].map { factor in CGSize(width:CGFloat(w)*factor, height:CGFloat(h)*factor) }
    }

    func content(in frame: CGRect, window: Bool, centered: Bool) -> CGRect {
        if self == .automatic {
            guard window else { return frame }
            // Don't mistake a complete 1280x800 client for a 1280x720 one.
            let heights = Set(Self.knownSizes.filter { abs($0.width-frame.width) <= 0.5 }.map(\.height))
            if heights.contains(where: { abs($0-frame.height) <= 1 }) { return frame }
            let candidates = heights.filter { (18...52).contains(frame.height-$0) }
            guard candidates.count == 1, let h = candidates.first else { return frame }
            return CGRect(x:frame.minX,y:frame.maxY-h,width:frame.width,height:h)
        }
        guard let (w,h) = samples.first else { return frame }
        let factor = min(frame.width/CGFloat(w), frame.height/CGFloat(h))
        let width = min(frame.width, CGFloat(w)*factor)
        let height = min(frame.height, CGFloat(h)*factor)
        let y = centered || !window ? frame.midY-height/2 : frame.maxY-height
        return CGRect(x:frame.midX-width/2, y:y, width:width, height:height)
    }
}

/// Temporary corrections in output points, applied before the inverse image transform.
struct MouseCalibration: Equatable {
    var x = 0.0
    var y = 0.0
    var horizontal = 100.0
    var vertical = 100.0

    var summary: String {
        String(format:"X %+.0f   Y %+.0f pt    ·    %.1f%% × %.1f%%",x,y,horizontal,vertical)
    }
    mutating func adjust(dx:Double,dy:Double,gain:Bool) {
        if gain {
            horizontal = min(200,max(25,horizontal+dx*0.5))
            vertical = min(200,max(25,vertical+dy*0.5))
        } else {
            x = min(500,max(-500,x+dx))
            y = min(500,max(-500,y+dy))
        }
    }
    func corrected(_ point:CGPoint, in bounds:CGRect) -> CGPoint {
        CGPoint(x:bounds.midX+(point.x-bounds.midX)*(horizontal/100)+x,
                y:bounds.midY+(point.y-bounds.midY)*(vertical/100)+y)
    }
}
