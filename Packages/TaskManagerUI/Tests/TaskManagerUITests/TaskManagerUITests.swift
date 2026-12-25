import AppleSiliconTelemetry
import Carbon
import Foundation
import Testing
@testable import TaskManagerUI

private actor StubProcessProvider: ProcessTelemetryProvider {
    private(set) var performed: [ProcessAction] = []

    func sampleProcesses(workspaceApps: [WorkspaceAppInfo]) async -> ProcessSnapshot { .empty }
    func processCount() async -> Int { 42 }
    func performAction(_ action: ProcessAction, pid: pid_t, startTime: Int64?) async throws { performed.append(action) }
    func loadStartupEntries() async -> [StartupEntry] { [] }
    func loadLaunchdServices() async -> [LaunchdServiceInfo] { [] }
    func controlLaunchdService(label: String, start: Bool) async throws {}

    /// Lower PIDs answer later, so that an older request finishes after a newer one.
    func inspectProcess(pid: pid_t) async -> ProcessInspectionDetails {
        try? await Task.sleep(for: .milliseconds(pid == 1 ? 300 : 10))
        return ProcessInspectionDetails(pid: pid, arguments: ["\(pid)"], openFiles: [], sockets: [])
    }
}

@MainActor
private final class StubNotifier: AlertNotifying {
    var current: AlertPermission
    let answer: AlertPermission
    private(set) var requests = 0
    private(set) var posts = 0

    init(current: AlertPermission, answer: AlertPermission = .granted) {
        self.current = current
        self.answer = answer
    }

    func permission() async -> AlertPermission { current }
    func requestPermission() async -> AlertPermission { requests += 1; current = answer; return answer }
    func post(title: String, message: String) async { posts += 1 }
}

private func makeNode(
    pid: pid_t, name: String = "process", cpu: Double = 0, user: String = "tester", path: String? = nil,
    children: [ProcessNode] = [], isRestricted: Bool = false, startTime: Int64? = nil
) -> ProcessNode {
    ProcessNode(
        pid: pid, ppid: 1, name: name, bundleIdentifier: nil, bundleURL: nil, user: user,
        architecture: .appleSilicon, category: .background, cpuPercent: cpu, memoryBytes: 0,
        diskReadBytesPerSec: 0, diskWriteBytesPerSec: 0, threadCount: 1, niceValue: 0, executablePath: path,
        children: children, isRestricted: isRestricted, startTime: startTime
    )
}

private func makeSnapshot(at time: TimeInterval, pressure: MemoryPressureLevel) -> SystemTelemetrySnapshot {
    SystemTelemetrySnapshot(
        timestamp: Date(timeIntervalSince1970: time), cpu: .empty,
        memory: MemoryTelemetry(
            totalBytes: 100, appMemoryBytes: 0, wiredBytes: 0, compressedBytes: 0, cachedFilesBytes: 0, freeBytes: 0,
            swapUsedBytes: 0, swapTotalBytes: 0, pressureLevel: pressure, pageIns: 0, pageOuts: 0
        ),
        gpu: .empty, disk: .empty, network: .empty, power: .empty, runningApps: []
    )
}

@MainActor
private final class StubWindow {
    var isVisible = false
}

/// Preferences that are discarded with the test.
private func makeDefaults() -> UserDefaults {
    let name = "PulseTaskTests-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: name)!
    defaults.setVolatileDomain([:], forName: name)
    return defaults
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

    @Test("A selection ends when its row disappears or its PID is reused")
    func selectionFollowsVisibleRows() {
        typealias Rows = ProcessesHeatmapView.VisibleRows
        let child = makeNode(pid: 11, startTime: 5)
        let app = makeNode(pid: 10, children: [child], startTime: 4)
        let selection = ProcessActionTarget(node: child)
        func rows(_ apps: [ProcessNode], expanded: Bool) -> Rows {
            Rows(shown: ProcessesHeatmapView.shownNodes(
                apps: apps, background: [], system: [], expandedAppIDs: expanded ? [app.id] : []
            ))
        }
        #expect(rows([app], expanded: true).node(for: selection)?.pid == 11)
        #expect(rows([app], expanded: false).node(for: selection) == nil)
        #expect(rows([], expanded: true).node(for: selection) == nil)
        #expect(Rows(shown: [makeNode(pid: 11, startTime: 99)]).node(for: selection) == nil)
    }

    @Test("Force quit always asks, and ending a task asks only for critical processes")
    func confirmation() async {
        let provider = StubProcessProvider()
        let store = TelemetryStore(capabilities: .directDistribution, processProvider: provider, defaults: makeDefaults())
        let normal = ProcessActionTarget(node: makeNode(pid: 1, path: "/Applications/Foo.app/Contents/MacOS/Foo"))
        // Display names are localized, so the executable decides.
        let dock = ProcessActionTarget(node: makeNode(pid: 2, name: "程式塢", path: "/System/Library/CoreServices/Dock.app/Contents/MacOS/Dock"))

        await store.requestProcessAction(.terminate, on: normal)
        #expect(store.pendingAction == nil)
        #expect(await provider.performed == [.terminate])

        await store.requestProcessAction(.terminate, on: dock)
        #expect(store.pendingAction?.target == dock)
        store.cancelPendingAction()
        #expect(await provider.performed.count == 1)

        await store.requestProcessAction(.forceTerminate, on: normal)
        #expect(await provider.performed.count == 1)
        if let pending = store.pendingAction { await store.confirm(pending) }
        #expect(store.pendingAction == nil)
        #expect(await provider.performed == [.terminate, .forceTerminate])
    }

    @Test("Identifiers are shown without digit grouping")
    func plainIdentifiers() {
        let store = TelemetryStore(capabilities: .directDistribution, defaults: makeDefaults())
        #expect(store.tfPlain("Copy PID (%d)", pid_t(49416)).contains("49416"))
    }

    @Test("Repeated alerts notify once per cooldown and ask for permission only when needed")
    func alertCooldown() async throws {
        let notifier = StubNotifier(current: .notDetermined)
        let store = TelemetryStore(capabilities: .directDistribution, defaults: makeDefaults(), notifier: notifier)
        #expect(notifier.requests == 0)

        for (time, level) in [(0, MemoryPressureLevel.warning), (1, .normal), (2, .warning), (3, .critical), (4, .normal), (400, .warning)] {
            store.evaluateAlerts(for: makeSnapshot(at: TimeInterval(time), pressure: level))
            try await Task.sleep(for: .milliseconds(20))
        }
        #expect(store.alertEvents.count == 4)
        #expect(notifier.posts == 3)
        #expect(notifier.requests == 1)
    }

    @Test("A denied permission sends nothing and is reported")
    func alertDenied() async throws {
        let notifier = StubNotifier(current: .denied)
        let store = TelemetryStore(capabilities: .directDistribution, defaults: makeDefaults(), notifier: notifier)
        store.evaluateAlerts(for: makeSnapshot(at: 0, pressure: .critical))
        try await Task.sleep(for: .milliseconds(50))
        #expect(notifier.posts == 0)
        #expect(notifier.requests == 0)
        #expect(store.alertPermission == .denied)
        #expect(store.alertEvents.count == 1)
    }

    @Test("System accounts share one row, and other people keep theirs")
    func userGrouping() {
        let store = TelemetryStore(capabilities: .directDistribution, defaults: makeDefaults())
        let nodes = [
            makeNode(pid: 1, user: "root", isRestricted: true), makeNode(pid: 2, user: "_spotlight", isRestricted: true),
            makeNode(pid: 3, user: "_spotlight", isRestricted: true), makeNode(pid: 4, user: "zoe", isRestricted: true),
            makeNode(pid: 5, user: "amy", isRestricted: true), makeNode(pid: 6, user: "me")
        ]
        store.ingestSnapshot(makeSnapshot(at: 0, pressure: .normal), processSnapshot: ProcessSnapshot(
            timestamp: Date(), groupedApps: [], backgroundProcesses: [], systemProcesses: [], flatProcesses: nodes,
            totalProcessCount: nodes.count, totalThreadCount: 0
        ))
        let summaries = store.userSummaries
        #expect(summaries.dropLast().map(\.username) == ["amy", "me", "zoe"])
        #expect(summaries.last?.processCount == 3)
        #expect(summaries.last?.isRestricted == true)
    }

    @Test("A shortcut that can't be registered leaves the old one working and saved")
    func failedShortcutKeepsOldOne() {
        let allModifiers = UInt32(cmdKey | optionKey | controlKey | shiftKey)
        let old = GlobalShortcut(keyCode: UInt32(kVK_F18), carbonModifiers: allModifiers)
        let taken = GlobalShortcut(keyCode: UInt32(kVK_F19), carbonModifiers: allModifiers)
        let next = GlobalShortcut(keyCode: UInt32(kVK_F17), carbonModifiers: allModifiers)
        var active: [UInt32] = []
        let manager = GlobalHotkeyManager(
            onTrigger: nil,
            registerHotKey: { shortcut in
                if shortcut == taken || active.contains(shortcut.keyCode) { return (OSStatus(eventHotKeyExistsErr), nil) }
                active.append(shortcut.keyCode)
                return (noErr, OpaquePointer(bitPattern: UInt(shortcut.keyCode)))
            },
            unregisterHotKey: { ref in active.removeAll { UInt($0) == UInt(bitPattern: ref) } }
        )
        let defaults = makeDefaults()
        let store = TelemetryStore(capabilities: .directDistribution, defaults: defaults)
        store.registerGlobalShortcutHandler { manager.register($0) }

        store.setGlobalShortcut(old)
        store.setGlobalShortcut(old)
        #expect(!store.globalShortcutStatus.isConflict)
        store.setGlobalShortcut(taken)
        #expect(store.globalShortcutStatus == .registrationFailed(OSStatus(eventHotKeyExistsErr)))
        #expect(store.globalShortcut == old)
        #expect(active == [old.keyCode])
        #expect(TelemetryStore(capabilities: .directDistribution, defaults: defaults).globalShortcut == old)

        store.setGlobalShortcut(next)
        #expect(active == [next.keyCode])
        store.setGlobalShortcut(nil)
        #expect(active.isEmpty)
    }

    @Test("Sampling stops when nothing uses it and resumes with the window")
    func idleSampling() async {
        let window = StubWindow()
        let store = TelemetryStore(
            capabilities: .directDistribution, defaults: makeDefaults(), isMainWindowVisible: { window.isVisible }
        )
        func samples() async -> Bool {
            let before = store.snapshot.timestamp
            await store.refreshIfNeeded()
            return store.snapshot.timestamp != before
        }
        #expect(await samples())
        store.isMenuBarMonitorEnabled = false
        store.alertsEnabled = false
        #expect(await samples())
        store.thermalAlertsEnabled = false
        #expect(await samples() == false)
        window.isVisible = true
        #expect(await samples())
        store.isPaused = true
        #expect(await samples() == false)
    }

    @Test("System shortcuts are compared using Carbon modifier flags")
    func symbolicHotKeyMatching() {
        let shortcut = GlobalShortcut(keyCode: UInt32(kVK_ANSI_4), carbonModifiers: UInt32(cmdKey | shiftKey))
        #expect(ShortcutConflictChecker.matches(shortcut, symbolicKeyCode: kVK_ANSI_4, symbolicModifiers: cmdKey | shiftKey))
        #expect(!ShortcutConflictChecker.matches(shortcut, symbolicKeyCode: kVK_ANSI_4, symbolicModifiers: cmdKey))
        #expect(!ShortcutConflictChecker.matches(shortcut, symbolicKeyCode: kVK_ANSI_5, symbolicModifiers: cmdKey | shiftKey))
    }
}
