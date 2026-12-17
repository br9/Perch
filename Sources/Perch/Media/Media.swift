import AppKit
import CoreImage
import HelperAPI

/// Whatever macOS reports as playing: Spotify, Apple Music, YouTube in a browser...
@MainActor
final class Media: ObservableObject {
    @Published private(set) var title = ""
    @Published private(set) var artist = ""
    @Published private(set) var isPlaying = false
    @Published private(set) var duration: TimeInterval = 0
    @Published private(set) var artwork: NSImage?
    @Published private(set) var tint = NSColor.systemGreen
    @Published private(set) var appIcon: NSImage?

    private struct Update: Decodable {
        let title, artist, app: String
        let duration, elapsed, timestamp: Double
        let playing, hasArtwork: Bool
        let artwork: Data?
    }

    private var position: TimeInterval = 0
    private var positionDate = Date()
    private var app = ""
    private var connection: NSXPCConnection?

    func start() {
        let connection = NSXPCConnection(serviceName: mediaServiceName)
        connection.remoteObjectInterface = NSXPCInterface(with: MediaService.self)
        connection.exportedInterface = NSXPCInterface(with: MediaClient.self)
        connection.exportedObject = Receiver { [weak self] in self?.apply($0) }
        connection.resume()
        self.connection = connection
        let restart = { [weak self] in
            DispatchQueue.main.async { self?.restart(after: connection) }
        }
        let proxy = connection.remoteObjectProxyWithErrorHandler {
            NSLog("Media watcher stopped: \($0)")
            restart()
        }
        (proxy as? MediaService)?.watch(stopped: restart)
    }

    func playPause() { send("toggle") }
    func next() { send("next") }
    func previous() { send("previous") }

    func seek(to seconds: TimeInterval) {
        objectWillChange.send()
        position = seconds
        positionDate = Date()
        send("seek \(Int(seconds))")
    }

    func elapsed(at date: Date) -> TimeInterval {
        let elapsed = isPlaying ? position + date.timeIntervalSince(positionDate) : position
        return min(max(elapsed, 0), duration)
    }

    /// The duration can briefly be 0 while the track changes.
    func progress(at date: Date) -> Double {
        duration > 0 ? elapsed(at: date) / duration : 0
    }

    private func send(_ command: String) {
        (connection?.remoteObjectProxy as? MediaService)?.send(command: command)
    }

    private func restart(after stopped: NSXPCConnection) {
        guard connection === stopped else { return }
        connection = nil
        stopped.invalidate()
        isPlaying = false
        DispatchQueue.main.asyncAfter(deadline: .now() + 5) { [weak self] in self?.start() }
    }

    private func apply(_ json: Data) {
        let decoder = JSONDecoder()
        decoder.dataDecodingStrategy = .base64
        let update: Update
        do { update = try decoder.decode(Update.self, from: json) } catch {
            NSLog("Could not decode media update: \(error)")
            return
        }
        position = update.elapsed
        positionDate = Date(timeIntervalSince1970: update.timestamp)
        title = update.title
        artist = update.artist
        duration = update.duration
        isPlaying = update.playing
        if app != update.app {
            app = update.app
            appIcon = NSWorkspace.shared.urlForApplication(withBundleIdentifier: app)
                .map { NSWorkspace.shared.icon(forFile: $0.path) }
        }
        if let data = update.artwork {
            artwork = NSImage(data: data)
            tint = Self.averageColor(of: data) ?? .systemGreen
        } else if !update.hasArtwork {
            artwork = nil
            tint = .systemGreen
        }
    }

    /// Average color, brightened so it stays readable on black.
    private static func averageColor(of data: Data) -> NSColor? {
        guard let input = CIImage(data: data),
              let output = CIFilter(name: "CIAreaAverage", parameters: [
                  kCIInputImageKey: input, kCIInputExtentKey: CIVector(cgRect: input.extent),
              ])?.outputImage
        else { return nil }
        var pixel = [UInt8](repeating: 0, count: 4)
        CIContext().render(output, toBitmap: &pixel, rowBytes: 4,
                           bounds: CGRect(x: 0, y: 0, width: 1, height: 1),
                           format: .RGBA8, colorSpace: CGColorSpace(name: CGColorSpace.sRGB))
        let color = NSColor(srgbRed: CGFloat(pixel[0]) / 255, green: CGFloat(pixel[1]) / 255,
                            blue: CGFloat(pixel[2]) / 255, alpha: 1)
        let saturation = color.saturationComponent
        return NSColor(hue: color.hueComponent,
                       saturation: saturation < 0.08 ? saturation : min(saturation * 1.4, 0.75),
                       brightness: max(color.brightnessComponent, 0.85), alpha: 1)
    }
}

private final class Receiver: NSObject, MediaClient {
    private let handler: @MainActor (Data) -> Void

    init(handler: @escaping @MainActor (Data) -> Void) { self.handler = handler }

    func mediaChanged(_ json: Data) {
        DispatchQueue.main.async { self.handler(json) }
    }
}
