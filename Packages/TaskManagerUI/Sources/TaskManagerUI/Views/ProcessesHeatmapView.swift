import AppleSiliconTelemetry
import SwiftUI

/// Direct Edition Windows-11-inspired Processes Heatmap view with grouped Apps & expandable helpers.
public struct ProcessesHeatmapView: View {
    @Bindable var store: TelemetryStore
    @State private var selectedPID: pid_t?
    @State private var expandedAppIDs: Set<String> = []
    @State private var showAppsGroup = true
    @State private var showBackgroundGroup = true
    @State private var showSystemGroup = false
    @State private var sortColumn: ProcessSortColumn = .cpu
    @State private var sortAscending = false

    public enum ProcessSortColumn: String, CaseIterable {
        case name = "Name"
        case cpu = "CPU"
        case memory = "Memory"
        case disk = "Disk"

        /// Strict ordering for the current column. Ties fall back to the PID so that idle rows keep their place.
        func precedes(_ lhs: ProcessNode, _ rhs: ProcessNode, ascending: Bool) -> Bool {
            let result: ComparisonResult
            switch self {
            case .name:
                result = lhs.name.localizedCaseInsensitiveCompare(rhs.name)
            case .cpu:
                result = Self.compare(lhs.cpuPercent, rhs.cpuPercent)
            case .memory:
                result = Self.compare(lhs.memoryBytes, rhs.memoryBytes)
            case .disk:
                result = Self.compare(lhs.totalDiskBytesPerSec, rhs.totalDiskBytesPerSec)
            }
            guard result != .orderedSame else { return lhs.pid < rhs.pid }
            return result == (ascending ? .orderedAscending : .orderedDescending)
        }

        private static func compare<Value: Comparable>(_ lhs: Value, _ rhs: Value) -> ComparisonResult {
            if lhs < rhs { return .orderedAscending }
            return lhs > rhs ? .orderedDescending : .orderedSame
        }
    }

    public init(store: TelemetryStore) {
        self.store = store
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text(store.t("Processes"))
                    .font(.system(size: 16, weight: .bold))
                Text(store.tf("%d processes · %d threads", store.processSnapshot.totalProcessCount, store.processSnapshot.totalThreadCount))
                    .font(.system(size: 11.5).monospacedDigit())
                    .foregroundStyle(.secondary)
                Spacer()

                if let error = store.lastErrorMessage {
                    Text(error)
                        .font(.system(size: 11))
                        .foregroundStyle(PulseTheme.memoryRed)
                        .lineLimit(1)
                }

                Button(store.t("Inspect")) {
                    guard let pid = selectedPID,
                          let node = store.processSnapshot.flatProcesses.first(where: { $0.pid == pid }) else { return }
                    Task { await store.inspect(node: node) }
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .disabled(selectedPID == nil)

                Button(store.t("End Task")) {
                    guard let pid = selectedPID else { return }
                    Task { await store.performProcessAction(.terminate, pid: pid) }
                }
                .buttonStyle(.borderedProminent)
                .tint(PulseTheme.memoryRed)
                .controlSize(.small)
                .disabled(selectedPID == nil)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color.primary.opacity(0.02))

            Divider()

            HStack(spacing: 0) {
                sortableHeader(store.t("Name"), column: .name, alignment: .leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.leading, 12)
                Text(store.t("Arch"))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 72, alignment: .center)
                sortableHeader(store.t("CPU"), column: .cpu, alignment: .trailing)
                    .frame(width: 84, alignment: .trailing)
                sortableHeader(store.t("Memory"), column: .memory, alignment: .trailing)
                    .frame(width: 96, alignment: .trailing)
                sortableHeader(store.t("Disk"), column: .disk, alignment: .trailing)
                    .frame(width: 96, alignment: .trailing)
            }
            .padding(.vertical, 7)
            .padding(.trailing, 12)
            .background(Color.primary.opacity(0.03))

            Divider()

            ScrollView {
                LazyVStack(spacing: 0) {
                    let apps = filteredAndSorted(store.processSnapshot.groupedApps)
                    groupHeader(title: "\(store.t("Apps")) (\(apps.count))", isExpanded: $showAppsGroup)
                    if showAppsGroup {
                        ForEach(apps) { app in
                            processRow(app, isChild: false)
                            if expandedAppIDs.contains(app.id) {
                                ForEach(app.children) { child in
                                    processRow(child, isChild: true)
                                }
                            }
                        }
                    }

                    let background = filteredAndSorted(store.processSnapshot.backgroundProcesses)
                    groupHeader(title: "\(store.t("Background Processes")) (\(background.count))", isExpanded: $showBackgroundGroup)
                    if showBackgroundGroup {
                        ForEach(background) { proc in
                            processRow(proc, isChild: false)
                        }
                    }

                    let system = filteredAndSorted(store.processSnapshot.systemProcesses)
                    groupHeader(title: "\(store.t("macOS System")) (\(system.count))", isExpanded: $showSystemGroup)
                    if showSystemGroup {
                        ForEach(system) { proc in
                            processRow(proc, isChild: false)
                        }
                    }
                }
            }
        }
    }

    private func sortableHeader(_ title: String, column: ProcessSortColumn, alignment: Alignment) -> some View {
        Button {
            if sortColumn == column {
                sortAscending.toggle()
            } else {
                sortColumn = column
                sortAscending = (column == .name)
            }
        } label: {
            HStack(spacing: 3) {
                if sortColumn == column {
                    Image(systemName: sortAscending ? "chevron.up" : "chevron.down")
                        .font(.system(size: 9, weight: .bold))
                }
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
            }
            .foregroundStyle(sortColumn == column ? .primary : .secondary)
            .frame(maxWidth: .infinity, alignment: alignment)
        }
        .buttonStyle(.plain)
    }

    private func groupHeader(title: String, isExpanded: Binding<Bool>) -> some View {
        Button {
            isExpanded.wrappedValue.toggle()
        } label: {
            HStack(spacing: 6) {
                Image(systemName: isExpanded.wrappedValue ? "chevron.down" : "chevron.right")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 14)
                Text(title)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.secondary)
                Spacer()
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Color.primary.opacity(0.025))
        }
        .buttonStyle(.plain)
    }

    private func processRow(_ node: ProcessNode, isChild: Bool) -> some View {
        let isSelected = selectedPID == node.pid
        let hasChildren = !node.children.isEmpty
        let isExpanded = expandedAppIDs.contains(node.id)

        return HStack(spacing: 0) {
            HStack(spacing: 7) {
                if isChild {
                    Spacer().frame(width: 24)
                } else if hasChildren {
                    Button {
                        if isExpanded {
                            expandedAppIDs.remove(node.id)
                        } else {
                            expandedAppIDs.insert(node.id)
                        }
                    } label: {
                        Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 9.5, weight: .semibold))
                            .foregroundStyle(.secondary)
                            .frame(width: 14, height: 14)
                    }
                    .buttonStyle(.plain)
                } else {
                    Spacer().frame(width: 14)
                }

                Image(nsImage: store.icon(forAppURL: node.bundleURL, fallbackPath: node.executablePath))
                    .resizable()
                    .frame(width: 17, height: 17)

                Text(hasChildren ? "\(node.name) (\(node.processCount))" : node.name)
                    .font(.system(size: 12.5, weight: isChild ? .regular : .medium))
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.leading, 10)
            .padding(.trailing, 8)

            ArchitectureBadge(architecture: node.architecture)
                .frame(width: 72, alignment: .center)

            Text(node.isRestricted ? "—" : String(format: "%.1f%%", node.cpuPercent))
                .font(.system(size: 12).monospacedDigit())
                .frame(width: 84, height: 28, alignment: .trailing)
                .padding(.trailing, 8)
                .background(PulseTheme.cpuHeatmap(percent: node.cpuPercent))

            Text(node.isRestricted ? "—" : TelemetryFormatters.bytes(node.memoryBytes))
                .font(.system(size: 12).monospacedDigit())
                .frame(width: 96, height: 28, alignment: .trailing)
                .padding(.trailing, 8)
                .background(PulseTheme.memoryHeatmap(bytes: node.memoryBytes, totalBytes: store.hardwareProfile.totalMemoryBytes))

            Text(node.isRestricted ? "—" : TelemetryFormatters.bytesPerSecond(node.totalDiskBytesPerSec))
                .font(.system(size: 12).monospacedDigit())
                .frame(width: 96, height: 28, alignment: .trailing)
                .padding(.trailing, 12)
                .background(PulseTheme.diskHeatmap(bytesPerSec: node.totalDiskBytesPerSec))
        }
        .background(isSelected ? Color.accentColor.opacity(0.24) : Color.clear)
        .contentShape(Rectangle())
        .onTapGesture {
            selectedPID = node.pid
        }
        .contextMenu {
            Button(store.t("Inspect Open Files & Sockets")) {
                Task { await store.inspect(node: node) }
            }
            Divider()
            Button(store.t("End Task (SIGTERM)")) {
                Task { await store.performProcessAction(.terminate, pid: node.pid) }
            }
            Button(store.t("Force Quit (SIGKILL)")) {
                Task { await store.performProcessAction(.forceTerminate, pid: node.pid) }
            }
            Divider()
            Button(store.t("Suspend (SIGSTOP)")) {
                Task { await store.performProcessAction(.suspend, pid: node.pid) }
            }
            // Suspending PulseTask itself would leave no way to resume it from here.
            .disabled(node.pid == ProcessInfo.processInfo.processIdentifier)
            Button(store.t("Resume (SIGCONT)")) {
                Task { await store.performProcessAction(.resume, pid: node.pid) }
            }
            Divider()
            if let path = node.executablePath {
                Button(store.t("Reveal in Finder")) {
                    WorkspaceAppCollector.revealInFinder(url: node.bundleURL ?? URL(fileURLWithPath: path))
                }
                Button(store.t("Copy Executable Path")) {
                    NSPasteboard.general.clearContents()
                    NSPasteboard.general.setString(path, forType: .string)
                }
            }
            Button(store.tf("Copy PID (%d)", node.pid)) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString("\(node.pid)", forType: .string)
            }
        }
    }

    private func filteredAndSorted(_ nodes: [ProcessNode]) -> [ProcessNode] {
        let query = store.searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let filtered: [ProcessNode]
        if query.isEmpty {
            filtered = nodes
        } else {
            filtered = nodes.filter { node in
                node.name.lowercased().contains(query) ||
                "\(node.pid)".contains(query) ||
                node.children.contains { $0.name.lowercased().contains(query) }
            }
        }

        return filtered.sorted { sortColumn.precedes($0, $1, ascending: sortAscending) }
    }
}
