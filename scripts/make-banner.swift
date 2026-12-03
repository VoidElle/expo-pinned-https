// Renders assets/banner.png (1280x640). Usage: swift scripts/make-banner.swift assets/banner.png
import AppKit

let W = 1280.0, H = 640.0
let out = CommandLine.arguments[1]
let accent = NSColor(srgbRed: 0x34/255, green: 0xD3/255, blue: 0x99/255, alpha: 1)

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W), pixelsHigh: Int(H), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
let ctx = NSGraphicsContext(bitmapImageRep: rep)!
NSGraphicsContext.current = ctx
// flip to top-left origin
ctx.cgContext.translateBy(x: 0, y: H)
ctx.cgContext.scaleBy(x: 1, y: -1)
let flipped = NSGraphicsContext(cgContext: ctx.cgContext, flipped: true)
NSGraphicsContext.current = flipped

// background
let bg = NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: W, height: H), xRadius: 28, yRadius: 28)
NSColor(srgbRed: 0x0B/255, green: 0x0F/255, blue: 0x17/255, alpha: 1).setFill()
bg.fill()
bg.addClip()

// glow behind the glyph
let cx = 310.0, cy = 320.0
NSGradient(colors: [accent.withAlphaComponent(0.16), accent.withAlphaComponent(0.05), accent.withAlphaComponent(0)],
           atLocations: [0, 0.5, 1], colorSpace: .sRGB)!
  .draw(fromCenter: NSPoint(x: cx, y: cy), radius: 0, toCenter: NSPoint(x: cx, y: cy), radius: 300, options: [])

// padlock
accent.setStroke()
let shackle = NSBezierPath()
shackle.lineWidth = 30
shackle.lineCapStyle = .round
shackle.move(to: NSPoint(x: cx - 58, y: 300))
shackle.line(to: NSPoint(x: cx - 58, y: 238))
shackle.appendArc(withCenter: NSPoint(x: cx, y: 238), radius: 58, startAngle: 180, endAngle: 0, clockwise: false)
shackle.line(to: NSPoint(x: cx + 58, y: 300))
shackle.stroke()

accent.setFill()
NSBezierPath(roundedRect: NSRect(x: cx - 100, y: 272, width: 200, height: 160), xRadius: 36, yRadius: 36).fill()

// check mark: "trusted"
NSColor.white.setStroke()
let check = NSBezierPath()
check.lineWidth = 20
check.lineCapStyle = .round
check.lineJoinStyle = .round
check.move(to: NSPoint(x: cx - 40, y: 354))
check.line(to: NSPoint(x: cx - 10, y: 384))
check.line(to: NSPoint(x: cx + 44, y: 326))
check.stroke()

// text
func text(_ s: String, size: CGFloat, weight: NSFont.Weight, color: NSColor, x: CGFloat, y: CGFloat) {
  NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight),
                                             .foregroundColor: color]).draw(at: NSPoint(x: x, y: y))
}
let tx = 540.0
text("Expo Pinned", size: 76, weight: .regular, color: .white, x: tx, y: 186)
text("HTTPS", size: 76, weight: .regular, color: accent, x: tx, y: 272)
let sub = NSColor(srgbRed: 0xC9/255, green: 0xD1/255, blue: 0xD9/255, alpha: 1)
text("Trust only the certificates you ship.", size: 30, weight: .regular, color: sub, x: tx, y: 384)
text("Self-signed and IP-only hosts, pinned.", size: 30, weight: .regular, color: sub, x: tx, y: 426)
text("iOS  ·  Android  ·  axios", size: 24, weight: .regular,
     color: NSColor(srgbRed: 0x8B/255, green: 0x94/255, blue: 0x9E/255, alpha: 1), x: tx, y: 498)

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
