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
                Row("Жесты включены") { Toggle("Жесты включены", isOn: $settings.enabled) }
            }
            Card {
                Row("Тап тремя пальцами", detail: "Сразу в прошлое приложение", icon: "hand.tap") {
                    Toggle("Тап тремя пальцами", isOn: $settings.tapEnabled)
                }
                Divider()
                Row("Линия двумя пальцами", detail: "Открывает список приложений и листает его", icon: "arrow.left.and.right") {
                    Toggle("Линия двумя пальцами", isOn: $settings.lineEnabled)
                }
                Divider()
                Group {
                    Row("Где начинать линию", detail: settings.wholeTrackpad
                        ? "Отключает прокрутку вбок и «назад»" : "Ниже прокрутка работает как обычно") {
                        Picker("Где начинать линию", selection: $settings.wholeTrackpad) {
                            Text("в верхней трети").tag(false)
                            Text("на всём тачпаде").tag(true)
                        }
                    }
                    Divider()
                    Row("Панель приложений", detail: settings.fastPanel
                        ? "Появляется сразу" : "Обычный Cmd+Tab, появляется с паузой") {
                        Picker("Панель приложений", selection: $settings.fastPanel) {
                            Text("системная").tag(false)
                            Text("быстрая").tag(true)
                        }
                    }
                    Divider()
                    SpeedSlider(settings: settings)
                    Divider()
                    Row("Исключения", detail: exclusionSummary) {
                        Button("Изменить…") { isEditingExclusions = true }
                            .popover(isPresented: $isEditingExclusions, arrowEdge: .trailing) {
                                ExclusionsEditor(settings: settings)
                            }
                    }
                }
                .disabled(!settings.lineEnabled)
                Divider()
                Row("Вибрация") {
                    Picker("Вибрация", selection: $settings.haptic) {
                        Text("выключена").tag(0)
                        Text("слабая").tag(3)
                        Text("средняя").tag(4)
                        Text("сильная").tag(6)
                    }
                }
            }
            .disabled(!settings.enabled)
            Card {
                Row("Показывать в Dock") { Toggle("Показывать в Dock", isOn: $settings.showInDock) }
                Divider()
                Row("Запускать при входе в систему", detail: settings.loginError) {
                    Toggle("Запускать при входе в систему", isOn: Binding(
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
        case 0: return "Линия работает во всех приложениях"
        case 1...2: return "Линия отключена в " + names.joined(separator: ", ")
        default: return "Линия отключена в \(names[0]) и ещё \(names.count - 1)"
        }
    }

    private var accessBanner: some View {
        Card {
            HStack(spacing: 12) {
                Image(systemName: "exclamationmark.triangle.fill").foregroundStyle(.orange).font(.title2)
                VStack(alignment: .leading, spacing: 2) {
                    Text("Нужен доступ").font(.headline)
                    Text("Включите Glide в «Универсальном доступе». Если он уже в списке, удалите его и добавьте снова.")
                        .font(.callout).foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Button("Открыть") { settings.openAccessibilitySettings() }.controlSize(.regular)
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
        .padding(.vertical, 9)
    }
}

/// Speed in 5% notches that can be felt while dragging.
private struct SpeedSlider: View {
    @ObservedObject var settings: Settings

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text("Скорость листания")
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
            .accessibilityLabel("Скорость листания")
            ZStack {
                Text("медленно").frame(maxWidth: .infinity, alignment: .leading)
                Text("средне")
                Text("быстро").frame(maxWidth: .infinity, alignment: .trailing)
            }
            .font(.caption).foregroundStyle(.secondary)
            Text("Открыто приложений: \(settings.appCount), шаг \(step) мм")
                .font(.subheadline).foregroundStyle(.secondary)
        }
        .padding(.vertical, 9)
    }

    private var step: String {
        settings.tuning(surfaceHeight: 0).step(appCount: settings.appCount)
            .formatted(.number.precision(.fractionLength(0...1)).locale(Locale(identifier: "ru")))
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
                            Label("Линия", systemImage: "arrow.left.and.right")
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
        .accessibilityLabel("Касания тачпада. \(caption)")
    }

    private var caption: String {
        if !settings.hasTrackpad { return "Тачпад не найден" }
        return live.lastGesture ?? "Коснитесь тачпада, чтобы проверить жесты"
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
