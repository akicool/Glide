// Draws the DMG window background: swift dmg/background.swift out.png scale
import AppKit

let size = NSSize(width: 660, height: 420), scale = Double(CommandLine.arguments[2])!
let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: Int(size.width * scale), pixelsHigh: Int(size.height * scale), bitsPerSample: 8,
                           samplesPerPixel: 4, hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
rep.size = size
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let ink = NSColor(red: 0.11, green: 0.11, blue: 0.12, alpha: 1)

NSGradient(starting: NSColor(red: 0.985, green: 0.975, blue: 0.95, alpha: 1), ending: NSColor(red: 0.93, green: 0.91, blue: 0.87, alpha: 1))!
    .draw(in: NSRect(origin: .zero, size: size), angle: -90)

func text(_ string: String, y: Double, size points: Double, weight: NSFont.Weight, alpha: Double) {
    let s = NSAttributedString(string: string, attributes: [.font: NSFont.systemFont(ofSize: points, weight: weight), .foregroundColor: ink.withAlphaComponent(alpha)])
    s.draw(at: NSPoint(x: (size.width - s.size().width) / 2, y: y))
}
text("Drag Glide to Applications", y: 352, size: 22, weight: .semibold, alpha: 1)
text("Then open it and allow access in Accessibility", y: 326, size: 13, weight: .regular, alpha: 0.6)

// Two fingers sliding from the app to the folder; icons are centred at x 170 and 490, 215 from the top.
for (y, start) in [(215.0, 268.0), (191.0, 256.0)] {
    let end = start + 118, height = 14.0
    let trail = NSBezierPath(roundedRect: NSRect(x: start, y: y - height / 2, width: end - start, height: height), xRadius: height / 2, yRadius: height / 2)
    NSGradient(starting: ink.withAlphaComponent(0), ending: ink.withAlphaComponent(0.4))!.draw(in: trail, angle: 0)
    ink.setFill()
    NSBezierPath(ovalIn: NSRect(x: end - 18, y: y - 9, width: 18, height: 18)).fill()
}
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: CommandLine.arguments[1]))
