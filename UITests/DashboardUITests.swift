import XCTest

@MainActor final class DashboardUITests: XCTestCase {
    private let launchSettings = ["-healthRequestShown", "NO", "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
    private var app: XCUIApplication!

    override func setUp() async throws {
        try await super.setUp()
        continueAfterFailure = false
        await MainActor.run { XCUIDevice.shared.orientation = .portrait }
    }

    func testBriefingScheduleUpdatesWhenMonthlyNotificationsChange() {
        launchApp(["-briefing.masterEnabled", "YES", "-briefing.monthlyHour", "9", "-briefing.monthlyMinute", "30"], tab: "overview")
        openSettingsLink("settings-notifications-link", openTimeout: 15)
        let (daily, weekly, monthly) = (require(btn("notifications-daily-schedule")), btn("notifications-weekly-schedule"), btn("notifications-monthly-schedule"))
        XCTAssertTrue(weekly.exists && monthly.exists)
        let (dailyStatus, weeklyStatus) = (daily.value as? String, weekly.value as? String)
        monthly.tap()
        let toggle = app.switches["notifications-monthly-toggle"]
        let (control, time, initiallyEnabled) = (require(toggle.switches.firstMatch), el("notifications-monthly-time"), toggle.value as? String == "1")
        func returnToSchedules(_ expected: String) {
            app.navigationBars["月报"].buttons.firstMatch.tap()
            require(monthly)
            XCTAssertTrue(monthly.label.contains(expected) || (monthly.value as? String)?.contains(expected) == true)
        }
        if initiallyEnabled { control.tap() }
        assertGone(time)
        control.tap()
        require(time)
        returnToSchedules("每月 1 日")
        XCTAssertTrue(daily.value as? String == dailyStatus && weekly.value as? String == weeklyStatus)
        screenshot("Briefing-Schedules")
        monthly.tap()
        control.tap()
        assertGone(time)
        returnToSchedules("已关闭")
        if initiallyEnabled { [monthly, control].forEach { $0.tap() } }
    }

    func testCalendarKeepsItsMonthWhileHeadphoneFilterLoads() {
        launchApp(["-ResonanceUITestSlowCalendarFilter"], tab: "calendar")
        let (month, loading) = (require(btn("calendar-month-jump-button"), 10), el("calendar-loading"))
        let (initialMonth, heatmap) = (month.label, textMatching("label CONTAINS %@", " / "))
        XCTAssertTrue(heatmap.exists)
        let initialCount = heatmap.label
        func select(_ headphone: XCUIElement) {
            btn("top-filter-button").tap()
            waitTap(headphone)
            btn("filter-done-button").tap()
        }
        let historical = deviceButton(suffix: "|airpods-pro-1")
        select(historical)
        XCTAssertTrue(month.exists, "The calendar should stay visible while the filter loads")
        require(loading, 2)
        XCTAssertFalse(month.isEnabled)
        screenshot("Calendar-Filter-Loading")
        assertGone(loading, 10)
        XCTAssertTrue(month.isEnabled && month.label == initialMonth)
        let historicalCount = heatmap.label
        XCTAssertTrue(historicalCount.hasPrefix("使用 0 / "), "This device has recordings outside the heatmap window")
        select(btn("filter-device-all"))
        XCTAssertTrue(heatmap.label == initialCount && month.label == initialMonth)
        select(historical)
        XCTAssertTrue(!loading.exists && heatmap.label == historicalCount && month.label == initialMonth)
    }

    func testCalendarCanBrowseOlderMonthsWithThirtyDayFilter() throws {
        launchApp(tab: "listening")
        let filter = openFilter(15)
        tapBtn("filter-range-30")
        finishFilter(filter, expecting: "30 天", waitGone: false)
        tapBtn("listening-chart-calendar")
        let jump = require(btn("calendar-month-jump-button"), 15)
        XCTAssertTrue(app.staticTexts["近半年记录"].exists)
        let end = try XCTUnwrap(Calendar.current.dateInterval(of: .day, for: Date())?.end)
        let heatmapDays = try XCTUnwrap(Calendar.current.dateComponents([.day], from: XCTUnwrap(Calendar.current.date(byAdding: .month, value: -6, to: end)), to: end).day)
        XCTAssertTrue(textMatching("label ENDSWITH %@", "/ \(heatmapDays) 天").exists, "热力图应统计近六个月的数据")
        jump.tap()
        let initialYear = try XCTUnwrap(Int(require("month-jump-year-title").label))
        let prevYear = btn("month-jump-prev-year")
        XCTAssertTrue(prevYear.label == "上一年" && prevYear.isEnabled, "选择近 30 天后，日历仍应能浏览去年的月份")
        prevYear.tap()
        require(app.staticTexts[String(initialYear - 1)])
        XCTAssertEqual(btn("month-jump-next-year").label, "下一年")
        let july = require(btn("month-jump-\(initialYear - 1)-7"))
        XCTAssertTrue(july.isEnabled)
        july.tap()
        XCTAssertTrue(require(jump).label.contains("\(initialYear - 1)年7月"))
        XCTAssertTrue(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@", "trend-calendar-\(initialYear - 1)-07-")).firstMatch.exists)
        filter.tap()
        let done = require(btn("filter-done-button"))
        XCTAssertFalse(btn("filter-range-30").exists)
        done.tap()
        for id in ["listening-back", "listening-chart-trend"] { btn(id).tap() }
        require("charts-trend-readout")
        XCTAssertTrue((filter.value as? String)?.contains("30 天") == true)
    }

    func testWeeklyScheduleStaysInPlaceWhileInspecting() throws {
        launchApp(["-ResonanceForceDark"], tab: "clock")
        let (chart, context, comparison) = (el("timing-weekly-schedule"), el("timing-chart-context"), el("timing-comparison-title"))
        require("chronometer-active-reading", 10)
        for _ in 0..<4 where !(chart.isHittable && comparison.isHittable && context.isHittable) { app.swipeUp(velocity: .slow) }
        XCTAssertTrue(chart.isHittable && context.isHittable && comparison.isHittable)
        XCTAssertFalse(el("timing-weekday-picker").exists)
        XCTAssertFalse(btn("timing-open-day-detail").exists)
        let idleContext = context.label
        let (idleChart, idleComparisonY, formatter) = (chart.frame, comparison.frame.minY, zhFormatter())
        let weekdays = Array(formatter.shortWeekdaySymbols.dropFirst()) + formatter.shortWeekdaySymbols.prefix(1)
        let peak = context.label.split(separator: " ")
        let (peakDay, peakHour) = (try XCTUnwrap(peak.first.flatMap { weekdays.firstIndex(of: String($0)) }), try XCTUnwrap(peak.last.flatMap { Int($0.prefix(2)) }))
        let nextDay = (peakDay + 1) % weekdays.count
        func point(_ day: Int, _ hour: Int) -> XCUICoordinate {
            chart.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: 4 + (CGFloat(day) + 0.5) * (idleChart.width - 48) / 7, dy: 8 + (CGFloat(hour) + 0.5) * (268 - 34) / 24))
        }
        func assertLayout(file: StaticString = #filePath, line: UInt = #line) {
            XCTAssertEqual(chart.frame.minY, idleChart.minY, accuracy: 1, file: file, line: line)
            XCTAssertEqual(comparison.frame.minY, idleComparisonY, accuracy: 1, file: file, line: line)
        }
        func drag(_ from: (Int, Int), to dest: (Int, Int)) {
            point(from.0, from.1).press(forDuration: 0.25, thenDragTo: point(dest.0, dest.1))
            XCTAssertTrue(context.label.hasPrefix("\(weekdays[dest.0]) 02:00"), context.label)
            assertLayout()
        }
        point(peakDay, peakHour).tap()
        assertLayout()
        screenshot("Weekly-Schedule-Selected")
        drag((peakDay, peakHour), to: (nextDay, 2))
        drag((nextDay, 2), to: (peakDay, 2))
        context.tap()
        XCTAssertEqual(context.label, idleContext)
        assertLayout()
    }

    func testOnboardingAndMethodology() {
        launchApp(seeded: false, light: true)
        let welcome = app.staticTexts["health-onboarding-welcome-title"]
        let authorization = el("health-onboarding-authorization-title")
        let continueButton = btn("health-onboarding-continue")
        let connectButton = btn("connect-health-button")
        let guideButton = btn("onboarding-health-guide-button")
        require(welcome, 15)
        XCTAssertFalse(connectButton.exists)
        XCTAssertFalse(guideButton.exists)
        XCTAssertFalse(btn("onboarding-settings-button").exists)
        XCTAssertFalse(btn("onboarding-methodology").exists)
        XCTAssertFalse(btn("先看看演示数据").exists, "演示模式应已完全移除")
        XCTAssertFalse(app.staticTexts["演示数据"].exists, "不应再出现演示数据标记")
        screenshot("00-欢迎页")
        let continueFrame = require(continueButton).frame
        continueButton.tap()
        require(authorization)
        XCTAssertTrue(require(connectButton).isHittable)
        XCTAssertEqual(connectButton.frame.midY, continueFrame.midY, accuracy: 1)
        require(app.staticTexts["只读取「耳机音量」，按耳机和日期统计聆听时长。"])
        require(app.staticTexts["在本机完成统计，不需要账号，也不会上传数据。"])
        XCTAssertLessThan(require(guideButton).frame.midY, connectButton.frame.midY)
        require(btn("health-onboarding-back")).tap()
        require(welcome)
        XCTAssertFalse(connectButton.exists)
        require(continueButton).tap()
        require(authorization)
        screenshot("00a-Apple健康授权页")
        require(guideButton).tap()
        require(btn("health-guide-done-button")).tap()
        XCTAssertTrue(require(connectButton).isHittable)

        app.terminate()
        launchApp(light: true)
        require(btn("open-settings-button"), 15).tap()
        snap("01-设置页", after: "settings-health-status").tap()
        snap("01b-Apple健康详情页", after: "settings-health-guide", 5, "进入 Apple 健康详情页后应提供查看指南入口").tap()
        let navBack = app.navigationBars.buttons.element(boundBy: 0)
        if el("settings-open-health-app").waitForExistence(timeout: 4) {
            screenshot("01c-健康授权指南")
            navBack.tap()
        }
        navBack.tap()
        if tapIfExists(btn("settings-app-icon-link"), 3) {
            require("app-icon-active-title")
            XCTAssertTrue(btn("app-icon-option-1").exists && btn("app-icon-option-15").exists)
            screenshot("12-设置-15款图标画廊")
            navBack.tap()
        }
        scrollAndTap(el("settings-methodology-link"), maxSwipes: 4)
        require(app.navigationBars["统计说明"])
        btn("settings-done-button").tap()
    }

    func testReturningUserWithoutHealthRecordsShowsWelcome() {
        let previousVersionSettings = ["-healthRequestShown", "YES"] + Array(launchSettings.dropFirst(2))
        launchApp(["-hasCompletedHealthOnboarding", "YES"], seeded: false, light: true, settings: previousVersionSettings)
        require(app.staticTexts["health-onboarding-welcome-title"], 15)
        XCTAssertTrue(btn("health-onboarding-continue").isHittable)
        XCTAssertFalse(btn("connect-health-button").exists)
        XCTAssertFalse(btn("open-settings-button").exists)

        app.terminate()
        launchApp(["-ResonanceUITestPassiveHealthRead"], seeded: false, light: true, settings: previousVersionSettings)
        let welcome = app.staticTexts["health-onboarding-welcome-title"]
        require(welcome, 15)
        require(btn("health-onboarding-continue")).tap()
        require("health-onboarding-authorization-title")
        let retryButton = require(btn("connect-health-button"))
        XCTAssertEqual(retryButton.label, "连接 Apple 健康")
        XCTAssertTrue(retryButton.isEnabled)
        retryButton.tap()
        XCTAssertEqual(require(app.staticTexts["onboarding-connection-feedback"], 12).label, "仍未读到记录，请检查「健康」权限或稍后再试")
        XCTAssertTrue(retryButton.isEnabled)
        XCTAssertEqual(retryButton.label, "重新读取")
        XCTAssertFalse(btn("模拟连接成功").exists)
        require(btn("onboarding-health-guide-button")).tap()
        require(btn("health-guide-done-button")).tap()
        require(btn("health-onboarding-back")).tap()
        require(welcome)
        screenshot("00b-回访用户读不到耳机记录")
    }

    func testResonance82EndToEndLight() {
        launchApp(light: true)
        require("today-total-duration", 15)
        XCTAssertFalse(el("day-detail-toggle-sessions").exists, "今日聆听时段应全部展开，不再收起")
        screenshot("01d-今日-首标签")
        tapNativeTab("聆听")
        snap("02-总览-全部耳机", after: "overview-total-duration", 8)
        let filterButton = require(btn("top-filter-button"), 4, "顶栏应提供统一筛选入口")
        XCTAssertFalse(btn("top-range-menu").exists, "顶栏不应再拆分单独的时间菜单")
        XCTAssertFalse(btn("top-device-menu").exists, "顶栏不应再拆分单独的耳机菜单")
        filterButton.tap()
        if tapIfExists(btn("filter-range-30"), 4) {
            tapIfExists(btn("filter-done-button"))
            pause(0.35)
            resetFilter()
        }
        if tapIfExists(btn("overview-persona-button"), 3) {
            snap("03-24小时表盘直达", after: "chronometer-active-reading")
            btn("listening-back").tap()
            require("overview-total-duration")
        }
        XCTAssertFalse(btn("hero-stage-dot-all").exists, "总览页已移除冗余轮播，不再显示圆点指示器")
        tapBtn("open-poster-studio")
        require(btn("poster-share-button"))
        XCTAssertFalse(btn("poster-save-photos-button").exists, "分享页应仅保留原生分享按钮")
        require(btn("poster-device-menu"), 3, "分享页应提供耳机筛选器")
        let posterRangeMenu = tapBtn("poster-range-menu", 3, "分享页应提供时间范围选择器")
        if tapIfExists(btn("poster-range-30"), 3) {
            pause(0.45)
            posterRangeMenu.tap()
            if tapIfExists(btn("poster-range-0"), 3) { pause(0.45) }
        }
        screenshot("05-分享-名片")
        tapBtn("poster-style-awards", 3)
        screenshot("05b-分享-榜单居中")
        for (style, theme, shot, req) in [("dna", "sapphire" as String?, "05c-分享-听歌性格", true), ("yearwall", nil, "05d-分享-年度热力", false), ("minimal", "sunset", "05e-分享-极简日落", false)] {
            let tab = btn("poster-style-\(style)")
            if req { tab.tap() } else if !tapIfExists(tab) { continue }
            if let theme { tapIfExists(btn("poster-theme-\(theme)")) }
            screenshot(shot)
        }
        btn("完成").firstMatch.tap()
        openListeningChart("trend")
        require("charts-trend-readout", 6)
        XCTAssertFalse(textMatching("label CONTAINS '当前仅看'").exists, "统计页不应再受单耳机筛选影响")
        app.swipeUp()
        snap("06-统计-趣味洞察", after: "highlights-facts-title")
        app.swipeDown()
        openListeningChart("calendar")
        pause(0.35)
        screenshot("08a-日历-动效进行中", immediate: true)
        let dayReading = require("calendar-day-reading")
        pause(1.1)
        let readingBefore = dayReading.label
        let dayButtons = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'trend-calendar-'"))
        if dayButtons.count > 10 {
            dayButtons.element(boundBy: 3).tap()
            pause(0.35)
            let readingAfter = dayReading.label
            XCTAssertFalse(readingAfter.isEmpty)
            dayButtons.element(boundBy: 7).tap()
            pause(0.35)
            XCTAssertTrue(readingBefore != dayReading.label || readingAfter != dayReading.label, "点击月份日历中的日期应当能直接选中并更新读数")
        }
        screenshot("08-统计-日历")
        if tapIfExists(btn("calendar-month-jump-button")) { snap("08b-日历-选月网格", after: btn("完成").firstMatch, 4).tap() }
        tapNativeTab("耳机")
        require(btn("device-inspect-0"), 6)
        XCTAssertFalse(btn("open-headphone-catalog").exists)
        screenshot("09-耳机-我的耳机")
        app.swipeUp()
        require(textMatching("label CONTAINS '<1%'"), 4, "极小占比耳机应显示 <1% 而非 0%")
        if tapIfExists(btn("gear-list-row-1")) { XCTAssertFalse(el("share-spotlight-banner").exists, "应直接联动轮播而非弹出重复横幅") }
        screenshot("10-耳机-占比联动与小于1%")
        app.swipeUp()
        require("highlights-awards-title")
        if tapIfExists(btn("highlight-award-mostDuration"), 3) {
            require("detail-device-name")
            XCTAssertFalse(btn("detail-toggle-global-filter").exists, "耳机详情页不应再有「只看这副耳机」按钮")
            XCTAssertTrue(btn("detail-share-button").exists)
            screenshot("07-耳机详情-原生底部抽屉")
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.25)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.90)))
            tapIfExists(btn("detail-dismiss-button"), 1.5)
        }
        for _ in 0..<2 { app.swipeDown() }
        btn("hardware-mode-对比").tap()
        screenshot("11-耳机-100%占比对比")
        let swapButton = tapBtn("compare-swap-button", 3, "双机对比页应提供一键互换按钮")
        pause(0.35)
        XCTAssertTrue(swapButton.exists)
    }

    func testResonance82DarkAndEnglish() {
        launchOverview(["-ResonanceForceDark"], light: false, settings: ["-healthRequestShown", "NO", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"], tabTitle: "Listening")
        btn("open-poster-studio").tap()
        tapBtn("poster-style-awards")
        screenshot("EN-Dark-01-AwardsPoster")
        btn("Done").firstMatch.tap()
        openListeningChart("trend", tab: "Listening")
        require("charts-trend-readout", 6)
        app.swipeUp()
        snap("EN-Dark-02-Highlights", after: "highlights-facts-title")
        for _ in 0..<2 { app.swipeDown() }
        tapNativeTab("Gear")
        require(btn("device-inspect-0"), 6)
        app.swipeUp()
        snap("EN-Dark-03-GearLessThan1", after: textMatching("label CONTAINS '<1%'"), 4)
    }

    func testChronometerStaysInPlaceWhenResetAppears() {
        launchApp()
        require("today-total-duration", 15)
        openListeningChart("clock")
        let dial = require(app.descendants(matching: .any).matching(NSPredicate(format: "label == %@ AND value CONTAINS %@", "24 小时分布", ":00")).firstMatch, 6)
        let reset = btn("回到峰值")
        XCTAssertFalse(reset.exists)
        let (peakReading, peakFrame) = (dial.value as? String, dial.frame)
        dial.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: peakReading?.hasPrefix("00:00") == true ? 0.8 : 0.2)).tap()
        require(reset)
        XCTAssertNotEqual(dial.value as? String, peakReading)
        XCTAssertEqual(dial.frame.minY, peakFrame.minY, accuracy: 1, "The dial should stay in place when the reset button appears")
        reset.tap()
        assertGone(reset)
        XCTAssertEqual(dial.value as? String, peakReading)
        XCTAssertEqual(dial.frame.minY, peakFrame.minY, accuracy: 1)
    }

    /// Verifies adaptive portrait + landscape layouts across iPhone, iPad mini (~Duo inner size), and iPad Pro 13".
    func testAdaptiveLayoutGallery() {
        defer { XCUIDevice.shared.orientation = .portrait }
        launchApp()
        captureGalleryPass(prefix: "Portrait", initialLaunch: true)
        tapNativeTab("耳机")
        snap("Portrait-05-Gear", after: btn("device-inspect-0"), 6)
        XCUIDevice.shared.orientation = .landscapeLeft
        pause(0.9)
        screenshot("Landscape-05-Gear")
        captureGalleryPass(prefix: "Landscape", initialLaunch: false)
    }

    func testLanguageManagedBySystemSettings() {
        launchOverview()
        require(app.staticTexts["聆听"].firstMatch)
        btn("open-settings-button").tap()
        require(app.navigationBars["设置"])
        XCTAssertFalse(el("settings-language-picker").exists, "应用内语言选择器应已移除，由 iOS 系统设置接管")
        XCTAssertFalse(el("settings-today-presentation-link").exists, "今日聆听展示方式设置应已移除")
        btn("settings-done-button").tap()
    }

    func testThemeColorSwitchingGallery() {
        launchOverview()
        func pickTheme(_ option: String, reopen: Bool = true, verify: String? = nil, shot: String? = nil) {
            if reopen { openSettingsLink("settings-theme-color-link") }
            waitTap(el("theme-color-option-\(option)"))
            if let verify { require(app.staticTexts[verify]) }
            if let shot { screenshot(shot) }
            btn("settings-done-button").tap()
        }
        openSettingsLink("settings-theme-color-link")
        snap("Theme-01-Gallery-Sapphire", after: "theme-color-active-title")
        pickTheme("emerald", reopen: false, verify: "翡翠绿", shot: "Theme-02-Gallery-Emerald")
        snap("Theme-03-Overview-Emerald", after: "overview-total-duration", 6)
        openListeningChart("calendar")
        snap("Theme-04-Calendar-Emerald", after: "calendar-day-reading", 6)
        pickTheme("amethyst", shot: "Theme-05-Gallery-Amethyst")
        openListeningChart("trend")
        snap("Theme-06-Trend-Amethyst", after: "charts-trend-readout", 6)
        pickTheme("sapphire")
    }

    func testManyHeadphonesLayout() {
        launchApp(["-ResonanceManyDevices"], light: true)
        defer { XCUIDevice.shared.orientation = .portrait }
        require("today-total-duration", 15)
        func checkGear(_ shot: String) {
            require("gear-share-title", 8)
            XCTAssertFalse(el("gear-count-badge").exists)
            screenshot(shot)
        }
        tapNativeTab("耳机")
        checkGear("Many14-Portrait-Gear")
        if tapIfExists(el("gear-toggle-expand-list")) { screenshot("Many14-Portrait-Gear-Expanded") }
        XCUIDevice.shared.orientation = .landscapeLeft
        checkGear("Many14-Landscape-Gear")
        tapNativeTab("聆听")
        snap("Many14-Landscape-Overview", after: "overview-total-duration", 8)
    }

    func testManageHeadphonesToggleAndRestore() {
        launchOverview()
        let totalEl = el("overview-total-duration")
        let originalTotal = totalEl.label
        XCTAssertFalse(originalTotal.isEmpty)
        openSettingsLink("settings-manage-headphones-link", linkMsg: "设置页应显示管理耳机入口")
        let (toggle0, toggle1) = (require(app.switches["manage-headphone-toggle-0"].firstMatch, 5, "管理耳机页应展示全部耳机开关"), app.switches["manage-headphone-toggle-1"].firstMatch)
        XCTAssertTrue(toggle1.exists)
        screenshot("Manage-01-All-Enabled")
        XCTAssertFalse(textMatching("label CONTAINS '参与统计'").exists, "管理耳机页不应显示多余的「参与统计」表头文案")
        for t in [toggle0, toggle1] { (t.switches.firstMatch.exists ? t.switches.firstMatch : t).tap() }
        XCTAssertFalse(app.staticTexts["已排除"].exists, "关闭开关后不应显示「已排除」Tag")
        let enableAllBtn = snap("Manage-02-Two-Excluded", after: "manage-headphones-enable-all", 5, "关闭部分耳机后应出现全部计入统计按钮")
        btn("settings-done-button").tap()
        XCTAssertNotEqual(require(totalEl, 8).label, originalTotal, "关闭主力耳机后，总览累计时长应立即剔除对应数据")
        tapNativeTab("耳机")
        require(btn("device-inspect-0"), 8)
        require("gear-list-row-0", 5, "耳机页应显示剩余第 1 副耳机")
        XCTAssertTrue(el("gear-list-row-1").exists, "耳机页应显示剩余第 2 副耳机")
        XCTAssertFalse(el("gear-list-row-2").exists, "耳机页应仅显示剩余 2 副耳机")
        screenshot("Manage-03-Gear-Filtered")
        openSettingsLink("settings-manage-headphones-link")
        waitTap(enableAllBtn)
        XCTAssertFalse(enableAllBtn.waitForExistence(timeout: 2), "全部启用后应隐藏全部计入统计按钮")
        screenshot("Manage-04-Restored-All")
        btn("settings-done-button").tap()
        tapNativeTab("聆听")
        XCTAssertEqual(require(totalEl, 8).label, originalTotal, "恢复全部耳机后，总览累计时长应完全还原")
    }

    func testPersonaDarkAirPodsAndPosterSave() {
        launchOverview(["-ResonanceForceDark"], light: false)
        let personaCard = el("overview-persona-card")
        for _ in 0..<4 where !personaCard.isHittable { app.swipeUp() }
        snap("Dark-01-Overview-Persona", after: personaCard, 5, "总览页应展示网易云风格声学人格卡片")
        tapNativeTab("耳机")
        snap("Dark-02-Gear-AirPodsMax", after: btn("device-inspect-0"), 8)
        if tapIfExists(btn("gear-list-row-1"), 3) { screenshot("Dark-03-Gear-AirPodsPro") }
        waitTap(btn("open-poster-studio").firstMatch)
        require("poster-save-button", 8, "分享页底部应显示「保存图片」按钮")
        let shareBtn = require("poster-share-button", 5, "分享页底部应显示「分享」按钮")
        if tapIfExists(el("poster-style-dna"), 5) { screenshot("Dark-04-Poster-DNA-Save") }
        shareBtn.tap()
        let shareOpened = [app.otherElements["ActivityListView"], btn("存储图像"), btn("Save Image"), btn("拷贝")].enumerated().contains { $1.waitForExistence(timeout: $0 == 0 ? 6 : 2) }
        XCTAssertTrue(shareOpened, "点击分享按钮后应弹出原生系统分享菜单")
        screenshot("Dark-05-Native-Share-Sheet")
    }

    func testChartTimeControlsWorkWithSwipeBack() {
        launchApp(tab: "listening", light: true)
        let back = btn("listening-back")
        func swipeBack(on surface: XCUIElement) { edgeSwipeBack(fromX: 0.02, toX: 0.96, y: (surface.frame.midY - app.frame.minY) / app.frame.height) }
        tapBtn("listening-chart-trend", 15)
        let (plot, heading) = (require("charts-trend-plot", 8), el("charts-trend-heading"))
        XCTAssertTrue(heading.exists)
        func stepTrend(_ action: () -> Void) {
            let before = heading.label
            action()
            waitPredicate("label != %@", before, on: heading)
        }
        stepTrend { btn("charts-trend-page-earlier").tap() }
        stepTrend { plot.swipeLeft() }
        for unit in ["日", "周", "年", "月"] {
            let option = btn("charts-trend-unit-\(unit)")
            XCTAssertGreaterThanOrEqual(option.frame.height, 44)
            stepTrend { option.tap() }
            XCTAssertTrue(option.isSelected)
        }
        screenshot("Trend-Compact-Month")
        XCTAssertTrue(back.exists)
        swipeBack(on: plot)
        assertGone(back, 5, "A swipe from the leading edge beside the trend plot should return")
        let calendar = tapBtn("listening-chart-calendar")
        let month = require("calendar-month-title", 8)
        let currentMonth = month.label
        btn("calendar-prev-month").tap()
        XCTAssertNotEqual(month.label, currentMonth)
        let pager = el("calendar-month-pager")
        scrollTo(pager, maxSwipes: 2)
        let visiblePager = pager.frame.intersection(app.frame)
        XCTAssertFalse(visiblePager.isEmpty)
        edgeSwipeBack(fromX: 0.78, toX: 0.22, y: (visiblePager.midY - app.frame.minY) / app.frame.height)
        waitPredicate("label == %@", currentMonth, on: month, "Calendar stayed on \(month.label) after a drag through \(visiblePager)")
        XCTAssertTrue(back.exists)
        swipeBack(on: pager)
        assertGone(back, 5, "A swipe from the leading edge beside the month grid should return")
        require(calendar)
        tapNativeTab("耳机")
        tapBtn("device-inspect-0", 8)
        let deviceMonth = btn("detail-trend-unit-月")
        scrollTo(deviceMonth, maxSwipes: 4, slow: true)
        XCTAssertGreaterThanOrEqual(deviceMonth.frame.height, 44)
        screenshot("Trend-Compact-Headphone")
    }

    func testDayDetailBreakdown() {
        launchApp(light: true)
        require("today-total-duration", 15)
        tapNativeTab("聆听")
        tapBtn("listening-chart-calendar")
        waitTap(el("calendar-day-reading"), 6)
        require("day-detail-devices-title", 5, "当日详情应展示当日使用耳机")
        require("day-detail-timeline-title", 5, "当日详情应展示使用时段")
        XCTAssertTrue(el("day-detail-device-0").exists, "当日详情应列出至少一副耳机")
        XCTAssertTrue(el("day-detail-session-0").exists, "当日详情应列出至少一条时段记录")
        XCTAssertFalse(el("day-detail-toggle-sessions").exists, "使用时段应全部展示，不应收起")
        screenshot("DayDetail-01-Overview")
        if el("day-detail-device-1").exists {
            el("day-detail-device-0").tap()
            screenshot("DayDetail-02-Filtered")
        }
    }

    func testPhase1AcousticSanctuaryPaceAndDeviceScope() {
        launchApp()
        require("today-total-duration", 15)
        snap("Phase1-01-Today-LivePace", after: "today-pace-card", 6, "今日页应展示实时节奏对照卡")
        let (paceHelp, baseline) = (btn("today-pace-info"), app.staticTexts["today-pace-baseline"])
        func openPaceHelp() {
            scrollAndTap(paceHelp, maxSwipes: 4)
            require(baseline)
        }
        func closePaceHelp() {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.9, dy: paceHelp.frame.midY > app.frame.midY ? 0.15 : 0.85)).tap()
            assertGone(baseline)
        }
        XCTAssertFalse(baseline.exists)
        openPaceHelp()
        let originalBaseline = baseline.label
        XCTAssertTrue(originalBaseline.hasPrefix("由最近") && originalBaseline.hasSuffix("数据计算得出") && (originalBaseline.contains("天") || originalBaseline.contains("个周末")))
        screenshot("Phase1-01b-Today-PaceHelp")
        closePaceHelp()
        app.swipeUp()
        require("today-session-ribbon", 5, "今日页应渲染 48pt 声压分段条")
        if tapIfExists(btn("today-detail-session-0"), 4) { pause(0.35) }
        screenshot("Phase1-02-Today-SessionRibbon")
        tapNativeTab("聆听")
        require("overview-total-duration", 8)
        tapBtn("top-filter-button", 5, "总览页顶栏应提供统一筛选入口")
        require("filter-range-card", 4)
        let secondOption = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH 'filter-device-' AND identifier != 'filter-device-all'")).firstMatch
        if tapIfExists(secondOption, 4) {
            tapIfExists(btn("filter-range-30"))
            pause(0.35)
            screenshot("Phase1-03a-UnifiedFilterSheet")
            tapIfExists(btn("filter-done-button"))
            pause(0.55)
            screenshot("Phase1-03-Overview-ScopedDevice")
            tapNativeTab("今日")
            openPaceHelp()
            XCTAssertEqual(baseline.label, originalBaseline, "今日基准取近期历史，与总览筛选无关")
            closePaceHelp()
            tapNativeTab("聆听")
            resetFilter(resetDevice: true)
            pause(0.45)
        }
        tapNativeTab("聆听")
        let clockTab = require(btn("listening-chart-clock"), 8)
        XCTAssertFalse(el("charts-section-声压").exists, "统计页不应再包含声压页签")
        clockTab.tap()
        require("chronometer-active-reading", 6)
        XCTAssertFalse(btn("chronometer-lens-level").exists, "24h 表盘不应再包含时长/声压切换开关")
        XCTAssertFalse(btn("matrix-lens-level").exists, "星期与时段矩阵不应再包含时长/声压切换开关")
        screenshot("Phase1-04-Clock-UnifiedDuration")
    }

    func testFilterKeepsTimeOptionsAnchoredAndUpdatesHeadphones() {
        launchApp(["-ResonanceManyDevices"], tab: "overview", light: true)
        let filter = openFilter(8)
        let (all, month, historical) = (tapBtn("filter-range-0"), btn("filter-range-30"), require(deviceButton(suffix: "|airpods-pro-1")))
        let (airPods, beats) = (deviceButton(suffix: "|airpods-4-anc"), deviceButton(suffix: "|beats-studio-pro"))
        btn("filter-range--1").tap()
        let (datePicker, expandedMonthFrame) = (require(app.datePickers.firstMatch), month.frame)
        month.tap()
        assertGone(datePicker)
        XCTAssertEqual(month.frame.minY, expandedMonthFrame.minY, accuracy: 2)
        XCTAssertEqual(month.frame.midX, expandedMonthFrame.midX, accuracy: 2)
        assertGone(historical)
        XCTAssertTrue(airPods.exists && beats.exists && beats.frame.minY < airPods.frame.minY)
        all.tap()
        require(historical)
        XCTAssertLessThan(airPods.frame.minY, beats.frame.minY)
        btn("filter-done-button").tap()
        require(filter)
    }

    func testFilterAppliesLatestCustomDatesAndRemembersThem() {
        launchApp(["-ResonanceManyDevices"], tab: "overview", light: true)
        let filter = require(btn("top-filter-button"), 8)
        let initialScope = filter.value as? String
        filter.tap()
        let (week, cancel) = (tapBtn("filter-range-7"), btn("filter-cancel-button"))
        cancel.tap()
        assertGone(cancel)
        XCTAssertEqual(filter.value as? String, initialScope)
        filter.tap()
        waitTap(week)
        for id in ["filter-range-90", "filter-range--1", "上月", "近 14 天"] { btn(id).tap() }
        require(app.staticTexts["共 14 天"])
        finishFilter(filter, expecting: "自选日期")
        filter.tap()
        require(app.staticTexts["共 14 天"])
        btn("filter-reset-button").tap()
        finishFilter(filter, expecting: "全部历史")
    }

    func testHistoricalFilterKeepsTodayOnlyHeadphoneProfile() {
        launchApp(["-ResonanceUITestTodayOnlyProfile"], tab: "overview")
        let filter = openFilter()
        tapBtn("filter-range--1")
        btn("上月").tap()
        finishFilter(filter, expecting: "自选日期")
        tapNativeTab("今日")
        let profile = app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND (label CONTAINS %@ OR value CONTAINS %@)", "today-open-profile-", "AirPods Pro 2", "AirPods Pro 2")).firstMatch
        scrollAndTap(profile)
        require(btn("detail-dismiss-button"), 6)
        XCTAssertTrue(app.staticTexts.containing(NSPredicate(format: "label CONTAINS %@", "AirPods Pro 2")).firstMatch.exists)
    }

    func testPosterWaitsForNewHeadphoneReport() {
        launchApp(["-ResonanceUITestSlowOverviewFilter"], tab: "overview")
        openFilter()
        waitTap(app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND label CONTAINS %@", "filter-device-", "AirPods Pro 2")).firstMatch)
        finishFilter()
        let share = btn("open-poster-studio")
        XCTAssertFalse(share.isEnabled)
        waitPredicate("enabled == true", on: share, timeout: 10)
        share.tap()
        require("poster-share-button", 8)
    }

    func testDefaultRangeUsesShortAllLabel() {
        launchApp(["-defaultListeningRange", "0"], modal: "settings")
        let picker = require("settings-default-range-picker", 8)
        let summary = [picker.label, picker.value as? String].compactMap { $0 }.joined(separator: " ")
        XCTAssertTrue(summary.contains("全部") && !summary.contains("全部历史"), summary)
        XCTAssertTrue(picker.isHittable)
        screenshot("Settings-Default-Range")
    }

    func testClockKeepsSelectedWeekdayAcrossRotation() throws {
        launchApp(tab: "clock")
        let (context, chart) = (require("timing-chart-context", 12), el("timing-weekly-schedule"))
        scrollTo(chart, maxSwipes: 5, slow: true)
        let symbols = try XCTUnwrap(zhFormatter().shortWeekdaySymbols)
        let weekdays = Array(symbols.dropFirst()) + symbols.prefix(1)
        let selected = try XCTUnwrap(weekdays.indices.first { !context.label.hasPrefix(weekdays[$0]) })
        let dayX = 4 + (CGFloat(selected) + 0.5) * (chart.frame.width - 48) / 7
        let hourY = 8 + 12.5 * (268.0 - 34) / 24
        chart.coordinate(withNormalizedOffset: .zero).withOffset(CGVector(dx: dayX, dy: hourY)).press(forDuration: 0.25)
        let selection = context.label
        XCTAssertTrue(selection.hasPrefix("\(weekdays[selected]) 12:00"), selection)
        XCUIDevice.shared.orientation = .landscapeLeft
        defer { XCUIDevice.shared.orientation = .portrait }
        XCTAssertEqual(require(context, 8).label, selection)
    }

    func testLongHeadphoneNameFitsAndRemainsReadableInDetails() throws {
        launchApp(tab: "headphones", light: true)
        let (card, dismiss, calibrate) = openCalibrate(cardTimeout: 15)
        let field = require(app.textFields["耳机名称"])
        field.coordinate(withNormalizedOffset: CGVector(dx: 0.95, dy: 0.5)).tap()
        let suffix = " Studio " + String(repeating: "WidebandWireless", count: 11) + " Edition"
        field.typeText(suffix)
        let longName = try XCTUnwrap(field.value as? String)
        XCTAssertTrue(longName.hasSuffix(suffix))
        applyCalibration(dismissing: field)
        let nameBelowHeader = app.staticTexts.matching(NSPredicate(format: "label == %@", longName)).allElementsBoundByIndex.first { $0.frame.minY >= calibrate.frame.maxY - 2 }
        screenshot("LongName-Details")
        XCTAssertGreaterThan(nameBelowHeader?.frame.height ?? 0, 50, "完整名称需要在详情中换行显示")
        dismiss.tap()
        XCTAssertTrue(require(card).label.contains(longName))
        XCTAssertTrue(card.frame.minX >= app.frame.minX && card.frame.maxX <= app.frame.maxX)
        screenshot("LongName-Gallery")
        btn("hardware-mode-对比").tap()
        let swap = require(btn("compare-swap-button"))
        XCTAssertTrue(swap.isHittable)
        swap.tap()
        screenshot("LongName-Compare")
    }

    func testEarClipCalibrationUsesSelectedForm() {
        launchApp(light: true)
        require("today-total-duration", 15)
        tapNativeTab("耳机")
        let (_, _, calibrate) = openCalibrate()
        let picker = waitTap(el("headphone-calibration-form-picker"))
        waitTap(btn("耳夹式").firstMatch)
        applyCalibration(dismissing: picker, shot: "EarClip-Calibration")
        calibrate.tap()
        require(picker)
        XCTAssertTrue(picker.label.contains("耳夹式") || (picker.value as? String) == "耳夹式")
    }

    func testHoursCardOpensOnlyHoursBeforeAndAfterVisitingCalendarDay() {
        launchApp(tab: "listening")
        let (hours, back, dayDetail, dayReading) = (btn("listening-chart-clock"), btn("listening-back"), el("day-detail-timeline-title"), el("calendar-day-reading"))
        func openHours(at offset: CGVector) {
            require(hours, 15).coordinate(withNormalizedOffset: offset).tap()
            require("chronometer-active-reading")
            XCTAssertFalse(dayDetail.exists || dayReading.exists)
        }
        openHours(at: CGVector(dx: 0.5, dy: 0.5))
        back.tap()
        tapBtn("listening-chart-calendar")
        require(dayReading, 8)
        let edge = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.48))
        edge.press(forDuration: 0.02, thenDragTo: edge.withOffset(CGVector(dx: min(60, app.frame.width * 0.17), dy: 0)), withVelocity: .slow, thenHoldForDuration: 0.4)
        XCTAssertTrue(dayReading.isHittable, "The calendar should remain interactive after canceling its return gesture")
        dayReading.tap()
        require(dayDetail)
        btn("完成").tap()
        waitTap(back)
        openHours(at: CGVector(dx: 0.9, dy: 0.5))
    }

    func testListeningChartDetailsSupportSwipeBack() {
        launchApp(tab: "listening")
        for s in ["trend", "clock", "calendar"] {
            let link = tapBtn("listening-chart-\(s)", 15, "\(s) 入口卡片应存在")
            let back = require(btn("listening-back"), 8, "\(s) 详情页应打开")
            edgeSwipeBack()
            require(link, 5, "\(s) 详情页应支持从左边缘侧滑返回")
            assertGone(back, 5, "\(s) 侧滑返回后返回按钮应消失")
        }
    }

    func testChartBackSwipeStartsInsideLeadingSideAndCanCancel() {
        launchApp(tab: "listening")
        let (back, start) = (btn("listening-back"), app.coordinate(withNormalizedOffset: CGVector(dx: 0.17, dy: 0.48)))
        for s in ["trend", "clock", "calendar"] {
            let card = tapBtn("listening-chart-\(s)", 15)
            require(back, 8)
            start.press(forDuration: 0.02, thenDragTo: start.withOffset(CGVector(dx: 30, dy: 2)), withVelocity: .slow, thenHoldForDuration: 0)
            XCTAssertTrue(back.isHittable, "\(s) should stay open after a short drag")
            start.press(forDuration: 0.02, thenDragTo: start.withOffset(CGVector(dx: 104, dy: 26)), withVelocity: .slow, thenHoldForDuration: 0)
            assertGone(back, 5, "\(s) should return after a diagonal swipe starting inside the leading side")
            XCTAssertTrue(card.isHittable)
        }
    }

    func testListeningChartDetailsCloseBackToTheSameCard() {
        launchApp(tab: "listening", light: true)
        let back = btn("listening-back")
        for s in ["trend", "clock", "calendar"] {
            let link = require(btn("listening-chart-\(s)"), 15)
            let cardFrame = link.frame
            link.tap()
            require(back, 8)
            XCTAssertFalse(link.isHittable, "\(s) source should be inactive while its detail is open")
            back.tap()
            assertGone(back)
            XCTAssertEqual(require(link).frame, cardFrame, "\(s) should return to its original location")
        }
    }

    func testHeldEdgeDragOnTrendCancelsOrReturnsToCard() {
        launchApp(tab: "listening", light: true)
        let (trend, back) = (tapBtn("listening-chart-trend", 15), require(btn("listening-back"), 8))
        let start = app.coordinate(withNormalizedOffset: CGVector(dx: 0.02, dy: 0.48))
        let shortTarget = start.withOffset(CGVector(dx: min(60, app.frame.width * 0.17), dy: 0))
        XCTContext.runActivity(named: "Hold the short drag before releasing to cancel") { _ in start.press(forDuration: 0.02, thenDragTo: shortTarget, withVelocity: .slow, thenHoldForDuration: 2) }
        XCTAssertTrue(back.isHittable, "Releasing the short drag should restore the detail page")
        XCTContext.runActivity(named: "Hold the long drag before releasing to return") { _ in edgeSwipeBack(fromX: 0.02, toX: 0.93, y: 0.48, velocity: .fast, hold: 2) }
        assertGone(back)
        XCTAssertTrue(trend.isHittable, "Releasing the long drag should return to the trend card")
    }

    func testCalendarSwipeBackThenReopenCardsNeverOpensDayDetail() {
        launchApp(tab: "listening")
        let (back, dayDetail, dayReading) = (btn("listening-back"), el("day-detail-timeline-title"), el("calendar-day-reading"))
        func swipeBackTo(_ card: String, marker: XCUIElement, timeout: TimeInterval = 5, _ msg: String) {
            edgeSwipeBack()
            tapBtn("listening-chart-\(card)")
            require(marker, timeout)
            XCTAssertFalse(dayDetail.exists, msg)
        }
        tapBtn("listening-chart-calendar", 15)
        require(dayReading, 8)
        swipeBackTo("calendar", marker: dayReading, timeout: 8, "Reopening Calendar after side-swipe back must not open Day Detail")
        dayReading.tap()
        require(dayDetail)
        btn("完成").tap()
        assertGone(dayDetail)
        swipeBackTo("clock", marker: el("chronometer-active-reading"), "Opening Hours after Calendar side-swipe back must not open Day Detail")
        back.tap()
        tapBtn("listening-chart-calendar")
        require(dayReading, 8)
        swipeBackTo("trend", marker: back, "Opening Trend after Calendar side-swipe back must not open Day Detail")
    }

    // MARK: - Helpers

    @discardableResult private func launchApp(_ extra: [String] = [], tab: String? = nil, modal: String? = nil, seeded: Bool = true, light: Bool = false, settings: [String]? = nil) -> XCUIApplication {
        let instance = XCUIApplication()
        instance.launchArguments = (settings ?? launchSettings) + (seeded ? ["-ResonanceUITestSeed"] : []) + (light ? ["-ResonanceForceLight"] : []) + (tab.map { ["-ResonanceStartTab", $0] } ?? []) + (modal.map { ["-ResonanceStartModal", $0] } ?? []) + extra
        instance.launch()
        app = instance
        return instance
    }
    private func launchOverview(_ extra: [String] = [], light: Bool = true, settings: [String]? = nil, tabTitle: String = "聆听") {
        launchApp(extra, light: light, settings: settings)
        require("today-total-duration", 15)
        tapNativeTab(tabTitle)
        require("overview-total-duration", 8)
    }
    private func openSettingsLink(_ id: String, openTimeout: TimeInterval? = nil, linkMsg: String = "", file: StaticString = #filePath, line: UInt = #line) {
        let settings = btn("open-settings-button")
        if let openTimeout { waitTap(settings, openTimeout, file: file, line: line) } else { settings.tap() }
        waitTap(el(id), 5, linkMsg, file: file, line: line)
    }
    private func openCalibrate(cardTimeout: TimeInterval = 8) -> (XCUIElement, XCUIElement, XCUIElement) {
        let (card, dismiss, calibrate) = (tapBtn("device-inspect-0", cardTimeout), require(btn("detail-dismiss-button"), 8), btn("detail-calibrate-button"))
        scrollAndTap(calibrate)
        return (card, dismiss, calibrate)
    }
    private func applyCalibration(dismissing e: XCUIElement, shot: String? = nil, file: StaticString = #filePath, line: UInt = #line) {
        let apply = btn("headphone-calibration-apply-custom")
        XCTAssertTrue(apply.isHittable, file: file, line: line)
        if let shot { screenshot(shot) }
        apply.tap()
        assertGone(e, file: file, line: line)
    }
    private func captureGalleryPass(prefix: String, initialLaunch: Bool) {
        if !initialLaunch { tapNativeTab("今日") }
        snap("\(prefix)-00-Today", after: "today-total-duration", initialLaunch ? 15 : 6)
        tapNativeTab("聆听")
        if !initialLaunch, btn("listening-back").exists { btn("listening-back").tap() }
        snap("\(prefix)-01-Overview", after: "overview-total-duration", initialLaunch ? 8 : 6)
        for (section, marker, timeout, shot, delay) in [("trend", "charts-trend-readout", 6.0, "02-Stats-Trend", false), ("clock", "chronometer-active-reading", 5.0, "03-Stats-Clock", false), ("calendar", "calendar-day-reading", 5.0, "04-Stats-Calendar", true)] {
            openListeningChart(section)
            require(marker, timeout)
            if delay { pause(0.9) }
            screenshot("\(prefix)-\(shot)")
        }
    }
    private func openListeningChart(_ section: String, tab: String = "聆听") {
        let (card, back) = (btn("listening-chart-\(section)"), btn("listening-back"))
        if !card.exists && !back.exists { tapNativeTab(tab) }
        if back.isHittable { back.tap() }
        require(card, 6)
        scrollAndTap(card, maxSwipes: 3)
    }
    private func tapNativeTab(_ title: String) {
        let tabBarBtn = app.tabBars.buttons[title].firstMatch
        if tapIfExists(tabBarBtn, 2.0) { return }
        for (e, t) in [(app.collectionViews.staticTexts[title].firstMatch, 1.5), (btn(title).firstMatch, 1.5), (app.staticTexts[title].firstMatch, 1.0)] where e.waitForExistence(timeout: t) && e.isHittable {
            e.tap()
            return
        }
        for _ in 0..<2 {
            app.swipeDown()
            if tapIfExists(tabBarBtn, 2.0) { return }
        }
        let pill = app.tabBars.firstMatch.buttons.firstMatch
        if pill.exists { pill.tap() }
        if !tapIfExists(tabBarBtn, 3.0) { tabBarBtn.tap() }
    }
    @discardableResult private func openFilter(_ timeout: TimeInterval = 12, file: StaticString = #filePath, line: UInt = #line) -> XCUIElement { tapBtn("top-filter-button", timeout, file: file, line: line) }
    private func finishFilter(_ filter: XCUIElement? = nil, expecting text: String? = nil, waitGone: Bool = true, file: StaticString = #filePath, line: UInt = #line) {
        let done = btn("filter-done-button")
        done.tap()
        if waitGone { assertGone(done, file: file, line: line) }
        if let filter, let text { XCTAssertTrue((filter.value as? String)?.contains(text) == true, file: file, line: line) }
    }
    private func resetFilter(resetDevice: Bool = false) {
        btn("top-filter-button").tap()
        let reset = btn("filter-reset-button")
        if reset.waitForExistence(timeout: 3) && reset.isEnabled {
            reset.tap()
        } else {
            if resetDevice { tapIfExists(btn("filter-device-all")) }
            tapIfExists(btn("filter-range-0"))
        }
        tapIfExists(btn("filter-done-button"))
    }
    private func edgeSwipeBack(fromX: CGFloat = 0.02, toX: CGFloat = 0.85, y: CGFloat = 0.5, velocity: XCUIGestureVelocity = .fast, hold: TimeInterval = 0) { app.coordinate(withNormalizedOffset: CGVector(dx: fromX, dy: y)).press(forDuration: 0.02, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: toX, dy: y)), withVelocity: velocity, thenHoldForDuration: hold) }
    private func scrollTo(_ e: XCUIElement, maxSwipes: Int = 6, slow: Bool = false, file: StaticString = #filePath, line: UInt = #line) {
        for _ in 0..<maxSwipes where !e.isHittable { slow ? app.swipeUp(velocity: .slow) : app.swipeUp() }
        XCTAssertTrue(e.isHittable, file: file, line: line)
    }
    private func scrollAndTap(_ e: XCUIElement, maxSwipes: Int = 6, slow: Bool = false, file: StaticString = #filePath, line: UInt = #line) {
        scrollTo(e, maxSwipes: maxSwipes, slow: slow, file: file, line: line)
        e.tap()
    }
    @discardableResult private func tapIfExists(_ e: XCUIElement, _ timeout: TimeInterval = 2) -> Bool {
        guard e.waitForExistence(timeout: timeout) else { return false }
        e.tap()
        return true
    }
    @discardableResult private func waitTap(_ e: XCUIElement, _ timeout: TimeInterval = 5, _ msg: String = "", file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        require(e, timeout, msg, file: file, line: line).tap()
        return e
    }
    @discardableResult private func tapBtn(_ id: String, _ timeout: TimeInterval = 5, _ msg: String = "", file: StaticString = #filePath, line: UInt = #line) -> XCUIElement { waitTap(btn(id), timeout, msg, file: file, line: line) }
    @discardableResult private func require(_ e: XCUIElement, _ timeout: TimeInterval = 5, _ msg: String = "", file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        XCTAssertTrue(e.waitForExistence(timeout: timeout), msg, file: file, line: line)
        return e
    }
    @discardableResult private func require(_ id: String, _ timeout: TimeInterval = 5, _ msg: String = "", file: StaticString = #filePath, line: UInt = #line) -> XCUIElement { require(el(id), timeout, msg, file: file, line: line) }
    @discardableResult private func snap(_ name: String, after e: XCUIElement, _ timeout: TimeInterval = 5, _ msg: String = "", file: StaticString = #filePath, line: UInt = #line) -> XCUIElement {
        let target = require(e, timeout, msg, file: file, line: line)
        screenshot(name)
        return target
    }
    @discardableResult private func snap(_ name: String, after id: String, _ timeout: TimeInterval = 5, _ msg: String = "", file: StaticString = #filePath, line: UInt = #line) -> XCUIElement { snap(name, after: el(id), timeout, msg, file: file, line: line) }
    private func assertGone(_ e: XCUIElement, _ timeout: TimeInterval = 5, _ msg: String = "", file: StaticString = #filePath, line: UInt = #line) { XCTAssertTrue(e.waitForNonExistence(timeout: timeout), msg, file: file, line: line) }
    private func waitPredicate(_ format: String, _ args: Any..., on object: Any, timeout: TimeInterval = 5, _ msg: String = "", file: StaticString = #filePath, line: UInt = #line) { XCTAssertEqual(XCTWaiter.wait(for: [XCTNSPredicateExpectation(predicate: NSPredicate(format: format, argumentArray: args), object: object)], timeout: timeout), .completed, msg, file: file, line: line) }
    private func deviceButton(suffix: String) -> XCUIElement { app.buttons.matching(NSPredicate(format: "identifier BEGINSWITH %@ AND identifier ENDSWITH %@", "filter-device-", suffix)).firstMatch }
    private func textMatching(_ format: String, _ args: Any...) -> XCUIElement { app.staticTexts.matching(NSPredicate(format: format, argumentArray: args)).firstMatch }
    private func zhFormatter() -> DateFormatter {
        let f = DateFormatter()
        f.locale = Locale(identifier: "zh_CN")
        return f
    }
    private func pause(_ seconds: TimeInterval) { RunLoop.current.run(until: Date().addingTimeInterval(seconds)) }
    private func btn(_ id: String) -> XCUIElement { app.buttons[id] }
    private func el(_ id: String) -> XCUIElement { app.descendants(matching: .any).matching(identifier: id).firstMatch }
    private func screenshot(_ name: String, immediate: Bool = false) {
        if !immediate { pause(0.65) }
        let shot = (!immediate && XCUIApplication().windows.firstMatch.exists) ? XCUIApplication().screenshot() : XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
