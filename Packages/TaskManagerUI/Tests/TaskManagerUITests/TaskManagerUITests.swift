import AppleSiliconTelemetry
import Carbon
import Foundation
import Testing
@testable import TaskManagerUI

private actor StubProcessProvider: ProcessTelemetryProvider {
    func sampleProcesses(workspaceApps: [WorkspaceAppInfo]) async -> ProcessSnapshot { .empty }
    func processCount() async -> Int { 42 }
    func performAction(_ action: ProcessAction, pid: pid_t) async throws {}
    func loadStartupEntries() async -> [StartupEntry] { [] }
    func loadLaunchdServices() async -> [LaunchdServiceInfo] { [] }
    func controlLaunchdService(label: String, start: Bool) async throws {}

    /// Lower PIDs answer later, so that an older request finishes after a newer one.
    func inspectProcess(pid: pid_t) async -> ProcessInspectionDetails {
        try? await Task.sleep(for: .milliseconds(pid == 1 ? 300 : 10))
        return ProcessInspectionDetails(pid: pid, arguments: ["\(pid)"], openFiles: [], sockets: [])
    }
}

private func makeNode(pid: pid_t, name: String = "process", cpu: Double = 0) -> ProcessNode {
    ProcessNode(
        pid: pid, ppid: 1, name: name, bundleIdentifier: nil, bundleURL: nil, user: "tester",
        architecture: .appleSilicon, category: .background, cpuPercent: cpu, memoryBytes: 0,
        diskReadBytesPerSec: 0, diskWriteBytesPerSec: 0, threadCount: 1, niceValue: 0, executablePath: nil
    )
}

@Suite("TaskManagerUI Tests")
@MainActor
struct TaskManagerUITests {
    @Test("Preferences survive a relaunch")
    func preferencesPersist() throws {
        let suiteName = "PulseTaskTests-\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let first = TelemetryStore(capabilities: .directDistribution, defaults: defaults)
        #expect(first.appearanceMode == .dark)
        #expect(first.refreshInterval == .normal)
        #expect(!first.isAlwaysOnTop)

        first.appearanceMode = .light
        first.refreshInterval = .low
        first.isAlwaysOnTop = true
        first.showMenuBarCPU = false
        first.showMenuBarNetwork = true
        first.alertsEnabled = false
        first.appLanguage = .japanese
        #expect(first.activeLocale.identifier == "ja")

        let second = TelemetryStore(capabilities: .directDistribution, defaults: defaults)
        #expect(second.appearanceMode == .light)
        #expect(second.refreshInterval == .low)
        #expect(second.chartWindowSeconds == 120)
        #expect(second.isAlwaysOnTop)
        #expect(!second.showMenuBarCPU)
        #expect(second.showMenuBarNetwork)
        #expect(!second.alertsEnabled)
        #expect(second.thermalAlertsEnabled)
        #expect(second.activeLocale.identifier == "ja")
    }

    @Test("A slow inspection never replaces the details of a newer one")
    func inspectionRace() async throws {
        let store = TelemetryStore(capabilities: .directDistribution, processProvider: StubProcessProvider())
        let slow = Task { await store.inspect(node: makeNode(pid: 1)) }
        try await Task.sleep(for: .milliseconds(50))
        await store.inspect(node: makeNode(pid: 2))
        await slow.value
        #expect(store.inspectionDetails?.pid == 2)
    }

    @Test("Idle processes keep a stable order in both sort directions")
    func stableSorting() {
        let nodes = [makeNode(pid: 30), makeNode(pid: 10), makeNode(pid: 20, cpu: 5)]
        let column = ProcessesHeatmapView.ProcessSortColumn.cpu
        #expect(nodes.sorted { column.precedes($0, $1, ascending: false) }.map(\.pid) == [20, 10, 30])
        #expect(nodes.sorted { column.precedes($0, $1, ascending: true) }.map(\.pid) == [10, 30, 20])
        #expect(!column.precedes(nodes[0], nodes[0], ascending: false))
    }

    @Test("System shortcuts are compared using Carbon modifier flags")
    func symbolicHotKeyMatching() {
        let shortcut = GlobalShortcut(keyCode: UInt32(kVK_ANSI_4), carbonModifiers: UInt32(cmdKey | shiftKey))
        #expect(ShortcutConflictChecker.matches(shortcut, symbolicKeyCode: kVK_ANSI_4, symbolicModifiers: cmdKey | shiftKey))
        #expect(!ShortcutConflictChecker.matches(shortcut, symbolicKeyCode: kVK_ANSI_4, symbolicModifiers: cmdKey))
        #expect(!ShortcutConflictChecker.matches(shortcut, symbolicKeyCode: kVK_ANSI_5, symbolicModifiers: cmdKey | shiftKey))
    }
}
