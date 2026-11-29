import AppleSiliconTelemetry
import SwiftUI
import TaskManagerUI

/// Mac App Store Edition entry point.
/// Strictly App Sandboxed; DirectProcessEngine is excluded at the Xcode Target level.
@main
struct PulseTaskMASApp: App {
    @NSApplicationDelegateAdaptor(PulseTaskAppDelegate.self) private var appDelegate
    @State private var store = TelemetryStore(
        capabilities: .macAppStore,
        processProvider: nil
    )

    var body: some Scene {
        PulseTaskRootScenes(store: store, appDelegate: appDelegate)
    }
}
