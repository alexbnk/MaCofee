// Draws the app icon. Usage: swift scripts/make-icon.swift <output.iconset>
import AppKit

let out = URL(fileURLWithPath: CommandLine.arguments[1])
try FileManager.default.createDirectory(at: out, withIntermediateDirectories: true)

for size in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let px = CGFloat(size * scale)
        let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: Int(px), pixelsHigh: Int(px), bitsPerSample: 8,
            samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB,
            bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

        let tile = NSRect(x: 0, y: 0, width: px, height: px).insetBy(dx: px * 0.1, dy: px * 0.1)
        let path = NSBezierPath(roundedRect: tile, xRadius: tile.width * 0.225, yRadius: tile.width * 0.225)
        NSGradient(
            starting: NSColor(red: 0.55, green: 0.36, blue: 0.22, alpha: 1),
            ending: NSColor(red: 0.27, green: 0.16, blue: 0.10, alpha: 1))!.draw(in: path, angle: -90)

        let config = NSImage.SymbolConfiguration(pointSize: px * 0.36, weight: .medium)
            .applying(.init(paletteColors: [.white]))
        let cup = NSImage(systemSymbolName: "cup.and.saucer.fill", accessibilityDescription: nil)!
            .withSymbolConfiguration(config)!
        cup.draw(in: NSRect(
            x: (px - cup.size.width) / 2, y: (px - cup.size.height) / 2,
            width: cup.size.width, height: cup.size.height))

        NSGraphicsContext.restoreGraphicsState()
        let name = scale == 1 ? "icon_\(size)x\(size).png" : "icon_\(size)x\(size)@2x.png"
        try rep.representation(using: .png, properties: [:])!.write(to: out.appendingPathComponent(name))
    }
}
