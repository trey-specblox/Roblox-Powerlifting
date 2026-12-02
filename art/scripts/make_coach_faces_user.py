# The coaches' faces from the USER'S OWN drawing (2026-12-01, "Here are the faces to use"):
#   References/Coach Faces/Four Coaches, Four Expressions.png  (four panels on an orange skin background, left to
#   right: Gym Owner with stubble, Squatavious, Benchamin, Sumo with grey brows)
# Each panel is cut out and its orange background is turned into transparency with "colour to alpha" (every pixel is
# split into the background + a coloured layer over it), so the line work AND the soft shading keep their look on the
# coach's own skin colour. Writes art/images/CoachFaceUser_<Coach>.png, 1024 x 1024, for a standard head's front decal.
#   python art/scripts/make_coach_faces_user.py
import os

import numpy as np
from PIL import Image

ROOT = r"D:\Powerlifting Roblox"
SRC = os.path.join(ROOT, "References", "Coach Faces", "Four Coaches, Four Expressions.png")
OUT = os.path.join(ROOT, "art", "images")
ORDER = ("Owner", "Squatavious", "Benchamin", "Sumo")


def panels(a):
    """The panels between the white gutters."""
    white = a.min(axis=2) > 235
    def runs(mask):
        out, start = [], None
        for i, v in enumerate(mask):
            if not v and start is None:
                start = i
            if v and start is not None:
                out.append((start, i)); start = None
        if start is not None:
            out.append((start, len(mask)))
        return [r for r in out if r[1] - r[0] > 50]
    cols = runs(white.mean(axis=0) > 0.9)
    rows = runs(white.mean(axis=1) > 0.9)
    return [(x0, rows[0][0], x1, rows[0][1]) for x0, x1 in cols]


def colour_to_alpha(p, bg):
    """GIMP-style colour to alpha: p = alpha * fg + (1 - alpha) * bg, with the smallest alpha that keeps fg in 0..1."""
    p = p.astype(np.float64) / 255.0
    b = np.asarray(bg, np.float64) / 255.0
    up = np.where(p > b, (p - b) / np.maximum(1.0 - b, 1e-6), 0.0)
    down = np.where(p < b, (b - p) / np.maximum(b, 1e-6), 0.0)
    alpha = np.clip(np.maximum(up, down).max(axis=2), 0.0, 1.0)
    fg = np.where(alpha[..., None] > 1e-4, (p - b) / np.maximum(alpha[..., None], 1e-4) + b, 0.0)
    return np.clip(fg, 0, 1), alpha


def main():
    a = np.asarray(Image.open(SRC).convert("RGB")).astype(np.int32)
    boxes = panels(a)
    assert len(boxes) == 4, boxes
    for coach, (x0, y0, x1, y1) in zip(ORDER, boxes):
        m = 6                                            # (stay clear of the gutter's anti-aliased edge)
        crop = a[y0 + m:y1 - m, x0 + m:x1 - m]
        border = np.concatenate([crop[:8].reshape(-1, 3), crop[-8:].reshape(-1, 3), crop[:, :8].reshape(-1, 3),
                                 crop[:, -8:].reshape(-1, 3)])
        bg = np.median(border, axis=0)
        fg, alpha = colour_to_alpha(crop, bg)
        alpha = np.where(alpha < 0.04, 0.0, alpha)       # (tiny background noise -> fully clear)
        # light colours (teeth, eye whites, highlights, blue irises) stay SOLID: colour to alpha would make them
        # see-through (they are lighter than the orange in green and blue), and they would turn muddy on the skin
        pf = crop.astype(np.float64) / 255.0
        bf = bg / 255.0
        solid = np.clip((pf[..., 2] - (bf[2] + 0.16)) / 0.20, 0.0, 1.0)
        new_alpha = np.maximum(alpha, solid)
        fg = np.where(new_alpha[..., None] > 1e-4,
                      (pf - (1.0 - new_alpha[..., None]) * bf) / np.maximum(new_alpha[..., None], 1e-4), 0.0)
        fg, alpha = np.clip(fg, 0, 1), new_alpha
        # fade out at the panel's sides and top/bottom (no line where the drawing ends)
        hh, ww = alpha.shape
        fx = np.clip(np.minimum(np.arange(ww), ww - 1 - np.arange(ww)) / 24.0, 0, 1)
        fy = np.clip(np.minimum(np.arange(hh), hh - 1 - np.arange(hh)) / 24.0, 0, 1)
        alpha = alpha * fy[:, None] * fx[None, :]
        rgba = np.dstack([fg, alpha])
        img = Image.fromarray((rgba * 255).round().astype(np.uint8), "RGBA")
        h = 1024
        w = round(img.width * h / img.height)
        img = img.resize((w, h), Image.LANCZOS)
        canvas = Image.new("RGBA", (1024, 1024), (0, 0, 0, 0))
        canvas.paste(img, ((1024 - w) // 2, 0), img)
        path = os.path.join(OUT, "CoachFaceUser_%s.png" % coach)
        canvas.save(path)
        print(coach, "panel", (x0, y0, x1, y1), "background", bg.round().tolist(), "->", path)


if __name__ == "__main__":
    main()
