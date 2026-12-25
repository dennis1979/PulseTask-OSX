import AppKit
import Foundation

/// Sandbox-safe collector for user-facing & accessory applications via `NSWorkspace`.
public enum WorkspaceAppCollector {
    @MainActor
    public static func collect() -> [WorkspaceAppInfo] {
        var seenPIDs = Set<pid_t>()
        return NSWorkspace.shared.runningApplications
            .filter { app in
                let pid = app.processIdentifier
                guard pid > 0, seenPIDs.insert(pid).inserted else { return false }
                return app.activationPolicy != .prohibited || app.bundleIdentifier != nil
            }
            .map { app in
                let arch: CPUArchitecture
                switch app.executableArchitecture {
                case NSBundleExecutableArchitectureARM64:
                    arch = .appleSilicon
                case NSBundleExecutableArchitectureX86_64:
                    arch = .rosettaIntel
                default:
                    arch = .unknown
                }

                return WorkspaceAppInfo(
                    pid: app.processIdentifier,
                    bundleIdentifier: app.bundleIdentifier,
                    name: app.localizedName ?? app.bundleIdentifier ?? "PID \(app.processIdentifier)",
                    architecture: arch,
                    isActive: app.isActive,
                    isHidden: app.isHidden,
                    isRegularApp: app.activationPolicy == .regular,
                    launchDate: app.launchDate,
                    bundleURL: app.bundleURL,
                    executableURL: app.executableURL
                )
            }
            .sorted { lhs, rhs in
                if lhs.isRegularApp != rhs.isRegularApp {
                    return lhs.isRegularApp
                }
                return lhs.name.localizedCaseInsensitiveCompare(rhs.name) == .orderedAscending
            }
    }

    /// Whether `app` is still the application that owns its PID.
    @MainActor
    public static func isStillRunning(_ app: WorkspaceAppInfo) -> Bool {
        guard let current = NSRunningApplication(processIdentifier: app.pid), !current.isTerminated else { return false }
        return current.bundleIdentifier == app.bundleIdentifier && current.launchDate == app.launchDate
    }

    @MainActor
    public static func activateApp(pid: pid_t) {
        guard let app = NSRunningApplication(processIdentifier: pid) else { return }
        app.activate(options: [])
    }

    @MainActor
    public static func revealInFinder(url: URL?) {
        guard let url else { return }
        NSWorkspace.shared.activateFileViewerSelecting([url])
    }
}
