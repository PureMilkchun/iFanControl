// Actual AppDelegate timer, curve calculation and FanManager; only hardware is simulated.
final class ZeroLoopCommands: @unchecked Sendable {
    static let shared = ZeroLoopCommands()
    private let lock = NSLock()
    private var values: [(time: Date, rpm: Int)] = []
    var writes: [(time: Date, rpm: Int)] { lock.withLock { values } }
    func execute(_ args: [String]) -> (success: Bool, output: String, error: String) {
        precondition(args.count == 2 && args[0] == "--fan-rpm", "No other external commands are allowed")
        let rpm = Int(args[1])!
        lock.withLock { values.append((Date(), rpm)) }
        return (true, "SIMULATED target \(rpm)", "")
    }
}

@MainActor extension FanManager {
    func seedZeroLoopTest() {
        fanCount = 1
        fans = [FanInfo(index: 0, actualKey: "F0Ac", minRPM: 0, maxRPM: 4900)]
        currentMaxRPM = 4900
        availableTemperatureSensors = [TemperatureSensorDefinition(key: "Tp0f", name: "Simulated CPU")]
        hasProbedHardware = true
        lastSetRPM = 45
    }
}

@MainActor extension AppDelegate {
    func stopZeroLoopTest() {
        controlLoopTimer?.cancel()
        controlLoopTimer = nil
    }
}

extension AppLog {
    func flushZeroLoopTest() { queue.sync {} }
}

@MainActor enum ZeroLoopTest {
    static var temperature = 40.0
    static func sample() {
        BackgroundHardwareReader.shared.replaceSnapshotFromMainThread(
            temperatures: ["Tp0f": temperature],
            fanRPMs: [0: ZeroLoopCommands.shared.writes.last?.rpm ?? 45],
            reason: "isolated zero loop test"
        )
    }
    static func waitForWrites(_ count: Int) async throws {
        let deadline = Date().addingTimeInterval(8)
        while ZeroLoopCommands.shared.writes.count < count && Date() < deadline {
            try await Task.sleep(for: .milliseconds(100))
        }
        precondition(ZeroLoopCommands.shared.writes.count >= count, "Real control timer did not issue the expected command")
    }
    static func run() async throws {
        let fan = FanManager.shared
        fan.seedZeroLoopTest()
        let curve = [FanPoint(temperature: 20, rpm: 0), FanPoint(temperature: 40, rpm: 0),
                     FanPoint(temperature: 60, rpm: 2000), FanPoint(temperature: 80, rpm: 3500),
                     FanPoint(temperature: 110, rpm: 4900)]
        for value in [20.0, 25.0, 39.9, 40.0] {
            precondition(fan.calculateFanRPM(temperature: value, curve: curve, safetyFloorRPM: 3500) == 0)
        }
        precondition(fan.calculateFanRPM(temperature: 41, curve: curve, safetyFloorRPM: 3500) == 100)
        var config = ConfigManager.shared.loadConfig()
        config.curve = curve
        config.mode = "auto"
        config.temperatureSourceMode = "hottest"
        config.manualRPM = 2000
        precondition(ConfigManager.shared.saveConfig(config))
        MenuBarManager.shared.setFanCurve(curve)
        let delegate = AppDelegate()
        sample()
        let feed = Task { @MainActor in
            while !Task.isCancelled {
                sample()
                try await Task.sleep(for: .milliseconds(250))
            }
        }
        defer { feed.cancel(); delegate.stopZeroLoopTest() }
        delegate.startAutoControlLoop()
        try await waitForWrites(1)
        precondition(ZeroLoopCommands.shared.writes.map(\.rpm) == [0], "At 40 C, auto must finish 45 -> 0")
        temperature = 25
        let holdStarted = Date()
        try await Task.sleep(for: .milliseconds(31200))
        let holdSeconds = Date().timeIntervalSince(holdStarted)
        precondition(holdSeconds >= 30 && ZeroLoopCommands.shared.writes.map(\.rpm) == [0],
                     "A stable zero target must not issue duplicate writes during the real 30-second interval")
        config.mode = "manual"
        precondition(ConfigManager.shared.saveConfig(config))
        try await waitForWrites(2)
        precondition(ZeroLoopCommands.shared.writes[1].rpm == 600, "Manual 2000 must ramp up from zero with 0.3 smoothing")
        let beforeAuto = ZeroLoopCommands.shared.writes.count
        config.mode = "auto"
        precondition(ConfigManager.shared.saveConfig(config))
        temperature = 60
        try await waitForWrites(beforeAuto + 1)
        precondition(ZeroLoopCommands.shared.writes.last!.rpm > 600, "Warm auto curve must request more airflow")
        delegate.stopZeroLoopTest()
        feed.cancel()
        AppLog.shared.flushZeroLoopTest()
        let log = try String(contentsOfFile: AppLog.shared.currentLogPath, encoding: .utf8)
        precondition(log.contains("control loop mode=auto sensor=Tp0f temp=40.00 targetRPM=0"))
        precondition(log.contains("control loop mode=auto sensor=Tp0f temp=25.00 targetRPM=0"))
        precondition(log.contains("setFanRPM dispatch requested=0 bounded=0 smoothed=0 last=45"))
        let result: [String: Any] = [
            "passed": true, "hardware_simulated": true, "production_control_timer": true,
            "auto_zero_at_40": true, "auto_zero_at_25": true,
            "zero_hold_seconds": holdSeconds, "zero_writes_during_hold": 1,
            "manual_restart_from_zero": true, "warm_auto_resume": true,
            "commands": ZeroLoopCommands.shared.writes.map { $0.rpm }
        ]
        let directory = URL(fileURLWithPath: ProcessInfo.processInfo.environment["IFAN_ZERO_LOOP_OUTPUT"]!)
        try JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys])
            .write(to: directory.appendingPathComponent("result.json"))
        print("PASS: actual auto timer 40/25 C -> zero, 31-second dedup, manual restart, warm auto resume (simulated hardware)")
    }
}

let zeroLoopApplication = NSApplication.shared
zeroLoopApplication.setActivationPolicy(.prohibited)
Task { @MainActor in
    let domain = Bundle.main.bundleIdentifier!
    precondition(domain.hasPrefix("com.ifancontrol.zero-loop-test."))
    UserDefaults.standard.removePersistentDomain(forName: domain)
    UserDefaults.standard.set(false, forKey: "ifancontrol.thermal_alert.enabled")
    do {
        try await ZeroLoopTest.run()
        UserDefaults.standard.removePersistentDomain(forName: domain)
        exit(0)
    } catch {
        print("FAIL: \(error)")
        UserDefaults.standard.removePersistentDomain(forName: domain)
        exit(1)
    }
}
zeroLoopApplication.run()
