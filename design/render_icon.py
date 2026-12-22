#!/usr/bin/env python3
"""渲染「微信键盘调整」iOS App 图标（1024x1024，4x 超采样抗锯齿）。"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

S = 4  # 超采样倍率
N = 1024 * S
OUT = Path(__file__).resolve().parent.parent / "App" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon-1024.png"


def px(v):
    return int(round(v * S))


def lerp(a, b, t):
    return tuple(int(round(a[i] + (b[i] - a[i]) * t)) for i in range(3))


def make_gradient():
    """对角线性渐变 + 顶部柔光，先在 1024 生成再放大以加快速度。"""
    size = 1024
    img = Image.new("RGB", (size, size))
    p = img.load()
    c0, c1, c2 = (42, 209, 122), (7, 193, 96), (4, 155, 76)
    for y in range(size):
        for x in range(size):
            t = (x / size + y / size) / 2.0
            if t < 0.55:
                col = lerp(c0, c1, t / 0.55)
            else:
                col = lerp(c1, c2, (t - 0.55) / 0.45)
            p[x, y] = col
    return img.resize((N, N), Image.Resampling.BICUBIC)


def main():
    canvas = make_gradient().convert("RGBA")

    # 顶部对角柔光
    glow = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    gd.polygon([(0, 0), (N, 0), (N, px(340)), (px(300), px(470)), (0, px(360))],
               fill=(255, 255, 255, 20))
    canvas = Image.alpha_composite(canvas, glow)

    # 键盘托盘阴影
    shadow = Image.new("RGBA", (N, N), (0, 0, 0, 0))
    sd = ImageDraw.Draw(shadow)
    sd.rounded_rectangle([px(152), px(268), px(872), px(768)], radius=px(76),
                         fill=(3, 75, 38, 75))
    shadow = shadow.filter(ImageFilter.GaussianBlur(px(22)))
    canvas = Image.alpha_composite(canvas, shadow)

    d = ImageDraw.Draw(canvas)
    # 托盘（浅色渐变近似：分层矩形）
    d.rounded_rectangle([px(152), px(250), px(872), px(750)], radius=px(76),
                        fill=(255, 255, 255, 255))
    d.rounded_rectangle([px(152), px(560), px(872), px(750)], radius=px(76),
                        fill=(244, 250, 246, 255))
    d.rectangle([px(152), px(560), px(872), px(674)], fill=(244, 250, 246, 255))
    d.rounded_rectangle([px(152), px(250), px(872), px(750)], radius=px(76),
                        outline=(226, 238, 230, 255), width=px(2))

    key = (217, 231, 222, 255)
    r = px(28)
    # 第 1 行
    for x in (212, 424, 636):
        d.rounded_rectangle([px(x), px(316), px(x + 176), px(428)], radius=r, fill=key)
    # 第 2 行
    d.rounded_rectangle([px(212), px(460), px(388), px(572)], radius=r, fill=key)
    d.rounded_rectangle([px(424), px(460), px(600), px(572)], radius=r, fill=(7, 193, 96, 255))
    d.rounded_rectangle([px(636), px(460), px(812), px(572)], radius=r, fill=key)
    # 第 3 行
    d.rounded_rectangle([px(212), px(604), px(344), px(716)], radius=r, fill=key)
    d.rounded_rectangle([px(376), px(604), px(648), px(716)], radius=r, fill=key)
    d.rounded_rectangle([px(680), px(604), px(812), px(716)], radius=r, fill=key)

    # 强调键上的滑块
    d.rounded_rectangle([px(458), px(508), px(566), px(516)], radius=px(4),
                        fill=(255, 255, 255, 140))
    d.ellipse([px(506), px(498), px(542), px(534)], fill=(255, 255, 255, 255))

    # 右下角调节徽章
    cx, cy, rad = px(792), px(754), px(128)
    d.ellipse([cx - rad, cy - rad, cx + rad, cy + rad], fill=(20, 34, 27, 255),
              outline=(255, 255, 255, 255), width=px(14))
    for yy in (714, 754, 794):
        d.line([(px(726), px(yy)), (px(858), px(yy))], fill=(255, 255, 255, 255), width=px(14))
    for xx, yy in ((804, 714), (760, 754), (828, 794)):
        rr = px(20)
        d.ellipse([px(xx) - rr, px(yy) - rr, px(xx) + rr, px(yy) + rr],
                  fill=(7, 193, 96, 255), outline=(255, 255, 255, 255), width=px(8))

    final = canvas.convert("RGB").resize((1024, 1024), Image.Resampling.LANCZOS)
    OUT.parent.mkdir(parents=True, exist_ok=True)
    final.save(OUT, "PNG", optimize=True)
    print(f"saved: {OUT}")


if __name__ == "__main__":
    main()
