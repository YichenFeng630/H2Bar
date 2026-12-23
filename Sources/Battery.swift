import Foundation
import IOKit.ps

struct Battery {
    enum State: Equatable {
        /// Minutes are nil while the system is still estimating.
        case discharging(minutesLeft: Int?)
        case charging(minutesToFull: Int?)
        case full
        /// On power without charging, for example held at a charge limit.
        case notCharging
    }

    let percent: Int
    let state: State

    /// nil on Macs without a battery.
    static func current() -> Battery? {
        guard let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef]
        else { return nil }
        return sources.lazy
            .compactMap { IOPSGetPowerSourceDescription(info, $0)?.takeUnretainedValue() as? [String: Any] }
            .compactMap(Battery.init(description:))
            .first
    }

    init?(description: [String: Any]) {
        guard description[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
              description[kIOPSIsPresentKey] as? Bool != false,
              let charge = description[kIOPSCurrentCapacityKey] as? Int,
              let capacity = description[kIOPSMaxCapacityKey] as? Int, capacity > 0 else { return nil }
        percent = Int((Double(charge) / Double(capacity) * 100).rounded())

        // Negative or zero means that there is no estimate yet.
        func minutes(_ key: String) -> Int? {
            (description[key] as? Int).flatMap { $0 > 0 ? $0 : nil }
        }
        if description[kIOPSPowerSourceStateKey] as? String != kIOPSACPowerValue {
            state = .discharging(minutesLeft: minutes(kIOPSTimeToEmptyKey))
        } else if description[kIOPSIsChargedKey] as? Bool == true {
            state = .full
        } else if description[kIOPSIsChargingKey] as? Bool == true {
            state = .charging(minutesToFull: minutes(kIOPSTimeToFullChargeKey))
        } else {
            state = .notCharging
        }
    }

    var symbolName: String {
        if case .charging = state { return "battery.100percent.bolt" }
        return "battery.\(Int((Double(percent) / 25).rounded()) * 25)percent"
    }

    var text: String { "\(percent)% · \(detail)" }

    private var detail: String {
        switch state {
        case .discharging(let minutes?): return String(format: localized("%@ left"), Self.duration(minutes))
        case .charging(let minutes?): return String(format: localized("full in %@"), Self.duration(minutes))
        case .discharging(nil): return localized("estimating time")
        case .charging(nil): return localized("charging")
        case .full: return localized("full")
        case .notCharging: return localized("plugged in, not charging")
        }
    }

    private static func duration(_ minutes: Int) -> String {
        minutes < 60
            ? String(format: localized("%d min"), minutes)
            : String(format: localized("%d h %d min"), minutes / 60, minutes % 60)
    }
}
