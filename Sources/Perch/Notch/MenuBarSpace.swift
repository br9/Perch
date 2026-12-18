import AppKit
import HelperAPI

/// Measures the free space on both sides of the notch. Called on demand, never polls.
@MainActor
final class MenuBarSpace: ObservableObject {
    struct Room: Equatable {
        var left: CGFloat
        var right: CGFloat
    }

    /// `nil` without Accessibility permission.
    @Published private(set) var room: Room?
    @Published private(set) var isAllowed = false

    var notch = NSRect.zero
    private var connection: NSXPCConnection?
    private var generation = 0

    func measure() {
        guard notch.width > 0, let app = NSWorkspace.shared.menuBarOwningApplication else { return }
        generation += 1
        let current = generation
        let proxy = activeConnection().remoteObjectProxyWithErrorHandler { NSLog("Could not measure the menu bar: \($0)") }
        (proxy as? Ruler)?.measure(frontApp: app.processIdentifier) { [weak self] allowed, edges in
            DispatchQueue.main.async {
                guard let self, current == self.generation else { return }
                self.update(allowed: allowed, edges: edges.map { CGFloat($0) })
            }
        }
    }

    /// Shows the system prompt that leads to the Accessibility settings.
    func requestAccess() {
        let options = [kAXTrustedCheckOptionPrompt.takeUnretainedValue() as String: true] as CFDictionary
        AXIsProcessTrustedWithOptions(options)
    }

    private func update(allowed: Bool, edges: [CGFloat]) {
        if isAllowed != allowed { isAllowed = allowed }
        var measured: Room?
        if allowed {
            var room = Room(left: .infinity, right: .infinity)
            for index in stride(from: 0, to: edges.count - 1, by: 2) {
                let (start, end) = (edges[index], edges[index + 1])
                if (start + end) / 2 < notch.midX {
                    room.left = min(room.left, notch.minX - end)
                } else {
                    room.right = min(room.right, start - notch.maxX)
                }
            }
            measured = room
        }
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
