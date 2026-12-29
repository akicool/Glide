import AppKit
import SwiftUI

/// Laid out by hand: a grouped Form gives multi-line rows the wrong height once it is sized to fit.
struct SettingsView: View {
    @ObservedObject var settings: Settings
    let live: LiveTouches
    @State private var isEditingExclusions = false

    var body: some View {
        VStack(spacing: 14) {
            if !settings.hasAccess { accessBanner }
            Card {
                TrackpadPreview(settings: settings, live: live)
                Divider()
                Row(tr("Gestures on")) { Toggle(tr("Gestures on"), isOn: $settings.enabled) }
            }
            Card {
                Row(tr("Three-finger tap"), detail: tr("Goes straight to the previous app"), icon: "hand.tap") {
                    Toggle(tr("Three-finger tap"), isOn: $settings.tapEnabled)
                }
                Divider()
                Row(tr("Two-finger slide"), detail: tr("Opens the app switcher and moves through it"), icon: "arrow.left.and.right") {
                    Toggle(tr("Two-finger slide"), isOn: $settings.lineEnabled)
                }
                Divider()
                Group {
                    Row(tr("Where to start the slide"), detail: settings.wholeTrackpad
                        ? tr("Replaces sideways scrolling and swipe back") : tr("Scrolling works as usual below it")) {
                        Picker(tr("Where to start the slide"), selection: $settings.wholeTrackpad) {
                            Text(tr("Top third")).tag(false)
                            Text(tr("Whole trackpad")).tag(true)
                        }
                    }
                    Divider()
                    Row(tr("App switcher"), detail: settings.fastPanel
                        ? tr("Appears at once") : tr("Standard Cmd+Tab, appears after a pause")) {
                        Picker(tr("App switcher"), selection: $settings.fastPanel) {
                            Text(tr("System")).tag(false)
                            Text(tr("Instant")).tag(true)
                        }
                    }
                    Divider()
                    SpeedSlider(settings: settings)
                    Divider()
                    Row(tr("Exclusions"), detail: exclusionSummary) {
                        Button(tr("Edit…")) { isEditingExclusions = true }
                            .popover(isPresented: $isEditingExclusions, arrowEdge: .trailing) {
                                ExclusionsEditor(settings: settings)
                            }
                    }
                }
                .disabled(!settings.lineEnabled)
                Divider()
                Row(tr("Haptic feedback")) {
                    Picker(tr("Haptic feedback"), selection: $settings.haptic) {
                        Text(tr("Off")).tag(0)
                        Text(tr("Weak")).tag(3)
                        Text(tr("Medium")).tag(4)
                        Text(tr("Strong")).tag(6)
                    }
                }
            }
            .disabled(!settings.enabled)
            Card {
                Row(tr("Language")) {
                    Picker(tr("Language"), selection: $settings.language) {
                        Text(tr("Same as macOS")).tag(Language.system)
                        Text("English").tag(Language.english)
                        Text("Русский").tag(Language.russian)
                    }
                }
                Divider()
                Row(tr("Show in Dock")) { Toggle(tr("Show in Dock"), isOn: $settings.showInDock) }
                Divider()
                Row(tr("Launch at login"), detail: settings.loginError) {
                    Toggle(tr("Launch at login"), isOn: Binding(
                        get: { settings.launchAtLogin }, set: { settings.setLaunchAtLogin($0) }))
                }
            }
        }
        .toggleStyle(.switch)
        .controlSize(.small)
        .padding(20)
        .frame(width: 460)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var exclusionSummary: String {
        let names = settings.excluded.map { AppInfo(bundleID: $0).name }
        switch names.count {
        case 0: return tr("Slide works in all apps")
        case 1...2: return tr("Slide is off in %@", names.joined(separator: ", "))
        default: return tr("Slide is off in %@ and %d more", names[0], names.count - 1)
        }
    }

    private var accessBanner: some View {
        Card {
            HStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange).font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("Access needed")).font(.headline)
                    Text(tr("Turn on Glide in Accessibility. If it is already listed, remove it and add it again."))
                        .font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Button(tr("Open")) { settings.openAccessibilitySettings() }.controlSize(.regular)
            }
            .padding(.vertical, 10)
        }
    }
}

private struct Card<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        VStack(spacing: 0) { content }
            .padding(.horizontal, 12)
            .background(.quaternary.opacity(0.35), in: RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).strokeBorder(.quaternary))
    }
}

/// A title with an optional second line on the left and a control on the right.
private struct Row<Control: View>: View {
    let title: String, detail: String?, icon: String?, control: Control

    init(_ title: String, detail: String? = nil, icon: String? = nil, @ViewBuilder control: () -> Control) {
        self.title = title
        self.detail = detail
        self.icon = icon
        self.control = control()
    }

    var body: some View {
        HStack(spacing: 10) {
            if let icon {
                Image(systemName: icon).font(.title3).foregroundStyle(.tint).frame(width: 24)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                if let detail {
                    Text(detail).font(.subheadline).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 8)
            control.labelsHidden().fixedSize() // the title is still read out by VoiceOver
        }
        .padding(.vertical, 7)
    }
}

/// Speed in 5% notches that can be felt while dragging.
private struct SpeedSlider: View {
    @ObservedObject var settings: Settings

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(tr("Speed"))
                Spacer()
                Text("\(Int((settings.speed * 100).rounded())) %").monospacedDigit().foregroundStyle(.secondary)
            }
            Slider(value: Binding(get: { settings.speed }, set: { new in
                let notch = (new * 20).rounded() / 20
                guard notch != settings.speed else { return }
                settings.speed = notch
                settings.tickSpeed()
            }), in: 0...1)
            .labelsHidden()
            .accessibilityLabel(tr("Speed"))
            ZStack {
                Text(tr("slow")).frame(maxWidth: .infinity, alignment: .leading)
                Text(tr("medium"))
                Text(tr("fast")).frame(maxWidth: .infinity, alignment: .trailing)
            }
            .font(.caption).foregroundStyle(.secondary)
            Text(tr("Open apps: %d, step: %@ mm", settings.appCount, step))
                .font(.subheadline).foregroundStyle(.secondary)
        }
        .padding(.vertical, 9)
    }

    private var step: String {
        settings.tuning(surfaceHeight: 0).step(appCount: settings.appCount)
            .formatted(.number.precision(.fractionLength(0...1)).locale(Language.locale))
    }
}

/// A picture of the trackpad with the fingers on it and the zone where lines start.
private struct TrackpadPreview: View {
    @ObservedObject var settings: Settings
    @ObservedObject var live: LiveTouches

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { geo in
                ZStack {
                    RoundedRectangle(cornerRadius: 14).fill(.quaternary.opacity(0.5))
                    RoundedRectangle(cornerRadius: 14).strokeBorder(.quaternary)
                    if settings.enabled && settings.lineEnabled {
                        let height = settings.wholeTrackpad ? geo.size.height : geo.size.height * Settings.zoneFraction
                        ZStack {
                            Rectangle().fill(.tint.opacity(live.isDrawing ? 0.3 : 0.12))
                            Label(tr("Slide"), systemImage: "arrow.left.and.right")
                                .font(.callout).foregroundStyle(.secondary)
                        }
                        .frame(height: height)
                        .frame(maxHeight: .infinity, alignment: .top)
                        .clipShape(RoundedRectangle(cornerRadius: 14))
                    }
                    ForEach(live.dots) { dot in
                        Circle().fill(.tint.opacity(0.75)).frame(width: 22, height: 22)
                            .position(x: dot.x * geo.size.width, y: dot.y * geo.size.height)
                    }
                }
            }
            .frame(width: 192, height: 120)
            Text(caption).font(.callout).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tr("Trackpad touches. %@", caption))
    }

    private var caption: String {
        if !settings.hasTrackpad { return tr("No trackpad found") }
        return live.lastGesture ?? tr("Touch the trackpad to try the gestures")
    }
}

final class SettingsWindow {
    private let window: NSWindow
    var isVisible: Bool { window.isVisible && window.occlusionState.contains(.visible) }

    init(settings: Settings, live: LiveTouches) {
        window = Self.make(settings, live)
        window.center()
    }

    func show() {
        NSApp.activate(ignoringOtherApps: true)
        window.makeKeyAndOrderFront(nil)
    }

    private static func make(_ settings: Settings, _ live: LiveTouches) -> NSWindow {
        let w = NSWindow(contentViewController: NSHostingController(rootView: SettingsView(settings: settings, live: live)))
        w.title = "Glide"
        w.styleMask = [.titled, .closable, .miniaturizable]
        w.isReleasedWhenClosed = false
        return w
    }

    static func snapshotExclusions(to path: String) {
        let settings = Settings()
        print("offered:", AppInfo.candidates(excluding: settings.excluded).map(\.name))
        save(NSWindow(contentViewController: NSHostingController(rootView: ExclusionsEditor(settings: settings))), to: path)
    }

    static func snapshot(to path: String, dark: Bool) {
        let settings = Settings(), live = LiveTouches()
        settings.hasAccess = !dark
        live.dots = [.init(id: 1, x: 0.66, y: 0.2), .init(id: 2, x: 0.8, y: 0.15)]
        live.isDrawing = true
        let w = make(settings, live)
        w.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        save(w, to: path)
    }

    private static func save(_ w: NSWindow, to path: String) {
        w.setFrameOrigin(NSPoint(x: -5000, y: -5000))
        w.orderFrontRegardless()
        RunLoop.main.run(until: Date().addingTimeInterval(1))
        guard let view = w.contentView?.superview,
              let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return }
        view.cacheDisplay(in: view.bounds, to: rep)
        try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
    }
}
