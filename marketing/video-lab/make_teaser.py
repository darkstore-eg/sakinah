#!/usr/bin/env python3
"""SAKINA teaser renderer (VIDEO LAB).

Renders 4 scene cards (720x1280) + covers, then ffmpeg assembles a 16s
9:16 teaser MP4 with slow zooms, crossfades and a soft generated pad.
All artwork is drawn in code; fonts are Noto Kufi/Naskh Arabic (OFL).
Scene text is purpose-level only: no feature is claimed before it is
implemented and tested. Replace scene cards with real screen recordings
once the STEP 3 interface is stable.
"""
import math
import os
import random
import subprocess

from PIL import Image, ImageDraw, ImageFilter, ImageFont

HERE = os.path.dirname(os.path.abspath(__file__))
KUFI_B = "/usr/share/fonts/truetype/noto/NotoKufiArabic-Bold.ttf"
KUFI = "/usr/share/fonts/truetype/noto/NotoKufiArabic-Regular.ttf"
NASKH = "/usr/share/fonts/truetype/noto/NotoNaskhArabic-Regular.ttf"

TOP = (7, 32, 38)        # deep teal night
BOTTOM = (16, 74, 74)    # teal
GOLD = (216, 178, 106)
CREAM = (244, 238, 222)
SOFT = (190, 214, 205)

SCENES = [
    ("سَكينة", "رفيقك الهادئ في يومك", 118, 50),
    ("وقتٌ للهدوء", "في زحمة اليوم، لحظة ترجع فيها لنفسك", 104, 46),
    ("صلاتك وقرآنك وأذكارك", "في مكان واحد، ببساطة ووضوح", 92, 48),
    ("سَكينة", "قريبًا إن شاء الله", 118, 52),
]


def gradient(w, h):
    img = Image.new("RGB", (w, h))
    px = img.load()
    for y in range(h):
        t = y / max(h - 1, 1)
        c = tuple(int(TOP[i] + (BOTTOM[i] - TOP[i]) * t) for i in range(3))
        for x in range(w):
            px[x, y] = c
    return img


def stars(img, seed=7, n=140):
    rnd = random.Random(seed)
    d = ImageDraw.Draw(img, "RGBA")
    w, h = img.size
    for _ in range(n):
        x, y = rnd.uniform(0, w), rnd.uniform(0, h * 0.75)
        r = rnd.uniform(0.8, 2.4)
        a = rnd.randint(50, 170)
        d.ellipse([x - r, y - r, x + r, y + r], fill=(255, 246, 220, a))
    return img


def arch(img, cx, cy, rw, rh, color, width):
    """Islamic arch outline: two verticals + pointed arc top."""
    d = ImageDraw.Draw(img, "RGBA")
    left, right = cx - rw, cx + rw
    base, spring = cy + rh, cy - rh * 0.25
    d.line([(left, base), (left, spring)], fill=color, width=width)
    d.line([(right, base), (right, spring)], fill=color, width=width)
    d.line([(left, base), (right, base)], fill=color, width=width)
    pts = []
    for i in range(61):
        t = i / 60.0
        ang = math.pi * (1 - t)
        x = cx + rw * math.cos(ang)
        y = spring - (rh * 0.75) * (math.sin(ang) ** 0.72)
        pts.append((x, y))
    d.line(pts, fill=color, width=width, joint="curve")
    return img


def crescent(img, cx, cy, r, color):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=color + (255,))
    d.ellipse([cx - r * 0.25, cy - r * 1.05, cx + r * 1.35, cy + r * 0.75],
              fill=(0, 0, 0, 0))
    # punch the bite with a mask
    mask = Image.new("L", img.size, 0)
    md = ImageDraw.Draw(mask)
    md.ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)
    md.ellipse([cx - r * 0.15, cy - r * 1.08, cx + r * 1.45, cy + r * 0.72], fill=0)
    solid = Image.new("RGBA", img.size, color + (255,))
    img.paste(solid, (0, 0), mask)
    return img


def glow_dot(img, cx, cy, r, color):
    layer = Image.new("RGBA", img.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    d.ellipse([cx - r, cy - r, cx + r, cy + r], fill=color + (90,))
    layer = layer.filter(ImageFilter.GaussianBlur(r * 0.9))
    img.alpha_composite(layer)
    return img


def center_text(img, text, y, font_path, size, fill, max_w=None):
    d = ImageDraw.Draw(img)
    if max_w:
        while size > 24:
            font = ImageFont.truetype(font_path, size)
            bbox = d.textbbox((0, 0), text, font=font,
                              direction="rtl", language="ar")
            if bbox[2] - bbox[0] <= max_w:
                break
            size -= 4
    font = ImageFont.truetype(font_path, size)
    bbox = d.textbbox((0, 0), text, font=font, direction="rtl", language="ar")
    w = bbox[2] - bbox[0]
    d.text(((img.width - w) / 2 - bbox[0], y), text, font=font, fill=fill,
           direction="rtl", language="ar")
    return bbox[3] - bbox[1]


def scene_card(idx, title, sub, tsize, ssize, w=720, h=1280):
    img = gradient(w, h).convert("RGBA")
    img = stars(img, seed=11 + idx)
    img = glow_dot(img, w // 2, int(h * 0.34), 190, GOLD)
    img = arch(img, w // 2, int(h * 0.36), int(w * 0.32), int(h * 0.24),
               GOLD + (200,), 5)
    img = arch(img, w // 2, int(h * 0.36), int(w * 0.28), int(h * 0.22),
               GOLD + (110,), 2)
    img = crescent(img, w // 2, int(h * 0.27), 48, GOLD)
    ty = int(h * 0.635)
    th = center_text(img, title, ty, KUFI_B, tsize, CREAM, max_w=int(w * 0.86))
    d = ImageDraw.Draw(img)
    d.line([(w // 2 - 70, ty + th + 42),
            (w // 2 + 70, ty + th + 42)], fill=GOLD, width=3)
    center_text(img, sub, ty + th + 74, NASKH, ssize, SOFT, max_w=int(w * 0.88))
    center_text(img, "S A K I N A", int(h * 0.92),
                "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 28, GOLD)
    out = os.path.join(HERE, f"scene{idx + 1}.png")
    img.convert("RGB").save(out)
    return out


def cover(w, h, name, title_size):
    img = gradient(w, h).convert("RGBA")
    img = stars(img, seed=3)
    img = glow_dot(img, w // 2, int(h * 0.36), int(min(w, h) * 0.26), GOLD)
    img = arch(img, w // 2, int(h * 0.33), int(min(w, h) * 0.27),
               int(min(w, h) * 0.30), GOLD + (200,), 5)
    img = crescent(img, w // 2, int(h * 0.25), int(min(w, h) * 0.065), GOLD)
    th = center_text(img, "سَكينة", int(h * 0.64), KUFI_B, title_size, CREAM,
                     max_w=int(w * 0.8))
    center_text(img, "رفيقك الهادئ في يومك", int(h * 0.64) + th + 24,
                NASKH, int(title_size * 0.38), SOFT, max_w=int(w * 0.85))
    out = os.path.join(HERE, name)
    img.convert("RGB").save(out)
    return out


def main():
    cards = [scene_card(i, *s) for i, s in enumerate(SCENES)]
    cover(1280, 720, "cover-16x9.png", 120)
    cover(720, 1280, "cover-9x16.png", 140)
    # 4s per scene, slow zoom, 0.7s crossfades -> ~13.9s; pad audio under.
    inputs = []
    for c in cards:
        inputs += ["-loop", "1", "-t", "4", "-i", c]
    fc = []
    for i in range(4):
        fc.append(
            f"[{i}:v]scale=1440:2560,zoompan=z='min(zoom+0.0006,1.08)'"
            f":d=120:s=720x1280:fps=30,format=yuv420p[v{i}]")
    fc.append("[v0][v1]xfade=transition=fadeblack:duration=0.7:offset=3.3[x1]")
    fc.append("[x1][v2]xfade=transition=fadeblack:duration=0.7:offset=6.6[x2]")
    fc.append("[x2][v3]xfade=transition=fadeblack:duration=0.7:offset=9.9,"
              "fade=t=in:st=0:d=0.5,fade=t=out:st=13.1:d=0.8[vout]")
    pad = ("aevalsrc=exprs='0.05*sin(2*PI*220*t)+0.04*sin(2*PI*261.63*t)"
           "+0.035*sin(2*PI*329.63*t)+0.025*sin(2*PI*493.88*t)':s=44100:d=13.9,"
           "lowpass=f=900,afade=t=in:st=0:d=2,afade=t=out:st=11.4:d=2.5[aout]")
    cmd = (["ffmpeg", "-y", "-v", "error"] + inputs +
           ["-filter_complex", ";".join(fc) + ";" + pad,
            "-map", "[vout]", "-map", "[aout]",
            "-c:v", "libx264", "-preset", "medium", "-crf", "20",
            "-c:a", "aac", "-b:a", "96k", "-shortest",
            os.path.join(HERE, "sakina-teaser-9x16.mp4")])
    subprocess.run(cmd, check=True)
    print("done:", ", ".join(os.path.basename(c) for c in cards),
          "cover-16x9.png cover-9x16.png sakina-teaser-9x16.mp4")


if __name__ == "__main__":
    main()
