import AppKit
import ApplicationServices
import CMultitouch
import GestureCore

// MARK: - Trackpad frames

/// Called on a framework thread; copies the frame and hands it to the main queue.
let onFrame: GLFrameHandler = { device, touches, count, timestamp, width, height in
    var fingers: [Finger] = []
    if let touches {
        for i in 0..<Int(count) where touches[i].state == 3 || touches[i].state == 4 {
            let p = touches[i].normalized.position
            fingers.append(Finger(id: touches[i].identifier, x: Double(p.x * width), y: Double(p.y * height)))
        }
    }
    DispatchQueue.main.async { FrameHub.receive?(device, fingers, timestamp) }
}

enum FrameHub {
    static var receive: ((Int32, [Finger], Double) -> Void)?
}

// MARK: - Keyboard

/// Drives the system app switcher with synthetic Cmd+Tab.
final class AppSwitcher {
    private let source = CGEventSource(stateID: .privateState)

    func perform(_ action: GestureAction) {
        switch action {
        case .previousApp:
            [.open, .step(1), .commit].forEach(perform)
        case .open:
            post(55, down: true, .maskCommand)
        case .step(let n):
            let flags: CGEventFlags = n > 0 ? .maskCommand : [.maskCommand, .maskShift]
            post(48, down: true, flags)
            post(48, down: false, flags)
        case .commit:
            post(55, down: false, [])
        case .cancel:
            post(53, down: true, .maskCommand)
            post(53, down: false, .maskCommand)
            post(55, down: false, [])
        }
    }

    private func post(_ key: CGKeyCode, down: Bool, _ flags: CGEventFlags) {
        let event = CGEvent(keyboardEventSource: source, virtualKey: key, keyDown: down)
        event?.flags = flags
        event?.post(tap: .cghidEventTap)
    }
}

// MARK: - Scroll filter

/// Swallows two-finger scrolling while a line is being drawn, so the page underneath stays put,
/// and notices physical clicks, so a three-finger press is not taken for a tap.
final class EventFilter {
    var ownsMovement: () -> Bool = { false }
    private(set) var lastClick = Date.distantPast
    private var tap: CFMachPort?
    private var dropMomentum = false

    /// Needs Accessibility access; safe to call again until it succeeds.
    func start() {
        guard tap == nil else { return }
        let types: [CGEventType] = [.scrollWheel, .leftMouseDown, .rightMouseDown, .otherMouseDown]
        let mask = types.reduce(CGEventMask(0)) { $0 | (1 << CGEventMask($1.rawValue)) }
        tap = CGEvent.tapCreate(tap: .cgSessionEventTap, place: .headInsertEventTap, options: .defaultTap,
                                eventsOfInterest: mask, callback: { _, type, event, info in
            let filter = Unmanaged<EventFilter>.fromOpaque(info!).takeUnretainedValue()
            return filter.keep(type, event) ? Unmanaged.passUnretained(event) : nil
        }, userInfo: Unmanaged.passUnretained(self).toOpaque())
        guard let tap else { return }
        CFRunLoopAddSource(CFRunLoopGetMain(), CFMachPortCreateRunLoopSource(nil, tap, 0), .commonModes)
    }

    private func keep(_ type: CGEventType, _ event: CGEvent) -> Bool {
        switch type {
        case .tapDisabledByTimeout, .tapDisabledByUserInput:
            if let tap { CGEvent.tapEnable(tap: tap, enable: true) }
            return true
        case .scrollWheel:
            let phase = event.getIntegerValueField(.scrollWheelEventScrollPhase)
            let momentum = event.getIntegerValueField(.scrollWheelEventMomentumPhase)
            let isTrackpad = phase != 0 || momentum != 0
            guard isTrackpad else { return true } // a mouse wheel
            if ownsMovement() {
                dropMomentum = true
                return phase == 4 || phase == 8 // let the app see its scroll end or cancel
            }
            if momentum != 0 { return !dropMomentum }
            if phase == 1 || phase == 128 { dropMomentum = false } // a new scroll begins
            return true
        default:
            lastClick = Date()
            return true
        }
    }
}
