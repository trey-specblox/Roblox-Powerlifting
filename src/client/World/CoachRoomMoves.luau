--!strict
--[[
	CoachRoomMoves
	Client / World

	What the coaches do in their rooms with their hands on something real (user 2026-12-26: "have gym owner sitting down
	behind a big desk with his legs kicked up or something. Do that for all the other rooms they cant just be boring"):

		FeetUp   the Gym Owner leans back with his heels on his desk, a hand behind his head, a mug in the other; he looks
		         at whoever comes in and lifts the mug to them
		Teach    a coach draws a squat on the chalkboard, line by line, turns to the class and explains it, wipes it off
		Plan     the same on the whiteboard, with a marker: the weight going up to meet day
		Polish   rubs the big cup with a cloth, breathes on it, leans back to look at it, a glint
		Relax    popcorn on the sofa in front of the meet replays (MeetReplayTV): stops chewing while the lift is on, throws a
		         fist up when it is good, a hand on the head when it is not
		snap     (Film, CoachActivities) the camera's flash

	CoachActivities plays them on every player's own screen, only when near. `figure.work` is the spot on the desk, the
	board, the cup. Hands and heels are put there by ArmReach, so each coach's own build reaches it in its own way.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")

local CoachRoomsConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("CoachRoomsConfig"))
local ArmReach = require(script.Parent:WaitForChild("ArmReach"))
local GymPeopleMoves = require(script.Parent:WaitForChild("GymPeopleMoves"))
local MeetReplayTV = require(script.Parent:WaitForChild("MeetReplayTV"))

local CoachRoomMoves = {}

type Figure = GymPeopleMoves.Figure
type Pose = { [string]: Vector3 }

local V = Vector3.new
local DOWN = -Vector3.yAxis
local during, ways, workSound = GymPeopleMoves.during, GymPeopleMoves.ways, GymPeopleMoves.workSound
local Sounds = CoachRoomsConfig.Sounds

local MOVES: { [string]: (Figure, number, (Pose) -> ()) -> () } = {}

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

-- True once each time the figure's clock `t` passes `at` in a round of `cycle` seconds.
local passed: { [BasePart]: { [string]: number } } = {}
local function once(figure: Figure, key: string, t: number, cycle: number, at: number): boolean
	local mine = passed[figure.root]
	if mine == nil then
		mine = {}
		passed[figure.root] = mine
		figure.root.Destroying:Once(function()
			passed[figure.root] = nil
		end)
	end
	local round = math.floor((t - at) / cycle)
	local before = mine[key]
	mine[key] = round
	-- (a move that was not played for a while does not catch up)
	return before ~= nil and round == before + 1 and (t - at) % cycle < 0.5
end

-- ======================================================================= the Gym Owner, feet up

-- How far the head has to turn to look at the player, in degrees (left is plus), and 0..1 how much they are there.
local looking: { [BasePart]: { turn: number, share: number, near: boolean, cheers: number } } = {}
local function lookAtPlayer(figure: Figure, within: number): (number, number, number)
	local state = looking[figure.root]
	if state == nil then
		state = { turn = 0, share = 0, near = false, cheers = -100 }
		looking[figure.root] = state
		figure.root.Destroying:Once(function()
			looking[figure.root] = nil
		end)
	end
	local character = Players.LocalPlayer.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local there, turn = false, 0
	if root and root:IsA("BasePart") then
		local to = figure.root.CFrame:PointToObjectSpace(root.Position)
		if to.Magnitude < within and to.Z < 0 then
			there = true
			turn = math.clamp(math.deg(math.atan2(-to.X, -to.Z)), -52, 52)
		end
	end
	if there and not state.near then
		state.cheers = os.clock()
	end
	state.near = there
	state.share += ((if there then 1 else 0) - state.share) * 0.06
	state.turn += ((if there then turn else 0) - state.turn) * 0.07
	return state.turn, state.share, os.clock() - state.cheers
end

function MOVES.FeetUp(figure, t, pose)
	local joints, root, work = figure.joints, figure.root, figure.work
	local ahead, right = ways(figure)
	if joints.Root == nil or work == nil then
		return
	end
	local turn, seen, since = lookAtPlayer(figure, 26)
	local cycle = 17
	local sip = during(t, cycle, 9, 12.4, 0.9)
	local cheers = smooth((since - 0.3) / 0.5) * smooth((2.6 - since) / 0.7)
	sip *= 1 - cheers
	local nod = cheers * math.sin(since * 7) * 4
	-- (leaning back in the chair, rocking a little)
	local lean = 17 + 1.3 * math.sin(t * 0.9)
	joints.Root.Transform = CFrame.Angles(math.rad(lean), 0, 0)
	pose({ Waist = V(-2, 0, 0), Neck = V(-lean + 4 + 7 * sip + nod, turn * 0.85 + (1 - seen) * 12 * math.sin(t * 0.5), 4 * (1 - seen)) })

	-- the heels on the desk, side by side, the toes up and out; the feet keep a slow beat, one after the other
	for side, s in pairs({ Right = 1, Left = -1 }) do
		local beat = math.max(0, math.sin(t * 2.6 + (if s > 0 then 0 else 1.4))) * during(t, cycle, 1, 8.6, 1)
		local ankle = work + right * s * 0.72 + V(0, 0.44, 0)
		local toes = (V(0, 1, 0) + ahead * (0.30 + 0.24 * beat) + right * s * (0.26 + 0.05 * math.sin(t * 1.1))).Unit
		ArmReach.leg(root, joints, side, ankle, V(0, 1, 0) + right * s * 0.25, toes, -ahead)
	end

	local head, chest = ArmReach.head(root, joints), ArmReach.chest(root, joints)
	if head == nil or chest == nil then
		return
	end
	-- the left hand behind his head, the elbow out
	ArmReach.place(root, joints, "Left", head.Position - head.LookVector * 0.62 - head.RightVector * 0.62 - head.UpVector * 0.18,
		-right + V(0, 0.45, 0) + ahead * 0.15, (head.RightVector + head.UpVector * 0.25).Unit, head.LookVector)
	-- the mug: on his belly, up to the mouth, or lifted to whoever comes in
	local rest = chest.Position + ahead * 1.75 + right * 0.72 + V(0, -0.55, 0)
	local mouth = head.Position + head.LookVector * 0.98 - head.UpVector * 0.34 + head.RightVector * 0.14
	local up = chest.Position + ahead * 2.0 + right * 1.35 + V(0, 0.95, 0)
	local spot = rest:Lerp(mouth, sip):Lerp(up, cheers)
	ArmReach.place(root, joints, "Right", spot, right + DOWN * 0.7, ahead - right * (0.3 + 0.7 * sip) + V(0, 0.35 * sip, 0),
		-right - ahead * (0.3 + 0.7 * sip))
end

-- ======================================================================= drawing on a board

type Piece = { a: Vector2, b: Vector2, draw: boolean, from: number, to: number, frame: Frame? }
type Board = { pieces: { Piece }, long: number, part: Part, gui: SurfaceGui, wide: number, high: number, hidden: number }

local function round(cx: number, cy: number, r: number, squash: number?): { Vector2 }
	local out = {}
	for k = 0, 12 do
		local a = math.rad(k * 30 - 90)
		table.insert(out, Vector2.new(cx + r * math.cos(a), cy + r * (squash or 1) * math.sin(a)))
	end
	return out
end
local P = Vector2.new
-- x and y across and down the drawing, 0..1 of its height
local PICTURES: { [string]: { { Vector2 } } } = {
	-- a lifter at the bottom of a squat, seen from the side: hips under the knee, the line to reach
	Teach = {
		{ P(0.05, 0.93), P(1.06, 0.93) }, round(0.60, 0.17, 0.085), { P(0.55, 0.27), P(0.35, 0.60) }, { P(0.35, 0.60), P(0.70, 0.54) },
		{ P(0.70, 0.54), P(0.58, 0.88) }, { P(0.53, 0.89), P(0.76, 0.89) }, round(0.47, 0.30, 0.15), round(0.47, 0.30, 0.035),
		{ P(0.86, 0.54), P(1.06, 0.54) }, { P(0.96, 0.56), P(0.96, 0.78) }, { P(0.89, 0.70), P(0.96, 0.79), P(1.03, 0.70) },
	},
	-- the weight going up week by week, down for a rest, up to the flag on meet day
	Plan = {
		{ P(0.08, 0.10), P(0.08, 0.90), P(1.08, 0.90) }, { P(0.14, 0.78), P(0.30, 0.64), P(0.42, 0.69), P(0.60, 0.44), P(0.70, 0.51), P(0.93, 0.20) },
		{ P(0.80, 0.22), P(0.94, 0.19), P(0.92, 0.33) }, { P(0.99, 0.88), P(0.99, 0.60) }, { P(0.99, 0.60), P(1.13, 0.66), P(0.99, 0.72) },
		round(0.30, 0.64, 0.03), round(0.60, 0.44, 0.03),
	},
}
local INKS = { Teach = Color3.fromRGB(246, 242, 226), Plan = Color3.fromRGB(206, 34, 40) }
local WIDE, HIGH, THICK = 1.18, 1, 0.034

local boards: { [BasePart]: Board } = {}
local function boardOf(figure: Figure, kind: string, middle: Vector3, out: Vector3): Board
	local board = boards[figure.root]
	if board then
		return board
	end
	local high = 2.4
	local part = Instance.new("Part")
	part.Name = "CoachDrawing"
	part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.CastShadow = true, false, false, false, false
	part.Transparency = 1
	part.Size = V(high * WIDE, high * HIGH, 0.05)
	part.CFrame = CFrame.lookAlong(middle + out * 0.05, out)
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.LightInfluence = 0.4
	gui.MaxDistance = 90
	gui.Parent = part
	local pieces: { Piece } = {}
	local along, last = 0, nil :: Vector2?
	for _, line in ipairs(PICTURES[kind]) do
		if last then
			local hop = (line[1] - last).Magnitude * 0.5 + 0.10
			table.insert(pieces, { a = last, b = line[1], draw = false, from = along, to = along + hop })
			along += hop
		end
		for i = 2, #line do
			local a, b = line[i - 1], line[i]
			local size = (b - a).Magnitude
			local frame = Instance.new("Frame")
			frame.AnchorPoint = Vector2.new(0.5, 0.5)
			frame.BorderSizePixel = 0
			frame.BackgroundColor3 = (INKS :: any)[kind]
			frame.Rotation = math.deg(math.atan2(b.Y - a.Y, b.X - a.X))
			frame.Visible = false
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(1, 0)
			corner.Parent = frame
			frame.Parent = gui
			table.insert(pieces, { a = a, b = b, draw = true, from = along, to = along + size, frame = frame })
			along += size
		end
		last = line[#line]
	end
	board = { pieces = pieces, long = along, part = part, gui = gui, wide = high * WIDE, high = high, hidden = -1 } :: Board
	boards[figure.root] = board :: Board
	figure.root.Destroying:Once(function()
		boards[figure.root] = nil
		part:Destroy()
	end)
	part.Parent = Workspace
	return board :: Board
end

-- Shows the drawing up to `drawn` (0..1 of its whole length), `gone` 0..1 of it wiped away. Returns where the tip is, and
-- whether it is on the board.
local function show(board: Board, drawn: number, gone: number): (Vector2, boolean)
	local at = drawn * board.long
	local tip, down = board.pieces[1].a, false
	local pixels = board.high * 60
	for _, piece in ipairs(board.pieces) do
		local share = math.clamp((at - piece.from) / (piece.to - piece.from), 0, 1)
		if at >= piece.from then
			tip, down = piece.a:Lerp(piece.b, share), piece.draw and at <= piece.to
		end
		local frame = piece.frame
		if frame then
			frame.Visible = share > 0 and gone < 1
			if frame.Visible then
				local middle = piece.a:Lerp(piece.b, share / 2)
				local size = (piece.b - piece.a).Magnitude * share
				frame.Position = UDim2.fromOffset(middle.X * pixels, middle.Y * pixels)
				frame.Size = UDim2.fromOffset((size + THICK) * pixels, THICK * pixels)
				frame.BackgroundTransparency = 0.06 + 0.94 * gone
			end
		end
	end
	return tip, down
end

local DRAWS, TALKS, WIPES = 10.5, 19, 22.5
local function drawing(kind: string)
	return function(figure: Figure, t: number, pose: (Pose) -> ())
		local cycle = WIPES + 1
		local at = t % cycle
		local ahead, right = ways(figure)
		local work, joints, root = figure.work, figure.joints, figure.root
		if work == nil then
			return
		end
		-- the hand on the board, or free while he talks (his class is to his left)
		local talk = during(t, cycle, DRAWS + 0.2, TALKS, 0.8)
		local wipe = during(t, cycle, TALKS, WIPES, 0.5)
		local point = during(t, cycle, DRAWS + 3.6, DRAWS + 5.6, 0.6)
		local drawn = math.clamp(at / DRAWS, 0, 1)
		local beat = math.sin(t * 3.1)
		pose({ Waist = V(0, 34 * talk * (1 - 0.7 * point) - 12 * (1 - talk), 0),
			Neck = V(2 * beat * talk, (46 * talk + 6 * math.sin(t * 0.9) * talk) * (1 - 0.3 * point) - 26 * (1 - talk), 0),
			LS = V(14 + 10 * talk * math.max(0, beat), 0, 10), LE = V(66, 40, 0) })
		-- (the board is a flat wall at his right hand: `out` looks from it at the room)
		local out = -right
		local shoulder = joints.RightShoulder
		local chest = ArmReach.chest(root, joints)
		if chest == nil or shoulder == nil or shoulder.Attachment0 == nil then
			return
		end
		local board = boards[root]
		if board == nil then
			local from = (chest * (shoulder.Attachment0 :: Attachment).CFrame).Position
			local middle = from + ahead * 1.5 + V(0, 0.3, 0)
			board = boardOf(figure, kind, middle + out * (work - middle):Dot(out), out)
		end
		-- (wiped with the side of the hand: it goes over the drawing twice and takes it along)
		local rub = math.clamp((at - TALKS - 0.4) / (WIPES - TALKS - 0.9), 0, 1)
		local tip, down = show(board, if at < DRAWS then drawn else 1, if at >= TALKS then smooth(rub) else 0)
		local across, high = tip.X / WIDE - 0.5, 0.5 - tip.Y
		if at >= TALKS then
			across, high = 0.36 * math.sin(rub * math.pi * 6), 0.34 - 0.62 * rub
		elseif at >= DRAWS then
			across, high = 0.05, -0.08
		end
		local face = board.part.CFrame
		local spot = face.Position - out * 0.05 + face.UpVector * high * board.high - face.RightVector * across * board.wide
		if at < DRAWS then
			-- the chalk between the fingers, its end on the line
			local fingers = (right * 0.86 + V(0, 0.42, 0) + ahead * 0.18).Unit
			local lifted = if down then 0 else 0.12
			ArmReach.place(root, joints, "Right", spot + out * lifted - fingers * 0.66, DOWN - ahead * 0.35, fingers, DOWN + ahead * 0.4,
				smooth(at / 0.7))
			if down and math.floor(t * 2.6) ~= math.floor((t - 1 / 60) * 2.6) then
				workSound(root, if kind == "Teach" then Sounds.Chalk else Sounds.Marker, 0.28, 38, 0.94 + 0.12 * ((t * 7) % 1))
			end
			return
		end
		-- talking: the open hand in front of him; pointing at the drawing; the flat hand wiping
		local free = chest.Position + ahead * 1.0 - right * 0.1 + V(0, -0.1 + 0.22 * beat, 0) - right * 0.35 * math.sin(t * 1.3)
		local onBoard = math.max(point, wipe)
		local fingersFree = (ahead * 0.5 - right * 0.7 + V(0, 0.5, 0)).Unit
		local fingersOn = if wipe > 0 then (V(0, 1, 0) + ahead * 0.35).Unit else (right + V(0, 0.2, 0)).Unit
		local palmOn = if wipe > 0 then right else DOWN
		local reach = spot + out * (if wipe > 0 then 0.15 else 0.72)
		ArmReach.place(root, joints, "Right", free:Lerp(reach, onBoard), DOWN + right * 0.3 - ahead * 0.3, fingersFree:Lerp(fingersOn, onBoard),
			(V(0, 0.8, 0) + ahead * -0.3):Lerp(palmOn, onBoard), smooth((at - DRAWS) / 0.6))
	end
end
MOVES.Teach = drawing("Teach")
MOVES.Plan = drawing("Plan")

-- ======================================================================= the big cup

local glints: { [BasePart]: ParticleEmitter } = {}
local function glint(figure: Figure, at: Vector3)
	local sparkle = glints[figure.root]
	if sparkle == nil then
		local part = Instance.new("Part")
		part.Name = "CupGlint"
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Transparency = true, false, false, false, 1
		part.Size = V(0.2, 0.2, 0.2)
		part.Position = at
		local new = Instance.new("ParticleEmitter")
		new.Texture = "rbxasset://textures/particles/sparkles_main.dds"
		new.Rate, new.Speed, new.Lifetime = 0, NumberRange.new(0.2, 0.9), NumberRange.new(0.5, 0.9)
		new.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.3, 0.55), NumberSequenceKeypoint.new(1, 0) })
		new.Color = ColorSequence.new(Color3.fromRGB(255, 236, 170))
		new.LightEmission, new.Rotation, new.SpreadAngle = 1, NumberRange.new(0, 90), Vector2.new(180, 180)
		new.Parent = part
		part.Parent = Workspace
		glints[figure.root] = new
		figure.root.Destroying:Once(function()
			glints[figure.root] = nil
			part:Destroy()
		end)
		sparkle = new
	end
	(sparkle :: ParticleEmitter):Emit(5)
end

function MOVES.Polish(figure, t, pose)
	local cup, joints, root = figure.work, figure.joints, figure.root
	local ahead, right = ways(figure)
	if cup == nil then
		return
	end
	local cycle = 15
	local rub = math.max(during(t, cycle, 0, 5.2, 0.5), during(t, cycle, 7.4, 11.2, 0.5))
	local breath = during(t, cycle, 5.5, 7.1, 0.5)
	local admire = during(t, cycle, 11.5, 14.7, 0.7)
	local quick = if t % cycle > 7 then 11 else 8
	pose({ Waist = V(-7 * rub - 13 * breath + 7 * admire, 5 * rub * math.sin(t * quick / 2), 0),
		Neck = V(-11 * rub - 4 * breath + 3 * admire, 7 * admire * math.sin(t * 1.6), 9 * rub * math.sin(t * 0.8) + 9 * admire) })
	-- (round the cup, a hand on each side of it: the cloth goes round and round, the other holds it still)
	local R = 0.74
	local function round_(side: number, turn: number, up: number, off: number): (Vector3, Vector3)
		local way = (-ahead * math.cos(turn) + right * side * math.sin(turn)).Unit
		return cup + way * (R + off) + V(0, up, 0), way
	end
	local swing = math.sin(t * quick) * rub
	local spot, way = round_(1, 0.75 + 0.42 * swing, 0.05 + 0.18 * math.cos(t * quick) * rub - 0.1, 0.19 + 0.5 * admire)
	ArmReach.place(root, joints, "Right", spot, right + DOWN * 0.9, (V(0, 0.75, 0) + ahead * 0.8).Unit, -way)
	local hold, from = round_(-1, 1.0, -0.42, 0.14)
	ArmReach.place(root, joints, "Left", hold, DOWN * 0.8 - right, (ahead + V(0, 0.35, 0)).Unit, -from)
	if rub > 0.6 and math.floor(t * 1.3) ~= math.floor((t - 1 / 60) * 1.3) then
		workSound(root, Sounds.Polish, 0.22, 34, 0.95 + 0.1 * ((t * 3) % 1))
	end
	if once(figure, "glint", t, cycle, 12.3) then
		glint(figure, cup - ahead * R * 0.9 + V(0, 0.35, 0))
	end
end

-- ======================================================================= the sofa

local SHORT_LEGS = 1.4
function MOVES.Relax(figure, t, pose)
	local joints, root, work = figure.joints, figure.root, figure.work
	local ahead, right = ways(figure)
	-- (every screen's TV and its coach run on one clock)
	local lift = MeetReplayTV.now()
	local good = if lift.good then lift.after else 0
	local bad = if lift.good then 0 else lift.after
	local cycle = 3.1
	local eat = during(t, cycle, 0.5, 1.8, 0.45) * (1 - lift.tense) * (1 - lift.after)
	local lean = 9 * (1 - lift.tense) - 9 * lift.tense
	if joints.Root then
		joints.Root.Transform = CFrame.Angles(math.rad(lean * 0.6), 0, 0)
	end
	pose({ Waist = V(lean * 0.4 + 5 * good * math.abs(math.sin(t * 7)), 0, 0),
		Neck = V(5 - 4 * lift.tense + 9 * bad + 3 * good * math.sin(t * 14) + (if eat > 0 then 0 else 1.6 * math.sin(t * 13) * (1 - lift.tense)), 10 * bad * math.sin(t * 3), 0) })

	-- the legs: up on the table when they are long enough for it, or swinging off the sofa
	local long = ArmReach.legLength(root, joints)
	for side, s in pairs({ Right = 1, Left = -1 }) do
		local hip = joints[side .. "Hip"]
		if work and hip and hip.Attachment0 and long > 0 then
			local from = root.Position + right * s * 0.55
			local ankle = work + right * s * 0.5 + V(0, 0.42, 0)
			if (ankle - from).Magnitude < long * 1.02 then
				local toes = (V(0, 1, 0) + ahead * (0.32 + 0.12 * math.sin(t * 1.7 + s)) + right * s * 0.2).Unit
				ArmReach.leg(root, joints, side, ankle, V(0, 1, 0) + right * s * 0.2, toes, -ahead)
			elseif long < SHORT_LEGS then
				-- (too short to reach the edge of the sofa: straight out along the cushion, the toes wagging)
				local out = from + ahead * long * 0.96 + DOWN * long * 0.12 + right * s * 0.12
				local toes = (V(0, 1, 0) + ahead * 0.15 + right * s * (0.35 + 0.3 * math.sin(t * 3.1))).Unit
				ArmReach.leg(root, joints, side, out, V(0, 1, 0), toes, -ahead)
			elseif joints[side .. "Knee"] then
				joints[side .. "Knee"].Transform = CFrame.Angles(math.rad((16 + 14 * good) * math.max(0, math.sin(t * 2.7 + (if s > 0 then 0 else math.pi)))), 0, 0)
			end
		end
	end

	local head, chest = ArmReach.head(root, joints), ArmReach.chest(root, joints)
	if head == nil or chest == nil then
		return
	end
	-- the tub in the left arm in front of him, upright
	local tub = chest.Position + ahead * 1.15 + DOWN * (0.42 - 0.1 * good)
	ArmReach.place(root, joints, "Left", tub - right * 0.56, DOWN - right * 0.8, ahead, right)
	-- the right hand: in the tub, to the mouth; still over it while the lift is on; a fist up, or on the head
	local dip = tub + V(0, 0.68, 0) + right * 0.1
	local mouth = head.Position + head.LookVector * 0.86 - head.UpVector * 0.36 + head.RightVector * 0.1
	local up = chest.Position + right * 1.25 + ahead * 0.55 + V(0, 1.75 + 0.22 * math.sin(t * 11), 0)
	local brow = head.Position + head.UpVector * 0.62 + head.LookVector * 0.42 + head.RightVector * 0.25
	local spot = dip:Lerp(mouth, eat):Lerp(up, good):Lerp(brow, bad)
	ArmReach.place(root, joints, "Right", spot, right + DOWN * (0.8 - 1.0 * good),
		(DOWN * (0.9 - eat) - right * (0.25 + 0.6 * eat) + ahead * 0.25 + V(0, 0.35 * eat, 0)):Lerp(V(0, 1, 0) + ahead * 0.15, good):Lerp(-right, bad),
		(-right * (1 - eat) - ahead * eat * 0.9 + DOWN * 0.1):Lerp(ahead - right * 0.3, good):Lerp(DOWN - ahead * 0.35, bad))
	if once(figure, "crunch", t, cycle, 1.9) and lift.tense < 0.3 and lift.after < 0.3 then
		workSound(root, Sounds.Popcorn, 0.3, 34, 0.94 + 0.12 * ((t * 3) % 1))
	end
end

-- ======================================================================= the photo camera

-- The flash of the camera at `at`, with its click.
local flashes: { [BasePart]: { light: PointLight, gui: BillboardGui, sound: Sound } } = {}
function CoachRoomMoves.snap(figure: Figure)
	local at = figure.work
	local camera = Workspace.CurrentCamera
	if at == nil or camera == nil or (camera.CFrame.Position - at).Magnitude > 60 then
		return
	end
	local flash = flashes[figure.root]
	if flash == nil then
		local part = Instance.new("Part")
		part.Name = "CameraFlash"
		part.Anchored, part.CanCollide, part.CanTouch, part.CanQuery, part.Transparency = true, false, false, false, 1
		part.Size = V(0.2, 0.2, 0.2)
		part.Position = at :: Vector3
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows = Color3.fromRGB(236, 244, 255), 20, 0, false
		light.Parent = part
		local gui = Instance.new("BillboardGui")
		gui.Size = UDim2.fromScale(2.6, 2.6)
		gui.LightInfluence, gui.Enabled = 0, false
		local star = Instance.new("ImageLabel")
		star.BackgroundTransparency = 1
		star.Size = UDim2.fromScale(1, 1)
		star.Image = "rbxasset://textures/particles/sparkles_main.dds"
		star.Parent = gui
		gui.Parent = part
		local sound = Instance.new("Sound")
		sound.SoundId, sound.Volume = Sounds.Shutter, 0.4
		sound.RollOffMode, sound.RollOffMinDistance, sound.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 8, 45
		sound.Parent = part
		part.Parent = Workspace
		flash = { light = light, gui = gui, sound = sound }
		flashes[figure.root] = flash
		figure.root.Destroying:Once(function()
			flashes[figure.root] = nil
			part:Destroy()
		end)
	end
	local now = flash :: any
	now.sound:Play()
	now.gui.Enabled = true
	now.light.Brightness = 2.4
	task.spawn(function()
		for k = 1, 10 do
			task.wait(0.03)
			now.light.Brightness = 2.4 * (1 - k / 10)
			now.gui.Enabled = k < 4
		end
	end)
end
CoachRoomMoves.once = once

CoachRoomMoves.Moves = MOVES

return CoachRoomMoves
