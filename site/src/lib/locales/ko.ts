import type { SiteStrings } from "./types";

export const ko: SiteStrings = {
  pageTitle: "Resonance — 듣는 습관을 선명한 기록으로.",
  privacyPageTitle: "개인정보 처리방침 — Resonance",
  supportPageTitle: "지원 및 자주 묻는 질문 — Resonance",
  brand: "Resonance",
  nav: {
    overview: "개요",
    privacy: "개인정보",
    support: "지원",
    appStore: "다운로드",
    languageLabel: "언어 변경",
  },
  hero: {
    productName: "Resonance",
    headlineLine1: "듣는 습관을,",
    headlineLine2: "선명한 기록으로.",
    subtitle:
      "Apple 건강에 이미 쌓인 헤드폰 오디오 기록을 기기에서 직접 읽어, 다년간의 재생 시간·24시간 리듬·등가 음량·기기별 아카이브를 오프라인으로 정리합니다.",
    primaryCta: "다운로드",
    secondaryCta: "로컬 개인정보 구조 보기",
    screenAlt: "Resonance 개요 인터랙티브 미리보기",
    mock: {
      ranges: ["전체", "30일", "7일"],
      totalLabel: "누적 재생",
      totalValues: ["861시간 4분", "48시간 20분", "11시간 45분"],
      daysLabel: "청취 일수",
      daysValues: ["562 / 759일", "27 / 30일", "7 / 7일"],
      avgDbLabel: "등가 음량",
      safeHint: "80 dB 미만 95%",
      streakLabel: "연속 청취",
      streakValues: ["8일", "6일", "7일"],
      topGearLabel: "주 사용 기기",
      heatmapTitle: "연간 청취 발자취",
      heatmapLegendLow: "낮음",
      heatmapLegendHigh: "높음",
      avgLineLabel: "7일 평균",
      minPerDaySuffix: "분/일",
    },
  },
  scrubLines: [
    "수동 기록도, 처음부터 다시 시작할 필요도 없습니다.",
    "Apple 건강은 이미 수년간의 헤드폰 재생 이력을 차곡차곡 보관해 왔습니다.",
    "Resonance는 기기 내에서 직접 읽고 겹치는 구간을 자동으로 정리하며,",
    "음향 에너지 가중 방식으로 정확한 등가 음량을 계산해,",
    "함께해 온 모든 헤드폰에 온전한 기록을 남깁니다.",
  ],
  highlights: {
    title: "핵심 하이라이트.",
    hint: "좌우로 스와이프하거나 카드 안에서 직접 조작해 보세요",
    prevAria: "이전 하이라이트",
    nextAria: "다음 하이라이트",
    slideAria: (n) => `${n}번째 하이라이트로 이동`,
    slide1Title1: "수년간의 청취 발자취,",
    slide1Title2: "한눈에 선명하게.",
    slide1Body:
      "최근 7일부터 Apple 건강에 보관된 전체 기록까지 겹치는 오디오 구간을 자동 중복 제거해 누적 시간, 추이, 7일 이동평균을 또렷하게 보여줍니다.",
    slide1Stat1Suffix: "시간",
    slide1Stat1Label: "759일 데모 샘플 합계",
    slide1Stat2Label: "80 dB(A) 미만 비율",
    slide2Title1: "360° 24시간 다이얼.",
    slide2Title2: "나만의 골든아워 발견.",
    slide2Body:
      "하루 24시간의 재생 흐름을 하나의 사운드 다이얼에 담았습니다. 눈금을 탭하거나 훑어보며 출근길, 집중 시간, 심야 감상의 리듬을 확인하세요.",
    slide2Presets: [
      { h: 8, label: "오전 08:00" },
      { h: 15, label: "오후 15:00" },
      { h: 21, label: "저녁 21:00" },
    ],
    noData: "기록 없음",
    ofDay: (pct) => `하루의 ${pct}%`,
    slide3Title1: "모든 헤드폰마다,",
    slide3Title2: "고유한 아카이브.",
    slide3Body:
      "270개 이상의 헤드폰 모델 인식과 80종 이상의 투명 하드웨어 아트워크를 내장해 오버이어·인이어·세미인이어·오픈이어 형태에 맞춰 정확히 정리합니다.",
    shareShort: (pct, db) => `비중 ${pct}% · ${db} dB`,
    gearFooter: (hours, days) => `${hours} · ${days}일간`,
    slide4Title1: "사운드 포스터.",
    slide4Title2: "한 해의 소리를 한 장에.",
    slide4Body:
      "5가지 레이아웃과 5가지 테마 컬러를 자유롭게 조합하세요. 모든 포스터는 기기에서 로컬 렌더링되며 공유를 탭할 때만 시스템 시트로 전달됩니다.",
    currentTheme: (name) => `테마: ${name}`,
    themeNames: ["옵시디언", "포슬린", "사파이어", "선셋", "티타늄"],
    posterTotal: "861시간 4분",
    posterTagline: "아침 리스너 · 08:00 피크",
  },
  hardwareStory: {
    title: "어떤 헤드폰을 쓰든, 그 리듬을 기억합니다.",
    subtitle: "오프라인 모델 인식으로 기기별 등가 음량, 주로 듣는 시간대, 함께한 기간을 독립 집계합니다.",
    catalogBadge: "오프라인 카탈로그 · 270+ 모델 인식 · 80+ 투명 아트워크",
    chapters: [
      {
        gearIdx: 0,
        title: "오버이어로 채우는 깊은 몰입",
        body: "작업 시간부터 앨범 정주행까지, 메인 헤드폰의 누적 재생 시간과 편안한 음압 구간을 한눈에 살필 수 있습니다.",
        metricLabel: "누적 재생 · 등가 음량",
        metricValue: "572시간 · 74 dB(A)",
      },
      {
        gearIdx: 1,
        title: "매일의 출퇴근을 잇는 인이어",
        body: "180초 이하의 짧은 공백은 하나의 세션으로 자연스럽게 묶어 출퇴근길 청취 호흡을 정확하게 보여줍니다.",
        metricLabel: "기기 비중 · 피크 시간대",
        metricValue: "21.4% · 18:00–19:00",
      },
      {
        gearIdx: 3,
        title: "오픈이어 클립도 실제 형태 그대로",
        body: "오픈이어 클립, 세미인이어, 커널형을 엄격히 구분해 어떤 형태의 이어폰도 어울리는 비주얼로 기록합니다.",
        metricLabel: "80 dB 미만 · 등가 음량",
        metricValue: "99% · 71 dB(A)",
      },
    ],
  },
  privacy: {
    title1: "당신의 건강 데이터는",
    title2: "기기를 벗어나지 않습니다.",
    subtitle:
      "Resonance는 100% 로컬 오프라인 구조로 설계되었습니다. 계정 생성 없음, 개발자 서버 없음, 서드파티 분석·광고 SDK 없음.",
    cards: [
      {
        val: "읽기 전용",
        title: "Apple HealthKit",
        desc: "헤드폰 오디오 레벨 읽기 권한만 요청하며 건강 데이터를 쓰거나 수정·삭제하지 않습니다.",
      },
      {
        val: "0 Bytes",
        title: "클라우드 업로드",
        desc: "모든 시간 집계, 등가 음량, 차트와 포스터는 기기 내에서만 계산됩니다.",
      },
      {
        val: "0개",
        title: "서드파티 추적 SDK",
        desc: "순수 네이티브 SwiftUI·Swift Charts·HealthKit 기반, 외부 의존성 제로.",
      },
      {
        val: "언제든 해제",
        title: "완전한 사용자 제어",
        desc: "설정에서 언제든 권한을 철회할 수 있으며, 앱 삭제 시 로컬 캐시도 즉시 제거됩니다.",
      },
    ],
    readFull: "개인정보 처리방침 전문 보기",
    openStandalone: "독립 개인정보 페이지 열기",
    updatedNote: "최종 업데이트: 2026-11-25 · Apple HealthKit 지침 준수",
    sheetTitle: "Resonance 개인정보 처리방침",
    sheetUpdated: "시행 및 최종 업데이트: 2026-11-25",
    sheetCloseAria: "개인정보 처리방침 닫기",
    sheetIntroLead: "Resonance",
    sheetIntroRest:
      "는 100% 오프라인으로 동작하는 헤드폰 청취 통계 앱입니다. 사용자의 개인 또는 건강 정보를 수집, 전송, 판매하거나 제3자와 공유하지 않습니다.",
    clauses: [
      {
        title: "1. 접근하는 데이터",
        body: "명시적 동의를 거쳐 Apple HealthKit의 '헤드폰 오디오 레벨(Headphone Audio Exposure)' 기록과 연결된 기기 메타데이터(이름·모델 식별자)만 읽기 전용으로 조회합니다. Apple 건강에 데이터를 쓰거나 변경·삭제하지 않습니다.",
      },
      {
        title: "2. 기기 내 처리 및 저장",
        body: "모든 재생 시간, 24시간 분포, 추이, 등가 음량, 기기 비중은 iPhone / iPad 내부에서만 계산됩니다. 기기 샌드박스에는 요약 캐시와 UI 설정만 저장되며 계정이나 클라우드 동기화는 없습니다.",
      },
      {
        title: "3. Apple HealthKit 보호 약속",
        body: "HealthKit 데이터를 광고, 마케팅, 데이터 마이닝 또는 제3자 분석에 절대 사용하지 않습니다.",
      },
      {
        title: "4. 제어 및 삭제",
        body: "'설정 → 건강 → 데이터 접근 및 기기 → Resonance'에서 언제든 권한을 끌 수 있으며 앱 삭제 시 로컬 데이터가 함께 지워집니다.",
      },
    ],
    contactPrefix:
      "5. 비의료 고지 및 문의: 재생 시간, 등가 음량 및 ≥80 dB(A) 비율은 개인 청취 습관 참고용이며 의학적 진단이나 청력 조언이 아닙니다. 문의:",
  },
  support: {
    title: "지원 및 자주 묻는 질문.",
    subtitle: "Apple 건강 권한, 통계 산출 방식 및 헤드폰 모델 인식 안내.",
    quickStepsTitle: "기록이 보이지 않을 때 3단계 확인",
    quickSteps: [
      {
        step: "01",
        title: "Apple 건강 샘플 확인",
        desc: "Apple '건강' → 둘러보기 → 청력 → '헤드폰 오디오 레벨'에 기록이 있는지 확인하세요.",
      },
      {
        step: "02",
        title: "읽기 권한 켜기",
        desc: "'설정 → 건강 → 데이터 접근 및 기기 → Resonance'에서 읽기 권한이 허용되어 있는지 확인하세요.",
      },
      {
        step: "03",
        title: "iPad iCloud 건강 동기화",
        desc: "iPad 사용 시 '설정 → Apple 계정 → iCloud'에서 '건강' 동기화를 켜 주세요.",
      },
    ],
    faqs: [
      {
        id: "no-data",
        q: "앱을 열었는데 기록이 표시되지 않는 이유는 무엇인가요?",
        a: "샘플이 비어 있다고 반드시 권한이 거부된 것은 아닙니다. Apple 건강의 '헤드폰 오디오 레벨'에 실제 기록이 있는지, 설정에서 Resonance 읽기 권한이 켜져 있는지, iPad라면 iCloud 건강 동기화가 활성화되어 있는지 확인해 주세요.",
      },
      {
        id: "network",
        q: "오프라인 앱인데 네트워크 권한 팝업이 뜰 수 있나요?",
        a: "Resonance에는 네트워크 요청 코드가 전혀 없습니다. 일부 지역에서는 iOS 정책상 첫 실행 시 무선 데이터 안내가 표시될 수 있으나 거부해도 모든 기능이 동일하게 동작합니다.",
      },
      {
        id: "methodology",
        q: "재생 시간과 등가 음량은 어떻게 계산하나요?",
        a: "단순 착용 시간이 아닌 Apple 건강에 기록된 실제 오디오 재생 시간을 집계합니다. 겹치는 구간은 중복 제거하며 180초 이내 간격은 하나의 세션으로 합칩니다. 평균 음량은 시간 가중 음향 에너지 공식 10 × log₁₀(Σ(t × 10^(dB/10)) / Σt)을 따릅니다.",
      },
      {
        id: "devices",
        q: "'알 수 없는 헤드폰'이 표시되거나 같은 이름의 기기가 합쳐지는 이유는 무엇인가요?",
        a: "기기 분류는 Apple 건강에 저장된 메타데이터에만 의존합니다. 모델 식별자가 없는 기기는 iPhone이나 Apple Watch로 오인하지 않고 '알 수 없는 헤드폰'으로 분류하며, 이름과 모델이 같은 두 기기는 메타데이터가 동일해 합산될 수 있습니다.",
      },
    ],
    contactTitle: "문의 사항이나 추가할 헤드폰 모델이 있나요?",
    contactSubtitle: "개발자에게 이메일로 보내 주시면 보통 48시간 내에 답변드립니다.",
    emailBtn: "이메일 보내기",
    copied: "복사됨",
    footnote1:
      "1. Resonance는 Apple 건강에 기록된 실제 오디오 재생 샘플을 집계합니다(단순 착용 시간 제외). 등가 음량 및 ≥80 dB(A) 비중은 개인 참고용이며 의학적 조언이 아닙니다.",
    footnote2:
      "2. 화면의 861시간과 기기 구성은 합성 데모 데이터입니다. '전체 기간'은 Apple 건강에 현재 보관·허용된 가장 오래된 유효 샘플부터 계산됩니다. iOS 18 이상이 필요합니다.",
    copyright: "© 2026 Resonance",
    footerHome: "개요",
    footerPrivacy: "개인정보 처리방침",
    footerSupport: "지원",
    footerContact: "문의",
  },
  formatMinutes: (mins) => {
    const h = Math.floor(mins / 60);
    const m = mins % 60;
    if (h === 0) return `${m}분`;
    if (m === 0) return `${h}시간`;
    return `${h}시간 ${m}분`;
  },
  formatGearHours: (_zhStr, enStr) => enStr,
};
