import AppKit
import Carbon
import Foundation

public struct GlobalShortcut: Codable, Equatable, Sendable {
    public let keyCode: UInt32
    public let carbonModifiers: UInt32

    public init(keyCode: UInt32, carbonModifiers: UInt32) {
        self.keyCode = keyCode
        self.carbonModifiers = carbonModifiers
    }

    /// Windows Task Manager muscle-memory equivalent on macOS: Control + Shift + Escape (⌃⇧Esc).
    public static let controlShiftEscape = GlobalShortcut(
        keyCode: UInt32(kVK_Escape),
        carbonModifiers: UInt32(controlKey | shiftKey)
    )

    public init?(event: NSEvent) {
        let flags = event.modifierFlags.intersection([.control, .option, .shift, .command])
        // Require at least one primary modifier (Control, Option, or Command) to avoid hijacking normal typing.
        let hasPrimaryModifier = flags.contains(.control) || flags.contains(.option) || flags.contains(.command)
        guard hasPrimaryModifier else { return nil }

        var carbon: UInt32 = 0
        if flags.contains(.control) { carbon |= UInt32(controlKey) }
        if flags.contains(.option) { carbon |= UInt32(optionKey) }
        if flags.contains(.shift) { carbon |= UInt32(shiftKey) }
        if flags.contains(.command) { carbon |= UInt32(cmdKey) }

        self.keyCode = UInt32(event.keyCode)
        self.carbonModifiers = carbon
    }

    public var displayString: String {
        var result = ""
        if (carbonModifiers & UInt32(controlKey)) != 0 { result += "⌃" }
        if (carbonModifiers & UInt32(optionKey)) != 0 { result += "⌥" }
        if (carbonModifiers & UInt32(shiftKey)) != 0 { result += "⇧" }
        if (carbonModifiers & UInt32(cmdKey)) != 0 { result += "⌘" }
        result += Self.keyName(for: keyCode)
        return result
    }

    public static func keyName(for keyCode: UInt32) -> String {
        switch Int(keyCode) {
        case kVK_Escape: return "Esc"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_Space: return "Space"
        case kVK_Delete: return "⌫"
        case kVK_ForwardDelete: return "⌦"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_F1: return "F1"
        case kVK_F2: return "F2"
        case kVK_F3: return "F3"
        case kVK_F4: return "F4"
        case kVK_F5: return "F5"
        case kVK_F6: return "F6"
        case kVK_F7: return "F7"
        case kVK_F8: return "F8"
        case kVK_F9: return "F9"
        case kVK_F10: return "F10"
        case kVK_F11: return "F11"
        case kVK_F12: return "F12"
        case kVK_ANSI_A: return "A"
        case kVK_ANSI_B: return "B"
        case kVK_ANSI_C: return "C"
        case kVK_ANSI_D: return "D"
        case kVK_ANSI_E: return "E"
        case kVK_ANSI_F: return "F"
        case kVK_ANSI_G: return "G"
        case kVK_ANSI_H: return "H"
        case kVK_ANSI_I: return "I"
        case kVK_ANSI_J: return "J"
        case kVK_ANSI_K: return "K"
        case kVK_ANSI_L: return "L"
        case kVK_ANSI_M: return "M"
        case kVK_ANSI_N: return "N"
        case kVK_ANSI_O: return "O"
        case kVK_ANSI_P: return "P"
        case kVK_ANSI_Q: return "Q"
        case kVK_ANSI_R: return "R"
        case kVK_ANSI_S: return "S"
        case kVK_ANSI_T: return "T"
        case kVK_ANSI_U: return "U"
        case kVK_ANSI_V: return "V"
        case kVK_ANSI_W: return "W"
        case kVK_ANSI_X: return "X"
        case kVK_ANSI_Y: return "Y"
        case kVK_ANSI_Z: return "Z"
        case kVK_ANSI_0: return "0"
        case kVK_ANSI_1: return "1"
        case kVK_ANSI_2: return "2"
        case kVK_ANSI_3: return "3"
        case kVK_ANSI_4: return "4"
        case kVK_ANSI_5: return "5"
        case kVK_ANSI_6: return "6"
        case kVK_ANSI_7: return "7"
        case kVK_ANSI_8: return "8"
        case kVK_ANSI_9: return "9"
        case kVK_ANSI_Minus: return "-"
        case kVK_ANSI_Equal: return "="
        case kVK_ANSI_LeftBracket: return "["
        case kVK_ANSI_RightBracket: return "]"
        case kVK_ANSI_Backslash: return "\\"
        case kVK_ANSI_Semicolon: return ";"
        case kVK_ANSI_Quote: return "'"
        case kVK_ANSI_Comma: return ","
        case kVK_ANSI_Period: return "."
        case kVK_ANSI_Slash: return "/"
        case kVK_ANSI_Grave: return "`"
        default: return "Key(\(keyCode))"
        }
    }
}

public enum ShortcutConflictStatus: Equatable, Sendable {
    case none
    case systemReserved
    case systemSymbolicHotKey
    case registrationFailed(Int32)

    public var isConflict: Bool {
        self != .none
    }
}

/// Checks whether a candidate global shortcut collides with macOS reserved shortcuts or enabled symbolic hotkeys.
public enum ShortcutConflictChecker {
    private static let hardReserved: [GlobalShortcut] = [
        GlobalShortcut(keyCode: UInt32(kVK_Escape), carbonModifiers: UInt32(cmdKey | optionKey)), // Force Quit
        GlobalShortcut(keyCode: UInt32(kVK_Tab), carbonModifiers: UInt32(cmdKey)),               // App Switcher
        GlobalShortcut(keyCode: UInt32(kVK_Space), carbonModifiers: UInt32(cmdKey)),             // Spotlight
        GlobalShortcut(keyCode: UInt32(kVK_ANSI_Q), carbonModifiers: UInt32(cmdKey)),            // Quit
        GlobalShortcut(keyCode: UInt32(kVK_ANSI_H), carbonModifiers: UInt32(cmdKey)),            // Hide
        GlobalShortcut(keyCode: UInt32(kVK_ANSI_W), carbonModifiers: UInt32(cmdKey)),            // Close Window
        GlobalShortcut(keyCode: UInt32(kVK_ANSI_M), carbonModifiers: UInt32(cmdKey))             // Minimize
    ]

    public static func check(_ shortcut: GlobalShortcut) -> ShortcutConflictStatus {
        if hardReserved.contains(shortcut) {
            return .systemReserved
        }
        if conflictsWithSymbolicHotKeys(shortcut) {
            return .systemSymbolicHotKey
        }
        return .none
    }

    private static func conflictsWithSymbolicHotKeys(_ shortcut: GlobalShortcut) -> Bool {
        var unmanagedArray: Unmanaged<CFArray>?
        guard CopySymbolicHotKeys(&unmanagedArray) == noErr,
              let hotKeys = unmanagedArray?.takeRetainedValue() as? [[String: Any]] else {
            return false
        }

        let targetCocoaFlags = carbonToNSEventModifierMask(shortcut.carbonModifiers)
        let significantMask: UInt = (
            NSEvent.ModifierFlags.control.rawValue |
            NSEvent.ModifierFlags.option.rawValue |
            NSEvent.ModifierFlags.shift.rawValue |
            NSEvent.ModifierFlags.command.rawValue
        )

        for entry in hotKeys {
            guard let enabled = entry[kHISymbolicHotKeyEnabled] as? Bool, enabled,
                  let keyCode = entry[kHISymbolicHotKeyCode] as? Int,
                  let modifiers = entry[kHISymbolicHotKeyModifiers] as? UInt else {
                continue
            }
            if UInt32(keyCode) == shortcut.keyCode && (modifiers & significantMask) == (targetCocoaFlags & significantMask) {
                return true
            }
        }
        return false
    }

    private static func carbonToNSEventModifierMask(_ carbon: UInt32) -> UInt {
        var flags: NSEvent.ModifierFlags = []
        if (carbon & UInt32(controlKey)) != 0 { flags.insert(.control) }
        if (carbon & UInt32(optionKey)) != 0 { flags.insert(.option) }
        if (carbon & UInt32(shiftKey)) != 0 { flags.insert(.shift) }
        if (carbon & UInt32(cmdKey)) != 0 { flags.insert(.command) }
        return flags.rawValue
    }
}
