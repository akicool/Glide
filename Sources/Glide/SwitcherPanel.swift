import AppKit
import ApplicationServices
import GestureCore
import SwiftUI

/// Glide's own app switcher. Unlike the system one, it appears without a delay.
final class SwitcherPanel {
    private final class Model: ObservableObject {
        struct Entry: Identifiable { let id: Int32; let name: String; let icon: NSImage }
        @Published var entries: [Entry] = []
        @Published var selection: Int?
        @Published var iconSize: CGFloat = 80
    }

    /// Glide itself was picked; it may have no open window to bring forward.
    var onSelectSelf: () -> Void = {}

    private let model = Model()
    private let panel: NSPanel
    private let host: NSHostingView<PanelView>
    private var list: SwitcherList
    private var apps: [Int32: NSRunningApplication] = [:]
    private var observer: NSObjectProtocol?

    init() {
        host = NSHostingView(rootView: PanelView(model: model))
        panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        let background = NSVisualEffectView()
        background.material = .popover
        background.state = .active // the panel never becomes key, which would otherwise dim it
        background.maskImage = Self.roundedMask(radius: 26)
        background.addSubview(host)
        host.autoresizingMask = [.width, .height]
        panel.contentView = background
        panel.level = .popUpMenu
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = true
        panel.ignoresMouseEvents = true
        panel.animationBehavior = .none
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]

        // Window stacking order is a good first guess at which apps were used last.
        let windows = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        var seen = Set<Int32>()
        list = SwitcherList(recent: windows.compactMap { $0[kCGWindowOwnerPID as String] as? Int32 }.filter { seen.insert($0).inserted })
        observer = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main) { [weak self] note in
            guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication else { return }
            self?.list.activated(app.processIdentifier)
        }
    }

    deinit { observer.map(NSWorkspace.shared.notificationCenter.removeObserver) }

    /// Opens once invisibly, so that loading icons and building the view does not slow down the first gesture.
    func warmUp() {
        panel.alphaValue = 0
        open()
        CATransaction.flush()
        panel.orderOut(nil)
        panel.alphaValue = 1
    }

    func perform(_ action: GestureAction) {
        switch action {
        case .open: open()
        case .step(let n):
            list.step(n)
            model.selection = list.selection
        case .commit:
            panel.orderOut(nil)
            guard let app = list.selected.flatMap({ apps[$0] }) else { return }
            if app == .current { onSelectSelf() } else { Self.activate(app) }
        case .cancel: panel.orderOut(nil)
        case .previousApp: break // a plain Cmd+Tab, which needs no panel
        }
    }

    private func open() {
        let running = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular && !$0.isTerminated }
        apps = Dictionary(running.map { ($0.processIdentifier, $0) }, uniquingKeysWith: { a, _ in a })
        list.open(running: running.map(\.processIdentifier),
                  frontmost: NSWorkspace.shared.frontmostApplication?.processIdentifier)
        let mouse = NSEvent.mouseLocation
        guard let screen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) ?? NSScreen.main else { return }

        let count = CGFloat(max(1, list.items.count))
        model.iconSize = min(80, max(28, (screen.frame.width * 0.9 - 2 * PanelView.margin) / count - PanelView.gap))
        model.entries = list.items.compactMap { pid in
            apps[pid].map { .init(id: pid, name: $0.localizedName ?? "", icon: $0.icon ?? NSImage()) }
        }
        model.selection = list.selection
        let size = NSSize(width: count * (model.iconSize + PanelView.gap) + 2 * PanelView.margin,
                          height: model.iconSize + PanelView.gap + PanelView.nameHeight + 2 * PanelView.margin)
        panel.setFrame(NSRect(x: screen.frame.midX - size.width / 2, y: screen.frame.midY - size.height / 2,
                              width: size.width, height: size.height), display: false)
        host.layoutSubtreeIfNeeded()
        panel.orderFrontRegardless()
        panel.displayIfNeeded()
    }

    private static func activate(_ app: NSRunningApplication) {
        if app.isHidden { app.unhide() }
        // macOS may refuse activate() from a background app; Accessibility access is what makes it stick.
        let element = AXUIElementCreateApplication(app.processIdentifier)
        AXUIElementSetMessagingTimeout(element, 0.3)
        AXUIElementSetAttributeValue(element, kAXFrontmostAttribute as CFString, kCFBooleanTrue)
        app.activate(options: [.activateAllWindows])
    }

    private static func roundedMask(radius: CGFloat) -> NSImage {
        let side = radius * 2 + 1
        let image = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            NSColor.black.setFill()
            NSBezierPath(roundedRect: rect, xRadius: radius, yRadius: radius).fill()
            return true
        }
        image.capInsets = NSEdgeInsets(top: radius, left: radius, bottom: radius, right: radius)
        image.resizingMode = .stretch
        return image
    }

    private struct PanelView: View {
        static let margin: CGFloat = 16, gap: CGFloat = 16, nameHeight: CGFloat = 24
        @ObservedObject var model: Model

        var body: some View {
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(Array(model.entries.enumerated()), id: \.element.id) { index, entry in
                        Image(nsImage: entry.icon).resizable()
                            .frame(width: model.iconSize, height: model.iconSize)
                            .padding(Self.gap / 2)
                            .background(RoundedRectangle(cornerRadius: 14)
                                .fill(.primary.opacity(index == model.selection ? 0.18 : 0)))
                    }
                }
                Text(selectedName).font(.system(size: 13, weight: .medium)).lineLimit(1)
                    .frame(height: Self.nameHeight, alignment: .bottom)
            }
            .padding(Self.margin)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }

        private var selectedName: String {
            guard let i = model.selection, model.entries.indices.contains(i) else { return " " }
            return model.entries[i].name
        }
    }

    /// Shows the panel briefly, saves a picture of it and prints how long each opening took. Activates nothing.
    static func snapshot(to path: String) {
        let p = SwitcherPanel()
        p.warmUp()
        for round in 1...3 {
            let t = CACurrentMediaTime()
            p.perform(.open)
            p.perform(.step(1))
            p.host.layoutSubtreeIfNeeded()
            CATransaction.flush()
            print(String(format: "opening %d: %.1f ms, %d apps", round, (CACurrentMediaTime() - t) * 1000, p.model.entries.count))
            RunLoop.main.run(until: Date().addingTimeInterval(0.2))
            if round == 3, let view = p.panel.contentView, let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) {
                view.cacheDisplay(in: view.bounds, to: rep)
                try? rep.representation(using: .png, properties: [:])?.write(to: URL(fileURLWithPath: path))
            }
            p.perform(.cancel)
        }
    }
}
