// AppKit controller regressions. All state, network and config use a throwaway test bundle.
@MainActor extension DisplayUpdateNotice {
    static func runUIRegression() {
        let defaults = UserDefaults.standard
        defaults.removeObject(forKey: key)
        defer { defaults.removeObject(forKey: key) }
        let title = appL10n("信息栏展示...", "Display...")
        func buildItem() -> NSMenuItem {
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            decorate(item)
            precondition(item.title == title)
            return item
        }

        // First launch creates a config, which must not trigger a notice on the next launch.
        prepare(existingInstallation: false)
        prepare(existingInstallation: true)
        precondition(buildItem().attributedTitle == nil)

        defaults.removeObject(forKey: key)
        prepare(existingInstallation: true)
        precondition(buildItem().attributedTitle != nil)
        prepare(existingInstallation: true)
        let item = buildItem()
        precondition(item.attributedTitle != nil)
        precondition(item.accessibilityLabel() == appL10n("信息栏展示，有新样式", "Display, new styles available"))
        markRead(item)
        precondition(item.attributedTitle == nil && item.title == title)
        prepare(existingInstallation: true)
        precondition(buildItem().attributedTitle == nil)
    }
}

@MainActor extension DisplaySettingsWindowController {
    static func runUIRegression() {
        DisplayUpdateNotice.runUIRegression()
        UserDefaults.standard.set("mini",forKey:"ifancontrol.ui.display_mode")
        UserDefaults.standard.set("power,rpm,power,invalid",forKey:"ifancontrol.ui.mini_top_source")
        let c=DisplaySettingsWindowController()
        precondition(c.currentMiniTopLine.sources.map(\.rawValue)==["power","rpm"])
        precondition(c.previewField.stringValue.hasPrefix("12.3W｜2400 RPM｜A"))
        c.currentMiniTopLine=([.temperature],.value)
        c.syncMiniLineControls()
        let button=c.topSourceCheckboxes["temperature"]!;button.state = .off;c.topSourceChanged(button)
        precondition(button.state == .on && c.currentMiniTopLine.sources.count==1)
        for key in ["power","rpm"] {let button=c.topSourceCheckboxes[key]!;button.state = .on;c.topSourceChanged(button)}
        precondition(c.currentMiniTopLine.sources.map(\.rawValue)==["temperature","power","rpm"])
        c.currentMiniBottomLine=([.rpm],.unit)
        c.swapLines(c)
        let reopened=DisplaySettingsWindowController()
        precondition(reopened.currentMiniBottomLine.sources.map(\.rawValue)==["temperature","power","rpm"])
        precondition(reopened.previewField.stringValue=="2400 RPM\n65｜12.3｜2400")
        for (style,prefix,accent) in [("value","65｜2400",""),("unit","65℃｜2400 RPM",""),("mode","65｜2400｜","M"),("full","65℃｜2400 RPM｜","M")] {
            let line=MiniDisplayFormatter.line(values:["65","2400"],units:["65℃","2400 RPM"],style:style,mode:"M")
            precondition(line.primary==prefix && line.accent==accent)
        }
        c.modeControl.selectedSegment = 1; c.modeSelectionChanged(c.modeControl)
        precondition(c.currentDisplayMode == "compact" && c.miniOptionsStack.isHidden && c.previewField.stringValue == "65｜2400｜A")
        c.modeControl.selectedSegment = 2; c.modeSelectionChanged(c.modeControl)
        c.topStylePopup.selectItem(at: 0); c.topPopupChanged(c.topStylePopup)
        precondition(c.currentMiniTopLine.style.rawValue == "value" && c.previewField.stringValue.hasPrefix("2400\n"))
        let previousLines = c.previewField.stringValue
        var refreshes = 0
        c.onSettingsChanged = { refreshes += 1 }
        for (index, style) in [(3, RingStyle.dualArc), (4, .gauge)] {
            c.modeControl.selectedSegment = index
            c.modeSelectionChanged(c.modeControl)
            precondition(c.currentDisplayMode == style.rawValue && c.modeControl.selectedSegment == index)
            precondition(c.miniOptionsStack.isHidden && c.swapButton.isHidden && !c.ringOptions.isHidden)
            precondition(c.previewField.isHidden && !c.imagePreview.isHidden)
            precondition(c.imagePreview.image?.size.width == 66)
            precondition(style.colored && !c.temperatureKey.isHidden)
            c.ringColor.performClick(nil)
            precondition(!style.colored && c.temperatureKey.isHidden)
            precondition((style == .dualArc ? RingStyle.gauge : .dualArc).colored)
            let again = DisplaySettingsWindowController()
            precondition(again.modeControl.selectedSegment == index && again.ringColor.state == c.ringColor.state)
            precondition(again.imagePreview.image?.isTemplate == !style.colored)
            c.ringColor.performClick(nil)
            again.window?.close()
        }
        precondition(refreshes == 6)
        c.modeControl.selectedSegment = 5
        c.modeSelectionChanged(c.modeControl)
        precondition(refreshes == 7 && c.currentDisplayMode == "iconOnly")
        precondition(c.ringOptions.isHidden && c.swapButton.isHidden && c.miniOptionsStack.isHidden)
        precondition(c.previewField.isHidden && !c.imagePreview.isHidden)
        precondition(c.imagePreview.image === MenuBarAppIcon.preview && c.imagePreview.image?.size.width == 66)
        precondition(c.imagePreview.image?.isTemplate == true)
        precondition([49, 50, 64, 65, 84, 85].map(TemperatureBand.forReading) == [.blue, .green, .green, .orange, .orange, .red])
        let iconSettings = DisplaySettingsWindowController()
        precondition(iconSettings.modeControl.selectedSegment == 5 && iconSettings.displayHint.stringValue.contains("Hover"))
        iconSettings.window?.close()
        precondition(RingStyle.dualArc.colored && RingStyle.gauge.colored)
        c.modeControl.selectedSegment = 2
        c.modeSelectionChanged(c.modeControl)
        precondition(c.previewField.stringValue == previousLines && !c.swapButton.isHidden && c.imagePreview.isHidden)
        let fans = [FanInfo(index: 0, actualKey: "F0Ac", minRPM: 0, maxRPM: 4000),
                    FanInfo(index: 1, actualKey: "F1Ac", minRPM: 0, maxRPM: 6000)]
        precondition(StatusRing.speedFraction(rpms: [0: 2000, 1: 3000], fans: fans) == 0.5)
        precondition(StatusRing.speedFraction(rpms: [1: 2000, 0: 2000], fans: fans) == 0.5)
        precondition(StatusRing.speedFraction(rpms: [1: 6200], fans: fans) == 1)
        precondition(StatusRing.speedFraction(rpms: [0: 0], fans: fans) == 0)
        precondition(StatusRing.speedFraction(rpms: [0: 2000], fans: []) == nil)
        precondition(StatusRing.speedFraction(rpms: [:], fans: fans) == nil)
        print("PASS: both ring modes, independent colors, preview, mini retention, matched fan limits")
        c.window?.close();reopened.window?.close()
        print("PASS: legacy display preferences, ordered deduplication, last-source guard, shared formatting, swap and reopening persistence")
    }
}
@MainActor extension PowerTelemetryReader {
    func testSnapshot(_ supported:Bool, _ updated:Date?) {
        _snapshot=PowerTelemetrySnapshot(cpuWatts:6.4,gpuWatts:2.1,aneWatts:0,ramWatts:1.2,pciWatts:0.3,dcInWatts:18.4,lastUpdatedAt:updated,isSupported:supported)
    }
}
@MainActor extension PowerConsumptionWindowController {
    static func runUIRegression() {
        PowerTelemetryReader.shared.testSnapshot(true,nil)
        let c=PowerConsumptionWindowController();c.refreshSnapshot()
        precondition(c.valueLabels.values.allSatisfy{$0.stringValue=="--"})
        precondition(c.samplingStatus.stringValue.contains("读取") || c.samplingStatus.stringValue.contains("Reading"))
        PowerTelemetryReader.shared.testSnapshot(true,Date());c.refreshSnapshot()
        precondition(c.valueLabels["total"]?.stringValue=="18.40 W")
        PowerTelemetryReader.shared.testSnapshot(false,Date());c.refreshSnapshot()
        precondition(c.valueLabels.values.allSatisfy{$0.stringValue=="--"})
        c.startTimerIfNeeded();precondition(c.updateTimer != nil)
        c.windowWillClose(Notification(name:NSWindow.willCloseNotification,object:c.window))
        precondition(c.updateTimer==nil)
        c.startTimerIfNeeded();precondition(c.updateTimer != nil)
        c.windowWillClose(Notification(name:NSWindow.willCloseNotification,object:c.window))
        print("PASS: power loading/data/unsupported states and close/reopen timer lifecycle")
    }
}
@MainActor extension FeedbackWindowController {
    private func waitForSendOutcome() async throws {
        let deadline = Date().addingTimeInterval(3)
        while !submittedSuccessfully && sendButton?.isEnabled == false && Date() < deadline {
            try await Task.sleep(for: .milliseconds(10))
        }
        precondition(submittedSuccessfully || sendButton?.isEnabled == true, "Feedback operation did not finish within the test deadline")
    }

    static func runUIRegression() async throws {
        let c=FeedbackWindowController()
        c.sendFeedback();precondition(c.statusLabel?.stringValue == appL10n("请输入内容","Please enter something"))
        c.contentTextView?.string="draft"
        UserDefaults.standard.set(Array(repeating:Date().timeIntervalSince1970,count:5),forKey:"ifancontrol.feedback.send_timestamps")
        c.sendFeedback();precondition(c.statusLabel?.stringValue.contains("5")==true)
        UserDefaults.standard.removeObject(forKey:"ifancontrol.feedback.send_timestamps")
        c.contentTextView?.string="fail retained draft";c.emailField?.stringValue="qa@example.invalid"
        c.sendFeedback();precondition(c.sendButton?.isEnabled==false && c.statusLabel?.alphaValue==0)
        try await c.waitForSendOutcome()
        precondition(c.sendButton?.isEnabled==true && c.contentTextView?.string=="fail retained draft")
        c.window?.close();c.showWindow(nil)
        precondition(c.contentTextView?.string=="fail retained draft" && c.emailField?.stringValue=="qa@example.invalid")
        c.contentTextView?.string="success";c.emailField?.stringValue=""
        c.sendFeedback();try await c.waitForSendOutcome()
        precondition(c.submittedSuccessfully && !(c.statusLabel?.stringValue.contains("reply") ?? false) && !(c.statusLabel?.stringValue.contains("邮箱") ?? false))
        c.window?.close();c.showWindow(nil)
        precondition(c.sendButton?.isEnabled==true && c.contentTextView?.string=="" && c.closeAfterSuccess==nil)
        c.contentTextView?.string="new draft"
        try await Task.sleep(for:.milliseconds(2150))
        precondition(c.window?.isVisible==true && c.contentTextView?.string=="new draft","Prior success close must not close a reopened editor")
        c.emailField?.stringValue="qa@example.invalid";c.sendFeedback();try await c.waitForSendOutcome()
        precondition(c.statusLabel?.stringValue.contains(appL10n("邮箱","email"))==true)
        c.closeAfterSuccess?.cancel();c.window?.close()
        print("PASS: empty/limited/sending/failure draft persistence, optional-email success wording, resend and prior-close cancellation")
    }
}

@MainActor extension HelpWindowController {
    static func runUIRegression() {
        let c = HelpWindowController()
        let automatic = c.automaticUpdateSwitch!
        let initial = UpdateService.shared.automaticChecksEnabled
        for enabled in [!initial, initial] {
            automatic.state = enabled ? .on : .off
            automatic.sendAction(automatic.action!, to: automatic.target)
            precondition(UpdateService.shared.automaticChecksEnabled == enabled, "Native switch must keep the existing update preference action")
        }
        precondition(c.anonymousStatsSwitch?.accessibilityLabel()?.isEmpty == false)
        for page in [Section.overview, .diagnostics, .faq, .donation] {
            c.select(section: page); c.window?.contentView?.layoutSubtreeIfNeeded()
            let document = c.sectionContainerView as! NSStackView
            precondition(document.arrangedSubviews.count == 1 && document.arrangedSubviews[0] === c.sectionViews[page])
            precondition(c.window!.frame.height <= 550, "Hidden help pages must not enlarge the help window")
        }
        UpdatePreferences.shared.unlockDeveloperMode(); c.addDeveloperSectionIfNeeded(); c.select(section:.developer)
        precondition(c.sidebarButtons[.developer] != nil && c.betaUpdateCheckbox?.state == .off)
        c.exitDeveloperMode()
        precondition(c.currentSection == .overview && c.sidebarButtons[.developer] == nil && !UpdatePreferences.shared.betaEnabled)
        c.window?.close()
        print("PASS: isolated active help-page layout, bounded window, developer availability and exit")
    }
}
@MainActor extension FanManager {
    fileprivate func setRingTestProfile() {
        fanCount = 1
        fans = [FanInfo(index: 0, actualKey: "F0Ac", minRPM: 0, maxRPM: 4900)]
        currentMaxRPM = 4900
        availableTemperatureSensors = [TemperatureSensorDefinition(key: "Tp01", name: "CPU Performance 1")]
        cachedTemperatures = ["Tp01": 65]
    }
}

extension BackgroundHardwareReader {
    fileprivate func seedRing(temperatureAge: TimeInterval = 0, rpm: Int, rpmAge: TimeInterval = 0) {
        lock.withLock {
            _temperatures = ["Tp01": 105]
            _fanRPMs = [0: rpm]
            _lastSuccessfulTemperatureRefresh = Date(timeIntervalSinceNow: -temperatureAge)
            _lastSuccessfulFanRPMRefresh = Date(timeIntervalSinceNow: -rpmAge)
        }
    }
}

@MainActor extension MenuBarManager {
    func runRingRegression() {
        ConfigManager.shared.saveConfig(Config(version: "1.0", curve: defaultFanCurve(maxRPM: 4900),
            mode: "auto", autoStart: false, maxRPM: 4900, manualRPM: 2400))
        FanManager.shared.setRingTestProfile()
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem = item
        let previous = displayMode
        defer {
            displayMode = previous
            NSStatusBar.system.removeStatusItem(item)
            statusItem = nil
        }
        setupMiniStatusHostingView()
        let button = item.button!
        let menu = NSMenu()
        item.menu = menu
        displayMode = "iconOnly"
        updateDynamicMenuItems()
        precondition(button.image === MenuBarAppIcon.button && button.title.isEmpty && item.menu === menu)
        for style in [RingStyle.dualArc, .gauge] {
            displayMode = style.rawValue
            BackgroundHardwareReader.shared.seedRing(rpm: 2450)
            updateDynamicMenuItems()
            precondition(lastRing == StatusRing(style: style, temperature: 105, fraction: 0.5, colored: style.colored))
            precondition(button.title.isEmpty && button.image?.isTemplate == !style.colored)
            precondition(button.image?.size.width == 22 && miniStatusView?.isHidden == true)
            precondition(button.toolTip?.contains("2450") == true && button.accessibilityLabel()?.contains("105") == true)
            let image = button.image
            updateDynamicMenuItems()
            precondition(button.image === image)
            BackgroundHardwareReader.shared.seedRing(temperatureAge: 60, rpm: 0)
            updateDynamicMenuItems()
            precondition(lastRing?.temperature == nil && lastRing?.fraction == 0)
            BackgroundHardwareReader.shared.seedRing(rpm: 2450, rpmAge: 60)
            updateDynamicMenuItems()
            precondition(lastRing?.temperature == 105 && lastRing?.fraction == nil)
            precondition(button.toolTip?.contains("2450") == false)
            displayMode = "iconOnly"
            BackgroundHardwareReader.shared.seedRing(rpm: 2300)
            updateDynamicMenuItems()
            let icon = button.image
            precondition(icon === MenuBarAppIcon.button && icon?.size.width == 22 && icon?.isTemplate == true)
            precondition(lastRing == nil && button.title.isEmpty && button.imagePosition == .imageOnly)
            precondition(item.menu === menu && miniStatusView?.isHidden == true)
            precondition(button.toolTip?.contains("2300") == true && button.accessibilityLabel()?.contains("105") == true)
            BackgroundHardwareReader.shared.seedRing(temperatureAge: 60, rpm: 0)
            updateDynamicMenuItems()
            precondition(button.image === icon && button.toolTip?.contains("105") == false)
            precondition(button.toolTip?.contains("0 RPM") == true)
            BackgroundHardwareReader.shared.seedRing(rpm: 2300, rpmAge: 60)
            updateDynamicMenuItems()
            precondition(button.image === icon && button.toolTip?.contains("2300") == false)
            displayMode = "mini"
            updateDynamicMenuItems()
            precondition(button.image == nil && miniStatusView?.isHidden == false)
            displayMode = "iconOnly"
            updateDynamicMenuItems()
            precondition(button.image === icon && miniStatusView?.isHidden == true)
            displayMode = style.rawValue
            updateDynamicMenuItems()
            precondition(button.image !== icon && lastRing?.style == style)
            displayMode = "iconOnly"
            updateDynamicMenuItems()
            precondition(button.image === icon)
            displayMode = "full"
            updateDynamicMenuItems()
            precondition(button.toolTip == nil && !button.title.isEmpty && lastRing == nil)
        }
        print("PASS: icon-only mode keeps the artwork and menu while hover and accessibility readings update")
        print("PASS: native status button, 105 degrees, stopped fan, independently stale sensors, mode changes")
    }
}
