#!/usr/bin/env python3
"""Run the real automatic control loop with isolated state and simulated hardware."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import plistlib
import re
import shutil
import subprocess
import tempfile
import uuid

from native_test_bridge import compile_test_bridge
from test_startup import replace_function

ROOT = Path(__file__).resolve().parents[2]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, required=True)
    args = parser.parse_args()
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=True)
    host_config = Path.home() / "Library/Application Support/MacFanControl/config.json"
    before_config = host_config.read_bytes() if host_config.exists() else None
    with tempfile.TemporaryDirectory(prefix="ifan-zero-loop-") as temporary:
        work = Path(temporary)
        bridge_map, bridge_object = compile_test_bridge(work)
        config_expr = 'FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!.appendingPathComponent("MacFanControl")'
        config = 'URL(fileURLWithPath: ' + json.dumps(str(work / "config")) + ', isDirectory: true)'
        curve = (ROOT / "Sources/FanCurveEditor/FanCurveWindow.swift").read_text().replace(config_expr, config)
        (work / "FanCurveWindow.swift").write_text(curve)
        subprocess.run([
            "swiftc", "-swift-version", "6", "-emit-library", "-emit-module",
            "-emit-module-path", str(work / "FanCurveEditor.swiftmodule"), "-module-name", "FanCurveEditor",
            str(ROOT / "Sources/FanCurveEditor/FanCurveView.swift"), str(work / "FanCurveWindow.swift"),
            "-o", str(work / "libFanCurveEditor.dylib")
        ], check=True)
        original = (ROOT / "Sources/MacFanControl/main.swift").read_text()
        source = original.split("// 主函数")[0].replace(config_expr, config)
        log_expr = '''let base = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library")
            .appendingPathComponent("Logs")
            .appendingPathComponent("iFanControl")'''
        assert source.count(log_expr) == 1
        source = source.replace(log_expr, 'let base = URL(fileURLWithPath: ' + json.dumps(str(output / "logs")) + ')')
        start = source.index("    private init() {", source.index("final class PowerTelemetryReader"))
        end = source.index("    var snapshot:", start)
        source = source[:start] + "    private init() {}\n\n" + source[end:]
        source = replace_function(source, "    private func executeCommand(args: [String])",
                                  "        return ZeroLoopCommands.shared.execute(args)")
        source = replace_function(source, "    private func executeReadCommand(args: [String])",
                                  '        preconditionFailure("Fixture must never read real hardware")')
        source = replace_function(source, "    func refresh(sensors: [TemperatureSensorDefinition], fans: [FanInfo])",
                                  '        preconditionFailure("Fixture samples must remain fresh")')
        baseline = subprocess.check_output(
            ["git", "show", "v3.0.6-beta.103:Sources/MacFanControl/main.swift"], cwd=ROOT, text=True)
        baseline_methods = re.findall(
            r"(?ms)^    func calculateFanRPM\(.*?^    }$", baseline)
        assert len(baseline_methods) == 1
        baseline_method = baseline_methods[0].replace(
            "func calculateFanRPM(", "func baselineCalculateFanRPM(", 1)
        source += "\n@MainActor extension FanManager {\n" + baseline_method + "\n}\n"
        source += "\n" + (ROOT / "packaging/pkg/test_fan_zero.swift").read_text()
        (work / "main.swift").write_text(source)
        app = work / "ZeroLoopTests.app"
        (app / "Contents/MacOS").mkdir(parents=True)
        domain = "com.ifancontrol.zero-loop-test." + str(uuid.uuid4())
        info = plistlib.loads((ROOT / "packaging/app/Info.plist").read_bytes())
        info.update(CFBundleIdentifier=domain, CFBundleExecutable="ZeroLoopTests")
        (app / "Contents/Info.plist").write_bytes(plistlib.dumps(info))
        shutil.copytree(ROOT / "Sources/MacFanControl/Resources/Brand", app / "Contents/Resources/Brand")
        files = [str(work / "main.swift")] + [
            str(p) for p in (ROOT / "Sources/MacFanControl").glob("*.swift") if p.name != "main.swift"
        ]
        executable = app / "Contents/MacOS/ZeroLoopTests"
        subprocess.run([
            "swiftc", "-swift-version", "6", "-I", str(work), "-L", str(work), "-lFanCurveEditor",
            "-Xcc", "-fmodule-map-file=" + str(bridge_map), str(bridge_object), *files,
            "-framework", "AppKit", "-framework", "ServiceManagement", "-lIOReport", "-o", str(executable)
        ], check=True)
        subprocess.run([str(executable)], check=True, timeout=60,
                       env={**os.environ, "IFAN_ZERO_LOOP_OUTPUT": str(output)})
        assert (host_config.read_bytes() if host_config.exists() else None) == before_config
        result = json.loads((output / "result.json").read_text())
        result.update(
            production_main_sha256=hashlib.sha256(original.encode()).hexdigest(),
            host_configuration_unchanged=True,
            physical_fan_test=False
        )
        (output / "result.json").write_text(json.dumps(result, indent=2) + "\n")


if __name__ == "__main__":
    main()
