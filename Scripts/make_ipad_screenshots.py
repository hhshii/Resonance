#!/usr/bin/env python3
"""Generate framed, localized App Store 13-inch iPad promo screenshots (2048x2732 RGB PNG).

Reads raw simulator screenshots from .build/iPadRaw/<locale>/{overview,today,clock,calendar,gear,poster}.png
and renders editorial promo slides via headless Google Chrome at exact 2048x2732 px
(Apple APP_IPAD_PRO_3GEN_129 spec, opaque RGB PNG with no alpha channel).
"""

from __future__ import annotations

import argparse
import concurrent.futures
import html
import math
import pathlib
import subprocess
import sys
import tempfile

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import make_appstore_screenshots as iphone_gen  # noqa: E402

ROOT = pathlib.Path(__file__).resolve().parent.parent
CHROME = "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
DEFAULT_RAW = ROOT / ".build" / "iPadRaw"
DEFAULT_OUT = ROOT / "AppStoreAssets" / "Screenshots_iPad"
PREVIEW_DIR = ROOT / ".build"

# Logical viewport 1024x1366 @ 2x = exact 2048x2732 px (13" iPad Pro App Store spec)
VIEW_W = 1024
VIEW_H = 1366
SCALE = 2

# Slide 4 showcases Trend & Highlights on iPad (full-density chart + fun facts)
TREND_COPY: dict[str, dict[str, str]] = {
    "zh-Hans": {
        "eyebrow": "趋势与趣闻",
        "title": "长期趋势与聆听趣闻<br>尽收眼底",
        "subtitle": "按日、周、月、年回看变化曲线，一屏览尽你的聆听之最",
    },
    "zh-Hant": {
        "eyebrow": "趨勢與趣聞",
        "title": "長期趨勢與聆聽趣聞<br>盡收眼底",
        "subtitle": "按日、週、月、年回看變化曲線，一覽你的各項聆聽紀錄",
    },
    "en": {
        "eyebrow": "TRENDS & HIGHLIGHTS",
        "title": "Long-Term Trends &<br>Highlights at a Glance",
        "subtitle": "Switch across day, week, month, and year views alongside your top records.",
    },
    "ja": {
        "eyebrow": "推移とハイライト",
        "title": "長期トレンドと記録を<br>大画面でひと目で把握",
        "subtitle": "日・週・月・年の推移グラフとリスニングのハイライトを並べて確認",
    },
    "ko": {
        "eyebrow": "추세 및 하이라이트",
        "title": "장기 추세와 청취 기록을<br>넓은 화면에서 한눈에",
        "subtitle": "일·주·월·년 단위 변화 그래프와 주요 청취 기록을 함께 확인",
    },
    "fr-FR": {
        "eyebrow": "TENDANCES & RECORDS",
        "title": "Tendances et records<br>en un coup d’œil",
        "subtitle": "Parcourez vos courbes par jour, semaine, mois ou année sur grand écran.",
    },
    "de-DE": {
        "eyebrow": "TRENDS & HIGHLIGHTS",
        "title": "Langzeittrends und<br>Highlights auf einen Blick",
        "subtitle": "Wechsle zwischen Tag, Woche, Monat und Jahr neben deinen Bestwerten.",
    },
    "es-ES": {
        "eyebrow": "TENDENCIAS Y LOGROS",
        "title": "Tendencias y récords<br>de un solo vistazo",
        "subtitle": "Explora tu evolución por día, semana, mes o año en pantalla grande.",
    },
    "pt-BR": {
        "eyebrow": "TENDÊNCIAS E RECORDES",
        "title": "Tendências e destaques<br>em tela grande",
        "subtitle": "Acompanhe sua evolução por dia, semana, mês ou ano com seus recordes.",
    },
    "ru": {
        "eyebrow": "ТРЕНДЫ И РЕКОРДЫ",
        "title": "Тренды и рекорды<br>на большом экране",
        "subtitle": "Смотрите динамику по дням, неделям, месяцам и годам рядом с итогами.",
    },
}


def get_copy(locale: str, raw_key: str) -> dict[str, str]:
    if raw_key == "calendar":
        return TREND_COPY[locale]
    c = dict(iphone_gen.COPY[locale][raw_key])
    # Ensure consistent "聆听" terminology in zh-Hans / zh-Hant
    c["subtitle"] = c["subtitle"].replace("听歌", "聆听").replace("聽歌", "聆聽")
    return c


def background_svg(theme: str) -> str:
    if theme == "sapphire_hero":
        return """
        <svg class="bg-art" viewBox="0 0 1024 1366" fill="none" xmlns="http://www.w3.org/2000/svg">
          <defs>
            <linearGradient id="gw1" x1="0" y1="220" x2="1024" y2="390" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#7CC0FF" stop-opacity="0"/>
              <stop offset="50%" stop-color="#9BD4FF" stop-opacity="0.34"/>
              <stop offset="100%" stop-color="#7CC0FF" stop-opacity="0"/>
            </linearGradient>
          </defs>
          <circle cx="512" cy="480" r="390" stroke="rgba(166,213,255,0.12)" stroke-width="1.2"/>
          <circle cx="512" cy="480" r="480" stroke="rgba(166,213,255,0.07)" stroke-width="1"/>
          <path d="M-40 315 C 190 220, 340 405, 560 300 C 740 215, 860 365, 1064 285" stroke="url(#gw1)" stroke-width="2.4"/>
          <path d="M-40 355 C 210 265, 360 445, 580 340 C 760 255, 880 395, 1064 320" stroke="url(#gw1)" stroke-width="1.4" opacity="0.65"/>
        </svg>
        """
    if theme == "light_wave":
        return """
        <svg class="bg-art" viewBox="0 0 1024 1366" fill="none" xmlns="http://www.w3.org/2000/svg">
          <defs>
            <linearGradient id="lw1" x1="0" y1="260" x2="1024" y2="420" gradientUnits="userSpaceOnUse">
              <stop offset="0%" stop-color="#1D63FF" stop-opacity="0"/>
              <stop offset="50%" stop-color="#1D63FF" stop-opacity="0.13"/>
              <stop offset="100%" stop-color="#1D63FF" stop-opacity="0"/>
            </linearGradient>
          </defs>
          <path d="M-40 330 C 190 245, 350 420, 560 315 C 740 230, 860 375, 1064 295" stroke="url(#lw1)" stroke-width="2.6"/>
          <path d="M-40 365 C 210 285, 370 455, 580 350 C 760 265, 880 405, 1064 330" stroke="url(#lw1)" stroke-width="1.5" opacity="0.7"/>
        </svg>
        """
    if theme == "light_dial":
        ticks = []
        cx, cy = 512, 490
        for i in range(24):
            ang = math.radians(i * 15 - 90)
            r1 = 385 if i % 6 == 0 else 394
            r2 = 408
            x1, y1 = cx + r1 * math.cos(ang), cy + r1 * math.sin(ang)
            x2, y2 = cx + r2 * math.cos(ang), cy + r2 * math.sin(ang)
            ticks.append(
                f'<line x1="{x1:.1f}" y1="{y1:.1f}" x2="{x2:.1f}" y2="{y2:.1f}" '
                f'stroke="rgba(29,99,255,{0.16 if i % 6 == 0 else 0.08})" stroke-width="1.8" stroke-linecap="round"/>'
            )
        return f"""
        <svg class="bg-art" viewBox="0 0 1024 1366" fill="none" xmlns="http://www.w3.org/2000/svg">
          <circle cx="512" cy="490" r="408" stroke="rgba(29,99,255,0.08)" stroke-width="1.2"/>
          <circle cx="512" cy="490" r="472" stroke="rgba(29,99,255,0.05)" stroke-width="1"/>
          {"".join(ticks)}
        </svg>
        """
    if theme == "light_grid":
        dots = []
        for row in range(6):
            for col in range(16):
                x = 56 + col * 60
                y = 220 + row * 48
                op = max(0.02, 0.10 - abs(col - 7.5) * 0.009 - row * 0.011)
                dots.append(f'<rect x="{x}" y="{y}" width="15" height="15" rx="4" fill="rgba(29,99,255,{op:.3f})"/>')
        return f"""
        <svg class="bg-art" viewBox="0 0 1024 1366" fill="none" xmlns="http://www.w3.org/2000/svg">
          {"".join(dots)}
        </svg>
        """
    if theme == "light_halo":
        return """
        <svg class="bg-art" viewBox="0 0 1024 1366" fill="none" xmlns="http://www.w3.org/2000/svg">
          <circle cx="512" cy="540" r="380" stroke="rgba(29,99,255,0.08)" stroke-width="1.2"/>
          <circle cx="512" cy="540" r="455" stroke="rgba(29,99,255,0.055)" stroke-width="1"/>
          <circle cx="512" cy="540" r="530" stroke="rgba(29,99,255,0.035)" stroke-width="1"/>
        </svg>
        """
    return """
    <svg class="bg-art" viewBox="0 0 1024 1366" fill="none" xmlns="http://www.w3.org/2000/svg">
      <defs>
        <linearGradient id="obWave" x1="0" y1="260" x2="1024" y2="440" gradientUnits="userSpaceOnUse">
          <stop offset="0%" stop-color="#60A5FA" stop-opacity="0"/>
          <stop offset="50%" stop-color="#93C5FD" stop-opacity="0.22"/>
          <stop offset="100%" stop-color="#60A5FA" stop-opacity="0"/>
        </linearGradient>
      </defs>
      <circle cx="512" cy="520" r="415" stroke="rgba(147,197,253,0.11)" stroke-width="1.2"/>
      <circle cx="512" cy="520" r="495" stroke="rgba(147,197,253,0.06)" stroke-width="1"/>
      <path d="M-40 365 C 190 290, 330 455, 550 355 C 760 265, 880 410, 1064 335" stroke="url(#obWave)" stroke-width="2.2"/>
    </svg>
    """


def build_ipad_html(locale: str, slide: iphone_gen.SlideSpec, raw_png: pathlib.Path) -> str:
    copy = get_copy(locale, slide.raw_key)
    is_dark = slide.theme in ("sapphire_hero", "obsidian_finale")
    is_cjk = locale in ("zh-Hans", "zh-Hant", "ja", "ko")

    if slide.theme == "sapphire_hero":
        canvas_bg = "radial-gradient(125% 58% at 50% -4%, #2B7BFF 0%, #0E4BD1 42%, #05206A 78%, #020E36 100%)"
    elif slide.theme == "obsidian_finale":
        canvas_bg = "radial-gradient(115% 56% at 50% 6%, #1B4DB8 0%, #0B215A 46%, #06102A 82%, #030714 100%)"
    elif slide.theme == "light_wave":
        canvas_bg = "radial-gradient(120% 48% at 50% 0%, #D9E9FF 0%, #EDF4FF 44%, #F7FAFF 78%, #FFFFFF 100%)"
    elif slide.theme == "light_dial":
        canvas_bg = "radial-gradient(115% 52% at 50% 4%, #DCEBFF 0%, #EFF5FF 48%, #F8FAFE 82%, #FFFFFF 100%)"
    elif slide.theme == "light_grid":
        canvas_bg = "radial-gradient(115% 48% at 50% 0%, #E1EEFF 0%, #F1F6FF 46%, #F9FBFF 84%, #FFFFFF 100%)"
    else:
        canvas_bg = "radial-gradient(118% 52% at 50% 0%, #DDEAFF 0%, #EEF4FD 46%, #F8FAFD 82%, #FFFFFF 100%)"

    eyebrow_color = "#D8EBFF" if is_dark else "#165DFF"
    eyebrow_bg = "rgba(255, 255, 255, 0.13)" if is_dark else "rgba(22, 93, 255, 0.085)"
    eyebrow_border = "rgba(255, 255, 255, 0.22)" if is_dark else "rgba(22, 93, 255, 0.14)"
    title_color = "#FFFFFF" if is_dark else "#0B1324"
    sub_color = "rgba(228, 240, 255, 0.84)" if is_dark else "rgba(31, 44, 68, 0.72)"

    if is_dark:
        frame_bg = "linear-gradient(155deg, #525B6F 0%, #242A37 22%, #131720 58%, #343C4E 100%)"
        frame_shadow = (
            "0 36px 96px rgba(0, 6, 26, 0.62), "
            "0 12px 32px rgba(0, 10, 38, 0.42), "
            "inset 0 1px 1px rgba(255, 255, 255, 0.36)"
        )
        screen_glow = "0 0 96px rgba(59, 130, 246, 0.26)"
    else:
        frame_bg = "linear-gradient(155deg, #E5EAF2 0%, #C2CBD8 26%, #9AA5B7 54%, #D9E0EB 84%, #F2F5FA 100%)"
        frame_shadow = (
            "0 34px 86px rgba(15, 39, 92, 0.16), "
            "0 10px 28px rgba(15, 39, 92, 0.10), "
            "0 2px 6px rgba(15, 39, 92, 0.06), "
            "inset 0 1px 1.2px rgba(255, 255, 255, 0.92)"
        )
        screen_glow = "0 18px 66px rgba(29, 99, 255, 0.08)"

    if locale in ("zh-Hans", "zh-Hant"):
        title_size, title_lh, title_ls, sub_size, sub_max_w = "58px", "1.16", "-0.022em", "23px", "760px"
    elif locale == "ja":
        title_size, title_lh, title_ls, sub_size, sub_max_w = "49px", "1.18", "-0.024em", "21.5px", "780px"
    elif locale == "ko":
        title_size, title_lh, title_ls, sub_size, sub_max_w = "52px", "1.16", "-0.024em", "22px", "760px"
    elif locale in ("fr-FR", "de-DE", "es-ES", "pt-BR", "ru"):
        title_size, title_lh, title_ls, sub_size, sub_max_w = "50px", "1.10", "-0.028em", "21.5px", "780px"
    else:
        title_size, title_lh, title_ls, sub_size, sub_max_w = "56px", "1.08", "-0.030em", "22.5px", "760px"

    lang_attr = {
        "zh-Hans": "zh-CN", "zh-Hant": "zh-TW", "ja": "ja", "ko": "ko",
        "en": "en", "fr-FR": "fr", "de-DE": "de", "es-ES": "es", "pt-BR": "pt-BR", "ru": "ru",
    }[locale]

    eyebrow_text = html.escape(copy["eyebrow"])
    subtitle_text = html.escape(copy["subtitle"])
    title_html = copy["title"]
    img_uri = raw_png.resolve().as_uri()

    # Keep top bezel horizon razor-aligned across all 6 slides on the App Store gallery strip
    bottom_bleed = "-178px"

    return f"""<!DOCTYPE html>
<html lang="{lang_attr}">
<head>
<meta charset="utf-8" />
<style>
  * {{ box-sizing: border-box; margin: 0; padding: 0; }}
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
    padding: 58px 68px 0 68px;
    display: flex;
    flex-direction: column;
    align-items: center;
    text-align: center;
  }}
  .eyebrow {{
    display: inline-flex;
    align-items: center;
    gap: 9px;
    padding: 7px 16px;
    border-radius: 999px;
    background: {eyebrow_bg};
    border: 1px solid {eyebrow_border};
    color: {eyebrow_color};
    font-size: 14.5px;
    font-weight: 600;
    letter-spacing: {"0.06em" if is_cjk else "0.10em"};
    line-height: 1;
    backdrop-filter: blur(12px);
  }}
  .eyebrow-icon {{ display: block; flex-shrink: 0; }}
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
    margin-top: 14px;
    max-width: {sub_max_w};
    color: {sub_color};
    font-size: {sub_size};
    font-weight: {450 if is_dark else 400};
    line-height: 1.44;
    letter-spacing: {"0.005em" if is_cjk else "-0.008em"};
    text-wrap: balance;
  }}

  /* Sleek iPad Pro 13-inch Aluminum / Space Black Hardware Frame */
  .device-stage {{
    position: relative;
    z-index: 3;
    margin-top: auto;
    margin-bottom: {bottom_bleed};
    display: flex;
    justify-content: center;
    align-items: flex-start;
  }}
  .device-glow {{
    position: absolute;
    inset: 24px;
    border-radius: 44px;
    box-shadow: {screen_glow};
    pointer-events: none;
  }}
  .ipad-outer {{
    position: relative;
    width: 892px;
    height: 1178px;
    padding: 4px;
    border-radius: 40px;
    background: {frame_bg};
    box-shadow: {frame_shadow};
  }}
  .ipad-bezel {{
    position: relative;
    width: 100%;
    height: 100%;
    padding: 19px;
    border-radius: 36px;
    background: #0A0C10;
    box-shadow: inset 0 0 0 0.8px rgba(255, 255, 255, 0.14);
  }}
  .ipad-camera {{
    position: absolute;
    top: 7px;
    left: 50%;
    transform: translateX(-50%);
    width: 7px;
    height: 7px;
    border-radius: 50%;
    background: radial-gradient(circle at 38% 38%, #2E4474 0%, #0E1528 55%, #05070C 100%);
    box-shadow: inset 0 0 1px rgba(140, 185, 255, 0.35);
    z-index: 6;
  }}
  .ipad-screen {{
    position: relative;
    width: 846px;
    height: 1128px;
    border-radius: 19px;
    overflow: hidden;
    background: #F4F7FC;
  }}
  .ipad-screen img {{
    display: block;
    width: 100%;
    height: 100%;
    object-fit: cover;
    object-position: top center;
    image-rendering: -webkit-optimize-contrast;
  }}
  .ipad-screen::after {{
    content: "";
    position: absolute;
    inset: 0;
    border-radius: 19px;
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
        {iphone_gen.eyebrow_icon_svg(eyebrow_color)}
        <span>{eyebrow_text}</span>
      </div>
      <h1>{title_html}</h1>
      <p class="subtitle">{subtitle_text}</p>
    </header>
    <main class="device-stage">
      <div class="device-glow"></div>
      <div class="ipad-outer">
        <div class="ipad-bezel">
          <div class="ipad-camera"></div>
          <div class="ipad-screen">
            <img src="{img_uri}" alt="{slide.slug}" />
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
    subprocess.run(
        [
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
        ],
        check=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )
    return out_png


def render_contact_sheet(locale: str, slide_paths: list[pathlib.Path], out_path: pathlib.Path, work_dir: pathlib.Path) -> None:
    imgs = "\n".join(
        f'<div class="card"><img src="{p.resolve().as_uri()}" /></div>'
        for p in slide_paths
    )
    sheet_html = f"""<!DOCTYPE html>
<html><head><meta charset="utf-8" /><style>
  * {{ box-sizing: border-box; margin: 0; padding: 0; }}
  body {{
    width: 2100px; height: 560px;
    background: #101520;
    display: flex; align-items: center; justify-content: center;
    gap: 20px; padding: 24px;
  }}
  .card {{
    width: 326px; height: 435px;
    border-radius: 18px; overflow: hidden;
    box-shadow: 0 16px 36px rgba(0,0,0,0.45);
  }}
  .card img {{ width: 100%; height: 100%; display: block; }}
</style></head><body>{imgs}</body></html>"""
    hp = work_dir / f"sheet_ipad_{locale}.html"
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
            "--window-size=2100,560",
            f"--screenshot={out_path}",
            hp.resolve().as_uri(),
        ],
        check=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    )


def main() -> int:
    parser = argparse.ArgumentParser(description="Generate Resonance 13-inch iPad App Store promo screenshots.")
    parser.add_argument("--locales", nargs="+", default=["zh-Hans"], help="Locales or 'all'.")
    parser.add_argument("--raw-dir", type=pathlib.Path, default=DEFAULT_RAW)
    parser.add_argument("--out", type=pathlib.Path, default=DEFAULT_OUT)
    parser.add_argument("--no-sheet", action="store_true")
    args = parser.parse_args()

    locales = list(iphone_gen.COPY.keys()) if "all" in args.locales else args.locales
    with tempfile.TemporaryDirectory(prefix="resonance_ipad_shots_") as tmp:
        work_dir = pathlib.Path(tmp)
        jobs: list[tuple[str, iphone_gen.SlideSpec, str, pathlib.Path]] = []
        locale_outputs: dict[str, list[pathlib.Path]] = {}

        for loc in locales:
            out_dir = args.out / loc
            locale_outputs[loc] = []
            for slide in iphone_gen.SLIDES:
                raw_png = args.raw_dir / loc / f"{slide.raw_key}.png"
                if not raw_png.exists():
                    raise FileNotFoundError(f"Missing raw iPad screenshot: {raw_png}")
                out_png = out_dir / f"{slide.slug}.png"
                html_text = build_ipad_html(loc, slide, raw_png)
                jobs.append((loc, slide, html_text, out_png))
                locale_outputs[loc].append(out_png)

        print(f"Rendering {len(jobs)} iPad 13\" promo screenshots ({VIEW_W*SCALE}x{VIEW_H*SCALE} RGB PNG)...")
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
                sheet_path = PREVIEW_DIR / f"appstore_ipad_sheet_{loc}.png"
                render_contact_sheet(loc, paths, sheet_path, work_dir)
                print(f"  ✓ Preview sheet: {sheet_path.relative_to(ROOT)}")

    print("Done.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
