import Foundation
import IOKit

/// Sandbox-safe Disk I/O and volume capacity collector via IOKit `IOBlockStorageDriver` & `URLResourceValues`.
final class DiskCollector: @unchecked Sendable {
    private struct CounterSample {
        let timestamp: Date
        let readBytes: UInt64
        let writeBytes: UInt64
        let readOps: UInt64
        let writeOps: UInt64
    }

    private var previousSample: CounterSample?
    private var cachedVolumes: [VolumeSpaceInfo] = []
    private var lastVolumeRefresh: Date = .distantPast

    func sample(now: Date = Date()) -> DiskTelemetry {
        let current = readIOKitCounters(now: now)
        defer { previousSample = current }

        if now.timeIntervalSince(lastVolumeRefresh) >= 10.0 || cachedVolumes.isEmpty {
            cachedVolumes = readMountedVolumes()
            lastVolumeRefresh = now
        }

        guard let current, let prev = previousSample else {
            return DiskTelemetry(
                readBytesPerSec: 0,
                writeBytesPerSec: 0,
                readOpsPerSec: 0,
                writeOpsPerSec: 0,
                volumes: cachedVolumes
            )
        }

        let dt = max(0.05, now.timeIntervalSince(prev.timestamp))
        let dReadBytes = current.readBytes >= prev.readBytes ? Double(current.readBytes - prev.readBytes) : 0
        let dWriteBytes = current.writeBytes >= prev.writeBytes ? Double(current.writeBytes - prev.writeBytes) : 0
        let dReadOps = current.readOps >= prev.readOps ? Double(current.readOps - prev.readOps) : 0
        let dWriteOps = current.writeOps >= prev.writeOps ? Double(current.writeOps - prev.writeOps) : 0

        return DiskTelemetry(
            readBytesPerSec: dReadBytes / dt,
            writeBytesPerSec: dWriteBytes / dt,
            readOpsPerSec: dReadOps / dt,
            writeOpsPerSec: dWriteOps / dt,
            volumes: cachedVolumes
        )
    }

    /// Returns `nil` when IOKit is unavailable, so that a failed read is not mistaken for counters reset to zero.
    private func readIOKitCounters(now: Date) -> CounterSample? {
        guard let matching = IOServiceMatching("IOBlockStorageDriver") else {
            return nil
        }

        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return nil
        }
        defer { IOObjectRelease(iterator) }

        var totalReadBytes: UInt64 = 0
        var totalWriteBytes: UInt64 = 0
        var totalReadOps: UInt64 = 0
        var totalWriteOps: UInt64 = 0

        var service = IOIteratorNext(iterator)
        while service != 0 {
            defer {
                IOObjectRelease(service)
                service = IOIteratorNext(iterator)
            }
            guard let prop = IORegistryEntryCreateCFProperty(
                service,
                "Statistics" as CFString,
                kCFAllocatorDefault,
                0
            )?.takeRetainedValue() as? [String: Any] else {
                continue
            }

            if let v = (prop["Bytes (Read)"] as? NSNumber)?.uint64Value { totalReadBytes &+= v }
            if let v = (prop["Bytes (Write)"] as? NSNumber)?.uint64Value { totalWriteBytes &+= v }
            if let v = (prop["Operations (Read)"] as? NSNumber)?.uint64Value { totalReadOps &+= v }
            if let v = (prop["Operations (Write)"] as? NSNumber)?.uint64Value { totalWriteOps &+= v }
        }

        return CounterSample(
            timestamp: now,
            readBytes: totalReadBytes,
            writeBytes: totalWriteBytes,
            readOps: totalReadOps,
            writeOps: totalWriteOps
        )
    }

    private func readMountedVolumes() -> [VolumeSpaceInfo] {
        let keys: [URLResourceKey] = [
            .volumeNameKey,
            .volumeTotalCapacityKey,
            .volumeAvailableCapacityForImportantUsageKey,
            .volumeAvailableCapacityKey,
            .volumeIsInternalKey,
            .volumeIsBrowsableKey
        ]
        guard let urls = FileManager.default.mountedVolumeURLs(
            includingResourceValuesForKeys: keys,
            options: [.skipHiddenVolumes]
        ) else {
            return []
        }

        var result: [VolumeSpaceInfo] = []
        for url in urls {
            guard let values = try? url.resourceValues(forKeys: Set(keys)),
                  let total = values.volumeTotalCapacity,
                  total > 0 else {
                continue
            }
            let available: UInt64
            // Volumes that don't support this key (such as exFAT or network shares) report 0 rather than nil.
            if let important = values.volumeAvailableCapacityForImportantUsage, important > 0 {
                available = UInt64(important)
            } else if let standard = values.volumeAvailableCapacity, standard >= 0 {
                available = UInt64(standard)
            } else {
                available = 0
            }
            let name = values.volumeName ?? url.lastPathComponent
            result.append(
                VolumeSpaceInfo(
                    id: url.path,
                    name: name.isEmpty ? "Macintosh HD" : name,
                    mountPath: url.path,
                    totalBytes: UInt64(total),
                    availableBytes: available
                )
            )
        }
        return result
    }
}
