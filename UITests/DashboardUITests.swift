import XCTest

@MainActor final class DashboardUITests: XCTestCase {
    private let launchSettings = ["-healthRequestShown", "NO", "-ResonanceResetLanguage", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]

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
        XCTAssertTrue(element("settings-health-status", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue(element("settings-health-guide", in: app).exists, "未授权时设置页应展示清晰的 Apple 健康开启指引")
        screenshot("01-9.2未授权设置页")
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

        // 1. Overview: compact top bar + centered Apple page indicator
        XCTAssertTrue(element("overview-total-duration", in: app).waitForExistence(timeout: 15))
        screenshot("02-总览-全部耳机")

        // 2. Top-bar compact time range menu
        let rangeMenu = app.buttons["top-range-menu"]
        XCTAssertTrue(rangeMenu.waitForExistence(timeout: 4))
        rangeMenu.tap()
        let r30 = app.buttons["inline-range-30"]
        if r30.waitForExistence(timeout: 3) {
            r30.tap()
            rangeMenu.tap()
            let rAll = app.buttons["inline-range-0"]
            if rAll.waitForExistence(timeout: 3) { rAll.tap() }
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
    }

    func testResonance82DarkAndEnglish() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-healthRequestShown", "NO", "-ResonanceResetLanguage", "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-ResonanceUITestSeed", "-ResonanceForceDark"]
        app.launch()

        XCTAssertTrue(element("overview-total-duration", in: app).waitForExistence(timeout: 15))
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
        XCTAssertTrue(element("overview-total-duration", in: app).waitForExistence(timeout: 15))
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

    func testLiveLanguageSwitchingUpdatesOuterUI() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed", "-ResonanceForceLight"]
        app.launch()

        // 1. Starts in Simplified Chinese
        XCTAssertTrue(element("overview-total-duration", in: app).waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["耳机回声"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["累计收听"].exists)
        XCTAssertTrue(app.staticTexts["日均时长"].exists)

        // 2. Open Settings and switch language to English
        app.buttons["open-settings-button"].tap()
        let picker = element("settings-language-picker", in: app)
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        picker.tap()
        let englishOption = app.buttons["English"].firstMatch
        XCTAssertTrue(englishOption.waitForExistence(timeout: 5))
        englishOption.tap()

        // Settings sheet itself updates to English and stays open
        XCTAssertTrue(app.navigationBars["Settings"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["Done"].waitForExistence(timeout: 5))
        app.buttons["settings-done-button"].tap()

        // 3. Outer Overview UI must update immediately to English (top bar, Hero card, Bento, Tab bar)
        XCTAssertTrue(app.staticTexts["Resonance"].waitForExistence(timeout: 5), "外层顶部标题应立即切换为英文")
        XCTAssertTrue(app.staticTexts["Total Listening"].waitForExistence(timeout: 5), "总览主卡应立即切换为英文")
        XCTAssertTrue(app.staticTexts["Avg Volume"].exists, "总览主卡音量标签应立即切换为英文")
        XCTAssertTrue(app.staticTexts["Daily Avg"].exists, "总览 Bento 卡片应立即切换为英文")
        XCTAssertFalse(app.staticTexts["累计收听"].exists, "不应残留旧语言文案")

        // 4. Native Tab Bar & Stats tab update to English
        tapNativeTab("Stats", in: app)
        XCTAssertTrue(app.staticTexts["Stats"].waitForExistence(timeout: 5))
        XCTAssertTrue(element("charts-trend-readout", in: app).waitForExistence(timeout: 6))

        // 5. Gear tab updates to English (including headphone edition subtitle)
        tapNativeTab("Gear", in: app)
        XCTAssertTrue(app.staticTexts["Gear"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["device-inspect-0"].waitForExistence(timeout: 6))

        // 6. Switch back to Simplified Chinese and verify live round-trip
        app.buttons["open-settings-button"].tap()
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        picker.tap()
        let zhOption = app.buttons["简体中文"].firstMatch
        XCTAssertTrue(zhOption.waitForExistence(timeout: 5))
        zhOption.tap()
        XCTAssertTrue(app.navigationBars["设置"].waitForExistence(timeout: 5))
        app.buttons["settings-done-button"].tap()

        tapNativeTab("总览", in: app)
        XCTAssertTrue(app.staticTexts["耳机回声"].waitForExistence(timeout: 5), "切回中文后外层标题应立即更新")
        XCTAssertTrue(app.staticTexts["累计收听"].waitForExistence(timeout: 5), "切回中文后总览主卡应立即更新")
    }

    @MainActor
    func testThemeColorSwitchingGallery() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed", "-ResonanceForceLight"]
        app.launch()

        XCTAssertTrue(element("overview-total-duration", in: app).waitForExistence(timeout: 15))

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
        XCTAssertTrue(element("overview-total-duration", in: app).waitForExistence(timeout: 15))

        tapNativeTab("耳机", in: app)
        XCTAssertTrue(element("gear-count-badge", in: app).waitForExistence(timeout: 8))
        screenshot("Many14-Portrait-Gear")

        // On compact width (iPhone portrait), test expanding the 14-device list
        let expandBtn = element("gear-toggle-expand-list", in: app)
        if expandBtn.waitForExistence(timeout: 2) {
            expandBtn.tap()
            screenshot("Many14-Portrait-Gear-Expanded")
        }

        // Switch to Landscape: verify NO sidebar on iPad & height-matched scrollable 14-device pane
        XCUIDevice.shared.orientation = .landscapeLeft
        XCTAssertTrue(element("gear-count-badge", in: app).waitForExistence(timeout: 8))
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

        let totalEl = element("overview-total-duration", in: app)
        XCTAssertTrue(totalEl.waitForExistence(timeout: 15))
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

        // 2. Batch toggle OFF first two headphones (zero modal alerts!)
        toggle0.switches.firstMatch.exists ? toggle0.switches.firstMatch.tap() : toggle0.tap()
        toggle1.switches.firstMatch.exists ? toggle1.switches.firstMatch.tap() : toggle1.tap()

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
        XCTAssertTrue(app.staticTexts["共 2 副耳机"].waitForExistence(timeout: 5), "耳机页应仅显示剩余 2 副耳机")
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

        XCTAssertTrue(element("overview-total-duration", in: app).waitForExistence(timeout: 15))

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
        let attachment = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
