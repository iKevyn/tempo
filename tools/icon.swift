import AppKit
let out = CommandLine.arguments[1]
func draw(_ px: Int) -> Data {
    let s = CGFloat(px)
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: px, pixelsHigh: px, bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    let inset = s * 0.1
    let rect = NSRect(x: inset, y: inset, width: s - inset*2, height: s - inset*2)
    let sq = NSBezierPath(roundedRect: rect, xRadius: s*0.18, yRadius: s*0.18)
    NSGradient(colors: [NSColor(red: 0.16, green: 0.45, blue: 0.95, alpha: 1), NSColor(red: 0.42, green: 0.74, blue: 1, alpha: 1)])!.draw(in: sq, angle: 90)
    // sun
    let sun = NSRect(x: s*0.46, y: s*0.46, width: s*0.28, height: s*0.28)
    NSGradient(colors: [NSColor(red: 1, green: 0.78, blue: 0.2, alpha: 1), NSColor(red: 1, green: 0.9, blue: 0.4, alpha: 1)])!.draw(in: NSBezierPath(ovalIn: sun), angle: 90)
    // cloud
    let cloud = NSBezierPath()
    cloud.append(NSBezierPath(roundedRect: NSRect(x: s*0.22, y: s*0.28, width: s*0.5, height: s*0.16), xRadius: s*0.08, yRadius: s*0.08))
    cloud.append(NSBezierPath(ovalIn: NSRect(x: s*0.28, y: s*0.32, width: s*0.2, height: s*0.2)))
    cloud.append(NSBezierPath(ovalIn: NSRect(x: s*0.38, y: s*0.33, width: s*0.26, height: s*0.26)))
    let sh = NSShadow(); sh.shadowColor = NSColor.black.withAlphaComponent(0.18); sh.shadowBlurRadius = s*0.03; sh.shadowOffset = NSSize(width: 0, height: -s*0.01)
    NSGraphicsContext.saveGraphicsState(); sh.set()
    NSColor.white.setFill(); cloud.fill()
    NSGraphicsContext.restoreGraphicsState()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
for (name, px) in [("16x16",16),("16x16@2x",32),("32x32",32),("32x32@2x",64),("128x128",128),("128x128@2x",256),("256x256",256),("256x256@2x",512),("512x512",512),("512x512@2x",1024)] {
    try! draw(px).write(to: URL(fileURLWithPath: "\(out)/icon_\(name).png"))
}
