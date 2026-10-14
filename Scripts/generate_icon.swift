import AppKit

let root = URL(fileURLWithPath: CommandLine.arguments[1])
let iconset = root.appendingPathComponent("Resources/AppIcon.iconset", isDirectory: true)
try? FileManager.default.removeItem(at: iconset)
try FileManager.default.createDirectory(at: iconset, withIntermediateDirectories: true)

let sizes: [(String, CGFloat)] = [
    ("icon_16x16.png", 16), ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32), ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128), ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256), ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512), ("icon_512x512@2x.png", 1024)
]

func writeIcon(named name: String, size: CGFloat) throws {
    let image = NSImage(size: NSSize(width: size, height: size))
    image.lockFocus()

    let rect = NSRect(x: 0, y: 0, width: size, height: size)
    NSColor(calibratedRed: 0.08, green: 0.09, blue: 0.11, alpha: 1).setFill()
    NSBezierPath(roundedRect: rect, xRadius: size * 0.22, yRadius: size * 0.22).fill()

    let inset = size * 0.17
    let circleRect = rect.insetBy(dx: inset, dy: inset)
    NSColor.white.setFill()
    NSBezierPath(ovalIn: circleRect).fill()

    NSColor(calibratedRed: 0.08, green: 0.09, blue: 0.11, alpha: 1).setFill()
    let rightHalf = NSBezierPath()
    rightHalf.move(to: NSPoint(x: circleRect.midX, y: circleRect.minY))
    rightHalf.appendArc(
        withCenter: NSPoint(x: circleRect.midX, y: circleRect.midY),
        radius: circleRect.width / 2,
        startAngle: 270,
        endAngle: 90,
        clockwise: true
    )
    rightHalf.line(to: NSPoint(x: circleRect.midX, y: circleRect.minY))
    rightHalf.close()
    rightHalf.fill()

    image.unlockFocus()

    guard
        let tiff = image.tiffRepresentation,
        let bitmap = NSBitmapImageRep(data: tiff),
        let png = bitmap.representation(using: .png, properties: [:])
    else {
        throw NSError(domain: "Icon", code: 1)
    }
    try png.write(to: iconset.appendingPathComponent(name))
}

for item in sizes {
    try writeIcon(named: item.0, size: item.1)
}
