import AppKit
import HelperAPI

/// Runs without a sandbox: since macOS 27 the Accessibility API refuses every request from a
/// sandboxed process, including one that applied its own profile.
private final class MenuRuler: NSObject, Ruler, NSXPCListenerDelegate {
    private let queue = DispatchQueue(label: "perch.ruler")

    func measure(frontApp pid: Int32, reply: @escaping (Bool, Bool, [Double]) -> Void) {
        queue.async {
            guard AXIsProcessTrusted() else { return reply(false, false, []) }
            let app = AXUIElementCreateApplication(pid)
            AXUIElementSetMessagingTimeout(app, 0.25)
            var menuBar: CFTypeRef?
            let error = AXUIElementCopyAttributeValue(app, kAXMenuBarAttribute as CFString, &menuBar)
            // macOS protects some apps, such as Finder and Terminal, from being read.
            guard error != .apiDisabled else { return reply(true, false, []) }
            reply(true, true, self.spans(menuBar))
        }
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        connection.exportedInterface = NSXPCInterface(with: Ruler.self)
        connection.exportedObject = self
        connection.resume()
        return true
    }

    /// Reads only the frames of menu items, never their names or contents.
    private func spans(_ menuBar: CFTypeRef?) -> [Double] {
        guard let menuBar, CFGetTypeID(menuBar) == AXUIElementGetTypeID(),
              let items = value(menuBar as! AXUIElement, kAXChildrenAttribute) as? [AXUIElement]
        else { return [] }
        return items.flatMap { item -> [Double] in
            AXUIElementSetMessagingTimeout(item, 0.25)
            var frame = CGRect.zero
            guard let raw = value(item, "AXFrame"), CFGetTypeID(raw) == AXValueGetTypeID(),
                  AXValueGetValue(raw as! AXValue, .cgRect, &frame), frame.width > 0
            else { return [] }
            return [frame.minX, frame.maxX]
        }
    }

    private func value(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        AXUIElementCopyAttributeValue(element, name as CFString, &value)
        return value
    }
}

private let ruler = MenuRuler()
private let listener = NSXPCListener.service()
listener.delegate = ruler
listener.resume()
