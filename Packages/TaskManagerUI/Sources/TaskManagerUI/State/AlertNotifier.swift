import Foundation
import UserNotifications

public enum AlertPermission: Sendable, Equatable {
    case notDetermined
    case granted
    case denied
}

/// Delivers alerts outside the app. Injected, so that tests and previews never touch the notification center.
@MainActor
public protocol AlertNotifying: AnyObject {
    func permission() async -> AlertPermission
    func requestPermission() async -> AlertPermission
    func post(title: String, message: String) async
}

/// Requires a real app bundle: `UNUserNotificationCenter.current()` traps without one.
@MainActor
public final class SystemAlertNotifier: NSObject, AlertNotifying, UNUserNotificationCenterDelegate {
    public override init() {
        super.init()
        UNUserNotificationCenter.current().delegate = self
    }

    public func permission() async -> AlertPermission {
        await Self.currentPermission()
    }

    /// Nonisolated, because older SDKs don't mark `UNNotificationSettings` as sendable, so it can't reach the main actor.
    private nonisolated static func currentPermission() async -> AlertPermission {
        switch await UNUserNotificationCenter.current().notificationSettings().authorizationStatus {
        case .notDetermined: return .notDetermined
        case .denied: return .denied
        default: return .granted
        }
    }

    public func requestPermission() async -> AlertPermission {
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound])
        return await permission()
    }

    public func post(title: String, message: String) async {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = message
        content.sound = .default
        try? await UNUserNotificationCenter.current().add(
            UNNotificationRequest(identifier: UUID().uuidString, content: content, trigger: nil)
        )
    }

    /// Without this, macOS hides notifications while PulseTask is the active app.
    public nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification
    ) async -> UNNotificationPresentationOptions {
        [.banner, .list, .sound]
    }
}
