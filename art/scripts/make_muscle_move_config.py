# make_muscle_move_config.py: writes src/shared/Config/MuscleMoveAnimations.luau from the uploaded muscle-body
# celebrations, reactions and walk-outs.
#
#   python art/scripts/make_muscle_move_config.py
#
# Reads  art/animations/MuscleMoves/uploaded_ids.txt   "Muscle_<kg>_<plain|max>_<Move> rbxassetid://<number>"
#        (art/scripts/upload_animations.py --ids writes it), and
#        art/animations/MuscleMoves/walk_speeds.txt    "<kg>_<plain|max> <walk style> <studs a second>".
# A Move is the clip's own file name: Celebrate_<celebration id> or Entrance_Walk_<style>.
# Do not edit the Luau file's ids by hand: upload, then run this again.
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
IDS = ROOT / "art" / "animations" / "MuscleMoves" / "uploaded_ids.txt"
SPEEDS = ROOT / "art" / "animations" / "MuscleMoves" / "walk_speeds.txt"
SHARED = ROOT / "art" / "animations" / "MuscleMoves" / "shared.txt"
OUT = ROOT / "src" / "shared" / "Config" / "MuscleMoveAnimations.luau"

sets, speeds = {}, {}
for line in IDS.read_text(encoding="utf-8").splitlines():
    m = re.match(r"Muscle_(\d+)_(plain|max)_(\w+)\s+(rbxassetid://\d+)$", line.strip())
    if m:
        sets.setdefault((int(m.group(1)), m.group(2)), {})[m.group(3)] = m.group(4)
for line in SPEEDS.read_text(encoding="utf-8").splitlines():
    m = re.match(r"(\d+)_(plain|max)\s+(\w+)\s+([\d.]+)$", line.strip())
    if m:
        speeds.setdefault((int(m.group(1)), m.group(2)), {})[m.group(3)] = float(m.group(4))
# Bodies that play another body's file of a move (muscle_moves/share.py, pack.py): "<move> <body> <whose file>".
if SHARED.exists():
    body = lambda b: (int(b.split("_")[0]), b.split("_")[1])
    for line in SHARED.read_text(encoding="utf-8").splitlines():
        if line.strip() and not line.startswith("#"):
            move, who, source = line.split()
            got = sets.get(body(source), {}).get(move)
            if got:
                sets.setdefault(body(who), {}).setdefault(move, got)
classes = sorted({kg for kg, _ in sets})

out = ['''--!strict
--[[
	MuscleMoveAnimations
	Shared / Config

	THE MUSCLE BODY'S OWN CELEBRATIONS, REACTIONS AND WALK-OUTS (GAME_DESIGN.md 38.2: muscle bodies only). A cartoon
	clip played on a muscle body lands its hands in the wrong places: the muscle arm is shorter, the bodies run from a
	chest 0.55 deep to 1.25, and the head sits low between the shoulders. So each clip is solved again for each solved
	body (art/scripts/muscle_moves, celebration_animations.py and entrance_animations.py with LIFTER_RIG=v2), its hands
	turned as in the approved clip (art/scripts/muscle_hand_direction.py), checked (anim_qa.py) and uploaded with the
	user's OK ("Yes, upload", 2026-12-10).

	One SET per solved body, "<kg>_plain" (untrained, with its fat from 66 kg up) and "<kg>_max" (fully trained), as
	MuscleLiftAnimations has. A lifter gets the set of the NEAREST solved class, "max" when their three lift levels
	average a half or more. A MOVE is the clip's own name: "Celebrate_<CelebrationConfig id>" or
	"Entrance_Walk_<EntranceConfig style>", "Entrance_Hype_<move>", "Entrance_Touch_GameFace" or "Emote_<EmoteConfig
	id>". Bodies whose own solves come out alike share one file (muscle_moves/share.py). A move this module has no file for plays the original animation, exactly
	as before. Looks only: nothing here affects a lift, a result or a reward.

	WRITTEN BY art/scripts/make_muscle_move_config.py from art/animations/MuscleMoves/uploaded_ids.txt and
	walk_speeds.txt. Do not edit the ids by hand: upload, then run the script again.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local ClothesConfig = require(Config:WaitForChild("ClothesConfig"))
local CelebrationConfig = require(Config:WaitForChild("CelebrationConfig"))
local EntranceConfig = require(Config:WaitForChild("EntranceConfig"))
local EmoteConfig = require(Config:WaitForChild("EmoteConfig"))
local CeremonyConfig = require(Config:WaitForChild("CeremonyConfig"))
local GearStatsConfig = require(Config:WaitForChild("GearStatsConfig"))
local HerculesHoldConfig = require(Config:WaitForChild("HerculesHoldConfig"))
local LocalMeetConfig = require(Config:WaitForChild("LocalMeetConfig"))
local NationalsConfig = require(Config:WaitForChild("NationalsConfig"))
local WornGearConfig = require(Config:WaitForChild("WornGearConfig"))

local MuscleMoveAnimations = {}

export type Set = {
	moves: { [string]: string },
	-- studs a second each walk-out of this body was made for (its legs are longer than the cartoon body's)
	walkSpeeds: { [string]: number },
}
''']
out.append("MuscleMoveAnimations.Classes = { " + ", ".join(str(k) for k in classes) + " }\n")
out.append("MuscleMoveAnimations.Sets = {")
for kg, build in sorted(sets, key=lambda k: (k[0], k[1] != "plain")):
    moves = sets[(kg, build)]
    out.append('\t["%d_%s"] = {' % (kg, build))
    out.append("\t\tmoves = {")
    for name in sorted(moves):
        out.append('\t\t\t%s = "%s",' % (name, moves[name]))
    out.append("\t\t},")
    sp = speeds.get((kg, build), {})
    out.append("\t\twalkSpeeds = { " + ", ".join("%s = %g" % (k, v) for k, v in sorted(sp.items())) + " },")
    out.append("\t},")
out.append("} :: { [string]: Set }\n")
# The bodies whose file for a move is ANOTHER GESTURE (celebration_animations.py _BIG_ARMS: the biggest arms were thrown
# wide instead of going on the head). Keep in step with that rule: the solver prints "VARIANT wide" for such a body.
# EMPTY since the arms were slimmed (user 2026-12-10, "B, 30% slimmer"): every body holds its head. Was, for 93, 105 and
# 120 kg trained: MissHandsOnHead, ReliefRoar, LightsArmsWideHeadHands, HeadClampRoar, RecordJumpRoar, DisbeliefPrayer.
VARIANTS = {}
out.append("-- Bodies whose version of a move is another gesture ({ Celebrate_X = { [\"120_max\"] = \"wide\" } }). None now.")
out.append("MuscleMoveAnimations.Variants = {")
for name in sorted(VARIANTS):
    out.append("	%s = { " % name + ", ".join('["%d_%s"] = "%s"' % (kg, build, v) for (kg, build), v in sorted(VARIANTS[name].items())) + " },")
out.append("} :: { [string]: { [string]: string } }" + chr(10))
out.append('''local function digits(id: string?): string?
	return if id then string.match(id, "%d+$") else nil
end

-- The ORIGINAL animation of each move (the cartoon clip the game's configs name), by its number, and each muscle file
-- back to its move: so any code holding an animation id can ask for this body's version of the same move.
local moveOfOriginal: { [string]: string } = {}
local moveOfOwn: { [string]: string } = {}
for _, set in pairs(MuscleMoveAnimations.Sets) do
	for move, id in pairs(set.moves) do
		local key = digits(id)
		if key then
			moveOfOwn[key] = move
		end
	end
end
-- (the hype moves' files are named for the move, EntranceConfig for the whole walk-out)
local HYPE_OF: { [string]: string } = { Belt = "Default", Flex = "Swagger", ChestSlap = "Hype", NeckRoll = "Stomp",
	OverheadClap = "ArmUp", WingsV = "Airplane", TrapSlap = "RaiseRoof", CrowdLift = "CrowdLift", ChalkRitual = "SuperHeavy",
	WarCrouch = "WarCry" }
-- (the player's other clips, 2026-12-11: chalking up, the Nationals curtain, the Hercules Hold, a plate carried, a crate
-- opened, the bench shirt's arms, the medal ceremony. "Ceremony_Ref_PlaceMedal" is the REFEREE's clip for a lifter of
-- this height: ask for it with the lifter)
local OTHERS: { [string]: string } = {
	Chalk_Lifter = LocalMeetConfig.Chalk.LifterAnimationId,
	Nationals_FlowState = NationalsConfig.FlowAnimationId,
	Nationals_CurtainPart = NationalsConfig.CurtainPartAnimationId,
	Hold_Hercules = HerculesHoldConfig.Animations.Hold,
	Hold_HerculesDrop = HerculesHoldConfig.Animations.Drop,
	Carry_FoodTray = "rbxassetid://107112559176114", -- (HoldService.CarryAnimationId)
	Crate_Open = GearStatsConfig.CrateOpen.AnimationId,
	BenchShirt_ArmsForward = WornGearConfig.BenchShirtArmsAnimation,
	Ceremony_Lifter_ReceiveMedal = CeremonyConfig.Animations.LifterReceiveMedal,
	Ceremony_Lifter_Handshake = CeremonyConfig.Animations.LifterHandshake,
	Ceremony_Lifter_StepUp = CeremonyConfig.Animations.LifterStepUp,
	Ceremony_Ref_PlaceMedal = CeremonyConfig.Animations.RefPlaceMedal,
}
local function original(move: string): string?
	local celebration = string.match(move, "^Celebrate_(.+)$")
	if celebration then
		local entry = CelebrationConfig.get(celebration)   -- (a celebration or a miss reaction)
		return entry and entry.animationId
	end
	local walk = string.match(move, "^Entrance_Walk_(.+)$")
	if walk then
		local entrance = EntranceConfig.Entrances[walk]
		return entrance and entrance.walkAnimationId
	end
	local emote = string.match(move, "^Emote_(.+)$")
	if emote then
		local entry = EmoteConfig.byId[emote]
		return entry and entry.animationId
	end
	local hype = string.match(move, "^Entrance_Hype_(.+)$")
	if hype then
		local entrance = EntranceConfig.Entrances[HYPE_OF[hype] or hype]
		return entrance and entrance.hypeAnimationId
	end
	if OTHERS[move] then
		return OTHERS[move]
	end
	if move == "Entrance_Touch_GameFace" then
		return EntranceConfig.QuickTouch.animationId
	end
	return nil
end
do
	local seen: { [string]: boolean } = {}
	for _, set in pairs(MuscleMoveAnimations.Sets) do
		for move in pairs(set.moves) do
			if not seen[move] then
				seen[move] = true
				local key = digits(original(move))
				if key then
					moveOfOriginal[key] = move
				end
			end
		end
	end
end

-- The set for a body of `classKg` at `levels` (squat, deadlift, bench; each 0..1), or nil (nothing uploaded).
function MuscleMoveAnimations.setFor(classKg: number?, levels: Vector3?): Set?
	local kg: number = if classKg then classKg else 59
	local trained = levels ~= nil and (levels.X + levels.Y + levels.Z) / 3 >= 0.5
	local best: number? = nil
	for _, solved in ipairs(MuscleMoveAnimations.Classes) do
		if best == nil or math.abs(solved - kg) < math.abs(best - kg) then
			best = solved
		end
	end
	if best == nil then
		return nil
	end
	local first = if trained then "max" else "plain"
	return MuscleMoveAnimations.Sets[string.format("%d_%s", best, first)]
		or MuscleMoveAnimations.Sets[string.format("%d_%s", best, if trained then "plain" else "max")]
end

-- `character`'s set, or nil when it is not a muscle body.
function MuscleMoveAnimations.forCharacter(character: Instance?): Set?
	if character == nil or character:GetAttribute(ClothesConfig.MuscleBodyAttribute) ~= true then
		return nil
	end
	local kg = character:GetAttribute(ClothesConfig.MuscleClassAttribute)
	local levels = character:GetAttribute(ClothesConfig.MuscleStatsAttribute)
	return MuscleMoveAnimations.setFor(if typeof(kg) == "number" then kg else nil,
		if typeof(levels) == "Vector3" then levels else nil)
end

-- The name of the other gesture `character`'s body has for `move` ("wide"), or nil when its version is the usual one.
function MuscleMoveAnimations.variantOf(character: Instance?, move: string): string?
	local set = MuscleMoveAnimations.forCharacter(character)
	local variants = MuscleMoveAnimations.Variants[move]
	if set and variants then
		for name, variant in pairs(variants) do
			if MuscleMoveAnimations.Sets[name] == set then
				return variant
			end
		end
	end
	return nil
end

-- The move an animation id belongs to ("Celebrate_FistSalute"), whether it is the original or a muscle body's, or nil.
function MuscleMoveAnimations.moveOf(animationId: string?): string?
	local key = digits(animationId)
	return if key then moveOfOriginal[key] or moveOfOwn[key] else nil
end

-- `character`'s own version of the animation `animationId` (the original the configs name), or `animationId` itself
-- when the character is not a muscle body or that move has no muscle version.
function MuscleMoveAnimations.swap(character: Instance?, animationId: string): string
	local set = MuscleMoveAnimations.forCharacter(character)
	local move = if set then MuscleMoveAnimations.moveOf(animationId) else nil
	local own = if set and move then set.moves[move] else nil
	return if own and own ~= "" then own else animationId
end

-- `character`'s own walk-out for the walk `animationId` and the speed it was made for, or `animationId`, `speed` unchanged.
function MuscleMoveAnimations.walk(character: Instance?, animationId: string, speed: number?): (string, number?)
	local set = MuscleMoveAnimations.forCharacter(character)
	local move = if set then MuscleMoveAnimations.moveOf(animationId) else nil
	local own = if set and move then set.moves[move] else nil
	if set == nil or move == nil or own == nil or own == "" then
		return animationId, speed
	end
	local style = string.match(move, "^Entrance_Walk_(.+)$")
	return own, (if style then set.walkSpeeds[style] else nil) or speed
end

-- Whether two animation ids are the same move (one may be the original and the other a muscle body's version).
function MuscleMoveAnimations.sameMove(a: string?, b: string?): boolean
	if a == nil or b == nil then
		return false
	end
	if digits(a) == digits(b) then
		return true
	end
	local move = MuscleMoveAnimations.moveOf(a)
	return move ~= nil and move == MuscleMoveAnimations.moveOf(b)
end

-- Every muscle body's version of the original animation `animationId` (for code that keys things by animation id).
function MuscleMoveAnimations.versionsOf(animationId: string?): { string }
	local move = MuscleMoveAnimations.moveOf(animationId)
	local ids: { string } = {}
	if move then
		for _, set in pairs(MuscleMoveAnimations.Sets) do
			local id = set.moves[move]
			if id and id ~= "" then
				table.insert(ids, id)
			end
		end
	end
	return ids
end

return MuscleMoveAnimations
''')
text = "\n".join(out)
OUT.write_text(text, encoding="utf-8", newline="\n")
print("wrote", OUT, ":", len(sets), "sets,", sum(len(v) for v in sets.values()), "animations, classes", classes)
