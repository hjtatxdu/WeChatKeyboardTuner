"""生成「微信键盘调整」内置常用图标与键盘背景素材"""
from pathlib import Path
import math
import random
from PIL import Image, ImageDraw, ImageFilter

OUT = Path(__file__).resolve().parent.parent / "App" / "BuiltinAssets"
OUT.mkdir(parents=True, exist_ok=True)
S = 4  # 超采样倍数


def lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(len(a)))


def gradient(size, top, bottom):
    w, h = size
    img = Image.new("RGB", (w, h))
    px = img.load()
    for y in range(h):
        c = lerp(top, bottom, y / max(1, h - 1))
        for x in range(w):
            px[x, y] = c
    return img


def save_alpha(img, name, size):
    img = img.resize(size, Image.Resampling.LANCZOS)
    img.save(OUT / name, "PNG", optimize=True)
    print("generated", name, img.size)


def save_rgb(img, name, size):
    img = img.resize(size, Image.Resampling.LANCZOS).convert("RGB")
    img.save(OUT / name, "PNG", optimize=True)
    print("generated", name, img.size)


# ---------- 图标 180x180 ----------
def icon_wechat():
    n = 180 * S
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    m = 8 * S
    d.ellipse((m, m, n - m, n - m), fill=(7, 193, 96, 255))
    # 白色键盘托盘
    d.rounded_rectangle((30 * S, 52 * S, 150 * S, 128 * S), radius=18 * S, fill=(255, 255, 255, 255))
    for r, y in enumerate([66, 84, 102]):
        for c in range(6):
            x = 42 + c * 18
            if r == 2 and c in (0, 5):
                continue
            d.rounded_rectangle((x * S, y * S, (x + 12) * S, (y + 11) * S),
                                radius=3 * S, fill=(210, 228, 218, 255))
    d.rounded_rectangle((42 * S, 110 * S, 108 * S, 120 * S), radius=4 * S, fill=(7, 193, 96, 255))
    save_alpha(img, "builtin_icon_wechat.png", (180, 180))


def icon_cat():
    n = 180 * S
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    # 耳朵
    d.polygon([(34*S, 78*S), (44*S, 26*S), (78*S, 56*S)], fill=(255, 250, 240, 255))
    d.polygon([(146*S, 78*S), (136*S, 26*S), (102*S, 56*S)], fill=(255, 250, 240, 255))
    d.polygon([(44*S, 68*S), (49*S, 40*S), (70*S, 58*S)], fill=(255, 183, 193, 255))
    d.polygon([(136*S, 68*S), (131*S, 40*S), (110*S, 58*S)], fill=(255, 183, 193, 255))
    # 脸
    d.ellipse((26*S, 48*S, 154*S, 156*S), fill=(255, 250, 240, 255))
    d.ellipse((62*S, 88*S, 72*S, 100*S), fill=(55, 48, 52, 255))
    d.ellipse((108*S, 88*S, 118*S, 100*S), fill=(55, 48, 52, 255))
    d.polygon([(84*S, 108*S), (96*S, 108*S), (90*S, 115*S)], fill=(255, 138, 158, 255))
    d.arc((76*S, 110*S, 90*S, 122*S), 0, 180, fill=(55, 48, 52, 255), width=2*S)
    d.arc((90*S, 110*S, 104*S, 122*S), 0, 180, fill=(55, 48, 52, 255), width=2*S)
    for dx in (-26, 0, 26):
        d.line((90*S + dx*S, 116*S, 90*S + dx*S, 130*S), fill=(150, 140, 140, 255), width=2*S)
    save_alpha(img, "builtin_icon_cat.png", (180, 180))


def icon_star():
    n = 180 * S
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    pts = []
    for i in range(10):
        ang = -math.pi / 2 + i * math.pi / 5
        r = (70 if i % 2 == 0 else 32) * S
        pts.append((90*S + r * math.cos(ang), 92*S + r * math.sin(ang)))
    d.polygon(pts, fill=(255, 204, 0, 255), outline=(230, 160, 0, 255), width=3*S)
    d.ellipse((70*S, 74*S, 82*S, 86*S), fill=(90, 60, 10, 255))
    d.ellipse((98*S, 74*S, 110*S, 86*S), fill=(90, 60, 10, 255))
    d.arc((78*S, 90*S, 102*S, 108*S), 15, 165, fill=(90, 60, 10, 255), width=3*S)
    save_alpha(img, "builtin_icon_star.png", (180, 180))


def icon_heart():
    n = 180 * S
    img = Image.new("RGBA", (n, n), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse((28*S, 38*S, 98*S, 108*S), fill=(255, 82, 128, 255))
    d.ellipse((82*S, 38*S, 152*S, 108*S), fill=(255, 82, 128, 255))
    d.polygon([(30*S, 80*S), (150*S, 80*S), (90*S, 154*S)], fill=(255, 82, 128, 255))
    d.ellipse((48*S, 52*S, 66*S, 70*S), fill=(255, 185, 205, 200))
    save_alpha(img, "builtin_icon_heart.png", (180, 180))


# ---------- 背景 828x358 ----------
def glow(base, center, radius, color, strength=0.55):
    w, h = base.size
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for i in range(6, 0, -1):
        r = radius * i / 6
        a = int(255 * strength / (i * 1.1))
        d.ellipse((center[0] - r, center[1] - r, center[0] + r, center[1] + r),
                  fill=(*color, a))
    layer = layer.filter(ImageFilter.GaussianBlur(radius * 0.25))
    return Image.alpha_composite(base.convert("RGBA"), layer)


def bg_mist():
    nw, nh = 828 * S, 358 * S
    img = gradient((nw, nh), (218, 234, 248), (196, 218, 238))
    img = glow(img, (nw * 0.22, nh * 0.28), nh * 0.6, (255, 255, 255), 0.65)
    img = glow(img, (nw * 0.82, nh * 0.75), nh * 0.7, (130, 190, 240), 0.45)
    save_rgb(img, "builtin_bg_mist.png", (828, 358))


def bg_sakura():
    nw, nh = 828 * S, 358 * S
    img = gradient((nw, nh), (255, 232, 240), (250, 210, 224))
    img = glow(img, (nw * 0.7, nh * 0.3), nh * 0.6, (255, 255, 255), 0.5)
    d = ImageDraw.Draw(img)
    random.seed(7)
    for _ in range(36):
        x = random.randint(0, nw)
        y = random.randint(0, nh)
        r = random.randint(3, 8) * S
        d.ellipse((x - r, y - r, x + r, y + r), fill=(255, 248, 250))
    save_rgb(img, "builtin_bg_sakura.png", (828, 358))


def bg_night():
    nw, nh = 828 * S, 358 * S
    img = gradient((nw, nh), (22, 28, 52), (44, 32, 66))
    img = glow(img, (nw * 0.75, nh * 0.2), nh * 0.7, (110, 90, 200), 0.4)
    d = ImageDraw.Draw(img)
    random.seed(19)
    for _ in range(70):
        x = random.randint(0, nw)
        y = random.randint(0, nh)
        r = random.randint(1, 3) * S
        d.ellipse((x - r, y - r, x + r, y + r), fill=(240, 244, 255))
    save_rgb(img, "builtin_bg_night.png", (828, 358))


def bg_cream():
    nw, nh = 828 * S, 358 * S
    img = gradient((nw, nh), (248, 243, 232), (238, 228, 208))
    img = glow(img, (nw * 0.3, nh * 0.2), nh * 0.6, (255, 255, 255), 0.5)
    d = ImageDraw.Draw(img)
    for y in range(0, nh, 14 * S):
        d.line((0, y, nw, y), fill=(225, 215, 195), width=S)
    save_rgb(img, "builtin_bg_cream.png", (828, 358))


if __name__ == "__main__":
    icon_wechat()
    icon_cat()
    icon_star()
    icon_heart()
    bg_mist()
    bg_sakura()
    bg_night()
    bg_cream()
