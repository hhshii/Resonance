import type { SiteStrings } from "./types";

export const ja: SiteStrings = {
  pageTitle: "Resonance — 聴く習慣を、美しい記録に。",
  privacyPageTitle: "プライバシーポリシー — Resonance",
  supportPageTitle: "サポート & FAQ — Resonance",
  brand: "Resonance",
  nav: {
    overview: "概要",
    privacy: "プライバシー",
    support: "サポート",
    appStore: "ダウンロード",
    languageLabel: "言語を切り替え",
  },
  hero: {
    productName: "Resonance",
    headlineLine1: "聴く習慣を、",
    headlineLine2: "美しい記録に。",
    subtitle:
      "Apple ヘルスケアのヘッドフォン音量データを端末内で直接読み取り、数年にわたる再生時間・24時間リズム・等価音量・機器別アーカイブをオフラインで可視化します。",
    primaryCta: "ダウンロード",
    secondaryCta: "プライバシー設計を見る",
    screenAlt: "Resonance 概要インタラクティブプレビュー",
    mock: {
      ranges: ["全期間", "30日", "7日"],
      totalLabel: "合計再生時間",
      totalValues: ["861時間 4分", "48時間 20分", "11時間 45分"],
      daysLabel: "再生日数",
      daysValues: ["562 / 759日", "27 / 30日", "7 / 7日"],
      avgDbLabel: "等価音量",
      safeHint: "80 dB 未満 95%",
      streakLabel: "連続日数",
      streakValues: ["8 日", "6 日", "7 日"],
      topGearLabel: "メイン機器",
      heatmapTitle: "年間リスニング推移",
      heatmapLegendLow: "少",
      heatmapLegendHigh: "多",
      avgLineLabel: "7日平均",
      minPerDaySuffix: " 分/日",
    },
  },
  scrubLines: [
    "手動での記録も、一からのやり直しも不要。",
    "Apple ヘルスケアには、長年の再生履歴が静かに残っています。",
    "Resonance は端末内で直接読み取り、重複区間を自動で整理。",
    "音響エネルギー加重で正確な等価音量を算出し、",
    "愛用してきたすべてのヘッドフォンに確かな記録を残します。",
  ],
  highlights: {
    title: "主なハイライト。",
    hint: "横にスワイプ、またはカード内で直接操作できます",
    prevAria: "前のハイライト",
    nextAria: "次のハイライト",
    slideAria: (n) => `${n}番目のハイライトへ`,
    slide1Title1: "数年の再生履歴を、",
    slide1Title2: "ひと目でクリアに。",
    slide1Body:
      "直近7日間から Apple ヘルスケアに残る全期間まで、複数デバイスの重複サンプルを自動で重複排除。合計時間や7日平均を美しく見渡せます。",
    slide1Stat1Suffix: " 時間",
    slide1Stat1Label: "759日間のデモデータ合計",
    slide1Stat2Label: "80 dB(A) 未満の割合",
    slide2Title1: "360° 24時間ダイヤル。",
    slide2Title2: "よく聴く時間帯を発見。",
    slide2Body:
      "1日24時間の再生記録を1つの音響リングに凝縮。目盛りをタップまたはなぞるだけで、通勤・集中・深夜のリズムが浮かび上がります。",
    slide2Presets: [
      { h: 8, label: "朝 08:00" },
      { h: 15, label: "午後 15:00" },
      { h: 21, label: "夜 21:00" },
    ],
    noData: "記録なし",
    ofDay: (pct) => `1日の ${pct}%`,
    slide3Title1: "すべてのヘッドフォンに、",
    slide3Title2: "専用のアーカイブを。",
    slide3Body:
      "270機種以上のモデル判別と80点以上の透過ハードウェア画像を収録。オーバーイヤー、カナル型、インナーイヤー、オープンイヤーを正確に見分けて比較できます。",
    shareShort: (pct, db) => `シェア ${pct}% · ${db} dB`,
    gearFooter: (hours, days) => `${hours} · ${days}日間`,
    slide4Title1: "音響ポスター。",
    slide4Title2: "聴いた時間を1枚に。",
    slide4Body:
      "5つのレイアウトと5種類のテーマ配色を自在に組み合わせ。端末内で高精細に生成され、共有をタップした時だけシステムシートへ渡されます。",
    currentTheme: (name) => `テーマ：${name}`,
    themeNames: ["オブシディアン", "ポーセリン", "サファイア", "サンセット", "チタニウム"],
    posterTotal: "861時間 04分",
    posterTagline: "朝型リスナー · 08:00 ピーク",
  },
  hardwareStory: {
    title: "手に取るヘッドフォンごとに、音の記憶を。",
    subtitle: "オフラインの形状判別により、機器ごとの等価音量・ピーク時間帯・使用期間を独立して集計します。",
    catalogBadge: "オフライン収録 · 270+ モデル判別 · 80+ 透過画像",
    chapters: [
      {
        gearIdx: 0,
        title: "オーバーイヤーで深く集中する時間",
        body: "デスクワークからアルバム通聴まで、メイン機の累計再生時間や穏やかな音量バランスを明確に振り返れます。",
        metricLabel: "累計再生 · 等価音量",
        metricValue: "572 時間 · 74 dB(A)",
      },
      {
        gearIdx: 1,
        title: "毎日の通勤に寄り添うカナル型",
        body: "180秒以内の短い中断は1つのセッションとして自然に統合し、朝夕のリスニングリズムを忠実に再現します。",
        metricLabel: "シェア · ピーク時間帯",
        metricValue: "21.4% · 18:00–19:00",
      },
      {
        gearIdx: 3,
        title: "オープンイヤーも実物に近い形状で",
        body: "イヤーカフ型・インナーイヤー型・カナル型を厳密に区別し、どのスタイルのイヤホンも洗練されたアーカイブに収めます。",
        metricLabel: "80 dB 未満 · 等価音量",
        metricValue: "99% · 71 dB(A)",
      },
    ],
  },
  privacy: {
    title1: "あなたのヘルスケアデータは、",
    title2: "デバイスの外へ一切出ません。",
    subtitle:
      "Resonance は 100% オフライン設計です。アカウント不要、開発者サーバーなし、第三者の解析・広告 SDK も一切含まれません。",
    cards: [
      {
        val: "読み取り専用",
        title: "Apple HealthKit",
        desc: "ヘッドフォン音量の読み取り権限のみ要求し、書き込み・変更・削除は一切行いません。",
      },
      {
        val: "0 Bytes",
        title: "外部アップロード",
        desc: "すべての集計、等価音量計算、ポスター生成はお使いのデバイス内で完結します。",
      },
      {
        val: "0 個",
        title: "追跡 SDK",
        desc: "純正の SwiftUI・Swift Charts・HealthKit のみで構築された外部依存ゼロ設計。",
      },
      {
        val: "いつでも解除",
        title: "完全なコントロール",
        desc: "設定からいつでもアクセスを解除可能。アプリ削除でローカルキャッシュも消去されます。",
      },
    ],
    readFull: "プライバシーポリシー全文を見る",
    openStandalone: "専用プライバシーページへ",
    updatedNote: "最終更新日：2026-11-25 · Apple HealthKit ガイドライン準拠",
    sheetTitle: "Resonance プライバシーポリシー",
    sheetUpdated: "施行・最終更新日：2026-11-25",
    sheetCloseAria: "プライバシーポリシーを閉じる",
    sheetIntroLead: "Resonance",
    sheetIntroRest:
      " は 100% オフラインで動作するヘッドフォン視聴統計アプリです。お客様の個人・ヘルスケア情報を収集、送信、販売、または第三者と共有することは一切ありません。",
    clauses: [
      {
        title: "1. 読み取るデータ",
        body: "お客様の明示的な許可を得たうえで、Apple HealthKit を通じて「ヘッドフォン音量（Headphone Audio Exposure）」の記録および付随するデバイス情報（機器名・モデル識別子など）を読み取り専用で参照します。Apple ヘルスケアへの書き込み・変更・削除は行いません。",
      },
      {
        title: "2. デバイス内での処理と保存",
        body: "再生時間、24時間分布、推移グラフ、等価音量、機器別シェアはすべてお使いの iPhone / iPad 内で計算されます。ローカルサンドボックスには集計キャッシュと表示設定のみを保存し、アカウントやクラウド同期は存在しません。",
      },
      {
        title: "3. Apple HealthKit に関する約束",
        body: "HealthKit から取得したデータを広告、マーケティング、データマイニング、または第三者分析に利用することは決してありません。",
      },
      {
        title: "4. 権限管理と削除",
        body: "「設定 → ヘルスケア → データアクセスとデバイス → Resonance」からいつでも読み取り権限を取り消せます。アプリを削除すると、すべてのローカルキャッシュが消去されます。",
      },
    ],
    contactPrefix:
      "5. 非医療免責とお問い合わせ：本アプリの表示内容は個人のリスニング傾向の参考情報であり、医療診断や聴覚アドバイスではありません。ご質問は以下までご連絡ください：",
  },
  support: {
    title: "サポート & FAQ。",
    subtitle: "Apple ヘルスケア権限、算出方式、機器判別についてのご案内。",
    quickStepsTitle: "記録が表示されない場合の 3 ステップ確認",
    quickSteps: [
      {
        step: "01",
        title: "ヘルスケアの履歴を確認",
        desc: "Apple「ヘルスケア」→ ブラウズ → 聴覚 →「ヘッドフォン音量」にデータがあるか確認してください。",
      },
      {
        step: "02",
        title: "読み取り権限を確認",
        desc: "「設定 → ヘルスケア → データアクセスとデバイス → Resonance」で読み取りがオンか確認してください。",
      },
      {
        step: "03",
        title: "iPad の iCloud 同期",
        desc: "iPad でご利用の場合は「設定 → Apple Account → iCloud」で「ヘルスケア」をオンにしてください。",
      },
    ],
    faqs: [
      {
        id: "no-data",
        q: "アプリを開いても記録が表示されないのはなぜですか？",
        a: "記録が空であっても権限拒否とは限りません。1) Apple「ヘルスケア」→ 聴覚 →「ヘッドフォン音量」に履歴があるか、2) 設定で Resonance の読み取り権限がオンか、3) iPad の場合は iCloud ヘルスケア同期が有効かをご確認ください。",
      },
      {
        id: "network",
        q: "完全オフラインなのに通信許可の確認が表示されることがありますか？",
        a: "Resonance には通信コードが一切含まれていません。地域によっては iOS の仕様で初回起動時にモバイルデータ通信の許可ダイアログが出ますが、拒否しても全機能が問題なく動作します。",
      },
      {
        id: "methodology",
        q: "再生時間と等価音量はどのように計算されていますか？",
        a: "装着時間ではなく、Apple ヘルスケアに記録された実際の音声再生時間を集計します。重複区間は自動で排除され、180秒以内の間隔は1回のセッションとして統合。平均音量は単純平均ではなく、時間加重エネルギー式 10 × log₁₀(Σ(t × 10^(dB/10)) / Σt) で算出しています。",
      },
      {
        id: "devices",
        q: "「不明なヘッドフォン」と表示されたり、同名機種が統合されるのはなぜですか？",
        a: "機器の分類は Apple ヘルスケアに記録されたメタデータに基づきます。識別子を持たないアクセサリは iPhone や Apple Watch に誤計上せず「不明なヘッドフォン」として分類します。同一名称・同一モデルの複数台はメタデータが一致するため統合される場合があります。",
      },
    ],
    contactTitle: "ご質問や未収録モデルのリクエスト",
    contactSubtitle: "開発者までメールでお気軽にご連絡ください（通常48時間以内に返信します）。",
    emailBtn: "メールを送る",
    copied: "コピーしました",
    footnote1:
      "1. 本アプリは Apple ヘルスケアに記録された音声再生サンプルを集計します（単なる装着時間ではありません）。等価音量および 80 dB(A) 以上の割合は個人参考情報であり、医療診断ではありません。",
    footnote2:
      "2. ページ内の数値（861時間および機器構成）は合成デモデータです。「全期間」は Apple ヘルスケアに現在保持・許可されている最古のサンプルから集計されます。iOS 18 以降が必要です。",
    copyright: "© 2026 Resonance",
    footerHome: "概要",
    footerPrivacy: "プライバシーポリシー",
    footerSupport: "サポート",
    footerContact: "お問い合わせ",
  },
  formatMinutes: (mins) => {
    const h = Math.floor(mins / 60);
    const m = mins % 60;
    if (h === 0) return `${m}分`;
    if (m === 0) return `${h}時間`;
    return `${h}時間 ${m}分`;
  },
  formatGearHours: (_zhStr, enStr) => enStr,
};
