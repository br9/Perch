import Foundation

public let rulerServiceName = "local.perch.ruler"
public let mediaServiceName = "local.perch.media"

/// Measures the menu bar. Replies whether access is granted, whether the app lets its menus be
/// read, and x positions as [start, end, ...].
@objc public protocol Ruler {
    func measure(frontApp pid: Int32, reply: @escaping (Bool, Bool, [Double]) -> Void)
}

/// Watches the media playing on this Mac.
@objc public protocol MediaService {
    /// Calls `MediaClient.mediaChanged` on every change. `stopped` runs only when watching ends.
    func watch(stopped: @escaping () -> Void)
    func send(command: String)
}

@objc public protocol MediaClient {
    func mediaChanged(_ json: Data)
}
