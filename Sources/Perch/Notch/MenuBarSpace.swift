import AppKit
import HelperAPI

/// Measures the free space left of the notch. Called on demand, never polls.
@MainActor
final class MenuBarSpace: ObservableObject {
    /// `nil` without Accessibility permission.
    @Published private(set) var room: CGFloat?
    @Published private(set) var isAllowed = false

    var notch = NSRect.zero
    private var connection: NSXPCConnection?
    private var generation = 0
    private var applied = 0
    /// The last room measured for each app, shown at once when it comes back to the front.
    private var rooms: [pid_t: CGFloat] = [:]
    /// Apps that macOS does not let Perch read. Asking again would freeze Perch's window on
    /// screen for over half a second each time, while macOS turns the request down.
    private var unreadable: Set<pid_t> = []

    func measure() {
        guard notch.width > 0, let app = NSWorkspace.shared.menuBarOwningApplication,
              !unreadable.contains(app.processIdentifier)
        else { return }
        generation += 1
        let current = generation
        let pid = app.processIdentifier
        let proxy = activeConnection().remoteObjectProxyWithErrorHandler { NSLog("Could not measure the menu bar: \($0)") }
        (proxy as? Ruler)?.measure(frontApp: pid) { [weak self] allowed, readable, edges in
            DispatchQueue.main.async {
                // A slow app can answer after the next measurement has started; its answer is
                // still newer than what is shown, so dropping it would leave the wings late.
                guard let self, current > self.applied else { return }
                self.applied = current
                if allowed, !readable { self.unreadable.insert(pid) }
                self.update(allowed: allowed, edges: edges.map { CGFloat($0) }, pid: pid)
            }
        }
    }

    /// Shows the system prompt that leads to the Accessibility settings.
    func requestAccess() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    /// The free space between the notch and the nearest menu left of it.
    static func room(edges: [CGFloat], notch: NSRect) -> CGFloat {
        var room = CGFloat.infinity
        for index in stride(from: 0, to: edges.count - 1, by: 2) {
            let (start, end) = (edges[index], edges[index + 1])
            if (start + end) / 2 < notch.midX { room = min(room, notch.minX - end) }
        }
        return room
    }

    /// Shows the room last measured for `app` until a new measurement arrives, so the notch
    /// moves as soon as the app comes to the front instead of after the measurement.
    func recall(_ app: NSRunningApplication?) {
        guard let app, let remembered = rooms[app.processIdentifier], room != remembered else { return }
        room = remembered
    }

    private func update(allowed: Bool, edges: [CGFloat], pid: pid_t) {
        if isAllowed != allowed { isAllowed = allowed }
        let measured = allowed ? Self.room(edges: edges, notch: notch) : nil
        rooms[pid] = measured
        // An answer for an app that has since left the front only updates the memory.
        guard pid == NSWorkspace.shared.menuBarOwningApplication?.processIdentifier else { return }
        if room != measured { room = measured }
    }

    private func activeConnection() -> NSXPCConnection {
        if let connection { return connection }
        let new = NSXPCConnection(serviceName: rulerServiceName)
        new.remoteObjectInterface = NSXPCInterface(with: Ruler.self)
        new.invalidationHandler = { [weak self] in
            DispatchQueue.main.async { self?.connection = nil }
        }
        new.resume()
        connection = new
        return new
    }
}
