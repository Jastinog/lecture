"""Bhaktividya app icon: the ISKCON lotus mark glowing in saffron on the app's warm dark.

GRAD=warm python3 ios/AppStore/icon.py ios/Sources/Assets.xcassets/AppIcon.appiconset
Writes AppIcon.png (opaque, 1024), AppIcon-dark.png (transparent backdrop) and AppIcon-tinted.png (greyscale).
Rendered at 2048 and reduced, so line edges stay clean.
"""
import sys, os
import numpy as np
from PIL import Image, ImageFilter

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
SRC = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "Sources", "Assets.xcassets", "IskconLogo.imageset", "iskcon_logo.png")
S = 2048

# ---- the mark: lotus and tilak only, a touch bolder ----
a = np.asarray(Image.open(SRC).convert("RGBA"))[..., 3][:655].copy()
a[600:, 860:] = 0
ys, xs = np.where(a > 10)
mark = Image.fromarray(a[ys.min():ys.max() + 1, xs.min():xs.max() + 1])
W = int(S * 0.72); H = int(mark.height * W / mark.width)
mark = mark.resize((W, H), Image.LANCZOS)
mark = mark.filter(ImageFilter.MaxFilter(9))
canvas = Image.new("L", (S, S), 0)
cy = 0.47
canvas.paste(mark, ((S - W) // 2, int(S * cy - H / 2)))
M = np.asarray(canvas).astype(np.float32) / 255

def blur(x, r):
    im = Image.fromarray((np.clip(x, 0, 1) * 255).astype(np.uint8))
    return np.asarray(im.filter(ImageFilter.GaussianBlur(r))).astype(np.float32) / 255

def screen(base, add):
    return 1 - (1 - base) * (1 - np.clip(add, 0, 1))

# inner core of each line: an eroded copy, so the strokes read like lit tubes
core = np.asarray(canvas.filter(ImageFilter.MinFilter(11)).filter(ImageFilter.GaussianBlur(2.2))).astype(np.float32) / 255

yy, xx = np.mgrid[0:S, 0:S].astype(np.float32) / S

def glow_layers():
    g = np.zeros((S, S, 3), np.float32)
    for r, k, col in [(150, 0.20, (0.95, 0.42, 0.12)),    # wide warm air
                      (55, 0.22, (1.0, 0.58, 0.24))]:
        g = screen(g, blur(M, r)[..., None] * np.array(col) * k)
    return g

def line_colour():
    top, bot = np.array([1.0, 0.86, 0.62]), np.array([0.98, 0.68, 0.38])
    t = np.clip((yy - (cy - 0.2)) / 0.4, 0, 1)[..., None]
    c = top * (1 - t) + bot * t
    # the light warms toward the base of the lotus
    c = c * (0.94 + 0.06 * (yy[..., None] - cy) * 4)
    return np.clip(c, 0, 1)

GRADS = {
    "warm":   ((0.235, 0.145, 0.085), (0.045, 0.034, 0.03)),
    "plum":   ((0.215, 0.115, 0.19), (0.045, 0.032, 0.05)),
    "indigo": ((0.13, 0.135, 0.27), (0.035, 0.035, 0.07)),
}
GRAD = os.environ.get("GRAD", "warm")

def backdrop():
    top, bottom = (np.array(c) for c in GRADS[GRAD])
    t = np.clip((yy - 0.0) / 1.0, 0, 1) ** 0.9                      # gentle top-to-bottom
    bg = top * (1 - t[..., None]) + bottom * t[..., None]
    lift = np.clip(1 - np.sqrt(((xx - 0.5) / 0.6) ** 2 + ((yy - cy) / 0.6) ** 2), 0, 1) ** 2
    bg = bg + lift[..., None] * np.array([0.06, 0.035, 0.02])          # warm light behind the mark
    v = np.clip(np.sqrt(((xx - 0.5) / 0.72) ** 2 + ((yy - 0.5) / 0.72) ** 2) - 0.55, 0, 1)
    return bg * (1 - 0.5 * v[..., None])

def compose(transparent=False):
    glow = glow_layers()
    lines = line_colour()
    if transparent:
        rgb = screen(np.zeros((S, S, 3), np.float32), glow)
        rgb = rgb * (1 - M[..., None]) + lines * M[..., None]
        alpha = np.clip(np.maximum(M, rgb.max(axis=2) * 1.15), 0, 1)
        rgb = np.where(alpha[..., None] > 1e-4, rgb / np.maximum(alpha[..., None], 1e-4), 0)
        return np.dstack([np.clip(rgb, 0, 1), alpha])
    rgb = screen(backdrop(), glow)
    rgb = rgb * (1 - M[..., None]) + lines * M[..., None]
    # a little film grain against banding in the dark gradient
    rng = np.random.default_rng(3)
    rgb = rgb + (rng.random((S, S, 1)).astype(np.float32) - 0.5) / 255 * 2.0
    return np.clip(rgb, 0, 1)

def save(arr, name, mode):
    im = Image.fromarray((arr * 255 + 0.5).astype(np.uint8))
    im = im.resize((1024, 1024), Image.LANCZOS)
    if mode == "RGB":
        im = im.filter(ImageFilter.UnsharpMask(radius=0.8, percent=40, threshold=1))
    im.save(os.path.join(OUT, name), optimize=True)

save(compose(), "AppIcon.png", "RGB")
dark = compose(transparent=True)
save(dark, "AppIcon-dark.png", "RGBA")
g = dark[..., :3] @ np.array([0.2126, 0.7152, 0.0722]) if False else (0.2126 * dark[..., 0] + 0.7152 * dark[..., 1] + 0.0722 * dark[..., 2])
tint = np.dstack([g, g, g, dark[..., 3]])
save(np.clip(tint, 0, 1), "AppIcon-tinted.png", "RGBA")
print("ok")
