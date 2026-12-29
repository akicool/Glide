import AppKit
import CMultitouch
import GestureCore

// `Glide --probe 10` prints what the trackpad reports, without sending any keys.
if let i = CommandLine.arguments.firstIndex(of: "--probe") {
    let seconds = CommandLine.arguments.dropFirst(i + 1).first.flatMap(Double.init) ?? 10
    var frames = 0, maxFingers = 0
    var sample: Finger?
    FrameHub.receive = { _, fingers, _ in
        frames += 1
        maxFingers = max(maxFingers, fingers.count)
        if let f = fingers.first { sample = f }
    }
    print("devices:", GLStart(onFrame))
    RunLoop.main.run(until: Date().addingTimeInterval(seconds))
    GLStop()
    print("frames: \(frames), max fingers: \(maxFingers), last position mm: \(sample.map { "\($0.x), \($0.y)" } ?? "-")")
    exit(0)
}

let app = NSApplication.shared

// `Glide --snapshot out.png [dark]` draws the settings window with sample data.
if let i = CommandLine.arguments.firstIndex(of: "--snapshot"), CommandLine.arguments.count > i + 1 {
    app.setActivationPolicy(.accessory)
    SettingsWindow.snapshot(to: CommandLine.arguments[i + 1], dark: CommandLine.arguments.contains("dark"))
    exit(0)
}

// `Glide --snapshot-panel out.png` does the same for the instant app panel and times it.
if let i = CommandLine.arguments.firstIndex(of: "--snapshot-panel"), CommandLine.arguments.count > i + 1 {
    app.setActivationPolicy(.accessory)
    SwitcherPanel.snapshot(to: CommandLine.arguments[i + 1])
    exit(0)
}

// `Glide --snapshot-exclusions out.png` draws the exclusions list and prints the apps it offers.
if let i = CommandLine.arguments.firstIndex(of: "--snapshot-exclusions"), CommandLine.arguments.count > i + 1 {
    app.setActivationPolicy(.accessory)
    SettingsWindow.snapshotExclusions(to: CommandLine.arguments[i + 1])
    exit(0)
}

let delegate = AppDelegate()
app.delegate = delegate // sets the activation policy from the "show in Dock" preference
app.run()
