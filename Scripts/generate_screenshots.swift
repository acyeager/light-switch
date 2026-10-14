import AppKit

// Renders the Mac App Store screenshots at exactly 2880x1800 pixels (the largest size Apple accepts).
// Usage: swift Scripts/generate_screenshots.swift <project root>

let root = URL(fileURLWithPath: CommandLine.arguments[1])
let outDir = root.appendingPathComponent("AppStoreScreenshots", isDirectory: true)
try? FileManager.default.removeItem(at: outDir)
try FileManager.default.createDirectory(at: outDir, withIntermediateDirectories: true)

let W: CGFloat = 2880
let H: CGFloat = 1800
let appIcon = NSImage(contentsOf: root.appendingPathComponent("Resources/AppIcon.icns"))

// MARK: Drawing helpers (y grows downward: every canvas is drawn flipped)

func render(_ name: String, _ draw: () -> Void) {
    let rep = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: Int(W), pixelsHigh: Int(H),
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0
    )!
    rep.size = NSSize(width: W, height: H)
    let ctx = NSGraphicsContext(bitmapImageRep: rep)!
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(cgContext: ctx.cgContext, flipped: true)
    let flip = NSAffineTransform()
    flip.translateX(by: 0, yBy: H)
    flip.scaleX(by: 1, yBy: -1)
    flip.concat()
    draw()
    NSGraphicsContext.restoreGraphicsState()
    // App Store Connect rejects screenshots with an alpha channel: flatten onto an opaque RGB bitmap before saving.
    let opaque = CGContext(data: nil, width: Int(W), height: Int(H), bitsPerComponent: 8, bytesPerRow: 0,
                           space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    opaque.draw(rep.cgImage!, in: CGRect(x: 0, y: 0, width: W, height: H))
    let data = NSBitmapImageRep(cgImage: opaque.makeImage()!).representation(using: .png, properties: [:])!
    try! data.write(to: outDir.appendingPathComponent(name))
    print(name)
}

func hex(_ v: UInt32, _ a: CGFloat = 1) -> NSColor {
    NSColor(srgbRed: CGFloat((v >> 16) & 0xFF) / 255, green: CGFloat((v >> 8) & 0xFF) / 255, blue: CGFloat(v & 0xFF) / 255, alpha: a)
}

func fillGradient(_ rect: NSRect, _ colors: [NSColor], angle: CGFloat = 90) {
    NSGradient(colors: colors)!.draw(in: rect, angle: angle)
}

func rounded(_ rect: NSRect, _ r: CGFloat, fill: NSColor? = nil, stroke: NSColor? = nil, width: CGFloat = 2) {
    let p = NSBezierPath(roundedRect: rect, xRadius: r, yRadius: r)
    if let fill { fill.setFill(); p.fill() }
    if let stroke { stroke.setStroke(); p.lineWidth = width; p.stroke() }
}

func shadowed(blur: CGFloat = 80, y: CGFloat = 30, alpha: CGFloat = 0.35, _ body: () -> Void) {
    NSGraphicsContext.saveGraphicsState()
    let s = NSShadow()
    s.shadowBlurRadius = blur
    s.shadowOffset = NSSize(width: 0, height: y)
    s.shadowColor = NSColor.black.withAlphaComponent(alpha)
    s.set()
    body()
    NSGraphicsContext.restoreGraphicsState()
}

func textWidth(_ s: String, size: CGFloat, weight: NSFont.Weight = .regular) -> CGFloat {
    NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: size, weight: weight)]).size().width
}

@discardableResult
func text(_ s: String, at p: NSPoint, size: CGFloat, weight: NSFont.Weight = .regular, color: NSColor,
          width: CGFloat? = nil, align: NSTextAlignment = .left, tracking: CGFloat = 0, lineHeight: CGFloat? = nil) -> CGFloat {
    let style = NSMutableParagraphStyle()
    style.alignment = align
    if let lineHeight { style.minimumLineHeight = lineHeight; style.maximumLineHeight = lineHeight }
    let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.systemFont(ofSize: size, weight: weight),
        .foregroundColor: color,
        .kern: tracking,
        .paragraphStyle: style
    ]
    let str = NSAttributedString(string: s, attributes: attrs)
    let w = width ?? str.size().width + 4
    let bounds = str.boundingRect(with: NSSize(width: w, height: 10_000), options: [.usesLineFragmentOrigin])
    str.draw(with: NSRect(x: p.x, y: p.y, width: w, height: bounds.height), options: [.usesLineFragmentOrigin])
    return bounds.height
}

func symbol(_ name: String, in rect: NSRect, color: NSColor, weight: NSFont.Weight = .regular) {
    let config = NSImage.SymbolConfiguration(pointSize: rect.height, weight: weight)
        .applying(.init(paletteColors: [color]))
    guard let img = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(config) else { return }
    let s = img.size
    let scale = min(rect.width / s.width, rect.height / s.height)
    let r = NSRect(x: rect.midX - s.width * scale / 2, y: rect.midY - s.height * scale / 2, width: s.width * scale, height: s.height * scale)
    img.draw(in: r, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
}

/// The app's own half-circle status icon: outline ring, one half filled (right half in Light, left half in Dark).
func halfCircle(in rect: NSRect, color: NSColor, dark: Bool) {
    let inset = rect.width * 0.083
    let r = rect.insetBy(dx: inset, dy: inset)
    color.set()
    let c = NSBezierPath(ovalIn: r)
    c.lineWidth = rect.width * 0.1
    c.stroke()
    let half = NSBezierPath()
    let fillRight = !dark
    half.move(to: NSPoint(x: r.midX, y: r.minY))
    half.appendArc(withCenter: NSPoint(x: r.midX, y: r.midY), radius: r.width / 2,
                   startAngle: 270, endAngle: 90, clockwise: !fillRight)
    half.close()
    half.fill()
}

// MARK: Scene pieces

struct Look {
    let dark: Bool
    var bar: NSColor { dark ? hex(0x1C1C1E, 0.78) : hex(0xFFFFFF, 0.6) }
    var barText: NSColor { dark ? hex(0xFFFFFF, 0.94) : hex(0x000000, 0.85) }
    var menu: NSColor { dark ? hex(0x2C2C2F, 0.97) : hex(0xF6F6F7, 0.98) }
    var menuText: NSColor { dark ? hex(0xFFFFFF, 0.92) : hex(0x000000, 0.86) }
    var menuMuted: NSColor { dark ? hex(0xFFFFFF, 0.45) : hex(0x000000, 0.4) }
    var sep: NSColor { dark ? hex(0xFFFFFF, 0.1) : hex(0x000000, 0.09) }
}

/// Wallpaper inspired by macOS: soft day sky or deep night sky.
func wallpaper(_ rect: NSRect, dark: Bool) {
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(rect: rect).addClip()
    if dark {
        fillGradient(rect, [hex(0x0B1026), hex(0x1B1E4B), hex(0x3A2D6B)])
        hex(0x7B6CF6, 0.18).setFill()
        NSBezierPath(ovalIn: NSRect(x: rect.maxX - rect.width * 0.6, y: rect.maxY - rect.height * 0.6, width: rect.width * 0.9, height: rect.height * 0.9)).fill()
    } else {
        fillGradient(rect, [hex(0x7FBDFF), hex(0xC4E2FF), hex(0xFFE3B8)])
        hex(0xFFFFFF, 0.3).setFill()
        NSBezierPath(ovalIn: NSRect(x: rect.minX - rect.width * 0.2, y: rect.maxY - rect.height * 0.5, width: rect.width * 0.9, height: rect.height * 0.8)).fill()
    }
    NSGraphicsContext.restoreGraphicsState()
}

/// A menu bar strip. Returns the rect of the Light Switch icon so menus can hang from it.
@discardableResult
func menuBar(_ rect: NSRect, look: Look, iconStyle: String = "half", highlight: Bool = false, scale: CGFloat = 1, appMenus: Bool = true,
             extras: [String] = ["switch.2", "magnifyingglass", "wifi", "battery.75percent"]) -> NSRect {
    look.bar.setFill()
    rect.fill()
    let h = rect.height
    let font = 26 * scale
    let ty = rect.minY + (h - font * 1.22) / 2
    if appMenus {
        symbol("apple.logo", in: NSRect(x: rect.minX + 36 * scale, y: rect.minY + h * 0.24, width: h * 0.5, height: h * 0.5), color: look.barText)
        var x = rect.minX + 104 * scale
        for (i, item) in ["Finder", "File", "Edit", "View", "Go", "Window", "Help"].enumerated() {
            let weight: NSFont.Weight = i == 0 ? .bold : .regular
            text(item, at: NSPoint(x: x, y: ty), size: font, weight: weight, color: look.barText)
            x += textWidth(item, size: font, weight: weight) + 44 * scale
        }
    }

    let clock = "Tue Oct 14  9:41 AM"
    let clockX = rect.maxX - 40 * scale - textWidth(clock, size: font)
    text(clock, at: NSPoint(x: clockX, y: ty), size: font, color: look.barText)

    let iconSize = h * 0.5
    var ix = clockX - 50 * scale
    for name in extras.reversed() {
        let w = name.hasPrefix("battery") ? iconSize * 1.7 : iconSize
        ix -= w
        symbol(name, in: NSRect(x: ix, y: rect.midY - iconSize / 2, width: w, height: iconSize), color: look.barText)
        ix -= 40 * scale
    }
    let slot = NSRect(x: ix - iconSize - 18 * scale, y: rect.minY + 7 * scale, width: iconSize + 36 * scale, height: h - 14 * scale)
    if highlight {
        rounded(slot, 12 * scale, fill: look.dark ? hex(0xFFFFFF, 0.22) : hex(0x000000, 0.12))
    }
    let iconRect = NSRect(x: slot.midX - iconSize / 2, y: slot.midY - iconSize / 2, width: iconSize, height: iconSize)
    if iconStyle == "half" {
        halfCircle(in: iconRect, color: look.barText, dark: look.dark)
    } else {
        symbol(look.dark ? "moon.fill" : "sun.max.fill", in: iconRect, color: look.barText)
    }
    return slot
}

/// The real Light Switch menu, measured from the running app on macOS 26. Sizes are in points; `s` is pixels per point.
func lightSwitchMenu(topLeft: NSPoint, look: Look, scale s: CGFloat = 2, selectedStyle: Int = 0) {
    let width = 222 * s
    let rowH = 24 * s
    let paletteH = 40 * s
    let sepH = 11 * s
    let pad = 6 * s
    let height = pad * 2 + rowH * 3 + paletteH + sepH * 3
    let rect = NSRect(x: topLeft.x, y: topLeft.y, width: width, height: height)
    let radius = 13 * s

    shadowed(blur: 30 * s, y: 10 * s, alpha: look.dark ? 0.55 : 0.2) {
        rounded(rect, radius, fill: look.menu)
    }
    rounded(rect, radius, stroke: look.dark ? hex(0xFFFFFF, 0.16) : hex(0x000000, 0.06), width: 0.75 * s)

    let checkX = rect.minX + 13 * s
    let textX = rect.minX + 30 * s
    let font = 13.5 * s
    var y = rect.minY + pad

    func row(_ title: String, checked: Bool = false, trailing: String? = nil) {
        if checked {
            symbol("checkmark", in: NSRect(x: checkX, y: y + rowH * 0.3, width: rowH * 0.4, height: rowH * 0.4), color: look.menuText, weight: .semibold)
        }
        text(title, at: NSPoint(x: textX, y: y + (rowH - font * 1.22) / 2), size: font, color: look.menuText)
        if let trailing {
            text(trailing, at: NSPoint(x: rect.maxX - 72 * s, y: y + (rowH - font * 1.22) / 2), size: font,
                 color: look.menuMuted, width: 58 * s, align: .right)
        }
        y += rowH
    }
    func separator() {
        look.sep.setFill()
        NSRect(x: textX, y: y + sepH / 2 - 0.5 * s, width: rect.maxX - 14 * s - textX, height: 1 * s).fill()
        y += sepH
    }

    row(look.dark ? "Switch to Light Mode" : "Switch to Dark Mode")
    separator()
    // Palette row: plain icons, the selected one tinted with the accent color.
    let icon = 17 * s
    for i in 0..<2 {
        let r = NSRect(x: textX + 4 * s + CGFloat(i) * 31 * s, y: y + (paletteH - icon) / 2, width: icon, height: icon)
        let color = i == selectedStyle ? hex(0x0A84FF) : look.menuText
        if i == 0 { halfCircle(in: r, color: color, dark: true) }
        else { symbol(look.dark ? "moon.fill" : "sun.max.fill", in: r, color: color) }
    }
    y += paletteH
    separator()
    row("Open at Login", checked: true)
    separator()
    row("Quit Light Switch", trailing: "⌘Q")
}

func headline(_ title: String, _ sub: String, at p: NSPoint, color: NSColor, subColor: NSColor,
              width: CGFloat = 1300, size: CGFloat = 132, align: NSTextAlignment = .left) {
    let h = text(title, at: p, size: size, weight: .bold, color: color, width: width, align: align,
                 tracking: -size * 0.025, lineHeight: size * 1.04)
    text(sub, at: NSPoint(x: p.x, y: p.y + h + 40), size: 48, weight: .regular, color: subColor, width: width, align: align, lineHeight: 64)
}

func drawAppIcon(_ rect: NSRect) {
    shadowed(blur: 50, y: 20, alpha: 0.3) {
        appIcon?.draw(in: rect, from: .zero, operation: .sourceOver, fraction: 1, respectFlipped: true, hints: nil)
    }
}

let full = NSRect(x: 0, y: 0, width: W, height: H)
let barH: CGFloat = 74

// MARK: 1 — Hero: the screen split between Light and Dark

render("01-one-click-2880x1800.png") {
    // Diagonal split: day on the left, night on the right.
    let splitTop = W * 0.64, splitBottom = W * 0.46
    let night = NSBezierPath()
    night.move(to: NSPoint(x: splitTop, y: 0))
    night.line(to: NSPoint(x: W, y: 0))
    night.line(to: NSPoint(x: W, y: H))
    night.line(to: NSPoint(x: splitBottom, y: H))
    night.close()

    wallpaper(full, dark: false)
    NSGraphicsContext.saveGraphicsState()
    night.addClip()
    wallpaper(full, dark: true)
    NSGraphicsContext.restoreGraphicsState()

    let barRect = NSRect(x: 0, y: 0, width: W, height: barH)
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(rect: NSRect(x: 0, y: 0, width: splitTop, height: barH)).addClip()
    menuBar(barRect, look: Look(dark: false))
    NSGraphicsContext.restoreGraphicsState()
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(rect: NSRect(x: splitTop, y: 0, width: W - splitTop, height: barH)).addClip()
    let slot = menuBar(barRect, look: Look(dark: true), highlight: true)
    NSGraphicsContext.restoreGraphicsState()

    // Callout pointing at the icon.
    hex(0xFFD36B).setStroke()
    let ring = NSBezierPath(ovalIn: slot.insetBy(dx: -22, dy: -18))
    ring.lineWidth = 6
    ring.stroke()
    let arrow = NSBezierPath()
    arrow.move(to: NSPoint(x: slot.midX, y: slot.maxY + 34))
    arrow.line(to: NSPoint(x: slot.midX, y: slot.maxY + 150))
    arrow.lineWidth = 6
    arrow.lineCapStyle = .round
    arrow.stroke()
    let head = NSBezierPath()
    head.move(to: NSPoint(x: slot.midX - 22, y: slot.maxY + 60))
    head.line(to: NSPoint(x: slot.midX, y: slot.maxY + 34))
    head.line(to: NSPoint(x: slot.midX + 22, y: slot.maxY + 60))
    head.lineWidth = 6
    head.lineCapStyle = .round
    head.lineJoinStyle = .round
    head.stroke()
    text("One click", at: NSPoint(x: slot.midX - 200, y: slot.maxY + 168), size: 44, weight: .semibold, color: hex(0xFFD36B), width: 400, align: .center)

    drawAppIcon(NSRect(x: 190, y: 330, width: 230, height: 230))
    headline("Light.\nDark.\nOne click.", "Switch your whole Mac between\nLight and Dark Mode, right from\nthe menu bar.",
             at: NSPoint(x: 200, y: 620), color: hex(0x0B1026), subColor: hex(0x0B1026, 0.66), width: 1400, size: 170)

    symbol("sun.max.fill", in: NSRect(x: 1330, y: 420, width: 280, height: 280), color: hex(0xFFAE1A))
    symbol("moon.stars.fill", in: NSRect(x: 2230, y: 1080, width: 360, height: 360), color: hex(0xE9E6FF))
}

// MARK: 2 — Everything lives in one native menu

render("02-one-menu-2880x1800.png") {
    wallpaper(full, dark: true)
    let look = Look(dark: true)
    let slot = menuBar(NSRect(x: 0, y: 0, width: W, height: barH), look: look, highlight: true)

    headline("No windows.\nNo clutter.", "Everything lives in one native menu.\nRight-click the icon to choose your\nicon or open at login.",
             at: NSPoint(x: 200, y: 470), color: .white, subColor: hex(0xFFFFFF, 0.7), width: 1300, size: 150)

    let s: CGFloat = 3.6
    let menuX = min(slot.minX - 20, W - 222 * s - 60)
    lightSwitchMenu(topLeft: NSPoint(x: menuX, y: barH + 10), look: look, scale: s)
}

// MARK: 3 — Pick your icon

render("03-your-icon-2880x1800.png") {
    fillGradient(full, [hex(0xF5F5F7), hex(0xE4E7EE)])

    text("Pick your icon.", at: NSPoint(x: 0, y: 210), size: 150, weight: .bold, color: hex(0x1D1D1F), width: W, align: .center, tracking: -3.5)
    text("Classic half circle, or sun and moon. Either way it shows the mode you're in.",
         at: NSPoint(x: 0, y: 410), size: 48, color: hex(0x1D1D1F, 0.6), width: W, align: .center)

    let cardW: CGFloat = 1120, cardH: CGFloat = 470
    let gapX: CGFloat = 80, gapY: CGFloat = 70
    let x0 = (W - cardW * 2 - gapX) / 2, y0: CGFloat = 600
    let configs: [(String, Bool, String)] = [
        ("half", false, "Half Circle  ·  Light"), ("half", true, "Half Circle  ·  Dark"),
        ("sun", false, "Sun and Moon  ·  Light"), ("sun", true, "Sun and Moon  ·  Dark")
    ]
    for (i, cfg) in configs.enumerated() {
        let card = NSRect(x: x0 + CGFloat(i % 2) * (cardW + gapX), y: y0 + CGFloat(i / 2) * (cardH + gapY), width: cardW, height: cardH)
        shadowed(blur: 50, y: 18, alpha: 0.18) { rounded(card, 40, fill: .white) }
        NSGraphicsContext.saveGraphicsState()
        NSBezierPath(roundedRect: card, xRadius: 40, yRadius: 40).addClip()
        wallpaper(card, dark: cfg.1)
        // Zoomed-in right end of the menu bar.
        menuBar(NSRect(x: card.minX, y: card.minY, width: cardW, height: 130), look: Look(dark: cfg.1),
                iconStyle: cfg.0, highlight: true, scale: 1.75, appMenus: false, extras: ["wifi", "battery.75percent"])
        NSGraphicsContext.restoreGraphicsState()
        text(cfg.2, at: NSPoint(x: card.minX + 56, y: card.maxY - 110), size: 44, weight: .semibold,
             color: cfg.1 ? .white : hex(0x1D1D1F))
    }
}

// MARK: 4 — Tiny, private, native

render("04-tiny-private-2880x1800.png") {
    fillGradient(full, [hex(0x0B1026), hex(0x221C48)])

    drawAppIcon(NSRect(x: W / 2 - 140, y: 150, width: 280, height: 280))
    text("Small app. Zero fuss.", at: NSPoint(x: 0, y: 480), size: 150, weight: .bold, color: .white, width: W, align: .center, tracking: -3.5)

    let items: [(String, String, String)] = [
        ("leaf.fill", "Featherweight", "Uses no CPU until you click."),
        ("hand.raised.fill", "Private", "No accounts. No tracking. Nothing collected."),
        ("menubar.rectangle", "Menu bar only", "No Dock icon. No windows."),
        ("power", "Opens at login", "Set it once and forget it.")
    ]
    let colW: CGFloat = 560, gap: CGFloat = 56
    let startX = (W - colW * 4 - gap * 3) / 2
    for (i, item) in items.enumerated() {
        let x = startX + CGFloat(i) * (colW + gap)
        let card = NSRect(x: x, y: 820, width: colW, height: 680)
        rounded(card, 44, fill: hex(0xFFFFFF, 0.06), stroke: hex(0xFFFFFF, 0.1), width: 2)
        symbol(item.0, in: NSRect(x: x + colW / 2 - 85, y: 930, width: 170, height: 170), color: hex(0xFFD36B))
        text(item.1, at: NSPoint(x: x + 30, y: 1180), size: 56, weight: .bold, color: .white, width: colW - 60, align: .center)
        text(item.2, at: NSPoint(x: x + 50, y: 1275), size: 38, color: hex(0xFFFFFF, 0.66), width: colW - 100, align: .center, lineHeight: 52)
    }
}
