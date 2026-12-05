import XCTest

@MainActor final class DashboardUITests: XCTestCase {
    private let launchSettings = ["-healthRequestShown", "NO", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]

    override func setUp() async throws {
        try await super.setUp()
        await MainActor.run { XCUIDevice.shared.orientation = .portrait }
    }

    func testBriefingScheduleUpdatesWhenMonthlyNotificationsChange() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + [
            "-ResonanceUITestSeed", "-ResonanceStartTab", "overview",
            "-briefing.masterEnabled", "YES", "-briefing.monthlyHour", "9", "-briefing.monthlyMinute", "30"
        ]
        app.launch()

        let settings = app.buttons["open-settings-button"]
        XCTAssertTrue(settings.waitForExistence(timeout: 15))
        settings.tap()
        let notifications = app.buttons["settings-notifications-link"]
        XCTAssertTrue(notifications.waitForExistence(timeout: 5))
        notifications.tap()

        let daily = app.buttons["notifications-daily-schedule"]
        let weekly = app.buttons["notifications-weekly-schedule"]
        let monthly = app.buttons["notifications-monthly-schedule"]
        XCTAssertTrue(daily.waitForExistence(timeout: 5))
        XCTAssertTrue(weekly.exists)
        XCTAssertTrue(monthly.exists)
        let dailyStatus = daily.value as? String
        let weeklyStatus = weekly.value as? String

        monthly.tap()
        let toggle = app.switches["notifications-monthly-toggle"]
        let control = toggle.switches.firstMatch
        let time = element("notifications-monthly-time", in: app)
        XCTAssertTrue(control.waitForExistence(timeout: 5))
        let initiallyEnabled = toggle.value as? String == "1"
        if initiallyEnabled {
            control.tap()
        }
        XCTAssertTrue(time.waitForNonExistence(timeout: 5))
        control.tap()
        XCTAssertTrue(time.waitForExistence(timeout: 5))
        app.navigationBars["月报"].buttons.firstMatch.tap()
        XCTAssertTrue(monthly.waitForExistence(timeout: 5))
        XCTAssertTrue(
            monthly.label.contains("每月 1 日") || (monthly.value as? String)?.contains("每月 1 日") == true
        )
        XCTAssertEqual(daily.value as? String, dailyStatus)
        XCTAssertEqual(weekly.value as? String, weeklyStatus)
        screenshot("Briefing-Schedules")

        monthly.tap()
        control.tap()
        XCTAssertTrue(time.waitForNonExistence(timeout: 5))
        app.navigationBars["月报"].buttons.firstMatch.tap()
        XCTAssertTrue(monthly.waitForExistence(timeout: 5))
        XCTAssertTrue(monthly.label.contains("已关闭") || monthly.value as? String == "已关闭")
        if initiallyEnabled {
            monthly.tap()
            control.tap()
        }
    }

    func testCalendarKeepsItsMonthWhileHeadphoneFilterLoads() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + [
            "-ResonanceUITestSeed", "-ResonanceStartTab", "calendar", "-ResonanceUITestSlowCalendarFilter"
        ]
        app.launch()

        let filter = app.buttons["top-filter-button"]
        let month = app.buttons["calendar-month-jump-button"]
        let loading = element("calendar-loading", in: app)
        XCTAssertTrue(month.waitForExistence(timeout: 10))
        let initialMonth = month.label
        let heatmap = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", " / ")).firstMatch
        XCTAssertTrue(heatmap.exists)
        let initialCount = heatmap.label

        func select(_ headphone: XCUIElement) {
            filter.tap()
            XCTAssertTrue(headphone.waitForExistence(timeout: 5))
            headphone.tap()
            app.buttons["filter-done-button"].tap()
        }

        let historical = app.buttons.matching(
            NSPredicate(format: "identifier BEGINSWITH %@ AND identifier ENDSWITH %@", "filter-device-", "|airpods-pro-1")
        ).firstMatch
        select(historical)
        XCTAssertTrue(month.exists, "The calendar should stay visible while the filter loads")
        XCTAssertTrue(loading.waitForExistence(timeout: 2))
        XCTAssertFalse(month.isEnabled)
        screenshot("Calendar-Filter-Loading")
        XCTAssertTrue(loading.waitForNonExistence(timeout: 10))
        XCTAssertTrue(month.isEnabled)
        XCTAssertEqual(month.label, initialMonth)
        let historicalCount = heatmap.label
        XCTAssertTrue(historicalCount.hasPrefix("使用 0 / "), "This device has recordings outside the heatmap window")

        select(app.buttons["filter-device-all"])
        XCTAssertEqual(heatmap.label, initialCount)
        XCTAssertEqual(month.label, initialMonth)
        select(historical)
        XCTAssertFalse(loading.exists)
        XCTAssertEqual(heatmap.label, historicalCount)
        XCTAssertEqual(month.label, initialMonth)
    }

    func testCalendarCanBrowseOlderMonthsWithThirtyDayFilter() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + [
            "-ResonanceUITestSeed", "-ResonanceStartTab", "listening"
        ]
        app.launch()

        let filter = app.buttons["top-filter-button"]
        XCTAssertTrue(filter.waitForExistence(timeout: 15))
        filter.tap()
        let thirtyDays = app.buttons["filter-range-30"]
        XCTAssertTrue(thirtyDays.waitForExistence(timeout: 5))
        thirtyDays.tap()
        let done = app.buttons["filter-done-button"]
        done.tap()
        XCTAssertTrue((filter.value as? String)?.contains("30 天") == true)

        let calendarTab = app.buttons["listening-chart-calendar"]
        XCTAssertTrue(calendarTab.waitForExistence(timeout: 5))
        calendarTab.tap()
        let jump = app.buttons["calendar-month-jump-button"]
        XCTAssertTrue(jump.waitForExistence(timeout: 15))
        XCTAssertTrue(app.staticTexts["近半年记录"].exists)
        let calendar = Calendar.current
        let end = try XCTUnwrap(calendar.dateInterval(of: .day, for: Date())?.end)
        let start = try XCTUnwrap(calendar.date(byAdding: .month, value: -6, to: end))
        let heatmapDays = try XCTUnwrap(calendar.dateComponents([.day], from: start, to: end).day)
        let heatmapCount = app.staticTexts.matching(NSPredicate(format: "label ENDSWITH %@", "/ \(heatmapDays) 天")).firstMatch
        XCTAssertTrue(heatmapCount.exists, "热力图应统计近六个月的数据")
        jump.tap()
        let year = element("month-jump-year-title", in: app)
        XCTAssertTrue(year.waitForExistence(timeout: 5))
        let initialYear = try XCTUnwrap(Int(year.label))
        let previousYear = app.buttons["month-jump-prev-year"]
        XCTAssertEqual(previousYear.label, "上一年")
        XCTAssertTrue(previousYear.isEnabled, "选择近 30 天后，日历仍应能浏览去年的月份")
        previousYear.tap()
        XCTAssertTrue(app.staticTexts[String(initialYear - 1)].waitForExistence(timeout: 5))
        XCTAssertEqual(app.buttons["month-jump-next-year"].label, "下一年")
        let july = app.buttons["month-jump-\(initialYear - 1)-7"]
        XCTAssertTrue(july.waitForExistence(timeout: 5))
        XCTAssertTrue(july.isEnabled)
        july.tap()
        XCTAssertTrue(jump.waitForExistence(timeout: 5))
        XCTAssertTrue(jump.label.contains("\(initialYear - 1)年7月"))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "trend-calendar-\(initialYear - 1)-07-")).firstMatch.exists)

        filter.tap()
        XCTAssertTrue(done.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["filter-range-30"].exists)
        done.tap()

        app.buttons["listening-back"].tap()
        app.buttons["listening-chart-trend"].tap()
        XCTAssertTrue(element("charts-trend-readout", in: app).waitForExistence(timeout: 5))
        XCTAssertTrue((filter.value as? String)?.contains("30 天") == true)
    }

    func testWeeklyScheduleStaysInPlaceWhileInspecting() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed", "-ResonanceStartTab", "clock", "-ResonanceForceLight"]
        app.launch()

        let chart = element("timing-weekly-schedule", in: app)
        let context = element("timing-chart-context", in: app)
        let comparison = element("timing-comparison-title", in: app)
        let details = app.buttons["timing-open-day-detail"]
        XCTAssertTrue(element("chronometer-active-reading", in: app).waitForExistence(timeout: 10))
        for _ in 0..<4 {
            if chart.isHittable && comparison.isHittable && context.isHittable { break }
            app.swipeUp(velocity: .slow)
        }
        XCTAssertTrue(chart.isHittable)
        XCTAssertTrue(context.isHittable)
        XCTAssertTrue(comparison.isHittable)
        XCTAssertTrue(details.exists)
        XCTAssertTrue(element("timing-weekday-picker", in: app).exists)

        let idleChart = chart.frame
        let idleComparisonY = comparison.frame.minY
        let peak = context.label.split(separator: " ")
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        let weekdays = Array(formatter.shortWeekdaySymbols.dropFirst()) + formatter.shortWeekdaySymbols.prefix(1)
        let peakDay = try XCTUnwrap(peak.first.flatMap { weekdays.firstIndex(of: String($0)) })
        let peakHour = try XCTUnwrap(peak.last.flatMap { Int($0.prefix(2)) })
        let nextDay = (peakDay + 1) % weekdays.count

        // The canvas is 268 points high, with plot insets of 4/44 and 8/26.
        func point(day: Int, hour: Int) -> XCUICoordinate {
            chart.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(
                dx: 4 + (CGFloat(day) + 0.5) * (idleChart.width - 48) / 7,
                dy: 8 + (CGFloat(hour) + 0.5) * (268 - 34) / 24
            ))
        }
        func assertLayout(file: StaticString = #filePath, line: UInt = #line) {
            XCTAssertEqual(chart.frame.minY, idleChart.minY, accuracy: 1, file: file, line: line)
            XCTAssertEqual(comparison.frame.minY, idleComparisonY, accuracy: 1, file: file, line: line)
        }

        point(day: peakDay, hour: peakHour).tap()
        XCTAssertTrue(details.waitForExistence(timeout: 3))
        assertLayout()
        screenshot("Weekly-Schedule-Selected")

        // The seeded report has no sessions at 02:00. Move from a populated cell into an empty one.
        point(day: peakDay, hour: peakHour).press(forDuration: 0.25, thenDragTo: point(day: nextDay, hour: 2))
        XCTAssertTrue(context.label.hasPrefix("\(weekdays[nextDay]) 02:00"), context.label)
        assertLayout()

        point(day: nextDay, hour: 2).press(forDuration: 0.25, thenDragTo: point(day: peakDay, hour: 2))
        XCTAssertTrue(context.label.hasPrefix("\(weekdays[peakDay]) 02:00"), context.label)
        assertLayout()
        details.tap()
        let detailDay = element("timing-detail-period", in: app)
        XCTAssertTrue(detailDay.waitForExistence(timeout: 5))
        XCTAssertEqual(detailDay.label, formatter.weekdaySymbols[(peakDay + 1) % 7])

        app.buttons["完成"].tap()
        XCTAssertTrue(context.waitForExistence(timeout: 5))
        context.tap()
        XCTAssertTrue(details.exists)
        assertLayout()
    }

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
        let methodology = element("settings-methodology-link", in: app)
        for _ in 0..<4 where !methodology.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(methodology.isHittable)
        methodology.tap()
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
        tapNativeTab("聆听", in: app)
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
            app.buttons["listening-back"].tap()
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
        openListeningChart("trend", in: app)
        XCTAssertTrue(element("charts-trend-readout", in: app).waitForExistence(timeout: 6))
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label CONTAINS '当前仅看'")).firstMatch.exists, "统计页不应再受单耳机筛选影响")
        app.swipeUp()
        XCTAssertTrue(element("highlights-facts-title", in: app).waitForExistence(timeout: 5))
        screenshot("06-统计-趣味洞察")

        // 7. Stats -> 日历 (Sapphire Heatmap + real L->R gradient reveal + Month Ribbon + Year×Month Grid)
        app.swipeDown()
        openListeningChart("calendar", in: app)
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
        tapNativeTab("Listening", in: app)
        XCTAssertTrue(element("overview-total-duration", in: app).waitForExistence(timeout: 8))
        app.buttons["open-poster-studio"].tap()
        let awardsTab = app.buttons["poster-style-awards"]
        XCTAssertTrue(awardsTab.waitForExistence(timeout: 5))
        awardsTab.tap()
        screenshot("EN-Dark-01-AwardsPoster")
        app.buttons["Done"].firstMatch.tap()

        openListeningChart("trend", tab: "Listening", in: app)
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

    func testChronometerStaysInPlaceWhenResetAppears() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed"]
        app.launch()

        XCTAssertTrue(element("today-total-duration", in: app).waitForExistence(timeout: 15))
        openListeningChart("clock", in: app)

        let dial = app.descendants(matching: .any).matching(
            NSPredicate(format: "label == %@ AND value CONTAINS %@", "24 小时分布", ":00")
        ).firstMatch
        let reset = app.buttons["回到峰值"]
        XCTAssertTrue(dial.waitForExistence(timeout: 6))
        XCTAssertFalse(reset.exists)
        let peakReading = dial.value as? String
        let peakFrame = dial.frame

        let selectionOffset = peakReading?.hasPrefix("00:00") == true ? 0.8 : 0.2
        dial.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: selectionOffset)).tap()
        XCTAssertTrue(reset.waitForExistence(timeout: 5))
        XCTAssertNotEqual(dial.value as? String, peakReading)
        XCTAssertEqual(dial.frame.minY, peakFrame.minY, accuracy: 1, "The dial should stay in place when the reset button appears")

        reset.tap()
        XCTAssertTrue(reset.waitForNonExistence(timeout: 5))
        XCTAssertEqual(dial.value as? String, peakReading)
        XCTAssertEqual(dial.frame.minY, peakFrame.minY, accuracy: 1)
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

        tapNativeTab("聆听", in: app)
        XCTAssertTrue(element("overview-total-duration", in: app).waitForExistence(timeout: 8))
        screenshot("Portrait-01-Overview")

        openListeningChart("trend", in: app)
        XCTAssertTrue(element("charts-trend-readout", in: app).waitForExistence(timeout: 6))
        screenshot("Portrait-02-Stats-Trend")

        openListeningChart("clock", in: app)
        XCTAssertTrue(element("chronometer-active-reading", in: app).waitForExistence(timeout: 5))
        screenshot("Portrait-03-Stats-Clock")

        openListeningChart("calendar", in: app)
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

        tapNativeTab("聆听", in: app)
        let back = app.buttons["listening-back"]
        if back.exists { back.tap() }
        XCTAssertTrue(element("overview-total-duration", in: app).waitForExistence(timeout: 6))
        screenshot("Landscape-01-Overview")

        openListeningChart("trend", in: app)
        XCTAssertTrue(element("charts-trend-readout", in: app).waitForExistence(timeout: 6))
        screenshot("Landscape-02-Stats-Trend")

        openListeningChart("clock", in: app)
        XCTAssertTrue(element("chronometer-active-reading", in: app).waitForExistence(timeout: 5))
        screenshot("Landscape-03-Stats-Clock")

        openListeningChart("calendar", in: app)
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
        tapNativeTab("聆听", in: app)
        XCTAssertTrue(element("overview-total-duration", in: app).waitForExistence(timeout: 8))
        XCTAssertTrue(app.staticTexts["聆听"].firstMatch.waitForExistence(timeout: 5))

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
        tapNativeTab("聆听", in: app)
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

        openListeningChart("calendar", in: app)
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

        openListeningChart("trend", in: app)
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

        tapNativeTab("聆听", in: app)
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
        tapNativeTab("聆听", in: app)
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
        tapNativeTab("聆听", in: app)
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
        tapNativeTab("聆听", in: app)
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

        let secondDevice = app.buttons["gear-list-row-1"]
        if secondDevice.waitForExistence(timeout: 3) {
            secondDevice.tap()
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

    func testChartTimeControlsWorkWithSwipeBack() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed", "-ResonanceForceLight", "-ResonanceStartTab", "listening"]
        app.launch()

        let back = app.buttons["listening-back"]
        func swipeBack(on surface: XCUIElement) {
            let y = (surface.frame.midY - app.frame.minY) / app.frame.height
            let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: y))
            let end = app.coordinate(withNormalizedOffset: CGVector(dx: 0.96, dy: y))
            start.press(forDuration: 0.02, thenDragTo: end, withVelocity: .fast, thenHoldForDuration: 0)
        }

        let trend = app.buttons["listening-chart-trend"]
        XCTAssertTrue(trend.waitForExistence(timeout: 15))
        trend.tap()
        let plot = element("charts-trend-plot", in: app)
        let heading = element("charts-trend-heading", in: app)
        XCTAssertTrue(plot.waitForExistence(timeout: 8))
        XCTAssertTrue(heading.exists)
        let initialHeading = heading.label
        app.buttons["charts-trend-page-earlier"].tap()
        let changedHeading = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", initialHeading), object: heading)
        XCTAssertEqual(XCTWaiter.wait(for: [changedHeading], timeout: 5), .completed)
        let earlierHeading = heading.label
        plot.swipeLeft()
        let swipedHeading = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label != %@", earlierHeading), object: heading)
        XCTAssertEqual(XCTWaiter.wait(for: [swipedHeading], timeout: 5), .completed)
        XCTAssertTrue(back.exists)

        swipeBack(on: plot)
        XCTAssertTrue(back.waitForNonExistence(timeout: 5), "A swipe from the leading edge beside the trend plot should return")

        let calendar = app.buttons["listening-chart-calendar"]
        XCTAssertTrue(calendar.waitForExistence(timeout: 5))
        calendar.tap()
        let month = element("calendar-month-title", in: app)
        XCTAssertTrue(month.waitForExistence(timeout: 8))
        let currentMonth = month.label
        app.buttons["calendar-prev-month"].tap()
        XCTAssertNotEqual(month.label, currentMonth)
        let pager = element("calendar-month-pager", in: app)
        for _ in 0..<2 where !pager.isHittable { app.swipeUp() }
        XCTAssertTrue(pager.isHittable)
        let visiblePager = pager.frame.intersection(app.frame)
        XCTAssertFalse(visiblePager.isEmpty)
        let pagerY = (visiblePager.midY - app.frame.minY) / app.frame.height
        let right = app.coordinate(withNormalizedOffset: CGVector(dx: 0.78, dy: pagerY))
        let left = app.coordinate(withNormalizedOffset: CGVector(dx: 0.22, dy: pagerY))
        right.press(forDuration: 0.02, thenDragTo: left, withVelocity: .fast, thenHoldForDuration: 0)
        let nextMonth = XCTNSPredicateExpectation(predicate: NSPredicate(format: "label == %@", currentMonth), object: month)
        XCTAssertEqual(XCTWaiter.wait(for: [nextMonth], timeout: 5), .completed, "Calendar stayed on \(month.label) after a drag through \(visiblePager)")
        XCTAssertTrue(back.exists)

        swipeBack(on: pager)
        XCTAssertTrue(back.waitForNonExistence(timeout: 5), "A swipe from the leading edge beside the month grid should return")
        XCTAssertTrue(calendar.waitForExistence(timeout: 5))
    }

    @MainActor
    func testDayDetailBreakdown() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed", "-ResonanceForceLight"]
        app.launch()

        XCTAssertTrue(element("today-total-duration", in: app).waitForExistence(timeout: 15))
        tapNativeTab("聆听", in: app)

        let calBtn = app.buttons["listening-chart-calendar"]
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

        let paceHelp = app.buttons["today-pace-info"]
        let baseline = app.staticTexts["today-pace-baseline"]
        func openPaceHelp() {
            for _ in 0..<4 where !paceHelp.isHittable {
                app.swipeUp()
            }
            XCTAssertTrue(paceHelp.isHittable)
            paceHelp.tap()
            XCTAssertTrue(baseline.waitForExistence(timeout: 5))
        }
        func closePaceHelp() {
            let y = paceHelp.frame.midY > app.frame.midY ? 0.15 : 0.85
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: y)).tap()
            XCTAssertTrue(baseline.waitForNonExistence(timeout: 5))
        }
        XCTAssertFalse(baseline.exists)
        openPaceHelp()
        let originalBaseline = baseline.label
        XCTAssertTrue(originalBaseline.hasPrefix("由最近") && originalBaseline.hasSuffix("数据计算得出"))
        XCTAssertTrue(originalBaseline.contains("天") || originalBaseline.contains("个周末"))
        screenshot("Phase1-01b-Today-PaceHelp")
        closePaceHelp()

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
        tapNativeTab("聆听", in: app)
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
            tapNativeTab("今日", in: app)
            openPaceHelp()
            XCTAssertEqual(baseline.label, originalBaseline, "今日基准取近期历史，与总览筛选无关")
            closePaceHelp()
            tapNativeTab("聆听", in: app)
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

        // The listening tab still exposes the duration-only clock.
        tapNativeTab("聆听", in: app)
        let clockTab = app.buttons["listening-chart-clock"]
        XCTAssertTrue(clockTab.waitForExistence(timeout: 8))
        XCTAssertFalse(element("charts-section-声压", in: app).exists, "统计页不应再包含声压页签")
        clockTab.tap()
        XCTAssertTrue(element("chronometer-active-reading", in: app).waitForExistence(timeout: 6))
        XCTAssertFalse(app.buttons["chronometer-lens-level"].exists, "24h 表盘不应再包含时长/声压切换开关")
        XCTAssertFalse(app.buttons["matrix-lens-level"].exists, "星期与时段矩阵不应再包含时长/声压切换开关")
        screenshot("Phase1-04-Clock-UnifiedDuration")
    }

    func testFilterKeepsTimeOptionsAnchoredAndUpdatesHeadphones() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + [
            "-ResonanceUITestSeed", "-ResonanceForceLight", "-ResonanceManyDevices", "-ResonanceStartTab", "overview"
        ]
        app.launch()

        let filter = app.buttons["top-filter-button"]
        XCTAssertTrue(filter.waitForExistence(timeout: 8))
        filter.tap()
        let all = app.buttons["filter-range-0"]
        let month = app.buttons["filter-range-30"]
        let custom = app.buttons["filter-range--1"]
        func deviceRow(_ model: String) -> XCUIElement {
            app.buttons.matching(
                NSPredicate(format: "identifier BEGINSWITH %@ AND identifier ENDSWITH %@", "filter-device-", "|\(model)")
            ).firstMatch
        }
        let historicalDevice = deviceRow("airpods-pro-1")
        let airPods = deviceRow("airpods-4-anc")
        let beats = deviceRow("beats-studio-pro")

        XCTAssertTrue(all.waitForExistence(timeout: 5))
        all.tap()
        XCTAssertTrue(historicalDevice.waitForExistence(timeout: 5))

        custom.tap()
        let datePicker = app.datePickers.firstMatch
        XCTAssertTrue(datePicker.waitForExistence(timeout: 5))
        let expandedMonthFrame = month.frame
        month.tap()
        XCTAssertTrue(datePicker.waitForNonExistence(timeout: 5))
        XCTAssertEqual(month.frame.minY, expandedMonthFrame.minY, accuracy: 2)
        XCTAssertEqual(month.frame.midX, expandedMonthFrame.midX, accuracy: 2)
        XCTAssertTrue(historicalDevice.waitForNonExistence(timeout: 5))
        XCTAssertTrue(airPods.exists && beats.exists)
        XCTAssertLessThan(beats.frame.minY, airPods.frame.minY)

        all.tap()
        XCTAssertTrue(historicalDevice.waitForExistence(timeout: 5))
        XCTAssertLessThan(airPods.frame.minY, beats.frame.minY)
        app.buttons["filter-done-button"].tap()
        XCTAssertTrue(filter.waitForExistence(timeout: 5))
    }

    func testFilterAppliesLatestCustomDatesAndRemembersThem() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + [
            "-ResonanceUITestSeed", "-ResonanceForceLight", "-ResonanceManyDevices", "-ResonanceStartTab", "overview"
        ]
        app.launch()

        let filter = app.buttons["top-filter-button"]
        XCTAssertTrue(filter.waitForExistence(timeout: 8))
        let initialScope = filter.value as? String
        filter.tap()
        let week = app.buttons["filter-range-7"]
        XCTAssertTrue(week.waitForExistence(timeout: 5))
        week.tap()
        let cancel = app.buttons["filter-cancel-button"]
        cancel.tap()
        XCTAssertTrue(cancel.waitForNonExistence(timeout: 5))
        XCTAssertEqual(filter.value as? String, initialScope)

        filter.tap()
        XCTAssertTrue(week.waitForExistence(timeout: 5))
        week.tap()
        app.buttons["filter-range-90"].tap()
        app.buttons["filter-range--1"].tap()
        app.buttons["上月"].tap()
        app.buttons["近 14 天"].tap()
        XCTAssertTrue(app.staticTexts["共 14 天"].waitForExistence(timeout: 5))
        let done = app.buttons["filter-done-button"]
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5))
        XCTAssertTrue((filter.value as? String)?.contains("自选日期") == true)

        filter.tap()
        XCTAssertTrue(app.staticTexts["共 14 天"].waitForExistence(timeout: 5))
        app.buttons["filter-reset-button"].tap()
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5))
        XCTAssertTrue((filter.value as? String)?.contains("全部历史") == true)
    }

    func testHistoricalFilterKeepsTodayOnlyHeadphoneProfile() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + [
            "-ResonanceUITestSeed", "-ResonanceUITestTodayOnlyProfile", "-ResonanceStartTab", "overview"
        ]
        app.launch()

        let filter = app.buttons["top-filter-button"]
        XCTAssertTrue(filter.waitForExistence(timeout: 12))
        filter.tap()
        let custom = app.buttons["filter-range--1"]
        XCTAssertTrue(custom.waitForExistence(timeout: 5))
        custom.tap()
        app.buttons["上月"].tap()
        let done = app.buttons["filter-done-button"]
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5))
        XCTAssertTrue((filter.value as? String)?.contains("自选日期") == true)

        tapNativeTab("今日", in: app)
        let profile = app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH %@ AND (label CONTAINS %@ OR value CONTAINS %@)",
            "today-open-profile-", "AirPods Pro 2", "AirPods Pro 2"
        )).firstMatch
        for _ in 0..<6 where !profile.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(profile.isHittable)
        profile.tap()
        XCTAssertTrue(app.buttons["detail-dismiss-button"].waitForExistence(timeout: 6))
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "AirPods Pro 2")).firstMatch.exists)
    }

    func testPosterWaitsForNewHeadphoneReport() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + [
            "-ResonanceUITestSeed", "-ResonanceUITestSlowOverviewFilter", "-ResonanceStartTab", "overview"
        ]
        app.launch()

        let filter = app.buttons["top-filter-button"]
        XCTAssertTrue(filter.waitForExistence(timeout: 12))
        filter.tap()
        let headphone = app.buttons.matching(NSPredicate(
            format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "filter-device-", "AirPods Pro 2"
        )).firstMatch
        XCTAssertTrue(headphone.waitForExistence(timeout: 5))
        headphone.tap()
        let done = app.buttons["filter-done-button"]
        done.tap()
        XCTAssertTrue(done.waitForNonExistence(timeout: 5))

        let share = app.buttons["open-poster-studio"]
        XCTAssertFalse(share.isEnabled)
        let ready = XCTNSPredicateExpectation(predicate: NSPredicate(format: "enabled == true"), object: share)
        XCTAssertEqual(XCTWaiter.wait(for: [ready], timeout: 10), .completed)
        share.tap()
        XCTAssertTrue(element("poster-share-button", in: app).waitForExistence(timeout: 8))
    }

    func testDefaultRangeUsesShortAllLabel() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + [
            "-ResonanceUITestSeed", "-ResonanceStartModal", "settings", "-defaultListeningRange", "0"
        ]
        app.launch()

        let picker = element("settings-default-range-picker", in: app)
        XCTAssertTrue(picker.waitForExistence(timeout: 8))
        let summary = [picker.label, picker.value as? String].compactMap { $0 }.joined(separator: " ")
        XCTAssertTrue(summary.contains("全部"), summary)
        XCTAssertFalse(summary.contains("全部历史"), summary)
        XCTAssertTrue(picker.isHittable)
        screenshot("Settings-Default-Range")
    }

    func testClockKeepsSelectedWeekdayAcrossRotation() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed", "-ResonanceStartTab", "clock"]
        app.launch()

        let context = element("timing-chart-context", in: app)
        let picker = element("timing-weekday-picker", in: app)
        XCTAssertTrue(context.waitForExistence(timeout: 12))
        for _ in 0..<5 where !picker.isHittable {
            app.swipeUp(velocity: .slow)
        }
        XCTAssertTrue(picker.isHittable)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "zh_CN")
        let selected = try XCTUnwrap(formatter.shortWeekdaySymbols.indices.first { !context.label.hasPrefix(formatter.shortWeekdaySymbols[$0]) })
        let day = formatter.shortWeekdaySymbols[selected]
        picker.tap()
        let option = app.buttons[formatter.weekdaySymbols[selected]]
        XCTAssertTrue(option.waitForExistence(timeout: 5))
        option.tap()
        XCTAssertTrue(context.label.hasPrefix(day), context.label)

        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        XCTAssertTrue(context.waitForExistence(timeout: 8))
        XCTAssertTrue(context.label.hasPrefix(day), context.label)
    }

    private func openListeningChart(_ section: String, tab: String = "聆听", in app: XCUIApplication) {
        let card = app.buttons["listening-chart-\(section)"]
        let back = app.buttons["listening-back"]
        if !card.exists && !back.exists {
            tapNativeTab(tab, in: app)
        }
        if back.isHittable {
            back.tap()
        }
        XCTAssertTrue(card.waitForExistence(timeout: 6))
        for _ in 0..<3 where !card.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(card.isHittable)
        card.tap()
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

    func testLongHeadphoneNameFitsAndRemainsReadableInDetails() throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed", "-ResonanceStartTab", "headphones", "-ResonanceForceLight"]
        app.launch()

        let card = app.buttons["device-inspect-0"]
        XCTAssertTrue(card.waitForExistence(timeout: 15))
        card.tap()
        let dismiss = app.buttons["detail-dismiss-button"]
        XCTAssertTrue(dismiss.waitForExistence(timeout: 8))

        let calibrate = app.buttons["detail-calibrate-button"]
        for _ in 0..<6 where !calibrate.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(calibrate.isHittable)
        calibrate.tap()

        let field = app.textFields["耳机名称"]
        XCTAssertTrue(field.waitForExistence(timeout: 5))
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        let suffix = " Studio " + String(repeating: "WidebandWireless", count: 11) + " Edition"
        field.typeText(suffix)
        let longName = try XCTUnwrap(field.value as? String)
        XCTAssertTrue(longName.hasSuffix(suffix))
        let apply = app.buttons["headphone-calibration-apply-custom"]
        XCTAssertTrue(apply.isHittable)
        apply.tap()
        XCTAssertTrue(field.waitForNonExistence(timeout: 5))

        let nameBelowHeader = app.staticTexts.matching(NSPredicate(format: "label == %@", longName)).allElementsBoundByIndex.first {
            $0.frame.minY >= calibrate.frame.maxY - 2
        }
        screenshot("LongName-Details")
        XCTAssertGreaterThan(nameBelowHeader?.frame.height ?? 0, 50, "完整名称需要在详情中换行显示")

        dismiss.tap()
        XCTAssertTrue(card.waitForExistence(timeout: 5))
        XCTAssertTrue(card.label.contains(longName))
        let screen = app.frame
        XCTAssertGreaterThanOrEqual(card.frame.minX, screen.minX)
        XCTAssertLessThanOrEqual(card.frame.maxX, screen.maxX)
        screenshot("LongName-Gallery")

        app.buttons["hardware-mode-对比"].tap()
        let swap = app.buttons["compare-swap-button"]
        XCTAssertTrue(swap.waitForExistence(timeout: 5))
        XCTAssertTrue(swap.isHittable)
        swap.tap()
        screenshot("LongName-Compare")
    }

    func testEarClipCalibrationUsesSelectedForm() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed", "-ResonanceForceLight"]
        app.launch()
        XCTAssertTrue(element("today-total-duration", in: app).waitForExistence(timeout: 15))
        tapNativeTab("耳机", in: app)

        let card = app.buttons["device-inspect-0"]
        XCTAssertTrue(card.waitForExistence(timeout: 8))
        card.tap()
        XCTAssertTrue(app.buttons["detail-dismiss-button"].waitForExistence(timeout: 8))
        let calibrate = app.buttons["detail-calibrate-button"]
        for _ in 0..<6 where !calibrate.isHittable {
            app.swipeUp()
        }
        XCTAssertTrue(calibrate.isHittable)
        calibrate.tap()

        let picker = element("headphone-calibration-form-picker", in: app)
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        picker.tap()
        let clip = app.buttons["耳夹式"].firstMatch
        XCTAssertTrue(clip.waitForExistence(timeout: 5))
        clip.tap()
        let apply = app.buttons["headphone-calibration-apply-custom"]
        XCTAssertTrue(apply.isHittable)
        screenshot("EarClip-Calibration")
        apply.tap()
        XCTAssertTrue(picker.waitForNonExistence(timeout: 5))
        calibrate.tap()
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        XCTAssertTrue(picker.label.contains("耳夹式") || (picker.value as? String) == "耳夹式")
    }

    func testHoursCardOpensOnlyHoursBeforeAndAfterVisitingCalendarDay() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed", "-ResonanceStartTab", "listening"]
        app.launch()

        let hours = app.buttons["listening-chart-clock"]
        let calendar = app.buttons["listening-chart-calendar"]
        let back = app.buttons["listening-back"]
        let dayDetail = element("day-detail-timeline-title", in: app)
        let dayReading = element("calendar-day-reading", in: app)

        func openHours(at offset: CGVector) {
            XCTAssertTrue(hours.waitForExistence(timeout: 15))
            hours.coordinate(withNormalizedOffset: offset).tap()
            XCTAssertTrue(element("chronometer-active-reading", in: app).waitForExistence(timeout: 5))
            XCTAssertFalse(dayDetail.exists)
            XCTAssertFalse(dayReading.exists)
        }

        openHours(at: CGVector(dx: 0.5, dy: 0.5))
        back.tap()
        XCTAssertTrue(calendar.waitForExistence(timeout: 5))
        calendar.tap()
        XCTAssertTrue(dayReading.waitForExistence(timeout: 8))

        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.48))
        let cancel = edge.withOffset(CGVector(dx: min(60, app.frame.width * 0.17), dy: 0))
        edge.press(forDuration: 0.02, thenDragTo: cancel, withVelocity: .slow, thenHoldForDuration: 0.4)
        XCTAssertTrue(dayReading.isHittable, "The calendar should remain interactive after canceling its return gesture")

        dayReading.tap()
        XCTAssertTrue(dayDetail.waitForExistence(timeout: 5))
        app.buttons["完成"].tap()

        XCTAssertTrue(back.waitForExistence(timeout: 5))
        back.tap()
        openHours(at: CGVector(dx: 0.9, dy: 0.5))
    }

    func testListeningChartDetailsSupportSwipeBack() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed", "-ResonanceStartTab", "listening"]
        app.launch()

        let sections = ["trend", "clock", "calendar"]
        for section in sections {
            let link = app.buttons["listening-chart-\(section)"]
            XCTAssertTrue(link.waitForExistence(timeout: 15), "\(section) 入口卡片应存在")
            link.tap()

            let back = app.buttons["listening-back"]
            XCTAssertTrue(back.waitForExistence(timeout: 8), "\(section) 详情页应打开")

            let leftEdge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.5))
            let rightTarget = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.5))
            leftEdge.press(forDuration: 0.02, thenDragTo: rightTarget, withVelocity: .fast, thenHoldForDuration: 0)

            XCTAssertTrue(link.waitForExistence(timeout: 5), "\(section) 详情页应支持从左边缘侧滑返回")
            XCTAssertTrue(back.waitForNonExistence(timeout: 5), "\(section) 侧滑返回后返回按钮应消失")
        }
    }

    func testChartBackSwipeStartsInsideLeadingSideAndCanCancel() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed", "-ResonanceStartTab", "listening"]
        app.launch()

        let back = app.buttons["listening-back"]
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.17, dy: 0.48))
        let shortTarget = start.withOffset(CGVector(dx: 30, dy: 2))
        let longTarget = start.withOffset(CGVector(dx: 104, dy: 26))

        for section in ["trend", "clock", "calendar"] {
            let card = app.buttons["listening-chart-\(section)"]
            XCTAssertTrue(card.waitForExistence(timeout: 15))
            card.tap()
            XCTAssertTrue(back.waitForExistence(timeout: 8))

            start.press(forDuration: 0.02, thenDragTo: shortTarget, withVelocity: .slow, thenHoldForDuration: 0)
            XCTAssertTrue(back.isHittable, "\(section) should stay open after a short drag")

            start.press(forDuration: 0.02, thenDragTo: longTarget, withVelocity: .slow, thenHoldForDuration: 0)
            XCTAssertTrue(back.waitForNonExistence(timeout: 5), "\(section) should return after a diagonal swipe starting inside the leading side")
            XCTAssertTrue(card.isHittable)
        }
    }

    func testListeningChartDetailsCloseBackToTheSameCard() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed", "-ResonanceForceLight", "-ResonanceStartTab", "listening"]
        app.launch()

        let back = app.buttons["listening-back"]
        for section in ["trend", "clock", "calendar"] {
            let link = app.buttons["listening-chart-\(section)"]
            XCTAssertTrue(link.waitForExistence(timeout: 15))
            let cardFrame = link.frame
            link.tap()
            XCTAssertTrue(back.waitForExistence(timeout: 8))
            XCTAssertFalse(link.isHittable, "\(section) source should be inactive while its detail is open")

            back.tap()
            XCTAssertTrue(back.waitForNonExistence(timeout: 5))
            XCTAssertTrue(link.waitForExistence(timeout: 5))
            XCTAssertEqual(link.frame, cardFrame, "\(section) should return to its original location")
        }
    }

    func testHeldEdgeDragOnTrendCancelsOrReturnsToCard() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = launchSettings + ["-ResonanceUITestSeed", "-ResonanceForceLight", "-ResonanceStartTab", "listening"]
        app.launch()

        let trend = app.buttons["listening-chart-trend"]
        XCTAssertTrue(trend.waitForExistence(timeout: 15))
        trend.tap()

        let back = app.buttons["listening-back"]
        XCTAssertTrue(back.waitForExistence(timeout: 8))

        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.48))
        let shortTarget = start.withOffset(CGVector(dx: min(60, app.frame.width * 0.17), dy: 0))
        let longTarget = app.coordinate(withNormalizedOffset: CGVector(dx: 0.93, dy: 0.48))

        XCTContext.runActivity(named: "Hold the short drag before releasing to cancel") { _ in
            start.press(forDuration: 0.02, thenDragTo: shortTarget, withVelocity: .slow, thenHoldForDuration: 2)
        }
        XCTAssertTrue(back.isHittable, "Releasing the short drag should restore the detail page")

        XCTContext.runActivity(named: "Hold the long drag before releasing to return") { _ in
            start.press(forDuration: 0.02, thenDragTo: longTarget, withVelocity: .fast, thenHoldForDuration: 2)
        }
        XCTAssertTrue(back.waitForNonExistence(timeout: 5))
        XCTAssertTrue(trend.isHittable, "Releasing the long drag should return to the trend card")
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
