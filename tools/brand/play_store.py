"""Genere les visuels de la fiche Google Play.

    py tools/brand/play_store.py

Sorties dans apps/app/store/google-play/ :

    icon-512.png                    icone de la fiche, 512 x 512
    fr-FR/feature-graphic.png       image de presentation, 1024 x 500
    en-US/feature-graphic.png
    fr-FR/phone/NN-nom.png          captures habillees, 1080 x 1920
    en-US/phone/NN-nom.png

Les captures brutes se deposent dans captures/fr-FR/ et captures/en-US/,
nommees comme dans CAPTIONS. Une capture absente est sautee, pas inventee.

La geometrie de l'oeuf reprend egg() de generate.py ; la garder identique.
"""

import subprocess
import sys
from pathlib import Path

from PIL import Image, ImageChops, ImageDraw, ImageFont

REPO = Path(__file__).resolve().parents[2]
APP = REPO / "apps" / "app"
OUT = APP / "store" / "google-play"
CAPTURES = OUT / "captures"
TMP = Path(__file__).parent / ".svg"
TMP.mkdir(exist_ok=True)

RESVG = Path.home() / "AppData" / "Local" / "Programs" / "resvg" / "resvg.exe"
FONTS = APP / "assets" / "fonts"
WORDMARK_FONT = FONTS / "PlusJakartaSans-ExtraBold.ttf"
TEXT_FONT = FONTS / "Inter-SemiBold.ttf"

BLUE = "#124483"
BLUE_RGB = (18, 68, 131)
WHITE = "#FFFFFF"

SHAPE_RATIO = 0.8
STROKE_RATIO = 0.06
FILL_OFFSET = 0.168

# Accroches reprises du site public (heroTitle), coupees en deux lignes.
TAGLINE = {
    "fr-FR": ("Pilotez votre ferme avicole.", "Maîtrisez enfin vos chiffres."),
    "en-US": ("Run your poultry farm.", "Master your numbers at last."),
}

# Nom de la capture brute -> legende. L'ordre fixe l'ordre sur la fiche.
CAPTIONS = {
    "fr-FR": {
        "01-accueil": "Votre ferme,\nd’un coup d’œil",
        "02-ponte": "La ponte du jour,\nen direct",
        "03-cheptel": "Votre cheptel,\ncompté à jour",
        "04-marges": "Coût par alvéole\net marge du mois",
        "05-collectes": "Chaque collecte,\njour après jour",
        "06-ventes": "Ventes et créances,\nsans rien oublier",
    },
    "en-US": {
        "01-accueil": "Your farm\nat a glance",
        "02-ponte": "Today’s laying,\nlive",
        "03-cheptel": "Your flock,\nalways counted",
        "04-marges": "Cost per tray and\nmonthly margin",
        "05-collectes": "Every collection,\nday after day",
        "06-ventes": "Sales and receivables,\nnothing forgotten",
    },
}


def egg(cx, cy, height, fill_bg, fill_ink, uid):
    w = height * SHAPE_RATIO
    stroke = w * STROKE_RATIO
    rx = (w - stroke) / 2
    ry = (height - stroke) / 2
    fill_top = cy - FILL_OFFSET * ry
    fill_h = (cy + ry) - fill_top
    return f"""  <defs><clipPath id="c{uid}"><ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}"/></clipPath></defs>
  <ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" fill="{fill_bg}"/>
  <rect x="{cx - rx - stroke}" y="{fill_top}" width="{2 * rx + 2 * stroke}" height="{fill_h}" fill="{fill_ink}" clip-path="url(#c{uid})"/>
  <ellipse cx="{cx}" cy="{cy}" rx="{rx}" ry="{ry}" stroke="{fill_ink}" stroke-width="{stroke}" fill="none"/>"""


def svg(width, height, body):
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" '
        f'height="{height}" viewBox="0 0 {width} {height}" fill="none">\n'
        f"{body}\n</svg>\n"
    )


def render(body_svg, out_png, width, height):
    src = TMP / (out_png.stem + ".svg")
    src.write_text(body_svg, encoding="utf-8")
    out_png.parent.mkdir(parents=True, exist_ok=True)
    cmd = [str(RESVG), str(src), str(out_png),
           "--use-font-file", str(WORDMARK_FONT),
           "--use-font-file", str(TEXT_FONT),
           "-w", str(width), "-h", str(height), "--background", BLUE]
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        sys.exit(f"ECHEC {out_png.name} : {r.stderr.strip()[:300]}")
    return out_png


def flatten(png):
    """Sans canal alpha : exige pour l'image de presentation (PNG 24 bits)."""
    im = Image.open(png).convert("RGBA")
    flat = Image.new("RGB", im.size, BLUE_RGB)
    flat.paste(im, mask=im.split()[3])
    flat.save(png, "PNG", optimize=True)


def ink_bbox(png, top=0, bottom=None):
    im = Image.open(png).convert("RGB")
    if bottom is not None:
        im = im.crop((0, top, im.width, bottom))
    bg = Image.new("RGB", im.size, BLUE_RGB)
    mask = ImageChops.difference(im, bg).convert("L").point(
        lambda v: 255 if v > 12 else 0)
    return mask.getbbox()


made = []


def note(path):
    made.append(path)
    print("  %-60s %4d Ko" % (path.relative_to(REPO), path.stat().st_size // 1024))


# ---------------------------------------------------------------------
# Icone : carre plein, sans arrondi. Google Play applique son propre
# masque ; un rayon dans la source produirait un double arrondi.
# ---------------------------------------------------------------------
print("\n[1] Icone 512")
icon = render(
    svg(512, 512, f'  <rect width="512" height="512" fill="{BLUE}"/>\n'
        + egg(256, 256, 255.8976, "rgba(255,255,255,0.2)", WHITE, 1)),
    OUT / "icon-512.png", 512, 512)
note(icon)

# ---------------------------------------------------------------------
# Image de presentation : lockup horizontal blanc, accroche en dessous.
# Google peut y superposer un bouton de lecture : tout tient au centre.
# ---------------------------------------------------------------------
print("\n[2] Image de presentation 1024 x 500")
MH = 112.0
GAP = 0.4 * MH
FS = 40.0 / 70.0 * MH
BASE = 13.0 / 70.0 * MH
MARK_W = MH * SHAPE_RATIO
LOCKUP_CY = 178.0
TAG_FS = 38
TAG_Y1 = 318
TAG_LEAD = 54


def feature(lines, x0):
    l1, l2 = lines
    return svg(
        1024, 500,
        f'  <rect width="1024" height="500" fill="{BLUE}"/>\n'
        + egg(x0 + MARK_W / 2, LOCKUP_CY, MH, "rgba(255,255,255,0.18)", WHITE, 2)
        + f'\n  <text x="{x0 + MARK_W + GAP}" y="{LOCKUP_CY + BASE}" '
          f'font-family="Plus Jakarta Sans" font-size="{FS}" font-weight="800" '
          f'letter-spacing="{-0.03 * FS}" fill="{WHITE}">Wousson</text>'
        + f'\n  <text x="512" y="{TAG_Y1}" text-anchor="middle" font-family="Inter" '
          f'font-size="{TAG_FS}" font-weight="600" fill="{WHITE}">{l1}</text>'
        + f'\n  <text x="512" y="{TAG_Y1 + TAG_LEAD}" text-anchor="middle" font-family="Inter" '
          f'font-size="{TAG_FS}" font-weight="600" fill="{WHITE}">{l2}</text>')


for locale, lines in TAGLINE.items():
    out = OUT / locale / "feature-graphic.png"
    # Le lockup se centre sur son encre mesuree, pas sur une largeur devinee.
    x0, shift = 0.0, 0.0
    for _ in range(4):
        render(feature(lines, x0), out, 1024, 500)
        left, _, right, _ = ink_bbox(out, 100, 250)
        shift = 512 - (left + right) / 2
        if abs(shift) < 1:
            break
        x0 += shift
    flatten(out)
    l, t, r, b = ink_bbox(out)
    if l < 48 or r > 1024 - 48:
        sys.exit(f"ECHEC {locale} : accroche trop large ({l}-{r} px)")
    note(out)
    print("      centrage %.1f px, encre %d-%d x %d-%d" % (shift, l, r, t, b))

# ---------------------------------------------------------------------
# Captures habillees : legende en haut, capture brute dessous, coins
# arrondis. 1080 x 1920, le format 9:16 que Google Play met en avant.
# ---------------------------------------------------------------------
print("\n[3] Captures 1080 x 1920")
W, H = 1080, 1920
CAPTION_FONT = ImageFont.truetype(str(TEXT_FONT), 64)
CAPTION_TOP = 110
SHOT_TOP = 360
SHOT_BOTTOM = 70
SHOT_MARGIN = 90
SHOT_RADIUS = 36

for locale, captions in CAPTIONS.items():
    src_dir = CAPTURES / locale
    for name, caption in captions.items():
        raw = next((p for p in (src_dir / f"{name}.png", src_dir / f"{name}.jpg")
                    if p.exists()), None)
        if raw is None:
            print(f"  (absente) captures/{locale}/{name}.png")
            continue
        canvas = Image.new("RGB", (W, H), BLUE_RGB)
        draw = ImageDraw.Draw(canvas)
        draw.multiline_text((W / 2, CAPTION_TOP), caption, font=CAPTION_FONT,
                            fill=WHITE, anchor="ma", align="center", spacing=18)
        shot = Image.open(raw).convert("RGB")
        # L'ecran entier tient dans le cadre, barre de navigation comprise.
        scale = min((W - 2 * SHOT_MARGIN) / shot.width,
                    (H - SHOT_TOP - SHOT_BOTTOM) / shot.height)
        width, height = round(shot.width * scale), round(shot.height * scale)
        shot = shot.resize((width, height), Image.LANCZOS)
        mask = Image.new("L", shot.size, 0)
        ImageDraw.Draw(mask).rounded_rectangle(
            (0, 0, width - 1, height - 1), SHOT_RADIUS, fill=255)
        canvas.paste(shot, ((W - width) // 2, SHOT_TOP), mask)
        out = OUT / locale / "phone" / f"{name}.png"
        out.parent.mkdir(parents=True, exist_ok=True)
        canvas.save(out, "PNG", optimize=True)
        note(out)

print(f"\n{len(made)} fichiers generes.")
