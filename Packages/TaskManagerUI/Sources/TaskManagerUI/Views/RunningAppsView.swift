import AppleSiliconTelemetry
import SwiftUI

/// Sandbox-safe Running Apps view available in both MAS and Direct editions.
public struct RunningAppsView: View {
    @Bindable var store: TelemetryStore
    @State private var rosettaOnly = false
    @State private var regularOnly = true

    public init(store: TelemetryStore) {
        self.store = store
    }

    private var filteredApps: [WorkspaceAppInfo] {
        store.snapshot.runningApps.filter { app in
            if regularOnly && !app.isRegularApp { return false }
            if rosettaOnly && app.architecture != .rosettaIntel { return false }
            if !store.searchText.isEmpty {
                let q = store.searchText.lowercased()
                let matchName = app.name.lowercased().contains(q)
                let matchBundle = app.bundleIdentifier?.lowercased().contains(q) ?? false
                return matchName || matchBundle
            }
            return true
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text(store.tf("Running Applications (%d)", filteredApps.count))
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                Toggle(store.t("Dock Apps Only"), isOn: $regularOnly)
                    .toggleStyle(.checkbox)
                Toggle(store.t("Rosetta 2 Only"), isOn: $rosettaOnly)
                    .toggleStyle(.checkbox)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color.primary.opacity(0.02))

            Divider()

            List(filteredApps) { app in
                HStack(spacing: 12) {
                    Image(nsImage: store.icon(forAppURL: app.bundleURL, fallbackPath: app.executableURL?.path))
                        .resizable()
                        .frame(width: 24, height: 24)

                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 6) {
                            Text(app.name)
                                .font(.system(size: 13, weight: .medium))
                            if app.isActive {
                                Text(store.t("Active"))
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .padding(.horizontal, 5)
                                    .padding(.vertical, 1)
                                    .background(PulseTheme.memoryGreen.opacity(0.20), in: Capsule())
                                    .foregroundStyle(PulseTheme.memoryGreen)
                            }
                        }
                        if let bundleID = app.bundleIdentifier {
                            Text(verbatim: "\(bundleID) · PID \(app.pid)")
                                .font(.system(size: 11).monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }

                    Spacer()

                    ArchitectureBadge(architecture: app.architecture)

                    Button(store.t("Switch")) {
                        WorkspaceAppCollector.activateApp(pid: app.pid)
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)

                    Button {
                        WorkspaceAppCollector.revealInFinder(url: app.bundleURL ?? app.executableURL)
                    } label: {
                        Image(systemName: "folder")
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                    .help(store.t("Reveal in Finder"))
                }
                .padding(.vertical, 4)
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))
        }
    }
}
