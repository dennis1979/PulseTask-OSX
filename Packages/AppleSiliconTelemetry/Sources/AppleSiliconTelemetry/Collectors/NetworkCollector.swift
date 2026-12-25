import Darwin
import Foundation

/// Sandbox-safe network throughput collector using BSD `getifaddrs()`.
final class NetworkCollector: @unchecked Sendable {
    private struct InterfaceCounters {
        let timestamp: Date
        let inBytes: UInt32
        let outBytes: UInt32
    }

    private var previousByInterface: [String: InterfaceCounters] = [:]

    func sample(now: Date = Date()) -> NetworkTelemetry {
        var ifaddrPtr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddrPtr) == 0, let firstAddr = ifaddrPtr else {
            return .empty
        }
        defer { freeifaddrs(ifaddrPtr) }

        var rawCounters: [String: (inBytes: UInt32, outBytes: UInt32, isUp: Bool)] = [:]
        var ipv4Map: [String: String] = [:]

        var cursor: UnsafeMutablePointer<ifaddrs>? = firstAddr
        while let current = cursor {
            defer { cursor = current.pointee.ifa_next }
            let name = String(cString: current.pointee.ifa_name)
            guard shouldIncludeInterface(name) else { continue }

            let flags = Int32(current.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0 && (flags & IFF_RUNNING) != 0

            guard let addr = current.pointee.ifa_addr else { continue }
            let family = Int32(addr.pointee.sa_family)

            if family == AF_LINK, let dataPtr = current.pointee.ifa_data {
                let ifData = dataPtr.assumingMemoryBound(to: if_data.self).pointee
                rawCounters[name] = (ifData.ifi_ibytes, ifData.ifi_obytes, isUp)
            } else if family == AF_INET {
                var hostBuffer = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                let res = getnameinfo(
                    addr,
                    socklen_t(addr.pointee.sa_len),
                    &hostBuffer,
                    socklen_t(hostBuffer.count),
                    nil,
                    0,
                    NI_NUMERICHOST
                )
                if res == 0 {
                    let bytes = hostBuffer.prefix { $0 != 0 }.map { UInt8(bitPattern: $0) }
                    ipv4Map[name] = String(decoding: bytes, as: UTF8.self)
                }
            }
        }

        var totalDown: Double = 0
        var totalUp: Double = 0
        var interfaces: [NetworkInterfaceTelemetry] = []
        var updatedCounters: [String: InterfaceCounters] = [:]

        for (name, stats) in rawCounters {
            let currentCounter = InterfaceCounters(
                timestamp: now,
                inBytes: stats.inBytes,
                outBytes: stats.outBytes
            )
            updatedCounters[name] = currentCounter

            var downRate: Double = 0
            var upRate: Double = 0
            if let prev = previousByInterface[name] {
                let dt = max(0.05, now.timeIntervalSince(prev.timestamp))
                downRate = Double(Self.counterDelta(from: prev.inBytes, to: stats.inBytes)) / dt
                upRate = Double(Self.counterDelta(from: prev.outBytes, to: stats.outBytes)) / dt
            }

            // Avoid double-counting VPN tunnel traffic vs physical interface if utun is also active.
            if !name.hasPrefix("utun") {
                totalDown += downRate
                totalUp += upRate
            }

            interfaces.append(
                NetworkInterfaceTelemetry(
                    interfaceName: name,
                    displayName: friendlyName(for: name),
                    downloadBytesPerSec: downRate,
                    uploadBytesPerSec: upRate,
                    ipAddress: ipv4Map[name],
                    isUp: stats.isUp
                )
            )
        }

        previousByInterface = updatedCounters

        interfaces.sort { lhs, rhs in
            if lhs.interfaceName == "en0" { return true }
            if rhs.interfaceName == "en0" { return false }
            if lhs.isUp != rhs.isUp { return lhs.isUp }
            return (lhs.downloadBytesPerSec + lhs.uploadBytesPerSec) > (rhs.downloadBytesPerSec + rhs.uploadBytesPerSec)
        }

        return NetworkTelemetry(
            totalDownloadBytesPerSec: totalDown,
            totalUploadBytesPerSec: totalUp,
            interfaces: interfaces
        )
    }

    /// `getifaddrs()` exposes 32-bit byte counters that wrap every 4 GB.
    /// A decrease that would need more than 2 GB of traffic is treated as an interface reset instead of a wrap.
    static func counterDelta(from previous: UInt32, to current: UInt32) -> UInt32 {
        let delta = current &- previous
        if current < previous && delta > UInt32.max / 2 { return 0 }
        return delta
    }

    private func shouldIncludeInterface(_ name: String) -> Bool {
        if name.hasPrefix("en") || name.hasPrefix("pdp_ip") || name.hasPrefix("utun") {
            return true
        }
        return false
    }

    private func friendlyName(for interfaceName: String) -> String {
        switch interfaceName {
        case "en0":
            return "Wi-Fi / Primary (en0)"
        case let s where s.hasPrefix("en"):
            return "Ethernet / USB (\(s))"
        case let s where s.hasPrefix("utun"):
            return "VPN Tunnel (\(s))"
        default:
            return interfaceName
        }
    }
}
