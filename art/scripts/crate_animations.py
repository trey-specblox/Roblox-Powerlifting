# The character opening a gear crate (GAME_DESIGN §40.3, the user 2026-11-19: "your character lifts the crate up, puts it
# down and unlocks it"; 2026-11-29: "when they open it, then the character opening the crate animation plays, then the
# little animation where you can see what the crate lands on plays"). Built on the celebrations' pose engine
# (celebration_rig.py, celebration_animations.py).
#
#   Crate_Open  2.0 s, the WHOLE body, feet planted: starts HOLDING the crate at the waist (open palms flat on its
#               sides), looks down, squats and sets it down, reaches to its two front latches and flicks them open, then
#               leans back a little as the lid flies up (user 2026-11-29: no picking it up first). CrateOpening (client)
#               puts the crate in the hands from the start (sized to each body's grip), sets it on the floor on SetDown,
#               and snaps the latches and the lid on the events.
#
# The crate, in the character's floor frame (x right, y up, z forward is NEGATIVE; the character at the origin facing -z):
# the Shop's crate model is 5.36 wide, 2.98 tall, 3.6 deep (measured in Studio 2026-11-29, without its platform); at
# CRATE_SCALE 0.4 it is 2.14 x 1.19 x 1.44, its centre at CRATE_AT, its near face (the latches) at z = -1.33, clear of the
# biggest belly; its latches 0.65 either side of the middle, 0.8 above its bottom.
#   blender -b --factory-startup --python art/scripts/crate_animations.py -- [preview folder]
# writes art/animations/Crate_Open.rbxmx; publish with art/scripts/upload_animations.py (ask the user first).
# Check: anim_qa.py with QA_ANIM=Crate_Open, QA_BUILDS=Skinny,Fat,Muscular,BigBuff (Character Animation Quality §5.0).
import importlib.util
import os
import re
import sys

_HERE = os.path.dirname(os.path.abspath(__file__)) if "__file__" in globals() else r"D:\Powerlifting Roblox\art\scripts"
_spec = importlib.util.spec_from_file_location("celebration_animations", os.path.join(_HERE, "celebration_animations.py"))
C = importlib.util.module_from_spec(_spec)
_spec.loader.exec_module(C)
R = C.R
K, mx, mx_w = C.K, C.mx, C.mx_w

CRATE_SCALE = 0.4
CRATE_AT = (0.0, 0.6, -2.05)         # the crate's centre on the floor (floor frame; v1 at -1.8 cramped the latch reach)
HALF_W = 5.36 * CRATE_SCALE / 2      # 1.07
NEAR_Z = CRATE_AT[2] + 3.6 * CRATE_SCALE / 2   # -1.33: the near face, with the latches
LATCH_X, LATCH_Y = 1.62 * CRATE_SCALE, (2.31 - 0.30) * CRATE_SCALE   # 0.65, 0.80 above the crate's bottom

# the hands wide, hugging the crate's sides (block units: on the real bodies the same joint turns land narrower, Skinny's at
# +-0.65 from +-1.15 here, 2026-11-29; the game measures where each body's hands land and fits the crate between them)
GRIP_X = 1.85
GRIP_Z = CRATE_AT[2] + 0.2           # a little toward the near half of the side
HIGH_Z = GRIP_Z + 0.15               # lifted, it comes a little closer
LOW_Y = 0.6                          # the grip with the crate on the floor
HIGH_Y = 2.15                        # the grip with the crate lifted to the waist


def grip(y, z=GRIP_Z):
    return {"lh": ("floor", (-GRIP_X, y, z)), "rh": ("floor", (GRIP_X, y, z))}


ELBOW_LIFT = (-1.0, -0.25, 0.05)     # elbows out to the sides and a little down, never behind
PALMS_IN = (0.0, 0.0)                # palms facing in, onto the crate's sides
CROUCH = dict(pos=(0.0, -1.35, 0.25), lean=34, cbend=10, up=-4)
STAND_HOLD = dict(pos=(0.0, -0.25, 0.05), lean=8, cbend=2, up=0)

# The latches: both hands on the near face's top corners, then flicked up and out (palms forward, fingers up).
LATCH_HANDS = {"lh": ("floor", (-LATCH_X, LATCH_Y + 0.15, NEAR_Z + 0.1)), "rh": ("floor", (LATCH_X, LATCH_Y + 0.15, NEAR_Z + 0.1))}
# the flick: up and OUT, over the crate (v1 pulled the hands back in against the body)
FLICK_HANDS = {"lh": ("floor", (-LATCH_X - 0.3, LATCH_Y + 0.6, NEAR_Z - 0.05)),
               "rh": ("floor", (LATCH_X + 0.3, LATCH_Y + 0.6, NEAR_Z - 0.05))}
# as the lid flies: open hands up in front at chest height, a "whoa" (chest frame)
WHOA = C.both(C.B((-1.65, 0.1, -1.1)))   # (v2 at 0.35 sat at the face, like a guard; v3 close together read as still holding)
ELBOW_WHOA = (-1.0, -0.45, 0.1)
LATCH_CROUCH = dict(pos=(0.0, -1.2, 0.2), lean=28, cbend=8, up=6)
ELBOW_LATCH = (-1.0, -0.6, 0.1)

# Events the game listens for (CrateOpening): the crate is in the hands from the start (user 2026-11-29: "The lifter picks
# up the crate, then puts it back down, Make it where he just puts it down. then opens it"), then put down, latches, lid.
EVENTS = [(0.0, "Holding"), (0.75, "SetDown"), (1.05, "Latches"), (1.25, "Lid")]

CLIPS = {}


def clip(name, length, keys, layers=(), only=None, looped=False):
    c = R.Clip(name, length, keys, layers, clothed=True)
    CLIPS[name] = (c, only, looped)
    return c


clip("Open", 2.0, [
    K(0.0, with_=grip(HIGH_Y, HIGH_Z), le=ELBOW_LIFT, re=mx(ELBOW_LIFT), lw=PALMS_IN, rw=mx_w(PALMS_IN), **STAND_HOLD),
    K(0.25, with_=grip(HIGH_Y, HIGH_Z), pos=(0.0, -0.3, 0.05), lean=10, up=-10),      # holding it, looking down
    K(0.75, with_=grip(LOW_Y), le=ELBOW_LIFT, re=mx(ELBOW_LIFT), **CROUCH),          # sets it down
    K(0.95, with_=LATCH_HANDS, le=ELBOW_LATCH, re=mx(ELBOW_LATCH), lw=(20, 0), rw=mx_w((20, 0)), **LATCH_CROUCH),
    K(1.15, with_=FLICK_HANDS, lw=(-40, 0), rw=mx_w((-40, 0))),        # flicks the latches open
    K(1.4, with_=WHOA, le=ELBOW_WHOA, re=mx(ELBOW_WHOA), lw=(0, 0), rw=mx_w((0, 0)), pos=(0.0, -0.8, 0.3), lean=10,
      cbend=-6, up=16),                                                  # leans back as the lid flies up
    K(2.0, with_=WHOA, pos=(0.0, -0.8, 0.3), lean=10, cbend=-6, up=16),
])


def export(c, only, looped):
    path, frames = R.export(c, only=only, looped=looped)
    out = os.path.join(os.path.dirname(path), f"Crate_{c.name}.rbxmx")
    text = open(path, encoding="utf-8").read()
    text = re.sub(r"<string name=\"Name\">Celebrate_%s</string>" % c.name, f"<string name=\"Name\">Crate_{c.name}</string>", text, 1)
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
