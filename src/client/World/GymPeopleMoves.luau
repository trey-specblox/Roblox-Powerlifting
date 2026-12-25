--!strict
--[[
	GymPeopleMoves
	Client / World

	What the people in the gym do in their rooms (GymPeopleConfig, user 2026-12-23: "put them in interactive areas like
	one npc can be in the sauna"). CoachActivities moves them with the coaches, each on every player's own screen and only
	when near. A hand that works on something is really on it (ArmReach): `figure.work` is the spot on the counter, the
	towels, the leg being massaged.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local HandShapeConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("HandShapeConfig"))
local ArmReach = require(script.Parent:WaitForChild("ArmReach"))
local Puff = require(script.Parent:WaitForChild("Puff"))

local GymPeopleMoves = {}

local V = Vector3.new

export type Pose = { [string]: Vector3 }
export type Figure = {
	root: BasePart,
	joints: { [string]: AnimationConstraint },
	work: Vector3?,
}
type SetPose = (figure: any, from: Pose, to: Pose, share: number, breath: number) -> ()
type Move = (figure: Figure, t: number, pose: (Pose) -> ()) -> ()

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- 0 outside [from, to] of a `cycle` seconds long round, 1 inside, easing over `ease` at both ends.
local function during(t: number, cycle: number, from: number, to: number, ease: number): number
	local at = t % cycle
	return smooth((at - from) / ease) * smooth((to - at) / ease)
end

local DOWN = -Vector3.yAxis
-- The middle of a hand lying flat is this far above what it lies on.
local LIES = 0.13

local function ways(figure: Figure): (Vector3, Vector3)
	local at = figure.root.CFrame
	return at.LookVector, at.RightVector
end

-- Both hands flat on the work, `r` and `l` = (to the right, ahead, up) from its middle.
local function handsOn(figure: Figure, r: Vector3, l: Vector3, share: number?)
	local ahead, right = ways(figure)
	local work = figure.work
	if work == nil then
		return
	end
	for side, off in pairs({ Right = r, Left = l }) do
		local out = if side == "Right" then right else -right
		local spot = work + right * off.X + ahead * off.Y + V(0, off.Z + LIES, 0)
		ArmReach.place(figure.root, figure.joints, side, spot, out * 0.8 - ahead * 0.7 + DOWN * 0.4,
			ahead - out * 0.25, DOWN, share)
	end
end

local MOVES: { [string]: Move } = {}

-- At the front desk: types, reads the screen, and looks up with a wave now and then.
function MOVES.Desk(figure, t, pose)
	local wave = during(t, 13, 8, 11.6, 0.6)
	local look = 14 * math.sin(t * 0.5)
	pose({ Waist = V(-7 * (1 - wave), 0, 0), Neck = V(-13 * (1 - wave) + 3 * wave, look * (1 - wave), 0),
		RS = V(0, -90 * wave, 96 * wave), RE = V(100 * wave, 0, 0), LS = V(4, 0, 6), LE = V(10, 0, 0) })
	local tap = math.max(0, math.sin(t * 11)) * 0.05 * math.max(0, math.sin(t * 0.9))
	handsOn(figure, V(0.34, 0, tap), V(-0.34, 0, 0.05 - tap), 1)
	if wave > 0 then
		-- (the right arm leaves the keys for the wave: upper arm level, the forearm up, swinging)
		local ahead, right = ways(figure)
		local head = ArmReach.head(figure.root, figure.joints)
		if head then
			local swing = 0.28 * math.sin(t * 7)
			ArmReach.place(figure.root, figure.joints, "Right",
				head.Position + right * (1.45 + swing) + V(0, 0.35, 0) + ahead * 0.35, right + DOWN * 0.6,
				V(0, 1, 0) + right * swing * 1.2, ahead, wave)
		end
	end
end

-- Behind the cafe counter: wipes it in circles with a cloth, then stands up and looks over the room.
function MOVES.Wipe(figure, t, pose)
	local up = during(t, 12, 8, 11.4, 0.7)
	pose({ Waist = V(-9 * (1 - up), 0, 0), Neck = V(-16 * (1 - up) + 2, 26 * up * math.sin(t * 1.1), 0) })
	local go = 1 - up
	handsOn(figure, V(0.38 + 0.24 * math.cos(t * 3.4) * go, 0.16 * math.sin(t * 3.4) * go, 0.15), V(-0.62, -0.12, 0))
end

-- Behind the supplement bar: shakes a shaker hard, then holds it and looks up.
function MOVES.Shake(figure, t, pose)
	local shake = during(t, 9, 1, 5.4, 0.35)
	pose({ Neck = V(2, 12 * math.sin(t * 0.8), 0), Waist = V(0, 3 * shake * math.sin(t * 13), 0) })
	local ahead, right = ways(figure)
	local chest = ArmReach.chest(figure.root, figure.joints)
	if chest == nil then
		return
	end
	local lift = 0.17 * shake * math.sin(t * 26)
	ArmReach.place(figure.root, figure.joints, "Right",
		chest.Position + right * 0.95 + ahead * 1.15 + V(0, 0.25 + 0.35 * shake + lift, 0), right * 0.8 + DOWN,
		ahead - right * 0.4, -right - ahead * 0.4)
	local work = figure.work
	if work then
		ArmReach.place(figure.root, figure.joints, "Left", work - right * 0.6 + V(0, LIES, 0), -right * 0.8 - ahead * 0.7,
			ahead + right * 0.2, DOWN)
	end
end

-- Folding cloth on a table or desk: smooths it out from the middle, folds the sides in, pats it flat.
function MOVES.Fold(figure, t, pose)
	local at = t % 7
	local wide, high, near = 0.24, 0, 0
	if at < 3 then
		wide = 0.22 + 0.26 * (0.5 - 0.5 * math.cos(at / 1.5 * math.pi * 2))
	elseif at < 4.4 then
		local u = math.sin((at - 3) / 1.4 * math.pi)
		wide, high = 0.24 + 0.24 * u, 0.32 * u
	elseif at < 5.6 then
		high = 0.09 * math.abs(math.sin((at - 4.4) / 1.2 * math.pi * 2))
	else
		near = -0.05
	end
	local up = during(t, 21, 16, 19.5, 0.8)
	pose({ Waist = V(-9 + 6 * up, 0, 0), Neck = V(-17 + 19 * up, 18 * up, 0) })
	handsOn(figure, V(wide, near, high + 0.05), V(-wide, near, high + 0.05))
end

-- Sports massage: both hands press along the calves on the table, one after the other.
function MOVES.Massage(figure, t, pose)
	pose({ Waist = V(-10 + 3 * math.sin(t * 2.2), 0, 0), Neck = V(-14, 0, 0) })
	local a, b = math.sin(t * 2.2), math.sin(t * 2.2 + math.pi)
	handsOn(figure, V(0.34, 0.10 * a, 0.03 - 0.04 * a), V(-0.34, 0.10 * b, 0.03 - 0.04 * b))
end

-- Lying face down on the massage table: only the breath, the feet pointed.
function MOVES.Lie(figure, t, pose)
	pose({ Waist = V(1.2 * math.sin(t * 1.3), 0, 0), RS = V(0, 0, 9), LS = V(0, 0, 9) })
	for _, side in ipairs({ "Right", "Left" }) do
		local ankle = figure.joints[side .. "Ankle"]
		if ankle then
			ankle.Transform = CFrame.Angles(math.rad(-58), 0, 0)
		end
	end
end

-- On the cafe bench with a mug: a sip, the mug back down, a look round.
function MOVES.Drink(figure, t, pose)
	local sip = during(t, 11, 2, 5.2, 0.9)
	pose({ Neck = V(5 * sip, 20 * (1 - sip) * math.sin(t * 0.7), 0) })
	local ahead, right = ways(figure)
	local head, work = ArmReach.head(figure.root, figure.joints), figure.work
	if head == nil or work == nil then
		return
	end
	local mouth = head.Position + head.LookVector * 0.92 - head.UpVector * 0.34 + right * 0.12
	local spot = (work + right * 0.35 + V(0, 0.32, 0)):Lerp(mouth, sip)
	ArmReach.place(figure.root, figure.joints, "Right", spot, right + DOWN * 0.7,
		(ahead - right * (0.3 + 0.7 * sip) + V(0, 0.35 * sip, 0)), -right - ahead * (0.3 + 0.7 * sip))
end

-- Halden: trims his lantern, holds it up to look at the flame and over the room, then lets it hang and looks round.
function MOVES.Lantern(figure, t, pose)
	local up = during(t, 18, 8, 12.6, 1.3) -- the lantern held high
	local rest = during(t, 18, 13.2, 17.6, 1.1) -- ...hanging at his side
	local trim = math.clamp(1 - up - rest, 0, 1)
	local look = math.sin((t % 18 - 13.2) / 4.4 * math.pi * 2)
	pose({ Waist = V(-5 * trim + 2 * up, 5 * up + 7 * rest * look, 0),
		Neck = V(-17 * trim + 7 * up - 2 * rest, -8 * trim + 13 * up * math.sin(t * 0.9) + 26 * rest * look, 0),
		RS = V(3 * math.sin(t * 1.3), 0, 9), RE = V(12, 0, 0) })
	local ahead, right = ways(figure)
	local chest = ArmReach.chest(figure.root, figure.joints)
	if chest == nil then
		return
	end
	-- (the hand stays level, palm down over the ring, so the lantern always hangs straight)
	local swing = 0.05 * math.sin(t * 1.7)
	local near = chest.Position + ahead * 1.75 - right * 0.45 + V(0, 0.42, 0)
	local high = chest.Position + ahead * 1.7 - right * 1.25 + V(0, 1.75, 0)
	local low = chest.Position + ahead * 0.55 - right * 1.75 + V(0, -1.25, 0)
	local spot = near:Lerp(high, up):Lerp(low, rest) + right * swing
	ArmReach.place(figure.root, figure.joints, "Left", spot, -right + DOWN * (0.9 - 0.5 * up), ahead - right * 0.25 * rest, DOWN)
	if trim > 0 then
		-- (thumb and finger at the lamp's little wheel, turning it a few degrees at a time)
		local turn = math.sin(t * 5.2) * math.max(0, math.sin(t * 1.1))
		ArmReach.place(figure.root, figure.joints, "Right", near + right * 0.62 + V(0, -0.72 + 0.03 * turn, 0) - ahead * 0.10,
			right + DOWN * 0.8, ahead - right * 0.55 + V(0, 0.22 * turn, 0), -right - ahead * 0.35, trim)
	end
end

-- Rorik: a pattern on his drum, the sticks up at his ears and down again, then both high and a stick pointed at the
-- riders, then he listens to the room with his arms open.
local STROKES = { -- beats (at 124 a minute) of a round, which hand
	{ 0, 1 }, { 1, -1 }, { 1.5, 1 }, { 2, -1 }, { 3, 1 }, { 3.5, -1 }, { 4, 1 }, { 5, -1 }, { 5.5, 1 }, { 6, -1 },
	{ 6.5, 1 }, { 7, -1 }, { 7.25, 1 }, { 7.5, -1 }, { 7.75, 1 },
}
local BEAT = 60 / 124
-- How far up a stick is `t` seconds into the round: 0 on the skin, 1 at the ear.
local function lifted(t: number, side: number): number
	local since, till = math.huge, math.huge
	for _, stroke in ipairs(STROKES) do
		if stroke[2] == side then
			local at = stroke[1] * BEAT
			if at <= t then
				since = t - at
			elseif till == math.huge then
				till = at - t
			end
		end
	end
	-- (falls fast and late, springs back a little by itself, then the arm lifts it)
	local down = smooth(till / 0.13)
	local back = 0.28 * smooth(since / 0.07) + 0.72 * smooth((since - 0.05) / 0.34)
	return math.min(down, back)
end
-- A soft tap from his drum for every stroke (made in ElevenLabs), only when the player is near enough to hear it.
local TAP_ID, TAP_HEARD = "rbxassetid://102740225229162", 45
local taps: { [Instance]: { at: number, sounds: { Sound }, turn: number } } = {}
local function tap(root: BasePart, into: number, playing: boolean)
	local last = -1
	for i, stroke in ipairs(STROKES) do
		if stroke[1] * BEAT <= into then
			last = i
		end
	end
	local mine = taps[root]
	if mine == nil then
		mine = { at = last, sounds = {}, turn = 0 }
		taps[root] = mine
		for i = 1, 3 do
			local sound = Instance.new("Sound")
			sound.Name, sound.SoundId, sound.Volume = "DrumTap", TAP_ID, 0.22
			sound.RollOffMode, sound.RollOffMinDistance, sound.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 9, TAP_HEARD
			sound.Parent = root
			mine.sounds[i] = sound
		end
		root.Destroying:Once(function()
			taps[root] = nil
		end)
	end
	if last ~= mine.at then
		mine.at = last
		local camera = workspace.CurrentCamera
		if playing and last > 0 and camera and (camera.CFrame.Position - root.Position).Magnitude < TAP_HEARD then
			mine.turn = mine.turn % #mine.sounds + 1
			local sound = mine.sounds[mine.turn]
			sound.PlaybackSpeed = if STROKES[last][2] == 1 then 1 else 0.92
			sound:Play()
		end
	end
end
function MOVES.Drum(figure, t, pose)
	local at = t % 11
	local play = smooth((at + 0.02) / 0.02) * smooth((4.35 - at) / 0.45) + smooth((at - 10.45) / 0.5)
	play = math.clamp(play, 0, 1)
	local call = smooth((at - 4.0) / 0.5) * smooth((7.3 - at) / 0.6)
	local hear = math.clamp(1 - play - call, 0, 1)
	local nod = math.abs(math.sin(at / BEAT * math.pi / 2))
	tap(figure.root, at % (8 * BEAT), at < 4.1 and play > 0.6)
	pose({ Waist = V(-9 * play + 5 * call - 2 * hear, -16 * call + 4 * play * math.sin(at * 3.2), 0),
		Neck = V(-6 * play + 5 * nod * play + 4 * call - 5 * hear, -30 * call + 34 * hear * math.sin((at - 7) * 1.5), 8 * hear) })
	local ahead, right = ways(figure)
	local chest = ArmReach.chest(figure.root, figure.joints)
	if chest == nil then
		return
	end
	for side, out in pairs({ Right = 1, Left = -1 }) do
		local across = right * out
		local up = math.max(lifted(at % (8 * BEAT), out), 1 - play)
		-- (playing: from over the skin up to beside the ear)
		local low = chest.Position + ahead * 1.18 + across * 0.72 + V(0, -0.93, 0)
		local high = chest.Position + ahead * 0.95 + across * 1.32 + V(0, 0.95, 0)
		local spot = low:Lerp(high, up)
		local pitch = math.rad(-68 + 104 * up)
		-- (calling: the right stick swings round to the riders on his right, the left stays up)
		local callSpot, callPitch, callAhead = chest.Position + ahead * 0.85 + across * 1.25 + V(0, 1.15, 0), math.rad(40), ahead
		if out == 1 then
			callSpot = chest.Position + ahead * 1.05 + right * 1.55 + V(0, 0.28 + 0.12 * math.sin(at * 9) * call, 0)
			callPitch = math.rad(-46 + 10 * math.sin(at * 9))
			callAhead = (ahead * 0.5 + right).Unit
		end
		-- (listening: the arms low and open, palms turned up a little)
		local hearSpot = chest.Position + ahead * 0.75 + across * 1.55 + V(0, -0.95 + 0.05 * math.sin(t * 1.4), 0)
		spot = spot * play + callSpot * call + hearSpot * hear
		pitch = pitch * play + callPitch * call + math.rad(-18) * hear
		local way = (ahead * play + callAhead * call + (ahead + across * 0.6).Unit * hear + across * -0.14 * play).Unit
		local fingers = way * math.cos(pitch) + V(0, math.sin(pitch), 0)
		ArmReach.place(figure.root, figure.joints, side, spot, across * 0.9 + DOWN * 0.8 - ahead * 0.2, fingers,
			-across + DOWN * 0.35 - V(0, 0.9 * hear * -1, 0))
	end
end

-- Ryo: stands easy and looks over the room; now and then a hand comes up, he looks at it, and closes it. Then a slow roll of
-- the neck, the hand at the back of it.
function MOVES.Oath(figure, t, pose)
	local cycle = 17
	local at = t % cycle
	local look = during(t, cycle, 4.2, 9.0, 0.75)
	local neck = during(t, cycle, 11.2, 14.6, 0.7)
	local shut = at > 6.6 and at < 8.5
	local around = 24 * math.sin(t * 0.42) * (1 - look) * (1 - neck)
	pose({ Waist = V(-2 * look + 2 * neck, 4 * math.sin(t * 0.42) * (1 - look), 0),
		Neck = V(-13 * look - 7 * neck, around - 12 * look + 10 * neck * math.sin((at - 11) * 1.8), 7 * neck) })
	local ahead, right = ways(figure)
	local chest = ArmReach.chest(figure.root, figure.joints)
	if chest == nil then
		return
	end
	if look > 0 then
		ArmReach.place(figure.root, figure.joints, "Right", chest.Position + ahead * 1.75 + right * 0.62 + V(0, 0.12, 0),
			right * 0.8 + DOWN * 0.7, ahead * 0.35 + V(0, 0.85, 0) - right * 0.2, -ahead + V(0, 0.25, 0), look)
	end
	if neck > 0 then
		local head = ArmReach.head(figure.root, figure.joints)
		if head then
			ArmReach.place(figure.root, figure.joints, "Left",
				head.Position - head.LookVector * 0.72 - head.RightVector * 0.42 - head.UpVector * 0.55,
				-right + ahead * 0.35 + V(0, 0.4, 0), head.RightVector * 0.9 + V(0, 0.25, 0), head.LookVector, neck)
		end
	end
	local model = figure.root.Parent
	local shape = if shut then "Fist" else nil
	if model and model:GetAttribute(HandShapeConfig.HeldAttributes.Right) ~= shape then
		model:SetAttribute(HandShapeConfig.HeldAttributes.Right, shape)
	end
end

--[[
	HARUKI SENPU AND HIS TWO COPIES (References/Haruki Senpu (Naruto) Study.md): all three throw punches in time. The lazy one
	stops and yawns. The keen one goes faster and faster until it bursts; Haruki laughs, folds his hands into the sign, and
	there it is again. One clock for all three, so they answer each other.
]]
local COPY_CYCLE = 19
local BURST, SIGN, BACK = 9.6, 12.6, 13.7
local GUARD = { RS = V(48, 0, 10), RE = V(104, 0, 0), LS = V(48, 0, 10), LE = V(104, 0, 0), Neck = V(2, 0, 0), Waist = V(-4, 0, 0) }
local LOOSE = { RS = V(4, 0, 9), RE = V(12, 0, 0), LS = V(4, 0, 9), LE = V(12, 0, 0), Neck = V(2, 0, 0), Waist = V(0, 0, 0) }
local function mixed(a: Pose, b: Pose, share: number): Pose
	local out = {}
	for joint, from in pairs(a) do
		out[joint] = from:Lerp(b[joint] or Vector3.zero, share)
	end
	return out
end
-- One punch after the other at `beat` (one a second = 1): `beat` counts punches.
local function punches(beat: number): Pose
	local out = table.clone(GUARD)
	local right = math.floor(beat) % 2 == 0
	local u = beat % 1
	local go = if u < 0.28 then smooth(u / 0.28) else 1 - smooth((u - 0.34) / 0.5)
	local arm, elbow = if right then "RS" else "LS", if right then "RE" else "LE"
	out[arm], out[elbow] = V(48 + 42 * go, 0, 10 - 6 * go), V(104 - 98 * go, 0, 0)
	out.Waist = V(-4, (if right then 16 else -16) * go, 0)
	out.Neck = V(2, (if right then -12 else 12) * go, 0)
	return out
end
local function fists(figure: Figure, shut: boolean)
	local model = figure.root.Parent
	if model and (model:GetAttribute(HandShapeConfig.HeldAttributes.Right) == "Fist") ~= shut then
		model:SetAttribute(HandShapeConfig.HeldAttributes.Right, if shut then "Fist" else nil)
		model:SetAttribute(HandShapeConfig.HeldAttributes.Left, if shut then "Fist" else nil)
	end
end
-- The sign: the right hand upright before the chest, the left one lying across in front of it.
local function handSign(figure: Figure, share: number)
	local chest = ArmReach.chest(figure.root, figure.joints)
	if chest == nil or share <= 0 then
		return
	end
	local ahead, right = ways(figure)
	ArmReach.place(figure.root, figure.joints, "Right", chest.Position + ahead * 1.22 + right * 0.10 + V(0, 0.16, 0), right * 0.9 + DOWN * 0.5, V(0, 1, 0), -right, share)
	ArmReach.place(figure.root, figure.joints, "Left", chest.Position + ahead * 1.58 - right * 0.16 + V(0, 0.06, 0), -right * 0.9 + DOWN * 0.5, right, -ahead, share)
end
local function copyClock(): number
	return workspace:GetServerTimeNow() % COPY_CYCLE
end

function MOVES.Copies(figure, _t, pose)
	local at = copyClock()
	local fight = 1 - smooth((at - BURST - 0.1) / 0.35) + smooth((at - 16.6) / 0.8)
	local laugh = smooth((at - BURST - 0.5) / 0.4) * (1 - smooth((at - SIGN + 0.5) / 0.4))
	local sign = smooth((at - SIGN) / 0.3) * (1 - smooth((at - BACK - 0.6) / 0.4))
	local now = mixed(LOOSE, punches(at * 1.35), math.clamp(fight, 0, 1))
	-- (turned to the one that burst, on his left as he stands; shaking with laughter)
	now.Neck += V((9 + 4 * math.sin(at * 17)) * laugh, -38 * laugh - 22 * smooth((at - BACK) / 0.3) * (1 - smooth((at - 16) / 0.6)), 0)
	now.Waist += V(5 * laugh + 1.5 * laugh * math.sin(at * 17), -10 * laugh, 0)
	pose(now)
	fists(figure, fight > 0.5)
	handSign(figure, sign)
	if laugh > 0 then
		-- (a hand on the back of the head)
		local head = ArmReach.head(figure.root, figure.joints)
		if head then
			local ahead, right = ways(figure)
			ArmReach.place(figure.root, figure.joints, "Right", head.Position - head.LookVector * 0.80 + head.RightVector * 0.46 - head.UpVector * 0.10,
				right + V(0, 0.7, 0) - ahead * 0.2, -head.RightVector * 0.8 + V(0, 0.5, 0), head.LookVector, laugh)
		end
	end
end

function MOVES.CopyLazy(figure, _t, pose)
	local at = copyClock()
	local bored = smooth((at - 4.4) / 0.6) * (1 - smooth((at - BURST - 0.25) / 0.25))
	local jump = smooth((at - BURST - 0.05) / 0.12) * (1 - smooth((at - BURST - 1.6) / 0.6))
	local work = (1 - smooth((at - 4.0) / 0.5)) + smooth((at - 15) / 0.8)
	local now = mixed(LOOSE, punches(at * 1.35 - 0.18), math.clamp(work, 0, 1))
	local yawn = bored * smooth((at - 5.6) / 0.7) * (1 - smooth((at - 8.4) / 0.6))
	now.Neck += V(-6 * bored + 20 * yawn, 24 * bored * math.sin(at * 0.8) * (1 - yawn) - 44 * jump, 6 * bored)
	now.Waist += V(-4 * bored + 9 * yawn + 6 * jump, -12 * jump, 0)
	now.LS += V(26 * jump, 0, 40 * jump + 56 * yawn)
	now.RS += V(26 * jump, 0, 40 * jump)
	now.LE += V(20 * jump + 70 * yawn, 0, 0)
	pose(now)
	fists(figure, work > 0.5)
	if yawn > 0 then
		local head = ArmReach.head(figure.root, figure.joints)
		if head then
			local ahead, right = ways(figure)
			ArmReach.place(figure.root, figure.joints, "Right", head.Position + head.LookVector * 0.92 - head.UpVector * 0.34, right * 0.8 + DOWN * 0.6,
				-right * 0.75 + V(0, 0.5, 0), -ahead, yawn)
		end
	end
end

local burstShown: { [any]: boolean } = {}
function MOVES.CopyKeen(figure, _t, pose)
	local at = copyClock()
	local gone = at > BURST and at < BACK
	local model = figure.root.Parent
	if model and (burstShown[figure] or false) ~= gone then
		burstShown[figure] = gone
		Puff.burst(figure.root.Position + V(0, 0.2, 0), 7, 0.45)
		Puff.hide(model, gone)
	end
	if gone then
		return
	end
	-- (faster and faster: the punches counted so they never jump)
	local quick = math.max(0, at - 5)
	local beat = at * 1.35 + (if at < BURST then quick * quick * 0.42 else 0)
	local fresh = smooth((at - BACK) / 0.2) * (1 - smooth((at - 15.6) / 0.6))
	local now = mixed(punches(beat), LOOSE, fresh)
	now.Neck += V(6 * fresh, 30 * fresh, 0)
	now.RS += V(130 * fresh, 0, 12 * fresh)
	pose(now)
	fists(figure, fresh < 0.5)
end

--[[
	SUN WUKONG (Goku) ON HIS CLOUD: flat on his belly, floating at eye height, a cheek on his hand, his feet kicking in the
	air behind him. Three big bites of a peach, chewing with his whole head, then a grin and a look round the room. The cloud
	hangs on his hips, so the two bob as one. (Legs crossed tore the skirt and the trousers, Studio 2026-12-25.)
]]
function MOVES.CloudFeast(figure, t, pose)
	local cycle = 12.5
	local at = t % cycle
	local bite = 0
	for _, moment in ipairs({ 0.4, 2.7, 5.0 }) do
		bite = math.max(bite, smooth((at - moment) / 0.45) * smooth((moment + 1.35 - at) / 0.5))
	end
	local chew = during(t, cycle, 1.2, 8.2, 0.4) * (1 - bite) * math.sin(t * 13)
	local happy = during(t, cycle, 8.2, 12.2, 0.7)
	if figure.joints.Root then
		figure.joints.Root.Transform = CFrame.new(0, 0.13 * math.sin(t * 1.5), 0)
			* CFrame.Angles(0, 0, math.rad(2.4 * math.sin(t * 0.8))) * CFrame.Angles(math.rad(-80 + 1.6 * math.sin(t * 1.1)), 0, 0)
	end
	-- (each foot swings up over the seat and back, one after the other, quicker when he is happy)
	local kick = t * 2.1 + 1.2 * math.sin(t * 0.7)
	local right, left = 0.5 + 0.5 * math.sin(kick), 0.5 - 0.5 * math.sin(kick)
	pose({ Waist = V(20 + 2 * happy, 0, 3 * math.sin(t * 0.8)),
		Neck = V(38 - 4 * bite + 2.5 * chew + 4 * happy, 20 * happy * math.sin(t * 1.1) + 4 * (1 - happy) * math.sin(t * 0.6), 6 * (1 - bite)) })
	for side, up in pairs({ Right = right, Left = left }) do
		local hip, knee, ankle = figure.joints[side .. "Hip"], figure.joints[side .. "Knee"], figure.joints[side .. "Ankle"]
		if hip and knee and ankle then
			hip.Transform = CFrame.Angles(math.rad(-4), 0, math.rad(if side == "Right" then 4 else -4))
			knee.Transform = CFrame.Angles(math.rad(-(24 + 76 * up)), 0, 0)
			ankle.Transform = CFrame.Angles(math.rad(-26), 0, 0)
		end
	end
	local head = ArmReach.head(figure.root, figure.joints)
	if head == nil then
		return
	end
	local ahead, across = ways(figure)
	local mouth = head.Position + head.LookVector * 1.02 - head.UpVector * 0.36 + head.RightVector * 0.16
	local low = head.Position + ahead * 0.95 + across * 1.15 + V(0, -0.95 + 0.03 * chew, 0)
	ArmReach.place(figure.root, figure.joints, "Right", low:Lerp(mouth, bite), across + DOWN * 1.4, ahead * 0.8 - across * 0.8 + V(0, 0.5, 0),
		-across - ahead * 0.4)
	ArmReach.place(figure.root, figure.joints, "Left", head.Position - head.RightVector * 0.84 - head.UpVector * 0.40 + head.LookVector * 0.16, DOWN - across * 0.5,
		head.UpVector + head.RightVector * 0.12, head.RightVector)
end

-- Alternate dumbbell curls, palms in, with a breather after eight.
function MOVES.Curl(figure, t, pose)
	local at = t % 22
	local r, l = 0, 0
	if at < 16 then
		local part = at % 4
		r = math.sin(math.clamp(part / 2, 0, 1) * math.pi)
		l = math.sin(math.clamp((part - 2) / 2, 0, 1) * math.pi)
	end
	local rest = during(t, 22, 16.5, 21.5, 0.6)
	pose({ RS = V(10 * r, 0, 13), RE = V(4 + 122 * r, 0, 0), LS = V(10 * l, 0, 13), LE = V(4 + 122 * l, 0, 0),
		Waist = V(1.5 * (r + l), 2 * (l - r), 0), Neck = V(-3 + 6 * rest, 26 * rest * math.sin(t * 0.9), 0) })
end

-- In the sauna, hands on the thighs: heavy breaths, then the back of a hand across the forehead.
function MOVES.Sauna(figure, t, pose)
	local breath = math.sin(t * 1.9)
	local wipe = during(t, 14, 8, 10.6, 0.7)
	pose({ Waist = V(-2 + 1.6 * breath, 0, 0), Neck = V(-7 + 3 * breath + 7 * wipe, 12 * (1 - wipe) * math.sin(t * 0.45), 0) })
	if wipe > 0 then
		local ahead, right = ways(figure)
		local head = ArmReach.head(figure.root, figure.joints)
		if head then
			local across = math.clamp((t % 14 - 8.6) / 1.4, 0, 1)
			ArmReach.place(figure.root, figure.joints, "Right",
				head.Position + head.LookVector * 0.84 + head.UpVector * 0.42 + right * (-0.3 + 0.75 * across),
				right + V(0, 0.2, 0), -right + V(0, 0.25, 0), ahead, wipe)
		end
	end
end

-- In the cold plunge, arms out along the rim: shivers, blows out, gets hold of it, shivers again.
function MOVES.Plunge(figure, t, pose)
	local cold = 0.35 + 0.65 * during(t, 10, 0, 6.5, 1)
	local shiver = cold * math.sin(t * 47)
	pose({ Waist = V(1.0 * shiver, 1.2 * shiver, 0), Neck = V(5 + 1.6 * shiver, 10 * math.sin(t * 0.6), 0) })
	local ahead, right = ways(figure)
	local work = figure.work
	if work then
		for side, s in pairs({ Right = 1, Left = -1 }) do
			ArmReach.place(figure.root, figure.joints, side, work + right * s * 1.86 + V(0, LIES, 0), V(0, -0.4, 0) - ahead,
				right * s + ahead * 0.55, DOWN)
		end
	end
end

GymPeopleMoves.Moves = MOVES

return GymPeopleMoves
