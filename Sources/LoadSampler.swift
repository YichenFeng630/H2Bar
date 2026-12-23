import Darwin
import Foundation
import IOKit

/// CPU and GPU utilization as fractions of 1.
final class LoadSampler {
    private let host = mach_host_self()
    private let gpuService = IOServiceGetMatchingService(
        kIOMainPortDefault, IOServiceMatching("IOAccelerator"))
    private var lastTicks: (busy: UInt32, idle: UInt32)?

    /// Average over all cores since the previous call; nil on the first call.
    func cpu() -> Double? {
        var info = host_cpu_load_info()
        var count = mach_msg_type_number_t(
            MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(host, HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }

        // The counters wrap around, hence the overflow operators.
        let (user, system, idle, nice) = info.cpu_ticks
        let ticks = (busy: user &+ system &+ nice, idle: idle)
        defer { lastTicks = ticks }
        guard let lastTicks else { return nil }
        let busy = Double(ticks.busy &- lastTicks.busy)
        let total = busy + Double(ticks.idle &- lastTicks.idle)
        return total > 0 ? busy / total : nil
    }

    /// Momentary value reported by the graphics driver. The key is undocumented, so it may be missing.
    func gpu() -> Double? {
        guard gpuService != 0,
              let statistics = IORegistryEntryCreateCFProperty(
                gpuService, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue() as? [String: Any],
              let percent = statistics["Device Utilization %"] as? Double else { return nil }
        return min(max(percent / 100, 0), 1)
    }

    /// Call after a pause, so that the next CPU value does not average over it.
    func reset() { lastTicks = nil }
}
