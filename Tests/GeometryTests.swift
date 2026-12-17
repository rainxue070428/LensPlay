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
        print("PASS: stretch, fit, fill, cursor bounds and projection on 3 displays")
    }
}
