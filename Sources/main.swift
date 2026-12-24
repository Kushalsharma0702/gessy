import Cocoa
import CoreAudio
import ApplicationServices

// MARK: - Config

struct CornerAction: Codable {
    var type: String   // "app" | "url" | "shell"
    var value: String
}

/// What a corner does on 1, 2 or 3 quick taps.
struct CornerActions: Codable {
    var single: CornerAction?
    var double: CornerAction?
    var triple: CornerAction?
    var hold: CornerAction?

    init(single: CornerAction? = nil, double: CornerAction? = nil, triple: CornerAction? = nil, hold: CornerAction? = nil) {
        self.single = single; self.double = double; self.triple = triple; self.hold = hold
    }
    enum K: String, CodingKey { case single, double, triple, hold, type, value }
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: K.self)
        if c.contains(.type) { // legacy config: one action = double tap
            double = try CornerAction(from: d)
        } else {
            single = try c.decodeIfPresent(CornerAction.self, forKey: .single)
            double = try c.decodeIfPresent(CornerAction.self, forKey: .double)
            triple = try c.decodeIfPresent(CornerAction.self, forKey: .triple)
            hold = try c.decodeIfPresent(CornerAction.self, forKey: .hold)
        }
    }
    func encode(to e: Encoder) throws {
        var c = e.container(keyedBy: K.self)
        try c.encodeIfPresent(single, forKey: .single)
        try c.encodeIfPresent(double, forKey: .double)
        try c.encodeIfPresent(triple, forKey: .triple)
        try c.encodeIfPresent(hold, forKey: .hold)
    }
    func action(_ taps: Int) -> CornerAction? { taps == 1 ? single : taps == 2 ? double : taps == 3 ? triple : nil }
    var maxLevel: Int { triple != nil ? 3 : double != nil ? 2 : single != nil ? 1 : 0 }
}

struct Config: Codable {
    var edgeWidth: Double = 0.10          // fraction of trackpad that counts as an "edge"
    var cornerSize: Double = 0.18         // fraction of trackpad that counts as a "corner"
    var doubleTapInterval: Double = 0.45  // seconds between the two corner taps
    var volumeGain: Double = 1.4          // full-height swipe = gain * 100%
    var brightnessGain: Double = 1.4
    var holdTime: Double = 0.6            // seconds to press-and-hold a corner/edge
    var keyboardGain: Double = 1.4        // full-width swipe = gain * 100%
    var keyboardStep: Double = 0.05       // fallback only       // horizontal travel per keyboard-brightness step
    var bottomSwipe: String = "spaces"    // "spaces" | "none"
    var typingGuard: Double = 1.0         // ignore new gestures this many seconds after a key press
    var maxTouchSize: Double = 2.5        // contacts bigger than this are treated as a palm (run with --debug to tune)
    var suppressCornerClicks: Bool = true // swallow the tap-to-click a corner tap generates
    var corners: [String: CornerActions] = [
        "topLeft":     CornerActions(double: CornerAction(type: "app", value: "Safari")),
        "topRight":    CornerActions(double: CornerAction(type: "app", value: "Calendar")),
        "bottomLeft":  CornerActions(double: CornerAction(type: "app", value: "Terminal")),
        "bottomRight": CornerActions(double: CornerAction(type: "app", value: "System Settings")),
    ]

    init() {}
    // Missing keys fall back to defaults, so older config files keep working after upgrades.
    init(from d: Decoder) throws {
        let c = try d.container(keyedBy: K.self), def = Config()
        edgeWidth = try c.decodeIfPresent(Double.self, forKey: .edgeWidth) ?? def.edgeWidth
        cornerSize = try c.decodeIfPresent(Double.self, forKey: .cornerSize) ?? def.cornerSize
        doubleTapInterval = try c.decodeIfPresent(Double.self, forKey: .doubleTapInterval) ?? def.doubleTapInterval
        volumeGain = try c.decodeIfPresent(Double.self, forKey: .volumeGain) ?? def.volumeGain
        brightnessGain = try c.decodeIfPresent(Double.self, forKey: .brightnessGain) ?? def.brightnessGain
        keyboardStep = try c.decodeIfPresent(Double.self, forKey: .keyboardStep) ?? def.keyboardStep
        holdTime = try c.decodeIfPresent(Double.self, forKey: .holdTime) ?? def.holdTime
        keyboardGain = try c.decodeIfPresent(Double.self, forKey: .keyboardGain) ?? def.keyboardGain
        bottomSwipe = try c.decodeIfPresent(String.self, forKey: .bottomSwipe) ?? def.bottomSwipe
        typingGuard = try c.decodeIfPresent(Double.self, forKey: .typingGuard) ?? def.typingGuard
        maxTouchSize = try c.decodeIfPresent(Double.self, forKey: .maxTouchSize) ?? def.maxTouchSize
        suppressCornerClicks = try c.decodeIfPresent(Bool.self, forKey: .suppressCornerClicks) ?? def.suppressCornerClicks
        corners = try c.decodeIfPresent([String: CornerActions].self, forKey: .corners) ?? def.corners
    }
    enum K: String, CodingKey { case edgeWidth, cornerSize, doubleTapInterval, volumeGain, brightnessGain, keyboardStep, keyboardGain, holdTime, bottomSwipe, typingGuard, maxTouchSize, suppressCornerClicks, corners }

    static let url: URL = ProcessInfo.processInfo.environment["GESSY_CONFIG"].map { URL(fileURLWithPath: $0) }
        ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".config/gessy/config.json")

    static func load() -> Config {
        if let data = try? Data(contentsOf: url),
           let cfg = try? JSONDecoder().decode(Config.self, from: data) { return cfg }
        let cfg = Config()
        cfg.save()
        return cfg
    }

    func save() {
        try? FileManager.default.createDirectory(at: Config.url.deletingLastPathComponent(),
                                                 withIntermediateDirectories: true)
        let enc = JSONEncoder()
        enc.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let d = try? enc.encode(self) { try? d.write(to: Config.url) }
    }
}

var config = Config.load()

// MARK: - System controls

enum Controls {
    // Volume via CoreAudio (virtual main volume, works on all output devices that have a volume)
    static func outputDevice() -> AudioDeviceID {
        var dev = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var addr = AudioObjectPropertyAddress(mSelector: kAudioHardwarePropertyDefaultOutputDevice,
                                              mScope: kAudioObjectPropertyScopeGlobal,
                                              mElement: kAudioObjectPropertyElementMain)
        AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &size, &dev)
        return dev
    }
    static let vmvc: AudioObjectPropertySelector = 0x766D7663 // 'vmvc' VirtualMainVolume

    static func getVolume() -> Double? {
        var v = Float32(0)
        var size = UInt32(4)
        var addr = AudioObjectPropertyAddress(mSelector: vmvc, mScope: kAudioDevicePropertyScopeOutput,
                                              mElement: kAudioObjectPropertyElementMain)
        let st = AudioObjectGetPropertyData(outputDevice(), &addr, 0, nil, &size, &v)
        return st == noErr ? Double(v) : nil
    }
    static func setVolume(_ level: Double) {
        var v = Float32(max(0, min(1, level)))
        var addr = AudioObjectPropertyAddress(mSelector: vmvc, mScope: kAudioDevicePropertyScopeOutput,
                                              mElement: kAudioObjectPropertyElementMain)
        AudioObjectSetPropertyData(outputDevice(), &addr, 0, nil, 4, &v)
        var mute = UInt32(v <= 0 ? 1 : 0)
        var maddr = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyMute,
                                               mScope: kAudioDevicePropertyScopeOutput,
                                               mElement: kAudioObjectPropertyElementMain)
        AudioObjectSetPropertyData(outputDevice(), &maddr, 0, nil, 4, &mute)
    }

    // Display brightness via private DisplayServices
    typealias GetB = @convention(c) (UInt32, UnsafeMutablePointer<Float>) -> Int32
    typealias SetB = @convention(c) (UInt32, Float) -> Int32
    static let ds = dlopen("/System/Library/PrivateFrameworks/DisplayServices.framework/DisplayServices", RTLD_NOW)
    static let getB: GetB? = ds.flatMap { dlsym($0, "DisplayServicesGetBrightness") }.map { unsafeBitCast($0, to: GetB.self) }
    static let setB: SetB? = ds.flatMap { dlsym($0, "DisplayServicesSetBrightness") }.map { unsafeBitCast($0, to: SetB.self) }

    static func getBrightness() -> Double? {
        var f = Float(0)
        guard let g = getB, g(CGMainDisplayID(), &f) == 0 else { return nil }
        return Double(f)
    }
    static func setBrightness(_ level: Double) {
        _ = setB?(CGMainDisplayID(), Float(max(0, min(1, level))))
    }

    // Keyboard backlight via private CoreBrightness (absolute level, like volume)
    typealias KGet = @convention(c) (AnyObject, Selector, UInt64) -> Float
    typealias KSet = @convention(c) (AnyObject, Selector, Float, UInt64) -> Bool
    static let kbClient: (obj: NSObject, id: UInt64)? = {
        dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness", RTLD_NOW)
        guard let cls = NSClassFromString("KeyboardBrightnessClient") as? NSObject.Type else { return nil }
        let o = cls.init()
        guard let ids = o.perform(NSSelectorFromString("copyKeyboardBacklightIDs"))?.takeRetainedValue() as? [NSNumber],
              let id = ids.first?.uint64Value else { return nil }
        return (o, id)
    }()
    static func getKeyboardBrightness() -> Double? {
        guard let k = kbClient else { return nil }
        let sel = NSSelectorFromString("brightnessForKeyboard:")
        return Double(unsafeBitCast(k.obj.method(for: sel), to: KGet.self)(k.obj, sel, k.id))
    }
    static func setKeyboardBrightness(_ level: Double) {
        guard let k = kbClient else { return }
        let sel = NSSelectorFromString("setBrightness:forKeyboard:")
        _ = unsafeBitCast(k.obj.method(for: sel), to: KSet.self)(k.obj, sel, Float(max(0, min(1, level))), k.id)
    }

    // Fallback: the illumination media keys (NX_KEYTYPE_ILLUMINATION_UP/DOWN)
    static func keyboardBacklight(up: Bool) {
        let key = up ? 21 : 22
        for down in [true, false] {
            let flags = (down ? 0xA00 : 0xB00)
            let data1 = (key << 16) | flags
            let ev = NSEvent.otherEvent(with: .systemDefined, location: .zero, modifierFlags: NSEvent.ModifierFlags(rawValue: UInt(flags)),
                                        timestamp: 0, windowNumber: 0, context: nil, subtype: 8, data1: data1, data2: -1)
            ev?.cgEvent?.post(tap: .cghidEventTap)
        }
    }

    // Switch Spaces with ctrl+arrow
    static func switchSpace(right: Bool) {
        let code: CGKeyCode = right ? 124 : 123
        for down in [true, false] {
            let e = CGEvent(keyboardEventSource: nil, virtualKey: code, keyDown: down)
            e?.flags = .maskControl
            e?.post(tap: .cghidEventTap)
        }
    }

    static func run(_ a: CornerAction) {
        let p = Process()
        switch a.type {
        case "app":   p.executableURL = URL(fileURLWithPath: "/usr/bin/open"); p.arguments = ["-a", a.value]
        case "url":   p.executableURL = URL(fileURLWithPath: "/usr/bin/open"); p.arguments = [a.value]
        case "shell": p.executableURL = URL(fileURLWithPath: "/bin/zsh");      p.arguments = ["-c", a.value]
        default: return
        }
        try? p.run()
    }
}

// MARK: - HUD

final class HUD {
    private var panel: NSPanel!
    private let label = NSTextField(labelWithString: "")
    private let bar = NSView()
    private let fill = NSView()
    private var hideTimer: Timer?

    private func build() {
        panel = NSPanel(contentRect: NSRect(x: 0, y: 0, width: 220, height: 64),
                        styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.level = .statusBar
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.ignoresMouseEvents = true
        panel.hasShadow = true
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]
        let fx = NSVisualEffectView(frame: panel.contentRect(forFrameRect: panel.frame))
        fx.material = .hudWindow; fx.state = .active; fx.wantsLayer = true; fx.layer?.cornerRadius = 14
        for v in [label, bar, fill] { v.removeFromSuperview() }
        label.frame = NSRect(x: 16, y: 34, width: 188, height: 20)
        label.font = .systemFont(ofSize: 13, weight: .medium)
        label.textColor = .labelColor
        bar.frame = NSRect(x: 16, y: 18, width: 188, height: 6)
        bar.wantsLayer = true; bar.layer?.cornerRadius = 3
        bar.layer?.backgroundColor = NSColor.tertiaryLabelColor.cgColor
        fill.wantsLayer = true; fill.layer?.cornerRadius = 3
        fill.layer?.backgroundColor = NSColor.labelColor.cgColor
        bar.addSubview(fill)
        fx.addSubview(label); fx.addSubview(bar)
        panel.contentView = fx
    }

    func show(_ text: String, level: Double?) {
        if panel == nil { build() }
        label.stringValue = text
        bar.isHidden = level == nil
        fill.frame = NSRect(x: 0, y: 0, width: 188 * CGFloat(max(0, min(1, level ?? 0))), height: 6)
        if let s = NSScreen.main {
            let f = s.visibleFrame
            panel.setFrameOrigin(NSPoint(x: f.midX - 110, y: f.minY + 90))
        }
        panel.alphaValue = 1
        panel.orderFrontRegardless()
        hideTimer?.invalidate()
        hideTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: false) { [weak self] _ in
            NSAnimationContext.runAnimationGroup({ $0.duration = 0.3; self?.panel.animator().alphaValue = 0 },
                                                 completionHandler: { self?.panel.orderOut(nil); self?.panel.contentView = nil; self?.panel = nil })
        }
    }
}

// MARK: - Gesture engine

final class Engine {
    enum Mode { case idle, pending, volume, brightness, keyboard, bottom, dead }
    var mode: Mode = .idle
    var enabled = true
    let hud = HUD()  // window is created on first use and freed after it fades

    var startX = 0.0, startY = 0.0, startT = 0.0
    var baseX = 0.0, baseY = 0.0, startLevel = 0.0
    var maxMove = 0.0
    var cursorFrozen = false
    var kbLabel = 0

    func corner(_ x: Double, _ y: Double) -> String? {
        let c = config.cornerSize
        let h = x < c ? "Left" : (x > 1 - c ? "Right" : nil)
        let v = y > 1 - c ? "top" : (y < c ? "bottom" : nil)
        if let h = h, let v = v { return v + h }
        return nil
    }

    func freezeCursor(_ on: Bool) {
        guard on != cursorFrozen else { return }
        cursorFrozen = on
        CGAssociateMouseAndMouseCursorPosition(on ? 0 : 1)
    }

    func end() { holdTimer?.invalidate(); freezeCursor(false); mode = .idle }

    func holdFired(_ t: String) {
        guard mode == .pending, maxMove < 0.03, let a = config.corners[t]?.hold else { return }
        mode = .dead
        suppressClicksUntil = CFAbsoluteTimeGetCurrent() + 0.3
        Controls.run(a)
        hud.show("HOLD \(t): \(a.value)", level: nil)
    }

    /// Called on main thread for every multitouch frame.
    var prevCount = 0, touchStart = 0.0
    var mfMax = 0, mfX = 0.0, mfY = 0.0, mfMove = 0.0, mfBad = false
    var holdTimer: Timer?

    func edgeTarget(_ x: Double, _ y: Double) -> String? {
        let e = config.edgeWidth
        if x < e { return "edgeLeft" }; if x > 1 - e { return "edgeRight" }
        if y > 1 - e { return "edgeTop" }; if y < e { return "edgeBottom" }
        return nil
    }
    func target(_ x: Double, _ y: Double) -> String? { corner(x, y) ?? edgeTarget(x, y) }

    func frame(count: Int, x: Double, y: Double, palm: Bool) {
        guard enabled else { if mode != .idle { end() }; return }
        let now = ProcessInfo.processInfo.systemUptime

        if count == 0 {
            if mode == .pending { handleTap(now: now) }
            else if mfMax >= 3, !mfBad, now - touchStart < 0.35, mfMove < 0.06 {
                registerTap(mfMax >= 4 ? "fourFinger" : "threeFinger")
            }
            mfMax = 0; mfMove = 0; mfBad = false; prevCount = 0
            end(); return
        }
        if prevCount == 0 { touchStart = now }
        prevCount = count
        if palm { if mode != .dead { freezeCursor(false); mode = .dead }; return }
        // Palm rejection: typing in progress -> never start (or continue) a gesture
        let sinceKey = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown)
        if mode == .idle && sinceKey < config.typingGuard { mode = .dead; return }
        if mode != .idle && mode != .dead && sinceKey < 0.25 { freezeCursor(false); mode = .dead; return }
        if count >= 3 {
            if mfMax == 0 { mfX = x; mfY = y; mfBad = sinceKey < config.typingGuard }
            mfMax = max(mfMax, count); mfMove = max(mfMove, hypot(x - mfX, y - mfY))
        }
        if count >= 2 { if mode != .dead { freezeCursor(false); mode = .dead }; return }
        if mode == .dead { return }

        switch mode {
        case .idle:
            startX = x; startY = y; startT = now; maxMove = 0; mode = .pending
            holdTimer?.invalidate()
            if let t = target(x, y), config.corners[t]?.hold != nil {
                holdTimer = Timer.scheduledTimer(withTimeInterval: config.holdTime, repeats: false) { [weak self] _ in self?.holdFired(t) }
            }
        case .pending:
            let dx = x - startX, dy = y - startY
            maxMove = max(maxMove, hypot(dx, dy))
            if maxMove > 0.03 { beginDrag(x: x, y: y, dx: dx, dy: dy) }
        case .volume:
            let lvl = max(0, min(1, startLevel + (y - baseY) * config.volumeGain))
            Controls.setVolume(lvl)
            hud.show(lvl <= 0 ? "Volume — Muted" : "Volume", level: lvl)
        case .brightness:
            let lvl = max(0, min(1, startLevel + (y - baseY) * config.brightnessGain))
            Controls.setBrightness(lvl)
            hud.show("Display Brightness", level: lvl)
        case .keyboard:
            if Controls.kbClient != nil {
                let lvl = max(0, min(1, startLevel + (x - baseX) * config.keyboardGain))
                Controls.setKeyboardBrightness(lvl)
                hud.show("Keyboard Brightness", level: lvl)
            } else {
                let step = config.keyboardStep
                while x - baseX > step  { Controls.keyboardBacklight(up: true);  baseX += step; hud.show("Keyboard Brightness  ▲", level: nil) }
                while baseX - x > step  { Controls.keyboardBacklight(up: false); baseX -= step; hud.show("Keyboard Brightness  ▼", level: nil) }
            }
        case .bottom:
            if config.bottomSwipe == "spaces", abs(x - baseX) > 0.25 {
                let right = x > baseX
                Controls.switchSpace(right: right)
                hud.show(right ? "Next Space  →" : "Previous Space  ←", level: nil)
                baseX = x
            }
        case .dead: break
        }
    }

    func beginDrag(x: Double, y: Double, dx: Double, dy: Double) {
        let e = config.edgeWidth
        baseX = x; baseY = y
        if abs(dy) > abs(dx) {
            if startX < e, let v = Controls.getVolume() {
                startLevel = v; mode = .volume; freezeCursor(true)
            } else if startX > 1 - e, let b = Controls.getBrightness() {
                startLevel = b; mode = .brightness; freezeCursor(true)
            } else { mode = .dead }
        } else {
            if startY > 1 - e { startLevel = Controls.getKeyboardBrightness() ?? 0; mode = .keyboard; freezeCursor(true) }
            else if startY < e { mode = .bottom; freezeCursor(true) }
            else { mode = .dead }
        }
    }

    var tapCorner: String?
    var tapCount = 0
    var tapTimer: Timer?

    func handleTap(now: Double) {
        guard now - startT < 0.25, maxMove < 0.04, let c = target(startX, startY),
              (config.corners[c]?.maxLevel ?? 0) > 0 else { return }  // unconfigured: let the click through
        if config.suppressCornerClicks { suppressClicksUntil = CFAbsoluteTimeGetCurrent() + 0.3 }
        registerTap(c)
    }

    func registerTap(_ c: String) {
        let acts = config.corners[c] ?? CornerActions()
        if acts.maxLevel == 0 { return }
        if tapCorner != c { fireTaps(); tapCorner = c; tapCount = 0 }
        tapCount += 1
        tapTimer?.invalidate()
        if tapCount >= min(acts.maxLevel, 3) {
            fireTaps()  // nothing more can follow: act immediately
        } else {
            tapTimer = Timer.scheduledTimer(withTimeInterval: config.doubleTapInterval, repeats: false) { [weak self] _ in self?.fireTaps() }
        }
    }

    func fireTaps() {
        tapTimer?.invalidate()
        defer { tapCorner = nil; tapCount = 0 }
        guard let c = tapCorner, let action = config.corners[c]?.action(tapCount) else { return }
        Controls.run(action)
        hud.show("\(tapCount)× \(c): \(action.value)", level: nil)
    }
}

let engine = Engine()
var suppressClicksUntil: CFAbsoluteTime = 0

// MARK: - Multitouch (private MultitouchSupport framework)

typealias MTCallback = @convention(c) (UnsafeMutableRawPointer?, UnsafeMutableRawPointer?, Int32, Double, Int32) -> Int32
typealias MTCreateList = @convention(c) () -> Unmanaged<CFArray>?
typealias MTRegister = @convention(c) (UnsafeMutableRawPointer, MTCallback) -> Void
typealias MTStart = @convention(c) (UnsafeMutableRawPointer, Int32) -> Void

var lastCount = 0
let debugSizes = CommandLine.arguments.contains("--debug")
let mtCallback: MTCallback = { _, fingers, n, _, _ in
    // Finger records are 96 bytes: state @20 (Int32), normalized x/y @32/@36 (Float).
    var x = 0.0, y = 0.0, count = 0, palm = false
    if let f = fingers, n > 0 {
        for i in 0..<Int(n) {
            let base = f + i * 96
            let state = base.load(fromByteOffset: 20, as: Int32.self)
            if state >= 3 && state <= 4 {  // making touch / touching
                let size = Double(base.load(fromByteOffset: 48, as: Float.self))
                if debugSizes { print(String(format: "size %.2f  x %.2f y %.2f", size, base.load(fromByteOffset: 32, as: Float.self), base.load(fromByteOffset: 36, as: Float.self))) }
                if size > config.maxTouchSize { palm = true }
                if count == 0 {
                    x = Double(base.load(fromByteOffset: 32, as: Float.self))
                    y = Double(base.load(fromByteOffset: 36, as: Float.self))
                }
                count += 1
            }
        }
    }
    let (cx, cy, cc, cp) = (x, y, count, palm)
    if cc == 0 && lastCount == 0 { return 0 }
    lastCount = cc
    DispatchQueue.main.async { engine.frame(count: cc, x: cx, y: cy, palm: cp) }
    return 0
}

func startMultitouch() -> Int {
    guard let h = dlopen("/System/Library/PrivateFrameworks/MultitouchSupport.framework/MultitouchSupport", RTLD_NOW),
          let l = dlsym(h, "MTDeviceCreateList"), let r = dlsym(h, "MTRegisterContactFrameCallback"),
          let s = dlsym(h, "MTDeviceStart") else { return 0 }
    let create = unsafeBitCast(l, to: MTCreateList.self)
    let register = unsafeBitCast(r, to: MTRegister.self)
    let start = unsafeBitCast(s, to: MTStart.self)
    guard let list = create()?.takeRetainedValue() else { return 0 }
    let n = CFArrayGetCount(list)
    for i in 0..<n {
        let dev = UnsafeMutableRawPointer(mutating: CFArrayGetValueAtIndex(list, i))!
        register(dev, mtCallback)
        start(dev, 0)
    }
    return n
}

// MARK: - Click suppression for corner taps

var clickTapInstalled = false

func installClickTap() {
    if clickTapInstalled { return }
    let mask: CGEventMask = [CGEventType.leftMouseDown, .leftMouseUp, .rightMouseDown, .rightMouseUp]
        .reduce(0) { $0 | (1 << CGEventMask($1.rawValue)) }
    guard let tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                      eventsOfInterest: mask, callback: { _, type, event, _ in
        if type == .tapDisabledByTimeout || type == .tapDisabledByUserInput { return Unmanaged.passUnretained(event) }
        if CFAbsoluteTimeGetCurrent() < suppressClicksUntil { return nil }
        return Unmanaged.passUnretained(event)
    }, userInfo: nil) else { return }
    let src = CFMachPortCreateRunLoopSource(nil, tap, 0)
    CFRunLoopAddSource(CFRunLoopGetMain(), src, .commonModes)
    CGEvent.tapEnable(tap: tap, enable: true)
    clickTapInstalled = true
}

// MARK: - App

/// Menu-bar glyph: a trackpad outline, a swipe trail and the "selected corner" dot. Template, so it follows light/dark.
func menuBarIcon() -> NSImage {
    let img = NSImage(size: NSSize(width: 20, height: 16), flipped: false) { _ in
        NSColor.black.set()
        let pad = NSBezierPath(roundedRect: NSRect(x: 1.5, y: 1.5, width: 17, height: 13), xRadius: 3.6, yRadius: 3.6)
        pad.lineWidth = 1.5; pad.stroke()
        NSBezierPath(ovalIn: NSRect(x: 11.6, y: 8.2, width: 4.2, height: 4.2)).fill()
        let t = NSBezierPath(); t.move(to: NSPoint(x: 5.5, y: 4.6)); t.line(to: NSPoint(x: 5.5, y: 9.6))
        t.lineWidth = 1.6; t.lineCapStyle = .round; t.stroke()
        return true
    }
    img.isTemplate = true
    return img
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    var item: NSStatusItem!
    var toggle: NSMenuItem!
    var grant: NSMenuItem!
    var trustTimer: Timer?

    func applicationDidFinishLaunching(_ n: Notification) {
        // Ask for Accessibility at most once ever; after that stay quiet and just watch for it being granted.
        if !AXIsProcessTrusted() && !UserDefaults.standard.bool(forKey: "askedAccessibility") {
            UserDefaults.standard.set(true, forKey: "askedAccessibility")
            _ = AXIsProcessTrustedWithOptions([kAXTrustedCheckOptionPrompt.takeUnretainedValue(): true] as CFDictionary)
        }
        item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.image = menuBarIcon()
        let m = NSMenu()
        toggle = NSMenuItem(title: "Enabled", action: #selector(toggleEnabled), keyEquivalent: "")
        toggle.state = .on; toggle.target = self
        m.addItem(toggle)
        m.addItem(withTitle: "Settings…", action: #selector(openSettings), keyEquivalent: ",").target = self
        m.addItem(withTitle: "Open Config File", action: #selector(openConfig), keyEquivalent: "").target = self
        m.removeItem(at: m.items.count - 1)
        grant = NSMenuItem(title: "⚠︎ Grant Accessibility Access…", action: #selector(openAccessibility), keyEquivalent: "")
        grant.target = self
        m.insertItem(grant, at: 0)
        m.addItem(withTitle: "Open Config…", action: #selector(openConfig), keyEquivalent: "").target = self
        m.addItem(withTitle: "Reload Config", action: #selector(reload), keyEquivalent: "").target = self
        m.addItem(.separator())
        m.addItem(withTitle: "Quit Gessy", action: #selector(quit), keyEquivalent: "q").target = self
        item.menu = m
        if startMultitouch() == 0 { NSLog("gessy: no multitouch devices found") }
        refreshTrust()
        if CommandLine.arguments.contains("--settings") { SettingsController.show() }
        if !AXIsProcessTrusted() {   // poll quietly until the permission is granted, then finish setup — no restart needed
            trustTimer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] t in
                self?.refreshTrust(); if AXIsProcessTrusted() { t.invalidate() }
            }
        }
    }
    func refreshTrust() {
        let ok = AXIsProcessTrusted()
        grant.isHidden = ok
        item.button?.title = ok ? "" : " !"
        if ok { installClickTap() }
    }
    @objc func openAccessibility() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }
    @objc func openSettings() { SettingsController.show() }
    func applicationShouldHandleReopen(_ a: NSApplication, hasVisibleWindows f: Bool) -> Bool { SettingsController.show(); return true }
    @objc func toggleEnabled() { engine.enabled.toggle(); toggle.state = engine.enabled ? .on : .off }
    @objc func openConfig() { NSWorkspace.shared.open(Config.url) }
    @objc func reload() { config = Config.load() }
    @objc func quit() { engine.end(); NSApp.terminate(nil) }
    func applicationWillTerminate(_ n: Notification) { engine.end() }
}

if CommandLine.arguments.contains("--check") {
    print("trackpad devices:", startMultitouch())
    print("volume:", Controls.getVolume().map { String($0) } ?? "unavailable")
    print("display brightness:", Controls.getBrightness().map { String($0) } ?? "unavailable")
    print("keyboard backlight:", Controls.getKeyboardBrightness().map { String($0) } ?? "unavailable")
    print("accessibility trusted:", AXIsProcessTrusted())
    print("config:", Config.url.path)
    exit(0)
}

if debugSizes { setvbuf(stdout, nil, _IOLBF, 0) }
let app = NSApplication.shared
app.setActivationPolicy(.accessory)
let delegate = AppDelegate()
app.delegate = delegate
app.run()
