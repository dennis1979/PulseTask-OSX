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
                .tabItem { Label("General", systemImage: "gearshape") }

            menuBarTab
                .tabItem { Label("Menu Bar", systemImage: "menubar.rectangle") }

            alertsTab
                .tabItem { Label("Alerts", systemImage: "bell.badge") }
        }
        .frame(width: 480, height: 340)
    }

    private var generalTab: some View {
        Form {
            Picker("Update Speed", selection: $store.refreshInterval) {
                ForEach(RefreshInterval.allCases) { rate in
                    Text(rate.label).tag(rate)
                }
            }

            Picker("Appearance", selection: $store.appearanceMode) {
                ForEach(AppearanceMode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }

            Toggle("Always on Top", isOn: $store.isAlwaysOnTop)

            Section("Edition") {
                LabeledContent("Build", value: store.capabilities.editionName)
                LabeledContent("Chip", value: store.hardwareProfile.chipName)
                LabeledContent("Architecture", value: "Apple Silicon (arm64)")
            }
        }
        .formStyle(.grouped)
    }

    private var menuBarTab: some View {
        Form {
            Section("Visible Menu Bar Metrics") {
                Toggle("Show CPU Utilization (%)", isOn: $store.showMenuBarCPU)
                Toggle("Show Unified Memory (%)", isOn: $store.showMenuBarMemory)
                Toggle("Show Apple GPU (%)", isOn: $store.showMenuBarGPU)
                Toggle("Show Network Speed", isOn: $store.showMenuBarNetwork)
            }
        }
        .formStyle(.grouped)
    }

    private var alertsTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            Form {
                Toggle("Alert on Memory Pressure Warning / Critical", isOn: $store.alertsEnabled)
                Toggle("Alert on Serious / Critical Thermal Throttling", isOn: $store.thermalAlertsEnabled)
            }
            .formStyle(.grouped)
            .frame(height: 110)

            HStack {
                Text("Recent Alerts (\(store.alertEvents.count))")
                    .font(.system(size: 12.5, weight: .semibold))
                Spacer()
                if !store.alertEvents.isEmpty {
                    Button("Clear") {
                        store.alertEvents.removeAll()
                    }
                    .buttonStyle(.borderless)
                    .controlSize(.small)
                }
            }
            .padding(.horizontal, 18)

            if store.alertEvents.isEmpty {
                Text("No pressure or thermal anomalies detected during this session.")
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
    }
}
