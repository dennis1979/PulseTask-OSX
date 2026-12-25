import AppleSiliconTelemetry
import Foundation

public enum LaunchdServiceError: LocalizedError, Sendable {
    case commandFailed(String)

    public var errorDescription: String? {
        switch self {
        case .commandFailed(let message):
            return message
        }
    }
}

/// On-demand `launchd` service lister and user-domain controller (never called in the 1Hz loop).
public enum LaunchdServiceCollector {
    public static func listServices() -> [LaunchdServiceInfo] {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        process.arguments = ["list"]

        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
            let data = pipe.fileHandleForReading.readDataToEndOfFile()
            process.waitUntilExit()
            guard let output = String(data: data, encoding: .utf8) else { return [] }
            return parseLaunchctlList(output)
        } catch {
            return []
        }
    }

    public static func controlService(label: String, start: Bool) throws {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/bin/launchctl")
        process.arguments = [start ? "start" : "stop", label]

        let errPipe = Pipe()
        process.standardOutput = FileHandle.nullDevice
        process.standardError = errPipe

        try process.run()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()

        if process.terminationStatus != 0 {
            let msg = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines)
            throw LaunchdServiceError.commandFailed(
                (msg?.isEmpty == false ? msg! : "launchctl exited with status \(process.terminationStatus)")
            )
        }
    }

    static func parseLaunchctlList(_ output: String) -> [LaunchdServiceInfo] {
        var services: [LaunchdServiceInfo] = []
        let lines = output.split(whereSeparator: \.isNewline)
        for line in lines.dropFirst() {
            let cols = line.split(separator: "\t", maxSplits: 2, omittingEmptySubsequences: false)
            guard cols.count == 3 else { continue }
            let pidStr = String(cols[0]).trimmingCharacters(in: .whitespaces)
            let statusStr = String(cols[1]).trimmingCharacters(in: .whitespaces)
            let label = String(cols[2]).trimmingCharacters(in: .whitespaces)
            guard !label.isEmpty else { continue }

            let pid: pid_t? = (pidStr == "-") ? nil : pid_t(pidStr)
            let status = Int32(statusStr) ?? 0
            services.append(LaunchdServiceInfo(label: label, pid: pid, lastExitStatus: status))
        }

        return services.sorted { lhs, rhs in
            if (lhs.pid != nil) != (rhs.pid != nil) {
                return lhs.pid != nil
            }
            return lhs.label.localizedCaseInsensitiveCompare(rhs.label) == .orderedAscending
        }
    }
}
