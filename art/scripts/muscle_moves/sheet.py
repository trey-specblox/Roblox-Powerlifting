"""sheet.py <tag> <out.png> "<bodies>" "<clips>" [views=front,threequarter] : a contact sheet of qa_all's pictures, one row a body and clip"""
import glob, os, re, sys
from PIL import Image, ImageDraw, ImageFont
A = "D:/ClaudeScratch/animconv"
tag, out, bodies, clips = sys.argv[1:5]
views = (sys.argv[5] if len(sys.argv) > 5 else "front,threequarter").split(",")
F = ImageFont.truetype("C:/Windows/Fonts/arialbd.ttf", 18)
rows = []
for c in clips.split():
    for x in bodies.split():
        d = "%s/qa_%s/%s_%s" % (A, tag, x, c)
        got = {}
        for p in glob.glob(d + "/**/*.png", recursive=True):
            m = re.search(r"_([\d.]+)_(front|side|threequarter|back)\.png$", p)
            if m:
                got.setdefault(float(m.group(1)), {})[m.group(2)] = p
        rows.append((x + " " + c, [(t, v, got[t][v]) for t in sorted(got) for v in views if v in got[t]]))
W = max(len(r[1]) for r in rows)
w, h = 190, 250
im = Image.new("RGB", (W * w, len(rows) * (h + 24)), (20, 22, 26)); d = ImageDraw.Draw(im)
for i, (name, tiles) in enumerate(rows):
    d.text((6, i * (h + 24) + 2), name, font=F, fill="white")
    for j, (t, v, p) in enumerate(tiles):
        a = Image.open(p).convert("RGB"); a = a.crop((0, a.height - int(a.width * 4 / 3) if a.height > a.width * 4 / 3 else 0, a.width, a.height)).resize((w, h))
        im.paste(a, (j * w, i * (h + 24) + 24)); d.text((j * w + 4, i * (h + 24) + 28), "%.2f" % t, font=F, fill=(255, 230, 90))
im.save(out); print(im.size)
