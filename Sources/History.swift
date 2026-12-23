import Darwin
import Foundation

enum Metric: Int, CaseIterable {
    case memory, cpu, gpu

    var title: String {
        switch self {
        case .memory: return localized("Memory")
        case .cpu: return "CPU"
        case .gpu: return "GPU"
        }
    }
}

/// The last hour of samples, one per timer tick (about 720).
struct History {
    struct Point {
        let time: TimeInterval
        let memory: Double
        let pressure: MemoryPressure
        let cpu: Double?
        let gpu: Double?

        func value(_ metric: Metric) -> Double? {
            switch metric {
            case .memory: return memory
            case .cpu: return cpu
            case .gpu: return gpu
            }
        }
    }

    static let span: TimeInterval = 3600

    private(set) var points: [Point] = []

    init() { points.reserveCapacity(800) }

    /// Monotonic and still running during system sleep, so pauses show as gaps.
    static var now: TimeInterval {
        TimeInterval(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW)) / 1_000_000_000
    }

    mutating func append(_ memory: MemorySnapshot, cpu: Double?, gpu: Double?, at time: TimeInterval = now) {
        let expired = points.prefix { $0.time < time - Self.span }.count
        points.removeFirst(expired)
        points.append(Point(
            time: time, memory: memory.fraction, pressure: memory.pressure, cpu: cpu, gpu: gpu))
    }
}
