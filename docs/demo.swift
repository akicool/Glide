// Draws the README animation: swift docs/demo.swift out.gif [dark]
import AppKit
import ImageIO

let dark = CommandLine.arguments.contains("dark")
let size = CGSize(width: 720, height: 668), scale = 2.0, fps = 25.0, length = 6.2

func rgb(_ hex: Int, _ alpha: Double = 1) -> NSColor {
    NSColor(srgbRed: Double(hex >> 16) / 255, green: Double(hex >> 8 & 255) / 255, blue: Double(hex & 255) / 255, alpha: alpha)
}
func themed(_ light: Int, _ night: Int) -> NSColor { rgb(dark ? night : light) }
let page = themed(0xFFFFFF, 0x0D1117), ink = themed(0x1C1C1E, 0xF2F2F4)
let metal = themed(0xD8DADD, 0x4A4D52), metalEdge = themed(0xB4B7BC, 0x65696F), padFill = themed(0xE3E5E8, 0x54575D)
let surface = themed(0xFFFFFF, 0x26282C), chrome = themed(0xF1F2F4, 0x303338), line = themed(0xDADCE0, 0x43474D)
let faint = themed(0xE4E6EA, 0x3C4046), muted = themed(0xB9BDC5, 0x6B7078)
let touch = rgb(0x2F7CF6)

enum App: Int, CaseIterable { case browser, notes, terminal, player, calendar
    var name: String { ["Browser", "Notes", "Terminal", "Player", "Calendar"][rawValue] }
    var color: NSColor { [rgb(0x2F7CF6), rgb(0xF5A524), themed(0x2B2F38, 0x454B57), rgb(0xE8467C), rgb(0xF4F5F7)][rawValue] }
}

// MARK: Timeline, in seconds

let down = 0.7, moveStart = 0.9, moveEnd = 2.5, lift = 3.0, tapDown = 4.4, tapUp = 4.75
let opened = moveStart + 0.16
func ramp(_ t: Double, _ from: Double, _ to: Double) -> Double {
    let x = min(1, max(0, (t - from) / (to - from)))
    return x * x * (3 - 2 * x)
}
func pulse(_ t: Double, _ from: Double, _ to: Double) -> Double { ramp(t, from, from + 0.12) * (1 - ramp(t, to, to + 0.25)) }

// MARK: Shapes; coordinates run from the top left

func box(_ x: Double, _ y: Double, _ w: Double, _ h: Double) -> CGRect { CGRect(x: x, y: y, width: w, height: h) }
func rounded(_ r: CGRect, _ radius: Double, _ fill: NSColor?, stroke: NSColor? = nil, width: Double = 1) {
    let p = NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius)
    if let fill { fill.setFill(); p.fill() }
    if let stroke { stroke.setStroke(); p.lineWidth = width; p.stroke() }
}
func circle(_ x: Double, _ y: Double, _ r: Double, _ color: NSColor) {
    color.setFill()
    NSBezierPath(ovalIn: box(x - r, y - r, 2 * r, 2 * r)).fill()
}
func path(_ color: NSColor, width: Double? = nil, close: Bool = false, _ points: [(Double, Double)]) {
    let p = NSBezierPath()
    p.move(to: CGPoint(x: points[0].0, y: points[0].1))
    for q in points.dropFirst() { p.line(to: CGPoint(x: q.0, y: q.1)) }
    if close { p.close() }
    p.lineCapStyle = .round; p.lineJoinStyle = .round
    if let width { color.setStroke(); p.lineWidth = width; p.stroke() } else { color.setFill(); p.fill() }
}
enum Align { case left, center, right }
func text(_ s: String, _ x: Double, _ y: Double, _ points: Double, _ weight: NSFont.Weight = .regular, _ color: NSColor, _ align: Align = .left, mono: Bool = false) {
    let font = mono ? NSFont.monospacedSystemFont(ofSize: points, weight: weight) : NSFont.systemFont(ofSize: points, weight: weight)
    let a = NSAttributedString(string: s, attributes: [.font: font, .foregroundColor: color]), size = a.size()
    a.draw(at: CGPoint(x: align == .left ? x : align == .center ? x - size.width / 2 : x - size.width, y: y - size.height / 2)) // y is the middle
}
func clipped(_ r: CGRect, _ radius: Double, _ body: () -> Void) {
    NSGraphicsContext.saveGraphicsState()
    NSBezierPath(roundedRect: r, xRadius: radius, yRadius: radius).addClip()
    body()
    NSGraphicsContext.restoreGraphicsState()
}
func shadow(_ r: CGRect, _ radius: Double) {
    for i in 1...4 { rounded(r.insetBy(dx: -Double(i) * 1.6, dy: -Double(i) * 1.6).offsetBy(dx: 0, dy: 3), radius + Double(i) * 1.6, rgb(0, 0.05)) }
}

// MARK: Apps

func icon(_ app: App, _ r: CGRect) {
    let s = r.width, x = r.minX, y = r.minY
    rounded(r, s * 0.23, app.color, stroke: dark ? rgb(0xFFFFFF, 0.22) : rgb(0, 0.12), width: s * 0.025)
    switch app {
    case .browser:
        let c = s * 0.29
        NSColor.white.setStroke()
        for w in [c, c * 0.42] {
            let p = NSBezierPath(ovalIn: box(r.midX - w, r.midY - c, 2 * w, 2 * c)); p.lineWidth = s * 0.05; p.stroke()
        }
        path(.white, width: s * 0.05, [(r.midX - c, r.midY), (r.midX + c, r.midY)])
    case .notes:
        rounded(box(x + s * 0.24, y + s * 0.2, s * 0.52, s * 0.6), s * 0.06, .white)
        for (i, w) in [0.32, 0.32, 0.2].enumerated() { rounded(box(x + s * 0.34, y + s * (0.33 + Double(i) * 0.14), s * w, s * 0.05), s * 0.025, app.color) }
    case .terminal:
        path(.white, width: s * 0.075, [(x + s * 0.26, y + s * 0.34), (x + s * 0.43, y + s * 0.5), (x + s * 0.26, y + s * 0.66)])
        path(.white, width: s * 0.075, [(x + s * 0.52, y + s * 0.67), (x + s * 0.74, y + s * 0.67)])
    case .player:
        for (i, h) in [0.26, 0.5, 0.36, 0.58, 0.3].enumerated() {
            rounded(box(x + s * (0.2 + Double(i) * 0.13), r.midY - s * h / 2, s * 0.08, s * h), s * 0.04, .white)
        }
    case .calendar:
        clipped(r, s * 0.23) { rgb(0xE5484D).setFill(); box(x, y, s, s * 0.27).fill() }
        text("14", r.midX, y + s * 0.61, s * 0.42, .semibold, rgb(0x2B2F38), .center)
    }
}

func window(_ app: App, _ r: CGRect, active: Bool) {
    shadow(r, 8)
    rounded(r, 8, surface)
    clipped(r, 8) { app == .browser ? browser(r) : player(r) }
    rounded(r, 8, nil, stroke: rgb(0, dark ? 0.5 : 0.2), width: 0.8)
    for (i, c) in [0xFF5F57, 0xFEBC2E, 0x28C840].enumerated() {
        circle(r.minX + 11 + Double(i) * 9, r.minY + 10.5, 2.9, active ? rgb(c) : muted)
    }
}

func browser(_ r: CGRect) {
    let x = r.minX, y = r.minY, w = r.width
    chrome.setFill(); box(x, y, w, 21).fill()
    line.setFill(); box(x, y + 21, w, 0.8).fill()
    rounded(box(r.midX - 62, y + 5, 124, 11.5), 4, surface)
    text("example.com", r.midX, y + 10.6, 6.5, .regular, muted, .center)
    clipped(box(x + 14, y + 33, w - 28, 74), 6) {
        rgb(0x2F7CF6).setFill(); box(x + 14, y + 33, w - 28, 74).fill()
        circle(r.maxX - 62, y + 60, 15, rgb(0xFFD166))
        path(rgb(0x1E5FD0), close: true, [(r.maxX - 150, y + 107), (r.maxX - 92, y + 58), (r.maxX - 34, y + 107)])
        path(rgb(0x174CAB), close: true, [(r.maxX - 96, y + 107), (r.maxX - 48, y + 72), (r.maxX, y + 107)])
        rounded(box(x + 28, y + 50, 88, 8), 4, .white)
        rounded(box(x + 28, y + 64, 66, 5), 2.5, rgb(0xFFFFFF, 0.7))
        rounded(box(x + 28, y + 80, 38, 13), 6.5, .white)
    }
    let card = (w - 28 - 20) / 3
    for i in 0..<3 {
        let cx = x + 14 + Double(i) * (card + 10)
        rounded(box(cx, y + 117, card, 36), 5, [rgb(0xF5A524, 0.55), rgb(0x2EB67D, 0.55), rgb(0x8B5CF6, 0.55)][i])
        rounded(box(cx, y + 159, card * 0.8, 5), 2.5, muted)
        rounded(box(cx, y + 168, card * 0.55, 4), 2, faint)
    }
}

func player(_ r: CGRect) {
    let x = r.minX, y = r.minY, side = 74.0
    chrome.setFill(); box(x, y, side, r.height).fill()
    line.setFill(); box(x + side, y, 0.8, r.height).fill()
    for i in 0..<6 {
        let ry = y + 30 + Double(i) * 15
        if i == 1 { rounded(box(x + 6, ry - 6, side - 12, 12), 4, rgb(0xE8467C, 0.22)) }
        circle(x + 14, ry, 2.6, i == 1 ? rgb(0xE8467C) : muted)
        rounded(box(x + 21, ry - 2, [34.0, 28, 38, 24, 32, 26][i], 4), 2, i == 1 ? rgb(0xE8467C) : muted)
    }
    let cover = box(x + side + 14, y + 18, 78, 78)
    clipped(cover, 6) {
        rgb(0xE8467C).setFill(); cover.fill()
        circle(cover.minX + 54, cover.minY + 28, 26, rgb(0xFF9E7A))
        circle(cover.minX + 26, cover.minY + 62, 30, rgb(0x7C3AED))
    }
    let tx = cover.maxX + 12
    rounded(box(tx, y + 32, 70, 8), 4, ink.withAlphaComponent(0.75))
    rounded(box(tx, y + 46, 48, 5), 2.5, muted)
    rounded(box(tx, y + 66, 42, 15), 7.5, rgb(0xE8467C))
    path(.white, close: true, [(tx + 18, y + 69.5), (tx + 18, y + 77.5), (tx + 25, y + 73.5)])
    for i in 0..<3 {
        let ry = y + 109 + Double(i) * 14
        text("\(i + 1)", x + side + 18, ry, 6.5, .regular, muted, .center)
        rounded(box(x + side + 28, ry - 2, [84.0, 66, 92][i], 4), 2, muted)
        rounded(box(r.maxX - 30, ry - 2, 16, 4), 2, faint)
    }
    rounded(box(x + side + 14, r.maxY - 14, r.width - side - 28, 3.5), 1.75, faint)
    rounded(box(x + side + 14, r.maxY - 14, 62, 3.5), 1.75, rgb(0xE8467C))
}

// MARK: The Mac

let lid = box(110, 10, 500, 322), screen = lid.insetBy(dx: 9, dy: 9)
let deck = box(110, 338, 500, 282), pad = box(238, 466, 244, 142)

func body() {
    rounded(lid, 18, rgb(0x0B0C0E), stroke: metalEdge, width: 2)
    rounded(box(150, 329, 420, 12), 3, themed(0x6F7379, 0x1B1D20)) // hinge
    rounded(deck, 18, metal, stroke: metalEdge, width: 1.5)
    rounded(box(deck.midX - 34, deck.maxY - 5, 68, 5), 2.5, metalEdge)

    // Keyboard: widths are in key units, 14.5 to a row.
    let well = box(130, 350, 460, 107), gap = 2.6, unit = (well.width - 6) / 14.5
    rounded(well, 6, themed(0xC3C6CA, 0x3A3D42))
    let one = Array(repeating: 1.0, count: 13)
    let rows: [(Double, [Double], String)] = [
        (10, [1.5] + one, ""), (16, one + [1.5], "`1234567890-="), (16, [1.5] + one, " QWERTYUIOP[]\\"),
        (16, [1.75] + one.dropLast(2) + [1.75], " ASDFGHJKL;'"), (16, [2.25] + one.dropLast(3) + [2.25], " ZXCVBNM,./"),
        (16, [1, 1, 1, 1.25, 5, 1.25, 1, 1, 1, 1], ""),
    ]
    var y = well.minY + 3
    for (n, (h, widths, letters)) in rows.enumerated() {
        var x = well.minX + 3
        for (i, w) in widths.enumerated() {
            let key = box(x + gap / 2, y, w * unit - gap, h), cap = rgb(0x1D1F23)
            if n == 5, i >= 7 { // arrows
                if i == 8 { rounded(box(key.minX, y, key.width, h / 2 - 0.6), 2, cap) }
                rounded(box(key.minX, y + h / 2 + 0.6, key.width, h / 2 - 0.6), 2, cap)
            } else {
                rounded(key, 3, cap)
                let c = Array(letters)
                if i < c.count, c[i] != " " { text(String(c[i]), key.midX, key.midY, 6.5, .regular, rgb(0xC9CDD3), .center) }
            }
            x += w * unit
        }
        y += h + gap * 0.7
    }
    rounded(pad, 9, padFill, stroke: metalEdge, width: 1.2)
}

func desktop(_ t: Double) {
    let s = screen
    themed(0x8EC5F4, 0x1B2A4A).setFill(); s.fill()
    circle(s.minX + 372, s.minY + 96, 44, themed(0xFFE3A3, 0xE7C98B))
    for (color, base, height, shift) in [(themed(0x6FA8E8, 0x27396B), 170.0, 34.0, 0.4), (themed(0x5487D6, 0x33306E), 215.0, 26.0, 2.2), (themed(0x4A64B8, 0x43296A), 255.0, 18.0, 4.0)] {
        let p = NSBezierPath()
        p.move(to: CGPoint(x: s.minX, y: s.maxY))
        for x in stride(from: 0.0, through: s.width + 4, by: 4) { p.line(to: CGPoint(x: s.minX + x, y: s.minY + base + height * sin(x / 95 + shift))) }
        p.line(to: CGPoint(x: s.maxX, y: s.maxY)); p.close()
        color.setFill(); p.fill()
    }

    // Windows
    let switched = t >= lift && t < tapUp, front: App = switched ? .player : .browser
    let since = t >= tapUp ? t - tapUp : t >= lift ? t - lift : 1
    let places: [App: CGRect] = [.browser: box(s.minX + 34, s.minY + 30, 300, 188), .player: box(s.minX + 158, s.minY + 52, 292, 176)]
    let back: App = switched ? .browser : .player
    window(back, places[back]!, active: false)
    let grow = 7 * (1 - ramp(since, 0, 0.18))
    window(front, places[front]!.insetBy(dx: grow, dy: grow * 0.6), active: true)

    // Menu bar
    themed(0xF4F8FD, 0x1E2026).withAlphaComponent(0.88).setFill(); box(s.minX, s.minY, s.width, 15).fill()
    var x = s.minX + 14
    for (i, item) in [front.name, "File", "Edit", "View", "Window"].enumerated() {
        text(item, x, s.minY + 7.5, 7.5, i == 0 ? .bold : .regular, ink)
        x += NSAttributedString(string: item, attributes: [.font: NSFont.systemFont(ofSize: 7.5, weight: i == 0 ? .bold : .regular)]).size().width + 9
    }
    text("9:41", s.maxX - 12, s.minY + 7.5, 7.5, .medium, ink, .right)
    rounded(box(s.maxX - 48, s.minY + 4.7, 11, 5.6), 1.6, nil, stroke: ink, width: 0.8)
    rounded(box(s.maxX - 46.8, s.minY + 5.9, 6.5, 3.2), 0.6, ink)
    rounded(box(s.midX - 32, s.minY - 6, 64, 18), 5, rgb(0x0B0C0E)) // notch

    // Dock
    let tile = 26.0, dock = box(s.midX - tile * 2.5 - 8 - 5, s.maxY - 38, tile * 5 + 26, 34)
    rounded(dock, 10, themed(0xF4F8FD, 0x2A2D36).withAlphaComponent(0.7), stroke: rgb(0xFFFFFF, 0.3), width: 0.7)
    for app in App.allCases {
        let ix = dock.minX + 7 + Double(app.rawValue) * (tile + 3)
        icon(app, box(ix, dock.minY + 3.5, tile - 2, tile - 2))
        circle(ix + tile / 2 - 1, dock.maxY - 3.2, 1.1, ink)
    }
}

func switcher(_ t: Double, _ progress: Double) {
    guard t >= opened, t < lift else { return }
    let cell = 62.0, bar = box(screen.midX - cell * 2.5 - 12, screen.midY - 54, cell * 5 + 24, 98)
    shadow(bar, 18)
    rounded(bar, 18, themed(0xF3F5F8, 0x2B2E35).withAlphaComponent(0.96), stroke: rgb(0xFFFFFF, dark ? 0.18 : 0.6), width: 1)
    let place = 1 + ramp(progress, 0.38, 0.48) + ramp(progress, 0.76, 0.86)
    rounded(box(bar.minX + 12 + place * cell + 1, bar.minY + 11, cell - 2, cell - 2), 13, ink.withAlphaComponent(0.17))
    for app in App.allCases { icon(app, box(bar.minX + 12 + Double(app.rawValue) * cell + 9, bar.minY + 19, cell - 18, cell - 18)) }
    let index = Int(place.rounded())
    text(App(rawValue: index)!.name, bar.minX + 12 + (Double(index) + 0.5) * cell, bar.maxY - 14, 10.5, .medium, ink, .center)
}

func finger(_ x: Double, _ y: Double, _ alpha: Double) {
    circle(x, y + 1.5, 13.5, rgb(0, 0.14 * alpha))
    circle(x, y, 13, rgb(0xFFFFFF, alpha))
    circle(x, y, 10.2, touch.withAlphaComponent(alpha))
}

func fingers(_ t: Double, _ progress: Double) {
    let alpha = pulse(t, down, lift)
    if alpha > 0 {
        for (dx, dy) in [(0.0, 80.0), (30.0, 56.0)] {
            let start = pad.minX + 52 + dx, x = start + 110 * progress, y = pad.minY + dy
            for i in 0..<44 where x - start > 1 { // fades towards where the finger came from
                let from = max(start, x - 88), step = (x - from) / 44
                touch.withAlphaComponent(0.4 * Double(i + 1) / 44 * alpha).setFill()
                box(from + Double(i) * step, y - 10, step, 20).fill()
            }
            finger(x, y, alpha)
        }
    }
    if t >= tapDown, t < tapUp + 0.5 {
        let ring = ramp(t, tapDown + 0.05, tapUp + 0.45)
        for (dx, dy) in [(-40.0, 78.0), (0.0, 58.0), (40.0, 66.0)] {
            let c = CGPoint(x: pad.midX + dx, y: pad.minY + dy)
            circle(c.x, c.y, 13 + 14 * ring, touch.withAlphaComponent(0.35 * (1 - ring)))
            finger(c.x, c.y, pulse(t, tapDown, tapUp))
        }
    }
}

func draw(_ t: Double) {
    page.setFill(); CGRect(origin: .zero, size: size).fill()
    let progress = ramp(t, moveStart, moveEnd)
    body()
    clipped(screen, 10) { desktop(t); switcher(t, progress) }
    fingers(t, progress)
    let first = t < 4.1
    let alpha = first ? ramp(t, -0.01, 0.2) * (1 - ramp(t, 3.9, 4.1)) : ramp(t, 4.1, 4.3) * (1 - ramp(t, length - 0.2, length))
    text(first ? "Slide two fingers to pick an app" : "Tap with three to jump back", size.width / 2, 645, 20, .semibold, ink.withAlphaComponent(alpha), .center)
}

let frames = Int(length * fps)
let out = CGImageDestinationCreateWithURL(URL(fileURLWithPath: CommandLine.arguments[1]) as CFURL, "com.compuserve.gif" as CFString, frames, nil)!
CGImageDestinationSetProperties(out, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFLoopCount: 0]] as CFDictionary)
for i in 0..<frames {
    autoreleasepool {
        let c = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8, bytesPerRow: 0,
                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
        c.translateBy(x: 0, y: size.height * scale); c.scaleBy(x: scale, y: -scale)
        NSGraphicsContext.current = NSGraphicsContext(cgContext: c, flipped: true)
        draw(Double(i) / fps)
        CGImageDestinationAddImage(out, c.makeImage()!, [kCGImagePropertyGIFDictionary: [kCGImagePropertyGIFUnclampedDelayTime: 1 / fps]] as CFDictionary)
    }
}
precondition(CGImageDestinationFinalize(out))
