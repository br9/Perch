import Foundation
import HelperAPI

/// Inherited by the perl process it launches: no network, no file writes, no reading
/// user files, and no launching anything but perl.
private let profile = """
(version 1)(allow default)(deny network*)
(deny file-write*)(allow file-write* (literal "/dev/null"))
(deny process-exec*)(allow process-exec (literal "/usr/bin/perl"))
(deny file-read-data (subpath "/Users"))
"""

private let script = """
use DynaLoader;
my $lib = DynaLoader::dl_load_file($ARGV[0], 0) or die DynaLoader::dl_error();
my $symbol = DynaLoader::dl_find_symbol($lib, "perch_media") or die "perch_media not found";
DynaLoader::dl_install_xsub("main::perch_media", $symbol);
perch_media();
"""

private final class MediaWatcher: NSObject, MediaService, NSXPCListenerDelegate {
    private var process: Process?
    private var input: FileHandle?
    private var buffer = Data()

    func watch(stopped: @escaping () -> Void) {
        guard let client = NSXPCConnection.current()?.remoteObjectProxy as? MediaClient,
              let library = Bundle.main.url(forResource: "libPerchMedia", withExtension: "dylib")
        else { return stopped() }
        let process = Process()
        let (output, input) = (Pipe(), Pipe())
        process.executableURL = URL(fileURLWithPath: "/usr/bin/perl")
        process.arguments = ["-e", script, library.path]
        process.currentDirectoryURL = URL(fileURLWithPath: "/")
        process.standardOutput = output
        process.standardInput = input
        output.fileHandleForReading.readabilityHandler = { [weak self] handle in
            let data = handle.availableData
            if data.isEmpty { handle.readabilityHandler = nil } else { self?.forward(data, to: client) }
        }
        process.terminationHandler = { _ in stopped() }
        do {
            try process.run()
            self.process = process
            self.input = input.fileHandleForWriting
        } catch {
            NSLog("Could not start the media watcher: \(error)")
            stopped()
        }
    }

    func send(command: String) {
        try? input?.write(contentsOf: Data((command + "\n").utf8))
    }

    func listener(_ listener: NSXPCListener, shouldAcceptNewConnection connection: NSXPCConnection) -> Bool {
        connection.exportedInterface = NSXPCInterface(with: MediaService.self)
        connection.exportedObject = self
        connection.remoteObjectInterface = NSXPCInterface(with: MediaClient.self)
        connection.invalidationHandler = { exit(0) }
        connection.resume()
        return true
    }

    private func forward(_ data: Data, to client: MediaClient) {
        buffer.append(data)
        while let end = buffer.firstIndex(of: UInt8(ascii: "\n")) {
            client.mediaChanged(Data(buffer[buffer.startIndex..<end]))
            buffer = Data(buffer[buffer.index(after: end)...])
        }
    }
}

lockDown(profile: profile)
signal(SIGPIPE, SIG_IGN)
private let watcher = MediaWatcher()
private let listener = NSXPCListener.service()
listener.delegate = watcher
listener.resume()
