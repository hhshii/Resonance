import type { LocaleCode } from "@/lib/i18n";

export interface PersonaArchetypeCopy {
  id: "dawn" | "velvet" | "dusk" | "stage";
  name: string;
  summary: string;
  window: string;
  leq: string;
  color: string;
  glow: string;
  axes: [number, number, number, number, number, number];
}

export interface GlassUiCopy {
  heroLead: string;
  slidePrompt: string;
  slideSuccess: string;
  toggleTheme: string;
  replaySlide: string;
  metrics: [
    { value: string; label: string },
    { value: string; label: string },
    { value: string; label: string },
  ];
  galleryHint: string;
  personaTabLabel: string;
  personaTitle1: string;
  personaTitle2: string;
  personaBody: string;
  personaAxes: [string, string, string, string, string, string];
  personaPeakLabel: string;
  personas: [PersonaArchetypeCopy, PersonaArchetypeCopy, PersonaArchetypeCopy, PersonaArchetypeCopy];
}

const PERSONA_SHAPES = {
  dawn: { color: "#F59E0B", glow: "rgba(245,158,11,0.28)", window: "07:00–10:00", leq: "69 dB(A)", axes: [0.92, 0.88, 0.24, 0.78, 0.64, 0.86] as [number, number, number, number, number, number] },
  velvet: { color: "#14B8A6", glow: "rgba(20,184,166,0.28)", window: "14:00–18:00", leq: "66 dB(A)", axes: [0.84, 0.96, 0.42, 0.82, 0.72, 0.78] as [number, number, number, number, number, number] },
  dusk: { color: "#6366F1", glow: "rgba(99,102,241,0.32)", window: "21:00–01:00", leq: "73 dB(A)", axes: [0.76, 0.72, 0.95, 0.68, 0.88, 0.74] as [number, number, number, number, number, number] },
  stage: { color: "#F97316", glow: "rgba(249,115,22,0.3)", window: "18:00–22:00", leq: "79 dB(A)", axes: [0.68, 0.48, 0.78, 0.56, 0.94, 0.91] as [number, number, number, number, number, number] },
};

export const GLASS_COPY: Record<LocaleCode, GlassUiCopy> = {
  "zh-Hans": {
    heroLead: "直读 Apple 健康，100% 本地呈现。",
    slidePrompt: "滑动开启声学体验",
    slideSuccess: "已开启",
    toggleTheme: "切换明暗外观",
    replaySlide: "重新滑动体验",
    metrics: [
      { value: "281", label: "款耳机档案" },
      { value: "16", label: "种听觉画像" },
      { value: "5", label: "款桌面小组件" },
    ],
    galleryHint: "切换五大声学仪器，或直接操作舞台内的交互控件",
    personaTabLabel: "画像",
    personaTitle1: "十六种听觉画像，",
    personaTitle2: "六维读懂你的声学性格。",
    personaBody: "依据你的昼夜节律、等效声压、单次耐力与耳机专一度，在本地自动计算 6 维声学特征，凝练出只属于你的听觉原型。",
    personaAxes: ["节律稳定", "声压克制", "深夜沉浸", "设备专一", "单次耐力", "日频活跃"],
    personaPeakLabel: "活跃窗口",
    personas: [
      { id: "dawn", name: "晨光听者", summary: "习惯在清晨通勤与开启一天时戴上耳机，节律规律、声压温和。", ...PERSONA_SHAPES.dawn },
      { id: "velvet", name: "绒音守护者", summary: "几乎全程停留在 WHO 安全声压内，偏爱细腻克制的长时陪伴。", ...PERSONA_SHAPES.velvet },
      { id: "dusk", name: "暮色诗人", summary: "夜深之后才真正进入声场，长段专注聆听是你的放松仪式。", ...PERSONA_SHAPES.dusk },
      { id: "stage", name: "现场燃点", summary: "偏爱饱满动感的高能声压与多副耳机轮换，随时进入演出状态。", ...PERSONA_SHAPES.stage },
    ],
  },
  "zh-Hant": {
    heroLead: "直讀 Apple 健康，100% 本地呈現。",
    slidePrompt: "滑動開啟聲學體驗",
    slideSuccess: "已開啟",
    toggleTheme: "切換明暗外觀",
    replaySlide: "重新滑動體驗",
    metrics: [
      { value: "281", label: "款耳機檔案" },
      { value: "16", label: "種聽覺畫像" },
      { value: "5", label: "款桌面小工具" },
    ],
    galleryHint: "切換五大聲學儀器，或直接操作舞台內的互動控制項",
    personaTabLabel: "畫像",
    personaTitle1: "十六種聽覺畫像，",
    personaTitle2: "六維讀懂你的聲學性格。",
    personaBody: "依據晝夜節律、等效聲壓、單次耐力與耳機專一度，在裝置本地計算 6 維聲學特徵，凝練出屬於你的聽覺原型。",
    personaAxes: ["節律穩定", "聲壓克制", "深夜沉浸", "裝置專一", "單次耐力", "日頻活躍"],
    personaPeakLabel: "活躍時段",
    personas: [
      { id: "dawn", name: "晨光聽者", summary: "習慣在清晨開啟一天時戴上耳機，節律規律、聲壓溫和。", ...PERSONA_SHAPES.dawn },
      { id: "velvet", name: "絨音守護者", summary: "幾乎全程停留在 WHO 安全聲壓內，偏愛細膩克制的長時陪伴。", ...PERSONA_SHAPES.velvet },
      { id: "dusk", name: "暮色詩人", summary: "夜深之後才真正進入聲場，長段專注聆聽是你的放鬆儀式。", ...PERSONA_SHAPES.dusk },
      { id: "stage", name: "現場燃點", summary: "偏愛飽滿動感的高能聲壓與多副耳機輪換，隨時進入演出狀態。", ...PERSONA_SHAPES.stage },
    ],
  },
  en: {
    heroLead: "Apple Health audio, all on-device.",
    slidePrompt: "Slide to explore",
    slideSuccess: "Unlocked",
    toggleTheme: "Toggle theme",
    replaySlide: "Slide again",
    metrics: [
      { value: "281", label: "Headphone profiles" },
      { value: "16", label: "Listening personas" },
      { value: "5", label: "Home Screen widgets" },
    ],
    galleryHint: "Switch instruments or interact directly inside each stage",
    personaTabLabel: "Signature",
    personaTitle1: "Sixteen personas.",
    personaTitle2: "Your six-axis acoustic signature.",
    personaBody: "Computed locally from your circadian rhythm, equivalent decibels, session endurance, and hardware loyalty — revealing how you truly listen.",
    personaAxes: ["Rhythm", "Restraint", "Nocturne", "Loyalty", "Endurance", "Cadence"],
    personaPeakLabel: "Peak window",
    personas: [
      { id: "dawn", name: "Dawn Listener", summary: "Consistent morning rituals with calm, measured acoustic levels.", ...PERSONA_SHAPES.dawn },
      { id: "velvet", name: "Velvet Guardian", summary: "Stays comfortably within WHO safe exposure with refined, gentle volume.", ...PERSONA_SHAPES.velvet },
      { id: "dusk", name: "Dusk Poet", summary: "Deep, uninterrupted late-evening sessions where sound slows the room.", ...PERSONA_SHAPES.dusk },
      { id: "stage", name: "Stage Igniter", summary: "Dynamic, high-energy listening across a rotating collection of headphones.", ...PERSONA_SHAPES.stage },
    ],
  },
  ja: {
    heroLead: "Apple ヘルスケアを、完全にローカルで。",
    slidePrompt: "スライドして体験する",
    slideSuccess: "開始しました",
    toggleTheme: "テーマを切り替え",
    replaySlide: "もう一度スライド",
    metrics: [
      { value: "281", label: "ヘッドホン図鑑" },
      { value: "16", label: "リスニング像" },
      { value: "5", label: "ウィジェット" },
    ],
    galleryHint: "タブで機能を切り替え、各ステージ内を直接操作できます",
    personaTabLabel: "タイプ",
    personaTitle1: "16のリスニング像、",
    personaTitle2: "6つの軸で聴き方を知る。",
    personaBody: "時間帯リズム、等価騒音レベル、連続再生時間、機器の傾向を端末内で解析し、あなたの音響タイプを描き出します。",
    personaAxes: ["リズム", "音量節度", "深夜没入", "機器愛着", "持続力", "再生頻度"],
    personaPeakLabel: "ピーク時間帯",
    personas: [
      { id: "dawn", name: "夜明けのリスナー", summary: "朝のルーティンに寄り添う、規則的で穏やかなリスニング傾向。", ...PERSONA_SHAPES.dawn },
      { id: "velvet", name: "ベルベット守護者", summary: "WHO基準の安全な音圧を保ち、耳に優しい長時間の音楽体験を好みます。", ...PERSONA_SHAPES.velvet },
      { id: "dusk", name: "黄昏の詩人", summary: "夜の静けさの中で深く集中して聴き込む没入スタイル。", ...PERSONA_SHAPES.dusk },
      { id: "stage", name: "ステージ点火者", summary: "迫力ある音量と複数ヘッドホンの使い分けを楽しむエネルギッシュな傾向。", ...PERSONA_SHAPES.stage },
    ],
  },
  ko: {
    heroLead: "Apple 건강 기록을 온디바이스로 분석.",
    slidePrompt: "밀어서 탐색하기",
    slideSuccess: "열림",
    toggleTheme: "테마 전환",
    replaySlide: "다시 밀기",
    metrics: [
      { value: "281", label: "헤드폰 아카이브" },
      { value: "16", label: "청취 페르소나" },
      { value: "5", label: "네이티브 위젯" },
    ],
    galleryHint: "탭을 전환하거나 각 스테이지 내부를 직접 조작해 보세요",
    personaTabLabel: "프로필",
    personaTitle1: "16가지 청취 페르소나,",
    personaTitle2: "6개 축으로 읽는 사운드 습관.",
    personaBody: "일주 리듬, 등가 음압, 집중 지속력과 헤드폰 선호도를 기기 내에서 분석해 나만의 청취 성향을 시각화합니다.",
    personaAxes: ["리듬", "음압 절제", "심야 몰입", "기기 충성", "지속력", "빈도"],
    personaPeakLabel: "활성 시간대",
    personas: [
      { id: "dawn", name: "새벽 리스너", summary: "규칙적인 아침 루틴과 편안한 볼륨으로 하루를 여는 스타일.", ...PERSONA_SHAPES.dawn },
      { id: "velvet", name: "벨벳 가디언", summary: "WHO 권장 안전 음압을 지키며 섬세하고 부드러운 청취를 선호합니다.", ...PERSONA_SHAPES.velvet },
      { id: "dusk", name: "황혼의 시인", summary: "밤이 깊어질수록 긴 세션으로 음악에 몰입하는 감상가.", ...PERSONA_SHAPES.dusk },
      { id: "stage", name: "스테이지 이그나이터", summary: "풍부한 에너지와 다양한 헤드폰으로 생동감 넘치는 사운드를 즐깁니다.", ...PERSONA_SHAPES.stage },
    ],
  },
  de: {
    heroLead: "Apple Health Audio, 100 % lokal.",
    slidePrompt: "Zum Entdecken schieben",
    slideSuccess: "Geöffnet",
    toggleTheme: "Erscheinungsbild wechseln",
    replaySlide: "Erneut schieben",
    metrics: [
      { value: "281", label: "Kopfhörer-Profile" },
      { value: "16", label: "Hör-Personas" },
      { value: "5", label: "Native Widgets" },
    ],
    galleryHint: "Ansicht wechseln oder direkt in der Bühne interagieren",
    personaTabLabel: "Signatur",
    personaTitle1: "Sechzehn Hör-Personas,",
    personaTitle2: "sechs akustische Dimensionen.",
    personaBody: "Lokal berechnet aus Tagesrhythmus, äquivalentem Schallpegel, Ausdauer und Gerätefokus — für dein persönliches Hörprofil.",
    personaAxes: ["Rhythmus", "Pegelruhe", "Nachtfokus", "Gerätetreue", "Ausdauer", "Frequenz"],
    personaPeakLabel: "Kernzeit",
    personas: [
      { id: "dawn", name: "Morgenhörer", summary: "Verlässliche Morgenroutinen bei angenehm ruhiger Lautstärke.", ...PERSONA_SHAPES.dawn },
      { id: "velvet", name: "Samtwächter", summary: "Nahezu durchgehend im sicheren WHO-Pegelbereich mit feiner Zurückhaltung.", ...PERSONA_SHAPES.velvet },
      { id: "dusk", name: "Abendpoet", summary: "Lange, ungestörte Abend- und Nachtsessions voller Fokus.", ...PERSONA_SHAPES.dusk },
      { id: "stage", name: "Bühnenfunke", summary: "Kraftvoller Pegel und wechselnde Kopfhörer für maximale Präsenz.", ...PERSONA_SHAPES.stage },
    ],
  },
  fr: {
    heroLead: "Vos écoutes Apple Santé, en local.",
    slidePrompt: "Glisser pour explorer",
    slideSuccess: "Ouvert",
    toggleTheme: "Changer le thème",
    replaySlide: "Glisser à nouveau",
    metrics: [
      { value: "281", label: "Casques reconnus" },
      { value: "16", label: "Profils d’écoute" },
      { value: "5", label: "Widgets natifs" },
    ],
    galleryHint: "Changez d’instrument ou interagissez directement dans la scène",
    personaTabLabel: "Signature",
    personaTitle1: "Seize profils d’écoute,",
    personaTitle2: "six dimensions acoustiques.",
    personaBody: "Calculé localement selon votre rythme circadien, le niveau sonore équivalent, l’endurance et votre fidélité matérielle.",
    personaAxes: ["Rythme", "Maîtrise", "Nocturne", "Fidélité", "Endurance", "Cadence"],
    personaPeakLabel: "Pic d’écoute",
    personas: [
      { id: "dawn", name: "Écouteur d’Aube", summary: "Des rituels matinaux réguliers à un volume doux et équilibré.", ...PERSONA_SHAPES.dawn },
      { id: "velvet", name: "Gardien Velours", summary: "Toujours dans la zone sûre de l’OMS, privilégiant la clarté en douceur.", ...PERSONA_SHAPES.velvet },
      { id: "dusk", name: "Poète du Crépuscule", summary: "De longues sessions nocturnes immersives quand tout s’apaise.", ...PERSONA_SHAPES.dusk },
      { id: "stage", name: "Étincelle de Scène", summary: "Écoute énergique et riche en alternant plusieurs casques.", ...PERSONA_SHAPES.stage },
    ],
  },
  es: {
    heroLead: "Tu historial de Apple Salud, en local.",
    slidePrompt: "Desliza para explorar",
    slideSuccess: "Abierto",
    toggleTheme: "Cambiar tema",
    replaySlide: "Deslizar de nuevo",
    metrics: [
      { value: "281", label: "Perfiles de auriculares" },
      { value: "16", label: "Perfiles de escucha" },
      { value: "5", label: "Widgets nativos" },
    ],
    galleryHint: "Cambia de instrumento o interactúa directamente en cada vista",
    personaTabLabel: "Perfil",
    personaTitle1: "Dieciséis perfiles,",
    personaTitle2: "tu firma acústica en seis ejes.",
    personaBody: "Calculado en local a partir de tu ritmo diario, nivel sonoro equivalente, duración y afinidad por tus auriculares.",
    personaAxes: ["Ritmo", "Cuidado", "Nocturno", "Fidelidad", "Resistencia", "Cadencia"],
    personaPeakLabel: "Franja pico",
    personas: [
      { id: "dawn", name: "Oyente del Alba", summary: "Rutinas matutinas constantes con niveles sonoros serenos.", ...PERSONA_SHAPES.dawn },
      { id: "velvet", name: "Guardián Terciopelo", summary: "Siempre dentro del rango seguro de la OMS con volumen equilibrado.", ...PERSONA_SHAPES.velvet },
      { id: "dusk", name: "Poeta del Ocaso", summary: "Sesiones largas y envolventes cuando cae la noche.", ...PERSONA_SHAPES.dusk },
      { id: "stage", name: "Chispa de Escenario", summary: "Energía alta y variedad de auriculares para una escucha intensa.", ...PERSONA_SHAPES.stage },
    ],
  },
  pt: {
    heroLead: "Seus dados do Apple Saúde, no aparelho.",
    slidePrompt: "Deslize para explorar",
    slideSuccess: "Aberto",
    toggleTheme: "Alternar tema",
    replaySlide: "Deslizar novamente",
    metrics: [
      { value: "281", label: "Perfis de fones" },
      { value: "16", label: "Perfis de escuta" },
      { value: "5", label: "Widgets nativos" },
    ],
    galleryHint: "Alterne os instrumentos ou interaja diretamente em cada cena",
    personaTabLabel: "Perfil",
    personaTitle1: "Dezesseis perfis,",
    personaTitle2: "sua assinatura acústica em seis eixos.",
    personaBody: "Calculado localmente a partir do seu ritmo diário, nível sonoro equivalente, duração e fidelidade aos seus fones.",
    personaAxes: ["Ritmo", "Cuidado", "Noturno", "Fidelidade", "Fôlego", "Cadência"],
    personaPeakLabel: "Janela ativa",
    personas: [
      { id: "dawn", name: "Ouvinte da Aurora", summary: "Rotinas matinais regulares com volume calmo e equilibrado.", ...PERSONA_SHAPES.dawn },
      { id: "velvet", name: "Guardião Veludo", summary: "Mantém-se na faixa segura da OMS com escuta suave e precisa.", ...PERSONA_SHAPES.velvet },
      { id: "dusk", name: "Poeta do Crepúsculo", summary: "Sessões longas e imersivas à noite, no seu próprio ritmo.", ...PERSONA_SHAPES.dusk },
      { id: "stage", name: "Faísca de Palco", summary: "Volume vibrante e alternância entre fones para máxima presença.", ...PERSONA_SHAPES.stage },
    ],
  },
  ru: {
    heroLead: "Аналитика Apple Здоровья локально.",
    slidePrompt: "Сдвиньте для обзора",
    slideSuccess: "Открыто",
    toggleTheme: "Сменить тему",
    replaySlide: "Повторить",
    metrics: [
      { value: "281", label: "модель наушников" },
      { value: "16", label: "акустических образов" },
      { value: "5", label: "нативных виджетов" },
    ],
    galleryHint: "Переключайте инструменты или взаимодействуйте прямо на сцене",
    personaTabLabel: "Образ",
    personaTitle1: "Шестнадцать образов,",
    personaTitle2: "шесть осей вашего слуха.",
    personaBody: "Локальный расчёт по суточному ритму, эквивалентной громкости, длительности сессий и верности вашим наушникам.",
    personaAxes: ["Ритм", "Бережность", "Ночной", "Верность", "Выдержка", "Частота"],
    personaPeakLabel: "Пик активности",
    personas: [
      { id: "dawn", name: "Утренний слушатель", summary: "Стабильный утренний ритм и комфортный спокойный уровень звука.", ...PERSONA_SHAPES.dawn },
      { id: "velvet", name: "Бархатный хранитель", summary: "Почти всегда в безопасной зоне ВОЗ — мягкое и бережное звучание.", ...PERSONA_SHAPES.velvet },
      { id: "dusk", name: "Сумеречный поэт", summary: "Глубокие вечерние и ночные сессии для полного погружения.", ...PERSONA_SHAPES.dusk },
      { id: "stage", name: "Искра сцены", summary: "Насыщенная громкость и смена нескольких пар наушников.", ...PERSONA_SHAPES.stage },
    ],
  },
};
