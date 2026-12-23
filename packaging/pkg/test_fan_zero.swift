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
    static func verifySafetyBoundary() throws -> (unchanged: Int, protected: Int) {
        let fan = FanManager.shared
        let temperatures = [0.0, 19.99, 20, 25, 39.99, 40, 41, 59.99,
                            60, 79.99, 80, 99.99, 100, 100.01, 109, 109.99]
        var unchanged = 0
        var protected = 0
        for endpoint in [0, 500, 2000, 3500, 4900] {
            for values in [[0, 0, 2000, 3500, endpoint],
                           [1000, 2000, 1500, 500, endpoint],
                           [4900, 4900, 4900, 4900, endpoint],
                           [0, 0, 0, 0, endpoint]] {
                let curve = zip([20.0, 40, 60, 80, 100], values).map {
                    FanPoint(temperature: $0.0, rpm: $0.1)
                }
                for floor in [2000, 3500, 4900] {
                    for temperature in temperatures {
                        let before = fan.baselineCalculateFanRPM(
                            temperature: temperature, curve: curve, safetyFloorRPM: floor)
                        let after = fan.calculateFanRPM(
                            temperature: temperature, curve: curve, safetyFloorRPM: floor)
                        guard before == after else {
                            throw NSError(domain: "ZeroLoopTest", code: 1, userInfo: [
                                NSLocalizedDescriptionKey: "Noncritical curve behavior changed at \(temperature) C"
                            ])
                        }
                        unchanged += 1
                    }
                    for temperature in [110.0, 111, 120] {
                        let actual = fan.calculateFanRPM(
                            temperature: temperature, curve: curve, safetyFloorRPM: floor)
                        guard actual == max(endpoint, floor) else {
                            throw NSError(domain: "ZeroLoopTest", code: 2, userInfo: [
                                NSLocalizedDescriptionKey:
                                    "Safety floor bypass: \(temperature) C, endpoint \(endpoint), floor \(floor), got \(actual)"
                            ])
                        }
                        protected += 1
                    }
                }
            }
        }
        return (unchanged, protected)
    }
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
        let safetyCases = try verifySafetyBoundary()
        let curve = [FanPoint(temperature: 20, rpm: 0), FanPoint(temperature: 40, rpm: 0),
                     FanPoint(temperature: 60, rpm: 2000), FanPoint(temperature: 80, rpm: 3500),
                     FanPoint(temperature: 100, rpm: 4900)]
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
        precondition(ZeroLoopCommands.shared.writes.last!.rpm == 1020, "Warm auto curve must preserve 0.3 smoothing")
        let beforeCritical = ZeroLoopCommands.shared.writes.count
        var criticalCurve = curve
        criticalCurve[criticalCurve.count - 1].rpm = 0
        config.curve = criticalCurve
        config.safetyFloorRPM = 3500
        precondition(ConfigManager.shared.saveConfig(config))
        MenuBarManager.shared.setFanCurve(criticalCurve)
        temperature = 110
        try await waitForWrites(beforeCritical + 1)
        precondition(ZeroLoopCommands.shared.writes[beforeCritical].rpm == 1764,
                     "At 110 C with a zero endpoint, target 3500 must ramp from 1020 to 1764")
        precondition(ZeroLoopCommands.shared.writes.dropFirst(beforeCritical).allSatisfy { $0.rpm > 0 },
                     "A critical-temperature automatic target must not issue zero")
        delegate.stopZeroLoopTest()
        feed.cancel()
        AppLog.shared.flushZeroLoopTest()
        let log = try String(contentsOfFile: AppLog.shared.currentLogPath, encoding: .utf8)
        precondition(log.contains("control loop mode=auto sensor=Tp0f temp=40.00 targetRPM=0"))
        precondition(log.contains("control loop mode=auto sensor=Tp0f temp=25.00 targetRPM=0"))
        precondition(log.contains("setFanRPM dispatch requested=0 bounded=0 smoothed=0 last=45"))
        precondition(log.contains("setFanRPM dispatch requested=3500 bounded=3500 smoothed=1764 last=1020"))
        let result: [String: Any] = [
            "passed": true, "hardware_simulated": true, "production_control_timer": true,
            "auto_zero_at_40": true, "auto_zero_at_25": true,
            "zero_hold_seconds": holdSeconds, "zero_writes_during_hold": 1,
            "manual_restart_from_zero": true, "warm_auto_resume": true,
            "unchanged_noncritical_cases": safetyCases.unchanged,
            "protected_critical_cases": safetyCases.protected,
            "editor_endpoint_temperature": 100,
            "critical_auto_target": 3500,
            "critical_smoothed_command": 1764,
            "commands": ZeroLoopCommands.shared.writes.map { $0.rpm }
        ]
        let directory = URL(fileURLWithPath: ProcessInfo.processInfo.environment["IFAN_ZERO_LOOP_OUTPUT"]!)
        try JSONSerialization.data(withJSONObject: result, options: [.prettyPrinted, .sortedKeys])
            .write(to: directory.appendingPathComponent("result.json"))
        print("PASS: unchanged noncritical curves, high-temperature floor, auto zero/hold/resume and preserved smoothing (simulated hardware)")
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
