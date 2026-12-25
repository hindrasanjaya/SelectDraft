import AppKit

let directory = URL(fileURLWithPath: CommandLine.arguments[1])
func color(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> NSColor {
    NSColor(srgbRed: r/255, green: g/255, blue: b/255, alpha: 1)
}
func render(_ pixels: Int, template: Bool = false) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let scale = CGFloat(pixels) / (template ? 630 : 1024)
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.scaleBy(x: scale, y: scale)
    if template { ctx.translateBy(x: -197, y: -197) }
    else {
        let tile = NSBezierPath(roundedRect: NSRect(x:100,y:100,width:824,height:824), xRadius:184,yRadius:184)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor.black.withAlphaComponent(0.33)
        shadow.shadowOffset = NSSize(width:0,height:-14)
        shadow.shadowBlurRadius = 24
        shadow.set()
        color(46,46,196).setFill()
        tile.fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGradient(colors: [color(43,204,247),color(42,103,244),color(79,38,196)])!.draw(in:tile,angle:-62)
        NSColor.white.withAlphaComponent(0.25).setStroke()
        tile.lineWidth = 4
        tile.stroke()
    }
    let ink: NSColor = template ? .black : .white
    ink.setFill()
    let bubble = NSBezierPath(roundedRect:NSRect(x:238,y:340,width:548,height:394),xRadius:100,yRadius:100)
    bubble.fill()
    let tail = NSBezierPath()
    tail.move(to:NSPoint(x:335,y:370))
    tail.line(to:NSPoint(x:335,y:263))
    tail.curve(to:NSPoint(x:363,y:251),controlPoint1:NSPoint(x:335,y:246),controlPoint2:NSPoint(x:350,y:241))
    tail.line(to:NSPoint(x:497,y:355))
    tail.fill()
    if template { ctx.setBlendMode(.clear) }
    else { color(56,88,224).setFill() }
    for (y,width) in [(580,217),(460,157)] {
        NSBezierPath(roundedRect:NSRect(x:319,y:y,width:width,height:52),xRadius:26,yRadius:26).fill()
    }
    for rect in [NSRect(x:623,y:432,width:50,height:213),NSRect(x:574,y:615,width:148,height:48),NSRect(x:574,y:410,width:148,height:48)] {
        NSBezierPath(roundedRect:rect,xRadius:21,yRadius:21).fill()
    }
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using:.png,properties:[:])!
}
for size in [16,32,128,256,512] {
    for multiplier in [1,2] {
        let suffix = multiplier == 1 ? "" : "@2x"
        try render(size * multiplier).write(to:directory.appendingPathComponent("SelectDraft.iconset/icon_\(size)x\(size)\(suffix).png"))
    }
}
try render(36,template:true).write(to:directory.appendingPathComponent("MenuTemplate.png"))
