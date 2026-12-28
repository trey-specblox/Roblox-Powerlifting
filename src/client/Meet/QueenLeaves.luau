--!strict
--[[
	QueenLeaves
	Client / Meet

	How the Warrior Queen leaves the platform (EntranceConfig.Leaves; References/Brunhild Study.md: in the old legend she ties the king
	up with her girdle, carries him off and hangs him on a nail till morning):

		BeltLeave   after a good lift. She is already walking (the server's own walk back, from the first moment on: user 2026-12-25,
		            "it shoudnt increase ... keep this efficient"). On her way past the men with the stone a strap of rose leather flies
		            out of her hand, winds round the nearest of them, and he comes flying after it onto her shoulder. She does not look
		            round. The other three stay with the stone (Meet/QueenCarry, which lends him: QueenKit.lend)
		after it    where she waits she lets him slide down. He sits there, tied up, until nobody looks (seatHim)

	No camera of its own and no shaking picture: a side gag stays a side gag.
	PERFORMANCE: one posed man and seven small pieces while she walks; the man alone after it.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local SceneCamera = require(WorldFolder:WaitForChild("SceneCamera"))
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local DrumKit = require(script.Parent:WaitForChild("DrumKit"))
local QueenKit = require(script.Parent:WaitForChild("QueenKit"))
local SenpuKit = require(script.Parent:WaitForChild("SenpuKit"))

local V = Vector3.new
local UP = Vector3.yAxis
local ease, clamp01, mix = Tools.ease, Tools.clamp01, Tools.mix
local rad = math.rad

-- In seconds (art/scripts/make_queen_sound.py BeltLeave). At a Local meet she is back after 3.2: he hangs there most of the way.
local LASH, CRACK, TIED, PULL, LANDS = 0.34, 0.50, 0.68, 0.70, 1.16
local SAYS = { 1.36, 3.40 } -- (he complains; once more when he sits: SIT_SAYS seconds after she lets him down)
local SIT_SAYS, SIT_SAID = 1.10, 2.95
local LINKS = 5 -- (pieces the flying strap is drawn with)
local STRAP_WIDE, STRAP_DEEP = 1.5, 0.9 -- (art/scripts/build_queen_strap_01.py)

local QueenLeaves = {}

-- A blow at 0: up at once and gone, but never from one frame to the next.
local function jolt(a: number): number
	return if a > 0 then a / 0.08 * math.exp(1 - a / 0.08) else 0
end

local function flat(v: Vector3): Vector3
	return V(v.X, 0, v.Z)
end

local function pieceOf(name: string, folder: Instance): { DrumKit.Piece }
	local from = ReplicatedStorage:FindFirstChild("SetSceneProps")
	local found = from and from:FindFirstChild(name)
	if found == nil or not found:IsA("Model") then
		return {}
	end
	local model = found:Clone()
	model.Parent = folder
	return DrumKit.pieces(model)
end

local function see(pieces: { DrumKit.Piece }, share: number)
	for _, piece in ipairs(pieces) do
		piece.part.LocalTransparencyModifier = 1 - share
	end
end

-- ---------------------------------------------------------------- the man, tied up

type Tied = { man: QueenKit.Bearer, coil: { DrumKit.Piece }, grumble: Sound }

-- His arms against his sides, `share` of the way from how he had them.
local function armsIn(b: any, share: number)
	local k: number = b.tall
	local chest: CFrame = b:chest()
	for _, which in ipairs({ "Left", "Right" }) do
		local o = if which == "Right" then 1 else -1
		b:hand(which, chest * V(o * (b.shoulderOut + 0.12 * k), -2.30 * k, -0.02 * k), chest:VectorToWorldSpace(V(o * 0.15, 0, 1)),
			chest:VectorToWorldSpace(V(0, -1, -0.05)).Unit, chest:VectorToWorldSpace(V(-o, 0, 0)), share)
	end
end

-- A leg from its hip: the thigh `up` degrees forward, the knee bent `bend`, `out` to its side.
local function leg(b: any, side: string, up: number, bend: number, out: number)
	local o = if side == "Right" then 1 else -1
	b.joints[side .. "Hip"].Transform = CFrame.Angles(rad(up), 0, rad(o * out))
	b.joints[side .. "Knee"].Transform = CFrame.Angles(rad(-bend), 0, 0)
	b.joints[side .. "Ankle"].Transform = CFrame.Angles(rad(-25), 0, 0)
end

-- The strap round his chest and arms: `on` 0 = a wide loop spinning in, 1 = tight.
local function strapOn(tied: Tied, on: number)
	local b = tied.man.body
	local k: number = b.tall
	local torso = tied.man.model:FindFirstChild("UpperTorso")
	local deep = if torso and torso:IsA("BasePart") then torso.Size.Z * 0.44 else 0.8 * k
	local loose = 1 + 0.9 * (1 - on)
	local chest: CFrame = b:chest()
	DrumKit.scaled(tied.coil, chest * CFrame.new(0, -0.28 * k, 0) * CFrame.Angles(0, (1 - on) * 9, 0),
		V((b.shoulderOut + 0.58 * k) / STRAP_WIDE * loose, 0.95 * k, deep / STRAP_DEEP * loose))
	see(tied.coil, clamp01(on * 3))
end

-- Whatever he has been posed as now, taken back `share` of the way to how he was.
local function blendFrom(b: any, was: { [any]: CFrame }, share: number)
	if share > 0 then
		for joint, before in pairs(was) do
			joint.Transform = joint.Transform:Lerp(before, share)
		end
	end
end
local function poseOf(b: any): { [any]: CFrame }
	local now = {}
	for _, joint in pairs(b.joints) do
		now[joint] = joint.Transform
	end
	return now
end

-- His root at `at`, ready to be posed this frame.
local function rootAt(man: QueenKit.Bearer, at: CFrame)
	QueenKit.place(man, at * CFrame.new(0, -man.sole, 0))
end

-- ---------------------------------------------------------------- after it: he sits where she waits

local function seatHim(tied: Tied, folder: Folder, figure: Model, from: CFrame, look: Vector3, k: number, rack: Instance?)
	local man, b = tied.man, tied.man.body
	local mk: number = b.tall
	local root = figure:FindFirstChild("HumanoidRootPart") :: BasePart
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, { figure, folder }
	local ground = Workspace:Raycast(root.Position, -UP * 9, params)
	local floorY = if ground then ground.Position.Y else root.Position.Y - 3 * k
	local here = V(root.Position.X, floorY, root.Position.Z)
	-- A free piece of floor beside her: no wall between, nobody and nothing there; the nearest to where he hangs anyway
	local room = SceneCamera.people({ figure } :: { any })
	local things = QueenKit.thingsAbout(rack, here, 30)
	local spot, best = here - look * 3.2 * k, -math.huge
	for turn = 0, 330, 30 do
		local way = CFrame.Angles(0, rad(turn), 0):VectorToWorldSpace(-look)
		for _, far in ipairs({ 3.0, 3.8, 4.8 }) do
			local at = here + way * far * math.max(k, 0.9)
			local free = math.min(room(at) - 1.6, 1.5)
			for _, thing in ipairs(things) do
				free = math.min(free, QueenKit.edgeAway(thing, at) - 1.5)
			end
			local wall = Workspace:Raycast(here + UP * 1.5, way * (far * k + 1.8), params)
			local floor = Workspace:Raycast(at + UP * 2, -UP * 3, params)
			if wall == nil and floor and math.abs(floor.Position.Y - floorY) < 0.3 then
				local score = math.min(free, 0) * 4 + free * 0.3 - 0.35 * far - 0.6 * math.min(turn, 360 - turn) / 180
				if score > best then
					best, spot = score, at
				end
			end
		end
	end
	local face = flat(here - spot)
	local sits = CFrame.lookAlong(spot, if face.Magnitude > 0.1 then face.Unit else look)
	local was = poseOf(b)
	local dust = SenpuKit.dust(folder, k)
	local once = SenpuKit.onces()
	local began = os.clock()
	local unseen = 0
	local link: RBXScriptConnection
	local FALLS = 0.55
	link = RunService.PreSimulation:Connect(function(dt: number)
		local a = os.clock() - began
		local ok, problem = pcall(function()
			local u = clamp01(a / FALLS)
			local down = u * u * (3 - 2 * u)
			local goal = sits * CFrame.new(0, man.sole, 0)
			local at = from:Lerp(goal, down) + UP * 0.5 * k * math.sin(math.pi * u)
			rootAt(man, at)
			local says = SenpuKit.during(SIT_SAYS - 0.1, SIT_SAYS + 0.25, SIT_SAID, SIT_SAID + 0.5, a)
			local tug = math.max(says * (0.5 + 0.3 * math.sin(a * 8)), ease(4.2, 4.6, a) * math.max(0, math.sin(a * 1.9)) ^ 3)
			local twist = math.sin(a * 11) * tug
			b:hips(V(0, -(b.hip - 0.50 * mk) * down, 0.1 * mk), -12 + 3 * twist, 5 * twist, 0)
			b:spine(V(-10 - 6 * tug, 9 * twist, 0), V(12 + 10 * tug, 14 * math.sin(a * 0.9), 0))
			for _, which in ipairs({ "Left", "Right" }) do
				local o = if which == "Right" then 1 else -1
				leg(b, which, 76 + 5 * twist * o, 8 + 14 * math.max(twist * o, 0), 9)
			end
			armsIn(b, 1)
			blendFrom(b, was, 1 - ease(0, FALLS, a))
			strapOn(tied, 1)
			SceneFigure.face(man.face, "grit", "scream", math.max(says * (0.6 + 0.4 * math.sin(a * 13)), tug * 0.4))
			once("sits", a >= FALLS - 0.05, function()
				dust(spot, 12)
				tied.grumble:Play()
			end)
			-- (he is gone when nobody looks, and not before)
			local camera = Workspace.CurrentCamera
			if a > 1.5 and camera then
				local _, on = camera:WorldToViewportPoint(spot + UP * 1.5)
				-- (a wall between counts as not looking)
				on = on and Workspace:Raycast(spot + UP * 2.6, camera.CFrame.Position - spot - UP * 2.6, params) == nil
				unseen = if on and (camera.CFrame.Position - spot).Magnitude < 110 then 0 else unseen + dt
			end
		end)
		if not ok then
			warn("[QueenLeaves] the tied man stopped: " .. tostring(problem))
		end
		if not ok or unseen > 0.6 or a > 120 or folder.Parent == nil then
			link:Disconnect()
			folder:Destroy()
		end
	end)
end

-- ---------------------------------------------------------------- the way off

function QueenLeaves.BeltLeave(context: any): any
	local figure: Model, body, base: CFrame = context.figure, context.body, context.base
	local k: number = context.size
	-- (his own folder: he stays when the scene is over)
	local folder = Instance.new("Folder")
	folder.Name = "QueenPrisoner"
	folder.Parent = Workspace
	local man = QueenKit.lend(base.Position) or QueenKit.oneMan(folder, base * CFrame.new(2.4 * k, 0, 1.6 * k) * CFrame.Angles(0, -math.pi / 2, 0))
	if man == nil then
		folder:Destroy()
		return { step = function() end, view = function()
			return base.Position + UP * 5, base.Position
		end, clean = function() end, over = true }
	end
	man.model.Parent = folder
	-- (there from the start, so it is loaded by the time he sits)
	local grumble = Instance.new("Sound")
	grumble.SoundId, grumble.Volume = QueenKit.BeltSit, 0.5
	grumble.RollOffMode, grumble.RollOffMinDistance, grumble.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 10, 70
	grumble.Parent = man.body.root
	local tied: Tied = { man = man, coil = pieceOf("QueenStrap", folder), grumble = grumble }
	local links: { { DrumKit.Piece } } = {}
	for i = 1, LINKS do
		links[i] = pieceOf("QueenLash", folder)
	end
	local b = man.body
	local mk: number = b.tall
	local stood: CFrame = b.root.CFrame
	local was = poseOf(b)
	local once = SenpuKit.onces()
	local dust = SenpuKit.dust(folder, k)
	local rackLink = figure:FindFirstChild("MeetRack")
	local rack = if rackLink and rackLink:IsA("ObjectValue") then rackLink.Value else nil
	-- which shoulder: the one he is beside once she walks away from the bar
	local away = -base.LookVector
	local o = if flat(stood.Position - base.Position):Dot(away:Cross(UP)) >= 0 then 1 else -1
	local side = if o == 1 then "Right" else "Left"
	local shoulder = body.joints[side .. "Shoulder"].Attachment0 :: Attachment

	-- Where he hangs, belly on her shoulder: his spine runs back over it, his front is down
	local function hangs(): (CFrame, Vector3)
		local chest: CFrame = body:chest()
		local look = flat(body.root.CFrame.LookVector).Unit
		local out = look:Cross(UP) * o
		local hip = (chest * shoulder.CFrame).Position + UP * (0.42 * k + 0.62 * mk) + out * 0.42 * k + look * 0.62 * mk
		local up = (-look + UP * 0.10).Unit
		local back = (UP + look * 0.10).Unit
		local turned = CFrame.fromMatrix(V(0, 0, 0), up:Cross(back), up, back)
		return turned + (hip - up * (b.hip - man.sole + 0.15 * mk)), look
	end

	local hung = stood
	local lookNow = away
	local function poseHim(t: number)
		local bound = ease(CRACK, TIED, t)
		local u = clamp01((t - PULL) / (LANDS - PULL))
		local flies = u * u * (2.2 - 1.2 * u)
		local goal, look = hangs()
		lookNow = look
		hung = if u <= 0 then stood else stood:Lerp(goal, flies) + UP * 1.5 * k * math.sin(math.pi * flies)
		rootAt(man, hung)
		local rides = ease(0.35, 1, u)
		local land = jolt(t - LANDS)
		local kick = math.sin(t * 9.5)
		-- (he arches up and looks back over the hall whenever he has something to say: art/scripts/make_queen_sound.py)
		local says = SenpuKit.during(SAYS[1] - 0.10, SAYS[1] + 0.35, SAYS[2], SAYS[2] + 0.5, t)
		local fuss = ease(LANDS + 0.15, LANDS + 0.5, t) * (0.35 + 0.65 * says)
		b:hips(V(0, 0, 0), 4 * land, 0, 0)
		b:spine(V(mix(6 * bound, -54, rides) + 44 * says - 10 * land + 4 * math.sin(t * 6.3) * fuss, 7 * math.sin(t * 5.1) * fuss, 0), V(mix(8, 22, rides) + 46 * says - 14 * land, 16 * math.sin(t * 2.3) * fuss, 0))
		for _, which in ipairs({ "Left", "Right" }) do
			local w = if which == "Right" then 1 else -1
			-- (in the air they trail; over her shoulder they hang in front of her and kick)
			leg(b, which, mix(-14 * math.sin(math.pi * u), 66, rides) + 13 * kick * w * fuss - 9 * land, mix(20 * math.sin(math.pi * u), 16, rides) + 26 * math.max(-kick * w, 0) * fuss, 3)
		end
		armsIn(b, 1)
		blendFrom(b, was, 1 - bound)
		strapOn(tied, ease(CRACK, TIED, t))
		SceneFigure.face(man.face, if t < LANDS then "scream" else "grit", "scream", if t < LANDS then bound else math.max(0.25, says * (0.6 + 0.4 * math.sin(t * 13))))
	end

	-- Her: the arm that throws, pulls, and then lies over his legs. All the rest is her own walk
	local function poseHer(t: number): Vector3
		local chest: CFrame = body:chest()
		local joint = (chest * shoulder.CFrame).Position
		local to = (b:chest() * CFrame.new(0, -0.3 * mk, 0)).Position - joint
		local throws = ease(LASH - 0.22, LASH + 0.05, t)
		local pulls = ease(PULL - 0.10, PULL + 0.22, t)
		local holds = ease(LANDS - 0.20, LANDS + 0.18, t)
		local look = lookNow
		local out = look:Cross(UP) * o
		local thigh = b.joints.LeftHip.Attachment0 :: Attachment
		local pelvis = b.root.CFrame * (b.joints.Root.Attachment0 :: Attachment).CFrame * b.joints.Root.Transform
		local p = joint + (to.Unit * 1.35 + UP * 0.45) * k -- (and what flies between them can be seen)
		p = p:Lerp(joint + (look * 0.9 + UP * 0.55 + out * 0.25) * k, pulls)
		-- (over both his thighs, a little above the knees)
		local over = joint + out * 0.35 * k + look * 1.62 * k + UP * 0.05 * k
		if holds > 0 then
			local mid = (pelvis * V(0, thigh.Position.Y, 0))
			over = mid + (look * 0.78 - UP * 0.62) * mk
		end
		p = p:Lerp(over, holds)
		local fingers = to.Unit:Lerp((UP - look * 0.2).Unit, pulls):Lerp((-out + UP * 0.35).Unit, holds).Unit
		local palm = (-UP):Lerp(-look, math.max(pulls * 0.6, holds))
		palm = (palm - fingers * palm:Dot(fingers))
		body:hand(side, p, (out * 0.6 - UP * 0.8 - look * 0.1), fingers, if palm.Magnitude > 0.05 then palm.Unit else -look, math.max(throws, holds))
		body:shape(side, if t > LASH and t < LANDS - 0.1 then "Fist" else nil)
		-- (a little give as he lands, and she leans against his weight)
		local land = jolt(t - LANDS)
		body:turn("Waist", -6 * land, 0, (3.5 * holds + 3 * land) * o)
		return p
	end

	local function poseLash(t: number, hand: Vector3)
		local chest: CFrame = b:chest()
		local at = (chest * V(0, -0.35 * mk, if t < LANDS then -0.9 * mk else 0.95 * mk))
		local flying = ease(LASH, CRACK, t)
		local lets = ease(LANDS - 0.05, LANDS + 0.30, t)
		local tail = at + (-UP * 1.25 + lookNow * -0.15 + lookNow:Cross(UP) * 0.22 * math.sin(t * 5)) * k
		local a, z = hand, hand:Lerp(at, flying)
		if lets > 0 then
			a, z = hand:Lerp(tail, lets), at
		end
		local slack = (1 - ease(TIED - 0.05, PULL + 0.05, t)) * (z - a).Magnitude * 0.22
		local function on(u: number): Vector3
			return a:Lerp(z, u) + UP * slack * math.sin(u * math.pi * 2.2 + t * 14) * math.sin(math.pi * u) - UP * 0.12 * k * lets * math.sin(math.pi * u)
		end
		for i, one in ipairs(links) do
			local p, q = on((i - 1) / LINKS), on(i / LINKS)
			local way = q - p
			if way.Magnitude < 0.03 or t < LASH then
				see(one, 0)
			else
				local flatSide = way:Cross(UP)
				local face = if flatSide.Magnitude > 0.05 then flatSide.Unit else V(1, 0, 0)
				DrumKit.scaled(one, CFrame.lookAlong(p, -way.Unit, face), V(0.75 * k, k, way.Magnitude * 1.04))
				see(one, 1)
			end
		end
	end

	local lastAt = 0
	local function step(t: number, _: number, _: number)
		lastAt = t
		poseHim(t)
		poseLash(t, poseHer(t))
		once("lands", t >= LANDS, function()
			dust(body:floor().Position, 8)
		end)
	end
	local function clean()
		-- (called up again, or gone: only a man who really hung there is set down)
		if lastAt > LANDS + 0.2 and figure.Parent ~= nil then
			for _, one in ipairs(links) do
				see(one, 0)
			end
			local good, problem = pcall(seatHim, tied, folder, figure, hung, lookNow, k, rack)
			if good then
				return
			end
			warn("[QueenLeaves] he could not be set down: " .. tostring(problem))
		end
		folder:Destroy()
	end
	return { step = step, view = function()
		local floor: CFrame = body:floor()
		return floor * V(3.5 * k, 5 * k, 10 * k), floor * V(0, 4 * k, 0)
	end, clean = clean, over = true, fadeOut = 0.30 }
end

return QueenLeaves
