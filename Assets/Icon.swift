import AppKit

// Coordinates are in a 1024-point canvas, with the origin at the bottom left.
func color(_ value:Int, _ alpha:CGFloat=1)->NSColor {
    NSColor(srgbRed:CGFloat(value>>16)/255,green:CGFloat(value>>8 & 255)/255,blue:CGFloat(value & 255)/255,alpha:alpha)
}
func paint(_ path:NSBezierPath,_ stops:[Int],_ angle:CGFloat=90) {
    NSGradient(colors:stops.map{color($0)})!.draw(in:path,angle:angle)
}
func shade(_ path:NSBezierPath,_ tint:Int,_ opacity:CGFloat,_ blur:CGFloat,_ y:CGFloat){
    NSGraphicsContext.saveGraphicsState()
    let shadow=NSShadow()
    shadow.shadowColor=color(tint,opacity)
    shadow.shadowOffset=NSSize(width:0,height:y)
    shadow.shadowBlurRadius=blur
    shadow.set()
    color(tint).setFill()
    path.fill()
    NSGraphicsContext.restoreGraphicsState()
}
func rim(_ path:NSBezierPath,_ width:CGFloat,_ opacity:CGFloat){
    color(0xffffff,opacity).setStroke()
    path.lineWidth=width
    path.stroke()
}
func draw(_ scale:CGFloat){
    let base=NSBezierPath()
    base.move(to:.init(x:512,y:924))
    for _ in 0..<4 {
        base.line(to:.init(x:625,y:924))
        base.curve(to:.init(x:858,y:858),controlPoint1:.init(x:760,y:924),controlPoint2:.init(x:810,y:906))
        base.curve(to:.init(x:924,y:625),controlPoint1:.init(x:906,y:810),controlPoint2:.init(x:924,y:760))
        base.line(to:.init(x:924,y:512))
        var rotation=AffineTransform()
        rotation.translate(x:512,y:512);rotation.rotate(byDegrees:90);rotation.translate(x:-512,y:-512)
        base.transform(using:rotation)
    }
    base.close()
    shade(base,0x003e31,0.18,16*scale,-9*scale)
    paint(base,[0x00b686,0x22dca3,0x55f2b5],90)
    let folder=NSBezierPath()
    folder.move(to:.init(x:217,y:342))
    folder.line(to:.init(x:198,y:668))
    folder.curve(to:.init(x:276,y:746),controlPoint1:.init(x:198,y:720),controlPoint2:.init(x:224,y:746))
    folder.line(to:.init(x:396,y:746))
    folder.curve(to:.init(x:526,y:683),controlPoint1:.init(x:457,y:746),controlPoint2:.init(x:465,y:683))
    folder.line(to:.init(x:748,y:683))
    folder.curve(to:.init(x:826,y:605),controlPoint1:.init(x:800,y:683),controlPoint2:.init(x:826,y:657))
    folder.line(to:.init(x:807,y:342))
    folder.close()
    shade(folder,0x067563,0.16,18*scale,-8*scale)
    paint(folder,[0x005646,0x007d65,0x0b9e76],90)
    rim(folder,3,0.38)
    for (top,tint) in [(644,0xadf8db),(610,0xffffff)]{
        let paper=NSBezierPath(roundedRect:NSRect(x:235,y:380,width:554,height:top-380),xRadius:38,yRadius:38)
        shade(paper,0x004338,0.18,10*scale,4*scale)
        paint(paper,[0x9feacf,tint])
    }
    let front=NSBezierPath()
    front.move(to:.init(x:186,y:505))
    front.curve(to:.init(x:249,y:570),controlPoint1:.init(x:183,y:548),controlPoint2:.init(x:206,y:570))
    front.line(to:.init(x:775,y:570))
    front.curve(to:.init(x:838,y:505),controlPoint1:.init(x:818,y:570),controlPoint2:.init(x:841,y:548))
    front.line(to:.init(x:820,y:335))
    front.curve(to:.init(x:735,y:254),controlPoint1:.init(x:815,y:278),controlPoint2:.init(x:793,y:254))
    front.line(to:.init(x:289,y:254))
    front.curve(to:.init(x:204,y:335),controlPoint1:.init(x:231,y:254),controlPoint2:.init(x:209,y:278))
    front.close()
    shade(front,0x004736,0.28,21*scale,-13*scale)
    paint(front,[0x007e61,0x00a981,0x37d8a3],90)
    rim(front,4,0.32)
    let v=NSBezierPath()
    v.move(to:.init(x:399,y:488))
    v.line(to:.init(x:512,y:342))
    v.line(to:.init(x:625,y:488))
    v.lineWidth=65;v.lineJoinStyle = .round;v.lineCapStyle = .round
    NSGraphicsContext.saveGraphicsState()
    let shadow=NSShadow()
    shadow.shadowOffset=NSSize(width:0,height:-7*scale);shadow.shadowBlurRadius=10*scale
    shadow.shadowColor=color(0x00584a,0.24);shadow.set()
    color(0xf3fff9).setStroke();v.stroke()
    NSGraphicsContext.restoreGraphicsState()
}
for size in [16,32,128,256,512] {
    for scale in [1,2] {
        let w=size*scale
        let rep=NSBitmapImageRep(bitmapDataPlanes:nil,pixelsWide:w,pixelsHigh:w,bitsPerSample:8,samplesPerPixel:4,hasAlpha:true,isPlanar:false,colorSpaceName:.deviceRGB,bytesPerRow:0,bitsPerPixel:0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current=NSGraphicsContext(bitmapImageRep:rep)!
        NSGraphicsContext.current!.cgContext.scaleBy(x:CGFloat(w)/1024,y:CGFloat(w)/1024)
        draw(CGFloat(w)/1024)
        NSGraphicsContext.restoreGraphicsState()
        let suffix=scale==2 ? "@2x":""
        let path="build/Vista.iconset/icon_\(size)x\(size)\(suffix).png"
        try rep.representation(using:.png,properties:[:])!.write(to:URL(fileURLWithPath:path))
    }
}
