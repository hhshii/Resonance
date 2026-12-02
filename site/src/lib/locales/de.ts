import type { SiteStrings } from "./types";

export const de: SiteStrings = {
  pageTitle: "Resonance — Sieh den Rhythmus deines Hörens.",
  privacyPageTitle: "Datenschutz — Resonance",
  supportPageTitle: "Support & FAQ — Resonance",
  brand: "Resonance",
  nav: {
    menuLabel: "Website-Navigation",
    overview: "Überblick",
    privacy: "Datenschutz",
    support: "Support",
    appStore: "Laden",
    languageLabel: "Sprache wählen",
  },
  hero: {
    productName: "Resonance",
    headlineLine1: "Sieh den Rhythmus",
    headlineLine2: "deines Hörens.",
    subtitle:
      "Liest deine vorhandenen Kopfhörer-Audiowerte direkt aus Apple Health auf deinem Gerät — für Wiedergabezeit, 24-Stunden-Rhythmus, äquivalente Lautstärke und dein Kopfhörer-Archiv.",
    primaryCta: "Laden",
    secondaryCta: "Lokale Datenschutz-Architektur",
    compatibility: "Ab iOS 18 oder iPadOS 18",
    screenAlt: "Interaktive Übersicht von Resonance",
    mock: {
      demoLabel: "Demodaten",
      rangeLabel: "Zeitraum",
      ranges: ["Alle", "30 T.", "7 T."],
      totalLabel: "Wiedergabezeit",
      daysLabel: "Tage mit Wiedergabe",
      daysRatio: (recorded, span) => `${recorded} / ${span} T.`,
      averageLabel: "Pro aktivem Tag",
      weekdays: "Mo–So",
      topGearLabel: "Meistgenutzter Kopfhörer",
    },
  },
  scrubLines: [
    "Kein manuelles Protokollieren. Kein Neustart.",
    "Apple Health bewahrt seit Jahren deine Kopfhörer-Wiedergabehistorie auf.",
    "Resonance liest direkt lokal auf deinem Gerät und bereinigt Überschneidungen,",
    "berechnet energiegewichtete Schallpegel präzise",
    "und gibt jedem deiner Kopfhörer eine eigene Geschichte.",
  ],
  highlights: {
    title: "Die Highlights.",
    hint: "Wische seitlich oder teste direkt in jeder Karte",
    features: ["Hörprofil", "Tageszeiten", "Kopfhörer", "Poster"],
    slide1Title1: "Jahre voller Klang.",
    slide1Title2: "Sofort im Blick.",
    slide1Body:
      "Von den letzten 7 Tagen bis zu allen in Apple Health gespeicherten Einträgen: Überschneidungen werden automatisch bereinigt, Trends und 7-Tage-Schnitt bleiben klar.",
    slide1Stat1Suffix: " Std.",
    slide1Stat1Label: "Demo-Datensatz über 759 Tage",
    slide1Stat2Label: "Zeit unter 80 dB(A)",
    heatmapTitle: "Jahres-Hörprofil",
    heatmapLegendLow: "Wenig",
    heatmapLegendHigh: "Viel",
    minPerDaySuffix: " Min./Tag",
    dailyDemoTitle: "Tägliche Hörzeit · Demo",
    chooseDay: "Tag auswählen",
    averageLabel: "7-Tage-Mittel",
    slide2Title1: "360°-Tagesring.",
    slide2Title2: "Deine besten Hörstunden.",
    slide2Body:
      "Alle 24 Stunden in einem akustischen Zifferblatt. Tippe oder streiche über jede Stunde, um Pendelzeiten, Fokusphasen und späte Sessions zu entdecken.",
    slide2Presets: [
      { h: 8, label: "Morgens 08:00" },
      { h: 15, label: "Nachmittags 15:00" },
      { h: 21, label: "Abends 21:00" },
    ],
    noData: "Keine Daten",
    ofDay: (pct) => `${pct} % des Tages`,
    gearTitle: "Welchen Kopfhörer nutzt du am meisten?",
    gearBody: "Die vier Modelle sind nach ihrem Anteil an der Wiedergabezeit in den Demodaten sortiert. Wähle eines, um seinen Hörverlauf zu sehen.",
    gearPeakLabel: "Meistgehörte Stunde",
    gearLevelLabel: "Äquivalenter Schallpegel",
    gearSpanLabel: "Erster bis letzter Eintrag",
    slide4Title1: "Klangposter.",
    slide4Title2: "Dein Jahr im Bild.",
    slide4Body:
      "Kombiniere 5 Layouts mit 5 abgestimmten Farbthemen. Jedes Poster entsteht lokal auf dem Gerät und wird nur über das iOS-Teilen-Menü exportiert.",
    currentTheme: (name) => `Thema: ${name}`,
    themeNames: ["Obsidian", "Porzellan", "Saphir", "Sonnenuntergang", "Titan"],
    posterTotal: "861 Std. 4 Min.",
    posterTagline: "Morgenhörer · 08:00 Peak",
  },
  privacy: {
    title1: "Deine Gesundheitsdaten",
    title2: "verlassen nie dein Gerät.",
    subtitle:
      "Resonance arbeitet zu 100 % offline: kein Konto, keine Entwickler-Server und keinerlei Analyse- oder Werbe-SDKs. Alle Berechnungen bleiben auf deinem Gerät.",
    cards: [
      {
        val: "Nur Lesen",
        title: "Apple HealthKit",
        desc: "Fordert ausschließlich Lesezugriff auf Kopfhörergeräuschpegel an — ändert oder löscht nie Daten.",
      },
      {
        val: "0 Bytes",
        title: "Cloud-Uploads",
        desc: "Summen, äquivalente Pegel und Diagramme werden ausschließlich lokal berechnet.",
      },
      {
        val: "0 SDKs",
        title: "Keine Tracker",
        desc: "Rein nativ mit SwiftUI, Swift Charts und HealthKit gebaut — null Fremdbibliotheken.",
      },
      {
        val: "Jederzeit",
        title: "Volle Kontrolle",
        desc: "Zugriff jederzeit in den Einstellungen widerrufbar; Löschen der App entfernt alle Caches.",
      },
    ],
    readFull: "Datenschutzerklärung lesen",
    updatedNote: "Stand: 2026-11-25 · Gemäß Apple HealthKit-Richtlinien",
    sheetTitle: "Resonance Datenschutzerklärung",
    sheetUpdated: "Stand & Aktualisierung: 2026-11-25",
    sheetIntroLead: "Resonance",
    sheetIntroRest:
      " ist eine 100 % lokal arbeitende App für Kopfhörer-Hörstatistiken. Wir erheben, übertragen, verkaufen oder teilen keinerlei persönliche oder gesundheitsbezogene Daten.",
    clauses: [
      {
        title: "1. Welche Daten wir lesen",
        body: "Mit deiner ausdrücklichen Zustimmung liest Resonance über Apple HealthKit ausschließlich Einträge zu „Kopfhörergeräuschpegel“ sowie zugehörige Gerätemetadaten (Name, Modellkennung). Es werden niemals Daten geschrieben, verändert oder gelöscht.",
      },
      {
        title: "2. Lokale Verarbeitung & Speicherung",
        body: "Alle Wiedergabezeiten, 24-Stunden-Profile, Trends, energiegewichteten Lautstärken und Geräteanteile werden ausschließlich lokal auf deinem iPhone oder iPad berechnet. Nur Zusammenfassungs-Caches und Anzeigeoptionen bleiben in der App-Sandbox.",
      },
      {
        title: "3. Apple HealthKit-Verpflichtung",
        body: "HealthKit-Daten werden niemals für Werbung, Marketing, Data Mining oder Analysen durch Dritte verwendet.",
      },
      {
        title: "4. Kontrolle & Löschung",
        body: "Du kannst den Zugriff jederzeit unter „Einstellungen → Health → Datenzugriff & Geräte → Resonance“ widerrufen. Beim Löschen der App werden alle lokalen Daten entfernt.",
      },
    ],
    contactPrefix:
      "5. Kein medizinisches Produkt & Kontakt: Dauer, äquivalente Pegel und Anteile ≥80 dB(A) dienen nur zur persönlichen Orientierung und ersetzen keine medizinische Beratung. Fragen an",
  },
  support: {
    title: "Support & FAQ.",
    subtitle: "Hinweise zu Apple Health-Berechtigungen, Berechnungsmethodik und Geräteerkennung.",
    quickStepsTitle: "Noch keine Daten sichtbar? 3 schnelle Checks",
    quickSteps: [
      {
        step: "01",
        title: "Apple Health-Daten prüfen",
        desc: "Öffne Apple Health → Entdecken → Hören → Kopfhörergeräuschpegel und prüfe vorhandene Einträge.",
      },
      {
        step: "02",
        title: "Lesezugriff aktivieren",
        desc: "Gehe zu Einstellungen → Health → Datenzugriff & Geräte → Resonance und aktiviere den Lesezugriff.",
      },
      {
        step: "03",
        title: "iPad iCloud-Health-Sync",
        desc: "Auf dem iPad unter Einstellungen → Apple Account → iCloud sicherstellen, dass Health aktiv ist.",
      },
    ],
    faqs: [
      {
        id: "no-data",
        q: "Warum werden beim Öffnen keine Aufzeichnungen angezeigt?",
        a: "Leere Ansichten bedeuten nicht automatisch eine abgelehnte Berechtigung. Prüfe bitte: (1) ob in Apple Health unter „Hören → Kopfhörergeräuschpegel“ Samples vorhanden sind, (2) ob Resonance Lesezugriff hat und (3) auf dem iPad iCloud-Health-Sync aktiv ist.",
      },
      {
        id: "network",
        q: "Warum fragt iOS eventuell nach drahtlosen Daten?",
        a: "Resonance enthält keinerlei Netzwerkcode und arbeitet komplett offline. Auch wenn du den Zugriff ablehnst, funktionieren alle Funktionen uneingeschränkt.",
      },
      {
        id: "methodology",
        q: "Wie werden Wiedergabezeit und äquivalenter Pegel berechnet?",
        a: "Gezählt wird ausschließlich die von Apple Health erfasste aktive Audiowiedergabe (nicht reine Tragezeit). Überlappungen werden bereinigt, Pausen bis 180 Sekunden als eine Session zusammengefasst und Pegel zeitgewichtet per 10 × log₁₀(Σ(t × 10^(dB/10)) / Σt) berechnet.",
      },
      {
        id: "devices",
        q: "Warum erscheint „Unbekannte Kopfhörer“ oder werden gleiche Modelle zusammengefasst?",
        a: "Die Zuordnung basiert ausschließlich auf den in Apple Health gespeicherten Metadaten. Fehlt eine Modellkennung, nutzt Resonance „Unbekannte Kopfhörer“ statt fälschlich dein iPhone oder deine Apple Watch anzuzeigen.",
      },
    ],
    contactTitle: "Fragen oder ein fehlendes Kopfhörermodell?",
    contactSubtitle: "Schreib dem Entwickler per E-Mail — Antwort meist innerhalb von 48 Stunden.",
    emailBtn: "E-Mail senden",
    copyEmail: "E-Mail-Adresse kopieren",
    manualCopy: "Bitte kopiere die oben stehende E-Mail-Adresse manuell.",
    copied: "Kopiert",
    footnote1:
      "1. Resonance wertet ausschließlich aktive Audiowiedergabe-Samples aus Apple Health aus (keine reine Tragezeit). Äquivalente Pegel und Anteile ≥80 dB(A) sind keine medizinische Diagnose.",
    footnote2:
      "2. Gezeigte Zahlen (861 Std. und Geräteverteilung) sind synthetische Demodaten. „Gesamter Verlauf“ beginnt beim ältesten in Apple Health lesbaren Eintrag. Erfordert iOS 18 oder neuer.",
    copyright: "© 2026 Resonance",
    footerHome: "Überblick",
    footerPrivacy: "Datenschutz",
    footerSupport: "Support",
    footerContact: "Kontakt",
  },
  formatMinutes: (mins) => {
    const h = Math.floor(mins / 60);
    const m = mins % 60;
    if (h === 0) return `${m} Min.`;
    if (m === 0) return `${h} Std.`;
    return `${h} Std. ${m} Min.`;
  },
};
