import Foundation
import IOKit.ps

/// Samples only while the System tab is visible.
@MainActor
final class SystemStats: ObservableObject {
    @Published private(set) var cpu = 0.0
    @Published private(set) var memory = 0.0
    @Published private(set) var disk = 0.0
    @Published private(set) var battery: Double?

    private var timer: Timer?
    private var previousTicks: (busy: Double, total: Double)?

    func start() {
        guard timer == nil else { return }
        sample()
        let timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.sample() }
        }
        timer.tolerance = 0.5
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        previousTicks = nil
    }

    private func sample() {
        if let ticks = cpuTicks() {
            if let previousTicks, ticks.total > previousTicks.total {
                cpu = (ticks.busy - previousTicks.busy) / (ticks.total - previousTicks.total)
            }
            previousTicks = ticks
        }
        memory = usedMemory() ?? memory
        let keys: Set<URLResourceKey> = [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]
        if let values = try? URL(fileURLWithPath: "/").resourceValues(forKeys: keys),
           let total = values.volumeTotalCapacity, total > 0,
           let free = values.volumeAvailableCapacityForImportantUsage {
            disk = 1 - Double(free) / Double(total)
        }
        battery = batteryLevel()
    }

    private func cpuTicks() -> (busy: Double, total: Double)? {
        var info = host_cpu_load_info()
        guard hostStatistics(HOST_CPU_LOAD_INFO, &info) else { return nil }
        let idle = Double(info.cpu_ticks.2)
        let busy = Double(info.cpu_ticks.0) + Double(info.cpu_ticks.1) + Double(info.cpu_ticks.3)
        return (busy, busy + idle)
    }

    private func usedMemory() -> Double? {
        var info = vm_statistics64()
        guard hostStatistics(HOST_VM_INFO64, &info) else { return nil }
        let pages = Double(info.internal_page_count) - Double(info.purgeable_count)
            + Double(info.wire_count) + Double(info.compressor_page_count)
        return pages * Double(vm_kernel_page_size) / Double(ProcessInfo.processInfo.physicalMemory)
    }

    private func hostStatistics<T>(_ flavor: Int32, _ info: inout T) -> Bool {
        var count = mach_msg_type_number_t(MemoryLayout<T>.size / MemoryLayout<integer_t>.size)
        let capacity = Int(count)
        return withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: capacity) {
                host_statistics64(mach_host_self(), flavor, $0, &count)
            }
        } == KERN_SUCCESS
    }

    private func batteryLevel() -> Double? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef],
              let source = sources.first,
              let details = IOPSGetPowerSourceDescription(info, source)?.takeUnretainedValue() as? [String: Any],
              let current = details[kIOPSCurrentCapacityKey] as? Double,
              let maximum = details[kIOPSMaxCapacityKey] as? Double, maximum > 0
        else { return nil }
        return current / maximum
    }
}
