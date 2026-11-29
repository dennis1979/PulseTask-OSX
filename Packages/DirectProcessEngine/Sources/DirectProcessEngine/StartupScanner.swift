import AppleSiliconTelemetry
import Foundation

public enum StartupScanner {
    public static func scanAll() -> [StartupEntry] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        let locations: [(URL, LaunchDomain)] = [
            (home.appendingPathComponent("Library/LaunchAgents"), .userAgent),
            (URL(fileURLWithPath: "/Library/LaunchAgents"), .globalAgent),
            (URL(fileURLWithPath: "/Library/LaunchDaemons"), .globalDaemon)
        ]

        var entries: [StartupEntry] = []
        let fm = FileManager.default

        for (directory, domain) in locations {
            guard let files = try? fm.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: nil,
                options: [.skipsHiddenFiles]
            ) else {
                continue
            }

            for fileURL in files where fileURL.pathExtension == "plist" {
                guard let data = try? Data(contentsOf: fileURL),
                      let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else {
                    continue
                }

                let label = (plist["Label"] as? String) ?? fileURL.deletingPathExtension().lastPathComponent
                let program: String
                if let prog = plist["Program"] as? String {
                    program = prog
                } else if let args = plist["ProgramArguments"] as? [String], let first = args.first {
                    program = first
                } else {
                    program = fileURL.lastPathComponent
                }

                let runAtLoad = plist["RunAtLoad"] as? Bool ?? false
                let disabled = plist["Disabled"] as? Bool ?? false

                entries.append(
                    StartupEntry(
                        label: label,
                        program: program,
                        domain: domain,
                        plistURL: fileURL,
                        runAtLoad: runAtLoad,
                        isDisabled: disabled
                    )
                )
            }
        }

        return entries.sorted { $0.label.localizedCaseInsensitiveCompare($1.label) == .orderedAscending }
    }
}
