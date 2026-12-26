"""Generates the poker chip textures, the dealer button, chip sounds and the app icons.
Usage: python tools/make_chips.py      (needs Pillow and numpy)"""
import math, os, wave
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
ROOT = os.path.join(os.path.dirname(__file__), "..", "assets"); OUT = os.path.join(ROOT, "chips"); os.makedirs(OUT, exist_ok=True)
FONT = os.environ.get("CARD_FONT", "C:/Windows/Fonts/georgiab.ttf")
CREAM, GOLD = (246, 240, 226), (226, 172, 58)
CHIPS = {1: (205, 205, 200), 5: (222, 120, 60), 10: (40, 92, 170), 50: (176, 26, 36), 100: (28, 28, 34), 500: (104, 44, 140), 1000: (206, 160, 40), 5000: (24, 120, 84)}

def cap(col, text, n=512, plain=False):
    k = 2; N = n * k; im = Image.new("RGB", (N, N), col); d = ImageDraw.Draw(im); c = N / 2
    ring = lambda r, **a: d.ellipse([c - r * c, c - r * c, c + r * c, c + r * c], **a)
    if not plain:
        for i in range(8):
            a = i * 45; d.pieslice([0, 0, N, N], a - 9, a + 9, fill=CREAM)
        ring(.74, fill=col); ring(.70, outline=CREAM, width=int(.012 * N))
        for i in range(24):
            a = math.radians(i * 15); x, y = c + math.cos(a) * .63 * c, c + math.sin(a) * .63 * c; r = .022 * N
            d.polygon([(x, y - r), (x + r, y), (x, y + r), (x - r, y)], fill=GOLD if col != CHIPS[1000] else CREAM)
        ring(.54, fill=CREAM, outline=GOLD, width=int(.01 * N))
    ink = (30, 24, 26); size = int(N * (.3 if len(text) < 3 else .235 if len(text) == 3 else .18)) if not plain else int(N * .5)
    d.text((c, c), text, font=ImageFont.truetype(FONT, size), fill=ink, anchor="mm")
    return im.resize((n, n), Image.LANCZOS)

def sheet(col, text, plain=False):
    """Unwrap of a Godot cylinder: the side on the top half, both caps below."""
    im = Image.new("RGB", (1024, 1024), col); d = ImageDraw.Draw(im)
    if not plain:
        for i in range(8): x = i * 128; d.rectangle([x - 26 + 64, 0, x + 26 + 64, 511], fill=CREAM)
    for y0, y1 in ((0, 40), (471, 511)): d.rectangle([0, y0, 1023, y1], fill=tuple(int(v * .6) for v in col))
    f = cap(col, text, plain=plain); im.paste(f, (0, 512)); im.paste(f, (512, 512)); return im
for v, c in CHIPS.items(): sheet(c, str(v)).save(os.path.join(OUT, "chip_%d.png" % v), optimize=True)
sheet((250, 248, 240), "D", True).save(os.path.join(OUT, "dealer.png"), optimize=True)

SR = 44100; rng = np.random.default_rng(3)
def save(name, x, peak):
    x = x / np.abs(x).max() * peak
    with wave.open(os.path.join(ROOT, "audio", name + ".wav"), "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes())
def click(f):
    n = int(.09 * SR); t = np.arange(n) / SR
    x = sum(a * np.sin(2 * np.pi * f * m * t + rng.uniform(0, 6)) * np.exp(-t / d) for m, a, d in ((1, 1, .014), (1.52, .8, .010), (2.37, .6, .007), (3.9, .35, .004)))
    return x + rng.standard_normal(n) * np.exp(-t / .0015) * .7
def run(times, t):
    x = np.zeros(int(t * SR))
    for at, g in times: c = click(rng.uniform(2300, 3300)) * g; i = int(at * SR); x[i:i + len(c)] += c[:len(x) - i]
    return x
save("chip", run([(0, 1), (.045, .7), (.085, .45)], .22), .55)
save("chips", run([(i * .038 + rng.uniform(0, .015), rng.uniform(.4, 1)) for i in range(16)], .8), .6)
n = int(.1 * SR); t = np.arange(n) / SR; k = np.sin(2 * np.pi * 150 * t) * np.exp(-t / .016) + rng.standard_normal(n) * np.exp(-t / .002) * .35
x = np.zeros(int(.3 * SR)); x[:n] += k; i = int(.13 * SR); x[i:i + n] += k * .8; save("knock", x, .6)

def art(size, bg=True):
    N = 1024; im = Image.new("RGBA", (N, N), (0, 0, 0, 0)); d = ImageDraw.Draw(im)
    if bg: d.rounded_rectangle([0, 0, N - 1, N - 1], 190, fill=(16, 84, 56))
    s = .8 if bg else .62
    for nme, a, dx in (("s01", 14, -150), ("h13", -12, 150)):
        c = Image.open(os.path.join(ROOT, "cards", "big", nme + ".png")).convert("RGBA").resize((int(500 * s), int(700 * s)), Image.LANCZOS)
        m = Image.new("L", c.size, 0); ImageDraw.Draw(m).rounded_rectangle([0, 0, c.width - 1, c.height - 1], int(34 * s), fill=255); c.putalpha(m)
        c = c.rotate(a, expand=True, resample=Image.BICUBIC); im.alpha_composite(c, (int(512 + dx * s / .8 - c.width / 2), int((440 if bg else 465) - c.height / 2)))
    r = int(400 * s / .8); f = cap(CHIPS[50], "A", 512).resize((r, r), Image.LANCZOS).convert("RGBA"); m = Image.new("L", (r * 2, r * 2), 0); ImageDraw.Draw(m).ellipse([4, 4, 2 * r - 5, 2 * r - 5], fill=255); f.putalpha(m.resize((r, r), Image.LANCZOS))
    im.alpha_composite(f, (512 - r // 2, int((785 if bg else 690) - r / 2))); return im.resize((size, size), Image.LANCZOS)
ic = art(512); ic.save(os.path.join(ROOT, "icon.png")); ic.save(os.path.join(ROOT, "icon.ico"), sizes=[(16,16),(32,32),(48,48),(64,64),(128,128),(256,256)])
A = os.path.join(ROOT, "android"); os.makedirs(A, exist_ok=True)
art(192).save(os.path.join(A, "main.png")); art(432, False).save(os.path.join(A, "foreground.png")); Image.new("RGBA", (432, 432), (16, 84, 56, 255)).save(os.path.join(A, "background.png"))
