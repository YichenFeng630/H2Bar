import Darwin

enum MemoryPressure: Int32 {
    case normal = 1, warning = 2, critical = 4

    var label: String {
        switch self {
        case .normal: return localized("Normal")
        case .warning: return localized("Elevated")
        case .critical: return localized("Critical")
        }
    }
}

struct MemorySnapshot {
    let total: UInt64
    let app: UInt64
    let wired: UInt64
    let compressed: UInt64
    let swapUsed: UInt64
    let pressure: MemoryPressure

    /// Same definition as "Memory Used" in Activity Monitor; excludes cached files.
    var used: UInt64 { app + wired + compressed }
    var fraction: Double { Double(used) / Double(total) }
    var percent: Int { Int((fraction * 100).rounded()) }
}

final class MemorySampler {
    // Every mach_host_self() call adds a port reference, so call it only once.
    private let host = mach_host_self()
    private let pageSize = UInt64(vm_kernel_page_size)
    private let total: UInt64 = sysctlValue("hw.memsize", initial: 0) ?? 0

    func sample() -> MemorySnapshot? {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS, total > 0 else { return nil }

        // The two counters are not read atomically; guard against underflow.
        let anonymous = UInt64(stats.internal_page_count)
        let purgeable = min(UInt64(stats.purgeable_count), anonymous)
        let swap = sysctlValue("vm.swapusage", initial: xsw_usage())
        let level: Int32? = sysctlValue("kern.memorystatus_vm_pressure_level", initial: 0)

        return MemorySnapshot(
            total: total,
            app: (anonymous - purgeable) * pageSize,
            wired: UInt64(stats.wire_count) * pageSize,
            compressed: UInt64(stats.compressor_page_count) * pageSize,
            swapUsed: swap?.xsu_used ?? 0,
            pressure: level.flatMap(MemoryPressure.init(rawValue:)) ?? .normal)
    }
}

private func sysctlValue<T: BitwiseCopyable>(_ name: String, initial: T) -> T? {
    var value = initial
    var size = MemoryLayout<T>.size
    return sysctlbyname(name, &value, &size, nil, 0) == 0 ? value : nil
}
