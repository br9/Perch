import AppKit
import HelperAPI

/// The Accessibility API does not work inside App Sandbox, so this process locks itself
/// down instead: no network, no file writes, no reading user files, no launching programs.
private let profile = """
(version 1)(allow default)(deny network*)(deny file-write*)(deny process-exec*)
(deny file-read-data (subpath "/Users"))
"""

private final class MenuRuler: NSObject, Ruler, NSXPCListenerDelegate {
    private let queue = DispatchQueue(label: "perch.ruler")

    func measure(frontApp pid: Int32, reply: @escaping (Bool, [Double]) -> Void) {
        queue.async {
            guard AXIsProcessTrusted() else { return reply(false, []) }
            // AXIsProcessTrusted can say yes while macOS still refuses every request.
            var probe: CFTypeRef?
            let systemWide = AXUIElementCreateSystemWide()
            guard AXUIElementCopyAttributeValue(systemWide, kAXFocusedApplicationAttribute as CFString, &probe)
                    != .apiDisabled
            else { return reply(false, []) }
            var spans = self.spans(pid: pid, bar: kAXMenuBarAttribute)
            for id in ["com.apple.MenuBarAgent", "com.apple.systemuiserver"] {
                guard let app = NSRunningApplication.runningApplications(withBundleIdentifier: id).first
                else { continue }
                spans += self.spans(pid: app.processIdentifier, bar: "AXExtrasMenuBar")
            }
            reply(true, spans)
        }
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        connection.exportedInterface = NSXPCInterface(with: Ruler.self)
        connection.exportedObject = self
        connection.resume()
        return true
    }

    /// Reads only the frames of menu items, never their names or contents.
    private func spans(pid: pid_t, bar: String) -> [Double] {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 0.25)
        guard let menuBar = value(app, bar), CFGetTypeID(menuBar) == AXUIElementGetTypeID(),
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

lockDown(profile: profile)
private let ruler = MenuRuler()
private let listener = NSXPCListener.service()
listener.delegate = ruler
listener.resume()
