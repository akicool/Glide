import AppKit
import ApplicationServices
import CMultitouch
import GestureCore

final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    private let settings = Settings()
    private let live = LiveTouches()
    private let switcher = AppSwitcher()
    private let filter = EventFilter()
    /// Exists only while the instant panel is turned on.
    private var panel: SwitcherPanel?
    private lazy var window = SettingsWindow(settings: settings, live: live)
    private var recognizers: [Int32: GestureRecognizer] = [:]
    private var lastFrame = Date.distantPast
    private var timer: Timer?
    private var statusItem: NSStatusItem!

    func applicationWillFinishLaunching(_ notification: Notification) {
        applyDockPreference()
    }

    private func applyDockPreference() {
        NSApp.setActivationPolicy(settings.showInDock ? .regular : .accessory)
    }

    private func applyPanelPreference() {
        abortAll() // with whichever switcher is showing now
        guard settings.fastPanel else { panel = nil; return }
        guard panel == nil else { return }
        let new = SwitcherPanel()
        new.onSelectSelf = { [weak self] in self?.showSettings() }
        new.warmUp()
        panel = new
    }

    private func perform(_ action: GestureAction) {
        if let panel, action != .previousApp { panel.perform(action) } else { switcher.perform(action) }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.mainMenu = makeMainMenu()
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        statusItem.menu = NSMenu()
        statusItem.menu?.delegate = self
        settings.onChange = { [weak self] in self?.reset() }
        settings.onDockChange = { [weak self] in
            self?.applyDockPreference()
            // Leaving the Dock deactivates the app, which would send its window to the back.
            DispatchQueue.main.async { self?.window.show() }
        }
        settings.onLanguageChange = { [weak self] in
            NSApp.mainMenu = self?.makeMainMenu()
            self?.live.lastGesture = nil // was written in the old language
        }
        settings.onPanelChange = { [weak self] in self?.applyPanelPreference() }
        applyPanelPreference()
        settings.onHapticChange = { [weak self] in self?.vibrate(device: 0) }
        updateIcon()

        FrameHub.receive = { [weak self] in self?.receive(device: $0, fingers: $1, time: $2) }
        filter.ownsMovement = { [weak self] in self?.recognizers.values.contains { $0.ownsMovement } ?? false }
        startDevices()
        observeSleep()
        refreshState()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in self?.tick() }
        if !launchedAtLogin || !settings.hasAccess { showSettings() }
    }

    private var launchedAtLogin: Bool {
        guard let event = NSAppleEventManager.shared().currentAppleEvent, event.eventID == kAEOpenApplication else { return false }
        return event.paramDescriptor(forKeyword: keyAEPropData)?.enumCodeValue == keyAELaunchedAsLogInItem
    }

    /// Opening the app again from Finder or Spotlight shows the window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showSettings()
        return false
    }

    func applicationWillTerminate(_ notification: Notification) {
        abortAll()
        GLStop()
    }

    // MARK: Gestures

    private func startDevices() {
        reset()
        settings.hasTrackpad = GLStart(onFrame) > 0
    }

    private func observeSleep() {
        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            self?.abortAll()
            GLStop()
        }
        center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            DispatchQueue.main.asyncAfter(deadline: .now() + 1) { self?.startDevices() }
        }
    }

    private func tick() {
        refreshState()
        // Never leave Cmd held or scrolling blocked if frames stop arriving mid-gesture.
        if recognizers.values.contains(where: \.ownsMovement), Date().timeIntervalSince(lastFrame) > 1 { abortAll() }
    }

    private func refreshState() {
        let access = AXIsProcessTrusted()
        if access != settings.hasAccess { settings.hasAccess = access }
        let apps = Settings.countApps()
        if apps != settings.appCount { settings.appCount = apps }
        if access { filter.start() } // may be granted while running
    }

    private func abortAll() {
        recognizers.values.flatMap { $0.abort() }.forEach(perform)
    }

    private func reset() {
        abortAll()
        recognizers = [:]
        updateIcon()
    }

    private func receive(device: Int32, fingers: [Finger], time: Double) {
        lastFrame = Date()
        let size = GLSurface(device)
        let recognizer = recognizers[device] ?? GestureRecognizer(tuning: settings.tuning(surfaceHeight: Double(size.y)))
        recognizer.appCount = Settings.countApps
        recognizer.mayClaimLine = { [settings] in !Exclusions.apply(settings.excluded) }
        recognizers[device] = recognizer
        let actions = settings.enabled ? recognizer.process(fingers, at: time) : []
        for action in actions {
            if action == .previousApp, Date().timeIntervalSince(filter.lastClick) < 0.5 { continue }
            if settings.hasAccess { perform(action) }
            if action != .open, action != .commit { vibrate(device: device) }
            describe(action)
        }
        guard window.isVisible else { return }
        live.dots = fingers.map {
            .init(id: $0.id, x: $0.x / Double(size.x), y: 1 - $0.y / Double(size.y))
        }
        live.isDrawing = recognizer.ownsMovement
    }

    private func vibrate(device: Int32) {
        if settings.haptic != 0 { _ = GLHaptic(device, Int32(settings.haptic)) }
    }

    private func describe(_ action: GestureAction) {
        switch action {
        case .previousApp: live.lastGesture = tr("Tap: previous app")
        case .open: live.lastGesture = tr("Slide: switcher open")
        case .step(let n): live.lastGesture = n > 0 ? tr("Slide: forward") : tr("Slide: back")
        case .commit: live.lastGesture = tr("Slide: app selected")
        case .cancel: live.lastGesture = tr("Cancelled")
        }
    }

    // MARK: Menus

    func menuNeedsUpdate(_ menu: NSMenu) {
        menu.removeAllItems()
        if !settings.hasAccess {
            menu.addItem(item(tr("Allow access…"), #selector(openAccessibility)))
            menu.addItem(.separator())
        }
        let toggle = item(tr("Gestures on"), #selector(toggleEnabled))
        toggle.state = settings.enabled ? .on : .off
        menu.addItem(toggle)
        // Opening this menu does not change the active app.
        if let app = NSWorkspace.shared.frontmostApplication, let id = app.bundleIdentifier, id != Bundle.main.bundleIdentifier {
            let exclude = item(tr("Turn off slide in %@", app.localizedName ?? id), #selector(toggleExclusion(_:)))
            exclude.representedObject = id
            exclude.state = settings.excluded.contains(id) ? .on : .off
            menu.addItem(exclude)
        }
        menu.addItem(item(tr("Settings…"), #selector(showSettings), key: ","))
        menu.addItem(.separator())
        menu.addItem(withTitle: tr("Quit Glide"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
    }

    private func makeMainMenu() -> NSMenu {
        let main = NSMenu(), holder = NSMenuItem(), sub = NSMenu()
        sub.addItem(withTitle: tr("Close Window"), action: #selector(NSWindow.performClose(_:)), keyEquivalent: "w")
        sub.addItem(withTitle: tr("Quit Glide"), action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        holder.submenu = sub
        main.addItem(holder)
        return main
    }

    private func item(_ title: String, _ action: Selector, key: String = "") -> NSMenuItem {
        let i = NSMenuItem(title: title, action: action, keyEquivalent: key)
        i.target = self
        return i
    }

    private func updateIcon() {
        guard let button = statusItem?.button else { return }
        let name = settings.enabled ? "arrow.left.arrow.right.circle" : "pause.circle"
        button.image = NSImage(systemSymbolName: name, accessibilityDescription: "Glide")
        button.appearsDisabled = !settings.enabled
    }

    @objc private func showSettings() {
        settings.refreshLoginItem()
        window.show()
    }
    @objc private func toggleExclusion(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        if settings.excluded.contains(id) { settings.excluded.removeAll { $0 == id } } else { settings.exclude([id]) }
    }
    @objc private func toggleEnabled() { settings.enabled.toggle() }
    @objc private func openAccessibility() { settings.openAccessibilitySettings() }
}
