import type { SiteStrings } from "./types";

export const es: SiteStrings = {
  pageTitle: "Resonance — Descubre el ritmo de tu escucha.",
  privacyPageTitle: "Privacidad — Resonance",
  supportPageTitle: "Soporte y FAQ — Resonance",
  brand: "Resonance",
  nav: {
    overview: "Resumen",
    privacy: "Privacidad",
    support: "Soporte",
    appStore: "Descargar",
    languageLabel: "Cambiar idioma",
  },
  hero: {
    productName: "Resonance",
    headlineLine1: "Descubre el ritmo",
    headlineLine2: "de tu escucha.",
    subtitle:
      "Lee directamente los registros de audio de Apple Salud en tu dispositivo: años de reproducción, ritmo de 24 horas, niveles equivalentes y el archivo de cada auricular.",
    primaryCta: "Descargar",
    secondaryCta: "Arquitectura de privacidad",
    screenAlt: "Vista interactiva de Resonance",
    mock: {
      ranges: ["Todo", "30 d", "7 d"],
      totalLabel: "Reproducción",
      totalValues: ["861 h 04 m", "48 h 20 m", "11 h 45 m"],
      daysLabel: "Días activos",
      daysValues: ["562 / 759 d", "27 / 30 d", "7 / 7 d"],
      avgDbLabel: "Nivel medio",
      safeHint: "95 % bajo 80 dB",
      streakLabel: "Racha",
      streakValues: ["8 días", "6 días", "7 días"],
      topGearLabel: "Principal",
      heatmapTitle: "Huella anual de escucha",
      heatmapLegendLow: "Poco",
      heatmapLegendHigh: "Mucho",
      avgLineLabel: "Media 7 días",
      minPerDaySuffix: " min/día",
    },
  },
  scrubLines: [
    "Sin registro manual. Sin empezar de cero.",
    "Apple Salud ya guarda años de tu historial de reproducción con auriculares.",
    "Resonance lee directamente en tu dispositivo y depura solapamientos,",
    "calcula niveles sonoros ponderados por energía acústica",
    "y conserva la historia de cada par de auriculares.",
  ],
  highlights: {
    title: "Lo más destacado.",
    hint: "Desliza hacia los lados o interactúa dentro de cada tarjeta",
    prevAria: "Destacado anterior",
    nextAria: "Siguiente destacado",
    slideAria: (n) => `Ir al destacado ${n}`,
    slide1Title1: "Años de escucha.",
    slide1Title2: "Claros de un vistazo.",
    slide1Body:
      "Desde los últimos 7 días hasta todo el historial disponible en Apple Salud: sin duplicados entre dispositivos y con tendencias y media móvil de 7 días.",
    slide1Stat1Suffix: " h",
    slide1Stat1Label: "Total de demostración en 759 días",
    slide1Stat2Label: "Tiempo por debajo de 80 dB(A)",
    slide2Title1: "Dial de 24 horas.",
    slide2Title2: "Tus horas doradas.",
    slide2Body:
      "Todo el día en un solo dial acústico. Toca o desliza cualquier marca horaria para ver tus trayectos, bloques de enfoque y escuchas nocturnas.",
    slide2Presets: [
      { h: 8, label: "Mañana 08:00" },
      { h: 15, label: "Tarde 15:00" },
      { h: 21, label: "Noche 21:00" },
    ],
    noData: "Sin datos",
    ofDay: (pct) => `${pct} % del día`,
    slide3Title1: "Cada auricular.",
    slide3Title2: "Fiel a su formato.",
    slide3Body:
      "Reconoce más de 270 modelos con más de 80 gráficos transparentes, diferenciando diadema, in-ear, semi-in-ear y formato abierto con comparativas.",
    shareShort: (pct, db) => `${pct} % · ${db} dB`,
    gearFooter: (hours, days) => `${hours} · ${days} días`,
    slide4Title1: "Pósteres sonoros.",
    slide4Title2: "Tu año en una imagen.",
    slide4Body:
      "Combina 5 diseños con 5 paletas cuidadas. Renderizado 100 % en el dispositivo y compartido solo cuando abres la hoja de compartir de iOS.",
    currentTheme: (name) => `Tema: ${name}`,
    themeNames: ["Obsidiana", "Porcelana", "Zafiro", "Atardecer", "Titanio"],
    posterTotal: "861 h 04 m",
    posterTagline: "Oyente matutino · Pico 08:00",
  },
  hardwareStory: {
    title: "Cada auricular deja su propia huella.",
    subtitle:
      "La identificación local por formato calcula de forma independiente nivel equivalente, pico horario y días de uso.",
    catalogBadge: "Catálogo local · 270+ modelos · 80+ gráficos transparentes",
    chapters: [
      {
        gearIdx: 0,
        title: "Diadema para largas sesiones de enfoque.",
        body: "Del trabajo diario a discos completos: consulta horas acumuladas y franjas de volumen cómodas.",
        metricLabel: "Reproducción · Nivel equivalente",
        metricValue: "572 h · 74 dB(A)",
      },
      {
        gearIdx: 1,
        title: "Intraurales para el pulso diario.",
        body: "Las pausas de hasta 180 segundos se agrupan en una sola sesión para reflejar tu rutina real de desplazamientos.",
        metricLabel: "Cuota · Franja pico",
        metricValue: "21,4 % · 18:00–19:00",
      },
      {
        gearIdx: 3,
        title: "Clips abiertos con su forma real.",
        body: "Distingue con rigor entre formato abierto, semi-in-ear e in-ear sellado, sin gráficos genéricos equivocados.",
        metricLabel: "Bajo 80 dB · Nivel equivalente",
        metricValue: "99 % · 71 dB(A)",
      },
    ],
  },
  privacy: {
    title1: "Tus datos de salud",
    title2: "nunca salen de tu dispositivo.",
    subtitle:
      "Resonance funciona 100 % sin conexión: sin cuentas, sin servidores del desarrollador y sin SDKs de analítica ni publicidad.",
    cards: [
      {
        val: "Solo lectura",
        title: "Apple HealthKit",
        desc: "Solo solicita lectura de niveles de audio de auriculares; nunca escribe ni modifica Salud.",
      },
      {
        val: "0 Bytes",
        title: "Subidas a la nube",
        desc: "Todos los totales, niveles equivalentes y gráficos se calculan en local.",
      },
      {
        val: "0 SDKs",
        title: "Sin rastreadores",
        desc: "Desarrollada de forma nativa con SwiftUI, Swift Charts y HealthKit.",
      },
      {
        val: "Reversible",
        title: "Control absoluto",
        desc: "Revoca el permiso en cualquier momento desde Ajustes; borrar la app elimina la caché local.",
      },
    ],
    readFull: "Leer política de privacidad",
    openStandalone: "Abrir página de privacidad",
    updatedNote: "Actualizado: 2026-11-25 · Cumple con las directrices de Apple HealthKit",
    sheetTitle: "Política de privacidad de Resonance",
    sheetUpdated: "Vigente y actualizada: 2026-11-25",
    sheetCloseAria: "Cerrar política de privacidad",
    sheetIntroLead: "Resonance",
    sheetIntroRest:
      " es una aplicación 100 % sin conexión para estadísticas de escucha con auriculares. Nunca recopilamos, enviamos, vendemos ni compartimos tus datos personales o de salud.",
    clauses: [
      {
        title: "1. Datos a los que accedemos",
        body: "Con tu autorización explícita, Resonance lee únicamente los registros de «Niveles de audio de auriculares» de Apple HealthKit y sus metadatos de dispositivo. Nunca escribe, modifica ni borra registros.",
      },
      {
        title: "2. Procesamiento local",
        body: "Todos los cálculos de duración, perfiles de 24 horas, tendencias y porcentajes por auricular se realizan en tu iPhone o iPad. Solo las cachés de resumen y preferencias permanecen en el entorno local.",
      },
      {
        title: "3. Compromiso Apple HealthKit",
        body: "Jamás utilizamos datos de HealthKit para publicidad, marketing, minería de datos ni análisis de terceros.",
      },
      {
        title: "4. Control y eliminación",
        body: "Puedes revocar el acceso en Ajustes → Salud → Acceso a datos y dispositivos → Resonance. Al desinstalar la app se borran todos los datos locales.",
      },
    ],
    contactPrefix:
      "5. Aviso no médico y contacto: La duración, los niveles equivalentes y el tiempo ≥80 dB(A) son solo referencia personal y no constituyen diagnóstico médico. Contacto:",
  },
  support: {
    title: "Soporte y preguntas.",
    subtitle: "Guía sobre permisos de Apple Salud, metodología de cálculo y detección de auriculares.",
    quickStepsTitle: "¿No ves registros? 3 comprobaciones rápidas",
    quickSteps: [
      {
        step: "01",
        title: "Comprueba Apple Salud",
        desc: "Abre Salud → Explorar → Audición → Niveles de audio de auriculares para verificar muestras previas.",
      },
      {
        step: "02",
        title: "Activa el acceso de lectura",
        desc: "Ve a Ajustes → Salud → Acceso a datos y dispositivos → Resonance y activa el permiso de lectura.",
      },
      {
        step: "03",
        title: "Salud en iCloud en iPad",
        desc: "En iPad, asegúrate de tener Salud activado en Ajustes → Cuenta de Apple → iCloud.",
      },
    ],
    faqs: [
      {
        id: "no-data",
        q: "¿Por qué no aparecen registros al abrir la app?",
        a: "Ver la pantalla vacía no implica necesariamente un permiso denegado. Comprueba si existen muestras en Apple Salud bajo «Niveles de audio de auriculares», si el permiso de lectura está activo y, en iPad, si iCloud Salud está encendido.",
      },
      {
        id: "network",
        q: "¿Por qué iOS puede mostrar un aviso de datos inalámbricos?",
        a: "Resonance no incluye código de red y opera 100 % sin conexión. Aunque rechaces ese aviso del sistema, todas las funciones siguen funcionando igual.",
      },
      {
        id: "methodology",
        q: "¿Cómo se calculan la duración y el nivel sonoro medio?",
        a: "Se mide la reproducción de audio registrada en Apple Salud (no el tiempo de uso sin sonido). Los solapamientos se depuran, pausas de hasta 180 s se unen en una sesión y el promedio usa energía ponderada: 10 × log₁₀(Σ(t × 10^(dB/10)) / Σt).",
      },
      {
        id: "devices",
        q: "¿Por qué aparece «Auriculares desconocidos» o se agrupan modelos iguales?",
        a: "La agrupación depende de los metadatos guardados en Apple Salud. Si un accesorio no aporta identificador, se muestra como «Auriculares desconocidos» sin atribuirlo al iPhone o Apple Watch.",
      },
    ],
    contactTitle: "¿Dudas o un modelo de auricular por añadir?",
    contactSubtitle: "Escribe al desarrollador por correo; respuesta habitual en 48 horas.",
    emailBtn: "Enviar correo",
    copied: "Copiado",
    footnote1:
      "1. Resonance analiza muestras de reproducción registradas en Apple Salud (no tiempo de uso pasivo). Los niveles equivalentes y ≥80 dB(A) no constituyen consejo médico.",
    footnote2:
      "2. Los datos mostrados (861 h y cuotas) son de demostración sintética. «Todo el historial» parte de la muestra válida más antigua disponible en Apple Salud. Requiere iOS 18 o posterior.",
    copyright: "© 2026 Resonance",
    footerHome: "Resumen",
    footerPrivacy: "Privacidad",
    footerSupport: "Soporte",
    footerContact: "Contacto",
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
