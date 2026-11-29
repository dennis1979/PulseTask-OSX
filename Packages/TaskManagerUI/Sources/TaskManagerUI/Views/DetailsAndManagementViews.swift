import AppleSiliconTelemetry
import SwiftUI

public struct DetailsTableView: View {
    @Bindable var store: TelemetryStore
    @State private var selectedID: String?

    public init(store: TelemetryStore) {
        self.store = store
    }

    private var filtered: [ProcessNode] {
        let q = store.searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return store.processSnapshot.flatProcesses }
        return store.processSnapshot.flatProcesses.filter {
            $0.name.lowercased().contains(q) ||
            "\($0.pid)".contains(q) ||
            $0.user.lowercased().contains(q) ||
            ($0.executablePath?.lowercased().contains(q) ?? false)
        }
    }

    public var body: some View {
        Table(filtered, selection: $selectedID) {
            TableColumn("Name") { node in
                Text(node.name)
                    .font(.system(size: 12, weight: .medium))
            }
            .width(min: 140, ideal: 200)

            TableColumn("PID") { node in
                Text("\(node.pid)")
                    .font(.system(size: 12).monospacedDigit())
            }
            .width(64)

            TableColumn("PPID") { node in
                Text("\(node.ppid)")
                    .font(.system(size: 12).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .width(64)

            TableColumn("User") { node in
                Text(node.user)
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
            }
            .width(90)

            TableColumn("Arch") { node in
                ArchitectureBadge(architecture: node.architecture)
            }
            .width(74)

            TableColumn("CPU") { node in
                Text(String(format: "%.1f%%", node.cpuPercent))
                    .font(.system(size: 12).monospacedDigit())
            }
            .width(68)

            TableColumn("Memory") { node in
                Text(TelemetryFormatters.bytes(node.memoryBytes))
                    .font(.system(size: 12).monospacedDigit())
            }
            .width(86)

            TableColumn("Threads") { node in
                Text("\(node.threadCount)")
                    .font(.system(size: 12).monospacedDigit())
            }
            .width(62)

            TableColumn("Nice") { node in
                Text("\(node.niceValue)")
                    .font(.system(size: 12).monospacedDigit())
                    .foregroundStyle(.secondary)
            }
            .width(48)

            TableColumn("Path") { node in
                Text(node.executablePath ?? "—")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .truncationMode(.middle)
            }
            .width(min: 180, ideal: 280)
        }
    }
}

public struct UsersSummaryView: View {
    @Bindable var store: TelemetryStore

    public init(store: TelemetryStore) {
        self.store = store
    }

    public var body: some View {
        Table(store.userSummaries) {
            TableColumn("User") { item in
                HStack(spacing: 8) {
                    Image(systemName: "person.circle.fill")
                        .foregroundStyle(PulseTheme.pCoreBlue)
                    Text(item.username)
                        .font(.system(size: 12.5, weight: .semibold))
                }
            }
            TableColumn("Processes") { item in
                Text("\(item.processCount)")
                    .font(.system(size: 12).monospacedDigit())
            }
            TableColumn("CPU") { item in
                Text(String(format: "%.1f%%", item.cpuPercent))
                    .font(.system(size: 12).monospacedDigit())
            }
            TableColumn("Memory") { item in
                Text(TelemetryFormatters.bytes(item.memoryBytes))
                    .font(.system(size: 12).monospacedDigit())
            }
            TableColumn("Disk") { item in
                Text(TelemetryFormatters.bytesPerSecond(item.diskBytesPerSec))
                    .font(.system(size: 12).monospacedDigit())
            }
        }
    }
}

public struct StartupAppsView: View {
    @Bindable var store: TelemetryStore

    public init(store: TelemetryStore) {
        self.store = store
    }

    private var filtered: [StartupEntry] {
        let q = store.searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return store.startupEntries }
        return store.startupEntries.filter {
            $0.label.lowercased().contains(q) || $0.program.lowercased().contains(q)
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack {
                Text("Startup Items & LaunchAgents (\(filtered.count))")
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                Button {
                    Task { await store.refreshStartupEntries() }
                } label: {
                    Label("Refresh", systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color.primary.opacity(0.02))

            Divider()

            Table(filtered) {
                TableColumn("Label") { item in
                    Text(item.label)
                        .font(.system(size: 12, weight: .medium))
                }
                .width(min: 180, ideal: 240)

                TableColumn("Domain") { item in
                    Text(item.domain.rawValue)
                        .font(.system(size: 11.5))
                        .foregroundStyle(.secondary)
                }
                .width(140)

                TableColumn("Status") { item in
                    let active = !item.isDisabled && item.runAtLoad
                    Text(item.isDisabled ? "Disabled" : (item.runAtLoad ? "Run at Load" : "On Demand"))
                        .font(.system(size: 11, weight: .medium))
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background((active ? PulseTheme.memoryGreen : Color.secondary).opacity(0.18), in: Capsule())
                        .foregroundStyle(active ? PulseTheme.memoryGreen : .secondary)
                }
                .width(105)

                TableColumn("Program") { item in
                    Text(item.program)
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
                .width(min: 200, ideal: 300)

                TableColumn("") { item in
                    Button {
                        WorkspaceAppCollector.revealInFinder(url: item.plistURL)
                    } label: {
                        Image(systemName: "folder")
                    }
                    .buttonStyle(.borderless)
                    .help("Reveal .plist in Finder")
                }
                .width(34)
            }
        }
    }
}
