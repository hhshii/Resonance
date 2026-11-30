import type { SiteStrings } from "./types";

export const zhHans: SiteStrings = {
  pageTitle: "耳机回声 · Resonance — 听见习惯，看见回声",
  privacyPageTitle: "隐私政策 · 耳机回声 Resonance",
  supportPageTitle: "技术支持与常见问题 · 耳机回声 Resonance",
  brand: "耳机回声",
  nav: {
    overview: "概览",
    privacy: "隐私",
    support: "支持",
    appStore: "下载",
    languageLabel: "切换语言",
  },
  hero: {
    productName: "耳机回声",
    headlineLine1: "听见习惯，",
    headlineLine2: "看见回声。",
    subtitle:
      "直读 Apple 健康已有耳机音频记录，在你的设备本地呈现跨年播放时长、24 小时节律、等效声级与每副耳机的陪伴档案。",
    primaryCta: "下载",
    secondaryCta: "了解本地隐私架构",
    screenAlt: "耳机回声总览交互预览",
    mock: {
      ranges: ["全部", "30 天", "7 天"],
      totalLabel: "累计播放",
      totalValues: ["861 小时 4 分", "48 小时 20 分", "11 小时 45 分"],
      daysLabel: "活跃天数",
      daysValues: ["562 / 759 天", "27 / 30 天", "7 / 7 天"],
      avgDbLabel: "等效音量",
      safeHint: "低于 80 dB 占 95%",
      streakLabel: "连续聆听",
      streakValues: ["8 天", "6 天", "7 天"],
      topGearLabel: "主力耳机",
      heatmapTitle: "全年聆听足迹",
      heatmapLegendLow: "浅",
      heatmapLegendHigh: "深",
      avgLineLabel: "7 日均线",
      minPerDaySuffix: " 分钟/天",
    },
  },
  scrubLines: [
    "无需手动记录，也不必从头开始。",
    "Apple 健康早已静静留存了你多年的耳机播放历史。",
    "耳机回声在设备本地直接读取，自动去重重叠区间，",
    "以声能加权还原真实等效声级，",
    "让每一段旋律与每一副耳机，都有迹可循。",
  ],
  highlights: {
    title: "先睹为快。",
    hint: "左右滑动，或直接点按卡片内的控件体验",
    prevAria: "上一张亮点",
    nextAria: "下一张亮点",
    slideAria: (n) => `切换到第 ${n} 张`,
    slide1Title1: "跨年聆听足迹，",
    slide1Title2: "一眼了然。",
    slide1Body:
      "从近 7 天到 Apple 健康留存多年的全部播放记录，自动跨设备去重重叠样本，让总时长、日均走势与 7 日均线清晰铺展。",
    slide1Stat1Suffix: " 小时",
    slide1Stat1Label: "759 天演示样本总时长",
    slide1Stat2Label: "低于 80 dB(A) 时长占比",
    slide2Title1: "360° 昼夜圆盘，",
    slide2Title2: "看见你的黄金时段。",
    slide2Body:
      "将全天 24 小时的音频播放收进一枚声学表盘。轻触或滑过任意刻度，清晨通勤、午后专注与深夜放空的节律跃然眼前。",
    slide2Presets: [
      { h: 8, label: "清晨 08:00" },
      { h: 15, label: "午后 15:00" },
      { h: 21, label: "夜晚 21:00" },
    ],
    noData: "无记录",
    ofDay: (pct) => `占全天 ${pct}%`,
    slide3Title1: "每一副耳机，",
    slide3Title2: "都有专属档案。",
    slide3Body:
      "内置 270+ 耳机型号识别与 80+ 透明硬件图库，按头戴、入耳、半入耳与开放式真实形态匹配，呈现各设备的陪伴跨度与对比数据。",
    shareShort: (pct, db) => `占 ${pct}% · ${db} dB`,
    gearFooter: (hours, days) => `${hours} · 跨度 ${days} 天`,
    slide4Title1: "声纹海报，",
    slide4Title2: "把聆听定格成画。",
    slide4Body:
      "名片、榜单、性格、热力、极简 5 套版式搭配 5 款主题配色。全程在设备本地渲染，仅在你主动分享时传递给系统面板。",
    currentTheme: (name) => `当前主题：${name}`,
    themeNames: ["曜石黑", "瓷白", "蓝宝深海", "落日橙", "钛金属灰"],
    posterTotal: "861 小时 4 分",
    posterTagline: "晨光拾音人 · 08:00 峰值",
  },
  hardwareStory: {
    title: "戴上哪一副，声音就留下哪一种印记。",
    subtitle: "按真实硬件形态离线匹配模型，独立统计每副耳机的等效声级、常用时段与陪伴跨度。",
    catalogBadge: "离线耳机目录 · 270+ 型号识别 · 80+ 透明硬件图",
    chapters: [
      {
        gearIdx: 0,
        title: "头戴沉浸，沉入长时间专注",
        body: "从桌面工作到整张专辑，清晰呈现你最常用头戴耳机的累计播放、日均时长与温和声压区间。",
        metricLabel: "累计播放 · 等效声级",
        metricValue: "572 小时 · 74 dB(A)",
      },
      {
        gearIdx: 1,
        title: "入耳随行，串联每天的通勤节奏",
        body: "相邻片段间隔不超过 180 秒自动合并为同一次收听，真实还原早晚路途中的每一次出场。",
        metricLabel: "设备占比 · 峰值时段",
        metricValue: "21.4% · 18:00–19:00",
      },
      {
        gearIdx: 3,
        title: "开放耳夹，形态精准对应",
        body: "严格区分开放式耳夹、半入耳与硅胶入耳形态，不混用占位外观，让不同形态的耳机都拥有得体档案。",
        metricLabel: "低于 80 dB 占比 · 等效声级",
        metricValue: "99% · 71 dB(A)",
      },
    ],
  },
  privacy: {
    title1: "您的健康数据，",
    title2: "从未离开您的设备。",
    subtitle:
      "耳机回声采用 100% 本地离线架构：不注册账号、不连接开发者服务器、不含任何第三方统计或广告 SDK。所有计算与海报渲染均在您的设备本地完成。",
    cards: [
      {
        val: "只读",
        title: "Apple HealthKit",
        desc: "仅申请「耳机音频音量」只读权限，绝不向 Apple 健康写入、修改或删除记录。",
      },
      {
        val: "0 Bytes",
        title: "云端数据上传",
        desc: "所有时长汇总、等效声级与图表均在设备本地计算，无任何网络上报。",
      },
      {
        val: "0 个",
        title: "第三方追踪 SDK",
        desc: "纯原生 SwiftUI、Swift Charts 与 HealthKit 构建，零第三方依赖。",
      },
      {
        val: "随时可撤",
        title: "完全由您掌控",
        desc: "可在系统设置中随时撤销权限；卸载应用即同步清除本机沙盒缓存。",
      },
    ],
    readFull: "快速查阅完整隐私政策",
    openStandalone: "打开独立隐私政策页",
    updatedNote: "生效与更新日期：2026-11-25 · 严格遵循 Apple HealthKit 隐私规范",
    sheetTitle: "耳机回声（Resonance）隐私政策",
    sheetUpdated: "生效与更新日期：2026-11-25",
    sheetCloseAria: "关闭隐私政策",
    sheetIntroLead: "耳机回声（Resonance）",
    sheetIntroRest:
      "是一款 100% 本地离线运行的耳机音频统计应用。我们承诺绝不收集、上传、出售或与第三方共享您的任何个人健康信息。",
    clauses: [
      {
        title: "1. 我们读取哪些数据",
        body: "仅在获得您的明确授权后，通过 Apple HealthKit 只读访问「耳机音频音量（Headphone Audio Exposure）」记录及附带的设备元数据（如耳机名称、型号标识）。本应用不会向 Apple 健康写入、修改或删除任何数据。",
      },
      {
        title: "2. 数据如何在本机处理",
        body: "所有播放时长汇总、24 小时分布、趋势图表、声能加权音量和耳机占比均在您的 iPhone / iPad 本地离线计算。本机沙盒仅保存汇总统计摘要缓存及界面偏好设置，不建立账号，不连接开发者服务器，不提供云端同步。使用「分享图片」时，仅在您主动点击系统分享面板后才将海报传递给目标应用。",
      },
      {
        title: "3. Apple HealthKit 保护承诺",
        body: "我们绝不将任何通过 HealthKit 获取的数据用于广告、营销、数据挖掘或第三方分析。本应用不含任何第三方统计 SDK、广告 SDK 或网络追踪组件。",
      },
      {
        title: "4. 您的控制权与数据删除",
        body: "您可随时前往「设置 → 健康 → 数据访问与设备 → 耳机回声」撤销读取权限；卸载应用后，本机沙盒中保存的全部本地缓存与偏好设置将被系统一并清除。",
      },
    ],
    contactPrefix:
      "5. 非医疗声明与联系我们：应用展示的播放时长、等效声级与 ≥80 dB(A) 占比仅用于个人收听习惯参考，不构成医疗诊断或听力健康建议。如有疑问请联系",
  },
  support: {
    title: "常见问题与支持。",
    subtitle: "关于 Apple 健康授权、统计口径与耳机型号识别的实用说明。",
    quickStepsTitle: "首次打开未显示记录？3 步快速排查",
    quickSteps: [
      {
        step: "01",
        title: "确认健康库已有样本",
        desc: "打开 Apple「健康」→ 浏览 → 听觉 →「耳机音频音量」，确认系统中已保留历史播放样本。",
      },
      {
        step: "02",
        title: "检查只读权限开关",
        desc: "前往「设置 → 健康 → 数据访问与设备 → 耳机回声」，确认读取权限已开启。",
      },
      {
        step: "03",
        title: "iPad 开启 iCloud 健康同步",
        desc: "如在 iPad 上查看，请确认「设置 → Apple 账户 → iCloud」中已打开「健康」同步。",
      },
    ],
    faqs: [
      {
        id: "no-data",
        q: "为什么打开后显示没有记录？",
        a: "无样本并不代表一定拒绝了授权。请依次检查：1) 打开 Apple「健康」App → 浏览 → 听觉 →「耳机音频音量」，确认系统中已有历史样本；2) 前往「设置 → 健康 → 数据访问与设备 → 耳机回声」开启读取权限；3) 若在 iPad 上使用，请确认 iCloud 已开启「健康」同步。",
      },
      {
        id: "network",
        q: "为什么系统可能会弹出无线数据权限提示？",
        a: "耳机回声完全离线运行，不含任何网络请求代码。部分地区的 iOS 设备首次启动应用时系统会按默认策略弹出无线数据提示，直接选择「不允许」即可，所有功能不受任何影响。",
      },
      {
        id: "methodology",
        q: "播放时长与等效声级是如何计算的？",
        a: "本应用统计的是 Apple 健康记录到的「有音频播放的时长」（非单纯佩戴时长）。同一时间的重叠样本已自动去重；相邻播放间隔不超过 180 秒合并为同一次收听；等效声级采用按秒加权的声能公式 10 × log₁₀(Σ(t × 10^(dB/10)) / Σt) 计算，而非直接平均分贝。",
      },
      {
        id: "devices",
        q: "为什么有时会出现「未知耳机」或同名耳机合并？",
        a: "耳机分组完全依据系统写入 Apple 健康时的设备元数据。若某副蓝牙耳机未提供型号标识，应用会归类为「未知耳机」（不会把记录样本的 iPhone 或 Apple Watch 误算成耳机）；两副同名同款耳机因元数据一致可能会合并统计。",
      },
    ],
    contactTitle: "遇到问题或想补充未收录的耳机型号？",
    contactSubtitle: "欢迎直接发邮件给开发者，通常会在 48 小时内回复。",
    emailBtn: "发送邮件",
    copied: "已复制邮箱",
    footnote1:
      "1. 耳机回声统计的是 Apple 健康记录到的有声播放样本（非单纯佩戴时长）；等效声级与 ≥80 dB(A) 占比仅作个人收听习惯参考，不构成医疗诊断或听力健康建议。",
    footnote2:
      "2. 页面展示的 861 小时与耳机分布均为合成演示数据。「全部历史」以 Apple 健康当前保留且授权读取的最早有效样本为起点。需要 iOS 18 或更高版本。",
    copyright: "© 2026 耳机回声 · Resonance",
    footerHome: "产品概览",
    footerPrivacy: "隐私政策",
    footerSupport: "技术支持",
    footerContact: "联系开发者",
  },
  formatMinutes: (mins) => {
    const h = Math.floor(mins / 60);
    const m = mins % 60;
    if (h === 0) return `${m} 分钟`;
    if (m === 0) return `${h} 小时`;
    return `${h} 小时 ${m} 分`;
  },
  formatGearHours: (zhStr) => zhStr,
};
