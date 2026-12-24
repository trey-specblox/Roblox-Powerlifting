--!strict
--[[
	GymPeopleMoves
	Client / World

	What the people in the gym do in their rooms (GymPeopleConfig, user 2026-12-23: "put them in interactive areas like
	one npc can be in the sauna"). CoachActivities moves them with the coaches, each on every player's own screen and only
	when near. A hand that works on something is really on it (ArmReach): `figure.work` is the spot on the counter, the
	towels, the leg being massaged.
]]

local ArmReach = require(script.Parent:WaitForChild("ArmReach"))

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
