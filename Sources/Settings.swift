import Cocoa

// MARK: - Futuristic styling helpers

enum Neon {
    static let bg      = NSColor.black
    static let panel   = NSColor(white: 0.055, alpha: 1)
    static let cyan    = NSColor(white: 0.80, alpha: 1)   // silver accent
    static let magenta = NSColor.white                    // selected / highlight
    static let dim     = NSColor(white: 1, alpha: 0.45)
    static func mono(_ s: CGFloat, _ w: NSFont.Weight = .regular) -> NSFont { .monospacedSystemFont(ofSize: s, weight: w) }
}

func neonText(_ t: String, size: CGFloat, color: NSColor, weight: NSFont.Weight = .regular, kern: CGFloat = 2,
              glow: Bool = false, frame: NSRect) -> NSTextField {
    let l = NSTextField(labelWithString: "")
    l.attributedStringValue = NSAttributedString(string: t, attributes: [
        .font: Neon.mono(size, weight), .foregroundColor: color, .kern: kern])
    l.frame = frame
    if glow {
        l.wantsLayer = true
        let sh = NSShadow(); sh.shadowColor = color.withAlphaComponent(0.55); sh.shadowBlurRadius = 8
        sh.shadowOffset = NSSize(width: 0, height: -2)
        l.shadow = sh
    }
    return l
}

func neonButton(_ title: String, color: NSColor, frame: NSRect, target: AnyObject, action: Selector) -> NSButton {
    let b = NSButton(frame: frame)
    b.isBordered = false; b.wantsLayer = true
    b.layer?.cornerRadius = 7; b.layer?.borderWidth = 1
    b.layer?.borderColor = color.withAlphaComponent(0.45).cgColor
    b.layer?.backgroundColor = NSColor(white: 0.13, alpha: 1).cgColor
    b.layer?.shadowColor = NSColor.white.cgColor; b.layer?.shadowOpacity = 0.12
    b.layer?.shadowOffset = CGSize(width: 0, height: 1); b.layer?.shadowRadius = 0   // top-edge bevel light
    let depth = CALayer()
    depth.frame = CGRect(x: 0, y: -3, width: frame.width, height: frame.height)
    depth.cornerRadius = 7; depth.backgroundColor = NSColor(white: 0.03, alpha: 1).cgColor
    depth.borderColor = NSColor.white.withAlphaComponent(0.12).cgColor; depth.borderWidth = 1
    b.layer?.insertSublayer(depth, at: 0)
    b.attributedTitle = NSAttributedString(string: title, attributes: [
        .font: Neon.mono(10, .semibold), .foregroundColor: color, .kern: 1.5])
    b.target = target; b.action = action
    return b
}

// MARK: - Trackpad schematic

final class TrackpadView: NSView {
    static let corners = ["topLeft", "topRight", "bottomLeft", "bottomRight"]
    static let edges = ["edgeTop", "edgeBottom", "edgeLeft", "edgeRight"]
    static let names = ["topLeft": "TOP LEFT", "topRight": "TOP RIGHT", "bottomLeft": "BOTTOM LEFT", "bottomRight": "BOTTOM RIGHT",
                        "edgeTop": "TOP EDGE", "edgeBottom": "BOTTOM EDGE", "edgeLeft": "LEFT EDGE", "edgeRight": "RIGHT EDGE",
                        "threeFinger": "3-FINGER TAP", "fourFinger": "4-FINGER TAP"]
    var selected = "topRight" { didSet { needsDisplay = true } }
    var onSelect: ((String) -> Void)?
    var pad: NSRect { bounds.insetBy(dx: 18, dy: 18).offsetBy(dx: 0, dy: 6) }

    func center(_ k: String) -> NSPoint {
        let p = pad, i: CGFloat = 52
        switch k {
        case "edgeTop": return NSPoint(x: p.midX, y: p.maxY - 48)
        case "edgeBottom": return NSPoint(x: p.midX, y: p.minY + 48)
        case "edgeLeft": return NSPoint(x: p.minX + 30, y: p.midY - 14)
        case "edgeRight": return NSPoint(x: p.maxX - 30, y: p.midY - 14)
        default: break
        }
        return NSPoint(x: k.hasSuffix("Left") ? p.minX + i : p.maxX - i, y: k.hasPrefix("top") ? p.maxY - i : p.minY + i)
    }

    func sphere(_ c: NSPoint, _ r: CGFloat, sel: Bool) {
        let rect = NSRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)
        let oval = NSBezierPath(ovalIn: rect)
        NSGraphicsContext.saveGraphicsState()
        let sh = NSShadow()
        sh.shadowColor = sel ? NSColor.white.withAlphaComponent(0.55) : NSColor.black
        sh.shadowOffset = sel ? .zero : NSSize(width: 0, height: -r * 0.28)
        sh.shadowBlurRadius = sel ? 20 : r * 0.35
        sh.set()
        NSColor(white: 0.2, alpha: 1).setFill(); oval.fill()
        NSGraphicsContext.restoreGraphicsState()
        let cols: [NSColor] = sel ? [NSColor(white: 1, alpha: 1), NSColor(white: 0.72, alpha: 1), NSColor(white: 0.28, alpha: 1)]
                                  : [NSColor(white: 0.60, alpha: 1), NSColor(white: 0.20, alpha: 1), NSColor(white: 0.03, alpha: 1)]
        NSGradient(colors: cols, atLocations: [0, 0.5, 1], colorSpace: .genericGray)?
            .draw(in: oval, relativeCenterPosition: NSPoint(x: -0.35, y: 0.4))
        NSColor.white.withAlphaComponent(0.22).setStroke(); oval.lineWidth = 0.8; oval.stroke()
        NSColor.white.withAlphaComponent(sel ? 0.75 : 0.38).setFill()
        NSBezierPath(ovalIn: NSRect(x: c.x - r * 0.62, y: c.y + r * 0.28, width: r * 0.62, height: r * 0.32)).fill()
    }

    override func draw(_ dirty: NSRect) {
        let p = pad, depth: CGFloat = 10
        // slab side wall (extrusion), then the top face
        let wall = NSBezierPath(roundedRect: p.offsetBy(dx: 0, dy: -depth), xRadius: 30, yRadius: 30)
        NSGradient(colors: [NSColor(white: 0.10, alpha: 1), NSColor(white: 0.0, alpha: 1)])?.draw(in: wall, angle: -90)
        NSColor.white.withAlphaComponent(0.10).setStroke(); wall.lineWidth = 1; wall.stroke()

        let path = NSBezierPath(roundedRect: p, xRadius: 30, yRadius: 30)
        NSGradient(colors: [NSColor(white: 0.20, alpha: 1), NSColor(white: 0.07, alpha: 1), NSColor(white: 0.03, alpha: 1)],
                   atLocations: [0, 0.5, 1], colorSpace: .genericGray)?.draw(in: path, angle: -90)

        NSGraphicsContext.saveGraphicsState()
        path.addClip()
        NSColor.white.withAlphaComponent(0.045).setStroke()
        let g = NSBezierPath(); g.lineWidth = 0.5
        var x = p.minX; while x < p.maxX { g.move(to: NSPoint(x: x, y: p.minY)); g.line(to: NSPoint(x: x, y: p.maxY)); x += 28 }
        var y = p.minY; while y < p.maxY { g.move(to: NSPoint(x: p.minX, y: y)); g.line(to: NSPoint(x: p.maxX, y: y)); y += 28 }
        g.stroke()
        // soft sheen across the top
        NSGradient(colors: [NSColor.white.withAlphaComponent(0.10), .clear])?
            .draw(in: NSRect(x: p.minX, y: p.midY, width: p.width, height: p.height / 2), angle: -90)
        NSGraphicsContext.restoreGraphicsState()

        // bevel: dim rim all round, bright rim on the top edge
        NSColor.white.withAlphaComponent(0.16).setStroke(); path.lineWidth = 1; path.stroke()
        NSGraphicsContext.saveGraphicsState()
        NSRect(x: p.minX, y: p.maxY - 36, width: p.width, height: 36).clip()
        NSColor.white.withAlphaComponent(0.55).setStroke()
        let hi = NSBezierPath(roundedRect: p.insetBy(dx: 1, dy: 1), xRadius: 29, yRadius: 29); hi.lineWidth = 1.2; hi.stroke()
        NSGraphicsContext.restoreGraphicsState()

        // edge zone labels
        let para = NSMutableParagraphStyle(); para.alignment = .center
        func edge(_ t: String, _ r: NSRect) {
            NSAttributedString(string: t, attributes: [.font: Neon.mono(9, .medium), .foregroundColor: NSColor.white.withAlphaComponent(0.45),
                                                       .kern: 1.5, .paragraphStyle: para]).draw(in: r)
        }
        edge("VOL\n▲ ▼", NSRect(x: p.minX + 8, y: p.midY + 10, width: 44, height: 32))
        edge("BRIGHT\n▲ ▼", NSRect(x: p.maxX - 56, y: p.midY + 10, width: 52, height: 32))
        edge("KEYBOARD  ◀ ▶", NSRect(x: p.midX - 80, y: p.maxY - 24, width: 160, height: 14))
        edge("SPACES  ◀ ▶", NSRect(x: p.midX - 80, y: p.minY + 10, width: 160, height: 14))

        // edge-tap spheres
        for k in TrackpadView.edges {
            let c = center(k), sel = k == selected
            sphere(c, 13, sel: sel)
            let on = (config.corners[k]?.maxLevel ?? 0) > 0 || config.corners[k]?.hold != nil
            let dot = NSBezierPath(ovalIn: NSRect(x: c.x - 3, y: c.y - 3, width: 6, height: 6))
            let ink = sel ? NSColor.black : NSColor.white
            if on { ink.withAlphaComponent(0.85).setFill(); dot.fill() } else { ink.withAlphaComponent(0.35).setStroke(); dot.lineWidth = 1; dot.stroke() }
        }

        // corner spheres: four dots = single / double / triple / hold
        for k in TrackpadView.corners {
            let c = center(k), sel = k == selected
            sphere(c, 26, sel: sel)
            let acts = config.corners[k] ?? CornerActions()
            let ink = sel ? NSColor.black : NSColor.white
            for i in 1...4 {
                let dot = NSBezierPath(ovalIn: NSRect(x: c.x - 18 + CGFloat(i - 1) * 11, y: c.y - 3, width: 6, height: 6))
                if (i == 4 ? acts.hold : acts.action(i)) != nil { ink.withAlphaComponent(0.85).setFill(); dot.fill() }
                else { ink.withAlphaComponent(0.35).setStroke(); dot.lineWidth = 1; dot.stroke() }
            }
        }
    }

    override func mouseDown(with e: NSEvent) {
        let pt = convert(e.locationInWindow, from: nil)
        for k in TrackpadView.edges where hypot(pt.x - center(k).x, pt.y - center(k).y) < 20 { selected = k; onSelect?(k); return }
        for k in TrackpadView.corners where hypot(pt.x - center(k).x, pt.y - center(k).y) < 36 { selected = k; onSelect?(k); return }
    }
}

// MARK: - Settings window

final class SettingsController: NSObject, NSWindowDelegate, NSTextFieldDelegate {
    static var shared: SettingsController?
    static func show() {
        if shared == nil { shared = SettingsController() }
        NSApp.activate(ignoringOtherApps: true)
        shared?.window.makeKeyAndOrderFront(nil)
    }

    let window: NSWindow
    let pad: TrackpadView
    let heading: NSTextField
    let status: NSTextField
    var popups: [NSPopUpButton] = [], fields: [NSTextField] = [], browses: [NSButton] = []
    var rowViews: [[NSView]] = []
    var fingerButtons: [NSButton] = []
    var selected = "topRight"
    let types: [String?] = [nil, "app", "url", "shell"]
    let tapNames = ["1× TAP  //  SINGLE", "2× TAP  //  DOUBLE", "3× TAP  //  TRIPLE", "HOLD  //  PRESS & HOLD"]

    override init() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 920, height: 560),
                          styleMask: [.titled, .closable, .fullSizeContentView], backing: .buffered, defer: false)
        window.titlebarAppearsTransparent = true; window.titleVisibility = .hidden
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = .black; window.isReleasedWhenClosed = false
        window.center()
        let root = NSView(frame: window.contentRect(forFrameRect: window.frame))
        root.wantsLayer = true
        let glow = CAGradientLayer()
        glow.frame = root.bounds
        glow.type = .radial; glow.startPoint = CGPoint(x: 0.1, y: 0.95); glow.endPoint = CGPoint(x: 0.9, y: 0.2)
        glow.colors = [NSColor.white.withAlphaComponent(0.07).cgColor, NSColor.clear.cgColor]
        root.layer?.addSublayer(glow)
        window.contentView = root

        root.addSubview(neonText("GESSY", size: 34, color: Neon.cyan, weight: .heavy, kern: 8, glow: true, frame: NSRect(x: 36, y: 486, width: 300, height: 44)))
        root.addSubview(neonText("TRACKPAD GESTURE MATRIX", size: 10, color: Neon.dim, kern: 4, frame: NSRect(x: 38, y: 464, width: 300, height: 14)))

        pad = TrackpadView(frame: NSRect(x: 26, y: 84, width: 450, height: 360))
        root.addSubview(pad)
        root.addSubview(neonText("▸ PICK A NODE", size: 10, color: Neon.dim, kern: 2, frame: NSRect(x: 38, y: 60, width: 170, height: 14)))
        status = neonText("● AUTO-SYNC ACTIVE", size: 10, color: Neon.cyan.withAlphaComponent(0.7), kern: 2, frame: NSRect(x: 500, y: 28, width: 380, height: 14))
        root.addSubview(status)

        let panel = NSView(frame: NSRect(x: 500, y: 56, width: 390, height: 440))
        panel.wantsLayer = true
        panel.layer?.cornerRadius = 16; panel.layer?.borderWidth = 1
        panel.layer?.borderColor = NSColor.white.withAlphaComponent(0.14).cgColor
        let pg = CAGradientLayer()
        pg.frame = panel.bounds; pg.cornerRadius = 16
        pg.colors = [NSColor(white: 0.12, alpha: 1).cgColor, NSColor(white: 0.03, alpha: 1).cgColor]
        pg.startPoint = CGPoint(x: 0.5, y: 1); pg.endPoint = CGPoint(x: 0.5, y: 0)
        panel.layer?.addSublayer(pg)
        let rim = CALayer()   // lit top edge
        rim.frame = CGRect(x: 14, y: panel.bounds.height - 1, width: panel.bounds.width - 28, height: 1)
        rim.backgroundColor = NSColor.white.withAlphaComponent(0.45).cgColor
        panel.layer?.addSublayer(rim)
        root.addSubview(panel)
        heading = neonText("", size: 18, color: Neon.magenta, weight: .bold, kern: 3, glow: true, frame: NSRect(x: 20, y: 392, width: 350, height: 28))
        panel.addSubview(heading)

        super.init()
        window.delegate = self
        pad.onSelect = { [weak self] k in self?.select(k) }

        for k in ["threeFinger", "fourFinger"] {
            let n = k == "threeFinger" ? 0 : 1
            let fb = neonButton(k == "threeFinger" ? "3-FINGER TAP" : "4-FINGER TAP", color: Neon.cyan,
                                frame: NSRect(x: 230 + CGFloat(n) * 124, y: 54, width: 116, height: 26), target: self, action: #selector(fingerPicked(_:)))
            fb.tag = n; root.addSubview(fb); fingerButtons.append(fb)
        }

        for i in 0..<4 {
            let top = 358 - CGFloat(i) * 92
            var views: [NSView] = []
            let lab = neonText(tapNames[i], size: 10, color: Neon.cyan, weight: .semibold, kern: 3, frame: NSRect(x: 20, y: top, width: 350, height: 14))
            panel.addSubview(lab); views.append(lab)
            let pop = NSPopUpButton(frame: NSRect(x: 20, y: top - 36, width: 115, height: 28), pullsDown: false)
            pop.addItems(withTitles: ["— NONE", "APP", "URL", "SHELL"])
            pop.font = Neon.mono(11, .medium); pop.tag = i
            pop.target = self; pop.action = #selector(typeChanged(_:))
            panel.addSubview(pop); popups.append(pop); views.append(pop)

            let box = NSView(frame: NSRect(x: 143, y: top - 36, width: 150, height: 28))
            box.wantsLayer = true; box.layer?.cornerRadius = 6; box.layer?.borderWidth = 1
            box.layer?.borderColor = NSColor.white.withAlphaComponent(0.16).cgColor
            box.layer?.backgroundColor = NSColor.black.cgColor
            let inner = CALayer()   // recessed look: dark top lip, faint lit bottom
            inner.frame = CGRect(x: 1, y: box.bounds.height - 3, width: box.bounds.width - 2, height: 2)
            inner.backgroundColor = NSColor.white.withAlphaComponent(0.0).cgColor
            box.layer?.shadowColor = NSColor.white.cgColor; box.layer?.shadowOpacity = 0.10
            box.layer?.shadowOffset = CGSize(width: 0, height: -1); box.layer?.shadowRadius = 0
            let f = NSTextField(frame: NSRect(x: 8, y: 5, width: 134, height: 18))
            f.isBordered = false; f.drawsBackground = false; f.focusRingType = .none
            f.font = Neon.mono(12); f.textColor = .white; f.tag = i; f.delegate = self
            box.addSubview(f); panel.addSubview(box); fields.append(f); views.append(box)

            let br = neonButton("BROWSE", color: Neon.cyan, frame: NSRect(x: 301, y: top - 36, width: 69, height: 28), target: self, action: #selector(browse(_:)))
            br.tag = i; panel.addSubview(br); browses.append(br)
            rowViews.append(views)
        }
        panel.addSubview(neonText("app name  ·  link  ·  terminal command", size: 9, color: Neon.dim.withAlphaComponent(0.3), kern: 1, frame: NSRect(x: 20, y: 14, width: 350, height: 12)))
        select("topRight")
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(nil)   // don't start with a text field focused
    }

    func select(_ k: String) {
        selected = k; pad.selected = k
        heading.attributedStringValue = NSAttributedString(string: (TrackpadView.names[k] ?? k) + "  //  PROGRAM", attributes: [
            .font: Neon.mono(18, .bold), .foregroundColor: Neon.magenta, .kern: 3])
        let acts = config.corners[k] ?? CornerActions()
        for fb in fingerButtons {
            let on = (fb.tag == 0 ? "threeFinger" : "fourFinger") == k
            fb.layer?.borderColor = (on ? Neon.magenta : Neon.cyan).withAlphaComponent(on ? 1 : 0.45).cgColor
        }
        let isFinger = k.hasSuffix("Finger")
        for i in 0..<4 {
            let a = i == 3 ? acts.hold : acts.action(i + 1)
            popups[i].selectItem(at: types.firstIndex(where: { $0 == a?.type }) ?? 0)
            fields[i].stringValue = a?.value ?? ""
            refresh(i)
            if i == 3 { rowViews[3].forEach { $0.isHidden = isFinger } }  // hold makes no sense for finger taps
        }
    }

    @objc func fingerPicked(_ b: NSButton) { select(b.tag == 0 ? "threeFinger" : "fourFinger") }

    func refresh(_ i: Int) {
        let t = types[popups[i].indexOfSelectedItem]
        fields[i].isEnabled = t != nil
        browses[i].isHidden = t != "app" || (i == 3 && selected.hasSuffix("Finger"))
        let hint = ["app": "Safari", "url": "https://…", "shell": "say hello"][t ?? ""] ?? ""
        fields[i].placeholderAttributedString = NSAttributedString(string: hint, attributes: [.font: Neon.mono(12), .foregroundColor: NSColor(white: 1, alpha: 0.25)])
        fields[i].superview?.alphaValue = t == nil ? 0.4 : 1
    }

    @objc func typeChanged(_ s: NSPopUpButton) { refresh(s.tag); commit() }

    @objc func browse(_ s: NSButton) {
        let op = NSOpenPanel()
        op.directoryURL = URL(fileURLWithPath: "/Applications")
        op.allowedContentTypes = [.application]; op.allowsMultipleSelection = false
        op.beginSheetModal(for: window) { [weak self] r in
            guard r == .OK, let u = op.url, let self = self else { return }
            self.fields[s.tag].stringValue = u.deletingPathExtension().lastPathComponent
            self.commit()
        }
    }

    func controlTextDidChange(_ n: Notification) { commit() }

    func commit() {
        var acts = CornerActions()
        for i in 0..<4 {
            guard let t = types[popups[i].indexOfSelectedItem] else { continue }
            let v = fields[i].stringValue.trimmingCharacters(in: .whitespaces)
            if v.isEmpty { continue }
            let a = CornerAction(type: t, value: v)
            if i == 0 { acts.single = a } else if i == 1 { acts.double = a } else if i == 2 { acts.triple = a } else { acts.hold = a }
        }
        config.corners[selected] = acts
        config.save()
        pad.needsDisplay = true
        status.attributedStringValue = NSAttributedString(string: "● SAVED", attributes: [.font: Neon.mono(10), .foregroundColor: Neon.cyan, .kern: 2])
    }

    func windowWillClose(_ n: Notification) {
        window.delegate = nil
        window.contentView = nil
        SettingsController.shared = nil   // free the whole UI; it is rebuilt on demand
    }
}
