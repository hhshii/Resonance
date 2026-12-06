#!/usr/bin/env python3
"""Generate framed, localized App Store promo screenshots (iPhone 6.9" & iPad 13" RGB PNG) for Resonance."""

from __future__ import annotations

import argparse
import concurrent.futures
import html
import json
import math
import pathlib
import subprocess
import sys
import tempfile
from dataclasses import dataclass

ROOT = pathlib.Path(__file__).resolve().parent.parent
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
PREVIEW_DIR = ROOT / ".build"
SCALE = 2


@dataclass(frozen=True)
class SlideSpec:
    slug: str
    theme: str  # "sapphire_hero" | "light_wave" | "light_dial" | "light_grid" | "light_halo" | "obsidian_finale"
    raw_key: str


@dataclass(frozen=True)
class DeviceProfile:
    name: str
    label: str
    desc: str
    default_locales: tuple[str, ...]
    default_raw: pathlib.Path | None
    default_out: pathlib.Path
    sheet_prefix: str
    tmp_prefix: str
    view_w: int
    view_h: int
    sheet_w: int
    sheet_h: int
    card_w: int
    card_h: int
    card_r: int
    card_shadow: str
    header_pad: str
    eyebrow_gap: str
    eyebrow_pad: str
    eyebrow_size: str
    sub_mt: str
    stage_mb: str
    stage_align: str
    glow_inset: str
    glow_r: str
    dark_shadow: str
    dark_glow: str
    light_shadow: str
    light_glow: str
    typo: dict[str, tuple[str, str, str, str, str]]


PROFILES: dict[str, DeviceProfile] = {
    "iphone": DeviceProfile(
        name="iphone",
        label="App Store promo",
        desc="Generate Resonance App Store promo screenshots.",
        default_locales=("zh-Hans", "en"),
        default_raw=None,
        default_out=ROOT / "AppStoreAssets" / "Screenshots",
        sheet_prefix="appstore_promo_sheet_",
        tmp_prefix="resonance_appstore_",
        view_w=660, view_h=1434,
        sheet_w=1960, sheet_h=740, card_w=300, card_h=652, card_r=22,
        card_shadow="0 18px 40px rgba(0,0,0,0.45)",
        header_pad="64px 44px 0 44px", eyebrow_gap="8px", eyebrow_pad="6px 14px", eyebrow_size="13px", sub_mt="13px",
        stage_mb="38px", stage_align="center", glow_inset="28px", glow_r="68px",
        dark_shadow="0 36px 90px rgba(0, 6, 26, 0.62), 0 12px 30px rgba(0, 10, 38, 0.42), inset 0 1px 1px rgba(255, 255, 255, 0.36)",
        dark_glow="0 0 85px rgba(59, 130, 246, 0.26)",
        light_shadow="0 34px 78px rgba(15, 39, 92, 0.16), 0 10px 26px rgba(15, 39, 92, 0.10), 0 2px 6px rgba(15, 39, 92, 0.06), inset 0 1px 1.2px rgba(255, 255, 255, 0.92)",
        light_glow="0 18px 60px rgba(29, 99, 255, 0.08)",
        typo={
            "zh": ("51px", "1.17", "-0.022em", "20px", "540px"),
            "ja": ("42px", "1.20", "-0.025em", "18.5px", "540px"),
            "ko": ("44px", "1.18", "-0.025em", "19px", "535px"),
            "eu": ("43px", "1.10", "-0.028em", "18.5px", "525px"),
            "en": ("48px", "1.08", "-0.032em", "19.5px", "515px"),
        },
    ),
    "ipad": DeviceProfile(
        name="ipad",
        label='iPad 13" promo',
        desc="Generate Resonance 13-inch iPad App Store promo screenshots.",
        default_locales=("zh-Hans",),
        default_raw=ROOT / ".build" / "iPadRaw",
        default_out=ROOT / "AppStoreAssets" / "Screenshots_iPad",
        sheet_prefix="appstore_ipad_sheet_",
        tmp_prefix="resonance_ipad_shots_",
        view_w=1024, view_h=1366,
        sheet_w=2100, sheet_h=560, card_w=326, card_h=435, card_r=18,
        card_shadow="0 16px 36px rgba(0,0,0,0.45)",
        header_pad="58px 68px 0 68px", eyebrow_gap="9px", eyebrow_pad="7px 16px", eyebrow_size="14.5px", sub_mt="14px",
        stage_mb="-178px", stage_align="flex-start", glow_inset="24px", glow_r="44px",
        dark_shadow="0 36px 96px rgba(0, 6, 26, 0.62), 0 12px 32px rgba(0, 10, 38, 0.42), inset 0 1px 1px rgba(255, 255, 255, 0.36)",
        dark_glow="0 0 96px rgba(59, 130, 246, 0.26)",
        light_shadow="0 34px 86px rgba(15, 39, 92, 0.16), 0 10px 28px rgba(15, 39, 92, 0.10), 0 2px 6px rgba(15, 39, 92, 0.06), inset 0 1px 1.2px rgba(255, 255, 255, 0.92)",
        light_glow="0 18px 66px rgba(29, 99, 255, 0.08)",
        typo={
            "zh": ("58px", "1.16", "-0.022em", "23px", "760px"),
            "ja": ("49px", "1.18", "-0.024em", "21.5px", "780px"),
            "ko": ("52px", "1.16", "-0.024em", "22px", "760px"),
            "eu": ("50px", "1.10", "-0.028em", "21.5px", "780px"),
            "en": ("56px", "1.08", "-0.030em", "22.5px", "760px"),
        },
    ),
}

SLIDES: tuple[SlideSpec, ...] = (
    SlideSpec("01_overview", "sapphire_hero", "overview"),
    SlideSpec("02_today", "light_wave", "today"),
    SlideSpec("03_clock", "light_dial", "clock"),
    SlideSpec("04_calendar", "light_grid", "calendar"),
    SlideSpec("05_gear", "light_halo", "gear"),
    SlideSpec("06_poster", "obsidian_finale", "poster"),
)

# Localized copy per locale/slide: (eyebrow, title_with_br, subtitle).
COPY: dict[str, dict[str, tuple[str, str, str]]] = {
    "zh-Hans": {
        "overview": ("耳机回声 · RESONANCE", "看看你用耳机<br>听了多久", "直连 Apple 健康已有记录，自动整理时长、习惯与音量"),
        "today": ("今日聆听", "今天的每一段聆听<br>一目了然", "24 小时波形与当日耳机分布，随时回顾今天听了多久"),
        "clock": ("24 小时节律", "摸清你的<br>24 小时聆听节律", "360° 时段圆盘与早中晚占比，一眼看出最常听歌的时刻"),
        "calendar": ("年度热力足迹", "把每一天的收听<br>铺成年度热力图", "回顾近一年出勤足迹，点按任意一天细看当日记录"),
        "gear": ("耳机档案", "每一副耳机<br>都有专属档案", "自动归类多副耳机，清晰对比时长占比与使用偏好"),
        "poster": ("声纹海报", "一键生成你的<br>专属声纹海报", "多种版式与配色随心切换，全程本机渲染、零上传"),
    },
    "en": {
        "overview": ("RESONANCE", "See How Long<br>You’ve Listened", "Reads your existing Apple Health history — duration, habits & volume."),
        "today": ("TODAY", "Every Session Today,<br>At a Glance", "Follow your 24-hour listening wave and each headphone you used."),
        "clock": ("24-HOUR RHYTHM", "Discover Your<br>24-Hour Rhythm", "Explore peak listening hours and daily patterns on a 360° dial."),
        "calendar": ("LISTENING CALENDAR", "A Year of Listening,<br>Mapped by Day", "Trace your streaks on a heatmap and tap any day for full details."),
        "gear": ("YOUR HEADPHONES", "Every Headphone,<br>Clearly Profiled", "Compare total hours, share, and daily habits across all your gear."),
        "poster": ("ACOUSTIC POSTERS", "Turn Your Stats<br>Into Shareable Art", "Five studio layouts & finishes — rendered 100% on-device."),
    },
    "zh-Hant": {
        "overview": ("耳機回聲 · RESONANCE", "看看你用耳機<br>聽了多久", "直連 Apple 健康既有紀錄，自動整理時長、習慣與音量"),
        "today": ("今日聆聽", "今天的每一段聆聽<br>一目了然", "24 小時波形與當日耳機分佈，隨時回顧今天聽了多久"),
        "clock": ("24 小時節律", "摸清你的<br>24 小時聆聽節律", "360° 時段圓盤與早中晚佔比，一眼看出最常聽歌的時刻"),
        "calendar": ("年度熱力足跡", "把每一天的收聽<br>鋪成年度熱力圖", "回顧近一年出勤足跡，點按任意一天細看當日紀錄"),
        "gear": ("耳機檔案", "每一副耳機<br>都有專屬檔案", "自動歸類多副耳機，清晰對比時長佔比與使用偏好"),
        "poster": ("聲紋海報", "一鍵生成你的<br>專屬聲紋海報", "多種版式與配色隨心切換，全程本機算圖、零上傳"),
    },
    "ja": {
        "overview": ("RESONANCE", "イヤホンで聴いた時間<br>ひと目でわかる", "Apple ヘルスケアの既存データから、再生時間・習慣・音量を自動集計"),
        "today": ("今日のリスニング", "今日のすべての再生を<br>すっきり振り返る", "24時間ウェーブと使ったイヤホンを一覧で確認"),
        "clock": ("24時間リズム", "あなたの聴く時間帯を<br>360°ダイヤルで可視化", "朝・昼・夜の割合とピーク時間帯がひと目でわかる"),
        "calendar": ("年間ヒートマップ", "毎日のリスニングを<br>1年の記録マップに", "1年間の推移を俯瞰し、日付をタップして詳細を確認"),
        "gear": ("イヤホン別データ", "すべてのイヤホンに<br>専用プロフィールを", "複数デバイスの使用時間・シェア・傾向を自動比較"),
        "poster": ("サウンドポスター", "聴いた記録を<br>美しい1枚のポスターに", "5つのスタイルとカラーを用意。すべて端末内で完結"),
    },
    "ko": {
        "overview": ("RESONANCE", "이어폰으로 들은 시간<br>한눈에 확인하세요", "Apple 건강의 기존 기록을 읽어 청취 시간·습관·음량을 자동 정리"),
        "today": ("오늘의 청취", "오늘 들은 모든 순간을<br>한눈에 깔끔하게", "24시간 파형과 오늘 사용한 이어폰 비중을 바로 확인"),
        "clock": ("24시간 리듬", "나만의 24시간<br>청취 리듬을 발견하세요", "360° 다이얼과 시간대별 비중으로 가장 자주 듣는 시간 파악"),
        "calendar": ("연간 히트맵", "매일의 청취 기록을<br>연간 히트맵으로", "지난 1년의 흐름을 한눈에 보고 날짜별 상세 기록까지 확인"),
        "gear": ("이어폰 아카이브", "이어폰마다<br>나만의 청취 프로필", "여러 기기의 총 청취 시간, 비중, 사용 패턴을 자동 비교"),
        "poster": ("사운드 포스터", "나만의 청취 기록을<br>공유용 포스터로", "5가지 레이아웃과 테마 지원 — 모든 렌더링은 기기 내에서 완료"),
    },
    "fr-FR": {
        "overview": ("RESONANCE", "Combien de temps<br>avez-vous écouté ?", "Lit vos données Santé Apple — durée, habitudes et volume."),
        "today": ("AUJOURD’HUI", "Chaque écoute du jour,<br>en un coup d’œil", "Suivez votre courbe sur 24 h et chaque casque utilisé."),
        "clock": ("RYTHME 24 H", "Découvrez votre<br>rythme d’écoute", "Explorez vos heures de pic sur un cadran 360° interactif."),
        "calendar": ("CALENDRIER ANNUEL", "Une année d’écoute,<br>jour après jour", "Parcourez votre carte thermique et touchez un jour pour le détail."),
        "gear": ("VOS CASQUES", "Chaque casque a<br>son propre profil", "Comparez la durée totale, la part d’usage et les habitudes."),
        "poster": ("AFFICHES SONORES", "Transformez vos stats<br>en affiche à partager", "Cinq mises en page studio — rendu 100 % sur l’appareil."),
    },
    "de-DE": {
        "overview": ("RESONANCE", "Wie lange hast du<br>schon gehört?", "Liest deine Apple Health-Daten — Dauer, Muster & Lautstärke."),
        "today": ("HEUTE", "Dein Hörtag,<br>auf einen Blick", "Verfolge deine 24-Stunden-Kurve und jeden genutzten Kopfhörer."),
        "clock": ("24-STUNDEN-RHYTHMUS", "Entdecke deinen<br>24-Stunden-Rhythmus", "Erkenne deine Spitzenzeiten klar auf dem 360°-Zifferblatt."),
        "calendar": ("JAHRESKALENDER", "Ein Jahr voller Hören,<br>Tag für Tag", "Sieh deine Heatmap im Überblick und tippe auf jeden Tag."),
        "gear": ("DEINE KOPFHÖRER", "Jeder Kopfhörer,<br>klar im Profil", "Vergleiche Gesamtzeit, Anteil und Gewohnheiten aller Geräte."),
        "poster": ("KLANGPOSTER", "Deine Hörstatistik<br>als Poster zum Teilen", "Fünf Studio-Designs — 100 % lokal auf deinem iPhone gerendert."),
    },
    "es-ES": {
        "overview": ("RESONANCE", "Descubre cuánto<br>has escuchado", "Lee tu historial de Salud de Apple: tiempo, hábitos y volumen."),
        "today": ("HOY", "Cada sesión de hoy,<br>de un vistazo", "Sigue tu onda de 24 horas y cada auricular que usaste."),
        "clock": ("RITMO DE 24 H", "Conoce tu ritmo<br>de escucha diaria", "Explora tus horas pico en un dial interactivo de 360°."),
        "calendar": ("MAPA ANUAL", "Un año de escucha,<br>día tras día", "Recorre tu mapa de calor anual y toca cualquier día."),
        "gear": ("TUS AURICULARES", "Cada auricular,<br>con su propio perfil", "Compara horas totales, porcentaje y hábitos entre tus equipos."),
        "poster": ("PÓSTERES SONOROS", "Convierte tus datos<br>en un póster único", "Cinco diseños de estudio — renderizado 100 % en el dispositivo."),
    },
    "pt-BR": {
        "overview": ("RESONANCE", "Veja quanto tempo<br>você já ouviu", "Lê seu histórico do Saúde da Apple — tempo, hábitos e volume."),
        "today": ("HOJE", "Cada sessão de hoje,<br>num piscar de olhos", "Acompanhe sua curva de 24 h e cada fone usado no dia."),
        "clock": ("RITMO DE 24 H", "Descubra seu ritmo<br>ao longo do dia", "Veja seus horários de pico em um mostrador interativo de 360°."),
        "calendar": ("CALENDÁRIO ANUAL", "Um ano ouvindo,<br>mapeado dia a dia", "Acompanhe seu mapa de calor e toque em qualquer dia."),
        "gear": ("SEUS FONES", "Cada fone com<br>seu próprio perfil", "Compare horas totais, participação e rotina de cada dispositivo."),
        "poster": ("PÔSTERES SONOROS", "Transforme seus dados<br>em arte para compartilhar", "Cinco estilos de estúdio — renderizado 100% no dispositivo."),
    },
    "ru": {
        "overview": ("RESONANCE", "Узнайте, сколько<br>вы слушали", "Читает историю из Apple Здоровья: время, привычки и громкость."),
        "today": ("СЕГОДНЯ", "Каждая сессия дня<br>как на ладони", "24-часовая волна прослушивания и все наушники за день."),
        "clock": ("24-ЧАСОВОЙ РИТМ", "Откройте свой<br>ритм прослушивания", "Пиковые часы и доли суток на наглядном 360° циферблате."),
        "calendar": ("ГОДОВАЯ КАРТА", "Год прослушивания<br>день за днём", "Тепловая карта активности и подробная статистика за любой день."),
        "gear": ("ВАШИ НАУШНИКИ", "Личный профиль<br>каждых наушников", "Сравните общее время, долю и привычки для всех устройств."),
        "poster": ("ЗВУКОВЫЕ ПОСТЕРЫ", "Превратите статистику<br>в стильный постер", "Пять студийных стилей — рендеринг полностью на устройстве."),
    },
}

# Slide 4 showcases Trend & Highlights on iPad (full-density chart + fun facts).
TREND_COPY: dict[str, tuple[str, str, str]] = {
    "zh-Hans": ("趋势与趣闻", "长期趋势与聆听趣闻<br>尽收眼底", "按日、周、月、年回看变化曲线，一屏览尽你的聆听之最"),
    "zh-Hant": ("趨勢與趣聞", "長期趨勢與聆聽趣聞<br>盡收眼底", "按日、週、月、年回看變化曲線，一覽你的各項聆聽紀錄"),
    "en": ("TRENDS & HIGHLIGHTS", "Long-Term Trends &<br>Highlights at a Glance", "Switch across day, week, month, and year views alongside your top records."),
    "ja": ("推移とハイライト", "長期トレンドと記録を<br>大画面でひと目で把握", "日・週・月・年の推移グラフとリスニングのハイライトを並べて確認"),
    "ko": ("추세 및 하이라이트", "장기 추세와 청취 기록을<br>넓은 화면에서 한눈에", "일·주·월·년 단위 변화 그래프와 주요 청취 기록을 함께 확인"),
    "fr-FR": ("TENDANCES & RECORDS", "Tendances et records<br>en un coup d’œil", "Parcourez vos courbes par jour, semaine, mois ou année sur grand écran."),
    "de-DE": ("TRENDS & HIGHLIGHTS", "Langzeittrends und<br>Highlights auf einen Blick", "Wechsle zwischen Tag, Woche, Monat und Jahr neben deinen Bestwerten."),
    "es-ES": ("TENDENCIAS Y LOGROS", "Tendencias y récords<br>de un solo vistazo", "Explora tu evolución por día, semana, mes o año en pantalla grande."),
    "pt-BR": ("TENDÊNCIAS E RECORDES", "Tendências e destaques<br>em tela grande", "Acompanhe sua evolução por dia, semana, mês ou ano com seus recordes."),
    "ru": ("ТРЕНДЫ И РЕКОРДЫ", "Тренды и рекорды<br>на большом экране", "Смотрите динамику по дням, неделям, месяцам и годам рядом с итогами."),
}

CANVAS_BG: dict[str, str] = {
    "sapphire_hero": "radial-gradient(125% 58% at 50% -4%, #2B7BFF 0%, #0E4BD1 42%, #05206A 78%, #020E36 100%)",
    "obsidian_finale": "radial-gradient(115% 56% at 50% 6%, #1B4DB8 0%, #0B215A 46%, #06102A 82%, #030714 100%)",
    "light_wave": "radial-gradient(120% 48% at 50% 0%, #D9E9FF 0%, #EDF4FF 44%, #F7FAFF 78%, #FFFFFF 100%)",
    "light_dial": "radial-gradient(115% 52% at 50% 4%, #DCEBFF 0%, #EFF5FF 48%, #F8FAFE 82%, #FFFFFF 100%)",
    "light_grid": "radial-gradient(115% 48% at 50% 0%, #E1EEFF 0%, #F1F6FF 46%, #F9FBFF 84%, #FFFFFF 100%)",
    "light_halo": "radial-gradient(118% 52% at 50% 0%, #DDEAFF 0%, #EEF4FD 46%, #F8FAFD 82%, #FFFFFF 100%)",
}

LANG_ATTR = {
    "zh-Hans": "zh-CN", "zh-Hant": "zh-TW", "ja": "ja", "ko": "ko", "en": "en",
    "fr-FR": "fr", "de-DE": "de", "es-ES": "es", "pt-BR": "pt-BR", "ru": "ru",
}


def get_copy(locale: str, raw_key: str, device: str) -> tuple[str, str, str]:
    if device == "ipad" and raw_key == "calendar":
        return TREND_COPY[locale]
    eyebrow, title, subtitle = COPY[locale][raw_key]
    if device == "ipad":
        subtitle = subtitle.replace("听歌", "聆听").replace("聽歌", "聆聽")
    return eyebrow, title, subtitle


def resolve_raw_screenshots(locale: str, profile: DeviceProfile, raw_dir: pathlib.Path | None = None) -> dict[str, pathlib.Path]:
    """Locate the 6 raw PNGs for the requested locale and device."""
    if raw_dir is not None:
        resolved: dict[str, pathlib.Path] = {}
        dev_label = "iPad" if profile.name == "ipad" else "iPhone"
        for slide in SLIDES:
            png_path = raw_dir / locale / f"{slide.raw_key}.png"
            if not png_path.exists():
                raise FileNotFoundError(f"Missing raw {dev_label} screenshot: {png_path}")
            resolved[slide.raw_key] = png_path
        return resolved

    if locale == "zh-Hans":
        export_dir = ROOT / ".build" / "AppStoreShotsZH_export"
        patterns = {
            "overview": "02-总览-全部耳机", "today": "01d-今日-首标签", "clock": "Portrait-03-Stats-Clock",
            "calendar": "08-统计-日历", "gear": "09-耳机-我的耳机", "poster": "05-分享-名片",
        }
    elif locale in ("en", "fr-FR", "de-DE", "es-ES", "pt-BR", "ru"):
        export_dir = ROOT / ".build" / "AppStoreShotsEN_export"
        patterns = {r: f"EN_{n}_{r}" for r, n in (("overview", "02"), ("today", "01"), ("clock", "03"), ("calendar", "04"), ("gear", "05"), ("poster", "06"))}
    elif locale in ("zh-Hant", "ja", "ko"):
        export_dir = ROOT / ".build" / "AppStoreShotsCJK_export"
        patterns = {r: f"{locale}_{n}_{r}" for r, n in (("overview", "02"), ("today", "01"), ("clock", "03"), ("calendar", "04"), ("gear", "05"), ("poster", "06"))}
    else:
        raise ValueError(f"Unsupported locale: {locale}")

    manifest_path = export_dir / "manifest.json"
    if not manifest_path.exists():
        raise FileNotFoundError(f"Missing screenshot export manifest: {manifest_path}")
    attachments = [a for entry in json.loads(manifest_path.read_text(encoding="utf-8")) for a in entry.get("attachments", [])]

    resolved = {}
    for role, needle in patterns.items():
        match = next((a for a in attachments if needle in a.get("suggestedHumanReadableName", "")), None)
        if not match:
            raise FileNotFoundError(f"Could not find raw screenshot '{needle}' for locale {locale} in {manifest_path}")
        png_path = export_dir / match["exportedFileName"]
        if not png_path.exists():
            raise FileNotFoundError(f"Missing PNG referenced by manifest: {png_path}")
        resolved[role] = png_path
    return resolved


def _radial_ticks(cx: int, cy: int, r_major: int, r_minor: int, r_out: int, rgb: str, op_major: float, op_minor: float, sw_major: float, sw_minor: float) -> str:
    lines = []
    for i in range(24):
        ang = math.radians(i * 15 - 90)
        r1 = r_major if i % 6 == 0 else r_minor
        x1, y1 = cx + r1 * math.cos(ang), cy + r1 * math.sin(ang)
        x2, y2 = cx + r_out * math.cos(ang), cy + r_out * math.sin(ang)
        sw, op = (sw_major, op_major) if i % 6 == 0 else (sw_minor, op_minor)
        lines.append(f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" stroke="rgba({rgb},{op})" stroke-width="{sw}" stroke-linecap="round"/>')
    return "".join(lines)


def background_svg(theme: str, profile: DeviceProfile) -> str:
    """Subtle acoustic geometry tailored to each slide theme and viewport."""
    w, h, ipad = profile.view_w, profile.view_h, profile.name == "ipad"
    if theme == "sapphire_hero":
        if ipad:
            body = (
                '<defs><linearGradient id="gw1" x1="0" y1="220" x2="1024" y2="390" gradientUnits="userSpaceOnUse">'
                '<stop offset="0%" stop-color="#7CC0FF" stop-opacity="0"/><stop offset="50%" stop-color="#9BD4FF" stop-opacity="0.34"/>'
                '<stop offset="100%" stop-color="#7CC0FF" stop-opacity="0"/></linearGradient></defs>'
                '<circle cx="512" cy="480" r="390" stroke="rgba(166,213,255,0.12)" stroke-width="1.2"/>'
                '<circle cx="512" cy="480" r="480" stroke="rgba(166,213,255,0.07)" stroke-width="1"/>'
                '<path d="M-40 315 C 190 220, 340 405, 560 300 C 740 215, 860 365, 1064 285" stroke="url(#gw1)" stroke-width="2.4"/>'
                '<path d="M-40 355 C 210 265, 360 445, 580 340 C 760 255, 880 395, 1064 320" stroke="url(#gw1)" stroke-width="1.4" opacity="0.65"/>'
            )
        else:
            ticks = _radial_ticks(330, 560, 227, 232, 246, "190,222,255", 0.28, 0.14, 2.0, 1.2)
            body = (
                '<defs><linearGradient id="waveStroke" x1="0" y1="420" x2="660" y2="540" gradientUnits="userSpaceOnUse">'
                '<stop offset="0%" stop-color="#8CC5FF" stop-opacity="0"/><stop offset="30%" stop-color="#B9DEFF" stop-opacity="0.22"/>'
                '<stop offset="50%" stop-color="#FFFFFF" stop-opacity="0.32"/><stop offset="70%" stop-color="#B9DEFF" stop-opacity="0.22"/>'
                '<stop offset="100%" stop-color="#8CC5FF" stop-opacity="0"/></linearGradient></defs>'
                '<circle cx="330" cy="560" r="246" stroke="rgba(180,218,255,0.12)" stroke-width="1"/>'
                f'<circle cx="330" cy="560" r="300" stroke="rgba(180,218,255,0.07)" stroke-width="1"/>{ticks}'
                '<path d="M-40 490 C 90 430, 175 565, 330 485 C 485 405, 560 545, 700 465" stroke="url(#waveStroke)" stroke-width="2.2" fill="none"/>'
                '<path d="M-40 520 C 110 470, 200 595, 345 510 C 490 425, 575 565, 700 495" stroke="url(#waveStroke)" stroke-width="1.2" opacity="0.65" fill="none"/>'
            )
    elif theme == "light_wave":
        y1, y2, sw1, sw2, p1, p2 = (
            (260, 420, 2.6, 1.5, "M-40 330 C 190 245, 350 420, 560 315 C 740 230, 860 375, 1064 295", "M-40 365 C 210 285, 370 455, 580 350 C 760 265, 880 405, 1064 330")
            if ipad else
            (360, 520, 2.4, 1.4, "M-30 420 C 120 330, 220 510, 360 405 C 480 315, 560 465, 690 385", "M-30 455 C 140 375, 235 545, 375 440 C 500 350, 580 495, 690 420")
        )
        body = (
            f'<defs><linearGradient id="lw1" x1="0" y1="{y1}" x2="{w}" y2="{y2}" gradientUnits="userSpaceOnUse">'
            '<stop offset="0%" stop-color="#1D63FF" stop-opacity="0"/><stop offset="50%" stop-color="#1D63FF" stop-opacity="0.13"/>'
            f'<stop offset="100%" stop-color="#1D63FF" stop-opacity="0"/></linearGradient></defs>'
            f'<path d="{p1}" stroke="url(#lw1)" stroke-width="{sw1}"/><path d="{p2}" stroke="url(#lw1)" stroke-width="{sw2}" opacity="0.7"/>'
        )
    elif theme == "light_dial":
        cx, cy, r_maj, r_min, r_out, r_far, sw, csw = (512, 490, 385, 394, 408, 472, 1.8, 1.2) if ipad else (330, 560, 258, 264, 274, 320, 1.6, 1.0)
        ticks = _radial_ticks(cx, cy, r_maj, r_min, r_out, "29,99,255", 0.16, 0.08, sw, sw)
        body = f'<circle cx="{cx}" cy="{cy}" r="{r_out}" stroke="rgba(29,99,255,0.08)" stroke-width="{csw}"/><circle cx="{cx}" cy="{cy}" r="{r_far}" stroke="rgba(29,99,255,0.05)" stroke-width="1"/>{ticks}'
    elif theme == "light_grid":
        cols, x0, dx, y0, sz, mid, cstep, rstep = (16, 56, 60, 220, 15, 7.5, 0.009, 0.011) if ipad else (12, 42, 52, 290, 14, 5.5, 0.011, 0.012)
        body = "".join(
            f'<rect x="{x0 + col * dx}" y="{y0 + row * 48}" width="{sz}" height="{sz}" rx="4" fill="rgba(29,99,255,{max(0.02, 0.10 - abs(col - mid) * cstep - row * rstep):.3f})"/>'
            for row in range(6) for col in range(cols)
        )
    elif theme == "light_halo":
        cx, cy, radii = (512, 540, (380, 455, 530)) if ipad else (330, 640, (260, 315, 370))
        body = (
            f'<circle cx="{cx}" cy="{cy}" r="{radii[0]}" stroke="rgba(29,99,255,0.08)" stroke-width="1.2"/>'
            f'<circle cx="{cx}" cy="{cy}" r="{radii[1]}" stroke="rgba(29,99,255,0.055)" stroke-width="1"/>'
            f'<circle cx="{cx}" cy="{cy}" r="{radii[2]}" stroke="rgba(29,99,255,0.035)" stroke-width="1"/>'
        )
    else:  # obsidian_finale
        cx, cy, r1, r2, sw1, y1, y2, path_d, psw = (
            (512, 520, 415, 495, 1.2, 260, 440, "M-40 365 C 190 290, 330 455, 550 355 C 760 265, 880 410, 1064 335", 2.2)
            if ipad else
            (330, 620, 285, 345, 1.0, 360, 560, "M-30 470 C 120 390, 210 560, 355 460 C 495 365, 575 510, 690 435", 2.0)
        )
        body = (
            f'<defs><linearGradient id="obWave" x1="0" y1="{y1}" x2="{w}" y2="{y2}" gradientUnits="userSpaceOnUse">'
            '<stop offset="0%" stop-color="#60A5FA" stop-opacity="0"/><stop offset="50%" stop-color="#93C5FD" stop-opacity="0.22"/>'
            '<stop offset="100%" stop-color="#60A5FA" stop-opacity="0"/></linearGradient></defs>'
            f'<circle cx="{cx}" cy="{cy}" r="{r1}" stroke="rgba(147,197,253,0.11)" stroke-width="{sw1}"/>'
            f'<circle cx="{cx}" cy="{cy}" r="{r2}" stroke="rgba(147,197,253,0.06)" stroke-width="1"/>'
            f'<path d="{path_d}" stroke="url(#obWave)" stroke-width="{psw}"/>'
        )
    return f'<svg class="bg-art" viewBox="0 0 {w} {h}" fill="none" xmlns="http://www.w3.org/2000/svg">{body}</svg>'


def eyebrow_icon_svg(color: str) -> str:
    """Minimal 5-bar Resonance acoustic wave mark."""
    bars = ((0.5, 4.5, 4, 0.65), (3.5, 2, 9, 0.88), (6.5, 0.5, 12, 1.0), (9.5, 2.5, 8, 0.88), (12.5, 4.5, 4, 0.65))
    rects = "".join(f'<rect x="{x}" y="{y}" width="2" height="{h}" rx="1" fill="{color}" opacity="{op}"/>' for x, y, h, op in bars)
    return f'<svg class="eyebrow-icon" width="15" height="13" viewBox="0 0 15 13" fill="none" xmlns="http://www.w3.org/2000/svg">{rects}</svg>'


def build_html(locale: str, slide: SlideSpec, raw_png: pathlib.Path, profile: DeviceProfile) -> str:
    eyebrow, title_html, subtitle = get_copy(locale, slide.raw_key, profile.name)
    is_dark = slide.theme in ("sapphire_hero", "obsidian_finale")
    is_cjk = locale in ("zh-Hans", "zh-Hant", "ja", "ko")

    eyebrow_color = "#D8EBFF" if is_dark else "#165DFF"
    eyebrow_bg = "rgba(255, 255, 255, 0.13)" if is_dark else "rgba(22, 93, 255, 0.085)"
    eyebrow_border = "rgba(255, 255, 255, 0.22)" if is_dark else "rgba(22, 93, 255, 0.14)"
    title_color = "#FFFFFF" if is_dark else "#0B1324"
    sub_color = "rgba(228, 240, 255, 0.84)" if is_dark else "rgba(31, 44, 68, 0.72)"

    if is_dark:
        frame_bg = "linear-gradient(155deg, #525B6F 0%, #242A37 22%, #131720 58%, #343C4E 100%)"
        frame_shadow, screen_glow = profile.dark_shadow, profile.dark_glow
    else:
        frame_bg = "linear-gradient(155deg, #E5EAF2 0%, #C2CBD8 26%, #9AA5B7 54%, #D9E0EB 84%, #F2F5FA 100%)"
        frame_shadow, screen_glow = profile.light_shadow, profile.light_glow

    typo_key = "zh" if locale in ("zh-Hans", "zh-Hant") else locale if locale in ("ja", "ko") else "eu" if locale in ("fr-FR", "de-DE", "es-ES", "pt-BR", "ru") else "en"
    title_size, title_lh, title_ls, sub_size, sub_max_w = profile.typo[typo_key]
    img_uri = raw_png.resolve().as_uri()

    if profile.name == "ipad":
        device_css = f"""
  .ipad-outer {{ position: relative; width: 892px; height: 1178px; padding: 4px; border-radius: 40px; background: {frame_bg}; box-shadow: {frame_shadow}; }}
  .ipad-bezel {{ position: relative; width: 100%; height: 100%; padding: 19px; border-radius: 36px; background: #0A0C10; box-shadow: inset 0 0 0 0.8px rgba(255, 255, 255, 0.14); }}
  .ipad-camera {{ position: absolute; top: 7px; left: 50%; transform: translateX(-50%); width: 7px; height: 7px; border-radius: 50%; background: radial-gradient(circle at 38% 38%, #2E4474 0%, #0E1528 55%, #05070C 100%); box-shadow: inset 0 0 1px rgba(140, 185, 255, 0.35); z-index: 6; }}
  .ipad-screen {{ position: relative; width: 846px; height: 1128px; border-radius: 19px; overflow: hidden; background: #F4F7FC; }}
  .ipad-screen img {{ display: block; width: 100%; height: 100%; object-fit: cover; object-position: top center; image-rendering: -webkit-optimize-contrast; }}
  .ipad-screen::after {{ content: ""; position: absolute; inset: 0; border-radius: 19px; box-shadow: inset 0 0 0 0.75px rgba(0, 0, 0, 0.08); pointer-events: none; z-index: 6; }}"""
        device_html = f'<div class="ipad-outer"><div class="ipad-bezel"><div class="ipad-camera"></div><div class="ipad-screen"><img src="{img_uri}" alt="{slide.slug}" /></div></div></div>'
    else:
        btn_bg = "linear-gradient(180deg, #5A647A, #2A3142)" if is_dark else "linear-gradient(180deg, #DDE3EE, #A8B3C5)"
        device_css = f"""
  .iphone-outer {{ position: relative; width: 504px; height: 1069px; padding: 3.5px; border-radius: 64px; background: {frame_bg}; box-shadow: {frame_shadow}; }}
  .btn-side {{ position: absolute; border-radius: 2px; background: {btn_bg}; }}
  .btn-action {{ left: -2.5px; top: 174px; width: 2.5px; height: 28px; }}
  .btn-vol-up {{ left: -2.5px; top: 224px; width: 2.5px; height: 54px; }}
  .btn-vol-dn {{ left: -2.5px; top: 292px; width: 2.5px; height: 54px; }}
  .btn-power {{ right: -2.5px; top: 248px; width: 2.5px; height: 82px; }}
  .iphone-bezel {{ width: 100%; height: 100%; padding: 7.5px; border-radius: 60.5px; background: #0B0D12; box-shadow: inset 0 0 0 0.75px rgba(255, 255, 255, 0.14); }}
  .iphone-screen {{ position: relative; width: 482px; height: 1047px; border-radius: 53px; overflow: hidden; background: #F4F7FC; }}
  .iphone-screen img {{ display: block; width: 100%; height: 100%; object-fit: cover; image-rendering: -webkit-optimize-contrast; }}
  .dynamic-island {{ position: absolute; top: 19px; left: 50%; transform: translateX(-50%); width: 120px; height: 32px; border-radius: 16px; background: #06070A; box-shadow: inset 0 0 0 0.6px rgba(255, 255, 255, 0.08); z-index: 5; }}
  .dynamic-island::after {{ content: ""; position: absolute; right: 11px; top: 50%; transform: translateY(-50%); width: 10px; height: 10px; border-radius: 50%; background: radial-gradient(circle at 38% 38%, #283A63 0%, #0D1426 55%, #05070C 100%); box-shadow: inset 0 0 1px rgba(140, 185, 255, 0.35); }}
  .iphone-screen::after {{ content: ""; position: absolute; inset: 0; border-radius: 53px; box-shadow: inset 0 0 0 0.75px rgba(0, 0, 0, 0.08); pointer-events: none; z-index: 6; }}"""
        device_html = (
            '<div class="iphone-outer">'
            '<span class="btn-side btn-action"></span><span class="btn-side btn-vol-up"></span>'
            '<span class="btn-side btn-vol-dn"></span><span class="btn-side btn-power"></span>'
            f'<div class="iphone-bezel"><div class="iphone-screen"><img src="{img_uri}" alt="{slide.slug}" />'
            '<div class="dynamic-island"></div></div></div></div>'
        )

    return f"""<!DOCTYPE html>
<html lang="{LANG_ATTR[locale]}">
<head><meta charset="utf-8" /><style>
  * {{ box-sizing: border-box; margin: 0; padding: 0; }}
  html, body {{ width: {profile.view_w}px; height: {profile.view_h}px; overflow: hidden; -webkit-font-smoothing: antialiased; text-rendering: optimizeLegibility; font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", "PingFang SC", "PingFang TC", "Hiragino Sans", "Apple SD Gothic Neo", "Helvetica Neue", sans-serif; }}
  .canvas {{ position: relative; width: {profile.view_w}px; height: {profile.view_h}px; background: {CANVAS_BG[slide.theme]}; display: flex; flex-direction: column; align-items: center; overflow: hidden; }}
  .bg-art {{ position: absolute; inset: 0; width: 100%; height: 100%; pointer-events: none; z-index: 1; }}
  .header {{ position: relative; z-index: 3; width: 100%; padding: {profile.header_pad}; display: flex; flex-direction: column; align-items: center; text-align: center; }}
  .eyebrow {{ display: inline-flex; align-items: center; gap: {profile.eyebrow_gap}; padding: {profile.eyebrow_pad}; border-radius: 999px; background: {eyebrow_bg}; border: 1px solid {eyebrow_border}; color: {eyebrow_color}; font-size: {profile.eyebrow_size}; font-weight: 600; letter-spacing: {"0.06em" if is_cjk else "0.10em"}; line-height: 1; backdrop-filter: blur(12px); }}
  .eyebrow-icon {{ display: block; flex-shrink: 0; }}
  h1 {{ margin-top: 18px; color: {title_color}; font-size: {title_size}; font-weight: 700; line-height: {title_lh}; letter-spacing: {title_ls}; text-wrap: balance; {"text-shadow: 0 2px 24px rgba(0, 12, 48, 0.28);" if is_dark else ""} }}
  .subtitle {{ margin-top: {profile.sub_mt}; max-width: {sub_max_w}; color: {sub_color}; font-size: {sub_size}; font-weight: {450 if is_dark else 400}; line-height: 1.44; letter-spacing: {"0.005em" if is_cjk else "-0.008em"}; text-wrap: balance; }}
  .device-stage {{ position: relative; z-index: 3; margin-top: auto; margin-bottom: {profile.stage_mb}; display: flex; justify-content: center; align-items: {profile.stage_align}; }}
  .device-glow {{ position: absolute; inset: {profile.glow_inset}; border-radius: {profile.glow_r}; box-shadow: {screen_glow}; pointer-events: none; }}{device_css}
</style></head>
<body><div class="canvas">{background_svg(slide.theme, profile)}<header class="header"><div class="eyebrow">{eyebrow_icon_svg(eyebrow_color)}<span>{html.escape(eyebrow)}</span></div><h1>{title_html}</h1><p class="subtitle">{html.escape(subtitle)}</p></header><main class="device-stage"><div class="device-glow"></div>{device_html}</main></div></body>
</html>"""


def render_chrome(html_text: str, out_png: pathlib.Path, work_dir: pathlib.Path, tag: str, width: int, height: int, scale: int) -> pathlib.Path:
    html_path = work_dir / f"{tag}.html"
    html_path.write_text(html_text, encoding="utf-8")
    out_png.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        [
            CHROME, "--headless=new", "--disable-gpu", "--hide-scrollbars",
            "--no-first-run", "--no-default-browser-check",
            f"--force-device-scale-factor={scale}", f"--window-size={width},{height}",
            f"--screenshot={out_png}", html_path.resolve().as_uri(),
        ],
        check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE,
    )
    return out_png


def render_contact_sheet(locale: str, slide_paths: list[pathlib.Path], out_path: pathlib.Path, work_dir: pathlib.Path, profile: DeviceProfile) -> None:
    imgs = "\n".join(f'<div class="card"><img src="{p.resolve().as_uri()}" /></div>' for p in slide_paths)
    sheet_html = (
        f'<!DOCTYPE html><html><head><meta charset="utf-8" /><style>'
        f'* {{ box-sizing: border-box; margin: 0; padding: 0; }}'
        f'body {{ width: {profile.sheet_w}px; height: {profile.sheet_h}px; background: #101520; display: flex; align-items: center; justify-content: center; gap: 20px; padding: 24px; }}'
        f'.card {{ width: {profile.card_w}px; height: {profile.card_h}px; border-radius: {profile.card_r}px; overflow: hidden; box-shadow: {profile.card_shadow}; }}'
        f'.card img {{ width: 100%; height: 100%; display: block; }}</style></head><body>{imgs}</body></html>'
    )
    render_chrome(sheet_html, out_path, work_dir, f"sheet_{profile.name}_{locale}", profile.sheet_w, profile.sheet_h, 1)


def main(default_device: str = "iphone") -> int:
    base_profile = PROFILES[default_device]
    parser = argparse.ArgumentParser(description=base_profile.desc)
    parser.add_argument("--device", choices=("iphone", "ipad"), default=default_device, help="Target device profile (iphone or ipad).")
    parser.add_argument("--locales", nargs="+", default=None, help="Locales to render (zh-Hans, en, zh-Hant, ja, ko, fr-FR, de-DE, es-ES, pt-BR, ru, or 'all').")
    parser.add_argument("--raw-dir", type=pathlib.Path, default=None, help="Directory of raw <locale>/<role>.png screenshots.")
    parser.add_argument("--out", type=pathlib.Path, default=None, help="Output root directory.")
    parser.add_argument("--no-sheet", action="store_true", help="Skip contact sheet preview rendering.")
    args = parser.parse_args()

    profile = PROFILES[args.device]
    if not pathlib.Path(CHROME).exists():
        print(f"ERROR: Google Chrome not found at {CHROME}", file=sys.stderr)
        return 1

    raw_locales = args.locales if args.locales is not None else list(profile.default_locales)
    locales = list(COPY.keys()) if "all" in raw_locales else raw_locales
    for loc in locales:
        if loc not in COPY:
            print(f"ERROR: Unsupported locale '{loc}'. Supported: {list(COPY.keys())}", file=sys.stderr)
            return 1

    raw_dir = args.raw_dir if args.raw_dir is not None else profile.default_raw
    out_root = args.out if args.out is not None else profile.default_out

    with tempfile.TemporaryDirectory(prefix=profile.tmp_prefix) as tmp:
        work_dir = pathlib.Path(tmp)
        jobs: list[tuple[str, SlideSpec, str, pathlib.Path]] = []
        locale_outputs: dict[str, list[pathlib.Path]] = {}

        for loc in locales:
            raw_map = resolve_raw_screenshots(loc, profile, raw_dir=raw_dir)
            out_dir = out_root / loc
            locale_outputs[loc] = []
            for slide in SLIDES:
                out_png = out_dir / f"{slide.slug}.png"
                jobs.append((loc, slide, build_html(loc, slide, raw_map[slide.raw_key], profile), out_png))
                locale_outputs[loc].append(out_png)

        print(f"Rendering {len(jobs)} {profile.label} screenshots ({profile.view_w * SCALE}x{profile.view_h * SCALE} RGB PNG)...")
        with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
            futures = [
                pool.submit(render_chrome, html_text, out_png, work_dir, f"{loc}_{slide.slug}", profile.view_w, profile.view_h, SCALE)
                for loc, slide, html_text, out_png in jobs
            ]
            for fut in concurrent.futures.as_completed(futures):
                print(f"  ✓ {fut.result().relative_to(ROOT)}")

        if not args.no_sheet:
            for loc, paths in locale_outputs.items():
                sheet_path = PREVIEW_DIR / f"{profile.sheet_prefix}{loc}.png"
                render_contact_sheet(loc, paths, sheet_path, work_dir, profile)
                print(f"  ✓ Preview sheet: {sheet_path.relative_to(ROOT)}")

    print("Done.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
