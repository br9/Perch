import AppKit

/// Keeps file locations only, never copies; the shelf empties when Perch quits.
@MainActor
final class Shelf: ObservableObject {
    @Published private(set) var files: [URL] = []

    func add(_ urls: [URL]) {
        files += urls.filter { !files.contains($0) }
    }

    func remove(_ url: URL) { files.removeAll { $0 == url } }
    func clear() { files = [] }

    func airDrop() {
        let existing = files.filter { FileManager.default.fileExists(atPath: $0.path) }
        NSSharingService(named: .sendViaAirDrop)?.perform(withItems: existing)
    }
}
