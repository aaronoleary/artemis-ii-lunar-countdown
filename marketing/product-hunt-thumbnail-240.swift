import AppKit

let size = NSSize(width: 240, height: 240)
let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: Int(size.width),
    pixelsHigh: Int(size.height),
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!

func color(_ hex: Int, alpha: CGFloat = 1.0) -> NSColor {
    NSColor(
        calibratedRed: CGFloat((hex >> 16) & 0xff) / 255.0,
        green: CGFloat((hex >> 8) & 0xff) / 255.0,
        blue: CGFloat(hex & 0xff) / 255.0,
        alpha: alpha
    )
}

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

let canvas = CGRect(origin: .zero, size: size)
let bg = NSGradient(colors: [color(0x07101F), color(0x122B61), color(0x040814)])!
bg.draw(in: canvas, angle: -35)

for star in [
    CGRect(x: 24, y: 190, width: 4, height: 4),
    CGRect(x: 46, y: 142, width: 3, height: 3),
    CGRect(x: 63, y: 208, width: 5, height: 5),
    CGRect(x: 188, y: 196, width: 4, height: 4),
    CGRect(x: 208, y: 162, width: 3, height: 3),
    CGRect(x: 172, y: 42, width: 4, height: 4),
    CGRect(x: 48, y: 52, width: 3, height: 3)
] {
    let path = NSBezierPath(ovalIn: star)
    color(0xFFFFFF, alpha: 0.65).setFill()
    path.fill()
}

let glow = NSBezierPath(ovalIn: CGRect(x: 118, y: 94, width: 92, height: 92))
color(0x4AD4FF, alpha: 0.12).setFill()
glow.fill()

let orbit = NSBezierPath()
orbit.move(to: CGPoint(x: 54, y: 82))
orbit.curve(
    to: CGPoint(x: 178, y: 88),
    controlPoint1: CGPoint(x: 88, y: 62),
    controlPoint2: CGPoint(x: 146, y: 66)
)
orbit.lineWidth = 3
orbit.setLineDash([6, 6], count: 2, phase: 0)
color(0xFFFFFF, alpha: 0.20).setStroke()
orbit.stroke()

let earth = NSBezierPath(ovalIn: CGRect(x: 34, y: 62, width: 34, height: 34))
color(0x2E7BFF).setFill()
earth.fill()

let earthHighlight = NSBezierPath(ovalIn: CGRect(x: 44, y: 78, width: 8, height: 8))
color(0x91E3FF, alpha: 0.75).setFill()
earthHighlight.fill()

let moon = NSBezierPath(ovalIn: CGRect(x: 146, y: 106, width: 62, height: 62))
let moonGradient = NSGradient(colors: [color(0xFFFFFF), color(0xD7DFF0), color(0x8A96B3)])!
moonGradient.draw(in: moon, relativeCenterPosition: .zero)

let crescent = NSBezierPath(ovalIn: CGRect(x: 176, y: 106, width: 42, height: 62))
color(0x0A122A, alpha: 0.58).setFill()
crescent.fill()

let crater = NSBezierPath(ovalIn: CGRect(x: 166, y: 132, width: 10, height: 10))
color(0x4A5678, alpha: 0.85).setFill()
crater.fill()

let capsuleGlow = NSBezierPath(ovalIn: CGRect(x: 112, y: 96, width: 28, height: 28))
color(0x5DE2FF, alpha: 0.18).setFill()
capsuleGlow.fill()

let capsule = NSBezierPath(roundedRect: CGRect(x: 120, y: 104, width: 12, height: 12), xRadius: 6, yRadius: 6)
color(0xFFFFFF).setFill()
capsule.fill()

NSGraphicsContext.restoreGraphicsState()

guard let data = rep.representation(using: .png, properties: [:]) else {
    fatalError("png encode failed")
}

let output = URL(fileURLWithPath: "/Users/aaronoleary/Documents/Playground/marketing/product-hunt-thumbnail-240.png")
try data.write(to: output)
print(output.path)
