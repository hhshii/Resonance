import type { SiteStrings } from "./types";

export const pt: SiteStrings = {
  pageTitle: "Resonance — Veja o ritmo da sua escuta.",
  privacyPageTitle: "Privacidade — Resonance",
  supportPageTitle: "Suporte e FAQ — Resonance",
  brand: "Resonance",
  nav: {
    overview: "Visão geral",
    privacy: "Privacidade",
    support: "Suporte",
    appStore: "Baixar",
    languageLabel: "Mudar idioma",
  },
  hero: {
    productName: "Resonance",
    headlineLine1: "Veja o ritmo",
    headlineLine2: "da sua escuta.",
    subtitle:
      "Lê os registros de áudio do Apple Saúde direto no seu dispositivo — anos de reprodução, ritmo de 24 horas, níveis sonoros equivalentes e o arquivo de cada fone.",
    primaryCta: "Baixar",
    secondaryCta: "Arquitetura de privacidade",
    screenAlt: "Prévia interativa do Resonance",
    mock: {
      ranges: ["Tudo", "30 d", "7 d"],
      totalLabel: "Reprodução total",
      totalValues: ["861 h 04 m", "48 h 20 m", "11 h 45 m"],
      daysLabel: "Dias ativos",
      daysValues: ["562 / 759 d", "27 / 30 d", "7 / 7 d"],
      avgDbLabel: "Nível médio",
      safeHint: "95 % abaixo de 80 dB",
      streakLabel: "Sequência",
      streakValues: ["8 dias", "6 dias", "7 dias"],
      topGearLabel: "Principal",
      heatmapTitle: "Mapa anual de escuta",
      heatmapLegendLow: "Pouco",
      heatmapLegendHigh: "Muito",
      avgLineLabel: "Média 7 dias",
      minPerDaySuffix: " min/dia",
    },
  },
  scrubLines: [
    "Sem registro manual. Sem começar do zero.",
    "O Apple Saúde já guarda anos do seu histórico de reprodução com fones.",
    "O Resonance lê localmente e remove intervalos sobrepostos,",
    "calcula níveis sonoros ponderados por energia acústica",
    "e guarda a trajetória de cada fone que acompanha você.",
  ],
  highlights: {
    title: "Principais destaques.",
    hint: "Deslize para o lado ou interaja diretamente em cada cartão",
    prevAria: "Destaque anterior",
    nextAria: "Próximo destaque",
    slideAria: (n) => `Ir para destaque ${n}`,
    slide1Title1: "Anos de escuta.",
    slide1Title2: "Claros de relance.",
    slide1Body:
      "Dos últimos 7 dias a todo o histórico mantido no Apple Saúde, amostras sobrepostas são removidas automaticamente para manter totais e médias nítidos.",
    slide1Stat1Suffix: " h",
    slide1Stat1Label: "Total demonstrativo em 759 dias",
    slide1Stat2Label: "Tempo abaixo de 80 dB(A)",
    slide2Title1: "Mostrador 24 horas.",
    slide2Title2: "Seus horários favoritos.",
    slide2Body:
      "As 24 horas do dia reunidas em um só mostrador acústico. Toque ou deslize por qualquer marca para ver trajetos, foco e sessões noturnas.",
    slide2Presets: [
      { h: 8, label: "Manhã 08:00" },
      { h: 15, label: "Tarde 15:00" },
      { h: 21, label: "Noite 21:00" },
    ],
    noData: "Sem dados",
    ofDay: (pct) => `${pct} % do dia`,
    slide3Title1: "Cada fone de ouvido.",
    slide3Title2: "Fiel ao formato real.",
    slide3Body:
      "Reconhece mais de 270 modelos com mais de 80 ilustrações transparentes — diferenciando over-ear, in-ear, semi-in-ear e aberto.",
    shareShort: (pct, db) => `${pct} % · ${db} dB`,
    gearFooter: (hours, days) => `${hours} · ${days} dias`,
    slide4Title1: "Pôsteres sonoros.",
    slide4Title2: "Seu ano em um quadro.",
    slide4Body:
      "Combine 5 layouts com 5 paletas refinadas. Tudo é renderizado localmente e compartilhado apenas quando você abre a folha do iOS.",
    currentTheme: (name) => `Tema: ${name}`,
    themeNames: ["Obsidiana", "Porcelana", "Safira", "Pôr do sol", "Titânio"],
    posterTotal: "861 h 04 m",
    posterTagline: "Ouvinte matinal · Pico 08:00",
  },
  hardwareStory: {
    title: "Cada fone deixa a sua própria assinatura.",
    subtitle:
      "A detecção offline por formato calcula separadamente nível equivalente, horário de pico e período de uso.",
    catalogBadge: "Catálogo offline · 270+ modelos · 80+ imagens transparentes",
    chapters: [
      {
        gearIdx: 0,
        title: "Over-ear para foco prolongado.",
        body: "Do trabalho diário a álbuns inteiros, acompanhe o total reproduzido e as faixas de volume mais confortáveis.",
        metricLabel: "Reprodução · Nível equivalente",
        metricValue: "572 h · 74 dB(A)",
      },
      {
        gearIdx: 1,
        title: "Intra-auriculares na rotina de trajeto.",
        body: "Pausas de até 180 segundos se unem em uma mesma sessão para refletir o ritmo real do dia a dia.",
        metricLabel: "Participação · Pico",
        metricValue: "21,4 % · 18:00–19:00",
      },
      {
        gearIdx: 3,
        title: "Clipes abertos no formato correto.",
        body: "Separa com rigor modelos abertos, semi-in-ear e intra-auriculares vedados, sem visuais trocados.",
        metricLabel: "Abaixo de 80 dB · Nível equivalente",
        metricValue: "99 % · 71 dB(A)",
      },
    ],
  },
  privacy: {
    title1: "Seus dados de saúde",
    title2: "nunca saem do seu dispositivo.",
    subtitle:
      "O Resonance opera 100% offline: sem contas, sem servidores próprios e sem SDKs de rastreamento ou anúncios.",
    cards: [
      {
        val: "Somente leitura",
        title: "Apple HealthKit",
        desc: "Solicita apenas leitura dos níveis de áudio dos fones — nunca escreve nem altera o Saúde.",
      },
      {
        val: "0 Bytes",
        title: "Envio à nuvem",
        desc: "Todos os totais, níveis equivalentes e gráficos são processados localmente.",
      },
      {
        val: "0 SDKs",
        title: "Sem rastreadores",
        desc: "Construído de forma nativa com SwiftUI, Swift Charts e HealthKit.",
      },
      {
        val: "Sob controle",
        title: "Revogue quando quiser",
        desc: "Desative a permissão a qualquer momento em Ajustes; apagar o app limpa o cache local.",
      },
    ],
    readFull: "Ler política de privacidade",
    openStandalone: "Abrir página de privacidade",
    updatedNote: "Atualizado em: 2026-11-25 · Em conformidade com o Apple HealthKit",
    sheetTitle: "Política de Privacidade — Resonance",
    sheetUpdated: "Vigência e atualização: 2026-11-25",
    sheetCloseAria: "Fechar política de privacidade",
    sheetIntroLead: "Resonance",
    sheetIntroRest:
      " é um app 100% offline de estatísticas de áudio em fones. Nunca coletamos, enviamos, vendemos ou compartilhamos seus dados pessoais ou de saúde.",
    clauses: [
      {
        title: "1. Dados acessados",
        body: "Com sua autorização explícita, o Resonance lê apenas os registros de “Níveis de Áudio dos Fones” do Apple HealthKit e seus metadados de dispositivo. Nunca grava, edita ou exclui dados.",
      },
      {
        title: "2. Processamento local",
        body: "Todos os cálculos de duração, distribuição em 24 horas, tendências e divisão por fone ocorrem localmente no iPhone ou iPad. Apenas caches de resumo e preferências ficam no sandbox local.",
      },
      {
        title: "3. Compromisso Apple HealthKit",
        body: "Jamais usamos dados do HealthKit para anúncios, marketing, mineração de dados ou análises de terceiros.",
      },
      {
        title: "4. Controle e exclusão",
        body: "Revogue o acesso em Ajustes → Saúde → Acesso a Dados e Dispositivos → Resonance. Desinstalar o app apaga todos os caches locais.",
      },
    ],
    contactPrefix:
      "5. Aviso não médico e contato: Duração, níveis equivalentes e parcelas ≥80 dB(A) são apenas referência pessoal e não constituem aconselhamento médico. Contato:",
  },
  support: {
    title: "Suporte e dúvidas.",
    subtitle: "Orientações sobre permissões do Apple Saúde, metodologia e detecção de fones.",
    quickStepsTitle: "Nenhum registro apareceu? 3 passos rápidos",
    quickSteps: [
      {
        step: "01",
        title: "Verifique o Apple Saúde",
        desc: "Abra Saúde → Explorar → Audição → Níveis de Áudio dos Fones para confirmar registros existentes.",
      },
      {
        step: "02",
        title: "Confirme a leitura",
        desc: "Em Ajustes → Saúde → Acesso a Dados e Dispositivos → Resonance, ative a permissão de leitura.",
      },
      {
        step: "03",
        title: "Saúde no iCloud no iPad",
        desc: "No iPad, verifique se Saúde está ativado em Ajustes → Conta Apple → iCloud.",
      },
    ],
    faqs: [
      {
        id: "no-data",
        q: "Por que não aparecem registros ao abrir o app?",
        a: "Tela vazia não significa necessariamente permissão negada. Verifique se há amostras em Apple Saúde → Níveis de Áudio dos Fones, se a permissão de leitura está ligada e, no iPad, se a sincronização do Saúde via iCloud está ativa.",
      },
      {
        id: "network",
        q: "Por que o iOS pode pedir acesso a dados sem fio?",
        a: "O Resonance não possui código de rede e funciona 100% offline. Mesmo recusando o aviso do sistema, todos os recursos operam normalmente.",
      },
      {
        id: "methodology",
        q: "Como são calculados a duração e o nível sonoro médio?",
        a: "Contabilizamos a reprodução de áudio registrada no Apple Saúde (não uso silencioso). Sobreposições são removidas, intervalos até 180 s formam uma única sessão e a média usa energia ponderada: 10 × log₁₀(Σ(t × 10^(dB/10)) / Σt).",
      },
      {
        id: "devices",
        q: "Por que aparece “Fones desconhecidos” ou modelos iguais se combinam?",
        a: "O agrupamento usa apenas metadados gravados no Apple Saúde. Sem identificador do acessório, exibimos “Fones desconhecidos” sem atribuir ao iPhone ou Apple Watch.",
      },
    ],
    contactTitle: "Dúvidas ou um modelo de fone para adicionar?",
    contactSubtitle: "Envie um e-mail ao desenvolvedor — resposta usual em até 48 horas.",
    emailBtn: "Enviar e-mail",
    copied: "Copiado",
    footnote1:
      "1. O Resonance analisa amostras de reprodução gravadas no Apple Saúde (não tempo passivo de uso). Níveis equivalentes e ≥80 dB(A) não são diagnóstico médico.",
    footnote2:
      "2. Os valores exibidos (861 h e divisões) são dados demonstrativos sintéticos. “Todo o histórico” inicia na amostra válida mais antiga disponível no Apple Saúde. Requer iOS 18 ou superior.",
    copyright: "© 2026 Resonance",
    footerHome: "Visão geral",
    footerPrivacy: "Privacidade",
    footerSupport: "Suporte",
    footerContact: "Contato",
  },
  formatMinutes: (mins) => {
    const h = Math.floor(mins / 60);
    const m = mins % 60;
    if (h === 0) return `${m} min`;
    if (m === 0) return `${h} h`;
    return `${h} h ${m} m`;
  },
  formatGearHours: (_zhStr, enStr) => enStr,
};
