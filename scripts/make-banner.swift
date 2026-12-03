// Renders assets/banner.png (1280x640). Usage: swift scripts/make-banner.swift assets/banner.png
// Story: a self-signed .pem (amber "!", not trusted by the system) becomes a pinned one (blue pin).
import AppKit

let W = 1280.0, H = 640.0
let out = CommandLine.arguments[1]

func rgb(_ hex: Int, _ a: CGFloat = 1) -> NSColor {
  NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
          blue: CGFloat(hex & 0xFF) / 255, alpha: a)
}
let bgColor = rgb(0x0B0F17)
let accent = rgb(0x58A6FF)
let amber = rgb(0xF5A524)

let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(W), pixelsHigh: Int(H), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
                           bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
let base = NSGraphicsContext(bitmapImageRep: rep)!
let cg = base.cgContext
cg.translateBy(x: 0, y: H)
cg.scaleBy(x: 1, y: -1)
NSGraphicsContext.current = NSGraphicsContext(cgContext: cg, flipped: true)

// background
let bg = NSBezierPath(roundedRect: NSRect(x: 0, y: 0, width: W, height: H), xRadius: 28, yRadius: 28)
bgColor.setFill()
bg.fill()
bg.addClip()

func glow(_ c: NSColor, x: CGFloat, y: CGFloat, r: CGFloat, a: CGFloat) {
  NSGradient(colors: [c.withAlphaComponent(a), c.withAlphaComponent(a / 3), c.withAlphaComponent(0)],
             atLocations: [0, 0.5, 1], colorSpace: .sRGB)!
    .draw(fromCenter: NSPoint(x: x, y: y), radius: 0, toCenter: NSPoint(x: x, y: y), radius: r, options: [])
}
glow(accent, x: 400, y: 320, r: 280, a: 0.16)

func text(_ s: String, size: CGFloat, weight: NSFont.Weight, color: NSColor, x: CGFloat, y: CGFloat) {
  NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight),
                                             .foregroundColor: color]).draw(at: NSPoint(x: x, y: y))
}

func roundBar(_ x: CGFloat, _ y: CGFloat, _ w: CGFloat, _ h: CGFloat, _ c: NSColor) {
  c.setFill()
  NSBezierPath(roundedRect: NSRect(x: x, y: y, width: w, height: h), xRadius: h / 2, yRadius: h / 2).fill()
}

// Certificate file in the style of a macOS document icon: folded corner, text lines, seal with ribbons.
func pemDocument(x: CGFloat, y: CGFloat, seal: NSColor) {
  let w = 130.0, h = 166.0, r = 12.0, fold = 32.0
  let paper = NSBezierPath()
  paper.move(to: NSPoint(x: x + r, y: y))
  paper.line(to: NSPoint(x: x + w - fold, y: y))
  paper.line(to: NSPoint(x: x + w, y: y + fold))
  paper.appendArc(from: NSPoint(x: x + w, y: y + h), to: NSPoint(x: x, y: y + h), radius: r)
  paper.appendArc(from: NSPoint(x: x, y: y + h), to: NSPoint(x: x, y: y), radius: r)
  paper.appendArc(from: NSPoint(x: x, y: y), to: NSPoint(x: x + w, y: y), radius: r)
  paper.close()
  rgb(0xE6EDF3).setFill()
  paper.fill()

  let corner = NSBezierPath()
  corner.move(to: NSPoint(x: x + w - fold, y: y))
  corner.line(to: NSPoint(x: x + w - fold, y: y + fold - 6))
  corner.appendArc(from: NSPoint(x: x + w - fold, y: y + fold), to: NSPoint(x: x + w, y: y + fold), radius: 6)
  corner.line(to: NSPoint(x: x + w, y: y + fold))
  corner.close()
  rgb(0xAEB9C5).setFill()
  corner.fill()

  text("PEM", size: 22, weight: .bold, color: rgb(0x3B4754), x: x + 16, y: y + 14)
  roundBar(x + 16, y + 56, 92, 7, rgb(0xA3AFBC))
  roundBar(x + 16, y + 72, 76, 7, rgb(0xA3AFBC))
  roundBar(x + 16, y + 88, 86, 7, rgb(0xA3AFBC))

  // seal: ribbons, then the rosette
  let sx = x + 44, sy = y + h - 48
  seal.withAlphaComponent(0.85).setFill()
  for dx in [-9.0, 9.0] {
    let ribbon = NSBezierPath()
    ribbon.move(to: NSPoint(x: sx + dx - 7, y: sy + 8))
    ribbon.line(to: NSPoint(x: sx + dx + 7, y: sy + 8))
    ribbon.line(to: NSPoint(x: sx + dx + 7, y: sy + 36))
    ribbon.line(to: NSPoint(x: sx + dx, y: sy + 30))
    ribbon.line(to: NSPoint(x: sx + dx - 7, y: sy + 36))
    ribbon.close()
    ribbon.fill()
  }
  seal.setFill()
  NSBezierPath(ovalIn: NSRect(x: sx - 20, y: sy - 20, width: 40, height: 40)).fill()
  rgb(0xE6EDF3, 0.7).setStroke()
  let ring = NSBezierPath(ovalIn: NSRect(x: sx - 12, y: sy - 12, width: 24, height: 24))
  ring.lineWidth = 3
  ring.stroke()
}

// Round badge at the document's bottom-right corner, cut out of the background.
func badge(x: CGFloat, y: CGFloat, color: NSColor, glyph: (CGFloat, CGFloat) -> Void) {
  bgColor.setFill()
  NSBezierPath(ovalIn: NSRect(x: x - 34, y: y - 34, width: 68, height: 68)).fill()
  color.setFill()
  NSBezierPath(ovalIn: NSRect(x: x - 27, y: y - 27, width: 54, height: 54)).fill()
  glyph(x, y)
}

func exclamation(_ x: CGFloat, _ y: CGFloat) {
  roundBar(x - 4, y - 16, 8, 21, .white)
  NSColor.white.setFill()
  NSBezierPath(ovalIn: NSRect(x: x - 4.5, y: y + 9, width: 9, height: 9)).fill()
}

func pushpin(_ x: CGFloat, _ y: CGFloat) {
  NSGraphicsContext.saveGraphicsState()
  let t = NSAffineTransform()
  t.translateX(by: x, yBy: y)
  t.rotate(byDegrees: 45)
  t.concat()
  NSColor.white.setFill()
  NSColor.white.setStroke()
  NSBezierPath(roundedRect: NSRect(x: -8, y: -18, width: 16, height: 6), xRadius: 3, yRadius: 3).fill() // head
  let body = NSBezierPath()
  body.move(to: NSPoint(x: -5, y: -12))
  body.line(to: NSPoint(x: 5, y: -12))
  body.line(to: NSPoint(x: 6, y: -3))
  body.line(to: NSPoint(x: -6, y: -3))
  body.close()
  body.fill()
  NSBezierPath(roundedRect: NSRect(x: -12, y: -4, width: 24, height: 6), xRadius: 3, yRadius: 3).fill() // collar
  let needle = NSBezierPath()
  needle.lineWidth = 3
  needle.lineCapStyle = .round
  needle.move(to: NSPoint(x: 0, y: 2))
  needle.line(to: NSPoint(x: 0, y: 18))
  needle.stroke()
  NSGraphicsContext.restoreGraphicsState()
}

// before: self-signed, not trusted by the system
cg.setAlpha(0.6)
pemDocument(x: 90, y: 237, seal: amber)
cg.setAlpha(1)
badge(x: 214, y: 397, color: amber, glyph: exclamation)

// arrow
let arrow = NSBezierPath()
arrow.lineWidth = 6
arrow.lineCapStyle = .round
arrow.lineJoinStyle = .round
arrow.move(to: NSPoint(x: 262, y: 320))
arrow.line(to: NSPoint(x: 312, y: 320))
arrow.move(to: NSPoint(x: 298, y: 306))
arrow.line(to: NSPoint(x: 314, y: 320))
arrow.line(to: NSPoint(x: 298, y: 334))
rgb(0x6E7681).setStroke()
arrow.stroke()

// after: same certificate, pinned by the app
pemDocument(x: 340, y: 237, seal: accent)
badge(x: 464, y: 397, color: accent, glyph: pushpin)

// text
let tx = 560.0
text("Expo Pinned", size: 76, weight: .regular, color: .white, x: tx, y: 186)
text("HTTPS", size: 76, weight: .regular, color: accent, x: tx, y: 272)
text("Self-signed certificates, trusted on purpose.", size: 28, weight: .regular, color: rgb(0xC9D1D9), x: tx, y: 386)
text("Pin what you ship. Nothing else gets in.", size: 28, weight: .regular, color: rgb(0xC9D1D9), x: tx, y: 426)
text("iOS  ·  Android  ·  axios", size: 24, weight: .regular, color: rgb(0x8B949E), x: tx, y: 498)

NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
