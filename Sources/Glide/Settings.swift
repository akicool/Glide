import AppKit
import CMultitouch
import GestureCore
import ServiceManagement
import UniformTypeIdentifiers

/// User preferences plus the system state shown in the window.
final class Settings: ObservableObject {
    private let defaults = UserDefaults.standard
    /// Reading the preferences must not write them back: values given on the command line would stick.
    private var isLoaded = false
    var onChange: () -> Void = {}
    var onHapticChange: () -> Void = {}
    var onDockChange: () -> Void = {}
    var onLanguageChange: () -> Void = {}
    var onPanelChange: () -> Void = {}

    static let zoneFraction = 1.0 / 3

    @Published var enabled = true { didSet { save(enabled, "enabled") } }
    @Published var tapEnabled = true { didSet { save(tapEnabled, "tapEnabled") } }
    @Published var lineEnabled = true { didSet { save(lineEnabled, "lineEnabled") } }
    /// Lines anywhere on the trackpad replace sideways scrolling; otherwise only in the top third.
    @Published var wholeTrackpad = false { didSet { save(wholeTrackpad, "wholeTrackpad") } }
    /// Glide's own instant panel instead of the system app switcher.
    @Published var fastPanel = false { didSet { save(fastPanel, "fastPanel"); onPanelChange() } }
    /// 0 = slow, 0.5 = medium, 1 = fast.
    @Published var speed = 0.5 { didSet { save(speed, "speed") } }
    /// Haptic pattern for GLHaptic, 0 = off.
    @Published var haptic = 4 { didSet { save(haptic, "haptic"); onHapticChange() } }

    /// Bundle identifiers of apps where lines are left alone.
    @Published var excluded: [String] = [] { didSet { save(excluded, "excluded") } }
    @Published var language = Language.system {
        willSet { Language.current = newValue } // before the views redraw
        didSet { save(language.rawValue, "language"); if isLoaded { onLanguageChange() } }
    }
    @Published var showInDock = true { didSet { save(showInDock, "showInDock"); onDockChange() } }

    @Published var hasAccess = true
    @Published var hasTrackpad = true
    @Published var appCount = Settings.countApps()
    @Published var launchAtLogin = false
    @Published var loginError: String?

    init() {
        defaults.register(defaults: ["enabled": true, "tapEnabled": true, "lineEnabled": true,
                                     "wholeTrackpad": false, "fastPanel": false, "speed": 0.5, "haptic": 4,
                                     "showInDock": true, "excluded": ["app.remixdesign.LaunchOS"]])
        enabled = defaults.bool(forKey: "enabled")
        tapEnabled = defaults.bool(forKey: "tapEnabled")
        lineEnabled = defaults.bool(forKey: "lineEnabled")
        wholeTrackpad = defaults.bool(forKey: "wholeTrackpad")
        fastPanel = defaults.bool(forKey: "fastPanel")
        if let old = defaults.object(forKey: "lineStep") as? Double { // the three-way choice used before 0.7
            defaults.set(old < 10 ? 0.65 : old > 14 ? 0.2 : 0.4, forKey: "speed")
            defaults.removeObject(forKey: "lineStep")
        }
        speed = defaults.double(forKey: "speed")
        haptic = defaults.integer(forKey: "haptic")
        showInDock = defaults.bool(forKey: "showInDock")
        excluded = defaults.stringArray(forKey: "excluded") ?? []
        language = Language(rawValue: defaults.string(forKey: "language") ?? "") ?? .system
        isLoaded = true
    }

    func tuning(surfaceHeight: Double) -> GestureRecognizer.Tuning {
        var t = GestureRecognizer.Tuning()
        t.tapEnabled = tapEnabled
        t.lineEnabled = lineEnabled
        t.lineMinimumY = wholeTrackpad ? 0 : surfaceHeight * (1 - Self.zoneFraction)
        if fastPanel { t.panelDelay = 0 } // nothing to wait for
        t.listTravel = GestureRecognizer.Tuning.listTravel(speed: speed)
        return t
    }

    /// Apps the system switcher lists.
    static func countApps() -> Int {
        NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }.count
    }

    /// One tick while dragging the speed slider: strong on slow, medium and fast, weak in between.
    func tickSpeed() {
        guard haptic != 0 else { return }
        _ = GLHaptic(0, [0, 0.5, 1].contains(speed) ? 6 : 3)
    }

    func exclude(_ bundleIDs: [String]) {
        let new = bundleIDs.filter { !excluded.contains($0) }
        if !new.isEmpty { excluded += new }
    }

    func chooseExcludedApps() {
        let panel = NSOpenPanel()
        panel.directoryURL = URL(fileURLWithPath: "/Applications")
        panel.allowedContentTypes = [.applicationBundle]
        panel.allowsMultipleSelection = true
        panel.prompt = tr("Add")
        panel.message = tr("Choose apps where the two-finger slide should be off")
        guard panel.runModal() == .OK else { return }
        exclude(panel.urls.compactMap { Bundle(url: $0)?.bundleIdentifier })
    }

    func refreshLoginItem() { launchAtLogin = SMAppService.mainApp.status == .enabled }

    func setLaunchAtLogin(_ on: Bool) {
        do {
            if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginError = nil
        } catch {
            loginError = error.localizedDescription
        }
        refreshLoginItem()
    }

    func openAccessibilitySettings() {
        NSWorkspace.shared.open(URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_Accessibility")!)
    }

    private func save(_ value: Any, _ key: String) {
        guard isLoaded else { return }
        defaults.set(value, forKey: key)
        onChange()
    }
}

/// What the trackpad reports right now; only updated while the window is visible.
final class LiveTouches: ObservableObject {
    struct Dot: Identifiable { let id: Int32; let x, y: Double } // 0...1, origin top-left
    @Published var dots: [Dot] = []
    @Published var isDrawing = false
    @Published var lastGesture: String?
}
