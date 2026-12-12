"""qa_all.py <solved folder, e.g. batch/v3> <tag> "<bodies>" ["<clips>" or all] [jobs] : anim_qa numbers and pictures for every muscle
move on every body. The hands follow the game's own timeline (HandShapeConfig), the pictured moments are found in the
clip itself (the poses it holds, and the closest the hands come together), the limits are the ones the user accepted.
One line a pair in <animconv>/qa_<tag>/results.txt; pictures in qa_<tag>/<body>_<clip>/.   (needs numpy; Git Bash or cmd)"""
import concurrent.futures, math, os, re, subprocess, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), ".."))
import muscle_hand_direction as mh

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
A, R = "D:/ClaudeScratch/animconv", "D:/ClaudeScratch/refit"
BLENDER = "D:/blender-5.4.0-alpha+main.a7d5c84e251a-windows.amd64-release/blender.exe"
SCALE = {53: 6.6, 59: 7.2, 66: 7.4, 74: 7.6, 83: 7.8, 93: 8.0, 105: 8.3, 120: 8.6}

# THE ACCEPTED LOOKS (rules doc 5.0): (kind, clip) -> limits by heaviest class they hold up to
# (2026-12-11: user kept every overlap of the 66-120 re-solve, pictures art/previews/Overlaps_66-120_*.png; written by accept_c6.py)
ACCEPTED = {
    (1, 'Celebrate_AreYouNotEntertained'): [(120, {'upper_in_head': 0.22})],
    (0, 'Celebrate_ArmsUpBounce'): [(120, {'arm_in_body': 0.18})],
    (1, 'Celebrate_ArmsUpBounce'): [(120, {'upper_in_head': 0.19})],
    (0, 'Celebrate_BackRollLegsUp'): [(120, {'arm_in_body': 0.19})],
    (1, 'Celebrate_BackRollLegsUp'): [(120, {'arm_in_body': 0.29, 'upper_in_head': 0.2})],
    (0, 'Celebrate_BowAndRise'): [(120, {'arm_in_body': 0.2})],
    (1, 'Celebrate_BowAndRise'): [(120, {'arm_in_body': 0.45, 'upper_in_head': 0.22})],
    (0, 'Celebrate_ChalkClapPump'): [(120, {'arm_in_body': 0.26})],
    (1, 'Celebrate_ChalkClapPump'): [(120, {'upper_in_head': 0.42})],
    (0, 'Celebrate_ChalkClapRightHere'): [(120, {'arm_in_body': 0.18})],
    (1, 'Celebrate_ChalkClapRightHere'): [(120, {'arm_in_body': 0.26, 'upper_in_head': 0.21})],
    (0, 'Celebrate_CrouchRoarJump'): [(120, {'arm_in_body': 0.19})],
    (1, 'Celebrate_CrouchRoarJump'): [(120, {'arm_in_body': 0.3, 'upper_in_head': 0.19})],
    (1, 'Celebrate_CrowdPleaser'): [(120, {'upper_in_head': 0.19})],
    (1, 'Celebrate_CrucifixTears'): [(120, {'upper_in_head': 0.21})],
    (0, 'Celebrate_DisbeliefPrayer'): [(120, {'arm_in_body': 0.23})],
    (1, 'Celebrate_DisbeliefPrayer'): [(120, {'arm_in_body': 0.29, 'upper_in_head': 0.24})],
    (0, 'Celebrate_ExitFistPump'): [(120, {'arm_in_body': 0.36})],
    (1, 'Celebrate_ExitFistPump'): [(120, {'arm_in_body': 0.41})],
    (0, 'Celebrate_FistsBesideHead'): [(120, {'arm_in_body': 0.23})],
    (1, 'Celebrate_FistsBesideHead'): [(120, {'arm_in_body': 0.17, 'upper_in_head': 0.21})],
    (1, 'Celebrate_FistsChestCeilingRoar'): [(120, {'arm_in_body': 0.31, 'upper_in_head': 0.21})],
    (1, 'Celebrate_GorillaRoar'): [(120, {'arm_in_body': 0.26, 'upper_in_head': 0.23})],
    (0, 'Celebrate_Gunslinger'): [(120, {'arm_in_body': 0.21})],
    (1, 'Celebrate_Gunslinger'): [(120, {'arm_in_body': 0.32, 'upper_in_head': 0.17})],
    (0, 'Celebrate_HammerFistRoar'): [(120, {'arm_in_body': 0.21})],
    (1, 'Celebrate_HammerFistRoar'): [(120, {'arm_in_body': 0.31, 'upper_in_head': 0.21})],
    (0, 'Celebrate_HeadClampRoar'): [(120, {'arm_in_body': 0.21, 'upper_in_head': 0.14})],
    (1, 'Celebrate_HeadClampRoar'): [(120, {'arm_in_body': 0.17, 'upper_in_head': 0.23})],
    (0, 'Celebrate_HopSkyPunch'): [(120, {'arm_in_body': 0.27})],
    (1, 'Celebrate_HopSkyPunch'): [(120, {'arm_in_body': 0.18, 'upper_in_head': 0.18})],
    (1, 'Celebrate_HunchedDance'): [(120, {'arm_in_body': 0.4})],
    (0, 'Celebrate_LeapAndBow'): [(120, {'arm_in_body': 0.27})],
    (1, 'Celebrate_LeapAndBow'): [(120, {'arm_in_body': 0.24, 'elbow_back_raised': 0.54})],
    (1, 'Celebrate_LightsArmsUp'): [(120, {'upper_in_head': 0.18})],
    (0, 'Celebrate_LightsArmsWideHeadHands'): [(120, {'arm_in_body': 0.18})],
    (1, 'Celebrate_LightsArmsWideHeadHands'): [(120, {'arm_in_body': 0.2, 'upper_in_head': 0.22})],
    (1, 'Celebrate_LongVHold'): [(120, {'upper_in_head': 0.19})],
    (1, 'Celebrate_MilitarySalute'): [(120, {'upper_in_head': 0.2})],
    (0, 'Celebrate_MissArmSwipe'): [(120, {'arm_in_body': 0.21})],
    (1, 'Celebrate_MissArmSwipe'): [(120, {'arm_in_body': 0.21})],
    (1, 'Celebrate_MissHandsOnHead'): [(83, {'arm_in_body': 0.28, 'upper_in_head': 0.24})],
    (1, 'Celebrate_OneKneeFistPumps'): [(83, {'upper_in_head': 0.16}), (120, {'upper_in_head': 0.4})],
    (0, 'Celebrate_PointAndPrance'): [(120, {'arm_in_body': 0.19})],
    (1, 'Celebrate_PointAndPrance'): [(120, {'arm_in_body': 0.23, 'upper_in_head': 0.23, 'elbow_hyper': 10.18})],
    (0, 'Celebrate_RackSideRoar'): [(120, {'arm_in_body': 0.2})],
    (1, 'Celebrate_RackSideRoar'): [(120, {'arm_in_body': 0.24, 'upper_in_head': 0.23})],
    (0, 'Celebrate_RecordJumpRoar'): [(120, {'arm_in_body': 0.23})],
    (1, 'Celebrate_RecordJumpRoar'): [(120, {'arm_in_body': 0.29, 'upper_in_head': 0.21})],
    (1, 'Celebrate_ReliefRoar'): [(120, {'arm_in_body': 0.18, 'upper_in_head': 0.15, 'elbow_hyper': 10.24})],
    (1, 'Celebrate_Shhh'): [(120, {'upper_in_head': 0.16})],
    (0, 'Celebrate_SkyFingerArmsCrossed'): [(120, {'arm_in_body': 0.3})],
    (1, 'Celebrate_SkyFingerArmsCrossed'): [(120, {'arm_in_body': 0.5, 'upper_in_head': 0.24})],
    (1, 'Celebrate_SkyPoint'): [(120, {'upper_in_head': 0.19})],
    (0, 'Celebrate_SkyPointChalkYes'): [(120, {'arm_in_body': 0.24})],
    (1, 'Celebrate_SkyPointChalkYes'): [(120, {'arm_in_body': 0.34, 'upper_in_head': 0.21})],
    (0, 'Celebrate_StageEdgeDoubleBiceps'): [(120, {'arm_in_body': 0.32})],
    (1, 'Celebrate_StageEdgeDoubleBiceps'): [(120, {'arm_in_body': 0.46, 'upper_in_head': 0.15})],
    (1, 'Celebrate_ThankYouWave'): [(120, {'upper_in_head': 0.21})],
    (0, 'Celebrate_VStrutRoar'): [(120, {'arm_in_body': 0.19})],
    (1, 'Celebrate_VStrutRoar'): [(120, {'arm_in_body': 0.36, 'upper_in_head': 0.18})],
    (0, 'Celebrate_WingspanBiceps'): [(120, {'arm_in_body': 0.17})],
    (1, 'Celebrate_WingspanBiceps'): [(120, {'arm_in_body': 0.27, 'upper_in_head': 0.13})],
    (1, 'Celebrate_WingspanCrunch'): [(120, {'arm_in_body': 0.2})],
    (1, 'Ceremony_Lifter_Handshake'): [(120, {'upper_in_head': 0.14})],
    (0, 'Chalk_Lifter'): [(120, {'arm_in_body': 0.22})],
    (1, 'Chalk_Lifter'): [(120, {'arm_in_body': 0.42, 'upper_in_head': 0.24})],
    (0, 'Crate_Open'): [(120, {'arm_in_body': 0.28})],
    (1, 'Crate_Open'): [(120, {'arm_in_body': 0.21})],
    (1, 'Emote_ChalkClap'): [(120, {'upper_in_head': 0.23, 'arm_in_body': 0.23})],
    (1, 'Emote_MostMuscular'): [(120, {'arm_in_body': 0.31, 'upper_in_head': 0.14})],
    (1, 'Emote_PointLaugh'): [(120, {'upper_in_head': 0.15})],
    (0, 'Emote_TrapSlap'): [(120, {'upper_in_head': 0.3})],
    (1, 'Emote_TrapSlap'): [(120, {'upper_in_head': 0.36})],
    (1, 'Emote_Wave'): [(120, {'upper_in_head': 0.21})],
    (0, 'Entrance_Hype_Belt'): [(120, {'arm_in_body': 0.2})],
    (1, 'Entrance_Hype_Belt'): [(120, {'arm_in_body': 0.3, 'upper_in_head': 0.22})],
    (0, 'Entrance_Hype_ChalkRitual'): [(120, {'arm_in_body': 0.24, 'upper_in_head': 0.16})],
    (1, 'Entrance_Hype_ChalkRitual'): [(120, {'arm_in_body': 0.32, 'upper_in_head': 0.24, 'elbow_hyper': 10.95})],
    (0, 'Entrance_Hype_ChestSlap'): [(120, {'arm_in_body': 0.22})],
    (1, 'Entrance_Hype_ChestSlap'): [(120, {'arm_in_body': 0.17})],
    (0, 'Entrance_Hype_CrowdLift'): [(120, {'elbow_back': 0.78})],
    (1, 'Entrance_Hype_CrowdLift'): [(120, {'upper_in_head': 0.19})],
    (0, 'Entrance_Hype_Flex'): [(120, {'arm_in_body': 0.18})],
    (0, 'Entrance_Hype_NeckRoll'): [(120, {'arm_in_body': 0.19})],
    (1, 'Entrance_Hype_NeckRoll'): [(120, {'arm_in_body': 0.21, 'upper_in_head': 0.22})],
    (0, 'Entrance_Hype_OverheadClap'): [(120, {'arm_in_body': 0.18})],
    (1, 'Entrance_Hype_OverheadClap'): [(120, {'arm_in_body': 0.33, 'upper_in_head': 0.23})],
    (0, 'Entrance_Hype_TrapSlap'): [(120, {'arm_in_body': 0.25})],
    (1, 'Entrance_Hype_TrapSlap'): [(120, {'arm_in_body': 0.21, 'upper_in_head': 0.22})],
    (0, 'Entrance_Hype_WarCrouch'): [(120, {'elbow_back': 0.81})],
    (1, 'Entrance_Hype_WingsV'): [(120, {'upper_in_head': 0.21})],
    (0, 'Entrance_Touch_GameFace'): [(120, {'arm_in_body': 0.2})],
    (1, 'Entrance_Touch_GameFace'): [(120, {'arm_in_body': 0.35, 'upper_in_head': 0.22})],
    (1, 'Entrance_Walk_ArmUp'): [(120, {'upper_in_head': 0.2})],
    (1, 'Entrance_Walk_RaiseRoof'): [(120, {'upper_in_head': 0.2})],
    (0, 'Nationals_CurtainPart'): [(120, {'arm_in_body': 0.19})],
    (1, 'Nationals_CurtainPart'): [(120, {'upper_in_head': 0.25})],
}
# (2026-12-11, the 85%-flatter chest: the chest-touching moves re-solved on the trained bodies; the user saw
#  art/previews/Chest85_overlaps_to_accept.png and said "Keep and upload". Raised to those values + 0.01, elbows + 0.1.)
for _key, _extra in {
    (1, 'Celebrate_AreYouNotEntertained'): {'arm_in_body': 0.20},
    (1, 'Celebrate_BowAndRise'): {'arm_in_body': 0.57},
    (1, 'Celebrate_DisbeliefPrayer'): {'arm_in_body': 0.30, 'elbow_hyper': 10.61},
    (1, 'Celebrate_SkyFingerArmsCrossed'): {'arm_in_body': 0.51, 'upper_in_head': 0.29, 'elbow_hyper': 11.39},
    (1, 'Celebrate_ThankYouWave'): {'upper_in_head': 0.26},
}.items():
    _rows = ACCEPTED.setdefault(_key, [(120, {})])
    _last = dict(_rows[-1][1])
    for _kind, _v in _extra.items():
        _last[_kind] = max(_last.get(_kind, 0.0), _v)
    _rows[-1] = (_rows[-1][0], _last)


def timelines():
    """clip -> [(side, shape, from, to)] as HandShapeConfig shows them (open in between)"""
    s = open(os.path.join(ROOT, "src/shared/Config/HandShapeConfig.luau"), encoding="utf-8").read()
    out = {}
    for block, prefix in (("CELEBRATIONS", "Celebrate_"), ("EMOTES", "Emote_")):
        body = s[s.index("local %s:" % block):]
        body = body[:body.index("\n}\n")]
        for name, spans in re.findall(r"^\t(\w+) = \{(.*?)\},", body, re.M):
            out[prefix + name] = [(("Left", "Right") if w == "both" else (w.capitalize(),), sh, float(a), float(b))
                                  for w, a, b, sh in re.findall(r'(both|left|right)\(([\d.]+), ([\d.]+), "(\w+)"\)', spans)]
    out["Entrance_Hype_Flex"] = [(("Left", "Right"), "Fist", 0.5, 2.0)]
    return out


def shapes(clip, lines):
    spans = {"Left": [], "Right": []}
    for sides, shape, a, b in lines.get(clip, []):
        for side in sides:
            spans[side].append((a, min(b, 99.0), shape))
    text = []
    for side, got in spans.items():
        t = 0.0
        for a, b, shape in sorted(got):
            if a > t:
                text.append("%s:Open:%g:%g" % (side, t, a))
            text.append("%s:%s:%g:%g" % (side, shape, a, b))
            t = b
        if t < 99:
            text.append("%s:Open:%g:99" % (side, t))
    return ";".join(text)


def moments(path, most=5):
    """times worth a look: held poses that are not just standing, and the hands' closest moment"""
    fr = mh.keyframes(open(path, encoding="utf-8").read())
    parts = [p for p in ("UpperTorso", "LowerTorso", "LeftUpperArm", "LeftLowerArm", "RightUpperArm", "RightLowerArm", "LeftUpperLeg", "Head")
             if p in fr[0][1]]
    T = np.array([t for t, _ in fr])
    ang = lambda a, b: math.degrees(math.acos(max(-1, min(1, (np.trace(a.T @ b) - 1) / 2))))
    off, speed = [], []
    for i, (t, p) in enumerate(fr):
        off.append(sum(ang(np.eye(3), p[q][0]) for q in parts if "Head" not in q and q in p))
        j = max(0, i - 1)
        speed.append(sum(ang(fr[j][1][q][0], p[q][0]) for q in parts if q in p and q in fr[j][1]) / max(1e-3, T[i] - T[j]) if i else 999)
    score = np.array(speed) + np.where(np.array(off) < 60, 5000, 0)
    gap = max(0.3, T[-1] / 10)
    picks = []
    for i in np.argsort(score):
        if score[i] < 4999 and all(abs(T[i] - x) > gap for x in picks):
            picks.append(float(T[i]))
        if len(picks) == most:
            break
    return sorted(picks) or [float(T[len(T) // 2])]


def blend_of(x):
    kg, st = x.split("_")
    b = "max" if st == "1" else "plain"
    got = "%s/bodies/c%s_%s.blend" % (R, kg, b)
    # (bodies_flat: the trained bodies with the 85%-flatter chest, 2026-12-11, flatten_chest.py; last wins)
    for k in ("bodies_mid", "bodies_fat", "bodies_game", "bodies_flat"):
        p = "%s/%s/c%s_%s.blend" % (R, k, kg, b)
        if os.path.exists(p):
            got = p
    if os.environ.get("QA_BODIES"):                    # (another folder of check bodies, for trying a body change)
        got = "%s/c%s_%s.blend" % (os.environ["QA_BODIES"], kg, b)
    return got


def one(x, clip, row, tag, lines, extra):
    path = "%s/%s/%s/%s.rbxmx" % (A, row, x, clip)
    if not os.path.exists(path):
        return "%s %s: MISSING" % (x, clip)
    kg, st = (int(v) for v in x.split("_"))
    o = "%s/qa_%s/%s_%s" % (A, tag, x, clip)
    os.makedirs(o, exist_ok=True)
    env = dict(os.environ, TEMP="D:/ClaudeScratch/tmp", TMP="D:/ClaudeScratch/tmp", QA_ANIM=clip, QA_CLASS=str(kg), QA_ARMS=str(st),
               QA_MUSCLE="1", QA_BUILDS="Skinny", QA_OUTFIT="none", QA_FOLDERS="%s=%s/%s/%s" % (os.path.basename(row), A, row, x),
               QA_VIEWS="front,side,threequarter", QA_TILE="300,400", QA_VIEW_SCALE=str(SCALE[kg]), QA_SHAPES=shapes(clip, lines),
               QA_TIMES=",".join("%.3f:" % t for t in moments(path)))
    if os.environ.get("QA_NUMBERS"):                    # (numbers for every body, one small picture: three times as fast)
        env.update(QA_VIEWS="threequarter", QA_TIMES=env["QA_TIMES"].split(",")[0], QA_MESH_EVERY="3")
    for top, lim in ACCEPTED.get((st, clip), []):
        if kg <= top:
            env["QA_FAIL_LIMITS"] = ";".join("%s=%g" % kv for kv in lim.items())
            break
    env.update(extra)
    with open(o + "/log.txt", "w", encoding="utf-8") as f:
        subprocess.run([BLENDER, "-b", "--gpu-backend", "opengl", blend_of(x), "--python", os.path.join(ROOT, "art/scripts/anim_qa.py"),
                        "--", o], stdout=f, stderr=subprocess.STDOUT, env=env, cwd=ROOT)
    got = re.findall(r"^\[AnimQA\] ((?:PASS|FAIL).*)$", open(o + "/log.txt", encoding="utf-8", errors="replace").read(), re.M)
    return "%s %s: %s" % (x, clip, got[0] if got else "NO RESULT")


def main(row, tag, bodies, clips="all", jobs="8"):
    lines = timelines()
    bodies = bodies.split()
    if clips == "all":
        clips = sorted({f[:-6] for x in bodies for f in os.listdir("%s/%s/%s" % (A, row, x)) if f.endswith(".rbxmx")})
    else:
        clips = clips.split()
    extra = dict(kv.split("=", 1) for kv in os.environ.get("QA_EXTRA", "").split("|") if "=" in kv)
    os.makedirs("%s/qa_%s" % (A, tag), exist_ok=True)
    with concurrent.futures.ThreadPoolExecutor(int(jobs)) as pool, open("%s/qa_%s/results.txt" % (A, tag), "a", encoding="utf-8") as f:
        work = [pool.submit(one, x, c, row, tag, lines, extra) for c in clips for x in bodies]
        for w in concurrent.futures.as_completed(work):
            f.write(w.result() + "\n")
            f.flush()
    print("QA_ALL DONE", len(work))


if __name__ == "__main__":
    main(*sys.argv[1:])
