import type { SiteStrings } from "./types";

export const fr: SiteStrings = {
  pageTitle: "Resonance — Voyez le rythme de votre écoute.",
  privacyPageTitle: "Confidentialité — Resonance",
  supportPageTitle: "Assistance & FAQ — Resonance",
  brand: "Resonance",
  nav: {
    menuLabel: "Navigation du site",
    overview: "Aperçu",
    privacy: "Confidentialité",
    support: "Assistance",
    appStore: "Télécharger",
    languageLabel: "Changer de langue",
  },
  hero: {
    productName: "Resonance",
    headlineLine1: "Voyez le rythme",
    headlineLine2: "de votre écoute.",
    subtitle:
      "Lit directement vos données audio Apple Santé sur votre appareil — temps d’écoute sur plusieurs années, rythme sur 24 heures, niveau équivalent et archives de chaque casque.",
    primaryCta: "Télécharger",
    secondaryCta: "Architecture de confidentialité",
    compatibility: "Nécessite iOS 18 ou iPadOS 18, ou une version ultérieure",
    screenAlt: "Aperçu interactif de Resonance",
    mock: {
      demoLabel: "Données fictives",
      rangeLabel: "Période",
      ranges: ["Tout", "30 j", "7 j"],
      totalLabel: "Lecture totale",
      daysLabel: "Jours d’écoute",
      daysRatio: (recorded, span) => `${recorded} / ${span} j`,
      averageLabel: "Par jour d’écoute",
      weekdays: "Lun–dim",
      topGearLabel: "Casque le plus utilisé",
    },
  },
  scrubLines: [
    "Aucune saisie manuelle. Rien à recommencer.",
    "Apple Santé conserve déjà des années de votre historique d’écoute.",
    "Resonance lit localement et déduplique chaque intervalle superposé,",
    "calcule un niveau sonore pondéré par l’énergie acoustique",
    "et offre à chacun de vos casques sa propre mémoire.",
  ],
  highlights: {
    title: "Les points forts.",
    hint: "Faites glisser ou interagissez directement dans chaque carte",
    features: ["Empreinte", "Horaires", "Casques", "Affiches"],
    slide1Title1: "Des années d’écoute.",
    slide1Title2: "Claires en un clin d’œil.",
    slide1Body:
      "Des 7 derniers jours à l’ensemble des données conservées dans Apple Santé, les chevauchements sont éliminés automatiquement pour des totaux et tendances impeccables.",
    slide1Stat1Suffix: " h",
    slide1Stat1Label: "Total de démonstration sur 759 jours",
    slide1Stat2Label: "Temps sous 80 dB(A)",
    heatmapTitle: "Empreinte annuelle",
    heatmapLegendLow: "Faible",
    heatmapLegendHigh: "Élevé",
    minPerDaySuffix: " min/j",
    dailyDemoTitle: "Écoute quotidienne · démo",
    chooseDay: "Choisir un jour",
    averageLabel: "Moy. sur 7 jours",
    slide2Title1: "Cadran 24 heures.",
    slide2Title2: "Vos heures privilégiées.",
    slide2Body:
      "Toute une journée d’écoute réunie sur un seul cadran. Touchez ou glissez sur chaque heure pour révéler vos trajets, moments de concentration et écoutes nocturnes.",
    slide2Presets: [
      { h: 8, label: "Matin 08:00" },
      { h: 15, label: "Après-midi 15:00" },
      { h: 21, label: "Soir 21:00" },
    ],
    noData: "Aucune donnée",
    ofDay: (pct) => `${pct} % du jour`,
    gearTitle: "Quel casque utilisez-vous le plus ?",
    gearBody: "Ces quatre modèles sont classés par part du temps d’écoute dans la démo. Choisissez-en un pour consulter son historique.",
    gearPeakLabel: "Heure la plus écoutée",
    gearLevelLabel: "Niveau sonore équivalent",
    gearSpanLabel: "Du premier au dernier relevé",
    slide4Title1: "Affiches sonores.",
    slide4Title2: "Votre année en image.",
    slide4Body:
      "Associez 5 mises en page et 5 thèmes soignés. Rendu haute définition 100 % local, partagé uniquement via la feuille de partage iOS.",
    currentTheme: (name) => `Thème : ${name}`,
    themeNames: ["Obsidienne", "Porcelaine", "Saphir", "Coucher de soleil", "Titane"],
    posterTotal: "861 h 04",
    posterTagline: "Écoute matinale · Pic 08:00",
  },
  privacy: {
    title1: "Vos données de santé",
    title2: "ne quittent jamais votre appareil.",
    subtitle:
      "Resonance fonctionne 100 % hors ligne : aucun compte, aucun serveur développeur, aucun SDK d’analyse ou de publicité.",
    cards: [
      {
        val: "Lecture seule",
        title: "Apple HealthKit",
        desc: "Accède uniquement en lecture au niveau sonore des écouteurs — sans jamais écrire ni modifier Santé.",
      },
      {
        val: "0 octet",
        title: "Envoi vers le cloud",
        desc: "Tous les totaux, niveaux équivalents et graphiques sont calculés strictement en local.",
      },
      {
        val: "0 SDK",
        title: "Aucun traceur tiers",
        desc: "Conçu nativement avec SwiftUI, Swift Charts et HealthKit, sans dépendance externe.",
      },
      {
        val: "Réversible",
        title: "Contrôle total",
        desc: "Révoquez l’accès à tout moment dans Réglages ; supprimer l’app efface les caches locaux.",
      },
    ],
    readFull: "Lire la politique de confidentialité",
    updatedNote: "Mise à jour : 2026-11-25 · Conforme aux règles Apple HealthKit",
    sheetTitle: "Politique de confidentialité — Resonance",
    sheetUpdated: "Entrée en vigueur : 2026-11-25",
    sheetIntroLead: "Resonance",
    sheetIntroRest:
      " est une application 100 % hors ligne dédiée aux statistiques d’écoute au casque. Nous ne collectons, ne transmettons, ne vendons ni ne partageons aucune donnée personnelle ou de santé.",
    clauses: [
      {
        title: "1. Données consultées",
        body: "Avec votre autorisation explicite, Resonance consulte en lecture seule les enregistrements « Niveau sonore des écouteurs » d’Apple HealthKit ainsi que leurs métadonnées matérielles. Aucune donnée n’est écrite, modifiée ni supprimée dans Santé.",
      },
      {
        title: "2. Traitement local sur l’appareil",
        body: "Tous les calculs de durée, profils sur 24 heures, tendances, niveaux sonores et parts par casque s’effectuent localement sur votre iPhone ou iPad. Seuls les résumés en cache et préférences d’affichage restent dans le bac à sable local.",
      },
      {
        title: "3. Engagement Apple HealthKit",
        body: "Les données HealthKit ne sont jamais utilisées à des fins publicitaires, marketing, d’exploration de données ou d’analyse tierce.",
      },
      {
        title: "4. Contrôle et suppression",
        body: "Révoquez l’autorisation à tout moment dans Réglages → Santé → Accès aux données et appareils → Resonance. La suppression de l’app efface immédiatement tous les caches locaux.",
      },
    ],
    contactPrefix:
      "5. Mention non médicale et contact : Les durées, niveaux équivalents et parts ≥80 dB(A) sont fournis à titre informatif uniquement et ne constituent pas un avis médical. Contact :",
  },
  support: {
    title: "Assistance & FAQ.",
    subtitle: "Réponses sur les autorisations Apple Santé, la méthodologie et la détection des casques.",
    quickStepsTitle: "Aucune donnée affichée ? 3 vérifications rapides",
    quickSteps: [
      {
        step: "01",
        title: "Vérifier Apple Santé",
        desc: "Ouvrez Santé → Parcourir → Audition → Niveau sonore des écouteurs pour confirmer la présence d’historique.",
      },
      {
        step: "02",
        title: "Activer la lecture seule",
        desc: "Allez dans Réglages → Santé → Accès aux données et appareils → Resonance et activez la lecture.",
      },
      {
        step: "03",
        title: "Synchronisation iCloud sur iPad",
        desc: "Sur iPad, vérifiez que Santé est activé dans Réglages → Compte Apple → iCloud.",
      },
    ],
    faqs: [
      {
        id: "no-data",
        q: "Pourquoi aucune donnée ne s’affiche-t-elle à l’ouverture ?",
        a: "L’absence de données ne signifie pas forcément un refus d’autorisation. Vérifiez qu’Apple Santé contient des échantillons sous « Niveau sonore des écouteurs », que l’accès en lecture est activé et, sur iPad, que la synchronisation Santé via iCloud est active.",
      },
      {
        id: "network",
        q: "Pourquoi iOS peut-il demander l’accès aux données sans fil ?",
        a: "Resonance ne contient aucun code réseau et fonctionne entièrement hors ligne. Même si vous refusez l’accès réseau, toutes les fonctionnalités restent identiques.",
      },
      {
        id: "methodology",
        q: "Comment sont calculés le temps d’écoute et le niveau moyen ?",
        a: "Seule la lecture audio effectivement enregistrée par Apple Santé est comptée (et non le port silencieux). Les chevauchements sont supprimés, les pauses jusqu’à 180 s forment une même session et la moyenne suit la formule énergétique 10 × log₁₀(Σ(t × 10^(dB/10)) / Σt).",
      },
      {
        id: "devices",
        q: "Pourquoi « Casque inconnu » apparaît-il parfois ?",
        a: "Le regroupement dépend uniquement des métadonnées inscrites dans Apple Santé. Sans identifiant matériel, Resonance affiche « Casque inconnu » au lieu d’attribuer l’écoute à votre iPhone ou Apple Watch.",
      },
    ],
    contactTitle: "Une question ou un modèle de casque à ajouter ?",
    contactSubtitle: "Écrivez au développeur par e-mail — réponse habituelle sous 48 h.",
    emailBtn: "Envoyer un e-mail",
    copyEmail: "Copier l’adresse e-mail",
    manualCopy: "Copiez manuellement l’adresse e-mail ci-dessus.",
    copied: "Copié",
    footnote1:
      "1. Resonance mesure la lecture audio enregistrée dans Apple Santé (non le simple port). Les niveaux équivalents et parts ≥80 dB(A) ne constituent pas un diagnostic médical.",
    footnote2:
      "2. Les valeurs affichées (861 h et répartition) sont des données de démonstration. « Tout l’historique » démarre au plus ancien échantillon disponible dans Apple Santé. Nécessite iOS 18 ou ultérieur.",
    copyright: "© 2026 Resonance",
    footerHome: "Aperçu",
    footerPrivacy: "Confidentialité",
    footerSupport: "Assistance",
    footerContact: "Contact",
  },
  formatMinutes: (mins) => {
    const h = Math.floor(mins / 60);
    const m = mins % 60;
    if (h === 0) return `${m} min`;
    if (m === 0) return `${h} h`;
    return `${h} h ${String(m).padStart(2, "0")}`;
  },
};
