import AppKit

/// In-memory events only. These tests require no global tap or TCC access.
@main struct PointerMappingTests {
    static func event(_ type:CGEventType, _ location:CGPoint) -> CGEvent {
        CGEvent(mouseEventSource:nil,mouseType:type,mouseCursorPosition:location,mouseButton:.left)!
    }
    static func checkProfileCorrections() {
        let display = CGRect(x: 0, y: 0, width: 1470, height: 956)
        let trials: [(WindowProfile, Int, Int, Double, Double)] = [
            (.desktop, 760, 510, 0, 0),
            (.automatic, 800, 600, -0.1, -0.7),
            (.classic, 640, 480, -0.45, -0.7),
            (.wide, 960, 540, -0.6, -0.8),
            (.retro, 640, 400, -0.5, -0.2),
            (.rpg, 544, 416, 0.2, -0.3),
            (.square, 600, 480, -0.4, -0.6),
            (.ultraHD, 1024, 432, -0.5, -1),
            (.ultra, 860, 360, -0.5, -0.9),
            (.portrait, 360, 640, -0.6, -1.3),
        ]
        precondition(trials.map { $0.0 } == WindowProfile.allCases)
        for (profile, width, height, dx, dy) in trials {
            let capture = CGRect(x: 50, y: 60, width: width, height: height + 32)
            let content = profile.content(in: capture, window: true, centered: false)
            let projection = Projection(source: capture, screen: display.size, mode: .fit, content: content)
            let correction = profile.pointerCorrection(for: projection, scaling: .fit, isWindow: true)
            precondition(correction == CGPoint(x: dx, y: dy))
            precondition(profile.pointerCorrection(for: projection, scaling: .stretch, isWindow: true) == .zero)
            precondition(profile.pointerCorrection(for: projection, scaling: .fill, isWindow: true) == .zero)
            precondition(profile.pointerCorrection(for: projection, scaling: .fit, isWindow: false) == .zero)
            let uncropped = Projection(source: capture, screen: display.size, mode: .fit)
            precondition(profile.pointerCorrection(for: uncropped, scaling: .fit, isWindow: true) == .zero)
            if profile.isFixed {
                let centered = profile.content(in: capture, window: true, centered: true)
                let centerMap = Projection(source: capture, screen: display.size, mode: .fit, content: centered)
                precondition(profile.pointerCorrection(for: centerMap, scaling: .fit, isWindow: true) == .zero)
            }

            let mapping = PointerMapping(projection: projection, display: display, pid: nil,
                                         sourceCorrection: correction)
            mapping.calibration = MouseCalibration(x: 3, y: -2)
            let click = CGPoint(x: display.midX, y: display.midY)
            let adjusted = mapping.calibration.corrected(click, in: projection.destination)
            let baseline = projection.unproject(adjusted)
            let expected = CGPoint(x: baseline.x + dx, y: baseline.y + dy)
            for type in [CGEventType.leftMouseDown, .leftMouseUp] {
                let e = event(type, click)
                precondition(mapping.route(e, type))
                precondition(hypot(e.location.x - expected.x, e.location.y - expected.y) < 0.001)
            }
            let first = mapping.mappedPoint(CGPoint(x: projection.destination.minX, y: projection.destination.minY))
            precondition(projection.visibleSource.insetBy(dx: -0.001, dy: -0.001).contains(first))
        }
        print("PASS: profile corrections, eligibility, click routing and stacking with temporary calibration")
    }

    static func main() {
        checkProfileCorrections()
        let display = CGRect(x:-1470,y:-80,width:1470,height:956)
        let source = CGRect(x:-1150,y:130,width:800,height:600)
        let motion = PointerMapping.drags + [.mouseMoved]
        precondition(Set(motion.map(\.rawValue)).isDisjoint(with:PointerMapping.actions.map(\.rawValue)))
        for mode in Scaling.allCases {
            let projection = Projection(source:source,screen:display.size,mode:mode)
            let m = PointerMapping(projection:projection,display:display,pid:nil)
            m.calibration = MouseCalibration(x:3,y:-7,horizontal:98,vertical:101)
            m.offset = CGPoint(x:-1,y:2)
            let start = CGPoint(x:display.midX,y:display.midY)
            let down = event(.leftMouseDown,start)
            precondition(m.route(down,.leftMouseDown))
            var pointer = start
            for i in 0..<2000 {
                let step = i%400 < 200 ? 1.0 : -1.0
                pointer.x += step
                pointer.y -= step
                for type in motion {
                    let e = event(type,pointer)
                    e.setDoubleValueField(.mouseEventDeltaX,value:step)
                    precondition(m.route(e,type) && e.location == pointer)
                    precondition(e.getDoubleValueField(.mouseEventDeltaX) == step)
                }
                let local = CGPoint(x:pointer.x-display.minX,y:pointer.y-display.minY)
                let expected = projection.unproject(m.calibration.corrected(local,in:projection.destination))
                let output = m.mappedPoint(local)
                precondition(output == CGPoint(x:expected.x-1,y:expected.y+2))
            }
            precondition(pointer == start)
            let up = event(.leftMouseUp,pointer)
            precondition(m.route(up,.leftMouseUp) && up.location == down.location)
            let outside = CGPoint(x:30,y:30)
            let other = event(.leftMouseDown,outside)
            precondition(m.route(other,.leftMouseDown) && other.location == outside)
            let release = event(.leftMouseUp,start)
            precondition(m.route(release,.leftMouseUp) && release.location == start)
            if mode == .fit {
                let black = CGPoint(x:display.minX+1,y:display.midY)
                precondition(!m.route(event(.leftMouseDown,black),.leftMouseDown))
                precondition(!m.route(event(.leftMouseUp,start),.leftMouseUp))
            }
            m.stop()
        }
        print("PASS: native cursor motion, calibrated clicks, multi-display releases and black bars")
    }
}
