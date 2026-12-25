import AppleSiliconTelemetry
import Foundation

/// The exact process or app that the user picked, so that a reused PID is never acted on.
public struct ProcessActionTarget: Sendable, Equatable {
    public let pid: pid_t
    public let startTime: Int64?
    public let name: String
    let executableName: String
    /// Set when the target comes from the app list, which has no kernel start time.
    let app: WorkspaceAppInfo?

    public init(node: ProcessNode) {
        self.pid = node.pid
        self.startTime = node.startTime
        self.name = node.name
        self.executableName = node.executablePath.map { ($0 as NSString).lastPathComponent } ?? node.name
        self.app = nil
    }

    public init(app: WorkspaceAppInfo) {
        self.pid = app.pid
        self.startTime = nil
        self.name = app.name
        self.executableName = app.executableURL?.lastPathComponent ?? app.name
        self.app = app
    }

    private static let criticalExecutables: Set<String> = [
        "Finder", "Dock", "loginwindow", "WindowServer", "SystemUIServer", "ControlCenter", "launchd"
    ]

    /// Matched by executable name, because display names are localized.
    public var isSystemCritical: Bool {
        Self.criticalExecutables.contains(executableName)
    }

    public func needsConfirmation(for action: ProcessAction) -> Bool {
        switch action {
        case .forceTerminate: return true
        case .terminate: return isSystemCritical
        case .suspend, .resume, .renice: return false
        }
    }
}

public struct PendingProcessAction: Sendable, Equatable {
    public let action: ProcessAction
    public let target: ProcessActionTarget
}
