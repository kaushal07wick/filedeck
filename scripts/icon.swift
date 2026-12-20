import AppKit

let output = URL(fileURLWithPath: ".build/FileDeck.iconset", isDirectory: true)
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

func draw(size: Int) -> Data {
    let bitmap = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
        bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
        colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    NSGraphicsContext.saveGraphicsState()
    defer { NSGraphicsContext.restoreGraphicsState() }
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    let scale = CGFloat(size) / 1024
    NSGraphicsContext.current!.cgContext.scaleBy(x: scale, y: scale)
    let tile = NSBezierPath(roundedRect: NSRect(x: 92, y: 92, width: 840, height: 840), xRadius: 194, yRadius: 194)
    NSGradient(starting: .white, ending: NSColor(srgbRed: 0.74, green: 0.83, blue: 0.99, alpha: 1))!
        .draw(in: tile, angle: -85)
    let shadow = NSShadow()
    shadow.shadowColor = NSColor.systemBlue.withAlphaComponent(0.32)
    shadow.shadowOffset = NSSize(width: 0, height: -15 * scale)
    shadow.shadowBlurRadius = 32 * scale
    shadow.set()
    let art = NSImage(contentsOfFile: "Sources/FileDeck/Artwork/Glass.png")!
    art.draw(in: NSRect(x: 155, y: 161, width: 714, height: 714))
    return bitmap.representation(using: .png, properties: [:])!
}

for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let name = "icon_\(size)x\(size)\(scale == 1 ? "" : "@2x").png"
        try draw(size: size * scale).write(to: output.appendingPathComponent(name))
    }
}
