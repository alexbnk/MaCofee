// Draws the 1200x630 social sharing image. Usage: swift scripts/make-og-image.swift <icon.png> <out.png>
import AppKit

let icon = NSImage(contentsOfFile: CommandLine.arguments[1])!
let w: CGFloat = 1200, h: CGFloat = 630
let rep = NSBitmapImageRep(
    bitmapDataPlanes: nil, pixelsWide: Int(w), pixelsHigh: Int(h), bitsPerSample: 8, samplesPerPixel: 4,
    hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)

NSGradient(
    starting: NSColor(red: 0.99, green: 0.96, blue: 0.92, alpha: 1),
    ending: NSColor(red: 0.93, green: 0.85, blue: 0.76, alpha: 1))!
    .draw(in: NSRect(x: 0, y: 0, width: w, height: h), angle: -60)
icon.draw(in: NSRect(x: 70, y: 155, width: 320, height: 320))

let ink = NSColor(red: 0.17, green: 0.10, blue: 0.06, alpha: 1)
("Macoffee" as NSString).draw(at: NSPoint(x: 420, y: 330), withAttributes: [
    .font: NSFont.systemFont(ofSize: 112, weight: .bold), .foregroundColor: ink,
])
("Keep your Mac awake from the menu bar" as NSString).draw(at: NSPoint(x: 426, y: 262), withAttributes: [
    .font: NSFont.systemFont(ofSize: 38, weight: .medium), .foregroundColor: ink.withAlphaComponent(0.8),
])
("Free · Open source · Apple silicon & Intel" as NSString).draw(at: NSPoint(x: 426, y: 200), withAttributes: [
    .font: NSFont.systemFont(ofSize: 28, weight: .regular), .foregroundColor: ink.withAlphaComponent(0.6),
])

NSGraphicsContext.restoreGraphicsState()
try rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
