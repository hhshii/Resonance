import XCTest

@MainActor final class DashboardUITests: XCTestCase {
    private let launchSettings = ["-healthRequestShown", "NO", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]

    func testOnboardingAndMethodology() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceForceLight"]
        app.launch()

        let connect = app.buttons["connect-health-button"]
        XCTAssertTrue(connect.waitForExistence(timeout: 15))
        XCTAssertFalse(app.buttons["先看看演示数据"].exists, "演示模式应已完全移除")
        XCTAssertFalse(app.staticTexts["演示数据"].exists, "不应再出现演示数据标记")
        screenshot("00-8.2启动页")

        app.buttons["onboarding-settings-button"].tap()
        let healthRow = element("settings-health-status", in: app)
        XCTAssertTrue(healthRow.waitForExistence(timeout: 5))
        screenshot("01-9.2未授权设置页")
        healthRow.tap()
        let guideBtn = element("settings-health-guide", in: app)
        XCTAssertTrue(guideBtn.waitForExistence(timeout: 5), "进入 Apple 健康详情页后应提供查看指南入口")
        screenshot("01b-Apple健康详情页")
        guideBtn.tap()
        if element("settings-open-health-app", in: app).waitForExistence(timeout: 4) {
            screenshot("01c-健康授权指南")
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }
        app.navigationBars.buttons.element(boundBy: 0).tap()
        if app.buttons["settings-app-icon-link"].waitForExistence(timeout: 3) {
            app.buttons["settings-app-icon-link"].tap()
            XCTAssertTrue(element("app-icon-active-title", in: app).waitForExistence(timeout: 5))
            XCTAssertTrue(app.buttons["app-icon-option-1"].exists)
            XCTAssertTrue(app.buttons["app-icon-option-15"].exists)
            screenshot("12-设置-15款图标画廊")
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }
        app.buttons["settings-methodology-link"].tap()
        XCTAssertTrue(app.navigationBars["统计说明"].waitForExistence(timeout: 5))
        app.buttons["settings-done-button"].tap()
    }

    func testResonance82EndToEndLight() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed", "-ResonanceForceLight"]
        app.launch()

        // 0. Today is the dedicated first tab on launch
        XCTAssertTrue(element("today-total-duration", in: app).waitForExistence(timeout: 15))
        XCTAssertFalse(element("day-detail-toggle-sessions", in: app).exists, "今日聆听时段应全部展开，不再收起")
        screenshot("01d-今日-首标签")

        // 1. Overview: compact top bar + centered Apple page indicator
        tapNativeTab("总览", in: app)
        XCTAssertTrue(element("overview-total-duration", in: app).waitForExistence(timeout: 8))
        screenshot("02-总览-全部耳机")

        // 2. Top-bar unified Filter sheet entry
        let filterButton = app.buttons["top-filter-button"]
        XCTAssertTrue(filterButton.waitForExistence(timeout: 4), "顶栏应提供统一筛选入口")
        XCTAssertFalse(app.buttons["top-range-menu"].exists, "顶栏不应再拆分单独的时间菜单")
        XCTAssertFalse(app.buttons["top-device-menu"].exists, "顶栏不应再拆分单独的耳机菜单")
        filterButton.tap()
        let r30 = app.buttons["filter-range-30"]
        if r30.waitForExistence(timeout: 4) {
            r30.tap()
            let doneBtn = app.buttons["filter-done-button"]
            if doneBtn.waitForExistence(timeout: 2) { doneBtn.tap() }
            RunLoop.current.run(until: Date().addingTimeInterval(0.35))
            filterButton.tap()
            let resetBtn = app.buttons["filter-reset-button"]
            if resetBtn.waitForExistence(timeout: 3) && resetBtn.isEnabled {
                resetBtn.tap()
            } else {
                let rAll = app.buttons["filter-range-0"]
                if rAll.waitForExistence(timeout: 2) { rAll.tap() }
            }
            if doneBtn.waitForExistence(timeout: 2) { doneBtn.tap() }
        }

        // 3. Tap hero button -> jumps directly to Stats -> Clock (360° Chronometer, no redundant hourly sheet!)
        let personaBtn = app.buttons["overview-persona-button"]
        if personaBtn.waitForExistence(timeout: 3) {
            personaBtn.tap()
            XCTAssertTrue(element("chronometer-active-reading", in: app).waitForExistence(timeout: 5))
            screenshot("03-24小时表盘直达")
            tapNativeTab("总览", in: app)
            XCTAssertTrue(element("overview-total-duration", in: app).waitForExistence(timeout: 5))
        }

        // 4. Overview is dedicated to All Headphones (carousel removed; headphone browsing lives in Gear tab)
        XCTAssertFalse(app.buttons["hero-stage-dot-all"].exists, "总览页已移除冗余轮播，不再显示圆点指示器")
        XCTAssertTrue(app.buttons["open-poster-studio"].exists)

        // 5. Redesigned 5-Edition Centered Share Deck + 5 Material Swatches + In-Sheet Time Range Picker
        app.buttons["open-poster-studio"].tap()
        XCTAssertTrue(app.buttons["poster-share-button"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["poster-save-photos-button"].exists, "分享页应仅保留原生分享按钮")
        // Verify in-sheet headphone & time range selectors work smoothly
        let posterDeviceMenu = app.buttons["poster-device-menu"]
        XCTAssertTrue(posterDeviceMenu.waitForExistence(timeout: 3), "分享页应提供耳机筛选器")
        let posterRangeMenu = app.buttons["poster-range-menu"]
        XCTAssertTrue(posterRangeMenu.waitForExistence(timeout: 3), "分享页应提供时间范围选择器")
        posterRangeMenu.tap()
        if app.buttons["poster-range-30"].waitForExistence(timeout: 3) {
            app.buttons["poster-range-30"].tap()
            RunLoop.current.run(until: Date().addingTimeInterval(0.45))
            posterRangeMenu.tap()
            if app.buttons["poster-range-0"].waitForExistence(timeout: 3) {
                app.buttons["poster-range-0"].tap()
                RunLoop.current.run(until: Date().addingTimeInterval(0.45))
            }
        }
        screenshot("05-分享-名片")
        let awardsTab = app.buttons["poster-style-awards"]
        XCTAssertTrue(awardsTab.waitForExistence(timeout: 3))
        awardsTab.tap()
        screenshot("05b-分享-榜单居中")
        app.buttons["poster-style-dna"].tap()
        if app.buttons["poster-theme-sapphire"].waitForExistence(timeout: 2) {
            app.buttons["poster-theme-sapphire"].tap()
        }
        screenshot("05c-分享-听歌性格")
        if app.buttons["poster-style-yearwall"].waitForExistence(timeout: 2) {
            app.buttons["poster-style-yearwall"].tap()
            screenshot("05d-分享-年度热力")
        }
        if app.buttons["poster-style-minimal"].waitForExistence(timeout: 2) {
            app.buttons["poster-style-minimal"].tap()
            if app.buttons["poster-theme-sunset"].waitForExistence(timeout: 2) {
                app.buttons["poster-theme-sunset"].tap()
            }
            screenshot("05e-分享-极简日落")
        }
        app.buttons["完成"].firstMatch.tap()

        // 6. Stats -> Trend (unique multi-scale trend + Listening Fun Facts, redundant 2x2 milestones & awards removed)
        tapNativeTab("统计", in: app)
        if app.buttons["charts-section-趋势"].waitForExistence(timeout: 3) {
            app.buttons["charts-section-趋势"].tap()
        }
        XCTAssertTrue(element("charts-trend-readout", in: app).waitForExistence(timeout: 6))
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '当前仅看'")).firstMatch.exists, "统计页不应再受单耳机筛选影响")
        app.swipeUp()
        XCTAssertTrue(element("highlights-facts-title", in: app).waitForExistence(timeout: 5))
        screenshot("06-统计-趣味洞察")

        // 7. Stats -> 日历 (Sapphire Heatmap + real L->R gradient reveal + Month Ribbon + Year×Month Grid)
        app.swipeDown()
        app.buttons["charts-section-足迹"].tap()
        // Capture mid-sweep screenshot immediately to visually verify L->R gradient fade animation!
        RunLoop.current.run(until: Date().addingTimeInterval(0.35))
        let midShot = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        midShot.name = "08a-日历-动效进行中"
        midShot.lifetime = .keepAlways
        add(midShot)
        XCTAssertTrue(element("calendar-day-reading", in: app).waitForExistence(timeout: 5))
        RunLoop.current.run(until: Date().addingTimeInterval(1.1))
        // Verify SINGLE TAP on a calendar day actually selects that day (bug fix check!)
        let readingBefore = element("calendar-day-reading", in: app).label
        let dayButtons = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'trend-calendar-'"))
        if dayButtons.count > 10 {
            dayButtons.element(boundBy: 3).tap()
            RunLoop.current.run(until: Date().addingTimeInterval(0.35))
            let readingAfter = element("calendar-day-reading", in: app).label
            XCTAssertFalse(readingAfter.isEmpty)
            // Also tap another distinct day to guarantee single-tap responsiveness across cells
            dayButtons.element(boundBy: 7).tap()
            RunLoop.current.run(until: Date().addingTimeInterval(0.35))
            XCTAssertTrue(readingBefore != element("calendar-day-reading", in: app).label || readingAfter != element("calendar-day-reading", in: app).label,
                          "点击月份日历中的日期应当能直接选中并更新读数")
        }
        screenshot("08-统计-日历")
        if app.buttons["calendar-month-jump-button"].waitForExistence(timeout: 2) {
            app.buttons["calendar-month-jump-button"].tap()
            XCTAssertTrue(app.buttons["完成"].firstMatch.waitForExistence(timeout: 4))
            screenshot("08b-日历-选月网格")
            app.buttons["完成"].firstMatch.tap()
        }

        // 8. Gear -> 我的耳机 (carousel synced bidirectionally with share list + <1% + Headphone Awards moved here!)
        tapNativeTab("耳机", in: app)
        let inspectButton = app.buttons["device-inspect-0"]
        XCTAssertTrue(inspectButton.waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["open-headphone-catalog"].exists)
        screenshot("09-耳机-我的耳机")
        app.swipeUp()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '<1%'")).firstMatch.waitForExistence(timeout: 4), "极小占比耳机应显示 <1% 而非 0%")
        // Tap row 1 -> focuses carousel without spawning redundant spotlight banner
        if app.buttons["gear-list-row-1"].waitForExistence(timeout: 2) {
            app.buttons["gear-list-row-1"].tap()
            XCTAssertFalse(element("share-spotlight-banner", in: app).exists, "应直接联动轮播而非弹出重复横幅")
        }
        screenshot("10-耳机-占比联动与小于1%")

        // Headphone awards now live in Gear tab -> tap opens Detail Sheet
        app.swipeUp()
        XCTAssertTrue(element("highlights-awards-title", in: app).waitForExistence(timeout: 5))
        let awardBtn = app.buttons["highlight-award-mostDuration"]
        if awardBtn.waitForExistence(timeout: 3) {
            awardBtn.tap()
            XCTAssertTrue(element("detail-device-name", in: app).waitForExistence(timeout: 5))
            XCTAssertFalse(app.buttons["detail-toggle-global-filter"].exists, "耳机详情页不应再有「只看这副耳机」按钮")
            XCTAssertTrue(app.buttons["detail-share-button"].exists)
            screenshot("07-耳机详情-原生底部抽屉")
            let top = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25))
            let bottom = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.90))
            top.press(forDuration: 0.05, thenDragTo: bottom)
            if app.buttons["detail-dismiss-button"].waitForExistence(timeout: 1.5) {
                app.buttons["detail-dismiss-button"].tap()
            }
        }

        app.swipeDown()
        app.swipeDown()
        app.buttons["hardware-mode-对比"].tap()
        screenshot("11-耳机-100%占比对比")
        let swapButton = app.buttons["compare-swap-button"]
        XCTAssertTrue(swapButton.waitForExistence(timeout: 3), "双机对比页应提供一键互换按钮")
        swapButton.tap()
        RunLoop.current.run(until: Date().addingTimeInterval(0.35))
        XCTAssertTrue(swapButton.exists)
    }

    func testResonance82DarkAndEnglish() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-healthRequestShown", "NO", "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-ResonanceUITestSeed", "-ResonanceForceDark"]
        app.launch()

        XCTAssertTrue(element("today-total-duration", in: app).waitForExistence(timeout: 15))
        tapNativeTab("Overview", in: app)
        XCTAssertTrue(element("overview-total-duration", in: app).waitForExistence(timeout: 8))
        app.buttons["open-poster-studio"].tap()
        let awardsTab = app.buttons["poster-style-awards"]
        XCTAssertTrue(awardsTab.waitForExistence(timeout: 5))
        awardsTab.tap()
        screenshot("EN-Dark-01-AwardsPoster")
        app.buttons["Done"].firstMatch.tap()

        tapNativeTab("Stats", in: app)
        XCTAssertTrue(element("charts-trend-readout", in: app).waitForExistence(timeout: 6))
        app.swipeUp()
        XCTAssertTrue(element("highlights-facts-title", in: app).waitForExistence(timeout: 5))
        screenshot("EN-Dark-02-Highlights")

        app.swipeDown()
        app.swipeDown()
        tapNativeTab("Gear", in: app)
        XCTAssertTrue(app.buttons["device-inspect-0"].waitForExistence(timeout: 6))
        app.swipeUp()
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '<1%'")).firstMatch.waitForExistence(timeout: 4))
        screenshot("EN-Dark-03-GearLessThan1")
    }

    /// Verifies adaptive portrait + landscape layouts across iPhone, iPad mini (~Duo inner size), and iPad Pro 13".
    func testAdaptiveLayoutGallery() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-healthRequestShown", "NO", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN", "-ResonanceUITestSeed"]

        // Portrait pass
        XCUIDevice.shared.orientation = .portrait
        app.launch()
        XCTAssertTrue(element("today-total-duration", in: app).waitForExistence(timeout: 15))
        screenshot("Portrait-00-Today")

        tapNativeTab("总览", in: app)
        XCTAssertTrue(element("overview-total-duration", in: app).waitForExistence(timeout: 8))
        screenshot("Portrait-01-Overview")

        tapNativeTab("统计", in: app)
        XCTAssertTrue(element("charts-trend-readout", in: app).waitForExistence(timeout: 6))
        screenshot("Portrait-02-Stats-Trend")

        app.buttons["charts-section-表盘"].tap()
        XCTAssertTrue(element("chronometer-active-reading", in: app).waitForExistence(timeout: 5))
        screenshot("Portrait-03-Stats-Clock")

        app.buttons["charts-section-足迹"].tap()
        XCTAssertTrue(element("calendar-day-reading", in: app).waitForExistence(timeout: 5))
        RunLoop.current.run(until: Date().addingTimeInterval(0.9))
        screenshot("Portrait-04-Stats-Calendar")

        tapNativeTab("耳机", in: app)
        XCTAssertTrue(app.buttons["device-inspect-0"].waitForExistence(timeout: 6))
        screenshot("Portrait-05-Gear")

        // Landscape pass (exercises wide regular two-column reflow & adaptive top bar)
        XCUIDevice.shared.orientation = .landscapeLeft
        RunLoop.current.run(until: Date().addingTimeInterval(0.9))
        screenshot("Landscape-05-Gear")

        tapNativeTab("今日", in: app)
        XCTAssertTrue(element("today-total-duration", in: app).waitForExistence(timeout: 6))
        screenshot("Landscape-00-Today")

        tapNativeTab("总览", in: app)
        XCTAssertTrue(element("overview-total-duration", in: app).waitForExistence(timeout: 6))
        screenshot("Landscape-01-Overview")

        tapNativeTab("统计", in: app)
        if app.buttons["charts-section-趋势"].waitForExistence(timeout: 4) {
            app.buttons["charts-section-趋势"].tap()
        }
        XCTAssertTrue(element("charts-trend-readout", in: app).waitForExistence(timeout: 6))
        screenshot("Landscape-02-Stats-Trend")

        app.buttons["charts-section-表盘"].tap()
        XCTAssertTrue(element("chronometer-active-reading", in: app).waitForExistence(timeout: 5))
        screenshot("Landscape-03-Stats-Clock")

        app.buttons["charts-section-足迹"].tap()
        XCTAssertTrue(element("calendar-day-reading", in: app).waitForExistence(timeout: 5))
        RunLoop.current.run(until: Date().addingTimeInterval(0.9))
        screenshot("Landscape-04-Stats-Calendar")

        XCUIDevice.shared.orientation = .portrait
    }

    func testLanguageManagedBySystemSettings() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed", "-ResonanceForceLight"]
        app.launch()

        XCTAssertTrue(element("today-total-duration", in: app).waitForExistence(timeout: 15))
        tapNativeTab("总览", in: app)
        XCTAssertTrue(element("overview-total-duration", in: app).waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["耳机回声"].waitForExistence(timeout: 5))

        app.buttons["open-settings-button"].tap()
        XCTAssertTrue(app.navigationBars["设置"].waitForExistence(timeout: 5))
        XCTAssertFalse(element("settings-language-picker", in: app).exists, "应用内语言选择器应已移除，由 iOS 系统设置接管")
        XCTAssertFalse(element("settings-today-presentation-link", in: app).exists, "今日聆听展示方式设置应已移除")
        app.buttons["settings-done-button"].tap()
    }

    @MainActor
    func testThemeColorSwitchingGallery() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed", "-ResonanceForceLight"]
        app.launch()

        XCTAssertTrue(element("today-total-duration", in: app).waitForExistence(timeout: 15))
        tapNativeTab("总览", in: app)
        XCTAssertTrue(element("overview-total-duration", in: app).waitForExistence(timeout: 8))

        // Open Settings -> Theme Color Gallery
        app.buttons["open-settings-button"].tap()
        let themeLink = element("settings-theme-color-link", in: app)
        XCTAssertTrue(themeLink.waitForExistence(timeout: 5))
        themeLink.tap()

        let activeTitle = element("theme-color-active-title", in: app)
        XCTAssertTrue(activeTitle.waitForExistence(timeout: 5))
        screenshot("Theme-01-Gallery-Sapphire")

        // Switch to Emerald and inspect gallery + Overview + 365-day Heatmap Calendar
        let emeraldBtn = element("theme-color-option-emerald", in: app)
        XCTAssertTrue(emeraldBtn.waitForExistence(timeout: 5))
        emeraldBtn.tap()
        XCTAssertTrue(app.staticTexts["翡翠绿"].waitForExistence(timeout: 5))
        screenshot("Theme-02-Gallery-Emerald")

        app.buttons["settings-done-button"].tap()
        XCTAssertTrue(element("overview-total-duration", in: app).waitForExistence(timeout: 6))
        screenshot("Theme-03-Overview-Emerald")

        tapNativeTab("统计", in: app)
        let calBtn = element("charts-section-足迹", in: app)
        XCTAssertTrue(calBtn.waitForExistence(timeout: 6))
        calBtn.tap()
        XCTAssertTrue(element("calendar-day-reading", in: app).waitForExistence(timeout: 6))
        screenshot("Theme-04-Calendar-Emerald")

        // Switch to Amethyst and inspect Overview + Trend
        app.buttons["open-settings-button"].tap()
        XCTAssertTrue(themeLink.waitForExistence(timeout: 5))
        themeLink.tap()
        let amethystBtn = element("theme-color-option-amethyst", in: app)
        XCTAssertTrue(amethystBtn.waitForExistence(timeout: 5))
        amethystBtn.tap()
        screenshot("Theme-05-Gallery-Amethyst")
        app.buttons["settings-done-button"].tap()

        let trendBtn = element("charts-section-趋势", in: app)
        XCTAssertTrue(trendBtn.waitForExistence(timeout: 6))
        trendBtn.tap()
        XCTAssertTrue(element("charts-trend-readout", in: app).waitForExistence(timeout: 6))
        screenshot("Theme-06-Trend-Amethyst")

        // Reset back to default Sapphire cleanly
        app.buttons["open-settings-button"].tap()
        XCTAssertTrue(themeLink.waitForExistence(timeout: 5))
        themeLink.tap()
        let sapphireBtn = element("theme-color-option-sapphire", in: app)
        XCTAssertTrue(sapphireBtn.waitForExistence(timeout: 5))
        sapphireBtn.tap()
        app.buttons["settings-done-button"].tap()
    }

    @MainActor
    func testManyHeadphonesLayout() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed", "-ResonanceManyDevices", "-ResonanceForceLight"]
        app.launch()

        XCUIDevice.shared.orientation = .portrait
        XCTAssertTrue(element("today-total-duration", in: app).waitForExistence(timeout: 15))

        tapNativeTab("耳机", in: app)
        XCTAssertTrue(element("gear-share-title", in: app).waitForExistence(timeout: 8))
        XCTAssertFalse(element("gear-count-badge", in: app).exists)
        screenshot("Many14-Portrait-Gear")

        // On compact width (iPhone portrait), test expanding the 14-device list
        let expandBtn = element("gear-toggle-expand-list", in: app)
        if expandBtn.waitForExistence(timeout: 2) {
            expandBtn.tap()
            screenshot("Many14-Portrait-Gear-Expanded")
        }

        // Switch to Landscape: verify NO sidebar on iPad & height-matched scrollable 14-device pane
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(element("gear-share-title", in: app).waitForExistence(timeout: 8))
        XCTAssertFalse(element("gear-count-badge", in: app).exists)
        screenshot("Many14-Landscape-Gear")

        tapNativeTab("总览", in: app)
        XCTAssertTrue(element("overview-total-duration", in: app).waitForExistence(timeout: 8))
        screenshot("Many14-Landscape-Overview")

        XCUIDevice.shared.orientation = .portrait
    }

    @MainActor
    func testManageHeadphonesToggleAndRestore() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed", "-ResonanceForceLight"]
        app.launch()

        XCTAssertTrue(element("today-total-duration", in: app).waitForExistence(timeout: 15))
        tapNativeTab("总览", in: app)
        let totalEl = element("overview-total-duration", in: app)
        XCTAssertTrue(totalEl.waitForExistence(timeout: 8))
        let originalTotal = totalEl.label
        XCTAssertFalse(originalTotal.isEmpty)

        // 1. Open Settings -> 管理耳机
        app.buttons["open-settings-button"].tap()
        let manageLink = element("settings-manage-headphones-link", in: app)
        XCTAssertTrue(manageLink.waitForExistence(timeout: 5), "设置页应显示管理耳机入口")
        manageLink.tap()

        let toggle0 = app.switches["manage-headphone-toggle-0"].firstMatch
        let toggle1 = app.switches["manage-headphone-toggle-1"].firstMatch
        XCTAssertTrue(toggle0.waitForExistence(timeout: 5), "管理耳机页应展示全部耳机开关")
        XCTAssertTrue(toggle1.exists)
        screenshot("Manage-01-All-Enabled")

        // 2. Batch toggle OFF first two headphones (zero modal alerts, zero redundant "参与统计" / "已排除" tags!)
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '参与统计'")).firstMatch.exists, "管理耳机页不应显示多余的「参与统计」表头文案")
        toggle0.switches.firstMatch.exists ? toggle0.switches.firstMatch.tap() : toggle0.tap()
        toggle1.switches.firstMatch.exists ? toggle1.switches.firstMatch.tap() : toggle1.tap()
        XCTAssertFalse(app.staticTexts["已排除"].exists, "关闭开关后不应显示「已排除」Tag")

        let enableAllBtn = element("manage-headphones-enable-all", in: app)
        XCTAssertTrue(enableAllBtn.waitForExistence(timeout: 5), "关闭部分耳机后应出现全部计入统计按钮")
        screenshot("Manage-02-Two-Excluded")

        app.buttons["settings-done-button"].tap()

        // 3. Verify Overview total duration decreased immediately
        XCTAssertTrue(totalEl.waitForExistence(timeout: 8))
        let reducedTotal = totalEl.label
        XCTAssertNotEqual(reducedTotal, originalTotal, "关闭主力耳机后，总览累计时长应立即剔除对应数据")

        // 4. Verify Gear tab reflects only the 2 remaining headphones cleanly
        tapNativeTab("耳机", in: app)
        XCTAssertTrue(app.buttons["device-inspect-0"].waitForExistence(timeout: 8))
        XCTAssertTrue(element("gear-list-row-0", in: app).waitForExistence(timeout: 5), "耳机页应显示剩余第 1 副耳机")
        XCTAssertTrue(element("gear-list-row-1", in: app).exists, "耳机页应显示剩余第 2 副耳机")
        XCTAssertFalse(element("gear-list-row-2", in: app).exists, "耳机页应仅显示剩余 2 副耳机")
        screenshot("Manage-03-Gear-Filtered")

        // 5. Reopen Settings -> 管理耳机 and tap 全部计入统计
        app.buttons["open-settings-button"].tap()
        XCTAssertTrue(manageLink.waitForExistence(timeout: 5))
        manageLink.tap()
        XCTAssertTrue(enableAllBtn.waitForExistence(timeout: 5))
        enableAllBtn.tap()
        XCTAssertFalse(enableAllBtn.waitForExistence(timeout: 2), "全部启用后应隐藏全部计入统计按钮")
        screenshot("Manage-04-Restored-All")

        app.buttons["settings-done-button"].tap()

        // 6. Verify Overview total duration matches original exact value
        tapNativeTab("总览", in: app)
        XCTAssertTrue(totalEl.waitForExistence(timeout: 8))
        XCTAssertEqual(totalEl.label, originalTotal, "恢复全部耳机后，总览累计时长应完全还原")
    }

    @MainActor
    func testPersonaDarkAirPodsAndPosterSave() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed", "-ResonanceForceDark"]
        app.launch()

        XCTAssertTrue(element("today-total-duration", in: app).waitForExistence(timeout: 15))
        tapNativeTab("总览", in: app)
        XCTAssertTrue(element("overview-total-duration", in: app).waitForExistence(timeout: 8))

        // 1. Scroll Overview to inspect the new NetEase-style Acoustic Persona card in Dark Mode
        let personaCard = element("overview-persona-card", in: app)
        for _ in 0..<4 where !personaCard.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(personaCard.waitForExistence(timeout: 5), "总览页应展示网易云风格声学人格卡片")
        screenshot("Dark-01-Overview-Persona")

        // 2. Inspect Gear tab in Dark Mode (cleaned fringe-free AirPods + Apple.com floating motion)
        tapNativeTab("耳机", in: app)
        XCTAssertTrue(app.buttons["device-inspect-0"].waitForExistence(timeout: 8))
        screenshot("Dark-02-Gear-AirPodsMax")

        // Tap AirPods Pro 2 row in Gear list to focus AirPods Pro in Dark Mode
        let secondDot = element("gear-stage-dot-airpods-pro-2-usbc", in: app)
        if secondDot.waitForExistence(timeout: 3) {
            secondDot.tap()
            screenshot("Dark-03-Gear-AirPodsPro")
        }

        // 3. Open Share Poster Studio, switch to DNA poster, verify Save Image + Share buttons
        let posterBtn = app.buttons["open-poster-studio"].firstMatch
        XCTAssertTrue(posterBtn.waitForExistence(timeout: 5))
        posterBtn.tap()

        let saveBtn = element("poster-save-button", in: app)
        let shareBtn = element("poster-share-button", in: app)
        XCTAssertTrue(saveBtn.waitForExistence(timeout: 8), "分享页底部应显示「保存图片」按钮")
        XCTAssertTrue(shareBtn.waitForExistence(timeout: 5), "分享页底部应显示「分享」按钮")

        let dnaTab = element("poster-style-dna", in: app)
        if dnaTab.waitForExistence(timeout: 5) {
            dnaTab.tap()
            screenshot("Dark-04-Poster-DNA-Save")
        }

        // Tap Share button to verify native UIActivityViewController opens cleanly with Save Image option
        shareBtn.tap()
        let shareOpened = app.otherElements["ActivityListView"].waitForExistence(timeout: 6)
            || app.buttons["存储图像"].waitForExistence(timeout: 2)
            || app.buttons["Save Image"].waitForExistence(timeout: 2)
            || app.buttons["拷贝"].waitForExistence(timeout: 2)
        XCTAssertTrue(shareOpened, "点击分享按钮后应弹出原生系统分享菜单")
        screenshot("Dark-05-Native-Share-Sheet")
    }

    @MainActor
    func testTimeSwipeGesturesOnTrendAndCalendar() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed", "-ResonanceForceLight"]
        app.launch()

        XCTAssertTrue(element("today-total-duration", in: app).waitForExistence(timeout: 15))
        tapNativeTab("统计", in: app)

        // 1. Trend chart (Month view - Apple Health continuous month-by-month scrolling!)
        if app.buttons["charts-section-趋势"].waitForExistence(timeout: 4) {
            app.buttons["charts-section-趋势"].tap()
        }
        let headingEl = element("charts-trend-heading", in: app)
        let spanEl = element("charts-trend-span", in: app)
        let plotEl = element("charts-trend-plot", in: app)
        XCTAssertTrue(headingEl.waitForExistence(timeout: 5))
        XCTAssertTrue(plotEl.waitForExistence(timeout: 5))

        // Default on full history is Month granularity: verify tapping `<` steps by 1 single month!
        let monthUnit = app.buttons["charts-trend-unit-月"]
        if monthUnit.waitForExistence(timeout: 3) {
            monthUnit.tap()
            RunLoop.current.run(until: Date().addingTimeInterval(0.35))
        }
        let initialMonthHeading = headingEl.label
        let earlierBtn = app.buttons["charts-trend-page-earlier"]
        XCTAssertTrue(earlierBtn.waitForExistence(timeout: 4))
        earlierBtn.tap()
        RunLoop.current.run(until: Date().addingTimeInterval(0.6))
        let oneMonthBackHeading = headingEl.label
        XCTAssertNotEqual(oneMonthBackHeading, initialMonthHeading, "月视图点按左箭头应向左滑动 1 个月")
        screenshot("Swipe-00-Trend-MonthByMonth-1Step")

        // Gentle horizontal drag on Month chart -> continuously scrolls month-by-month!
        let dragStart = plotEl.coordinate(withNormalizedOffset: CGVector(dx: 0.35, dy: 0.5))
        let dragEnd = plotEl.coordinate(withNormalizedOffset: CGVector(dx: 0.58, dy: 0.5))
        dragStart.press(forDuration: 0.02, thenDragTo: dragEnd)
        RunLoop.current.run(until: Date().addingTimeInterval(0.7))
        let draggedMonthHeading = headingEl.label
        XCTAssertNotEqual(draggedMonthHeading, oneMonthBackHeading, "月视图手势轻滑应按月连续平滑滑动")
        XCTAssertTrue(spanEl.exists)
        screenshot("Swipe-01-Trend-MonthByMonth-Drag")

        // Day granularity: swipe right -> scrolls earlier days smoothly, swipe left -> returns
        let dayUnit = app.buttons["charts-trend-unit-日"]
        XCTAssertTrue(dayUnit.waitForExistence(timeout: 5))
        dayUnit.tap()
        RunLoop.current.run(until: Date().addingTimeInterval(0.4))
        let initialDayHeading = headingEl.label
        plotEl.swipeRight()
        RunLoop.current.run(until: Date().addingTimeInterval(0.8))
        let earlierDayHeading = headingEl.label
        XCTAssertNotEqual(earlierDayHeading, initialDayHeading, "日视图向右滑动应连续滑向更早日期")
        screenshot("Swipe-01b-Trend-Day-Earlier")

        // 2. Calendar card: swipe right -> previous month, swipe left -> next month
        let calBtn = app.buttons["charts-section-足迹"]
        XCTAssertTrue(calBtn.waitForExistence(timeout: 5))
        calBtn.tap()

        let monthTitleEl = element("calendar-month-title", in: app)
        let calPagerEl = element("calendar-month-pager", in: app)
        XCTAssertTrue(monthTitleEl.waitForExistence(timeout: 6))
        XCTAssertTrue(calPagerEl.waitForExistence(timeout: 6))
        RunLoop.current.run(until: Date().addingTimeInterval(0.5))

        // Scroll slightly so the calendar grid is fully centered on screen
        if !calPagerEl.isHittable {
            app.swipeUp()
            RunLoop.current.run(until: Date().addingTimeInterval(0.4))
        }
        let initialMonthTitle = monthTitleEl.label

        calPagerEl.swipeRight()
        RunLoop.current.run(until: Date().addingTimeInterval(0.6))
        let prevMonthTitle = monthTitleEl.label
        XCTAssertNotEqual(prevMonthTitle, initialMonthTitle, "向右滑动月历应切换到上一个月")
        screenshot("Swipe-02-Calendar-PrevMonth")

        calPagerEl.swipeLeft()
        RunLoop.current.run(until: Date().addingTimeInterval(0.6))
        XCTAssertEqual(monthTitleEl.label, initialMonthTitle, "向左滑动月历应切回当前月")
    }

    @MainActor
    func testDayDetailBreakdown() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed", "-ResonanceForceLight"]
        app.launch()

        XCTAssertTrue(element("today-total-duration", in: app).waitForExistence(timeout: 15))
        tapNativeTab("统计", in: app)

        let calBtn = app.buttons["charts-section-足迹"]
        XCTAssertTrue(calBtn.waitForExistence(timeout: 5))
        calBtn.tap()

        let reading = element("calendar-day-reading", in: app)
        XCTAssertTrue(reading.waitForExistence(timeout: 6))
        reading.tap()

        XCTAssertTrue(element("day-detail-devices-title", in: app).waitForExistence(timeout: 5), "当日详情应展示当日使用耳机")
        XCTAssertTrue(element("day-detail-timeline-title", in: app).waitForExistence(timeout: 5), "当日详情应展示使用时段")
        XCTAssertTrue(element("day-detail-device-0", in: app).exists, "当日详情应列出至少一副耳机")
        XCTAssertTrue(element("day-detail-session-0", in: app).exists, "当日详情应列出至少一条时段记录")
        XCTAssertFalse(element("day-detail-toggle-sessions", in: app).exists, "使用时段应全部展示，不应收起")
        screenshot("DayDetail-01-Overview")

        if element("day-detail-device-1", in: app).exists {
            element("day-detail-device-0", in: app).tap()
            screenshot("DayDetail-02-Filtered")
        }
    }

    func testPhase1AcousticSanctuaryPaceAndDeviceScope() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed"]
        app.launch()

        // 1. Today tab: Circadian Pace trajectory + 48pt interactive session ribbon & row sync
        XCTAssertTrue(element("today-total-duration", in: app).waitForExistence(timeout: 15))
        let paceCard = element("today-pace-card", in: app)
        XCTAssertTrue(paceCard.waitForExistence(timeout: 6), "今日页应展示实时节奏对照卡")
        screenshot("Phase1-01-Today-LivePace")

        app.swipeUp()
        let ribbon = element("today-session-ribbon", in: app)
        XCTAssertTrue(ribbon.waitForExistence(timeout: 5), "今日页应渲染 48pt 声压分段条")
        let session0 = app.buttons["today-detail-session-0"]
        if session0.waitForExistence(timeout: 4) {
            session0.tap()
            RunLoop.current.run(until: Date().addingTimeInterval(0.35))
        }
        screenshot("Phase1-02-Today-SessionRibbon")

        // 2. Unified Filter Sheet on Overview (combines Time Range + Headphone scope in one panel)
        tapNativeTab("总览", in: app)
        XCTAssertTrue(element("overview-total-duration", in: app).waitForExistence(timeout: 8))
        let filterButton = app.buttons["top-filter-button"]
        XCTAssertTrue(filterButton.waitForExistence(timeout: 5), "总览页顶栏应提供统一筛选入口")
        filterButton.tap()
        XCTAssertTrue(element("filter-range-card", in: app).waitForExistence(timeout: 4))
        let secondOption = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'filter-device-' AND identifier != 'filter-device-all'")).firstMatch
        if secondOption.waitForExistence(timeout: 4) {
            secondOption.tap()
            let range30 = app.buttons["filter-range-30"]
            if range30.waitForExistence(timeout: 2) {
                range30.tap()
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.35))
            screenshot("Phase1-03a-UnifiedFilterSheet")
            let doneBtn = app.buttons["filter-done-button"]
            if doneBtn.waitForExistence(timeout: 2) {
                doneBtn.tap()
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.55))
            screenshot("Phase1-03-Overview-ScopedDevice")
            filterButton.tap()
            let resetBtn = app.buttons["filter-reset-button"]
            if resetBtn.waitForExistence(timeout: 3) && resetBtn.isEnabled {
                resetBtn.tap()
            } else {
                let allBtn = app.buttons["filter-device-all"]
                if allBtn.waitForExistence(timeout: 2) { allBtn.tap() }
                let allRange = app.buttons["filter-range-0"]
                if allRange.waitForExistence(timeout: 2) { allRange.tap() }
            }
            if doneBtn.waitForExistence(timeout: 2) {
                doneBtn.tap()
                RunLoop.current.run(until: Date().addingTimeInterval(0.45))
            }
        }

        // 3. Stats -> Pure 24h Clock & removed Sound Pressure section/lens checks
        tapNativeTab("统计", in: app)
        let clockTab = element("charts-section-表盘", in: app)
        XCTAssertTrue(clockTab.waitForExistence(timeout: 8))
        XCTAssertFalse(element("charts-section-声压", in: app).exists, "统计页不应再包含声压页签")
        clockTab.tap()
        XCTAssertTrue(element("chronometer-active-reading", in: app).waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["chronometer-lens-level"].exists, "24h 表盘不应再包含时长/声压切换开关")
        XCTAssertFalse(app.buttons["matrix-lens-level"].exists, "星期与时段矩阵不应再包含时长/声压切换开关")
        screenshot("Phase1-04-Clock-UnifiedDuration")
    }

    private func tapNativeTab(_ title: String, in app: XCUIApplication) {
        let tabBarBtn = app.tabBars.buttons[title].firstMatch
        if tabBarBtn.waitForExistence(timeout: 2.0) {
            tabBarBtn.tap()
            return
        }
        // iPadOS / iPhone Duo .sidebarAdaptable renders sidebar items inside collectionViews/outlines or plain buttons
        let sidebarText = app.collectionViews.staticTexts[title].firstMatch
        if sidebarText.waitForExistence(timeout: 1.5) && sidebarText.isHittable {
            sidebarText.tap()
            return
        }
        let fallbackBtn = app.buttons[title].firstMatch
        if fallbackBtn.waitForExistence(timeout: 1.5) && fallbackBtn.isHittable {
            fallbackBtn.tap()
            return
        }
        let anyStatic = app.staticTexts[title].firstMatch
        if anyStatic.waitForExistence(timeout: 1.0) && anyStatic.isHittable {
            anyStatic.tap()
            return
        }
        // iOS 26+ .tabBarMinimizeBehavior(.onScrollDown) may keep the bottom bar collapsed; expand it first.
        for _ in 0..<2 {
            app.swipeDown()
            if tabBarBtn.waitForExistence(timeout: 2.0) {
                tabBarBtn.tap()
                return
            }
        }
        let minimizedPill = app.tabBars.firstMatch.buttons.firstMatch
        if minimizedPill.exists {
            minimizedPill.tap()
            if tabBarBtn.waitForExistence(timeout: 3.0) {
                tabBarBtn.tap()
                return
            }
        }
        tabBarBtn.tap()
    }

    private func element(_ identifier: String, in app: XCUIApplication) -> XCUIElement {
        app.descendants(matching: .any).matching(identifier: identifier).firstMatch
    }

    private func screenshot(_ name: String) {
        RunLoop.current.run(until: Date().addingTimeInterval(0.65))
        let shot = XCUIApplication().windows.firstMatch.exists
            ? XCUIApplication().screenshot()
            : XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
