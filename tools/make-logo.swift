// Renders the Gessy logo set: swiftc -o /tmp/make-logo tools/make-logo.swift && /tmp/make-logo <outdir>
// Outputs icon PNGs (several sizes), a README banner and a menu-bar preview.
import Cocoa

let cream = NSColor(srgbRed: 0.92, green: 0.865, blue: 0.80, alpha: 1)

/// The mark, drawn on a 1024 canvas. `margin` is the transparent border (macOS icons use 100).
func drawIcon(size: CGFloat, margin: CGFloat, shadow: Bool) {
    let s = size / 1024
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.saveGState(); ctx.scaleBy(x: s, y: s)

    let body = NSRect(x: margin, y: margin, width: 1024 - 2 * margin, height: 1024 - 2 * margin)
    let radius = body.width * 0.2237
    let squircle = NSBezierPath(roundedRect: body, xRadius: radius, yRadius: radius)

    if shadow {
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width: 0, height: -14), blur: 28, color: NSColor.black.withAlphaComponent(0.5).cgColor)
        NSColor.black.setFill(); squircle.fill(); ctx.restoreGState()
    }
    NSGradient(colors: [NSColor(white: 0.135, alpha: 1), NSColor(white: 0.02, alpha: 1)])!.draw(in: squircle, angle: -90)
    NSGraphicsContext.saveGraphicsState(); squircle.addClip()
    NSGradient(colors: [NSColor.white.withAlphaComponent(0.10), .clear])!
        .draw(in: NSRect(x: body.minX, y: body.midY, width: body.width, height: body.height / 2), angle: -90)
    NSGraphicsContext.restoreGraphicsState()
    NSColor.white.withAlphaComponent(0.12).setStroke(); squircle.lineWidth = 3; squircle.stroke()

    // everything else is laid out relative to the body so margins scale it
    let k = body.width / 824, cx = body.midX, cy = body.midY
    func P(_ x: CGFloat, _ y: CGFloat) -> NSPoint { NSPoint(x: cx + x * k, y: cy + y * k) }

    // trackpad outline
    let pad = NSRect(x: cx - 300 * k, y: cy - 235 * k, width: 600 * k, height: 470 * k)
    let outline = NSBezierPath(roundedRect: pad, xRadius: 100 * k, yRadius: 100 * k)
    outline.lineWidth = 24 * k
    NSColor.white.withAlphaComponent(0.92).setStroke(); outline.stroke()

    // quiet corner dots
    NSColor.white.withAlphaComponent(0.5).setFill()
    for (x, y) in [(-200, 150), (200, -150)] as [(CGFloat, CGFloat)] {
        NSBezierPath(ovalIn: NSRect(x: P(x, y).x - 15 * k, y: P(x, y).y - 15 * k, width: 30 * k, height: 30 * k)).fill()
    }

    // swipe trail up the left edge
    let a = P(-205, -150), b = P(-205, 60)
    let trail = NSBezierPath(); trail.move(to: a); trail.line(to: b); trail.lineWidth = 38 * k; trail.lineCapStyle = .round
    ctx.saveGState()
    ctx.setLineWidth(38 * k); ctx.setLineCap(.round)
    ctx.addPath(trail.cgPath); ctx.replacePathWithStrokedPath(); ctx.clip()
    let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [cream.withAlphaComponent(0).cgColor, cream.cgColor] as CFArray, locations: [0, 1])!
    ctx.drawLinearGradient(g, start: a, end: b, options: [])
    ctx.restoreGState()
    cream.setFill(); NSBezierPath(ovalIn: NSRect(x: b.x - 30 * k, y: b.y - 30 * k, width: 60 * k, height: 60 * k)).fill()

    // glowing selected corner
    let n = P(190, 125)
    let glow = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(), colors: [cream.withAlphaComponent(0.6).cgColor, cream.withAlphaComponent(0).cgColor] as CFArray, locations: [0, 1])!
    ctx.drawRadialGradient(glow, startCenter: n, startRadius: 0, endCenter: n, endRadius: 150 * k, options: [])
    cream.setFill(); NSBezierPath(ovalIn: NSRect(x: n.x - 58 * k, y: n.y - 58 * k, width: 116 * k, height: 116 * k)).fill()
    NSColor(white: 0.08, alpha: 1).setFill(); NSBezierPath(ovalIn: NSRect(x: n.x - 17 * k, y: n.y - 17 * k, width: 34 * k, height: 34 * k)).fill()
    ctx.restoreGState()
}

func png(_ w: Int, _ h: Int, _ draw: () -> Void) -> Data {
    let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4,
                               hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
    NSGraphicsContext.current?.imageInterpolation = .high
    draw()
    NSGraphicsContext.restoreGraphicsState()
    return rep.representation(using: .png, properties: [:])!
}

let out = CommandLine.arguments.count > 1 ? CommandLine.arguments[1] : "."
try? FileManager.default.createDirectory(atPath: out, withIntermediateDirectories: true)
func write(_ name: String, _ d: Data) { try! d.write(to: URL(fileURLWithPath: out + "/" + name)) }

// macOS icon set (with the standard transparent margin + shadow)
for px in [16, 32, 64, 128, 256, 512, 1024] { write("mac-\(px).png", png(px, px) { drawIcon(size: CGFloat(px), margin: 100, shadow: true) }) }
// Windows icon sizes (tighter margin)
for px in [16, 24, 32, 48, 64, 128, 256] { write("win-\(px).png", png(px, px) { drawIcon(size: CGFloat(px), margin: 28, shadow: false) }) }

// README banner (2560x800)
write("banner.png", png(2560, 800) {
    NSColor(srgbRed: 0.039, green: 0.039, blue: 0.043, alpha: 1).setFill(); NSRect(x: 0, y: 0, width: 2560, height: 800).fill()
    NSGradient(colors: [NSColor.white.withAlphaComponent(0.05), .clear])!.draw(in: NSRect(x: 0, y: 0, width: 2560, height: 800), relativeCenterPosition: NSPoint(x: -0.6, y: 0.4))
    let ctx = NSGraphicsContext.current!.cgContext
    ctx.saveGState(); ctx.translateBy(x: 330, y: 100); drawIcon(size: 600, margin: 100, shadow: true); ctx.restoreGState()
    func text(_ t: String, _ size: CGFloat, _ w: NSFont.Weight, _ c: NSColor, kern: CGFloat, at p: NSPoint) {
        NSAttributedString(string: t, attributes: [.font: NSFont.monospacedSystemFont(ofSize: size, weight: w), .foregroundColor: c, .kern: kern]).draw(at: p)
    }
    text("GESSY", 210, .heavy, .white, kern: 44, at: NSPoint(x: 1010, y: 360))
    text("Trackpad edge & corner gestures", 54, .regular, NSColor.white.withAlphaComponent(0.55), kern: 8, at: NSPoint(x: 1020, y: 270))
    text("macOS  ·  Windows", 40, .regular, cream.withAlphaComponent(0.9), kern: 10, at: NSPoint(x: 1020, y: 200))
})
print("wrote logo set to \(out)")
