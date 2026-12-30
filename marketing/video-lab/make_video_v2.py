#!/usr/bin/env python3
"""SAKINA video v2 — voiceover + built features only, no UI mockups + features.

Owner request #930: voice, app/interface shots, features, fully free with
no ads, still in development. No real app screens exist yet (DESIGN is
still building them), so phone screens here are drawn mockups labelled
on-screen «واجهة تجريبية، قيد التطوير» with SAMPLE data (Cairo prayer
times from the DEV delivery #928). Replace with real screen recordings
when STEP 3 UI lands. Voice: voiceover-v2.mp3 (Arabic TTS).
Outputs native 1920x1080 + a light <500KB faststart preview (#926 rule).
"""
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import Image, ImageDraw, ImageFont  # noqa: E402
from make_teaser import (CREAM, GOLD, KUFI, KUFI_B, NASKH, SOFT,  # noqa: E402
                         arch, center_text, crescent, glow_dot, gradient,
                         stars)

HERE = os.path.dirname(os.path.abspath(__file__))
W, H = 1920, 1080
PANEL = (13, 52, 58, 255)
PANEL2 = (20, 72, 76, 255)


def bg(seed):
    img = gradient(W, H).convert("RGBA")
    img = stars(img, seed=seed, n=240)
    center_text(img, "S A K I N A", 34,
                "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 30, GOLD)
    return img


def rtl(img, text, cx, y, font_path, size, fill, max_w=None):
    d = ImageDraw.Draw(img)
    if max_w:
        while size > 20:
            f = ImageFont.truetype(font_path, size)
            b = d.textbbox((0, 0), text, font=f, direction="rtl", language="ar")
            if b[2] - b[0] <= max_w:
                break
            size -= 4
    f = ImageFont.truetype(font_path, size)
    b = d.textbbox((0, 0), text, font=f, direction="rtl", language="ar")
    d.text((cx - (b[2] - b[0]) / 2 - b[0], y), text, font=f, fill=fill,
           direction="rtl", language="ar")
    return b[3] - b[1]


def phone(img, x, y, w=440, h=880):
    d = ImageDraw.Draw(img, "RGBA")
    d.rounded_rectangle([x, y, x + w, y + h], 48, fill=PANEL,
                        outline=GOLD + (220,), width=4)
    d.rounded_rectangle([x + w // 2 - 70, y + 18, x + w // 2 + 70, y + 34],
                        8, fill=(0, 0, 0, 160))
    return d


def row(img, x, y, w, right, left, highlight=False):
    d = ImageDraw.Draw(img, "RGBA")
    fill = (216, 178, 106, 70) if highlight else PANEL2
    d.rounded_rectangle([x, y, x + w, y + 76], 18, fill=fill)
    rtl(img, right, x + w - 95, y + 14, KUFI, 38, (7, 32, 38) if highlight else CREAM)
    d2 = ImageDraw.Draw(img)
    f = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 36)
    d2.text((x + 28, y + 18), left, font=f, fill=(7, 32, 38) if highlight else GOLD)


def sample_label(img):
    rtl(img, "واجهة تجريبية، قيد التطوير", W // 2, H - 62, NASKH, 34,
        (216, 178, 106))



def scene_prayer():
    img = bg(31)
    img = glow_dot(img, 430, 500, 300, GOLD)
    # Compass motif (abstract, not an app screen)
    d = ImageDraw.Draw(img, "RGBA")
    cx, cy, r = 430, 500, 240
    d.ellipse([cx-r, cy-r, cx+r, cy+r], outline=GOLD+(220,), width=5)
    d.ellipse([cx-r+36, cy-r+36, cx+r-36, cy+r-36], outline=GOLD+(90,), width=2)
    d.polygon([(cx, cy-180), (cx+42, cy), (cx, cy+180), (cx-42, cy)],
              fill=GOLD+(230,))
    d.ellipse([cx-22, cy-22, cx+22, cy+22], fill=CREAM+(255,))
    rtl(img, "الشمال", cx, cy-r-78, NASKH, 42, SOFT)
    rtl(img, "مواقيت الصلاة والقبلة", 1260, 340, KUFI_B, 92, CREAM, max_w=1050)
    rtl(img, "مواقيت محسوبة على جهازك،", 1260, 490, NASKH, 52, SOFT)
    rtl(img, "واتجاه القبلة من مكانك", 1260, 565, NASKH, 52, SOFT)
    out = os.path.join(HERE, "v2-scene2-prayer.png")
    img.convert("RGB").save(out)
    return out


def scene_quran():
    img = bg(32)
    img = glow_dot(img, 430, 470, 300, GOLD)
    img = arch(img, 430, 470, 230, 330, GOLD+(210,), 6)
    img = arch(img, 430, 470, 192, 298, GOLD+(110,), 2)
    img = crescent(img, 430, 350, 62, GOLD)
    rtl(img, "التاريخ الهجري", 1260, 300, KUFI_B, 92, CREAM, max_w=1050)
    rtl(img, "تقويم أم القرى على جهازك", 1260, 440, NASKH, 52, SOFT)
    rtl(img, "والقرآن والأذكار قريبًا", 1260, 580, KUFI_B, 76, GOLD, max_w=1050)
    rtl(img, "نعمل عليهما الآن بعناية", 1260, 700, NASKH, 48, SOFT)
    out = os.path.join(HERE, "v2-scene3-quran.png")
    img.convert("RGB").save(out)
    return out


def scene_features():
    img = bg(33)
    rtl(img, "كل ما تحتاجه في مكان واحد", W // 2, 150, KUFI_B, 92, CREAM)
    feats = [("مواقيت الصلاة", "حساب محلي دقيق لمدينتك"),
             ("اتجاه القبلة", "من موقعك مباشرة"),
             ("القرآن والأذكار", "قريبًا، نعمل عليهما الآن"),
             ("التاريخ الهجري", "أم القرى مع إمكانية التعديل")]
    for i, (t, s) in enumerate(feats):
        x = 180 + (i % 2) * 820
        y = 330 + (i // 2) * 300
        d = ImageDraw.Draw(img, "RGBA")
        d.rounded_rectangle([x, y, x + 740, y + 240], 28, fill=PANEL,
                            outline=GOLD + (140,), width=3)
        rtl(img, t, x + 370, y + 42, KUFI_B, 60, CREAM)
        rtl(img, s, x + 370, y + 132, NASKH, 42, SOFT)
    rtl(img, "قيد التطوير الآن", W // 2, H - 62, NASKH, 34, GOLD)
    out = os.path.join(HERE, "v2-scene4-features.png")
    img.convert("RGB").save(out)
    return out


def scene_free():
    img = bg(34)
    img = glow_dot(img, W // 2, 430, 320, GOLD)
    rtl(img, "مجاني بالكامل", W // 2, 240, KUFI_B, 170, CREAM)
    rtl(img, "بدون أي إعلانات", W // 2, 470, KUFI_B, 130, GOLD)
    d = ImageDraw.Draw(img, "RGBA")
    d.rounded_rectangle([W // 2 - 260, 700, W // 2 + 260, 830], 24,
                        outline=(220, 120, 110, 255), width=5)
    rtl(img, "إعلانات", W // 2, 728, KUFI, 64, (220, 150, 140))
    d.line([(W // 2 - 260, 830), (W // 2 + 260, 700)],
           fill=(220, 120, 110, 255), width=8)
    rtl(img, "لا اشتراكات، لا مقاطعات، هدوء كامل", W // 2, 890, NASKH, 48, SOFT)
    out = os.path.join(HERE, "v2-scene5-free.png")
    img.convert("RGB").save(out)
    return out


def scene_final():
    img = bg(35)
    img = glow_dot(img, W // 2, 360, 280, GOLD)
    for cx in (300, W - 300):
        img = arch(img, cx, 400, 150, 285, GOLD + (80,), 3)
    img = arch(img, W // 2, 385, 300, 305, GOLD + (210,), 6)
    img = crescent(img, W // 2, 275, 60, GOLD)
    rtl(img, "سَكينة", W // 2, 715, KUFI_B, 140, CREAM)
    rtl(img, "نعمل على تطويره الآن، قريبًا إن شاء الله", W // 2, 895,
        NASKH, 56, SOFT)
    out = os.path.join(HERE, "v2-scene6-final.png")
    img.convert("RGB").save(out)
    return out


def duration(path):
    out = subprocess.run(
        ["ffprobe", "-v", "error", "-show_entries", "format=duration",
         "-of", "csv=p=0", path], capture_output=True, text=True, check=True)
    return float(out.stdout.strip())


def main():
    cards = [os.path.join(HERE, "scene16x9-1.png"), scene_prayer(),
             scene_quran(), scene_features(), scene_free(), scene_final()]
    voice = os.path.join(HERE, "voiceover-v2.mp3")
    total = duration(voice) + 0.9
    seg = (total + 0.5 * (len(cards) - 1)) / len(cards)
    inputs = []
    for c in cards:
        inputs += ["-loop", "1", "-t", f"{seg:.3f}", "-i", c]
    inputs += ["-i", voice]
    fc = []
    for i in range(len(cards)):
        fc.append(f"[{i}:v]scale=3840:2160,zoompan=z='min(zoom+0.0005,1.06)'"
                  f":d={int(seg * 30)}:s=1920x1080:fps=30,format=yuv420p[v{i}]")
    prev, offset = "v0", seg - 0.5
    for i in range(1, len(cards)):
        last = i == len(cards) - 1
        label = "vout" if last else f"x{i}"
        extra = (f",fade=t=in:st=0:d=0.5,fade=t=out:st={total - 0.8:.2f}:d=0.8"
                 if last else "")
        fc.append(f"[{prev}][v{i}]xfade=transition=fadeblack:duration=0.5"
                  f":offset={offset:.3f}{extra}[{label}]")
        prev, offset = label, offset + seg - 0.5
    pad = (f"aevalsrc=exprs='0.018*sin(2*PI*220*t)+0.014*sin(2*PI*261.63*t)"
           f"+0.012*sin(2*PI*329.63*t)':s=44100:d={total:.2f},"
           f"lowpass=f=900,afade=t=in:st=0:d=2,"
           f"afade=t=out:st={total - 2.5:.2f}:d=2.5[pad]")
    fc.append(pad)
    fc.append(f"[{len(cards)}:a]adelay=400|400,apad,atrim=0:{total:.2f}[vo]")
    fc.append("[vo][pad]amix=inputs=2:duration=first:dropout_transition=0[aout]")
    native = os.path.join(HERE, "sakina-video-v2-16x9.mp4")
    subprocess.run(["ffmpeg", "-y", "-v", "error"] + inputs +
                   ["-filter_complex", ";".join(fc),
                    "-map", "[vout]", "-map", "[aout]",
                    "-c:v", "libx264", "-preset", "medium", "-crf", "20",
                    "-c:a", "aac", "-b:a", "96k", "-movflags", "+faststart",
                    "-t", f"{total:.2f}", native], check=True)
    # Light preview under 500KB (#926): budget bits across the duration.
    budget_kbps = int(460 * 8 / total)
    v_kbps = max(budget_kbps - 36, 40)
    light = os.path.join(HERE, "sakina-video-v2-light.mp4")
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-i", native,
                    "-vf", "scale=640:360", "-c:v", "libx264",
                    "-preset", "medium", "-b:v", f"{v_kbps}k",
                    "-maxrate", f"{v_kbps + 20}k", "-bufsize", f"{v_kbps * 2}k",
                    "-profile:v", "main", "-pix_fmt", "yuv420p",
                    "-c:a", "aac", "-b:a", "32k", "-movflags", "+faststart",
                    light], check=True)
    for p in (native, light):
        print(os.path.basename(p), os.path.getsize(p), f"{duration(p):.1f}s")


if __name__ == "__main__":
    main()
