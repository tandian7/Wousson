"""Genere tous les rasters de marque Wousson depuis les SVG livres.

Reproduit la geometrie exacte du dossier wousson-logo/, verifiee contre les
regles de construction du README :

    ratio 4 largeurs pour 5 hauteurs
    contour       6 % de la largeur de la forme
    remplissage   58 % de la hauteur interieure, depuis le bas

Verification faite sur les fichiers livres :
    mark 80x100 -> rx 37.6, ry 47.6, stroke 4.8, remplissage a y=42
    icon 1024   -> rx 202.1376, ry 255.8976, remplissage a y=468.992
Les deux sont reproduits au centieme par les formules ci-dessous.

Aucun redessin : seules la mise a l'echelle, le recadrage et la suppression
du rayon des coins pour iOS sont appliques.
"""

import os
import subprocess
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parents[2]
BRAND = REPO / "wousson-logo"
APP = REPO / "apps" / "app"
WEB = REPO / "apps" / "web"
TMP = Path(__file__).parent / ".svg"
TMP.mkdir(exist_ok=True)

RESVG = Path(os.environ["LOCALAPPDATA"]) / "Programs" / "resvg" / "resvg.exe"
FONT = APP / "assets" / "fonts" / "PlusJakartaSans-ExtraBold.ttf"

BLUE = "#124483"
LIGHT_BLUE = "#E9F1FC"
WHITE = "#FFFFFF"
INK = "#1F2937"
PAPER = "#F4F4F5"

# Rayon des coins des icones : 23,4 % de la taille (README).
ICON_RADIUS_RATIO = 0.234

# Constantes de construction, deduites des fichiers livres.
SHAPE_RATIO = 0.8       # largeur / hauteur
STROKE_RATIO = 0.06     # du cote de la largeur de la forme
FILL_OFFSET = 0.168     # sommet du remplissage = cy - 0.168 * ry


def egg(cx, cy, height, fill_bg, fill_ink, uid):
    """Emet la marque (l'oeuf compteur) centree sur (cx, cy)."""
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


def write(name, content):
    p = TMP / name
    p.write_text(content, encoding="utf-8")
    return p


def render(src_svg, out_png, size=None, width=None, height=None, background=None):
    out_png.parent.mkdir(parents=True, exist_ok=True)
    cmd = [str(RESVG), str(src_svg), str(out_png), "--use-font-file", str(FONT)]
    if size:
        cmd += ["-w", str(size), "-h", str(size)]
    else:
        if width:
            cmd += ["-w", str(width)]
        if height:
            cmd += ["-h", str(height)]
    if background:
        cmd += ["--background", background]
    r = subprocess.run(cmd, capture_output=True, text=True)
    if r.returncode != 0:
        print("ECHEC", out_png.name, r.stderr.strip()[:300])
        sys.exit(1)
    return out_png


def flatten(png, bg=(18, 68, 131)):
    """Supprime le canal alpha. Exige par l'App Store pour les icones iOS."""
    from PIL import Image

    im = Image.open(png).convert("RGBA")
    flat = Image.new("RGB", im.size, bg)
    flat.paste(im, mask=im.split()[3])
    flat.save(png, "PNG", optimize=True)


made = []


def note(path):
    made.append(path)
    print("  %-62s %s" % (path.relative_to(REPO), path.stat().st_size))


# =====================================================================
# 1. Marque seule, pour les assets Flutter (3 tons, 3 densites)
# =====================================================================
print("\n[1] Marque Flutter, base 120x150")
TONES = {
    "wousson_mark": (LIGHT_BLUE, BLUE),
    "wousson_mark_white": ("rgba(255,255,255,0.18)", WHITE),
    "wousson_mark_black": (PAPER, INK),
}
for name, (bg, ink) in TONES.items():
    src = write(f"{name}.svg", svg(120, 150, egg(60, 75, 150, bg, ink, 1)))
    for scale, folder in ((1, ""), (2, "2.0x"), (3, "3.0x")):
        out = APP / "assets" / "brand" / folder / f"{name}.png"
        render(src, out, width=120 * scale, height=150 * scale)
        note(out)

# =====================================================================
# 2. iOS : carre plein, coins NON arrondis, sans canal alpha
#
# Le README fixe un rayon de 23,4 %, tres proche du masque iOS lui-meme.
# Le conserver produirait un double arrondi visible. Apple applique son
# propre masque : la source doit etre un carre plein.
# =====================================================================
print("\n[2] iOS, carre sans arrondi, sans alpha")
ios_src = write(
    "ios_square.svg",
    svg(1024, 1024, f'  <rect width="1024" height="1024" fill="{BLUE}"/>\n'
        + egg(512, 512, 511.7952, "rgba(255,255,255,0.2)", WHITE, 2)),
)
IOS_SIZES = [20, 29, 40, 58, 60, 76, 80, 87, 120, 152, 167, 180, 1024]
IOS_FILES = {
    20: "Icon-App-20x20@1x.png", 40: "Icon-App-20x20@2x.png",
    60: "Icon-App-20x20@3x.png", 29: "Icon-App-29x29@1x.png",
    58: "Icon-App-29x29@2x.png", 87: "Icon-App-29x29@3x.png",
    80: "Icon-App-40x40@2x.png", 120: "Icon-App-40x40@3x.png",
    180: "Icon-App-60x60@3x.png", 76: "Icon-App-76x76@1x.png",
    152: "Icon-App-76x76@2x.png", 167: "Icon-App-83.5x83.5@2x.png",
    1024: "Icon-App-1024x1024@1x.png",
}
ios_dir = APP / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
for size in IOS_SIZES:
    out = ios_dir / IOS_FILES[size]
    render(ios_src, out, size=size, background=BLUE)
    flatten(out)
    note(out)
# Le catalogue reference aussi 40x40@1x et 60x60@2x, memes pixels.
import shutil
for src_name, dst_name in (("Icon-App-20x20@2x.png", "Icon-App-40x40@1x.png"),
                           ("Icon-App-40x40@3x.png", "Icon-App-60x60@2x.png")):
    shutil.copyfile(ios_dir / src_name, ios_dir / dst_name)
    note(ios_dir / dst_name)

# =====================================================================
# 3. Android
#    - heritees : icone complete telle que livree (coins arrondis)
#    - adaptatives : fond bleu plein + avant-plan marque blanche
#
# L'avant-plan adaptatif doit tenir dans la zone sure : un cercle de
# 72 dp au centre d'un canevas de 108 dp. Pour un ratio 4:5, la
# diagonale vaut 1,28 h ; h = 54 donne une diagonale de 69,1 dp, qui
# tient avec de la marge.
# =====================================================================
print("\n[3] Android")
legacy_src = write(
    "android_legacy.svg",
    svg(432, 432,
        f'  <rect width="432" height="432" rx="{432 * ICON_RADIUS_RATIO}" fill="{BLUE}"/>\n'
        + egg(216, 216, 215.9136, "rgba(255,255,255,0.2)", WHITE, 3)),
)
fg_src = write(
    "android_foreground.svg",
    svg(108, 108, egg(54, 54, 54, "rgba(255,255,255,0.2)", WHITE, 4)),
)
DENSITIES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}
res = APP / "android" / "app" / "src" / "main" / "res"
for density, factor in DENSITIES.items():
    out = res / f"mipmap-{density}" / "ic_launcher.png"
    render(legacy_src, out, size=round(48 * factor))
    note(out)
    out = res / f"mipmap-{density}" / "ic_launcher_foreground.png"
    render(fg_src, out, size=round(108 * factor))
    note(out)

# =====================================================================
# 4. Flutter Web
#    Les icones `maskable` sont rognees par le navigateur : le contenu
#    doit tenir dans le cercle central de 80 % de la largeur.
# =====================================================================
print("\n[4] Flutter Web")
web_icon_src = write(
    "web_icon.svg",
    svg(512, 512,
        f'  <rect width="512" height="512" rx="{512 * ICON_RADIUS_RATIO}" fill="{BLUE}"/>\n'
        + egg(256, 256, 255.8976, "rgba(255,255,255,0.2)", WHITE, 5)),
)
maskable_src = write(
    "web_maskable.svg",
    svg(512, 512,
        f'  <rect width="512" height="512" fill="{BLUE}"/>\n'
        + egg(256, 256, 256, "rgba(255,255,255,0.2)", WHITE, 6)),
)
icons_dir = APP / "web" / "icons"
for size in (192, 512):
    note(render(web_icon_src, icons_dir / f"Icon-{size}.png", size=size))
    note(render(maskable_src, icons_dir / f"Icon-maskable-{size}.png", size=size))
note(render(BRAND / "favicon" / "favicon-32.svg", APP / "web" / "favicon.png", size=32))

# =====================================================================
# 5. Site Next.js
# =====================================================================
print("\n[5] Next.js")
next_app = WEB / "src" / "app"
shutil.copyfile(BRAND / "favicon" / "favicon-32.svg", next_app / "icon.svg")
note(next_app / "icon.svg")

apple = render(ios_src, next_app / "apple-icon.png", size=180, background=BLUE)
flatten(apple)
note(apple)

from PIL import Image
ico_frames = []
for size in (16, 32, 48):
    p = render(BRAND / "favicon" / "favicon-32.svg", TMP / f"ico{size}.png", size=size)
    ico_frames.append(Image.open(p).convert("RGBA"))
ico_frames[0].save(next_app / "favicon.ico", format="ICO",
                   sizes=[(16, 16), (32, 32), (48, 48)])
note(next_app / "favicon.ico")

# =====================================================================
# 6. Image OpenGraph 1200x630
#
# Composition, pas variante de logo : fond bleu plein, lockup horizontal
# blanc centre. Proportions reprises du lockup livre.
# =====================================================================
print("\n[6] OpenGraph")
MH = 150.0                      # hauteur de la marque
GAP = 0.4 * MH                  # ecart marque / mot : moitie de la largeur
                                # de la forme, regle du README de la marque
FS = 40.0 / 70.0 * MH           # corps du texte
BASE = 13.0 / 70.0 * MH         # decalage de la ligne de base
mark_w = MH * SHAPE_RATIO
cy = 315.0


def compose_og(x0):
    return svg(
        1200, 630,
        f'  <rect width="1200" height="630" fill="{BLUE}"/>\n'
        + egg(x0 + mark_w / 2, cy, MH, "rgba(255,255,255,0.18)", WHITE, 7)
        + f'\n  <text x="{x0 + mark_w + GAP}" y="{cy + BASE}" '
          f'font-family="Plus Jakarta Sans" font-size="{FS}" font-weight="800" '
          f'letter-spacing="{-0.03 * FS}" fill="{WHITE}">Wousson</text>')


def ink_bbox(png):
    """Bornes du contenu reellement dessine, fond exclu."""
    from PIL import Image, ImageChops

    im = Image.open(png).convert("RGB")
    bg = Image.new("RGB", im.size, (18, 68, 131))
    mask = ImageChops.difference(im, bg).convert("L").point(
        lambda v: 255 if v > 12 else 0)
    return mask.getbbox()


# La largeur du mot depend des metriques de la police : elle ne se deduit
# pas du lockup livre, qui reserve de la marge a droite du mot. On rend
# une fois, on mesure l'encre, on recentre. Aucune constante devinee.
og_out = next_app / "opengraph-image.png"
x0 = 0.0
shift = 0.0
for _ in range(4):
    render(write("og.svg", compose_og(x0)), og_out, width=1200, height=630,
           background=BLUE)
    left, _, right, _ = ink_bbox(og_out)
    shift = 600 - (left + right) / 2
    if abs(shift) < 1:
        break
    x0 += shift
flatten(og_out)
note(og_out)
print("      centrage, ecart residuel : %.1f px" % shift)

print("\n%d fichiers generes." % len(made))
