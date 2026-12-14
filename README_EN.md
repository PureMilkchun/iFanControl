<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/readme/brand-white.png">
    <img src="docs/readme/brand-ink.png" width="420" alt="iFanControl · App icon and wordmark">
  </picture>
</p>

<h1 align="center">Fan control.<br>In your menu bar.</h1>

<p align="center">Watch temperatures. Set fan speed. Make your Mac fit your routine.</p>

<p align="center">
  <strong>Apple Silicon</strong> &nbsp;·&nbsp; macOS 15+ &nbsp;·&nbsp; Free to use
</p>

<p align="center">
  <a href="https://github.com/PureMilkchun/iFanControl/releases/latest"><strong>Download&nbsp;PKG</strong></a> &nbsp; / &nbsp;
  <a href="https://ifancontrol.puremilkchun.top">Website</a> &nbsp; / &nbsp;
  <a href="https://github.com/PureMilkchun/iFanControl/releases/tag/v3.0.5">Release&nbsp;notes</a> &nbsp; / &nbsp;
  <a href="README.md">中文</a>
</p>

<p align="center"><sub>Stable <strong>3.0.5 · Build 101</strong>　｜　<a href="LICENSE">MIT code</a> · <a href="BRAND_ASSETS.md">Brand artwork and App icon: all rights reserved</a></sub></p>

---

iFanControl is a native menu bar app for fan-equipped Apple Silicon Macs. Auto follows your temperature curve; Manual holds a target RPM. Temperature, fan speed and power readings stay in sight.

## Start in the menu bar

Switch to Manual and the menu stays open. Drag the slider continuously or in steps; a green check confirms the target was saved when you release it. In Auto, the grey slider follows actual RPM and cannot be dragged.

<p align="center">
  <img src="docs/development/website-3.0.4-image-refresh/menu-3.0.4-en.webp" width="336" alt="3.0.4 menu with a manual RPM slider, Use steps checkbox, green save confirmation and feedback entry">
</p>

## Fan speed that follows your routine

Drag five control points or enter exact values. Switch between three presets, rename them, and choose the axis direction that works for you.

<p align="center">
  <img src="docs/readme/curve-en.webp" width="800" alt="Five-point fan curve editor with three presets, numeric editing and axis direction controls">
</p>

- **Choose what you see.** Open Display in the main menu for Full, Compact, Mini, Dual Arc, Gauge or Icon Only. The last three each take one icon slot. Hover for temperature, fan speed and power. Power is an estimate based on the device's DC In reading where available.
- **Pick a temperature source.** Follow the hottest sensor by default, use CPU / GPU averages, or select a specific sensor.
- **A floor at critical heat.** Maintain a minimum safety speed while retaining higher speeds requested by your curve. If essential readings fail, the app reports it and falls back or returns control to macOS.
- **Built for daily use.** Launch at login, in-app updates, Chinese and English interfaces, and a feedback entry right in the menu.

<details>
<summary>More interfaces: menu bar settings and Safety Floor</summary>

### Menu bar settings

<p align="center">
  <img src="docs/readme/display-en.webp" width="680" alt="Display settings with a Mini preview and top and bottom line choices">
</p>

### Safety Floor RPM

<p align="center">
  <img src="docs/development/website-3.0.4-image-refresh/safety-3.0.4-en.webp" width="680" alt="Safety Floor RPM set to an example 3500 RPM, retaining higher speeds requested by the curve at critical heat">
</p>

Readings and settings in screenshots are examples. Available sensors, RPM ranges and power readings depend on your Mac.

</details>

## Download and install

Download the PKG from [GitHub Releases](https://github.com/PureMilkchun/iFanControl/releases/latest) or the [website](https://ifancontrol.puremilkchun.top). No subscriptions or in-app purchases.

1. If iFanControl is running, quit it from the menu bar before opening the installer.
2. Follow the macOS installation steps. Existing settings are preserved.
3. Open iFanControl from Applications after installation. If macOS blocks it, select Open Anyway in System Settings → Privacy & Security.

**Requires macOS 15+ and an Apple Silicon Mac with fans.** The developer uses it daily on a Mac mini M4; other models need testing on your device. Fanless Macs, such as MacBook Air, have no fans to control. macOS 15 is the installation minimum, not a claim that every Mac and OS combination has been tested.

<details>
<summary>Upgrading from 2.9.8 or earlier</summary>

First update to **2.9.9** through the legacy in-app updater, then use the PKG to update further. The [legacy upgrade archive](https://ifan-59w.pages.dev/iFanControl-legacy-2.9.9.zip) remains available. For manual use, unzip it and drag `install.sh` into Terminal to run it. The legacy update channel stays at 2.9.9 and does not offer later releases directly.

</details>

## Privacy

Anonymous user-count stats are enabled by default and can be disabled in About / Help → Overview. The app sends a random anonymous ID, version, Build, and heartbeat event types and times to measure activity. Request payloads do not include your name, email, serial number, device name, temperature readings or fan readings.

Diagnostics are exported at your request. You decide whether to share them; they are separate from anonymous stats.

## Feedback and troubleshooting

Use Talk to Dev in the menu or open a [GitHub Issue](https://github.com/PureMilkchun/iFanControl/issues). Support: [puremilkchun@foxmail.com](mailto:puremilkchun@foxmail.com).

In About / Help, select Export Diagnostics or Open Log Folder. Include your Mac model, macOS version and steps to reproduce the issue.

- Diagnostics: `~/Desktop/iFanControl-Diagnostics-*.zip`
- Logs: `~/Library/Logs/iFanControl/ifancontrol.log`

## Build from source

On macOS, install Xcode Command Line Tools and a Swift toolchain, then run:

```bash
git clone https://github.com/PureMilkchun/iFanControl.git
cd iFanControl
python3 scripts/build_app.py
```

The script uses your local macOS SDK and the native build engine to create `build/iFanControl.app`. It does not launch or install the app. See [packaging/pkg](packaging/pkg/README.md) for packaging and regression tools, and [CONTRIBUTING.md](CONTRIBUTING.md) for Git and release conventions.

To uninstall, run `./uninstall.sh` from this repository.

## Code and brand licensing

**Source code is licensed under [MIT](LICENSE). The App icon, brand marks, custom wordmarks and brand artwork are not open source and are excluded from the MIT grant.** Displaying them in this repository or README does not grant permission to reuse, modify or redistribute them. Replace these assets or obtain the maintainer's permission before distributing a derivative app. See the [Brand and artwork notice](BRAND_ASSETS.md) for scope.

Thanks to [kentsmc](https://github.com/exelban/kentsmc) and [Stats](https://github.com/exelban/stats). Third-party code, fonts and other materials retain their respective licenses.
