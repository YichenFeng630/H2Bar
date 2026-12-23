import AppKit
import Darwin

struct ProcessUsage {
    let name: String
    let footprint: UInt64
}

enum ProcessSampler {
    /// Largest processes by footprint. Without admin rights, processes of the
    /// system and of other users cannot be read and are left out.
    static func top(_ limit: Int) -> [ProcessUsage] {
        let capacity = Int(proc_listallpids(nil, 0)) + 64
        var pids = [pid_t](repeating: 0, count: capacity)
        let found = Int(proc_listallpids(&pids, Int32(capacity * MemoryLayout<pid_t>.stride)))
        guard found > 0 else { return [] }

        return pids.prefix(found)
            .compactMap { pid in footprint(of: pid).map { (pid, $0) } }
            .sorted { $0.1 > $1.1 }
            .prefix(limit)
            .map { ProcessUsage(name: name(of: $0.0), footprint: $0.1) }
    }

    private static func footprint(of pid: pid_t) -> UInt64? {
        var info = rusage_info_v4()
        let result = withUnsafeMutablePointer(to: &info) { pointer in
            pointer.withMemoryRebound(to: rusage_info_t?.self, capacity: 1) {
                proc_pid_rusage(pid, RUSAGE_INFO_V4, $0)
            }
        }
        return result == 0 ? info.ri_phys_footprint : nil
    }

    private static func name(of pid: pid_t) -> String {
        if let name = NSRunningApplication(processIdentifier: pid)?.localizedName, !name.isEmpty {
            return name
        }
        var buffer = [CChar](repeating: 0, count: 256)
        return proc_name(pid, &buffer, UInt32(buffer.count)) > 0
            ? String(cString: buffer) : "PID \(pid)"
    }
}
