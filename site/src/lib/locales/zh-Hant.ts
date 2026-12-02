import type { SiteStrings } from "./types";

export const zhHant: SiteStrings = {
  pageTitle: "耳機回聲 · Resonance — 聽見習慣，看見回聲",
  privacyPageTitle: "隱私權政策 · 耳機回聲 Resonance",
  supportPageTitle: "技術支援與常見問題 · 耳機回聲 Resonance",
  brand: "耳機回聲",
  nav: {
    menuLabel: "網站導覽",
    overview: "概覽",
    privacy: "隱私",
    support: "支援",
    appStore: "下載",
    languageLabel: "切換語言",
  },
  hero: {
    productName: "耳機回聲",
    headlineLine1: "聽見習慣，",
    headlineLine2: "看見回聲。",
    subtitle:
      "直讀 Apple 健康既有的耳機音訊紀錄，在你的裝置本機呈現跨年播放時長、24 小時節律、等效聲級與每副耳機的陪伴檔案。",
    primaryCta: "下載",
    secondaryCta: "了解本機隱私架構",
    compatibility: "需要 iOS 18 或 iPadOS 18 以上版本",
    screenAlt: "耳機回聲總覽互動預覽",
    mock: {
      demoLabel: "示範資料",
      rangeLabel: "日期範圍",
      ranges: ["全部", "30 天", "7 天"],
      totalLabel: "累計播放",
      daysLabel: "有紀錄的天數",
      daysRatio: (recorded, span) => `${recorded} / ${span} 天`,
      averageLabel: "有紀錄日的日均播放",
      weekdays: "週一至週日",
      topGearLabel: "播放最多的耳機",
    },
  },
  scrubLines: [
    "無需手動記錄，也不必從頭開始。",
    "Apple 健康早已靜靜留存了你多年的耳機播放歷史。",
    "耳機回聲在裝置本機直接讀取，自動去重重疊區間，",
    "以聲能加權還原真實等效聲級，",
    "讓每一段旋律與每一副耳機，都有跡可循。",
  ],
  highlights: {
    title: "先睹為快。",
    hint: "左右滑動，或直接點按卡片內的控制項體驗",
    features: ["聆聽足跡", "時段", "耳機", "海報"],
    slide1Title1: "跨年聆聽足跡，",
    slide1Title2: "一眼瞭然。",
    slide1Body:
      "從近 7 天到 Apple 健康留存多年的全部播放紀錄，自動跨裝置去重重疊樣本，讓總時長、日均走勢與 7 日均線清晰展開。",
    slide1Stat1Suffix: " 小時",
    slide1Stat1Label: "759 天示範樣本總時長",
    slide1Stat2Label: "低於 80 dB(A) 時長佔比",
    heatmapTitle: "全年聆聽足跡",
    heatmapLegendLow: "少",
    heatmapLegendHigh: "多",
    minPerDaySuffix: " 分鐘/天",
    dailyDemoTitle: "每日播放 · 示範",
    chooseDay: "選擇日期",
    averageLabel: "7 日平均",
    slide2Title1: "360° 晝夜圓盤，",
    slide2Title2: "看見你的黃金時段。",
    slide2Body:
      "將全天 24 小時的音訊播放收進一枚聲學錶盤。輕觸或滑過任意刻度，清晨通勤、午後專注與深夜放空的節律躍然眼前。",
    slide2Presets: [
      { h: 8, label: "清晨 08:00" },
      { h: 15, label: "午後 15:00" },
      { h: 21, label: "夜晚 21:00" },
    ],
    noData: "無紀錄",
    ofDay: (pct) => `佔全天 ${pct}%`,
    gearTitle: "哪副耳機用得最多？",
    gearBody: "這四副耳機依範例播放時長佔比排列。選一副，查看它的聆聽紀錄。",
    gearPeakLabel: "最常聆聽的時段",
    gearLevelLabel: "等效聲級",
    gearSpanLabel: "首末紀錄跨度",
    slide4Title1: "聲紋海報，",
    slide4Title2: "把聆聽定格成畫。",
    slide4Body:
      "名片、榜單、性格、熱力、極簡 5 套版式搭配 5 款主題配色。全程於裝置本機算圖，僅在你主動分享時傳遞給系統面板。",
    currentTheme: (name) => `目前主題：${name}`,
    themeNames: ["曜石黑", "瓷白", "藍寶深海", "落日橙", "鈦金屬灰"],
    posterTotal: "861 小時 4 分",
    posterTagline: "晨光拾音人 · 08:00 峰值",
  },
  privacy: {
    title1: "您的健康資料，",
    title2: "從未離開您的裝置。",
    subtitle:
      "耳機回聲採用 100% 本機離線架構：不註冊帳號、不連線開發者伺服器、不含任何第三方統計或廣告 SDK。所有計算與海報算圖皆在您的裝置本機完成。",
    cards: [
      {
        val: "唯讀",
        title: "Apple HealthKit",
        desc: "僅申請「耳機音訊音量」唯讀權限，絕不向 Apple 健康寫入、修改或刪除紀錄。",
      },
      {
        val: "0 Bytes",
        title: "雲端資料上傳",
        desc: "所有時長彙總、等效聲級與圖表皆於裝置本機計算，無任何網路上報。",
      },
      {
        val: "0 個",
        title: "第三方追蹤 SDK",
        desc: "純原生 SwiftUI、Swift Charts 與 HealthKit 建構，零第三方依賴。",
      },
      {
        val: "隨時可撤",
        title: "完全由您掌控",
        desc: "可於系統設定中隨時撤銷權限；移除 App 即同步清除本機沙盒快取。",
      },
    ],
    readFull: "閱讀完整隱私權政策",
    updatedNote: "生效與更新日期：2026-11-25 · 嚴格遵循 Apple HealthKit 隱私規範",
    sheetTitle: "耳機回聲（Resonance）隱私權政策",
    sheetUpdated: "生效與更新日期：2026-11-25",
    sheetIntroLead: "耳機回聲（Resonance）",
    sheetIntroRest:
      "是一款 100% 本機離線運作的耳機音訊統計 App。我們承諾絕不收集、上傳、出售或與第三方共享您的任何個人健康資訊。",
    clauses: [
      {
        title: "1. 我們讀取哪些資料",
        body: "僅在獲得您的明確授權後，透過 Apple HealthKit 唯讀存取「耳機音訊音量（Headphone Audio Exposure）」紀錄及附帶裝置中繼資料（如耳機名稱、型號識別碼）。本 App 不會向 Apple 健康寫入、修改或刪除任何資料。",
      },
      {
        title: "2. 資料如何在本機處理",
        body: "所有播放時長彙總、24 小時分佈、趨勢圖表、聲能加權音量與耳機佔比均於您的 iPhone / iPad 本機離線運算。本機沙盒僅保存摘要快取與介面偏好設定，無帳號、不連線伺服器、亦無雲端同步。分享海報時，僅在您主動點擊系統分享面板後才傳遞給目標 App。",
      },
      {
        title: "3. Apple HealthKit 保護承諾",
        body: "我們絕不將任何 HealthKit 資料用於廣告、行銷、資料探勘或第三方分析。本 App 不含任何第三方統計 SDK、廣告 SDK 或追蹤元件。",
      },
      {
        title: "4. 您的控制權與資料刪除",
        body: "您可隨時前往「設定 → 健康 → 資料取用權限與裝置 → 耳機回聲」撤銷讀取權限；解除安裝後，本機沙盒中的所有快取與偏好設定將一併清除。",
      },
    ],
    contactPrefix:
      "5. 非醫療聲明與聯絡我們：播放時長、等效聲級與 ≥80 dB(A) 佔比僅供個人收聽習慣參考，不構成醫療診斷或聽力健康建議。如有疑問請聯繫",
  },
  support: {
    title: "常見問題與支援。",
    subtitle: "關於 Apple 健康授權、統計口徑與耳機型號辨識的實用說明。",
    quickStepsTitle: "首次打開未顯示紀錄？3 步快速排查",
    quickSteps: [
      {
        step: "01",
        title: "確認健康資料庫已有樣本",
        desc: "開啟 Apple「健康」→ 瀏覽 → 聽覺 →「耳機音訊音量」，確認系統已保留歷史播放樣本。",
      },
      {
        step: "02",
        title: "檢查唯讀權限開關",
        desc: "前往「設定 → 健康 → 資料取用權限與裝置 → 耳機回聲」，確認讀取權限已開啟。",
      },
      {
        step: "03",
        title: "iPad 開啟 iCloud 健康同步",
        desc: "如在 iPad 上檢視，請確認「設定 → Apple 帳號 → iCloud」中已開啟「健康」同步。",
      },
    ],
    faqs: [
      {
        id: "no-data",
        q: "為什麼打開後顯示沒有紀錄？",
        a: "無樣本並不代表一定拒絕了授權。請依序確認：1) 開啟 Apple「健康」App → 瀏覽 → 聽覺 →「耳機音訊音量」，確認系統已有歷史樣本；2) 前往「設定 → 健康 → 資料取用權限與裝置 → 耳機回聲」開啟讀取權限；3) iPad 用戶請確認 iCloud 已開啟「健康」同步。",
      },
      {
        id: "network",
        q: "為什麼系統可能會彈出網路權限提示？",
        a: "耳機回聲完全離線運作，不含任何網路請求程式碼。即使在提示中選擇不允許無線數據，所有統計與海報功能依然完整可用。",
      },
      {
        id: "methodology",
        q: "播放時長與等效聲級是如何計算的？",
        a: "本 App 統計的是 Apple 健康記錄到的「有音訊播放的時長」（非單純配戴時長）。重疊時段自動去重；相鄰播放間隔不超過 180 秒合併為同一次收聽；等效聲級採用按秒加權的聲能公式 10 × log₁₀(Σ(t × 10^(dB/10)) / Σt) 計算。",
      },
      {
        id: "devices",
        q: "為什麼有時會出現「未知耳機」或同名耳機合併？",
        a: "耳機分組完全依據系統寫入 Apple 健康時的裝置中繼資料。若耳機未提供型號識別，會歸類為「未知耳機」（不會將 iPhone 或 Apple Watch 誤算為耳機）；兩副同名同款耳機因中繼資料一致可能會合併統計。",
      },
    ],
    contactTitle: "遇到問題或想補充未收錄的耳機型號？",
    contactSubtitle: "歡迎直接寄信給開發者，通常會在 48 小時內回覆。",
    emailBtn: "寄送郵件",
    copyEmail: "複製電子郵件地址",
    manualCopy: "請手動複製上方電子郵件地址。",
    copied: "已複製信箱",
    footnote1:
      "1. 耳機回聲統計的是 Apple 健康記錄到的有聲播放樣本（非單純配戴時長）；等效聲級與 ≥80 dB(A) 佔比僅供個人參考，不構成醫療診斷或聽力健康建議。",
    footnote2:
      "2. 頁面展示的 861 小時與耳機分佈為合成示範資料。「全部歷史」以 Apple 健康目前保留且授權讀取的最早有效樣本為起點。需 iOS 18 或以上版本。",
    copyright: "© 2026 耳機回聲 · Resonance",
    footerHome: "產品概覽",
    footerPrivacy: "隱私權政策",
    footerSupport: "技術支援",
    footerContact: "聯絡開發者",
  },
  formatMinutes: (mins) => {
    const h = Math.floor(mins / 60);
    const m = mins % 60;
    if (h === 0) return `${m} 分鐘`;
    if (m === 0) return `${h} 小時`;
    return `${h} 小時 ${m} 分`;
  },
};
