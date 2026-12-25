import AppleSiliconTelemetry
import SwiftUI

/// Direct Edition `launchd` Services tab (equivalent to Windows Task Manager Services).
public struct ServicesView: View {
    @Bindable var store: TelemetryStore
    @State private var runningOnly = false
    @State private var selectedLabel: String?

    public init(store: TelemetryStore) {
        self.store = store
    }

    private var filtered: [LaunchdServiceInfo] {
        let q = store.searchText.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        return store.launchdServices.filter { item in
            if runningOnly && item.state != .running { return false }
            if !q.isEmpty {
                let matchLabel = item.label.lowercased().contains(q)
                let matchPID = item.pid.map { "\($0)".contains(q) } ?? false
                return matchLabel || matchPID
            }
            return true
        }
    }

    public var body: some View {
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Text(store.tf("Services (launchd) (%d)", filtered.count))
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                if let error = store.lastErrorMessage {
                    Text(error)
                        .font(.system(size: 11))
                        .foregroundStyle(PulseTheme.memoryRed)
                        .lineLimit(1)
                }
                Toggle(store.t("Running Only"), isOn: $runningOnly)
                    .toggleStyle(.checkbox)

                Button {
                    Task { await store.refreshLaunchdServices() }
                } label: {
                    Label(store.t("Refresh"), systemImage: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)
            .background(Color.primary.opacity(0.02))

            Divider()

            Table(filtered, selection: $selectedLabel) {
                TableColumn(store.t("Label")) { item in
                    Text(item.label)
                        .font(.system(size: 12, weight: .medium))
                }
                .width(min: 240, ideal: 340)

                TableColumn("PID") { item in
                    Text(item.pid.map { "\($0)" } ?? "—")
                        .font(.system(size: 12).monospacedDigit())
                        .foregroundStyle(item.pid == nil ? .secondary : .primary)
                }
                .width(72)

                TableColumn(store.t("Status")) { item in
                    let color = statusColor(item.state)
                    Text(store.t(item.state.rawValue))
                        .font(.system(size: 11, weight: .semibold))
                        .padding(.horizontal, 8)
                        .padding(.vertical, 2)
                        .background(color.opacity(0.20), in: Capsule())
                        .foregroundStyle(color)
                }
                .width(92)

                TableColumn(store.t("Exit Code")) { item in
                    Text("\(item.lastExitStatus)")
                        .font(.system(size: 12).monospacedDigit())
                        .foregroundStyle(item.lastExitStatus == 0 ? .secondary : PulseTheme.memoryRed)
                }
                .width(72)

                TableColumn(store.t("Actions")) { item in
                    HStack(spacing: 6) {
                        if item.state == .running {
                            Button(store.t("Stop")) {
                                Task { await store.controlLaunchdService(label: item.label, start: false) }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                        } else {
                            Button(store.t("Start")) {
                                Task { await store.controlLaunchdService(label: item.label, start: true) }
                            }
                            .buttonStyle(.bordered)
                            .controlSize(.mini)
                        }
                    }
                }
                .width(80)
            }
        }
        .onAppear {
            if store.launchdServices.isEmpty {
                Task { await store.refreshLaunchdServices() }
            }
        }
    }

    private func statusColor(_ state: LaunchdServiceState) -> Color {
        switch state {
        case .running: return PulseTheme.memoryGreen
        case .loaded: return .secondary
        case .error: return PulseTheme.memoryRed
        }
    }
}

/// Process Inspector sheet displaying executable arguments, open files, and TCP/UDP sockets.
public struct ProcessInspectorSheet: View {
    @Bindable var store: TelemetryStore
    public let node: ProcessNode
    @State private var selectedSection: InspectorSection = .sockets

    enum InspectorSection: String, CaseIterable, Identifiable {
        case sockets = "Network Sockets"
        case openFiles = "Open Files"
        case arguments = "Arguments"
        var id: String { rawValue }
    }

    public init(store: TelemetryStore, node: ProcessNode) {
        self.store = store
        self.node = node
    }

    public var body: some View {
        let details = store.inspectionDetails
        VStack(spacing: 0) {
            HStack(spacing: 12) {
                Image(nsImage: store.icon(forAppURL: node.bundleURL, fallbackPath: node.executablePath))
                    .resizable()
                    .frame(width: 28, height: 28)

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 6) {
                        Text(node.name)
                            .font(.system(size: 15, weight: .bold))
                        ArchitectureBadge(architecture: node.architecture)
                    }
                    Text(store.tfPlain("PID %d · PPID %d · User: %@ · %d threads", node.pid, node.ppid, node.user, node.threadCount))
                        .font(.system(size: 11.5).monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                Spacer()

                Button {
                    Task { await store.inspect(node: node) }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.bordered)
                .controlSize(.small)
                .help(store.t("Refresh Inspector"))

                Button(store.t("Done")) {
                    store.inspectedProcess = nil
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
            .padding(16)
            .background(Color.primary.opacity(0.03))

            Divider()

            HStack {
                Picker("Section", selection: $selectedSection) {
                    Text(store.tf("Sockets (%d)", details?.sockets.count ?? 0)).tag(InspectorSection.sockets)
                    Text(store.tf("Open Files (%d)", details?.openFiles.count ?? 0)).tag(InspectorSection.openFiles)
                    Text(store.tf("Arguments (%d)", details?.arguments.count ?? 0)).tag(InspectorSection.arguments)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 10)

            Divider()

            Group {
                if let details {
                    switch selectedSection {
                    case .sockets:
                        if details.sockets.isEmpty {
                            ContentUnavailableView(
                                store.t("No Active Network Sockets"),
                                systemImage: "network.slash",
                                description: Text(store.t("This process has no readable TCP/UDP sockets (or requires elevated permissions)."))
                            )
                        } else {
                            Table(details.sockets) {
                                TableColumn(store.t("Proto")) { s in
                                    Text(s.protocolName).font(.system(size: 11.5, weight: .semibold))
                                }
                                .width(60)
                                TableColumn(store.t("Local Address")) { s in
                                    Text(s.localAddress).font(.system(size: 11.5).monospacedDigit())
                                }
                                TableColumn(store.t("Remote Address")) { s in
                                    Text(s.remoteAddress).font(.system(size: 11.5).monospacedDigit())
                                }
                                TableColumn(store.t("State")) { s in
                                    Text(s.state)
                                        .font(.system(size: 11, weight: .medium))
                                        .foregroundStyle(s.state == "ESTABLISHED" || s.state == "LISTEN" ? PulseTheme.memoryGreen : .secondary)
                                }
                                .width(105)
                            }
                        }

                    case .openFiles:
                        if details.openFiles.isEmpty {
                            ContentUnavailableView(
                                store.t("No Readable Open Files"),
                                systemImage: "doc.text.magnifyingglass",
                                description: Text(store.tfPlain("No vnode file descriptors returned for PID %d.", node.pid))
                            )
                        } else {
                            List(details.openFiles, id: \.self) { path in
                                HStack {
                                    Text(path)
                                        .font(.system(size: 11.5).monospaced())
                                        .lineLimit(1)
                                        .truncationMode(.middle)
                                    Spacer()
                                    Button {
                                        WorkspaceAppCollector.revealInFinder(url: URL(fileURLWithPath: path))
                                    } label: {
                                        Image(systemName: "folder")
                                    }
                                    .buttonStyle(.borderless)
                                }
                            }
                        }

                    case .arguments:
                        if details.arguments.isEmpty {
                            ContentUnavailableView(
                                store.t("Arguments Unavailable"),
                                systemImage: "terminal",
                                description: Text(store.tfPlain("Could not read KERN_PROCARGS2 for PID %d.", node.pid))
                            )
                        } else {
                            ScrollView {
                                VStack(alignment: .leading, spacing: 8) {
                                    ForEach(Array(details.arguments.enumerated()), id: \.offset) { idx, arg in
                                        HStack(alignment: .top, spacing: 8) {
                                            Text("[\(idx)]")
                                                .font(.system(size: 11).monospacedDigit())
                                                .foregroundStyle(.secondary)
                                                .frame(width: 34, alignment: .trailing)
                                            Text(arg)
                                                .font(.system(size: 12).monospaced())
                                                .textSelection(.enabled)
                                        }
                                    }
                                }
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .padding(14)
                            }
                        }
                    }
                } else {
                    ProgressView(store.tfPlain("Inspecting PID %d...", node.pid))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
        }
        .frame(width: 680, height: 460)
    }
}
