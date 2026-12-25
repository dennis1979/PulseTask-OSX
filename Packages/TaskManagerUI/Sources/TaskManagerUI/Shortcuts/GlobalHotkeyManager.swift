import Carbon
import Foundation

/// Accessibility-permission-free global hotkey manager powered by Carbon `RegisterEventHotKey`.
@MainActor
public final class GlobalHotkeyManager {
    private static let signature: OSType = 0x504C_5354 // 'PLST'
    private static let hotKeyIDValue: UInt32 = 1

    nonisolated(unsafe) private var eventHandlerRef: EventHandlerRef?
    nonisolated(unsafe) private var hotKeyRef: EventHotKeyRef?
    private var registeredShortcut: GlobalShortcut?
    public var onTrigger: (() -> Void)?

    typealias Registrar = (GlobalShortcut) -> (status: OSStatus, ref: EventHotKeyRef?)
    private let registerHotKey: Registrar
    private let unregisterHotKey: (EventHotKeyRef) -> Void

    public convenience init(onTrigger: (() -> Void)? = nil) {
        self.init(
            onTrigger: onTrigger,
            registerHotKey: Self.registerWithCarbon,
            unregisterHotKey: { UnregisterEventHotKey($0) }
        )
    }

    init(
        onTrigger: (() -> Void)?,
        registerHotKey: @escaping Registrar,
        unregisterHotKey: @escaping (EventHotKeyRef) -> Void
    ) {
        self.onTrigger = onTrigger
        self.registerHotKey = registerHotKey
        self.unregisterHotKey = unregisterHotKey
        installHandler()
    }

    deinit {
        if let hotKeyRef {
            UnregisterEventHotKey(hotKeyRef)
        }
        if let eventHandlerRef {
            RemoveEventHandler(eventHandlerRef)
        }
    }

    @discardableResult
    public func register(_ shortcut: GlobalShortcut?) -> ShortcutConflictStatus {
        guard let shortcut else {
            unregister()
            return .none
        }

        // A rejected shortcut must leave the current registration working.
        let precheck = ShortcutConflictChecker.check(shortcut)
        if precheck == .systemReserved {
            return .systemReserved
        }
        // Carbon refuses to register the same combination twice, so keep the existing registration.
        if hotKeyRef != nil && registeredShortcut == shortcut {
            return precheck
        }

        let (status, ref) = registerHotKey(shortcut)
        guard status == noErr, let ref else {
            return .registrationFailed(status)
        }

        unregister()
        hotKeyRef = ref
        registeredShortcut = shortcut
        return precheck
    }

    private static func registerWithCarbon(_ shortcut: GlobalShortcut) -> (status: OSStatus, ref: EventHotKeyRef?) {
        var ref: EventHotKeyRef?
        let status = RegisterEventHotKey(
            shortcut.keyCode,
            shortcut.carbonModifiers,
            EventHotKeyID(signature: signature, id: hotKeyIDValue),
            GetApplicationEventTarget(),
            0,
            &ref
        )
        return (status, ref)
    }

    public func unregister() {
        if let existing = hotKeyRef {
            unregisterHotKey(existing)
            hotKeyRef = nil
            registeredShortcut = nil
        }
    }

    private func installHandler() {
        var eventSpec = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let userData = Unmanaged.passUnretained(self).toOpaque()
        let callback: EventHandlerUPP = { _, eventRef, userData in
            guard let eventRef, let userData else { return OSStatus(eventNotHandledErr) }
            var hotKeyID = EventHotKeyID()
            let err = GetEventParameter(
                eventRef,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hotKeyID
            )
            guard err == noErr,
                  hotKeyID.signature == GlobalHotkeyManager.signature,
                  hotKeyID.id == GlobalHotkeyManager.hotKeyIDValue else {
                return OSStatus(eventNotHandledErr)
            }

            let manager = Unmanaged<GlobalHotkeyManager>.fromOpaque(userData).takeUnretainedValue()
            MainActor.assumeIsolated {
                manager.onTrigger?()
            }
            return noErr
        }

        InstallEventHandler(
            GetApplicationEventTarget(),
            callback,
            1,
            &eventSpec,
            userData,
            &eventHandlerRef
        )
    }
}
