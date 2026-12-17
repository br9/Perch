// Draws the 1024-pixel app icon. Usage: swift Scripts/make_icon.swift <output.png>
import AppKit

func color(_ hex: Int, _ alpha: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat(hex >> 16 & 255) / 255, green: CGFloat(hex >> 8 & 255) / 255,
            blue: CGFloat(hex & 255) / 255, alpha: alpha)
}
func point(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: x, y: y) }

let bitmap = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: 1024, pixelsHigh: 1024, bitsPerSample: 8, samplesPerPixel: 4,
    hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)

let tile = NSBezierPath(roundedRect: NSRect(x: 100, y: 100, width: 824, height: 824), xRadius: 186, yRadius: 186)
tile.addClip()
NSGradient(colors: [color(0xFF9A5A), color(0xF2557A), color(0x6B3FA8)], atLocations: [0, 0.45, 1],
           colorSpace: .sRGB)!.draw(in: tile.bounds, angle: 90)

// Sun
color(0xFFE3B0, 0.9).setFill()
NSBezierPath(ovalIn: NSRect(x: 322, y: 372, width: 380, height: 380)).fill()

// Perch: a black ledge shaped like the notch
color(0x000000).setFill()
let ledge = NSBezierPath()
ledge.move(to: point(100, 100))
ledge.line(to: point(924, 100))
ledge.line(to: point(924, 270))
ledge.line(to: point(792, 270))
ledge.curve(to: point(742, 320), controlPoint1: point(764, 270), controlPoint2: point(742, 292))
ledge.curve(to: point(682, 380), controlPoint1: point(742, 353), controlPoint2: point(715, 380))
ledge.line(to: point(342, 380))
ledge.curve(to: point(282, 320), controlPoint1: point(309, 380), controlPoint2: point(282, 353))
ledge.curve(to: point(232, 270), controlPoint1: point(282, 292), controlPoint2: point(260, 270))
ledge.line(to: point(100, 270))
ledge.close()
ledge.fill()

// Legs
color(0x2A1638).setStroke()
for x: CGFloat in [486, 536] {
    let leg = NSBezierPath()
    leg.lineWidth = 13
    leg.lineCapStyle = .round
    leg.move(to: point(x, 440))
    leg.line(to: point(x + 4, 384))
    leg.stroke()
}

// Body and tail
let body = NSBezierPath()
body.move(to: point(690, 628))
body.curve(to: point(590, 706), controlPoint1: point(684, 676), controlPoint2: point(642, 706))
body.curve(to: point(486, 620), controlPoint1: point(534, 706), controlPoint2: point(500, 672))
body.curve(to: point(268, 440), controlPoint1: point(452, 560), controlPoint2: point(352, 500))
body.curve(to: point(400, 452), controlPoint1: point(310, 430), controlPoint2: point(356, 436))
body.curve(to: point(524, 422), controlPoint1: point(436, 430), controlPoint2: point(478, 420))
body.curve(to: point(690, 628), controlPoint1: point(632, 426), controlPoint2: point(700, 518))
body.close()
NSGradient(starting: color(0x2A1638), ending: color(0x4B2A6B))!.draw(in: body, angle: 70)

// Breast
NSGraphicsContext.saveGraphicsState()
body.addClip()
color(0xFF8A5C).setFill()
NSBezierPath(ovalIn: NSRect(x: 560, y: 400, width: 220, height: 230)).fill()
NSGraphicsContext.restoreGraphicsState()

// Wing
let wing = NSBezierPath()
wing.move(to: point(566, 596))
wing.curve(to: point(352, 466), controlPoint1: point(500, 580), controlPoint2: point(412, 530))
wing.curve(to: point(566, 596), controlPoint1: point(470, 440), controlPoint2: point(584, 486))
wing.close()
color(0x6E47A0).setFill()
wing.fill()

// Beak and eye
let beak = NSBezierPath()
beak.move(to: point(684, 654))
beak.line(to: point(752, 628))
beak.line(to: point(690, 608))
beak.close()
color(0xFFC247).setFill()
beak.fill()
color(0xFFFFFF).setFill()
NSBezierPath(ovalIn: NSRect(x: 610, y: 626, width: 36, height: 36)).fill()
color(0x160B1F).setFill()
NSBezierPath(ovalIn: NSRect(x: 620, y: 633, width: 22, height: 22)).fill()

try! bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
