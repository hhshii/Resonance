#!/usr/bin/env python3
"""Generate framed, localized App Store promo screenshots (1320x2868 RGB PNG) for Resonance.

Reads raw UI-test screenshots from .build/AppStoreShots*_export/ (via manifest.json)
and renders high-craft promo slides using headless Google Chrome at exact 1320x2868 px
(Apple iPhone 6.9" spec, no alpha channel).

Usage:
    python3 Scripts/make_appstore_screenshots.py
    python3 Scripts/make_appstore_screenshots.py --locales zh-Hans en
    python3 Scripts/make_appstore_screenshots.py --locales all
"""

from __future__ import annotations

import argparse
import concurrent.futures
import html
import json
import pathlib
import subprocess
import sys
import tempfile
from dataclasses import dataclass

ROOT = pathlib.Path(__file__).resolve().parent.parent
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
DEFAULT_OUT = ROOT / "AppStoreAssets" / "Screenshots"
PREVIEW_DIR = ROOT / ".build"

# Logical viewport 660x1434 @ 2x scale = exact 1320x2868 px (6.9" iPhone App Store spec)
VIEW_W = 660
VIEW_H = 1434
SCALE = 2


@dataclass(frozen=True)
class SlideSpec:
    slug: str
    theme: str  # "sapphire_hero" | "light_wave" | "light_dial" | "light_grid" | "light_halo" | "obsidian_finale"
    raw_key: str  # Logical screenshot role


SLIDES: tuple[SlideSpec, ...] = (
    SlideSpec("01_overview", "sapphire_hero", "overview"),
    SlideSpec("02_today", "light_wave", "today"),
    SlideSpec("03_clock", "light_dial", "clock"),
    SlideSpec("04_calendar", "light_grid", "calendar"),
    SlideSpec("05_gear", "light_halo", "gear"),
    SlideSpec("06_poster", "obsidian_finale", "poster"),
)


# Localized copy for each supported screenshot locale.
# Line breaks (<br>) are hand-tuned so headlines never leave awkward orphans.
COPY: dict[str, dict[str, dict[str, str]]] = {
    "zh-Hans": {
        "overview": {
            "eyebrow": "耳机回声 · RESONANCE",
            "title": "看看你用耳机<br>听了多久",
            "subtitle": "直连 Apple 健康已有记录，自动整理时长、习惯与音量",
        },
        "today": {
            "eyebrow": "今日聆听",
            "title": "今天的每一段聆听<br>一目了然",
            "subtitle": "24 小时波形与当日耳机分布，随时回顾今天听了多久",
        },
        "clock": {
            "eyebrow": "24 小时节律",
            "title": "摸清你的<br>24 小时聆听节律",
            "subtitle": "360° 时段圆盘与早中晚占比，一眼看出最常听歌的时刻",
        },
        "calendar": {
            "eyebrow": "年度热力足迹",
            "title": "把每一天的收听<br>铺成年度热力图",
            "subtitle": "回顾近一年出勤足迹，点按任意一天细看当日记录",
        },
        "gear": {
            "eyebrow": "耳机档案",
            "title": "每一副耳机<br>都有专属档案",
            "subtitle": "自动归类多副耳机，清晰对比时长占比与使用偏好",
        },
        "poster": {
            "eyebrow": "声纹海报",
            "title": "一键生成你的<br>专属声纹海报",
            "subtitle": "多种版式与配色随心切换，全程本机渲染、零上传",
        },
    },
    "en": {
        "overview": {
            "eyebrow": "RESONANCE",
            "title": "See How Long<br>You’ve Listened",
            "subtitle": "Reads your existing Apple Health history — duration, habits & volume.",
        },
        "today": {
            "eyebrow": "TODAY",
            "title": "Every Session Today,<br>At a Glance",
            "subtitle": "Follow your 24-hour listening wave and each headphone you used.",
        },
        "clock": {
            "eyebrow": "24-HOUR RHYTHM",
            "title": "Discover Your<br>24-Hour Rhythm",
            "subtitle": "Explore peak listening hours and daily patterns on a 360° dial.",
        },
        "calendar": {
            "eyebrow": "LISTENING CALENDAR",
            "title": "A Year of Listening,<br>Mapped by Day",
            "subtitle": "Trace your streaks on a heatmap and tap any day for full details.",
        },
        "gear": {
            "eyebrow": "YOUR HEADPHONES",
            "title": "Every Headphone,<br>Clearly Profiled",
            "subtitle": "Compare total hours, share, and daily habits across all your gear.",
        },
        "poster": {
            "eyebrow": "ACOUSTIC POSTERS",
            "title": "Turn Your Stats<br>Into Shareable Art",
            "subtitle": "Five studio layouts & finishes — rendered 100% on-device.",
        },
    },
    "zh-Hant": {
        "overview": {
            "eyebrow": "耳機回聲 · RESONANCE",
            "title": "看看你用耳機<br>聽了多久",
            "subtitle": "直連 Apple 健康既有紀錄，自動整理時長、習慣與音量",
        },
        "today": {
            "eyebrow": "今日聆聽",
            "title": "今天的每一段聆聽<br>一目了然",
            "subtitle": "24 小時波形與當日耳機分佈，隨時回顧今天聽了多久",
        },
        "clock": {
            "eyebrow": "24 小時節律",
            "title": "摸清你的<br>24 小時聆聽節律",
            "subtitle": "360° 時段圓盤與早中晚佔比，一眼看出最常聽歌的時刻",
        },
        "calendar": {
            "eyebrow": "年度熱力足跡",
            "title": "把每一天的收聽<br>鋪成年度熱力圖",
            "subtitle": "回顧近一年出勤足跡，點按任意一天細看當日紀錄",
        },
        "gear": {
            "eyebrow": "耳機檔案",
            "title": "每一副耳機<br>都有專屬檔案",
            "subtitle": "自動歸類多副耳機，清晰對比時長佔比與使用偏好",
        },
        "poster": {
            "eyebrow": "聲紋海報",
            "title": "一鍵生成你的<br>專屬聲紋海報",
            "subtitle": "多種版式與配色隨心切換，全程本機算圖、零上傳",
        },
    },
    "ja": {
        "overview": {
            "eyebrow": "RESONANCE",
            "title": "イヤホンで聴いた時間<br>ひと目でわかる",
            "subtitle": "Apple ヘルスケアの既存データから、再生時間・習慣・音量を自動集計",
        },
        "today": {
            "eyebrow": "今日のリスニング",
            "title": "今日のすべての再生を<br>すっきり振り返る",
            "subtitle": "24時間ウェーブと使ったイヤホンを一覧で確認",
        },
        "clock": {
            "eyebrow": "24時間リズム",
            "title": "あなたの聴く時間帯を<br>360°ダイヤルで可視化",
            "subtitle": "朝・昼・夜の割合とピーク時間帯がひと目でわかる",
        },
        "calendar": {
            "eyebrow": "年間ヒートマップ",
            "title": "毎日のリスニングを<br>1年の記録マップに",
            "subtitle": "1年間の推移を俯瞰し、日付をタップして詳細を確認",
        },
        "gear": {
            "eyebrow": "イヤホン別データ",
            "title": "すべてのイヤホンに<br>専用プロフィールを",
            "subtitle": "複数デバイスの使用時間・シェア・傾向を自動比較",
        },
        "poster": {
            "eyebrow": "サウンドポスター",
            "title": "聴いた記録を<br>美しい1枚のポスターに",
            "subtitle": "5つのスタイルとカラーを用意。すべて端末内で完結",
        },
    },
    "ko": {
        "overview": {
            "eyebrow": "RESONANCE",
            "title": "이어폰으로 들은 시간<br>한눈에 확인하세요",
            "subtitle": "Apple 건강의 기존 기록을 읽어 청취 시간·습관·음량을 자동 정리",
        },
        "today": {
            "eyebrow": "오늘의 청취",
            "title": "오늘 들은 모든 순간을<br>한눈에 깔끔하게",
            "subtitle": "24시간 파형과 오늘 사용한 이어폰 비중을 바로 확인",
        },
        "clock": {
            "eyebrow": "24시간 리듬",
            "title": "나만의 24시간<br>청취 리듬을 발견하세요",
            "subtitle": "360° 다이얼과 시간대별 비중으로 가장 자주 듣는 시간 파악",
        },
        "calendar": {
            "eyebrow": "연간 히트맵",
            "title": "매일의 청취 기록을<br>연간 히트맵으로",
            "subtitle": "지난 1년의 흐름을 한눈에 보고 날짜별 상세 기록까지 확인",
        },
        "gear": {
            "eyebrow": "이어폰 아카이브",
            "title": "이어폰마다<br>나만의 청취 프로필",
            "subtitle": "여러 기기의 총 청취 시간, 비중, 사용 패턴을 자동 비교",
        },
        "poster": {
            "eyebrow": "사운드 포스터",
            "title": "나만의 청취 기록을<br>공유용 포스터로",
            "subtitle": "5가지 레이아웃과 테마 지원 — 모든 렌더링은 기기 내에서 완료",
        },
    },
    "fr-FR": {
        "overview": {
            "eyebrow": "RESONANCE",
            "title": "Combien de temps<br>avez-vous écouté ?",
            "subtitle": "Lit vos données Santé Apple — durée, habitudes et volume.",
        },
        "today": {
            "eyebrow": "AUJOURD’HUI",
            "title": "Chaque écoute du jour,<br>en un coup d’œil",
            "subtitle": "Suivez votre courbe sur 24 h et chaque casque utilisé.",
        },
        "clock": {
            "eyebrow": "RYTHME 24 H",
            "title": "Découvrez votre<br>rythme d’écoute",
            "subtitle": "Explorez vos heures de pic sur un cadran 360° interactif.",
        },
        "calendar": {
            "eyebrow": "CALENDRIER ANNUEL",
            "title": "Une année d’écoute,<br>jour après jour",
            "subtitle": "Parcourez votre carte thermique et touchez un jour pour le détail.",
        },
        "gear": {
            "eyebrow": "VOS CASQUES",
            "title": "Chaque casque a<br>son propre profil",
            "subtitle": "Comparez la durée totale, la part d’usage et les habitudes.",
        },
        "poster": {
            "eyebrow": "AFFICHES SONORES",
            "title": "Transformez vos stats<br>en affiche à partager",
            "subtitle": "Cinq mises en page studio — rendu 100 % sur l’appareil.",
        },
    },
    "de-DE": {
        "overview": {
            "eyebrow": "RESONANCE",
            "title": "Wie lange hast du<br>schon gehört?",
            "subtitle": "Liest deine Apple Health-Daten — Dauer, Muster & Lautstärke.",
        },
        "today": {
            "eyebrow": "HEUTE",
            "title": "Dein Hörtag,<br>auf einen Blick",
            "subtitle": "Verfolge deine 24-Stunden-Kurve und jeden genutzten Kopfhörer.",
        },
        "clock": {
            "eyebrow": "24-STUNDEN-RHYTHMUS",
            "title": "Entdecke deinen<br>24-Stunden-Rhythmus",
            "subtitle": "Erkenne deine Spitzenzeiten klar auf dem 360°-Zifferblatt.",
        },
        "calendar": {
            "eyebrow": "JAHRESKALENDER",
            "title": "Ein Jahr voller Hören,<br>Tag für Tag",
            "subtitle": "Sieh deine Heatmap im Überblick und tippe auf jeden Tag.",
        },
        "gear": {
            "eyebrow": "DEINE KOPFHÖRER",
            "title": "Jeder Kopfhörer,<br>klar im Profil",
            "subtitle": "Vergleiche Gesamtzeit, Anteil und Gewohnheiten aller Geräte.",
        },
        "poster": {
            "eyebrow": "KLANGPOSTER",
            "title": "Deine Hörstatistik<br>als Poster zum Teilen",
            "subtitle": "Fünf Studio-Designs — 100 % lokal auf deinem iPhone gerendert.",
        },
    },
    "es-ES": {
        "overview": {
            "eyebrow": "RESONANCE",
            "title": "Descubre cuánto<br>has escuchado",
            "subtitle": "Lee tu historial de Salud de Apple: tiempo, hábitos y volumen.",
        },
        "today": {
            "eyebrow": "HOY",
            "title": "Cada sesión de hoy,<br>de un vistazo",
            "subtitle": "Sigue tu onda de 24 horas y cada auricular que usaste.",
        },
        "clock": {
            "eyebrow": "RITMO DE 24 H",
            "title": "Conoce tu ritmo<br>de escucha diaria",
            "subtitle": "Explora tus horas pico en un dial interactivo de 360°.",
        },
        "calendar": {
            "eyebrow": "MAPA ANUAL",
            "title": "Un año de escucha,<br>día tras día",
            "subtitle": "Recorre tu mapa de calor anual y toca cualquier día.",
        },
        "gear": {
            "eyebrow": "TUS AURICULARES",
            "title": "Cada auricular,<br>con su propio perfil",
            "subtitle": "Compara horas totales, porcentaje y hábitos entre tus equipos.",
        },
        "poster": {
            "eyebrow": "PÓSTERES SONOROS",
            "title": "Convierte tus datos<br>en un póster único",
            "subtitle": "Cinco diseños de estudio — renderizado 100 % en el dispositivo.",
        },
    },
    "pt-BR": {
        "overview": {
            "eyebrow": "RESONANCE",
            "title": "Veja quanto tempo<br>você já ouviu",
            "subtitle": "Lê seu histórico do Saúde da Apple — tempo, hábitos e volume.",
        },
        "today": {
            "eyebrow": "HOJE",
            "title": "Cada sessão de hoje,<br>num piscar de olhos",
            "subtitle": "Acompanhe sua curva de 24 h e cada fone usado no dia.",
        },
        "clock": {
            "eyebrow": "RITMO DE 24 H",
            "title": "Descubra seu ritmo<br>ao longo do dia",
            "subtitle": "Veja seus horários de pico em um mostrador interativo de 360°.",
        },
        "calendar": {
            "eyebrow": "CALENDÁRIO ANUAL",
            "title": "Um ano ouvindo,<br>mapeado dia a dia",
            "subtitle": "Acompanhe seu mapa de calor e toque em qualquer dia.",
        },
        "gear": {
            "eyebrow": "SEUS FONES",
            "title": "Cada fone com<br>seu próprio perfil",
            "subtitle": "Compare horas totais, participação e rotina de cada dispositivo.",
        },
        "poster": {
            "eyebrow": "PÔSTERES SONOROS",
            "title": "Transforme seus dados<br>em arte para compartilhar",
            "subtitle": "Cinco estilos de estúdio — renderizado 100% no dispositivo.",
        },
    },
    "ru": {
        "overview": {
            "eyebrow": "RESONANCE",
            "title": "Узнайте, сколько<br>вы слушали",
            "subtitle": "Читает историю из Apple Здоровья: время, привычки и громкость.",
        },
        "today": {
            "eyebrow": "СЕГОДНЯ",
            "title": "Каждая сессия дня<br>как на ладони",
            "subtitle": "24-часовая волна прослушивания и все наушники за день.",
        },
        "clock": {
            "eyebrow": "24-ЧАСОВОЙ РИТМ",
            "title": "Откройте свой<br>ритм прослушивания",
            "subtitle": "Пиковые часы и доли суток на наглядном 360° циферблате.",
        },
        "calendar": {
            "eyebrow": "ГОДОВАЯ КАРТА",
            "title": "Год прослушивания<br>день за днём",
            "subtitle": "Тепловая карта активности и подробная статистика за любой день.",
        },
        "gear": {
            "eyebrow": "ВАШИ НАУШНИКИ",
            "title": "Личный профиль<br>каждых наушников",
            "subtitle": "Сравните общее время, долю и привычки для всех устройств.",
        },
        "poster": {
            "eyebrow": "ЗВУКОВЫЕ ПОСТЕРЫ",
            "title": "Превратите статистику<br>в стильный постер",
            "subtitle": "Пять студийных стилей — рендеринг полностью на устройстве.",
        },
    },
}


def resolve_raw_screenshots(locale: str) -> dict[str, pathlib.Path]:
    """Locate the 6 raw 1320x2868 UI-test PNGs for the requested locale."""
    if locale == "zh-Hans":
        export_dir = ROOT / ".build" / "AppStoreShotsZH_export"
        patterns = {
            "overview": "02-总览-全部耳机",
            "today": "01d-今日-首标签",
            "clock": "Portrait-03-Stats-Clock",
            "calendar": "08-统计-日历",
            "gear": "09-耳机-我的耳机",
            "poster": "05-分享-名片",
        }
    elif locale in ("en", "fr-FR", "de-DE", "es-ES", "pt-BR", "ru"):
        export_dir = ROOT / ".build" / "AppStoreShotsEN_export"
        patterns = {
            "overview": "EN_02_overview",
            "today": "EN_01_today",
            "clock": "EN_03_clock",
            "calendar": "EN_04_calendar",
            "gear": "EN_05_gear",
            "poster": "EN_06_poster",
        }
    elif locale in ("zh-Hant", "ja", "ko"):
        export_dir = ROOT / ".build" / "AppStoreShotsCJK_export"
        patterns = {
            "overview": f"{locale}_02_overview",
            "today": f"{locale}_01_today",
            "clock": f"{locale}_03_clock",
            "calendar": f"{locale}_04_calendar",
            "gear": f"{locale}_05_gear",
            "poster": f"{locale}_06_poster",
        }
    else:
        raise ValueError(f"Unsupported locale: {locale}")

    manifest_path = export_dir / "manifest.json"
    if not manifest_path.exists():
        raise FileNotFoundError(f"Missing screenshot export manifest: {manifest_path}")

    manifest = json.loads(manifest_path.read_text(encoding="utf-8"))
    all_attachments: list[dict] = []
    for entry in manifest:
        all_attachments.extend(entry.get("attachments", []))

    resolved: dict[str, pathlib.Path] = {}
    for role, needle in patterns.items():
        match = next(
            (a for a in all_attachments if needle in a.get("suggestedHumanReadableName", "")),
            None,
        )
        if not match:
            raise FileNotFoundError(f"Could not find raw screenshot '{needle}' for locale {locale} in {manifest_path}")
        png_path = export_dir / match["exportedFileName"]
        if not png_path.exists():
            raise FileNotFoundError(f"Missing PNG referenced by manifest: {png_path}")
        resolved[role] = png_path
    return resolved


def background_svg(theme: str) -> str:
    """Subtle, brand-authentic acoustic geometry tailored to each slide."""
    if theme == "sapphire_hero":
        # Echoes Resonance's signature 24-tick chronometer halo + translucent acoustic wave
        ticks = []
        cx, cy, r_in, r_out = 330, 560, 232, 246
        import math
        for i in range(24):
            ang = math.radians(i * 15 - 90)
            r1 = r_in - (5 if i % 6 == 0 else 0)
            x1 = cx + r1 * math.cos(ang)
            y1 = cy + r1 * math.sin(ang)
            x2 = cx + r_out * math.cos(ang)
            y2 = cy + r_out * math.sin(ang)
            sw = 2.0 if i % 6 == 0 else 1.2
            op = 0.28 if i % 6 == 0 else 0.14
            ticks.append(
                f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" '
                f'stroke="rgba(190,222,255,{op})" stroke-width="{sw}" stroke-linecap="round"/>'
            )
        return f"""
        <svg class="bg-art" viewBox="0 0 660 1434" fill="none" xmlns="http://www.w3.org/2000/svg">
          <defs>
            <linearGradient id="waveStroke" x1="0" y1="420" x2="660" y2="540" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#8CC5FF" stop-opacity="0"/>
              <stop offset="30%" stop-color="#B9DEFF" stop-opacity="0.22"/>
              <stop offset="50%" stop-color="#FFFFFF" stop-opacity="0.32"/>
              <stop offset="70%" stop-color="#B9DEFF" stop-opacity="0.22"/>
              <stop offset="100%" stop-color="#8CC5FF" stop-opacity="0"/>
            </linearGradient>
          </defs>
          <circle cx="330" cy="560" r="246" stroke="rgba(180,218,255,0.12)" stroke-width="1"/>
          <circle cx="330" cy="560" r="300" stroke="rgba(180,218,255,0.07)" stroke-width="1"/>
          {"".join(ticks)}
          <path d="M-40 490 C 90 430, 175 565, 330 485 C 485 405, 560 545, 700 465" stroke="url(#waveStroke)" stroke-width="2.2" fill="none"/>
          <path d="M-40 520 C 110 470, 200 595, 345 510 C 490 425, 575 565, 700 495" stroke="url(#waveStroke)" stroke-width="1.2" opacity="0.65" fill="none"/>
        </svg>
        """
    if theme == "light_wave":
        return """
        <svg class="bg-art" viewBox="0 0 660 1434" fill="none" xmlns="http://www.w3.org/2000/svg">
          <defs>
            <linearGradient id="lw1" x1="0" y1="360" x2="660" y2="520" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#1D63FF" stop-opacity="0"/>
              <stop offset="50%" stop-color="#1D63FF" stop-opacity="0.13"/>
              <stop offset="100%" stop-color="#1D63FF" stop-opacity="0"/>
            </linearGradient>
          </defs>
          <path d="M-30 420 C 120 330, 220 510, 360 405 C 480 315, 560 465, 690 385" stroke="url(#lw1)" stroke-width="2.4"/>
          <path d="M-30 455 C 140 375, 235 545, 375 440 C 500 350, 580 495, 690 420" stroke="url(#lw1)" stroke-width="1.4" opacity="0.7"/>
        </svg>
        """
    if theme == "light_dial":
        import math
        ticks = []
        cx, cy = 330, 560
        for i in range(24):
            ang = math.radians(i * 15 - 90)
            r1 = 258 if i % 6 == 0 else 264
            r2 = 274
            x1, y1 = cx + r1 * math.cos(ang), cy + r1 * math.sin(ang)
            x2, y2 = cx + r2 * math.cos(ang), cy + r2 * math.sin(ang)
            ticks.append(
                f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" '
                f'stroke="rgba(29,99,255,{0.16 if i % 6 == 0 else 0.08})" stroke-width="1.6" stroke-linecap="round"/>'
            )
        return f"""
        <svg class="bg-art" viewBox="0 0 660 1434" fill="none" xmlns="http://www.w3.org/2000/svg">
          <circle cx="330" cy="560" r="274" stroke="rgba(29,99,255,0.08)" stroke-width="1"/>
          <circle cx="330" cy="560" r="320" stroke="rgba(29,99,255,0.05)" stroke-width="1"/>
          {"".join(ticks)}
        </svg>
        """
    if theme == "light_grid":
        dots = []
        for row in range(6):
            for col in range(12):
                x = 42 + col * 52
                y = 290 + row * 48
                op = max(0.02, 0.10 - abs(col - 5.5) * 0.011 - row * 0.012)
                dots.append(f'<rect x="{x}" y="{y}" width="14" height="14" rx="4" fill="rgba(29,99,255,{op:.3f})"/>')
        return f"""
        <svg class="bg-art" viewBox="0 0 660 1434" fill="none" xmlns="http://www.w3.org/2000/svg">
          {"".join(dots)}
        </svg>
        """
    if theme == "light_halo":
        return """
        <svg class="bg-art" viewBox="0 0 660 1434" fill="none" xmlns="http://www.w3.org/2000/svg">
          <circle cx="330" cy="640" r="260" stroke="rgba(29,99,255,0.08)" stroke-width="1.2"/>
          <circle cx="330" cy="640" r="315" stroke="rgba(29,99,255,0.055)" stroke-width="1"/>
          <circle cx="330" cy="640" r="370" stroke="rgba(29,99,255,0.035)" stroke-width="1"/>
        </svg>
        """
    # obsidian_finale
    return """
    <svg class="bg-art" viewBox="0 0 660 1434" fill="none" xmlns="http://www.w3.org/2000/svg">
      <defs>
        <linearGradient id="obWave" x1="0" y1="360" x2="660" y2="560" gradientUnits="userSpaceOnUse">
          <stop offset="0%" stop-color="#60A5FA" stop-opacity="0"/>
          <stop offset="50%" stop-color="#93C5FD" stop-opacity="0.22"/>
          <stop offset="100%" stop-color="#60A5FA" stop-opacity="0"/>
        </linearGradient>
      </defs>
      <circle cx="330" cy="620" r="285" stroke="rgba(147,197,253,0.11)" stroke-width="1"/>
      <circle cx="330" cy="620" r="345" stroke="rgba(147,197,253,0.06)" stroke-width="1"/>
      <path d="M-30 470 C 120 390, 210 560, 355 460 C 495 365, 575 510, 690 435" stroke="url(#obWave)" stroke-width="2"/>
    </svg>
    """


def eyebrow_icon_svg(color: str) -> str:
    """Minimal 5-bar Resonance acoustic wave mark."""
    return f"""
    <svg class="eyebrow-icon" width="15" height="13" viewBox="0 0 15 13" fill="none" xmlns="http://www.w3.org/2000/svg">
      <rect x="0.5" y="4.5" width="2" height="4" rx="1" fill="{color}" opacity="0.65"/>
      <rect x="3.5" y="2" width="2" height="9" rx="1" fill="{color}" opacity="0.88"/>
      <rect x="6.5" y="0.5" width="2" height="12" rx="1" fill="{color}"/>
      <rect x="9.5" y="2.5" width="2" height="8" rx="1" fill="{color}" opacity="0.88"/>
      <rect x="12.5" y="4.5" width="2" height="4" rx="1" fill="{color}" opacity="0.65"/>
    </svg>
    """


def build_html(locale: str, slide: SlideSpec, raw_png: pathlib.Path) -> str:
    copy = COPY[locale][slide.raw_key]
    is_dark = slide.theme in ("sapphire_hero", "obsidian_finale")
    is_cjk = locale in ("zh-Hans", "zh-Hant", "ja", "ko")

    if slide.theme == "sapphire_hero":
        canvas_bg = (
            "radial-gradient(125% 58% at 50% -4%, #2B7BFF 0%, #0E4BD1 42%, #05206A 78%, #020E36 100%)"
        )
    elif slide.theme == "obsidian_finale":
        canvas_bg = (
            "radial-gradient(115% 56% at 50% 6%, #1B4DB8 0%, #0B215A 46%, #06102A 82%, #030714 100%)"
        )
    elif slide.theme == "light_wave":
        canvas_bg = (
            "radial-gradient(120% 48% at 50% 0%, #D9E9FF 0%, #EDF4FF 44%, #F7FAFF 78%, #FFFFFF 100%)"
        )
    elif slide.theme == "light_dial":
        canvas_bg = (
            "radial-gradient(115% 52% at 50% 4%, #DCEBFF 0%, #EFF5FF 48%, #F8FAFE 82%, #FFFFFF 100%)"
        )
    elif slide.theme == "light_grid":
        canvas_bg = (
            "radial-gradient(115% 48% at 50% 0%, #E1EEFF 0%, #F1F6FF 46%, #F9FBFF 84%, #FFFFFF 100%)"
        )
    else:  # light_halo
        canvas_bg = (
            "radial-gradient(118% 52% at 50% 0%, #DDEAFF 0%, #EEF4FD 46%, #F8FAFD 82%, #FFFFFF 100%)"
        )

    eyebrow_color = "#D8EBFF" if is_dark else "#165DFF"
    eyebrow_bg = "rgba(255, 255, 255, 0.13)" if is_dark else "rgba(22, 93, 255, 0.085)"
    eyebrow_border = "rgba(255, 255, 255, 0.22)" if is_dark else "rgba(22, 93, 255, 0.14)"
    title_color = "#FFFFFF" if is_dark else "#0B1324"
    sub_color = "rgba(228, 240, 255, 0.84)" if is_dark else "rgba(31, 44, 68, 0.72)"

    # Titanium metallic iPhone outer bezel + shadow tuned for light vs dark studio
    if is_dark:
        frame_bg = "linear-gradient(155deg, #525B6F 0%, #242A37 22%, #131720 58%, #343C4E 100%)"
        frame_shadow = (
            "0 36px 90px rgba(0, 6, 26, 0.62), "
            "0 12px 30px rgba(0, 10, 38, 0.42), "
            "inset 0 1px 1px rgba(255, 255, 255, 0.36)"
        )
        screen_glow = "0 0 85px rgba(59, 130, 246, 0.26)"
    else:
        frame_bg = "linear-gradient(155deg, #E5EAF2 0%, #C2CBD8 26%, #9AA5B7 54%, #D9E0EB 84%, #F2F5FA 100%)"
        frame_shadow = (
            "0 34px 78px rgba(15, 39, 92, 0.16), "
            "0 10px 26px rgba(15, 39, 92, 0.10), "
            "0 2px 6px rgba(15, 39, 92, 0.06), "
            "inset 0 1px 1.2px rgba(255, 255, 255, 0.92)"
        )
        screen_glow = "0 18px 60px rgba(29, 99, 255, 0.08)"

    # Typography tuning per script
    if locale in ("zh-Hans", "zh-Hant"):
        title_size = "51px"
        title_lh = "1.17"
        title_ls = "-0.022em"
        sub_size = "20px"
        sub_max_w = "540px"
    elif locale == "ja":
        title_size = "42px"
        title_lh = "1.20"
        title_ls = "-0.025em"
        sub_size = "18.5px"
        sub_max_w = "540px"
    elif locale == "ko":
        title_size = "44px"
        title_lh = "1.18"
        title_ls = "-0.025em"
        sub_size = "19px"
        sub_max_w = "535px"
    elif locale in ("fr-FR", "de-DE", "es-ES", "pt-BR", "ru"):
        title_size = "43px"
        title_lh = "1.10"
        title_ls = "-0.028em"
        sub_size = "18.5px"
        sub_max_w = "525px"
    else:
        title_size = "48px"
        title_lh = "1.08"
        title_ls = "-0.032em"
        sub_size = "19.5px"
        sub_max_w = "515px"

    lang_attr = {
        "zh-Hans": "zh-CN",
        "zh-Hant": "zh-TW",
        "ja": "ja",
        "ko": "ko",
        "en": "en",
        "fr-FR": "fr",
        "de-DE": "de",
        "es-ES": "es",
        "pt-BR": "pt-BR",
        "ru": "ru",
    }[locale]

    eyebrow_text = html.escape(copy["eyebrow"])
    subtitle_text = html.escape(copy["subtitle"])
    title_html = copy["title"]  # Contains intentional <br> only
    img_uri = raw_png.resolve().as_uri()

    return f"""<!DOCTYPE html>
<html lang="{lang_attr}">
<head>
<meta charset="utf-8" />
<style>
  * {{
    box-sizing: border-box;
    margin: 0;
    padding: 0;
  }}
  html, body {{
    width: {VIEW_W}px;
    height: {VIEW_H}px;
    overflow: hidden;
    -webkit-font-smoothing: antialiased;
    text-rendering: optimizeLegibility;
    font-family: -apple-system, BlinkMacSystemFont, "SF Pro Display", "PingFang SC", "PingFang TC", "Hiragino Sans", "Apple SD Gothic Neo", "Helvetica Neue", sans-serif;
  }}
  .canvas {{
    position: relative;
    width: {VIEW_W}px;
    height: {VIEW_H}px;
    background: {canvas_bg};
    display: flex;
    flex-direction: column;
    align-items: center;
    overflow: hidden;
  }}
  .bg-art {{
    position: absolute;
    inset: 0;
    width: 100%;
    height: 100%;
    pointer-events: none;
    z-index: 1;
  }}
  .header {{
    position: relative;
    z-index: 3;
    width: 100%;
    padding: 64px 44px 0 44px;
    display: flex;
    flex-direction: column;
    align-items: center;
    text-align: center;
  }}
  .eyebrow {{
    display: inline-flex;
    align-items: center;
    gap: 8px;
    padding: 6px 14px;
    border-radius: 999px;
    background: {eyebrow_bg};
    border: 1px solid {eyebrow_border};
    color: {eyebrow_color};
    font-size: 13px;
    font-weight: 600;
    letter-spacing: {"0.06em" if is_cjk else "0.10em"};
    line-height: 1;
    backdrop-filter: blur(12px);
  }}
  .eyebrow-icon {{
    display: block;
    flex-shrink: 0;
  }}
  h1 {{
    margin-top: 18px;
    color: {title_color};
    font-size: {title_size};
    font-weight: 700;
    line-height: {title_lh};
    letter-spacing: {title_ls};
    text-wrap: balance;
    {"text-shadow: 0 2px 24px rgba(0, 12, 48, 0.28);" if is_dark else ""}
  }}
  .subtitle {{
    margin-top: 13px;
    max-width: {sub_max_w};
    color: {sub_color};
    font-size: {sub_size};
    font-weight: {450 if is_dark else 400};
    line-height: 1.44;
    letter-spacing: {"0.005em" if is_cjk else "-0.008em"};
    text-wrap: balance;
  }}

  /* Sleek iPhone 18 Pro Max Titanium Device Frame */
  .device-stage {{
    position: relative;
    z-index: 3;
    margin-top: auto;
    margin-bottom: 38px;
    display: flex;
    justify-content: center;
    align-items: center;
  }}
  .device-glow {{
    position: absolute;
    inset: 28px;
    border-radius: 68px;
    box-shadow: {screen_glow};
    pointer-events: none;
  }}
  .iphone-outer {{
    position: relative;
    width: 504px;
    height: 1069px;
    padding: 3.5px;
    border-radius: 64px;
    background: {frame_bg};
    box-shadow: {frame_shadow};
  }}
  /* Subtle physical side hardware buttons */
  .btn-side {{
    position: absolute;
    border-radius: 2px;
    background: {"linear-gradient(180deg, #5A647A, #2A3142)" if is_dark else "linear-gradient(180deg, #DDE3EE, #A8B3C5)"};
  }}
  .btn-action {{ left: -2.5px; top: 174px; width: 2.5px; height: 28px; }}
  .btn-vol-up {{ left: -2.5px; top: 224px; width: 2.5px; height: 54px; }}
  .btn-vol-dn {{ left: -2.5px; top: 292px; width: 2.5px; height: 54px; }}
  .btn-power  {{ right: -2.5px; top: 248px; width: 2.5px; height: 82px; }}

  .iphone-bezel {{
    width: 100%;
    height: 100%;
    padding: 7.5px;
    border-radius: 60.5px;
    background: #0B0D12;
    box-shadow: inset 0 0 0 0.75px rgba(255, 255, 255, 0.14);
  }}
  .iphone-screen {{
    position: relative;
    width: 482px;
    height: 1047px;
    border-radius: 53px;
    overflow: hidden;
    background: #F4F7FC;
  }}
  .iphone-screen img {{
    display: block;
    width: 100%;
    height: 100%;
    object-fit: cover;
    image-rendering: -webkit-optimize-contrast;
  }}
  /* Precision-aligned Dynamic Island matching raw 09:41 status bar centerY = 35.2px */
  .dynamic-island {{
    position: absolute;
    top: 19px;
    left: 50%;
    transform: translateX(-50%);
    width: 120px;
    height: 32px;
    border-radius: 16px;
    background: #06070A;
    box-shadow: inset 0 0 0 0.6px rgba(255, 255, 255, 0.08);
    z-index: 5;
  }}
  .dynamic-island::after {{
    content: "";
    position: absolute;
    right: 11px;
    top: 50%;
    transform: translateY(-50%);
    width: 10px;
    height: 10px;
    border-radius: 50%;
    background: radial-gradient(circle at 38% 38%, #283A63 0%, #0D1426 55%, #05070C 100%);
    box-shadow: inset 0 0 1px rgba(140, 185, 255, 0.35);
  }}
  /* Ultra-subtle glass edge highlight on screen perimeter */
  .iphone-screen::after {{
    content: "";
    position: absolute;
    inset: 0;
    border-radius: 53px;
    box-shadow: inset 0 0 0 0.75px rgba(0, 0, 0, 0.08);
    pointer-events: none;
    z-index: 6;
  }}
</style>
</head>
<body>
  <div class="canvas">
    {background_svg(slide.theme)}
    <header class="header">
      <div class="eyebrow">
        {eyebrow_icon_svg(eyebrow_color)}
        <span>{eyebrow_text}</span>
      </div>
      <h1>{title_html}</h1>
      <p class="subtitle">{subtitle_text}</p>
    </header>
    <main class="device-stage">
      <div class="device-glow"></div>
      <div class="iphone-outer">
        <span class="btn-side btn-action"></span>
        <span class="btn-side btn-vol-up"></span>
        <span class="btn-side btn-vol-dn"></span>
        <span class="btn-side btn-power"></span>
        <div class="iphone-bezel">
          <div class="iphone-screen">
            <img src="{img_uri}" alt="{slide.slug}" />
            <div class="dynamic-island"></div>
          </div>
        </div>
      </div>
    </main>
  </div>
</body>
</html>
"""


def render_one(html_text: str, out_png: pathlib.Path, work_dir: pathlib.Path, tag: str) -> pathlib.Path:
    html_path = work_dir / f"{tag}.html"
    html_path.write_text(html_text, encoding="utf-8")
    out_png.parent.mkdir(parents=True, exist_ok=True)
    cmd = [
        CHROME,
        "--headless=new",
        "--disable-gpu",
        "--hide-scrollbars",
        "--no-first-run",
        "--no-default-browser-check",
        f"--force-device-scale-factor={SCALE}",
        f"--window-size={VIEW_W},{VIEW_H}",
        f"--screenshot={out_png}",
        html_path.resolve().as_uri(),
    ]
    subprocess.run(cmd, check=True, stdout=subprocess.PIPE, stderr=subprocess.PIPE)
    return out_png


def render_contact_sheet(locale: str, slide_paths: list[pathlib.Path], out_path: pathlib.Path, work_dir: pathlib.Path) -> None:
    """Render a 6-up horizontal gallery strip for fast visual review."""
    imgs = "\n".join(
        f'<div class="card"><img src="{p.resolve().as_uri()}" /></div>'
        for p in slide_paths
    )
    sheet_html = f"""<!DOCTYPE html>
<html><head><meta charset="utf-8" /><style>
  * {{ box-sizing: border-box; margin: 0; padding: 0; }}
  body {{
    width: 1960px; height: 740px;
    background: #101520;
    display: flex; align-items: center; justify-content: center;
    gap: 20px; padding: 24px;
  }}
  .card {{
    width: 300px; height: 652px;
    border-radius: 22px; overflow: hidden;
    box-shadow: 0 18px 40px rgba(0,0,0,0.45);
  }}
  .card img {{ width: 100%; height: 100%; display: block; }}
</style></head><body>{imgs}</body></html>"""
    hp = work_dir / f"sheet_{locale}.html"
    hp.write_text(sheet_html, encoding="utf-8")
    out_path.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        [
            CHROME,
            "--headless=new",
            "--disable-gpu",
            "--hide-scrollbars",
            "--no-first-run",
            "--force-device-scale-factor=1",
            "--window-size=1960,740",
            f"--screenshot={out_path}",
            hp.resolve().as_uri(),
        ],
        check=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate Resonance App Store promo screenshots.")
    parser.add_argument(
        "--locales",
        nargs="+",
        default=["zh-Hans", "en"],
        help="Locales to render (zh-Hans, en, zh-Hant, ja, ko, or 'all').",
    )
    parser.add_argument("--out", type=pathlib.Path, default=DEFAULT_OUT, help="Output root directory.")
    parser.add_argument("--no-sheet", action="store_true", help="Skip contact sheet preview rendering.")
    args = parser.parse_args()

    if not pathlib.Path(CHROME).exists():
        print(f"ERROR: Google Chrome not found at {CHROME}", file=sys.stderr)
        return 1

    locales = list(COPY.keys()) if "all" in args.locales else args.locales
    for loc in locales:
        if loc not in COPY:
            print(f"ERROR: Unsupported locale '{loc}'. Supported: {list(COPY.keys())}", file=sys.stderr)
            return 1

    with tempfile.TemporaryDirectory(prefix="resonance_appstore_") as tmp:
        work_dir = pathlib.Path(tmp)
        jobs: list[tuple[str, SlideSpec, str, pathlib.Path]] = []
        locale_outputs: dict[str, list[pathlib.Path]] = {}

        for loc in locales:
            raw_map = resolve_raw_screenshots(loc)
            out_dir = args.out / loc
            locale_outputs[loc] = []
            for slide in SLIDES:
                out_png = out_dir / f"{slide.slug}.png"
                html_text = build_html(loc, slide, raw_map[slide.raw_key])
                jobs.append((loc, slide, html_text, out_png))
                locale_outputs[loc].append(out_png)

        print(f"Rendering {len(jobs)} App Store promo screenshots ({VIEW_W*SCALE}x{VIEW_H*SCALE} px)...")
        with concurrent.futures.ThreadPoolExecutor(max_workers=4) as pool:
            futures = [
                pool.submit(render_one, html_text, out_png, work_dir, f"{loc}_{slide.slug}")
                for loc, slide, html_text, out_png in jobs
            ]
            for fut in concurrent.futures.as_completed(futures):
                p = fut.result()
                print(f"  ✓ {p.relative_to(ROOT)}")

        if not args.no_sheet:
            for loc, paths in locale_outputs.items():
                sheet_path = PREVIEW_DIR / f"appstore_promo_sheet_{loc}.png"
                render_contact_sheet(loc, paths, sheet_path, work_dir)
                print(f"  ✓ Preview sheet: {sheet_path.relative_to(ROOT)}")

    print("Done.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
