import AppleSiliconTelemetry
import Darwin
import Foundation
import Testing
@testable import DirectProcessEngine

@Suite("DirectProcessEngine Tests")
struct DirectProcessEngineTests {
    @Test("DirectProcessCollector enumerates running processes including self")
    func enumeratesProcesses() async throws {
        let collector = DirectProcessCollector()
        _ = await collector.sampleProcesses(workspaceApps: [])
        try await Task.sleep(for: .milliseconds(200))
        let snapshot = await collector.sampleProcesses(workspaceApps: [])

        #expect(snapshot.totalProcessCount > 0)
        #expect(snapshot.totalThreadCount > 0)
        #expect(!snapshot.flatProcesses.isEmpty)
    }

    @Test("DirectProcessCollector lists processes owned by other users without metrics")
    func listsSystemProcesses() async throws {
        let collector = DirectProcessCollector()
        let snapshot = await collector.sampleProcesses(workspaceApps: [])

        let launchd = try #require(snapshot.flatProcesses.first { $0.pid == 1 })
        #expect(launchd.name == "launchd")
        #expect(launchd.isRestricted == (getuid() != 0))

        let current = try #require(snapshot.flatProcesses.first { $0.pid == getpid() })
        #expect(!current.isRestricted)
        #expect(current.memoryBytes > 0)
        #expect(await collector.processCount() > 0)
    }

    @Test("An action is refused when the PID no longer belongs to the chosen process")
    func refusesReusedPID() async throws {
        let child = Process()
        child.executableURL = URL(fileURLWithPath: "/bin/sleep")
        child.arguments = ["30"]
        try child.run()
        defer { if child.isRunning { child.terminate() } }

        let pid = child.processIdentifier
        let collector = DirectProcessCollector()
        let snapshot = await collector.sampleProcesses(workspaceApps: [])
        let node = try #require(snapshot.flatProcesses.first { $0.pid == pid })
        let startTime = try #require(node.startTime)

        for action in [ProcessAction.terminate, .forceTerminate, .suspend] {
            await #expect(throws: DirectProcessError.self) {
                try await collector.performAction(action, pid: pid, startTime: startTime - 1)
            }
        }
        #expect(child.isRunning)

        try await collector.performAction(.terminate, pid: pid, startTime: startTime)
        child.waitUntilExit()
        #expect(child.terminationReason == .uncaughtSignal)
        #expect(child.terminationStatus == SIGTERM)
    }

    @Test("DirectProcessCollector safely handles duplicate and invalid (-1) workspace app PIDs")
    func handlesInvalidWorkspaceAppPIDs() async {
        let collector = DirectProcessCollector()
        let invalidApps = [
            WorkspaceAppInfo(pid: -1, bundleIdentifier: "com.test.a", name: "Ghost A", architecture: .appleSilicon, isActive: false, isHidden: false, isRegularApp: true, launchDate: nil, bundleURL: nil, executableURL: nil),
            WorkspaceAppInfo(pid: -1, bundleIdentifier: "com.test.b", name: "Ghost B", architecture: .appleSilicon, isActive: false, isHidden: false, isRegularApp: true, launchDate: nil, bundleURL: nil, executableURL: nil),
            WorkspaceAppInfo(pid: getpid(), bundleIdentifier: "com.test.self1", name: "Self 1", architecture: .appleSilicon, isActive: true, isHidden: false, isRegularApp: true, launchDate: nil, bundleURL: nil, executableURL: nil),
            WorkspaceAppInfo(pid: getpid(), bundleIdentifier: "com.test.self2", name: "Self 2", architecture: .appleSilicon, isActive: true, isHidden: false, isRegularApp: true, launchDate: nil, bundleURL: nil, executableURL: nil)
        ]
        let snapshot = await collector.sampleProcesses(workspaceApps: invalidApps)
        #expect(snapshot.totalProcessCount > 0)
    }

    @Test("ProcessInspectorCollector inspects current process arguments and open files")
    func inspectsCurrentProcess() {
        let details = ProcessInspectorCollector.inspect(pid: getpid())
        #expect(details.pid == getpid())
        #expect(!details.arguments.isEmpty)
    }

    @Test("LaunchdServiceCollector parses launchctl tabular output cleanly")
    func parsesLaunchctlOutput() {
        let sample = """
        PID\tStatus\tLabel
        421\t0\tcom.apple.Finder
        -\t0\tcom.example.idle.agent
        -\t78\tcom.example.failed.agent
        """
        let parsed = LaunchdServiceCollector.parseLaunchctlList(sample)
        #expect(parsed.count == 3)
        #expect(parsed[0].label == "com.apple.Finder")
        #expect(parsed[0].state == .running)
        #expect(parsed.first(where: { $0.label == "com.example.idle.agent" })?.state == .loaded)
        #expect(parsed.first(where: { $0.label == "com.example.failed.agent" })?.state == .error)
    }
}
