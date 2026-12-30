#!/usr/bin/env python3
"""SAKINA teaser — native 16:9 (1920x1080), composed for landscape.

Not a pillarbox of the 9:16 cut: scene cards are drawn at 1920x1080 with a
wide three-arch composition (tall centre arch, flanking arches), title in
the lower third, full-frame gradient/stars. Same scene text and generated
pad as make_teaser.py; no feature claims, no external assets.
"""
import os
import subprocess
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from PIL import ImageDraw  # noqa: E402
from make_teaser import (CREAM, GOLD, KUFI_B, NASKH, SCENES, SOFT,  # noqa: E402
                         arch, center_text, crescent, glow_dot, gradient,
                         stars)

HERE = os.path.dirname(os.path.abspath(__file__))
W, H = 1920, 1080
TITLE_SIZES = [150, 132, 116, 150]
SUB_SIZES = [58, 54, 56, 60]


def scene_card_16x9(idx, title, sub):
    img = gradient(W, H).convert("RGBA")
    img = stars(img, seed=21 + idx, n=260)
    img = glow_dot(img, W // 2, 360, 280, GOLD)
    # Flanking arches fill the landscape width; centre arch is the focus.
    for cx in (300, W - 300):
        img = arch(img, cx, 400, 150, 285, GOLD + (80,), 3)
        img = arch(img, cx, 400, 122, 258, GOLD + (45,), 2)
    img = arch(img, W // 2, 385, 300, 305, GOLD + (210,), 6)
    img = arch(img, W // 2, 385, 258, 276, GOLD + (110,), 2)
    img = crescent(img, W // 2, 275, 60, GOLD)
    ty = 715
    th = center_text(img, title, ty, KUFI_B, TITLE_SIZES[idx], CREAM,
                     max_w=int(W * 0.82))
    d = ImageDraw.Draw(img)
    d.line([(W // 2 - 90, ty + th + 34), (W // 2 + 90, ty + th + 34)],
           fill=GOLD, width=3)
    center_text(img, sub, ty + th + 56, NASKH, SUB_SIZES[idx], SOFT,
                max_w=int(W * 0.84))
    center_text(img, "S A K I N A", 34,
                "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 30, GOLD)
    out = os.path.join(HERE, f"scene16x9-{idx + 1}.png")
    img.convert("RGB").save(out)
    return out


def main():
    cards = [scene_card_16x9(i, s[0], s[1]) for i, s in enumerate(SCENES)]
    inputs = []
    for c in cards:
        inputs += ["-loop", "1", "-t", "4", "-i", c]
    fc = []
    for i in range(4):
        fc.append(
            f"[{i}:v]scale=3840:2160,zoompan=z='min(zoom+0.0006,1.08)'"
            f":d=120:s=1920x1080:fps=30,format=yuv420p[v{i}]")
    fc.append("[v0][v1]xfade=transition=fadeblack:duration=0.7:offset=3.3[x1]")
    fc.append("[x1][v2]xfade=transition=fadeblack:duration=0.7:offset=6.6[x2]")
    fc.append("[x2][v3]xfade=transition=fadeblack:duration=0.7:offset=9.9,"
              "fade=t=in:st=0:d=0.5,fade=t=out:st=13.1:d=0.8[vout]")
    pad = ("aevalsrc=exprs='0.05*sin(2*PI*220*t)+0.04*sin(2*PI*261.63*t)"
           "+0.035*sin(2*PI*329.63*t)+0.025*sin(2*PI*493.88*t)':s=44100:d=13.9,"
           "lowpass=f=900,afade=t=in:st=0:d=2,afade=t=out:st=11.4:d=2.5[aout]")
    out = os.path.join(HERE, "sakina-teaser-16x9-native.mp4")
    cmd = (["ffmpeg", "-y", "-v", "error"] + inputs +
           ["-filter_complex", ";".join(fc) + ";" + pad,
            "-map", "[vout]", "-map", "[aout]",
            "-c:v", "libx264", "-preset", "medium", "-crf", "20",
            "-c:a", "aac", "-b:a", "96k", "-shortest", out])
    subprocess.run(cmd, check=True)
    print("done:", ", ".join(os.path.basename(c) for c in cards),
          os.path.basename(out))


if __name__ == "__main__":
    main()
