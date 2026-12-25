import AppKit
import AppleSiliconTelemetry
import Foundation
import Observation

public enum SidebarTab: String, Identifiable, CaseIterable, Sendable {
    case performance = "Performance"
    case processes = "Processes"
    case apps = "Apps"
    case startup = "Startup"
    case users = "Users"
    case details = "Details"
    case services = "Services"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .performance: return "gauge.with.dots.needle.33percent"
        case .processes: return "square.stack.3d.up"
        case .apps: return "app.badge"
        case .startup: return "bolt.horizontal.circle"
        case .users: return "person.2"
        case .details: return "list.bullet.rectangle"
        case .services: return "gearshape.2"
        }
    }
}

public enum WindowDisplayMode: String, CaseIterable, Identifiable, Sendable {
    case full = "Full Mode"
    case floatingMonitor = "Floating Monitor Mode"
    case compactApps = "Compact Apps Mode"

    public var id: String { rawValue }
}

public enum AppearanceMode: String, CaseIterable, Identifiable, Sendable {
    case dark = "Dark"
    case light = "Light"
    case system = "System"

    public var id: String { rawValue }
}

public struct TelemetryAlertEvent: Identifiable, Sendable, Equatable {
    public let id: UUID
    public let timestamp: Date
    public let title: String
    public let message: String
    public let isCritical: Bool

    public init(timestamp: Date = Date(), title: String, message: String, isCritical: Bool) {
        self.id = UUID()
        self.timestamp = timestamp
        self.title = title
        self.message = message
        self.isCritical = isCritical
    }
}

public enum PerformanceMetric: String, Identifiable, CaseIterable, Sendable {
    case cpu = "CPU"
    case memory = "Memory"
    case gpu = "GPU"
    case disk = "Disk (SSD)"
    case network = "Network"
    case power = "Power & Thermal"

    public var id: String { rawValue }
}

public enum CPUChartMode: String, CaseIterable, Identifiable, Sendable {
    case overall = "Overall"
    case peClusters = "P / E Cores"
    case allCores = "All Cores"

    public var id: String { rawValue }
}

public enum RefreshInterval: Double, CaseIterable, Identifiable, Sendable {
    case high = 0.5
    case normal = 1.0
    case low = 2.0

    public var id: Double { rawValue }

    public var label: String {
        switch self {
        case .high: return "High (0.5s)"
        case .normal: return "Normal (1s)"
        case .low: return "Low (2s)"
        }
    }
}

@MainActor
@Observable
public final class TelemetryStore {
    public let capabilities: AppCapabilities
    public let hardwareProfile: AppleSiliconProfile
    private let defaults: UserDefaults

    public var selectedTab: SidebarTab = .performance
    public var selectedMetric: PerformanceMetric = .cpu
    public var cpuViewMode: CPUChartMode = .peClusters
    public var refreshInterval: RefreshInterval {
        didSet { defaults.set(refreshInterval.rawValue, forKey: "PulseTask.RefreshInterval") }
    }
    public var isPaused: Bool = false
    public var isAlwaysOnTop: Bool {
        didSet { defaults.set(isAlwaysOnTop, forKey: "PulseTask.AlwaysOnTop") }
    }
    public var displayMode: WindowDisplayMode = .full
    public var searchText: String = ""
    public var lastErrorMessage: String?

    public var isCompactMode: Bool {
        get { displayMode != .full }
        set { displayMode = newValue ? .floatingMonitor : .full }
    }

    // Preferences
    public var appearanceMode: AppearanceMode {
        didSet { defaults.set(appearanceMode.rawValue, forKey: "PulseTask.AppearanceMode") }
    }
    public var appLanguage: AppLanguage {
        didSet {
            defaults.set(appLanguage.rawValue, forKey: "PulseTask.AppLanguage")
            activeLocale = appLanguage.locale
        }
    }
    public var isMenuBarMonitorEnabled: Bool {
        didSet {
            defaults.set(isMenuBarMonitorEnabled, forKey: "PulseTask.MenuBarEnabled")
        }
    }
    public var showMenuBarCPU: Bool {
        didSet { defaults.set(showMenuBarCPU, forKey: "PulseTask.ShowMenuBarCPU") }
    }
    public var showMenuBarMemory: Bool {
        didSet { defaults.set(showMenuBarMemory, forKey: "PulseTask.ShowMenuBarMemory") }
    }
    public var showMenuBarGPU: Bool {
        didSet { defaults.set(showMenuBarGPU, forKey: "PulseTask.ShowMenuBarGPU") }
    }
    public var showMenuBarNetwork: Bool {
        didSet { defaults.set(showMenuBarNetwork, forKey: "PulseTask.ShowMenuBarNetwork") }
    }
    public var alertsEnabled: Bool {
        didSet {
            defaults.set(alertsEnabled, forKey: "PulseTask.MemoryAlertsEnabled")
            if alertsEnabled && !oldValue { requestAlertPermission() }
        }
    }
    public var thermalAlertsEnabled: Bool {
        didSet {
            defaults.set(thermalAlertsEnabled, forKey: "PulseTask.ThermalAlertsEnabled")
            if thermalAlertsEnabled && !oldValue { requestAlertPermission() }
        }
    }
    public var alertEvents: [TelemetryAlertEvent] = []
    public private(set) var alertPermission: AlertPermission = .notDetermined
    public private(set) var globalShortcut: GlobalShortcut?
    public private(set) var globalShortcutStatus: ShortcutConflictStatus = .none
    private var globalShortcutRegistrar: ((GlobalShortcut?) -> ShortcutConflictStatus)?

    public func registerGlobalShortcutHandler(_ handler: @escaping (GlobalShortcut?) -> ShortcutConflictStatus) {
        globalShortcutRegistrar = handler
        globalShortcutStatus = handler(globalShortcut)
    }

    public func setGlobalShortcut(_ shortcut: GlobalShortcut?) {
        if let shortcut {
            let status = globalShortcutRegistrar?(shortcut) ?? ShortcutConflictChecker.check(shortcut)
            globalShortcutStatus = status
            switch status {
            case .systemReserved, .registrationFailed:
                // The previous shortcut is still registered, so keep it saved as well.
                return
            case .none, .systemSymbolicHotKey:
                break
            }
            globalShortcut = shortcut
            if let encoded = try? JSONEncoder().encode(shortcut) {
                defaults.set(encoded, forKey: "PulseTask.GlobalShortcut")
            }
        } else {
            globalShortcut = nil
            globalShortcutStatus = globalShortcutRegistrar?(nil) ?? .none
            defaults.removeObject(forKey: "PulseTask.GlobalShortcut")
        }
    }

    public func switchToTab(_ tab: SidebarTab) {
        guard availableTabs.contains(tab) else { return }
        displayMode = .full
        selectedTab = tab
    }

    public func restoreFullMode() {
        displayMode = .full
    }

    public func enterFloatingMonitorMode() {
        displayMode = .floatingMonitor
    }

    public func toggleFloatingMonitorMode() {
        displayMode = (displayMode == .floatingMonitor) ? .full : .floatingMonitor
    }

    public func toggleCompactAppsMode() {
        displayMode = (displayMode == .compactApps) ? .full : .compactApps
    }

    /// Resolved once per language change, because every visible label reads it on every refresh.
    public private(set) var activeLocale: Locale

    /// Time span covered by the history buffers at the current refresh interval.
    public var chartWindowSeconds: Double {
        Double(Self.historyCapacity) * refreshInterval.rawValue
    }

    public func t(_ key: String) -> String {
        L10n.string(key, locale: activeLocale)
    }

    public func tf(_ key: String, _ args: CVarArg...) -> String {
        let template = L10n.string(key, locale: activeLocale)
        return String(format: template, locale: activeLocale, arguments: args)
    }

    /// Like `tf`, but without digit grouping, for identifiers such as PIDs.
    public func tfPlain(_ key: String, _ args: CVarArg...) -> String {
        String(format: L10n.string(key, locale: activeLocale), arguments: args)
    }

    // Inspector & Services state
    public var inspectedProcess: ProcessNode?
    public private(set) var inspectionDetails: ProcessInspectionDetails?
    public private(set) var launchdServices: [LaunchdServiceInfo] = []

    public private(set) var snapshot: SystemTelemetrySnapshot
    public private(set) var processSnapshot: ProcessSnapshot = .empty
    /// Kept current on the CPU dashboard, where the full process list is not sampled.
    public private(set) var liveProcessCount = 0
    public private(set) var startupEntries: [StartupEntry] = []
    /// An action waiting for the user to confirm it.
    public private(set) var pendingAction: PendingProcessAction?

    private var lastPressureLevel: MemoryPressureLevel = .normal
    private var lastThermalState: ThermalStatus = .nominal

    // Fixed-capacity ring buffers holding the latest 60 samples
    private static let historyCapacity = 60
    private var cpuTotalBuf = RingBuffer<Double>(capacity: TelemetryStore.historyCapacity)
    private var cpuPBuf = RingBuffer<Double>(capacity: TelemetryStore.historyCapacity)
    private var cpuEBuf = RingBuffer<Double>(capacity: TelemetryStore.historyCapacity)
    private var perCoreBufs: [Int: RingBuffer<Double>] = [:]
    private var memoryBuf = RingBuffer<Double>(capacity: TelemetryStore.historyCapacity)
    private var gpuBuf = RingBuffer<Double>(capacity: TelemetryStore.historyCapacity)
    private var gpuRendererBuf = RingBuffer<Double>(capacity: TelemetryStore.historyCapacity)
    private var gpuTilerBuf = RingBuffer<Double>(capacity: TelemetryStore.historyCapacity)
    private var diskReadBuf = RingBuffer<Double>(capacity: TelemetryStore.historyCapacity)
    private var diskWriteBuf = RingBuffer<Double>(capacity: TelemetryStore.historyCapacity)
    private var netDownBuf = RingBuffer<Double>(capacity: TelemetryStore.historyCapacity)
    private var netUpBuf = RingBuffer<Double>(capacity: TelemetryStore.historyCapacity)

    public var cpuTotalHistory: [Double] { cpuTotalBuf.elements }
    public var cpuPClusterHistory: [Double] { cpuPBuf.elements }
    public var cpuEClusterHistory: [Double] { cpuEBuf.elements }
    public var memoryHistory: [Double] { memoryBuf.elements }
    public var gpuHistory: [Double] { gpuBuf.elements }
    public var gpuRendererHistory: [Double] { gpuRendererBuf.elements }
    public var gpuTilerHistory: [Double] { gpuTilerBuf.elements }
    public var diskReadHistory: [Double] { diskReadBuf.elements }
    public var diskWriteHistory: [Double] { diskWriteBuf.elements }
    public var netDownHistory: [Double] { netDownBuf.elements }
    public var netUpHistory: [Double] { netUpBuf.elements }

    public func history(forCore coreID: Int) -> [Double] {
        perCoreBufs[coreID]?.elements ?? []
    }

    public var availableTabs: [SidebarTab] {
        if capabilities.supportsFullProcessList {
            return [.performance, .processes, .apps, .startup, .users, .details, .services]
        }
        return [.performance, .apps]
    }

    public var userSummaries: [UserResourceSummary] {
        let grouped = Dictionary(grouping: processSnapshot.flatProcesses, by: \.user)
        let hiddenSystemAccounts = grouped.filter { username, nodes in
            Self.isSystemAccount(username) && nodes.allSatisfy(\.isRestricted)
        }
        var summaries = grouped.filter { hiddenSystemAccounts[$0.key] == nil }.map { username, nodes in
            UserResourceSummary(
                username: username,
                processCount: nodes.count,
                cpuPercent: nodes.reduce(0) { $0 + $1.cpuPercent },
                memoryBytes: nodes.reduce(0) { $0 + $1.memoryBytes },
                diskBytesPerSec: nodes.reduce(0) { $0 + $1.totalDiskBytesPerSec },
                isRestricted: nodes.allSatisfy(\.isRestricted)
            )
        }
        .sorted { ($1.memoryBytes, $0.username) < ($0.memoryBytes, $1.username) }
        if !hiddenSystemAccounts.isEmpty {
            summaries.append(
                UserResourceSummary(
                    username: tf("System Accounts (%d)", hiddenSystemAccounts.count),
                    processCount: hiddenSystemAccounts.values.reduce(0) { $0 + $1.count },
                    cpuPercent: 0,
                    memoryBytes: 0,
                    diskBytesPerSec: 0,
                    isRestricted: true
                )
            )
        }
        return summaries
    }

    /// Other people's accounts stay listed by name, even though their metrics are not readable either.
    private static func isSystemAccount(_ username: String) -> Bool {
        username.hasPrefix("_") || ["root", "daemon", "nobody"].contains(username)
    }

    private let engine: SystemTelemetryEngine
    private let processProvider: (any ProcessTelemetryProvider)?
    private let notifier: (any AlertNotifying)?
    private let isMainWindowVisible: @MainActor () -> Bool
    private var pollingTask: Task<Void, Never>?
    private var lastNotified: [String: Date] = [:]
    private static let notificationCooldown: TimeInterval = 300
    /// Filled while views render, so it must not be observed: a cache miss would invalidate every view showing an icon.
    @ObservationIgnored private var iconCache: [String: NSImage] = [:]

    public init(
        capabilities: AppCapabilities,
        processProvider: (any ProcessTelemetryProvider)? = nil,
        defaults: UserDefaults = .standard,
        notifier: (any AlertNotifying)? = nil,
        isMainWindowVisible: @escaping @MainActor () -> Bool = TelemetryStore.hasVisibleMainWindow
    ) {
        self.defaults = defaults
        self.notifier = notifier
        self.isMainWindowVisible = isMainWindowVisible
        self.capabilities = capabilities
        self.processProvider = processProvider
        func savedFlag(_ key: String, default fallback: Bool) -> Bool {
            defaults.object(forKey: "PulseTask.\(key)") as? Bool ?? fallback
        }
        let language = defaults.string(forKey: "PulseTask.AppLanguage").flatMap(AppLanguage.init(rawValue:)) ?? .system
        self.appLanguage = language
        self.activeLocale = language.locale
        self.appearanceMode = defaults.string(forKey: "PulseTask.AppearanceMode").flatMap(AppearanceMode.init(rawValue:)) ?? .dark
        self.refreshInterval = (defaults.object(forKey: "PulseTask.RefreshInterval") as? Double).flatMap(RefreshInterval.init(rawValue:)) ?? .normal
        self.isAlwaysOnTop = savedFlag("AlwaysOnTop", default: false)
        self.isMenuBarMonitorEnabled = savedFlag("MenuBarEnabled", default: true)
        self.showMenuBarCPU = savedFlag("ShowMenuBarCPU", default: true)
        self.showMenuBarMemory = savedFlag("ShowMenuBarMemory", default: true)
        self.showMenuBarGPU = savedFlag("ShowMenuBarGPU", default: false)
        self.showMenuBarNetwork = savedFlag("ShowMenuBarNetwork", default: false)
        self.alertsEnabled = savedFlag("MemoryAlertsEnabled", default: true)
        self.thermalAlertsEnabled = savedFlag("ThermalAlertsEnabled", default: true)
        if let data = defaults.data(forKey: "PulseTask.GlobalShortcut"),
           let savedShortcut = try? JSONDecoder().decode(GlobalShortcut.self, from: data) {
            self.globalShortcut = savedShortcut
        }
        let profile = HardwareProfileCollector.collect()
        self.hardwareProfile = profile
        self.engine = SystemTelemetryEngine(profile: profile)
        self.snapshot = SystemTelemetrySnapshot(
            timestamp: Date(),
            cpu: .empty,
            memory: .empty,
            gpu: .empty,
            disk: .empty,
            network: .empty,
            power: .empty,
            runningApps: WorkspaceAppCollector.collect()
        )
    }

    public func start() {
        guard pollingTask == nil else { return }
        pollingTask = Task { [weak self] in
            guard let self else { return }
            await self.refreshOnce()
            if self.capabilities.supportsLaunchdManagement {
                await self.refreshStartupEntries()
            }
            while !Task.isCancelled {
                let intervalNs = UInt64(self.refreshInterval.rawValue * 1_000_000_000)
                try? await Task.sleep(nanoseconds: intervalNs)
                if Task.isCancelled { break }
                await self.refreshIfNeeded()
            }
        }
    }

    public func stop() {
        pollingTask?.cancel()
        pollingTask = nil
    }

    /// Feeds a telemetry snapshot (and optional process snapshot) directly into the store
    /// without starting background polling. Useful for SwiftUI Previews and automated UI rendering.
    public func ingestSnapshot(
        _ newSnapshot: SystemTelemetrySnapshot,
        processSnapshot newProcessSnapshot: ProcessSnapshot? = nil
    ) {
        self.snapshot = newSnapshot
        recordHistories(newSnapshot)
        if let newProcessSnapshot {
            self.processSnapshot = newProcessSnapshot
            self.liveProcessCount = newProcessSnapshot.totalProcessCount
        }
    }

    /// Runs once per interval. Skips the work while nothing would show or use the result.
    func refreshIfNeeded() async {
        guard !isPaused,
              isMenuBarMonitorEnabled || alertsEnabled || thermalAlertsEnabled || isMainWindowVisible() else { return }
        await refreshOnce()
    }

    public func refreshOnce() async {
        let workspaceApps = WorkspaceAppCollector.collect()
        let newSnapshot = await engine.sample(runningApps: workspaceApps)
        self.snapshot = newSnapshot
        recordHistories(newSnapshot)
        evaluateAlerts(for: newSnapshot)

        if let provider = processProvider {
            if needsProcessSampling {
                let sampled = await provider.sampleProcesses(workspaceApps: workspaceApps)
                self.processSnapshot = sampled
                self.liveProcessCount = sampled.totalProcessCount
            } else if displayMode == .full && selectedTab == .performance && selectedMetric == .cpu {
                self.liveProcessCount = await provider.processCount()
            }
        }
    }

    /// Sampling every process is the most expensive step, so it only runs while a visible view shows the result.
    private var needsProcessSampling: Bool {
        if processSnapshot.totalProcessCount == 0 { return true }
        guard displayMode == .full, [.processes, .details, .users].contains(selectedTab) else { return false }
        return isMainWindowVisible()
    }

    public static func hasVisibleMainWindow() -> Bool {
        NSApplication.shared.windows.contains { window in
            window.canBecomeMain && window.occlusionState.contains(.visible)
        }
    }

    public func refreshStartupEntries() async {
        guard let provider = processProvider else { return }
        startupEntries = await provider.loadStartupEntries()
    }

    public func refreshLaunchdServices() async {
        guard let provider = processProvider else { return }
        launchdServices = await provider.loadLaunchdServices()
    }

    public func controlLaunchdService(label: String, start: Bool) async {
        guard let provider = processProvider else { return }
        do {
            try await provider.controlLaunchdService(label: label, start: start)
            lastErrorMessage = nil
            try? await Task.sleep(for: .milliseconds(200))
            await refreshLaunchdServices()
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    public func inspect(node: ProcessNode) async {
        guard let provider = processProvider else { return }
        inspectedProcess = node
        inspectionDetails = nil
        let details = await provider.inspectProcess(pid: node.pid)
        // The user may have closed the inspector or opened another process in the meantime.
        guard inspectedProcess?.id == node.id else { return }
        inspectionDetails = details
    }

    /// Runs the action, or first asks the user when it is risky.
    public func requestProcessAction(_ action: ProcessAction, on target: ProcessActionTarget) async {
        if target.needsConfirmation(for: action) {
            pendingAction = PendingProcessAction(action: action, target: target)
        } else {
            await performProcessAction(action, on: target)
        }
    }

    public func cancelPendingAction() {
        pendingAction = nil
    }

    public func confirm(_ pending: PendingProcessAction) async {
        pendingAction = nil
        await performProcessAction(pending.action, on: pending.target)
    }

    private func performProcessAction(_ action: ProcessAction, on target: ProcessActionTarget) async {
        guard let provider = processProvider else { return }
        // The app may have quit since it was listed, and its PID may belong to another process now.
        if let app = target.app, !WorkspaceAppCollector.isStillRunning(app) {
            await refreshOnce()
            return
        }
        do {
            try await provider.performAction(action, pid: target.pid, startTime: target.startTime)
            lastErrorMessage = nil
            try? await Task.sleep(for: .milliseconds(150))
            await refreshOnce()
        } catch {
            lastErrorMessage = error.localizedDescription
        }
    }

    public func registerIcon(_ image: NSImage, forPath path: String) {
        iconCache[path] = image
    }

    public func icon(forAppURL url: URL?, fallbackPath: String? = nil) -> NSImage {
        let key = url?.path ?? fallbackPath ?? "__default__"
        if let cached = iconCache[key] {
            return cached
        }
        let img: NSImage
        if let path = url?.path ?? fallbackPath, FileManager.default.fileExists(atPath: path) {
            img = NSWorkspace.shared.icon(forFile: path)
        } else {
            img = NSImage(systemSymbolName: "terminal", accessibilityDescription: nil) ?? NSImage()
        }
        if iconCache.count > 512 {
            iconCache.removeAll(keepingCapacity: true)
        }
        iconCache[key] = img
        return img
    }

    private func recordHistories(_ snap: SystemTelemetrySnapshot) {
        cpuTotalBuf.append(snap.cpu.totalPercent)
        cpuPBuf.append(snap.cpu.performanceClusterPercent)
        cpuEBuf.append(snap.cpu.efficiencyClusterPercent)

        for core in snap.cpu.perCore {
            var buf = perCoreBufs[core.id] ?? RingBuffer<Double>(capacity: TelemetryStore.historyCapacity)
            buf.append(core.totalPercent)
            perCoreBufs[core.id] = buf
        }

        memoryBuf.append(snap.memory.usedPercent)
        gpuBuf.append(snap.gpu.deviceUtilizationPercent)
        gpuRendererBuf.append(snap.gpu.rendererUtilizationPercent)
        gpuTilerBuf.append(snap.gpu.tilerUtilizationPercent)
        diskReadBuf.append(snap.disk.readBytesPerSec)
        diskWriteBuf.append(snap.disk.writeBytesPerSec)
        netDownBuf.append(snap.network.totalDownloadBytesPerSec)
        netUpBuf.append(snap.network.totalUploadBytesPerSec)
    }

    func evaluateAlerts(for snap: SystemTelemetrySnapshot) {
        if alertsEnabled {
            let currentPressure = snap.memory.pressureLevel
            if currentPressure != lastPressureLevel && currentPressure != .normal {
                let isCrit = currentPressure == .critical
                let event = TelemetryAlertEvent(
                    timestamp: snap.timestamp,
                    title: tf("Memory Pressure: %@", t(currentPressure.rawValue)),
                    message: tf("Used %@ / %@ (Swap: %@)", TelemetryFormatters.bytes(snap.memory.usedBytes), TelemetryFormatters.bytes(snap.memory.totalBytes), TelemetryFormatters.bytes(snap.memory.swapUsedBytes)),
                    isCritical: isCrit
                )
                appendAlert(event, kind: "memory-\(currentPressure.rawValue)")
            }
            lastPressureLevel = currentPressure
        }

        if thermalAlertsEnabled {
            let currentThermal = snap.power.thermalState
            if currentThermal != lastThermalState && (currentThermal == .serious || currentThermal == .critical) {
                let isCrit = currentThermal == .critical
                let event = TelemetryAlertEvent(
                    timestamp: snap.timestamp,
                    title: tf("Thermal State: %@", t(currentThermal.rawValue)),
                    message: tf("%@ is experiencing elevated thermal pressure.", hardwareProfile.chipName),
                    isCritical: isCrit
                )
                appendAlert(event, kind: "thermal-\(currentThermal.rawValue)")
            }
            lastThermalState = currentThermal
        }
    }

    public func refreshAlertPermission() async {
        guard let notifier else { return }
        alertPermission = await notifier.permission()
    }

    private func requestAlertPermission() {
        guard let notifier else { return }
        Task { alertPermission = await notifier.requestPermission() }
    }

    /// Sends at most one notification per kind and cooldown, because pressure can flip back and forth every second.
    private func notify(_ event: TelemetryAlertEvent, kind: String) {
        guard let notifier else { return }
        if let last = lastNotified[kind], event.timestamp.timeIntervalSince(last) < Self.notificationCooldown { return }
        lastNotified[kind] = event.timestamp
        Task {
            var permission = await notifier.permission()
            if permission == .notDetermined {
                permission = await notifier.requestPermission()
            }
            alertPermission = permission
            if permission == .granted {
                await notifier.post(title: event.title, message: event.message)
            }
        }
    }

    private func appendAlert(_ event: TelemetryAlertEvent, kind: String) {
        notify(event, kind: kind)
        alertEvents.insert(event, at: 0)
        if alertEvents.count > 30 {
            alertEvents.removeLast(alertEvents.count - 30)
        }
    }
}
