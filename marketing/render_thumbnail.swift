import AppKit

let width = 1270
let height = 760
let size = NSSize(width: width, height: height)

let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil,
    pixelsWide: width,
    pixelsHigh: height,
    bitsPerSample: 8,
    samplesPerPixel: 4,
    hasAlpha: true,
    isPlanar: false,
    colorSpaceName: .deviceRGB,
    bytesPerRow: 0,
    bitsPerPixel: 0
)!

NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

func color(_ hex: Int, alpha: CGFloat = 1.0) -> NSColor {
    NSColor(
        calibratedRed: CGFloat((hex >> 16) & 0xff) / 255.0,
        green: CGFloat((hex >> 8) & 0xff) / 255.0,
        blue: CGFloat(hex & 0xff) / 255.0,
        alpha: alpha
    )
}

func drawRoundedRect(_ rect: CGRect, radius: CGFloat, fill: NSColor, stroke: NSColor? = nil, lineWidth: CGFloat = 1) {
    let path = NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius)
    fill.setFill()
    path.fill()
    if let stroke {
        stroke.setStroke()
        path.lineWidth = lineWidth
        path.stroke()
    }
}

func drawText(_ text: String, at point: CGPoint, size: CGFloat, weight: NSFont.Weight, color: NSColor, mono: Bool = false) {
    let font: NSFont
    if mono {
        font = NSFont.monospacedSystemFont(ofSize: size, weight: weight)
    } else {
        font = NSFont.systemFont(ofSize: size, weight: weight)
    }
    let attributes: [NSAttributedString.Key: Any] = [
        .font: font,
        .foregroundColor: color
    ]
    text.draw(at: point, withAttributes: attributes)
}

func drawCenteredText(_ text: String, in rect: CGRect, size: CGFloat, weight: NSFont.Weight, color: NSColor) {
    let paragraph = NSMutableParagraphStyle()
    paragraph.alignment = .center
    let attributes: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: color,
        .paragraphStyle: paragraph
    ]
    let str = NSAttributedString(string: text, attributes: attributes)
    str.draw(in: rect)
}

let canvas = CGRect(origin: .zero, size: size)

let bg = NSGradient(colors: [color(0x081020), color(0x15336E), color(0x050914)])!
bg.draw(in: canvas, angle: -24)

for glow in [
    (CGRect(x: 840, y: 420, width: 270, height: 270), color(0x4FD8FF, alpha: 0.10)),
    (CGRect(x: 110, y: 70, width: 220, height: 220), color(0x2E7BFF, alpha: 0.12)),
    (CGRect(x: 960, y: 520, width: 160, height: 160), color(0xFFFFFF, alpha: 0.05))
] {
    let path = NSBezierPath(ovalIn: glow.0)
    glow.1.setFill()
    path.fill()
}

let stars: [CGPoint] = [
    CGPoint(x: 70, y: 640), CGPoint(x: 150, y: 700), CGPoint(x: 230, y: 660), CGPoint(x: 350, y: 710),
    CGPoint(x: 470, y: 620), CGPoint(x: 590, y: 730), CGPoint(x: 820, y: 700), CGPoint(x: 980, y: 670),
    CGPoint(x: 1180, y: 640), CGPoint(x: 1220, y: 500), CGPoint(x: 150, y: 430), CGPoint(x: 320, y: 500),
    CGPoint(x: 980, y: 420), CGPoint(x: 1120, y: 390), CGPoint(x: 1090, y: 710), CGPoint(x: 930, y: 150),
    CGPoint(x: 590, y: 710), CGPoint(x: 240, y: 150), CGPoint(x: 350, y: 120), CGPoint(x: 70, y: 120)
]
for (index, star) in stars.enumerated() {
    let radius = CGFloat((index % 3) + 2)
    let path = NSBezierPath(ovalIn: CGRect(x: star.x, y: star.y, width: radius * 2, height: radius * 2))
    color(0xFFFFFF, alpha: 0.65).setFill()
    path.fill()
}

drawText("LIVE MISSION TIMELINE", at: CGPoint(x: 84, y: 620), size: 18, weight: .bold, color: color(0x91E3FF))
drawText("Artemis II", at: CGPoint(x: 80, y: 520), size: 78, weight: .heavy, color: .white)
drawText("Lunar", at: CGPoint(x: 80, y: 434), size: 78, weight: .heavy, color: .white)
drawText("Countdown", at: CGPoint(x: 80, y: 348), size: 78, weight: .heavy, color: .white)
drawText("A beautiful macOS menu bar app for", at: CGPoint(x: 84, y: 260), size: 28, weight: .medium, color: color(0xFFFFFF, alpha: 0.78))
drawText("following Artemis II in real time", at: CGPoint(x: 84, y: 222), size: 28, weight: .medium, color: color(0xFFFFFF, alpha: 0.78))

drawRoundedRect(CGRect(x: 84, y: 94, width: 212, height: 56), radius: 18, fill: color(0xFF612E))
drawCenteredText("PRODUCT HUNT", in: CGRect(x: 84, y: 108, width: 212, height: 28), size: 22, weight: .heavy, color: .white)

let panelRect = CGRect(x: 655, y: 88, width: 530, height: 584)
drawRoundedRect(panelRect, radius: 34, fill: color(0xFFFFFF, alpha: 0.10), stroke: color(0xFFFFFF, alpha: 0.08))

drawText("Artemis II Lunar Flyby", at: CGPoint(x: 700, y: 618), size: 26, weight: .bold, color: .white)
drawText("Phase: Outbound to Moon", at: CGPoint(x: 700, y: 580), size: 17, weight: .semibold, color: color(0xFFFFFF, alpha: 0.70))
drawText("00d 14h 21m 08s", at: CGPoint(x: 700, y: 490), size: 42, weight: .heavy, color: .white, mono: true)
drawText("to Flyby Window Start", at: CGPoint(x: 702, y: 446), size: 18, weight: .medium, color: color(0xFFFFFF, alpha: 0.72))
drawText("MET: 4d 12h 03m", at: CGPoint(x: 702, y: 410), size: 15, weight: .bold, color: color(0x91E3FF))

let moonGlow = NSBezierPath(ovalIn: CGRect(x: 860, y: 470, width: 260, height: 260))
color(0x4F7FFF, alpha: 0.16).setFill()
moonGlow.fill()
let moon = NSBezierPath(ovalIn: CGRect(x: 990, y: 520, width: 110, height: 110))
let moonGradient = NSGradient(colors: [color(0xFFFFFF), color(0xD6DDEF), color(0x8D97B4)])!
moonGradient.draw(in: moon, relativeCenterPosition: .zero)
let crescent = NSBezierPath(ovalIn: CGRect(x: 1048, y: 520, width: 86, height: 110))
color(0x0A122A, alpha: 0.60).setFill()
crescent.fill()
let crater = NSBezierPath(ovalIn: CGRect(x: 1012, y: 570, width: 18, height: 18))
color(0x3D4C75, alpha: 0.85).setFill()
crater.fill()

let dash = NSBezierPath()
dash.move(to: CGPoint(x: 736, y: 382))
dash.line(to: CGPoint(x: 1112, y: 382))
dash.lineWidth = 2
dash.setLineDash([6, 6], count: 2, phase: 0)
color(0xFFFFFF, alpha: 0.16).setStroke()
dash.stroke()

for body in [
    (CGPoint(x: 736, y: 382), CGFloat(14), color(0x2E7BFF)),
    (CGPoint(x: 1112, y: 382), CGFloat(14), color(0xFFFFFF)),
    (CGPoint(x: 960, y: 382), CGFloat(14), color(0x5DE2FF, alpha: 0.22))
] {
    let path = NSBezierPath(ovalIn: CGRect(x: body.0.x - body.1, y: body.0.y - body.1, width: body.1 * 2, height: body.1 * 2))
    body.2.setFill()
    path.fill()
}
let capsule = NSBezierPath(ovalIn: CGRect(x: 956, y: 378, width: 8, height: 8))
NSColor.white.setFill()
capsule.fill()
drawText("Earth", at: CGPoint(x: 716, y: 350), size: 12, weight: .regular, color: color(0xFFFFFF, alpha: 0.72))
drawText("Moon", at: CGPoint(x: 1094, y: 350), size: 12, weight: .regular, color: color(0xFFFFFF, alpha: 0.72))

drawRoundedRect(CGRect(x: 700, y: 324, width: 420, height: 10), radius: 5, fill: color(0xFFFFFF, alpha: 0.10))
drawRoundedRect(CGRect(x: 700, y: 324, width: 240, height: 10), radius: 5, fill: color(0x2E7BFF))

drawText("Distance from Earth: 224,600 mi · Distance to Moon:", at: CGPoint(x: 702, y: 278), size: 16, weight: .semibold, color: color(0xFFFFFF, alpha: 0.82))
drawText("38,400 mi", at: CGPoint(x: 702, y: 254), size: 16, weight: .semibold, color: color(0xFFFFFF, alpha: 0.82))
drawText("Closest Approach: Orion passes behind the Moon before", at: CGPoint(x: 702, y: 212), size: 15, weight: .regular, color: color(0xFFFFFF, alpha: 0.64))
drawText("heading home", at: CGPoint(x: 702, y: 190), size: 15, weight: .regular, color: color(0xFFFFFF, alpha: 0.64))

NSGraphicsContext.restoreGraphicsState()

let image = NSImage(size: size)
image.addRepresentation(rep)

guard let data = rep.representation(using: .png, properties: [:]) else {
    fatalError("Could not encode PNG")
}

let outURL = URL(fileURLWithPath: "/Users/aaronoleary/Documents/Playground/marketing/product-hunt-thumbnail.png")
try data.write(to: outURL)
print(outURL.path)
