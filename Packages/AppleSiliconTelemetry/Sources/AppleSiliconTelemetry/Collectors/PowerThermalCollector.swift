import Foundation
import IOKit.ps

/// Sandbox-safe battery and Apple Silicon thermal pressure collector.
final class PowerThermalCollector: @unchecked Sendable {
    func sample() -> PowerThermalTelemetry {
        let thermal = mapThermalState(ProcessInfo.processInfo.thermalState)

        guard let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef],
              !sources.isEmpty else {
            return PowerThermalTelemetry(
                hasBattery: false,
                batteryPercent: nil,
                isCharging: false,
                isPluggedIn: true,
                timeRemainingMinutes: nil,
                thermalState: thermal
            )
        }

        for source in sources {
            guard let desc = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any] else {
                continue
            }
            let type = desc[kIOPSTypeKey as String] as? String
            guard type == kIOPSInternalBatteryType as String else { continue }

            let currentCapacity = desc[kIOPSCurrentCapacityKey as String] as? Int ?? 0
            let maxCapacity = desc[kIOPSMaxCapacityKey as String] as? Int ?? 100
            let percent = maxCapacity > 0 ? min(100, max(0, Int((Double(currentCapacity) / Double(maxCapacity)) * 100.0))) : currentCapacity

            let isCharging = desc[kIOPSIsChargingKey as String] as? Bool ?? false
            let powerSourceState = desc[kIOPSPowerSourceStateKey as String] as? String
            let isPluggedIn = powerSourceState == kIOPSACPowerValue as String

            let timeRemaining: Int?
            if isCharging {
                let t = desc[kIOPSTimeToFullChargeKey as String] as? Int ?? -1
                timeRemaining = t > 0 ? t : nil
            } else {
                let t = desc[kIOPSTimeToEmptyKey as String] as? Int ?? -1
                timeRemaining = t > 0 ? t : nil
            }

            return PowerThermalTelemetry(
                hasBattery: true,
                batteryPercent: percent,
                isCharging: isCharging,
                isPluggedIn: isPluggedIn,
                timeRemainingMinutes: timeRemaining,
                thermalState: thermal
            )
        }

        return PowerThermalTelemetry(
            hasBattery: false,
            batteryPercent: nil,
            isCharging: false,
            isPluggedIn: true,
            timeRemainingMinutes: nil,
            thermalState: thermal
        )
    }

    private func mapThermalState(_ state: ProcessInfo.ThermalState) -> ThermalStatus {
        switch state {
        case .nominal: return .nominal
        case .fair: return .fair
        case .serious: return .serious
        case .critical: return .critical
        @unknown default: return .nominal
        }
    }
}
