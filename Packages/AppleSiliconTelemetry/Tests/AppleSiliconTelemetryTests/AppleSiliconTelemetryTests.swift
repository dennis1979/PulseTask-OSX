import Foundation
import Testing
@testable import AppleSiliconTelemetry

@Suite("AppleSiliconTelemetry Tests")
struct AppleSiliconTelemetryTests {
    @Test("RingBuffer maintains fixed capacity and chronological order")
    func ringBufferOrder() {
        var buffer = RingBuffer<Int>(capacity: 3)
        #expect(buffer.elements.isEmpty)
        buffer.append(1)
        buffer.append(2)
        buffer.append(3)
        #expect(buffer.elements == [1, 2, 3])
        buffer.append(4)
        #expect(buffer.count == 3)
        #expect(buffer.elements == [2, 3, 4])
        #expect(buffer.latest == 4)
        buffer.clear()
        #expect(buffer.count == 0)
        #expect(buffer.elements.isEmpty)
    }

    @Test("HardwareProfile detects Apple Silicon chip and P/E core clusters")
    func hardwareProfile() {
        let profile = HardwareProfileCollector.collect()
        #expect(!profile.chipName.isEmpty)
        #expect(profile.totalCoreCount > 0)
        #expect(profile.totalMemoryBytes > 0)
        #expect(profile.performanceCoreCount > 0)
        #expect(!profile.gpuName.isEmpty)
    }

    @Test("Core clusters are split by performance level, not by level name")
    func clusterSplit() {
        #expect(HardwareProfileCollector.splitClusters(levelCoreCounts: [12, 4]) == (12, 4))
        #expect(HardwareProfileCollector.splitClusters(levelCoreCounts: [6, 12]) == (6, 12))
        #expect(HardwareProfileCollector.splitClusters(levelCoreCounts: [8]) == (0, 0))
        #expect(HardwareProfileCollector.splitClusters(levelCoreCounts: []) == (0, 0))
    }

    @Test("Network counters survive the 32-bit wrap and ignore interface resets")
    func networkCounterDelta() {
        #expect(NetworkCollector.counterDelta(from: 1_000, to: 5_000) == 4_000)
        #expect(NetworkCollector.counterDelta(from: UInt32.max - 99, to: 900) == 1_000)
        #expect(NetworkCollector.counterDelta(from: 50_000_000, to: 0) == 0)
    }

    @Test("SystemTelemetryEngine collects two snapshots with valid CPU and Memory deltas")
    func systemTelemetrySampling() async throws {
        let engine = SystemTelemetryEngine()
        let first = await engine.sample(runningApps: [])
        try await Task.sleep(for: .milliseconds(250))
        let second = await engine.sample(runningApps: [])

        #expect(second.cpu.perCore.count == engine.hardwareProfile.totalCoreCount)
        #expect(second.cpu.totalPercent >= 0 && second.cpu.totalPercent <= 100)
        #expect(second.cpu.performanceClusterPercent >= 0 && second.cpu.performanceClusterPercent <= 100)
        #expect(second.cpu.efficiencyClusterPercent >= 0 && second.cpu.efficiencyClusterPercent <= 100)
        #expect(second.cpu.uptimeSeconds > 0)

        #expect(second.memory.totalBytes == engine.hardwareProfile.totalMemoryBytes)
        #expect(second.memory.usedBytes > 0)
        #expect(second.memory.usedPercent > 0 && second.memory.usedPercent <= 100)
        #expect(first.timestamp <= second.timestamp)
    }

    @Test("TelemetryFormatters formats bytes, rates, and uptime cleanly")
    func formatters() {
        #expect(TelemetryFormatters.bytes(2_147_483_648) == "2.00 GB")
        #expect(TelemetryFormatters.bytes(524_288_000) == "500 MB")
        #expect(TelemetryFormatters.bytesPerSecond(10_485_760) == "10.0 MB/s")
        #expect(TelemetryFormatters.bitsPerSecond(1_250_000) == "10.0 Mbps")
        #expect(TelemetryFormatters.uptime(90_061) == "1:01:01:01")
    }
}
