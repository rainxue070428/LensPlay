import Foundation
import CoreGraphics

@main struct GeometryTests {
    static func near(_ a:CGFloat,_ b:CGFloat) {
        precondition(abs(a-b) < 0.00001,"\(a) != \(b)")
    }
    static func main() {
        let source = CGRect(x: -1520,y:90,width:800,height:600)
        let display = CGSize(width:1920,height:1080)
        let stretch = Projection(source:source,screen:display,mode:.stretch)
        precondition(stretch.visibleSource == source)
        precondition(stretch.destination == CGRect(origin:.zero,size:display))
        let fit = Projection(source:source,screen:display,mode:.fit)
        precondition(fit.destination == CGRect(x:240,y:0,width:1440,height:1080))
        let fill = Projection(source:source,screen:display,mode:.fill)
        precondition(fill.visibleSource == CGRect(x:-1520,y:165,width:800,height:450))
        precondition(fill.uv == SIMD4<Float>(0,0.125,1,0.75))
        for size in [display,CGSize(width:1470,height:956),CGSize(width:1080,height:1920)] {
            for mode in Scaling.allCases {
                let map = Projection(source:source,screen:size,mode:mode)
                let center = map.project(CGPoint(x: source.midX,y:source.midY))
                near(center.x,size.width/2)
                near(center.y,size.height/2)
                let clamped = map.clamp(CGPoint(x:10000,y:-10000))
                near(clamped.x,map.visibleSource.maxX-1)
                near(clamped.y,map.visibleSource.minY)
                let corner = map.project(map.visibleSource.origin)
                near(corner.x,map.destination.minX)
                near(corner.y,map.destination.minY)
                for i in 0...100 {
                    let t = CGFloat(i)/100
                    let r = map.visibleSource
                    let v = map.project(CGPoint(x:r.minX+t*r.width,y:r.minY+(1-t)*r.height))
                    let reverse = map.unproject(v)
                    near(reverse.x, min(r.minX+t*r.width,r.maxX-1))
                    near(reverse.y, min(r.minY+(1-t)*r.height,r.maxY-1))
                    near(v.x,map.destination.minX+t*map.destination.width)
                    near(v.y,map.destination.minY+(1-t)*map.destination.height)
                }
            }
        }
        profiles()
        calibration()
        print("PASS: display scaling, window presets, title bars, UVs, pointer alignment and calibration")
    }

    static func profiles() {
        func auto(_ w:Int, _ h:Int, window:Bool = true) -> CGRect {
            WindowProfile.automatic.content(in:CGRect(x:-1500,y:-70,width:w,height:h),window:window,centered:false)
        }
        for (w,h) in [(640,400),(800,600),(1280,720),(1366,768),(544,416),(816,624),
                      (400,300),(2160,3840),(3440,1440),(2560,1080)] {
            let result = auto(w,h+32)
            let expected = CGRect(x:-1500,y:-38,width:w,height:h)
            precondition(result == expected)
        }
        for (w,h) in [(1280,800),(640,400),(640,480),(800,617),(800,653),(793,631),(320,253)] {
            precondition(auto(w,h) == auto(w,h,window:false))
        }
        let frame = auto(800,632,window:false)
        let classic = WindowProfile.classic
        precondition(classic.content(in:frame,window:true,centered:false) == auto(800,632))
        precondition(WindowProfile.desktop.content(in:frame,window:true,centered:false) == frame)
        for window in [true,false] {
            let centered = classic.content(in:frame,window:window,centered:window)
            near(centered.midY,frame.midY)
            near(centered.height,600)
        }
        for preset in WindowProfile.allCases {
            for centered in [true,false] {
                let crop = preset.content(in:frame,window:true,centered:centered)
                near(crop.midX,frame.midX)
                if centered && preset.isFixed { near(crop.midY,frame.midY) }
                for scaling in Scaling.allCases {
                    let map = Projection(source:frame,screen:CGSize(width:1470,height:956),mode:scaling,content:crop)
                    let r = map.visibleSource
                    let d = map.destination
                    precondition(crop.insetBy(dx:-0.001,dy:-0.001).contains(r))
                    let uv = map.uv
                    near(CGFloat(uv.x),(r.minX-frame.minX)/frame.width)
                    near(CGFloat(uv.y),(r.minY-frame.minY)/frame.height)
                    near(CGFloat(uv.z),r.width/frame.width)
                    near(CGFloat(uv.w),r.height/frame.height)
                    for i in [0.01,0.5,0.99] {
                        for j in [0.01,0.5,0.99] {
                            let aim = CGPoint(x:d.minX+i*d.width,y:d.minY+j*d.height)
                            let point = map.unproject(MouseCalibration().corrected(aim,in:d))
                            near(point.x,r.minX+i*r.width)
                            near(point.y,r.minY+j*r.height)
                        }
                    }
                }
            }
        }
    }

    static func calibration() {
        let d = CGRect(x:100,y:50,width:800,height:600)
        var c = MouseCalibration()
        c.adjust(dx:10,dy:-2,gain:false)
        c.adjust(dx:-20,dy:40,gain:true)
        precondition(c.corrected(CGPoint(x:500,y:350),in:d) == CGPoint(x:510,y:348))
        precondition(c.corrected(CGPoint(x:600,y:250),in:d) == CGPoint(x:600,y:228))
        c.adjust(dx:-5000,dy:5000,gain:false)
        c.adjust(dx:5000,dy:-5000,gain:true)
        precondition(c == MouseCalibration(x:-500,y:500,horizontal:200,vertical:25))
        let map = Projection(source:d,screen:d.size,mode:.fit)
        let edge = map.unproject(c.corrected(.zero,in:map.destination))
        near(edge.x,d.minX)
        near(edge.y,d.maxY-1)
    }
}
