import Cocoa

// MARK: - Design tokens

enum UI {
    static let bg    = NSColor(srgbRed: 0.039, green: 0.039, blue: 0.043, alpha: 1)
    static let panel = NSColor(srgbRed: 0.062, green: 0.062, blue: 0.066, alpha: 1)
    static let line  = NSColor.white.withAlphaComponent(0.10)
    static let cream = NSColor(srgbRed: 0.92, green: 0.865, blue: 0.80, alpha: 1)
    static let text  = NSColor.white.withAlphaComponent(0.92)
    static let dim   = NSColor.white.withAlphaComponent(0.42)
    static let green = NSColor(srgbRed: 0.20, green: 0.84, blue: 0.29, alpha: 1)

    static func mono(_ s: CGFloat, _ w: NSFont.Weight = .regular) -> NSFont { .monospacedSystemFont(ofSize: s, weight: w) }

    static func symbol(_ name: String, _ size: CGFloat = 14, _ weight: NSFont.Weight = .regular) -> NSImage? {
        NSImage(systemSymbolName: name, accessibilityDescription: nil)?
            .withSymbolConfiguration(NSImage.SymbolConfiguration(pointSize: size, weight: weight))
    }
    static func tinted(_ img: NSImage, _ color: NSColor) -> NSImage {
        let i = img.copy() as! NSImage
        i.lockFocus(); color.set(); NSRect(origin: .zero, size: i.size).fill(using: .sourceAtop); i.unlockFocus()
        i.isTemplate = false
        return i
    }
    static func label(_ t: String, _ size: CGFloat, _ w: NSFont.Weight = .regular, _ color: NSColor = UI.text,
                      kern: CGFloat = 0, oblique: Bool = false, frame: NSRect) -> NSTextField {
        let l = NSTextField(labelWithString: "")
        var a: [NSAttributedString.Key: Any] = [.font: mono(size, w), .foregroundColor: color, .kern: kern]
        if oblique { a[.obliqueness] = 0.2 }
        l.attributedStringValue = NSAttributedString(string: t, attributes: a)
        l.frame = frame
        return l
    }
    static func rule(_ f: NSRect) -> NSView {
        let v = FView(frame: f); v.wantsLayer = true; v.layer?.backgroundColor = line.cgColor; return v
    }

    /// Icon for an app given its friendly name or a path to a .app
    static var iconCache: [String: NSImage] = [:]
    static func appIcon(_ name: String) -> NSImage? {
        if let c = iconCache[name] { return c }
        var candidates = [name]
        for dir in ["/Applications", "/System/Applications", "/System/Applications/Utilities", "/Applications/Utilities",
                    NSHomeDirectory() + "/Applications"] { candidates.append("\(dir)/\(name).app") }
        for p in candidates where p.hasSuffix(".app") && FileManager.default.fileExists(atPath: p) {
            let i = NSWorkspace.shared.icon(forFile: p); iconCache[name] = i; return i
        }
        return nil
    }
}

class FView: NSView { override var isFlipped: Bool { true } }

// MARK: - Dropdown (icon + label + chevron, opens a menu)

final class DropdownView: FView {
    var items: [(String, String)] = []   // (title, SF symbol)
    var selected = 0 { didSet { needsDisplay = true } }
    var onChange: ((Int) -> Void)?
    var enabledLook = true

    override func draw(_ dirty: NSRect) {
        let r = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 10, yRadius: 10)
        NSColor.white.withAlphaComponent(0.04).setFill(); r.fill()
        UI.line.setStroke(); r.lineWidth = 1; r.stroke()
        guard selected < items.count else { return }
        let (t, s) = items[selected]
        if let img = UI.symbol(s, 13) {
            let tinted = UI.tinted(img, UI.text)
            tinted.draw(in: NSRect(x: 12, y: (bounds.height - tinted.size.height) / 2, width: tinted.size.width, height: tinted.size.height))
        }
        NSAttributedString(string: t, attributes: [.font: UI.mono(13, .medium), .foregroundColor: UI.text])
            .draw(at: NSPoint(x: 38, y: (bounds.height - 16) / 2))
        if let ch = UI.symbol("chevron.down", 9, .semibold) {
            let c = UI.tinted(ch, UI.dim)
            c.draw(in: NSRect(x: bounds.width - 22, y: (bounds.height - c.size.height) / 2, width: c.size.width, height: c.size.height))
        }
    }
    override func mouseDown(with e: NSEvent) {
        let m = NSMenu()
        for (i, it) in items.enumerated() {
            let mi = NSMenuItem(title: it.0, action: #selector(pick(_:)), keyEquivalent: "")
            mi.target = self; mi.tag = i; mi.image = UI.symbol(it.1, 13)
            mi.state = i == selected ? .on : .off
            m.addItem(mi)
        }
        m.popUp(positioning: nil, at: NSPoint(x: 0, y: bounds.height + 4), in: self)
    }
    @objc func pick(_ s: NSMenuItem) { selected = s.tag; onChange?(s.tag) }
}

// MARK: - Value field (leading icon + text)

final class FieldBox: FView {
    let icon = NSImageView(), field = NSTextField()
    override init(frame: NSRect) {
        super.init(frame: frame)
        icon.frame = NSRect(x: 10, y: (frame.height - 20) / 2, width: 20, height: 20); icon.imageScaling = .scaleProportionallyUpOrDown
        field.frame = NSRect(x: 38, y: (frame.height - 18) / 2, width: frame.width - 48, height: 18)
        field.isBordered = false; field.drawsBackground = false; field.focusRingType = .none
        field.font = UI.mono(13); field.textColor = UI.text
        addSubview(icon); addSubview(field)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ dirty: NSRect) {
        let r = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 10, yRadius: 10)
        NSColor.black.withAlphaComponent(0.35).setFill(); r.fill()
        UI.line.setStroke(); r.lineWidth = 1; r.stroke()
    }
}

// MARK: - Segmented selector and pill button

final class SegmentedView: FView {
    var items: [(String, String)] = []   // (title, key)
    var selectedKey: String? { didSet { needsDisplay = true } }
    var onSelect: ((String) -> Void)?
    override func draw(_ dirty: NSRect) {
        let r = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 14, yRadius: 14)
        NSColor.white.withAlphaComponent(0.035).setFill(); r.fill(); UI.line.setStroke(); r.stroke()
        let w = bounds.width / CGFloat(items.count)
        for (i, it) in items.enumerated() {
            let cell = NSRect(x: CGFloat(i) * w, y: 0, width: w, height: bounds.height)
            let sel = it.1 == selectedKey
            if sel {
                let p = NSBezierPath(roundedRect: cell.insetBy(dx: 4, dy: 4), xRadius: 11, yRadius: 11)
                UI.cream.setFill(); p.fill()
            } else if i > 0 && items[i - 1].1 != selectedKey {
                UI.line.setFill(); NSRect(x: cell.minX, y: 12, width: 1, height: bounds.height - 24).fill()
            }
            let s = NSAttributedString(string: it.0, attributes: [.font: NSFont.systemFont(ofSize: 13.5, weight: .medium),
                                                                 .foregroundColor: sel ? NSColor(white: 0.08, alpha: 1) : UI.text.withAlphaComponent(0.85)])
            s.draw(at: NSPoint(x: cell.midX - s.size().width / 2, y: (bounds.height - s.size().height) / 2))
        }
    }
    override func mouseDown(with e: NSEvent) {
        let x = convert(e.locationInWindow, from: nil).x
        let i = min(items.count - 1, max(0, Int(x / (bounds.width / CGFloat(items.count)))))
        selectedKey = items[i].1; onSelect?(items[i].1)
    }
}

final class PillButton: FView {
    var title = ""
    var selected = false { didSet { needsDisplay = true } }
    var onClick: (() -> Void)?
    override func draw(_ dirty: NSRect) {
        let r = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 13, yRadius: 13)
        (selected ? UI.cream : NSColor.white.withAlphaComponent(0.06)).setFill(); r.fill()
        if !selected { UI.line.setStroke(); r.stroke() }
        let s = NSAttributedString(string: title, attributes: [.font: NSFont.systemFont(ofSize: 13.5, weight: .medium),
                                                              .foregroundColor: selected ? NSColor(white: 0.08, alpha: 1) : UI.text])
        s.draw(at: NSPoint(x: (bounds.width - s.size().width) / 2, y: (bounds.height - s.size().height) / 2))
    }
    override func mouseDown(with e: NSEvent) { onClick?() }
}

// MARK: - Trackpad schematic

final class PadView: FView {
    static let corners = ["topLeft", "topRight", "bottomLeft", "bottomRight"]
    static let edges = ["edgeTop", "edgeBottom", "edgeLeft", "edgeRight"]
    static let names = ["topLeft": "Top Left", "topRight": "Top Right", "bottomLeft": "Bottom Left", "bottomRight": "Bottom Right",
                        "edgeTop": "Top Edge", "edgeBottom": "Bottom Edge", "edgeLeft": "Left Edge", "edgeRight": "Right Edge",
                        "threeFinger": "3-Finger Tap", "fourFinger": "4-Finger Tap"]
    var selected = "topRight" { didSet { needsDisplay = true } }
    var onSelect: ((String) -> Void)?

    func center(_ k: String) -> NSPoint {
        let w = bounds.width, h = bounds.height
        switch k {
        case "topLeft": return NSPoint(x: w * 0.16, y: h * 0.23)
        case "topRight": return NSPoint(x: w * 0.84, y: h * 0.23)
        case "bottomLeft": return NSPoint(x: w * 0.16, y: h * 0.78)
        case "bottomRight": return NSPoint(x: w * 0.84, y: h * 0.78)
        case "edgeTop": return NSPoint(x: w * 0.5, y: h * 0.22)
        case "edgeBottom": return NSPoint(x: w * 0.5, y: h * 0.80)
        case "edgeLeft": return NSPoint(x: w * 0.075, y: h * 0.52)
        default: return NSPoint(x: w * 0.925, y: h * 0.52)
        }
    }

    func node(_ c: NSPoint, _ r: CGFloat, sel: Bool, dots: [Bool]) {
        let rect = NSRect(x: c.x - r, y: c.y - r, width: 2 * r, height: 2 * r)
        let o = NSBezierPath(ovalIn: rect)
        NSGraphicsContext.saveGraphicsState()
        if sel { let s = NSShadow(); s.shadowColor = UI.cream.withAlphaComponent(0.75); s.shadowBlurRadius = 24; s.set() }
        NSColor(white: sel ? 0.12 : 0.085, alpha: 1).setFill(); o.fill()
        NSGraphicsContext.restoreGraphicsState()
        (sel ? UI.cream : NSColor.white.withAlphaComponent(0.32)).setStroke(); o.lineWidth = sel ? 2 : 1.2; o.stroke()
        let gap: CGFloat = 11, total = gap * CGFloat(dots.count - 1)
        for (i, on) in dots.enumerated() {
            let d = NSBezierPath(ovalIn: NSRect(x: c.x - total / 2 + CGFloat(i) * gap - 3, y: c.y - 3, width: 6, height: 6))
            let ink = sel ? UI.cream : NSColor.white
            if on { ink.setFill(); d.fill() } else { ink.withAlphaComponent(0.55).setStroke(); d.lineWidth = 1; d.stroke() }
        }
    }

    override func draw(_ dirty: NSRect) {
        let p = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.5, dy: 0.5), xRadius: 26, yRadius: 26)
        UI.panel.setFill(); p.fill()
        NSGraphicsContext.saveGraphicsState(); p.addClip()
        NSColor.white.withAlphaComponent(0.028).setStroke()
        let g = NSBezierPath(); g.lineWidth = 0.5
        var x: CGFloat = 0; while x < bounds.width { g.move(to: NSPoint(x: x, y: 0)); g.line(to: NSPoint(x: x, y: bounds.height)); x += 30 }
        var y: CGFloat = 0; while y < bounds.height { g.move(to: NSPoint(x: 0, y: y)); g.line(to: NSPoint(x: bounds.width, y: y)); y += 30 }
        g.stroke(); NSGraphicsContext.restoreGraphicsState()
        UI.line.setStroke(); p.lineWidth = 1; p.stroke()

        // connecting lines
        NSColor.white.withAlphaComponent(0.20).setStroke()
        let l = NSBezierPath(); l.lineWidth = 1
        func seg(_ a: String, _ b: String) { l.move(to: center(a)); l.line(to: center(b)) }
        seg("topLeft", "bottomLeft"); seg("topRight", "bottomRight"); seg("edgeTop", "edgeBottom"); seg("edgeLeft", "edgeRight")
        l.stroke()
        let c = NSPoint(x: bounds.width / 2, y: center("edgeLeft").y)
        let plus = NSBezierPath(); plus.lineWidth = 1
        plus.move(to: NSPoint(x: c.x - 6, y: c.y)); plus.line(to: NSPoint(x: c.x + 6, y: c.y))
        plus.move(to: NSPoint(x: c.x, y: c.y - 6)); plus.line(to: NSPoint(x: c.x, y: c.y + 6))
        NSColor.white.withAlphaComponent(0.6).setStroke(); plus.stroke()

        // labels
        func text(_ t: String, at pt: NSPoint, center: Bool = true, size: CGFloat = 12, color: NSColor = UI.text) {
            let s = NSAttributedString(string: t, attributes: [.font: UI.mono(size, .medium), .foregroundColor: color, .kern: 1.4])
            s.draw(at: center ? NSPoint(x: pt.x - s.size().width / 2, y: pt.y) : pt)
        }
        let pill = NSRect(x: bounds.midX - 90, y: bounds.height * 0.045, width: 180, height: 32)
        let pp = NSBezierPath(roundedRect: pill, xRadius: 12, yRadius: 12)
        NSColor.white.withAlphaComponent(0.04).setFill(); pp.fill(); UI.line.setStroke(); pp.stroke()
        if let k = UI.symbol("keyboard", 13) { let t = UI.tinted(k, UI.text); t.draw(at: NSPoint(x: pill.minX + 16, y: pill.midY - t.size.height / 2), from: .zero, operation: .sourceOver, fraction: 1) }
        text("Keyboard", at: NSPoint(x: pill.minX + 46, y: pill.midY - 8), center: false, size: 13)
        text("◀  ▶", at: NSPoint(x: pill.maxX - 34, y: pill.midY - 7), size: 9, color: UI.dim)
        text("VOL", at: NSPoint(x: center("edgeLeft").x + 12, y: center("edgeLeft").y - 62), size: 11, color: UI.dim)
        text("▲ ▼", at: NSPoint(x: center("edgeLeft").x + 12, y: center("edgeLeft").y - 44), size: 9, color: UI.dim)
        text("BRIGHT", at: NSPoint(x: center("edgeRight").x - 12, y: center("edgeRight").y - 62), size: 11, color: UI.dim)
        text("▲ ▼", at: NSPoint(x: center("edgeRight").x - 12, y: center("edgeRight").y - 44), size: 9, color: UI.dim)
        text("SPACES  ◀ ▶", at: NSPoint(x: bounds.midX, y: bounds.height * 0.90), size: 11, color: UI.dim)

        for k in PadView.edges {
            let a = config.corners[k] ?? CornerActions()
            node(center(k), 12, sel: k == selected, dots: [a.maxLevel > 0 || a.hold != nil])
        }
        for k in PadView.corners {
            let a = config.corners[k] ?? CornerActions()
            node(center(k), 29, sel: k == selected, dots: [a.single != nil, a.double != nil, a.triple != nil, a.hold != nil])
        }
    }

    override func mouseDown(with e: NSEvent) {
        let pt = convert(e.locationInWindow, from: nil)
        for k in PadView.edges where hypot(pt.x - center(k).x, pt.y - center(k).y) < 20 { selected = k; onSelect?(k); return }
        for k in PadView.corners where hypot(pt.x - center(k).x, pt.y - center(k).y) < 36 { selected = k; onSelect?(k); return }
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

    struct Row { let icon: NSImageView; let views: [NSView]; let dd: DropdownView; let box: FieldBox; let folder: NSButton }

    let window: NSWindow
    let pad: PadView
    let seg = SegmentedView()
    let subtitle: NSTextField
    let dot = FView()
    var rows: [Row] = []
    var finger: [PillButton] = []
    var selected = "topRight"
    var loading = false
    let types: [String?] = [nil, "app", "url", "shell"]
    let typeItems = [("None", "nosign"), ("App", "square.grid.2x2"), ("URL", "globe"), ("Shell", "terminal")]
    let rowTitles = [("1× Tap", "Single"), ("2× Tap", "Double"), ("3× Tap", "Triple"), ("Hold", "Press & Hold")]

    override init() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 1180, height: 620),
                          styleMask: [.titled, .closable, .miniaturizable, .fullSizeContentView], backing: .buffered, defer: false)
        window.titlebarAppearsTransparent = true; window.titleVisibility = .hidden
        window.appearance = NSAppearance(named: .darkAqua)
        window.backgroundColor = UI.bg; window.isReleasedWhenClosed = false
        window.center()
        let root = FView(frame: NSRect(x: 0, y: 0, width: 1180, height: 620))
        window.contentView = root

        // header
        root.addSubview(UI.label("GESSY", 24, .heavy, kern: 9, frame: NSRect(x: 54, y: 40, width: 190, height: 30)))
        root.addSubview(UI.rule(NSRect(x: 218, y: 38, width: 1, height: 34)))
        root.addSubview(UI.label("Trackpad Gesture Matrix", 12.5, .regular, UI.dim, kern: 3, oblique: true, frame: NSRect(x: 240, y: 47, width: 320, height: 18)))
        dot.frame = NSRect(x: 866, y: 50, width: 9, height: 9); dot.wantsLayer = true
        dot.layer?.cornerRadius = 4.5; dot.layer?.backgroundColor = UI.green.cgColor
        root.addSubview(dot)
        root.addSubview(UI.label("Auto-Sync Active", 12.5, .regular, UI.text, kern: 1.5, frame: NSRect(x: 886, y: 45, width: 190, height: 18)))
        root.addSubview(UI.rule(NSRect(x: 1082, y: 40, width: 1, height: 28)))

        // left: pad
        pad = PadView(frame: NSRect(x: 44, y: 104, width: 456, height: 410))
        root.addSubview(pad)
        let scan = NSImageView(frame: NSRect(x: 54, y: 546, width: 24, height: 24))
        scan.image = UI.symbol("viewfinder", 20, .light).map { UI.tinted($0, UI.dim) }
        root.addSubview(scan)
        root.addSubview(UI.label("Pick a Node", 13, .regular, UI.text.withAlphaComponent(0.8), frame: NSRect(x: 90, y: 548, width: 140, height: 18)))
        for (i, t) in ["3-Finger Tap", "4-Finger Tap"].enumerated() {
            let b = PillButton(frame: NSRect(x: 252 + CGFloat(i) * 130, y: 537, width: 122, height: 40))
            b.title = t; finger.append(b); root.addSubview(b)
        }

        // divider
        root.addSubview(UI.rule(NSRect(x: 524, y: 108, width: 1, height: 460)))

        // right: heading + segmented
        root.addSubview(UI.label("PROGRAM", 28, .semibold, UI.text, kern: 10, frame: NSRect(x: 552, y: 100, width: 400, height: 36)))
        subtitle = UI.label("", 10.5, .regular, UI.dim, kern: 4.2, frame: NSRect(x: 553, y: 144, width: 580, height: 16))
        root.addSubview(subtitle)
        root.addSubview(UI.rule(NSRect(x: 552, y: 176, width: 576, height: 1)))
        seg.frame = NSRect(x: 552, y: 192, width: 576, height: 48)
        seg.items = [("Top Right", "topRight"), ("Top Left", "topLeft"), ("Bottom Right", "bottomRight"), ("Bottom Left", "bottomLeft")]
        root.addSubview(seg)

        super.init()
        window.delegate = self
        pad.onSelect = { [weak self] k in self?.select(k) }
        seg.onSelect = { [weak self] k in self?.select(k) }
        for (i, b) in finger.enumerated() { b.onClick = { [weak self] in self?.select(i == 0 ? "threeFinger" : "fourFinger") } }

        // gear
        let gear = NSButton(frame: NSRect(x: 1098, y: 38, width: 36, height: 36))
        gear.isBordered = false; gear.image = UI.symbol("gearshape", 18, .regular).map { UI.tinted($0, UI.text) }
        gear.target = self; gear.action = #selector(gearMenu(_:))
        root.addSubview(gear)

        // action rows
        for i in 0..<4 {
            let y = 268 + CGFloat(i) * 70
            let ibox = FView(frame: NSRect(x: 552, y: y + 4, width: 40, height: 40)); ibox.wantsLayer = true
            ibox.layer?.cornerRadius = 11; ibox.layer?.borderWidth = 1; ibox.layer?.borderColor = UI.line.cgColor
            ibox.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.04).cgColor
            let iv = NSImageView(frame: NSRect(x: 8, y: 8, width: 24, height: 24))
            let name = i == 3 ? "hand.point.up.left.fill" : "hand.tap"
            iv.image = (UI.symbol(name, 18) ?? UI.symbol("hand.point.up", 18)).map { UI.tinted($0, UI.text) }
            ibox.addSubview(iv)
            let t1 = UI.label(rowTitles[i].0, 15, .semibold, UI.text, frame: NSRect(x: 608, y: y + 6, width: 100, height: 20))
            let t2 = UI.label(rowTitles[i].1, 11, .regular, UI.dim, kern: 0.5, frame: NSRect(x: 608, y: y + 28, width: 102, height: 16))
            let div = UI.rule(NSRect(x: 712, y: y + 4, width: 1, height: 40))
            let dd = DropdownView(frame: NSRect(x: 728, y: y + 2, width: 124, height: 44)); dd.items = typeItems
            let box = FieldBox(frame: NSRect(x: 864, y: y + 2, width: 214, height: 44))
            box.field.tag = i; box.field.delegate = self
            let folder = NSButton(frame: NSRect(x: 1086, y: y + 2, width: 42, height: 44))
            folder.isBordered = false; folder.wantsLayer = true; folder.layer?.cornerRadius = 10
            folder.layer?.borderWidth = 1; folder.layer?.borderColor = UI.line.cgColor
            folder.layer?.backgroundColor = NSColor.white.withAlphaComponent(0.04).cgColor
            folder.image = UI.symbol("folder", 16).map { UI.tinted($0, UI.text) }; folder.tag = i
            folder.target = self; folder.action = #selector(browse(_:))
            let hair = UI.rule(NSRect(x: 552, y: y + 58, width: 576, height: 1)); hair.alphaValue = 0.7
            let all: [NSView] = [ibox, t1, t2, div, dd, box, folder] + (i < 3 ? [hair] : [])
            all.forEach { root.addSubview($0) }
            dd.onChange = { [weak self] idx in self?.typeChanged(i, idx) }
            rows.append(Row(icon: iv, views: all, dd: dd, box: box, folder: folder))
        }
        root.addSubview(UI.rule(NSRect(x: 552, y: 556, width: 576, height: 1)))
        root.addSubview(UI.label(">_   app name   ·   link   ·   terminal command", 11.5, .regular, UI.dim, kern: 1, frame: NSRect(x: 556, y: 572, width: 500, height: 16)))

        select(ProcessInfo.processInfo.environment["GESSY_SELECT"] ?? "topRight")
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(nil)
    }

    @objc func gearMenu(_ b: NSButton) {
        let m = NSMenu()
        m.addItem(withTitle: "Open Config File", action: #selector(openConfig), keyEquivalent: "").target = self
        m.addItem(withTitle: "Reload Config", action: #selector(reloadConfig), keyEquivalent: "").target = self
        m.popUp(positioning: nil, at: NSPoint(x: 0, y: b.bounds.height + 4), in: b)
    }
    @objc func openConfig() { NSWorkspace.shared.open(Config.url) }
    @objc func reloadConfig() { config = Config.load(); select(selected) }

    func select(_ k: String) {
        loading = true
        selected = k; pad.selected = k
        seg.selectedKey = PadView.corners.contains(k) ? k : nil
        for (i, b) in finger.enumerated() { b.selected = (i == 0 ? "threeFinger" : "fourFinger") == k }
        let name = (PadView.names[k] ?? k).uppercased()
        let sub = PadView.corners.contains(k) ? "ASSIGN ACTIONS TO A TRACKPAD GESTURE" : "\(name)  ·  ASSIGN ACTIONS"
        subtitle.attributedStringValue = NSAttributedString(string: sub, attributes: [.font: UI.mono(10.5), .foregroundColor: UI.dim, .kern: 4.2])
        let acts = config.corners[k] ?? CornerActions()
        let isFinger = k.hasSuffix("Finger")
        for i in 0..<4 {
            let a = i == 3 ? acts.hold : acts.action(i + 1)
            rows[i].dd.selected = types.firstIndex(where: { $0 == a?.type }) ?? 0
            rows[i].box.field.stringValue = a?.value ?? ""
            refresh(i)
            if i == 3 { rows[3].views.forEach { $0.isHidden = isFinger } }
        }
        if isFinger == false { refresh(3) }
        loading = false
    }

    func refresh(_ i: Int) {
        let t = types[rows[i].dd.selected]
        let r = rows[i]
        r.box.field.isEnabled = t != nil
        r.box.field.placeholderAttributedString = NSAttributedString(
            string: t == nil ? "No action assigned" : ["app": "App name", "url": "https://…", "shell": "command"][t!] ?? "",
            attributes: [.font: UI.mono(13), .foregroundColor: UI.dim])
        r.folder.isHidden = t != "app" || (i == 3 && selected.hasSuffix("Finger"))
        let v = r.box.field.stringValue
        switch t {
        case "app": r.box.icon.image = UI.appIcon(v) ?? UI.symbol("app.dashed", 16).map { UI.tinted($0, UI.dim) }
        case "url": r.box.icon.image = UI.symbol("globe", 15).map { UI.tinted($0, UI.text) }
        case "shell": r.box.icon.image = UI.symbol("terminal", 15).map { UI.tinted($0, UI.text) }
        default: r.box.icon.image = nil
        }
        r.box.alphaValue = t == nil ? 0.6 : 1
    }

    func typeChanged(_ i: Int, _ idx: Int) { refresh(i); commit() }

    @objc func browse(_ s: NSButton) {
        let op = NSOpenPanel()
        op.directoryURL = URL(fileURLWithPath: "/Applications")
        op.allowedContentTypes = [.application]; op.allowsMultipleSelection = false
        op.beginSheetModal(for: window) { [weak self] r in
            guard r == .OK, let u = op.url, let self = self else { return }
            self.rows[s.tag].box.field.stringValue = u.deletingPathExtension().lastPathComponent
            self.refresh(s.tag); self.commit()
        }
    }

    func controlTextDidChange(_ n: Notification) {
        if let f = n.object as? NSTextField { refresh(f.tag) }
        commit()
    }

    func commit() {
        if loading { return }
        var acts = CornerActions()
        for i in 0..<4 {
            guard let t = types[rows[i].dd.selected] else { continue }
            let v = rows[i].box.field.stringValue.trimmingCharacters(in: .whitespaces)
            if v.isEmpty { continue }
            let a = CornerAction(type: t, value: v)
            switch i { case 0: acts.single = a; case 1: acts.double = a; case 2: acts.triple = a; default: acts.hold = a }
        }
        config.corners[selected] = acts
        config.save()
        pad.needsDisplay = true
        dot.layer?.backgroundColor = UI.cream.cgColor
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) { [weak self] in self?.dot.layer?.backgroundColor = UI.green.cgColor }
    }

    func windowWillClose(_ n: Notification) {
        window.delegate = nil
        window.contentView = nil
        SettingsController.shared = nil   // free the whole UI; it is rebuilt on demand
    }
}
