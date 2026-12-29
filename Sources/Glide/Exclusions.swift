import AppKit
import GestureCore
import SwiftUI

/// Decides whether a two-finger line belongs to an excluded app.
enum Exclusions {
    static func apply(_ bundleIDs: [String]) -> Bool {
        guard !bundleIDs.isEmpty else { return false }
        let ids = Set(bundleIDs)
        if let front = NSWorkspace.shared.frontmostApplication?.bundleIdentifier, ids.contains(front) { return true }
        // Launchers and other overlays often never become the active app, so look under the pointer too.
        let pids = Set(NSWorkspace.shared.runningApplications
            .filter { $0.bundleIdentifier.map(ids.contains) ?? false }.map(\.processIdentifier))
        guard !pids.isEmpty, let pointer = CGEvent(source: nil)?.location else { return false }
        return onScreen().shows(pids, at: pointer)
    }

    private static func onScreen() -> WindowStack {
        let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] ?? []
        return WindowStack(list.compactMap { w in
            guard let pid = w[kCGWindowOwnerPID as String] as? Int32, let layer = w[kCGWindowLayer as String] as? Int,
                  (w[kCGWindowAlpha as String] as? Double ?? 1) > 0.05,
                  let bounds = w[kCGWindowBounds as String] as? NSDictionary, let frame = CGRect(dictionaryRepresentation: bounds),
                  w[kCGWindowOwnerName as String] as? String != "WindowManager" // Stage Manager's own frames
            else { return nil }
            return .init(pid: pid, layer: layer, frame: frame)
        })
    }
}

struct AppInfo: Identifiable {
    let id: String, name: String, icon: NSImage

    init(bundleID: String) {
        id = bundleID
        if let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) {
            name = FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
            icon = NSWorkspace.shared.icon(forFile: url.path)
        } else {
            name = bundleID // no longer installed
            icon = NSWorkspace.shared.icon(for: .applicationBundle)
        }
    }

    /// Running apps worth offering: everything in the Dock, plus menu bar apps and launchers the user installed.
    static func candidates(excluding: [String]) -> [AppInfo] {
        let skip = Set(excluding + [Bundle.main.bundleIdentifier ?? ""])
        var seen = Set<String>()
        return NSWorkspace.shared.runningApplications.compactMap { app -> String? in
            guard let id = app.bundleIdentifier, !skip.contains(id), let path = app.bundleURL?.path else { return nil }
            let isTopLevel = path.components(separatedBy: ".app").count == 2 // not a helper inside another app
            let isInstalled = path.hasPrefix("/Applications/") || path.hasPrefix(NSHomeDirectory() + "/Applications/")
            guard app.activationPolicy == .regular || (app.activationPolicy == .accessory && isTopLevel && isInstalled),
                  seen.insert(id).inserted else { return nil }
            return id
        }
        .map(AppInfo.init).sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }
}

/// The list behind the "Edit…" button.
struct ExclusionsEditor: View {
    @ObservedObject var settings: Settings

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(tr("Slide is off in these apps")).font(.headline)
            if settings.excluded.isEmpty {
                Text(tr("No apps yet. Add one where you need two-finger swipes."))
                    .foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: 6) {
                ForEach(settings.excluded.map(AppInfo.init)) { app in
                    HStack(spacing: 8) {
                        Image(nsImage: app.icon).resizable().frame(width: 22, height: 22)
                        Text(app.name).lineLimit(1)
                        Spacer()
                        Button { settings.excluded.removeAll { $0 == app.id } } label: { Image(systemName: "minus.circle.fill") }
                            .buttonStyle(.borderless).foregroundStyle(.secondary)
                            .help(tr("Remove from exclusions")).accessibilityLabel(tr("Remove %@", app.name))
                    }
                }
            }
            Menu(tr("Add")) {
                ForEach(AppInfo.candidates(excluding: settings.excluded)) { app in
                    Button { settings.exclude([app.id]) } label: {
                        Label { Text(app.name) } icon: { Image(nsImage: Self.menuSize(app.icon)) }
                    }
                }
                Divider()
                Button(tr("Choose from Applications…")) { settings.chooseExcludedApps() }
            }
            .fixedSize()
        }
        .padding(14)
        .frame(width: 280)
    }

    private static func menuSize(_ icon: NSImage) -> NSImage {
        let copy = icon.copy() as! NSImage
        copy.size = NSSize(width: 16, height: 16)
        return copy
    }
}
