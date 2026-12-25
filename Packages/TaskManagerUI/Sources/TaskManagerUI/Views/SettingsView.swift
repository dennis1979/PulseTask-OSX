import AppleSiliconTelemetry
import SwiftUI

public struct SettingsView: View {
    @Bindable var store: TelemetryStore

    public init(store: TelemetryStore) {
        self.store = store
    }

    public var body: some View {
        TabView {
            generalTab
                .tabItem { Label(store.t("General"), systemImage: "gearshape") }

            menuBarTab
                .tabItem { Label(store.t("Menu Bar"), systemImage: "menubar.rectangle") }

            alertsTab
                .tabItem { Label(store.t("Alerts"), systemImage: "bell.badge") }
        }
        .frame(width: 520, height: 430)
    }

    private var generalTab: some View {
        Form {
            Section(store.t("Global Shortcut")) {
                ShortcutRecorderRow(store: store)
            }

            Picker(store.t("Language"), selection: $store.appLanguage) {
                ForEach(AppLanguage.allCases) { lang in
                    Text(lang == .system ? store.t("System Default") : lang.displayName).tag(lang)
                }
            }

            Picker(store.t("Update Speed"), selection: $store.refreshInterval) {
                ForEach(RefreshInterval.allCases) { rate in
                    Text(store.t(rate.label)).tag(rate)
                }
            }

            Picker(store.t("Appearance"), selection: $store.appearanceMode) {
                ForEach(AppearanceMode.allCases) { mode in
                    Text(store.t(mode.rawValue)).tag(mode)
                }
            }

            Toggle(store.t("Always on Top"), isOn: $store.isAlwaysOnTop)

            Section(store.t("Edition")) {
                LabeledContent(store.t("Build"), value: store.t(store.capabilities.editionName))
                LabeledContent(store.t("Chip"), value: store.hardwareProfile.chipName)
                LabeledContent(store.t("Architecture"), value: "Apple Silicon (arm64)")
            }
        }
        .formStyle(.grouped)
    }

    private var menuBarTab: some View {
        Form {
            Section(store.t("Menu Bar Live Monitor")) {
                Toggle(store.t("Show Menu Bar Live Monitor"), isOn: $store.isMenuBarMonitorEnabled)
            }

            Section(store.t("Visible Menu Bar Metrics")) {
                Toggle(store.t("Show CPU Utilization (%)"), isOn: $store.showMenuBarCPU)
                Toggle(store.t("Show Unified Memory (%)"), isOn: $store.showMenuBarMemory)
                Toggle(store.t("Show Apple GPU (%)"), isOn: $store.showMenuBarGPU)
                Toggle(store.t("Show Network Speed"), isOn: $store.showMenuBarNetwork)
            }
            .disabled(!store.isMenuBarMonitorEnabled)
        }
        .formStyle(.grouped)
    }

    private var alertsTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            Form {
                Toggle(store.t("Alert on Memory Pressure Warning / Critical"), isOn: $store.alertsEnabled)
                Toggle(store.t("Alert on Serious / Critical Thermal Throttling"), isOn: $store.thermalAlertsEnabled)
            }
            .formStyle(.grouped)
            .frame(height: 110)

            if store.alertPermission == .denied && (store.alertsEnabled || store.thermalAlertsEnabled) {
                HStack(spacing: 8) {
                    Image(systemName: "bell.slash.fill")
                        .foregroundStyle(PulseTheme.memoryAmber)
                    Text(store.t("Notifications are off for PulseTask, so alerts only appear in the list below."))
                        .font(.system(size: 11))
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button(store.t("Open System Settings")) {
                        if let url = URL(string: "x-apple.systempreferences:com.apple.Notifications-Settings.extension") {
                            NSWorkspace.shared.open(url)
                        }
                    }
                    .controlSize(.small)
                }
                .padding(.horizontal, 18)
            }

            HStack {
                Text(store.tf("Recent Alerts (%d)", store.alertEvents.count))
                    .font(.system(size: 12.5, weight: .semibold))
                Spacer()
                if !store.alertEvents.isEmpty {
                    Button(store.t("Clear")) {
                        store.alertEvents.removeAll()
                    }
                    .buttonStyle(.borderless)
                    .controlSize(.small)
                }
            }
            .padding(.horizontal, 18)

            if store.alertEvents.isEmpty {
                Text(store.t("No pressure or thermal anomalies detected during this session."))
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 18)
                Spacer()
            } else {
                List(store.alertEvents) { event in
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: event.isCritical ? "exclamationmark.triangle.fill" : "exclamationmark.circle.fill")
                            .foregroundStyle(event.isCritical ? PulseTheme.memoryRed : PulseTheme.memoryAmber)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(event.title)
                                .font(.system(size: 12, weight: .semibold))
                            Text(event.message)
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(event.timestamp, style: .time)
                            .font(.system(size: 10.5).monospacedDigit())
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
        .task { await store.refreshAlertPermission() }
        // The user may have just changed the permission in System Settings.
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
            Task { await store.refreshAlertPermission() }
        }
    }
}
