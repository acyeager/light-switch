import AppKit

let outputDir = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: outputDir, withIntermediateDirectories: true)

func drawIcon(isDarkMode: Bool, scale: CGFloat) -> NSImage {
    let size = NSSize(width: 64 * scale, height: 64 * scale)
    let image = NSImage(size: size)
    image.lockFocus()

    let rect = NSRect(x: 6 * scale, y: 6 * scale, width: 52 * scale, height: 52 * scale)
    NSColor.black.setStroke()
    let circle = NSBezierPath(ovalIn: rect)
    circle.lineWidth = 5 * scale
    circle.stroke()

    let half = NSBezierPath()
    if isDarkMode {
        half.move(to: NSPoint(x: rect.midX, y: rect.minY))
        half.appendArc(
            withCenter: NSPoint(x: rect.midX, y: rect.midY),
            radius: rect.width / 2,
            startAngle: 270,
            endAngle: 90,
            clockwise: false
        )
        half.line(to: NSPoint(x: rect.midX, y: rect.minY))
    } else {
        half.move(to: NSPoint(x: rect.midX, y: rect.minY))
        half.appendArc(
            withCenter: NSPoint(x: rect.midX, y: rect.midY),
            radius: rect.width / 2,
            startAngle: 270,
            endAngle: 90,
            clockwise: true
        )
        half.line(to: NSPoint(x: rect.midX, y: rect.minY))
    }
    half.close()
    NSColor.black.setFill()
    half.fill()

    image.unlockFocus()
    return image
}

func write(_ image: NSImage, name: String) throws {
    guard
        let tiff = image.tiffRepresentation,
        let bitmap = NSBitmapImageRep(data: tiff),
        let png = bitmap.representation(using: .png, properties: [:])
    else {
        throw NSError(domain: "StatusIcon", code: 1)
    }
    try png.write(to: outputDir.appendingPathComponent(name))
}

try write(drawIcon(isDarkMode: false, scale: 2), name: "status-light-mode-right-filled.png")
try write(drawIcon(isDarkMode: true, scale: 2), name: "status-dark-mode-left-filled.png")
