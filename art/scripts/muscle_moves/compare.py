"""compare.py <tag> <body> <out prefix> "<clips>" or all [rows per sheet] : the approved original over the muscle version, at the same moments"""
import glob, os, re, sys
from PIL import Image, ImageDraw, ImageFont
A = "D:/ClaudeScratch/animconv"
tag, x, out, clips = sys.argv[1:5]
per = int(sys.argv[5]) if len(sys.argv) > 5 else 6
clips = sorted(d[len("approved_"):] for d in os.listdir(A + "/qa_ref")) if clips == "all" else clips.split()
F = ImageFont.truetype("C:/Windows/Fonts/arialbd.ttf", 17)
VIEWS = ("front", "threequarter")
w, h = 180, 240


def tiles(d):
    got = {}
    for p in glob.glob(d + "/**/*.png", recursive=True):
        m = re.search(r"_([\d.]+)_(front|side|threequarter|back)\.png$", p)
        if m:
            got[(round(float(m.group(1)), 2), m.group(2))] = p
    return got


for n in range(0, len(clips), per):
    part = clips[n:n + per]
    im = Image.new("RGB", (10 * w, len(part) * (2 * h + 26)), (20, 22, 26)); d = ImageDraw.Draw(im)
    for i, c in enumerate(part):
        y = i * (2 * h + 26)
        d.text((6, y + 3), c + "   (top: approved, bottom: muscle %s)" % x, font=F, fill="white")
        a, b = tiles("%s/qa_ref/approved_%s" % (A, c)), tiles("%s/qa_%s/%s_%s" % (A, tag, x, c))
        times = sorted({t for t, _v in b})
        for j, t in enumerate(times):
            for v, view in enumerate(VIEWS):
                for r, src in enumerate((a, b)):
                    near = [k for k in src if k[1] == view and abs(k[0] - t) < 0.08]
                    if near:
                        g = Image.open(src[near[0]]).convert("RGB")
                        g = g.crop((0, g.height - int(g.width * 4 / 3), g.width, g.height)).resize((w, h)) if g.height > g.width * 4 / 3 else g.resize((w, h))
                        im.paste(g, ((2 * j + v) * w, y + 26 + r * h))
                d.text(((2 * j + v) * w + 4, y + 28), "%.2f" % t, font=F, fill=(255, 230, 90))
    p = "%s_%d.png" % (out, n // per + 1)
    im.save(p); print(p, part)
