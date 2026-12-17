import Foundation

@_silgen_name("sandbox_init")
private func sandbox_init(
    _ profile: UnsafePointer<CChar>, _ flags: UInt64,
    _ error: UnsafeMutablePointer<UnsafeMutablePointer<CChar>?>?) -> Int32

/// Applies a sandbox profile to this process and everything it launches, or stops the process.
public func lockDown(profile: String) {
    guard sandbox_init(profile, 0, nil) == 0 else { fatalError("Could not apply the sandbox profile") }
}
