import AppKit
let dir = CommandLine.arguments[1]
for n in [16,32,128,256,512] {
    for k in 1...2 {
        let dimension = n*k
        let rep = NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:dimension,pixelsHigh:dimension,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep:rep)
        let context = NSGraphicsContext.current!.cgContext
        context.scaleBy(x:CGFloat(dimension)/1024,y:CGFloat(dimension)/1024)
        let bg = NSBezierPath(roundedRect:NSRect(x:96,y:96,width:832,height:832),xRadius:192,yRadius:192)
        context.saveGState()
        context.setShadow(offset:CGSize(width:0,height:-14),blur:20,color:NSColor.black.withAlphaComponent(0.34).cgColor)
        NSColor.black.setFill()
        bg.fill()
        context.restoreGState()
        NSGradient(colors:[NSColor(srgbRed:0.13,green:0.09,blue:0.43,alpha:1),.systemIndigo,NSColor(srgbRed:0.14,green:0.82,blue:0.98,alpha:1)])!.draw(in:bg,angle:50)
        NSColor.white.withAlphaComponent(0.46).setStroke()
        bg.lineWidth = 7
        bg.stroke()
        let lens = NSBezierPath(ovalIn:NSRect(x:308,y:308,width:408,height:408))
        NSGradient(colors:[NSColor.white.withAlphaComponent(0.79),NSColor.white.withAlphaComponent(0.10),NSColor.cyan.withAlphaComponent(0.9)])!.draw(in:lens,angle:-55)
        lens.lineWidth = 10
        lens.stroke()
        NSColor.white.setStroke()
        for _ in 0..<4 {
            let path = NSBezierPath()
            path.move(to:CGPoint(x:610,y:788))
            path.line(to:CGPoint(x:717,y:788))
            path.curve(to:CGPoint(x:788,y:717),controlPoint1:CGPoint(x:760,y:788),controlPoint2:CGPoint(x:788,y:760))
            path.line(to:CGPoint(x:788,y:610))
            path.lineWidth = 64
            path.lineCapStyle = .round
            path.stroke()
            context.translateBy(x:1024,y:0)
            context.rotate(by:.pi/2)
        }
        let name = "icon_\(n)x\(n)" + (k == 2 ? "@2x" : "") + ".png"
        try! rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:dir+"/"+name))
    }
}
