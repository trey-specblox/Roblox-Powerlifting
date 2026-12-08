# The Hercules Hold on the strongman beach (user 2026-12-07; GAME_DESIGN §45; study References/Hercules Hold Study.md,
# Giants Live 2019 world record, watched in full). Built on the celebrations' pose engine (celebration_rig.py,
# celebration_animations.py), like carry_animations.py.
#
#   Hold_Hercules      loop: both arms straight out to the sides like a T, a little BELOW the shoulder, fists closed
#                      round the two handles (the game swaps in the gripping fists), palms facing down and back; feet
#                      wide, knees soft, chest up; a small strain shake all the time (the video: little movement,
#                      a grimace, everything shaking slightly).
#   Hold_HerculesDrop  once, 1.6 s: the arms are pulled further out and up as the pillars tip away, then they let go
#                      and come down to the sides; the lifter straightens up, shoulders roll (the video 124.5-127 s).
#
#   blender -b --factory-startup --python art/scripts/hercules_animations.py -- [preview folder]
# writes art/animations/Hold_<Name>.rbxmx; publish with art/scripts/upload_animations.py (ask the user first).
# Check: anim_qa.py with QA_ANIM=Hold_Hercules, QA_BUILDS=Skinny,Fat,Muscular,BigBuff.
import importlib.util
import os
import re
import sys

_HERE = os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else r"D:\Powerlifting Roblox\art\scripts"
_spec = importlib.util.spec_from_file_location("celebration_animations", os.path.join(_HERE, "celebration_animations.py"))
C = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(C)
R = C.R
K, mx, mx_w, P = C.K, C.mx, C.mx_w, C.P

# The hold: straight out, about 12 degrees under the shoulder line (T_OUT is level at y 0.62), a little forward of
# the body's side plane so the elbow never points back.
HOLD = C.O((-2.62, 0.08, -0.32))
HOLD_LOW = C.O((-2.58, -0.02, -0.34))      # the arms sag a touch, then fight back up (the loop's breath)
PULLED = C.O((-2.7, 0.42, -0.22))          # the pillars tip away: arms dragged out and up
ELBOW = (-1.0, 0.0, 0.15)                  # elbows out to the sides, a little forward (arms near straight)
WRIST = (0, 0)                              # fists with the knuckles forward, palms down and back

STANCE = dict(with_=C.feet(x=0.82, yaw=16))
SOFT = P(0, -0.22, 0.02)                    # knees soft: the hips a little lower

CLIPS = {}


def clip(name, length, keys, layers=(), only=None, looped=False):
    c = R.Clip(name, length, keys, layers, clothed=True)
    CLIPS[name] = (c, only, looped)
    return c


def hold(hand, **kw):
    d = dict(le=ELBOW, re=mx(ELBOW), lw=WRIST, rw=mx_w(WRIST))
    d.update(kw)
    return K(kw.pop("t"), with_=[C.both(hand), C.feet(x=0.82, yaw=16)], pos=SOFT, **{k: v for k, v in d.items() if k != "t"})


clip("Hercules", 2.4, [
    hold(HOLD, t=0.0, up=6),
    hold(HOLD_LOW, t=1.2, up=3),
    hold(HOLD, t=2.4, up=6),
], layers=[C.tremble(0.0, 2.4, amp=0.03, hz=8.0, chest=1.0)], looped=True)

clip("HerculesDrop", 1.6, [
    hold(HOLD, t=0.0, up=6),
    hold(PULLED, t=0.35, up=12, cbend=-6),
    K(0.75, with_=[C.both(C.LOW_WING), C.feet(x=0.82, yaw=16)], le=C.ELBOW_OUT, re=mx(C.ELBOW_OUT), lw=(0, 0), rw=(0, 0),
      pos=P(0, -0.12, 0.0), up=2, cbend=4),
    K(1.6, with_=[C.rest(), C.feet(x=0.7, yaw=14)], lw=(0, 0), rw=(0, 0), pos=(0, 0, 0), up=0, cbend=0),
], layers=[C.tremble(0.0, 0.4, amp=0.06, hz=10.0, chest=1.8)])


def export(c, only, looped):
    path, frames = R.export(c, only=only, looped=looped)
    out = os.path.join(os.path.dirname(path), f"Hold_{c.name}.rbxmx")
    text = open(path, encoding="utf-8").read()
    text = re.sub(r"<string name=\"Name\">Celebrate_%s</string>" % c.name, f"<string name=\"Name\">Hold_{c.name}</string>", text, 1)
    with open(out, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    os.remove(path)
    return out, frames


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    folder = argv[0] if argv else None
    for name, (c, only, looped) in CLIPS.items():
        c.solve()
        print("CHECK", R.check(c))
        print("EXPORTED", export(c, only, looped))
        if folder:
            R.preview_sheet(c, folder, view="front")
            R.preview_sheet(c, folder, view="side")
    print("DONE")
