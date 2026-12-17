import AppKit

// Finder uses the 1x + 2x pair as a single Retina background.
for scale in [1, 2] {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes:nil, pixelsWide:600*scale, pixelsHigh:360*scale,
        bitsPerSample:8, samplesPerPixel:4, hasAlpha:true, isPlanar:false, colorSpaceName:.deviceRGB,
        bytesPerRow:0, bitsPerPixel:0)!
    let context = NSGraphicsContext(bitmapImageRep:bitmap)!
    NSGraphicsContext.current = context
    context.cgContext.scaleBy(x:CGFloat(scale),y:CGFloat(scale))
    let bounds = NSRect(x:0,y:0,width:600,height:360)
    NSGradient(starting:NSColor(srgbRed:0.90,green:0.93,blue:1,alpha:1),
               ending:NSColor(srgbRed:0.98,green:0.99,blue:1,alpha:1))!.draw(in:bounds,angle:90)
    func label(_ text:String, y:CGFloat, size:CGFloat, weight:NSFont.Weight) {
        let attrs:[NSAttributedString.Key:Any] = [
            .font:NSFont.systemFont(ofSize:size,weight:weight),
            .foregroundColor:NSColor(srgbRed:0.10,green:0.15,blue:0.28,alpha:1)]
        let str = text as NSString
        str.draw(at:CGPoint(x:(600-str.size(withAttributes:attrs).width)/2,y:y),withAttributes:attrs)
    }
    label("LensPlay",y:282,size:30,weight:.bold)
    label("将 LensPlay 拖到「应用程序」文件夹",y:43,size:16,weight:.medium)
    label("Drag LensPlay to Applications",y:20,size:13,weight:.regular)
    let arrow = NSBezierPath()
    arrow.lineCapStyle = .round
    arrow.lineJoinStyle = .round
    arrow.lineWidth = 5
    arrow.move(to:CGPoint(x:265,y:190))
    arrow.line(to:CGPoint(x:335,y:190))
    arrow.move(to:CGPoint(x:319,y:206))
    arrow.line(to:CGPoint(x:335,y:190))
    arrow.line(to:CGPoint(x:319,y:174))
    NSColor(srgbRed:0.25,green:0.34,blue:0.89,alpha:1).setStroke()
    arrow.stroke()
    context.flushGraphics()
    let suffix = scale == 2 ? "@2x" : ""
    let url = URL(fileURLWithPath:CommandLine.arguments[1]+"/install"+suffix+".png")
    try bitmap.representation(using:.png,properties:[:])!.write(to:url)
}
