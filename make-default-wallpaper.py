import math
import random
from PIL import Image

W, H = 1280, 800
img = Image.new("RGB", (W, H))
px = img.load()

# Star placement, as fractions of the picture.
SCX, SCY, SR = 0.70, 0.36, 0.11
CX, CY = SCX * W, SCY * H
RR = SR * W


def mix(a, b, t):
    t = max(0.0, min(1.0, t))
    return (a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t)


top = (0x08, 0x0C, 0x1C)
mid = (0x0D, 0x16, 0x33)
bot = (0x03, 0x05, 0x0C)
teal = (0x27, 0x8F, 0xA8)
violet = (0x6F, 0x55, 0xBB)
warm = (0x1D, 0x33, 0x66)

for y in range(H):
    v = y / (H - 1)
    base = mix(top, mid, v * 2.0) if v < 0.5 else mix(mid, bot, (v - 0.5) * 2.0)
    for x in range(W):
        u = x / (W - 1)

        # Broad glow bottom left.
        dx = (u - 0.10) * 1.0
        dy = (v - 0.92) * 0.62
        d = math.sqrt(dx * dx + dy * dy)
        g1 = math.exp(-(d * d) / 0.085)

        # Broad glow top right.
        dx = (u - 0.94) * 1.0
        dy = (v - 0.05) * 0.62
        d = math.sqrt(dx * dx + dy * dy)
        g2 = math.exp(-(d * d) / 0.055)

        # Soft diagonal ribbon across the middle.
        t = u * 0.75 + v * 0.35
        ribbon = math.exp(-((t - 0.62) ** 2) / 0.02) * (0.55 + 0.45 * math.sin(u * 7.0 + v * 2.0))

        r = base[0] + teal[0] * g1 * 0.55 + violet[0] * g2 * 0.60 + warm[0] * ribbon * 0.35
        g = base[1] + teal[1] * g1 * 0.55 + violet[1] * g2 * 0.60 + warm[1] * ribbon * 0.35
        b = base[2] + teal[2] * g1 * 0.55 + violet[2] * g2 * 0.60 + warm[2] * ribbon * 0.35

        # Northstar mark, with a soft halo.
        nx = (x - CX) / RR
        ny = (y - CY) / RR
        f = math.sqrt(abs(nx)) + math.sqrt(abs(ny))
        core = max(0.0, min(1.0, (1.02 - f) / 0.03))
        halo = math.exp(-((f - 1.0) ** 2) / 0.004) * 0.22
        a = core * 0.96 + halo
        r = r * (1 - a) + 244 * a
        g = g * (1 - a) + 248 * a
        b = b * (1 - a) + 255 * a

        # Vignette.
        vr = math.sqrt(((u - 0.5) * 1.55) ** 2 + ((v - 0.5) * 1.55) ** 2)
        k = 1.0 - 0.42 * max(0.0, min(1.0, vr)) ** 2
        r *= k
        g *= k
        b *= k

        px[x, y] = (
            max(0, min(255, int(r))),
            max(0, min(255, int(g))),
            max(0, min(255, int(b))),
        )

# A quiet starfield, brighter near the top.
random.seed(7)
for _ in range(160):
    sx = random.uniform(0, W - 1)
    sy = random.uniform(0, H * 0.72)
    peak = random.uniform(18, 70) * (1.0 - sy / H)
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            xx, yy = int(sx) + ox, int(sy) + oy
            if 0 <= xx < W and 0 <= yy < H:
                w = 1.0 if (ox == 0 and oy == 0) else 0.35
                r, g, b = px[xx, yy]
                add = peak * w
                px[xx, yy] = (
                    min(255, int(r + add)),
                    min(255, int(g + add)),
                    min(255, int(b + add * 1.05)),
                )

big = img.resize((2560, 1600), Image.LANCZOS)
big.save("wallpapers/northstar-default.jpg", quality=92, optimize=True, progressive=True)
print("written wallpapers/northstar-default.jpg")
