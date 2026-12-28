--!strict
--[[
	QueenKit
	Client / Meet

	What the scenes of the Warrior Queen set share (References/Brunhild Study.md; the set of Brunhild): QueenWalk.

		gate      a ring of fire standing on its edge, and the rose of light in it that opens and shuts
		bloom     tall petals of flame that shut round her and she is gone, or open and she is there
		walk      her own walk: unhurried, one foot in front of the other, each foot staying where it was put
		bearers   the men who carry her things: copies of this platform's own spotters, who are out of sight meanwhile

	PERFORMANCE: all of it exists only while one lifter's scene plays, on the screens of players near. The biggest picture (gate,
	shield, four men) is about 30,000 triangles more than the meet, for four seconds.
]]

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local ActingBody = require(WorldFolder:WaitForChild("ActingBody"))
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local DrumKit = require(script.Parent:WaitForChild("DrumKit"))
local SenpuKit = require(script.Parent:WaitForChild("SenpuKit"))

local V = Vector3.new
local UP = Vector3.yAxis
local ease, clamp01, mix = Tools.ease, Tools.clamp01, Tools.mix
local rgb = Color3.fromRGB
local rad = math.rad

local QueenKit = {}

QueenKit.GateRadius, QueenKit.ShieldRadius = 4.6, 3.4 -- (art/scripts/build_queen_scene_01.py)
QueenKit.Flame = "rbxassetid://86752356757546" :: string -- (art/ui/brunhild/queen_flame.png, four in one)
QueenKit.Petal = "rbxassetid://101526096130294" :: string -- (art/ui/brunhild, four in one)
QueenKit.StoneStrain, QueenKit.StoneDrop = "rbxassetid://113742840127648" :: string, "rbxassetid://133945232953076" :: string -- (ElevenLabs, make_queen_sound.py StoneStrain, StoneDrop)
QueenKit.ShieldDown = "rbxassetid://103619354669293" :: string -- (they put her down after a miss, Meet/QueenFail)
QueenKit.BeltSit = "rbxassetid://136870254196970" :: string -- (BeltSit: the tied man complains where he sits)
QueenKit.Bloom = "rbxassetid://107622438778550" :: string -- (ElevenLabs, art/scripts/make_queen_sound.py FireBloom)
local HOT, ROSE, DEEP = rgb(255, 214, 120), rgb(240, 60, 60), rgb(130, 0, 24)

-- ---------------------------------------------------------------- fire and petals as particles

function QueenKit.fire(at: Instance, k: number): ParticleEmitter
	return Tools.emitter(at, { Texture = QueenKit.Flame, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2, FlipbookMode = Enum.ParticleFlipbookMode.Random,
		FlipbookFramerate = NumberRange.new(10), FlipbookStartRandom = true, Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, HOT), ColorSequenceKeypoint.new(0.4, ROSE), ColorSequenceKeypoint.new(1, DEEP) }),
		LightEmission = 0.35, LightInfluence = 0, Brightness = 1.8, Lifetime = NumberRange.new(0.35, 0.65), Speed = NumberRange.new(1.5 * k, 3.5 * k), SpreadAngle = Vector2.new(12, 12),
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7 * k), NumberSequenceKeypoint.new(0.35, 1.5 * k), NumberSequenceKeypoint.new(1, 0.3 * k) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(0.6, 0.2), NumberSequenceKeypoint.new(1, 1) }),
		Rotation = NumberRange.new(-14, 14), EmissionDirection = Enum.NormalId.Top, Acceleration = V(0, 4, 0) })
end

function QueenKit.petals(at: Instance, k: number): ParticleEmitter
	return Tools.emitter(at, { Texture = QueenKit.Petal, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2, FlipbookMode = Enum.ParticleFlipbookMode.Random,
		FlipbookFramerate = NumberRange.new(0), FlipbookBlendFrames = false, FlipbookStartRandom = true, LightEmission = 0.1, LightInfluence = 0.4, Lifetime = NumberRange.new(1.0, 1.9),
		Speed = NumberRange.new(4 * k, 8 * k), Drag = 2.2, SpreadAngle = Vector2.new(60, 60), Size = NumberSequence.new(0.55 * k, 0.45 * k), Acceleration = V(0, -2.2, 0),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.75, 0.1), NumberSequenceKeypoint.new(1, 1) }),
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-200, 200), EmissionDirection = Enum.NormalId.Top, Shape = Enum.ParticleEmitterShape.Box })
end

-- ---------------------------------------------------------------- the gate

--[[
	`set(at, t, lit, open)`: `at` = its middle, looking the way one comes out of it; `lit` 0..1 the ring (it runs round from the
	bottom and then stands), `open` 0..1 the rose of light in it. 0, 0 = gone.
]]
function QueenKit.gate(context: any): (CFrame, number, number, number) -> ()
	local k: number = context.size
	local model: Model? = context.prop("QueenGate", 1)
	local parts: { [string]: DrumKit.Piece } = {}
	for _, piece in ipairs(if model then DrumKit.pieces(model) else {}) do
		piece.part.CastShadow = false
		parts[string.match(piece.part.Name, "_(%a+)$") or ""] = piece
	end
	Tools.see(model, 0)
	local sparkAt = Tools.spot(context.folder, "GateSpark")
	local spark = QueenKit.fire(sparkAt, k)
	local rimAt = Tools.spot(context.folder, "GateRim")
	local rim = QueenKit.fire(rimAt, k * 1.15)
	local drawn, owed, last = 0, 0, 0
	local function put(name: string, at: CFrame, scale: Vector3, share: number)
		local piece = parts[name]
		if piece then
			piece.part.LocalTransparencyModifier = 1 - share
			if share > 0.005 then
				DrumKit.scaled({ piece }, at, scale)
			end
		end
	end
	return function(at, t, lit, open)
		local dt = math.clamp(t - last, 0, 0.1)
		last = t
		local radius = QueenKit.GateRadius * k
		-- the spark that draws it, the fire standing where it has been
		if lit > 0 and lit < 1 then
			while drawn < lit * 64 do
				drawn += 1
				local a = drawn / 64 * 2 * math.pi - math.pi / 2
				sparkAt.CFrame = CFrame.new(at * (V(math.cos(a), math.sin(a), 0) * radius))
				spark:Emit(3)
			end
		end
		local stands = ease(0.8, 1, lit)
		local beat = 1 + 0.025 * math.sin(t * 9) + 0.02 * math.sin(t * 14.3)
		local size = k * mix(0.86, 1, stands)
		put("Flames", at * CFrame.Angles(0, 0, t * 0.9), V(beat, beat, 1) * size, stands)
		put("Hoop", at * CFrame.Angles(0, 0, -t * 0.6), V(1, 1, 1) * size / math.sqrt(beat), stands)
		put("Veil", at * CFrame.new(0, 0, 0.10 * k) * CFrame.Angles(0, 0, t * 1.5), V(1, 1, mix(0.3, 1, open)) * k * math.max(open, 0.01), if open > 0.01 then 1 else 0)
		-- loose fire off the ring
		owed = if stands > 0.5 then owed + dt * 60 else 0
		while owed >= 1 do
			owed -= 1
			local a = math.random() * 2 * math.pi
			rimAt.CFrame = CFrame.new(at * (V(math.cos(a), math.sin(a), 0) * radius * 1.04))
			rim:Emit(1)
		end
	end
end

-- The rack (or what the bar lies in) at `bar`, and the hall it stands in. It is looked for, for the server names it to the lifter
-- (MeetRack) only when the lift itself begins.
function QueenKit.rackAt(bar: CFrame?): (Instance?, Instance?)
	if bar == nil then
		return nil, nil
	end
	local best: Instance?, near = nil, math.huge
	for _, part in ipairs(Workspace:GetPartBoundsInRadius(bar.Position, 6)) do
		local model = part:FindFirstAncestorWhichIsA("Model")
		if model and model:FindFirstChildWhichIsA("Humanoid") == nil and model:FindFirstAncestorWhichIsA("Accessory") == nil
			and model:GetExtentsSize().Magnitude < 18 then
			local away = (part.Position - bar.Position).Magnitude
			if away < near then
				best, near = model, away
			end
		end
	end
	local hall = best and best.Parent
	while hall and hall.Parent and hall.Parent ~= Workspace and hall.Parent.Parent ~= Workspace do
		hall = hall.Parent
	end
	return best, if hall == Workspace then nil else hall
end

-- What stands in the `boxes` (the rack, a sign, a judge on their chair) in `hall`, to take out of this player's picture while the
-- gate is there: `see(0)` gone, `see(1)` back exactly as it was. Floors, walls and everyone else stay.
function QueenKit.clearSpace(boxes: { { at: CFrame, size: Vector3 } }, hall: Instance, skip: { Instance }): (number, boolean?) -> ()
	local found: { [Instance]: number } = {}
	local signs: { LayerCollector } = {}
	local things: { Model } = {}
	local tall: { { at: Vector3, parts: { Instance }, gone: boolean } } = {} -- (signs on their posts)
	local function take(d: Instance)
		if d:IsA("BasePart") or d:IsA("Decal") then
			found[d] = d.LocalTransparencyModifier
		elseif d:IsA("LayerCollector") and d.Enabled then
			table.insert(signs, d)
		end
	end
	-- (most of the venue's things answer no ray and no box search: their models are measured instead)
	local function look(folder: Instance, deep: number)
		for _, thing in ipairs(folder:GetChildren()) do
			if table.find(skip, thing) then
				continue
			elseif thing:IsA("Folder") then
				if deep > 0 then
					look(thing, deep - 1)
				end
			elseif thing:IsA("Model") and (thing.Name == "Referee" or thing:FindFirstChildWhichIsA("Humanoid") == nil) then
				local middleAt, extents = thing:GetBoundingBox()
				if extents.Magnitude > 18 then
					if deep > 0 then
						look(thing, deep - 1)
					end
					continue
				end
				for _, box in ipairs(boxes) do
					local middle = box.at:PointToObjectSpace(middleAt.Position)
					local reach = box.size / 2 + V(1, 1, 1) * math.min(extents.X, extents.Z) / 2
					if math.abs(middle.X) < reach.X and math.abs(middle.Z) < reach.Z and math.abs(middle.Y) < box.size.Y then
						table.insert(things, thing)
						if extents.Y > 7 then
							table.insert(tall, { at = middleAt.Position, parts = thing:GetDescendants(), gone = false })
						end
						for _, d in ipairs(thing:GetDescendants()) do
							take(d)
						end
						break
					end
				end
			end
		end
	end
	look(hall, 2)
	local out = false
	local late: { RBXScriptConnection } = {}
	return function(share: number, passing: boolean?)
		if share < 0.5 then
			-- (what joins them meanwhile: the plates a light deadlift bar lies on are only put down now. Studio 2026-12-25)
			if not out then
				for _, thing in ipairs(things) do
					table.insert(late, thing.DescendantAdded:Connect(take))
				end
			end
			out = true
			for part in pairs(found) do
				(part :: any).LocalTransparencyModifier = 1
			end
			for _, sign in ipairs(signs) do
				sign.Enabled = false
			end
		elseif out then
			out = false
			for _, link in ipairs(late) do
				link:Disconnect()
			end
			table.clear(late)
			for part, was in pairs(found) do
				(part :: any).LocalTransparencyModifier = was
			end
			for _, sign in ipairs(signs) do
				sign.Enabled = true
			end
			for _, one in ipairs(tall) do
				one.gone = false
			end
		end
		-- (`passing`: a sign the camera goes close by on its way to the lift, its back filled half the picture. Squat, Studio 2026-12-25)
		local camera = Workspace.CurrentCamera
		if share >= 0.5 and camera then
			for _, one in ipairs(tall) do
				local gone = passing == true and ((camera.CFrame.Position - one.at) * V(1, 0, 1)).Magnitude < 7
				if gone ~= one.gone then
					one.gone = gone
					for _, d in ipairs(one.parts) do
						if found[d] then
							(d :: any).LocalTransparencyModifier = if gone then 1 else found[d]
						elseif d:IsA("LayerCollector") and table.find(signs, d) then
							d.Enabled = not gone
						end
					end
				end
			end
		end
	end
end

-- ---------------------------------------------------------------- petals of flame

--[[
	Over the floor `floor`: they shut round whoever stands there (`opens` = false) or fall open. Looks after itself.
	`loud` 0 = silent, `big` 1 = one person.
]]
function QueenKit.bloom(floor: CFrame, k: number, opens: boolean, loud: number?, big: number?)
	local from = ReplicatedStorage:FindFirstChild("SetSceneProps")
	local found = from and from:FindFirstChild("QueenFlames")
	local size = k * (big or 1)
	local folder = Instance.new("Folder")
	folder.Name = "QueenBloom"
	folder.Parent = Workspace
	Debris:AddItem(folder, 3)
	if found and found:IsA("Model") then
		local model = found:Clone()
		model.Parent = folder
		local pieces = DrumKit.pieces(model)
		for _, piece in ipairs(pieces) do
			piece.part.CastShadow = false
		end
		local began = os.clock()
		local spin = math.random() * 6
		local link: RBXScriptConnection
		link = RunService.PreRender:Connect(function()
			local a = os.clock() - began
			local wide, tall, share
			if opens then
				local u = clamp01(a / 0.42)
				local out = 1 - (1 - u) ^ 2
				wide, tall, share = mix(0.80, 1.55, out), mix(1.0, 0.18, u * u), 1 - ease(0.55, 1, u)
			else
				local u = clamp01(a / 0.20)
				wide, tall, share = mix(1.35, 0.80, u), mix(0.08, 1.0, 1 - (1 - u) ^ 2), 1 - ease(0.30, 0.42, a)
			end
			if a > 0.45 then
				link:Disconnect()
				model:Destroy()
				return
			end
			-- (never in the camera's face: on its way to the lift it goes close past them, and all it saw was red. Bench, Studio 2026-12-25)
			local camera = Workspace.CurrentCamera
			if camera then
				share *= ease(4.5, 8.5, ((camera.CFrame.Position - floor.Position) * V(1, 0, 1)).Magnitude / size)
			end
			for i, piece in ipairs(pieces) do
				local way = if string.find(piece.part.Name, "Inner", 1, true) then -1 else 1
				DrumKit.scaled({ piece }, floor * CFrame.Angles(0, spin + way * a * 3.2 + i, 0), V(wide, tall, wide) * size)
				piece.part.LocalTransparencyModifier = 1 - share
			end
		end)
	end
	local at = Tools.spot(folder, "Petals", V(2.6, 4.5, 2.6) * size)
	at.CFrame = floor + UP * 2.8 * size
	QueenKit.petals(at, k):Emit(if opens then 26 else 10)
	if (loud or 0.7) > 0 then
		local sound = Instance.new("Sound")
		sound.SoundId, sound.Volume, sound.PlaybackSpeed = QueenKit.Bloom, loud or 0.7, 0.94 + 0.12 * math.random()
		sound.RollOffMinDistance, sound.RollOffMaxDistance = 12, 90
		sound.Parent = at
		sound:Play()
	end
end

-- ---------------------------------------------------------------- how she walks

QueenKit.Stride = 4.27 -- (studs she covers in two steps, at size 1)
--[[
	The walk on the spot in `base` (WukongKit.move carries it on): `gone` = how far she has come (studs at size 1), `share` 0..1 how much
	of a walk it still is (0 = standing). Each foot stays where it was put while it carries her.
]]
function QueenKit.walk(body: any, base: CFrame, gone: number, share: number)
	local k: number = body.tall
	local phase = gone / QueenKit.Stride
	local half = QueenKit.Stride / 4 * 1.16 -- (a foot is down for 58 of every 100)
	local wave = math.sin(phase * math.pi * 2)
	body:hips(V(-0.10 * wave * k * share, (-0.10 - 0.07 * math.cos(phase * math.pi * 4)) * k * share, 0), 1, -7 * math.cos(phase * math.pi * 2) * share, 5 * wave * share)
	body:spine(V(5, 11 * math.cos(phase * math.pi * 2) * share, -5 * wave * share), V(3, -4 * math.cos(phase * math.pi * 2) * share, 0))
	for _, side in ipairs({ "Left", "Right" }) do
		local out = if side == "Right" then 1 else -1
		local p = (phase + (if side == "Left" then 0 else 0.5)) % 1
		local z, lift, tip
		if p < 0.58 then
			local u = p / 0.58
			z, lift, tip = mix(-half, half, u), 0, 42 * ease(0.62, 1, u) - 16 * (1 - ease(0, 0.16, u))
		else
			local u = (p - 0.58) / 0.42
			z, lift, tip = mix(half, -half, u * u * (3 - 2 * u)), math.sin(math.pi * u) * 0.42, mix(42, -16, ease(0, 0.9, u))
		end
		-- (one foot nearly in front of the other)
		body:foot(side, base * V(out * body.hipOut * mix(1.15, 0.62, share), 0, (z * share - 0.12 * out * (1 - share)) * k), lift * k * share, mix(12, 4, share), tip * share)
	end
end

-- ---------------------------------------------------------------- free floor

export type Thing = { at: CFrame, half: Vector3 }
-- What stands within `studs` of `near` in the hall `rack` belongs to, as flat boxes (its things answer no ray: QueenKit.clearSpace).
function QueenKit.thingsAbout(rack: Instance?, near: Vector3, studs: number): { Thing }
	local list = {}
	local hall = rack and rack.Parent
	while hall and hall.Parent and hall.Parent ~= Workspace and hall.Parent.Parent ~= Workspace do
		hall = hall.Parent
	end
	if hall == nil or hall == Workspace then
		return list
	end
	local function look(folder: Instance, deep: number)
		for _, thing in ipairs(folder:GetChildren()) do
			if thing:IsA("Folder") and deep > 0 then
				look(thing, deep - 1)
			elseif thing:IsA("Model") and thing ~= rack and (thing:GetPivot().Position - near).Magnitude < studs then
				local at, size = thing:GetBoundingBox()
				if size.Magnitude > 18 then
					if deep > 0 then
						look(thing, deep - 1)
					end
				elseif size.Y > 0.8 and at.Position.Y - size.Y / 2 < near.Y + 5 then
					table.insert(list, { at = at, half = size / 2 })
				end
			end
		end
	end
	look(hall, 3)
	return list
end

-- How far `spot` is from a thing's edge, on the floor.
function QueenKit.edgeAway(thing: Thing, spot: Vector3): number
	local own = thing.at:PointToObjectSpace(spot)
	return V(math.max(math.abs(own.X) - thing.half.X, 0), 0, math.max(math.abs(own.Z) - thing.half.Z, 0)).Magnitude
end

-- ---------------------------------------------------------------- the men

export type Bearer = { body: any, model: Model, figure: any, face: any, sole: number, spotter: Model?, lent: boolean? } -- (`spotter`: the real one he stands in for; `lent`: somebody else looks after him now)

--[[
	`count` men, made one a frame, from this platform's own spotters (gone from sight until `back`), and where there are not
	enough of them (a deadlift, a scene watched away from a platform) from one kept for it (server Economy/SetSceneProps).
	Returns the list they come into and `back()`.
]]
-- (men still busy near here from the last time, Meet/QueenCarry: they are done as soon as they are wanted again)
local atWork: { { at: Vector3, finish: () -> (), lend: (() -> Bearer?)? } } = {}
function QueenKit.busy(at: Vector3, finish: () -> (), lend: (() -> Bearer?)?)
	table.insert(atWork, { at = at, finish = finish, lend = lend })
end
-- One of the men busy near here, for a scene of its own (Meet/QueenLeaves). Whoever gets him looks after him from now on.
function QueenKit.lend(near: Vector3): Bearer?
	for _, one in ipairs(atWork) do
		if one.lend and (one.at - near).Magnitude < 12 then
			return one.lend()
		end
	end
	return nil
end
-- A man on his own (there are none at work: a scene watched away from a meet), standing on `floor`.
function QueenKit.oneMan(folder: Instance, floor: CFrame): Bearer?
	local kept = ReplicatedStorage:FindFirstChild("SetSceneProps")
	local spare = kept and kept:FindFirstChild("QueenBearer")
	if spare == nil or not spare:IsA("Model") then
		return nil
	end
	local figure = SceneFigure.copy(spare, 1, folder)
	for _, d in ipairs(figure.model:GetDescendants()) do
		if d:IsA("BasePart") or d:IsA("Decal") then
			(d :: any).LocalTransparencyModifier = 0
		end
	end
	figure.model.Name = "Bearer"
	local body = ActingBody.new(figure.model)
	if body == nil then
		figure.model:Destroy()
		return nil
	end
	local bearer: Bearer = { body = body, model = figure.model, figure = figure, face = figure, sole = body.sole, lent = true }
	QueenKit.place(bearer, floor)
	return bearer
end
function QueenKit.free(finish: () -> ())
	for i = #atWork, 1, -1 do
		if atWork[i].finish == finish then
			table.remove(atWork, i)
		end
	end
end

function QueenKit.bearers(folder: Instance, near: Vector3, rack: Instance?, count: number): ({ Bearer }, () -> (), (Bearer) -> ())
	for _, one in ipairs(table.clone(atWork)) do
		if (one.at - near).Magnitude < 25 then
			one.finish()
		end
	end
	local list: { Bearer } = {}
	local crew = { hidden = {} } :: any
	local real = SenpuKit.spottersNear(near, 45, rack)
	local kept = ReplicatedStorage:FindFirstChild("SetSceneProps")
	local spare = kept and kept:FindFirstChild("QueenBearer")
	for _, spotter in ipairs(real) do
		SenpuKit.hideSpotter(crew, spotter)
	end
	local over = false
	task.spawn(function()
		for i = 1, count do
			local source = real[i] or spare
			if over or source == nil or not source:IsA("Model") then
				break
			end
			local figure = SceneFigure.copy(source, 1, folder)
			local was = crew.hidden[source]
			for _, d in ipairs(figure.model:GetDescendants()) do
				for _, tag in ipairs(CollectionService:GetTags(d)) do
					CollectionService:RemoveTag(d, tag)
				end
				if d:IsA("BasePart") or d:IsA("Decal") then
					(d :: any).LocalTransparencyModifier = 0
				end
			end
			for _, tag in ipairs(CollectionService:GetTags(figure.model)) do
				CollectionService:RemoveTag(figure.model, tag)
			end
			if was then
				-- (copied while the real one was out of sight: what he looked like before, part by part)
				local before = source:GetDescendants()
				local seen: { [string]: number } = {}
				for _, d in ipairs(before) do
					if was[d] then
						seen[d:GetFullName():sub(#source:GetFullName() + 1)] = was[d]
					end
				end
				for _, d in ipairs(figure.model:GetDescendants()) do
					local t = seen[d:GetFullName():sub(#figure.model:GetFullName() + 1)]
					if t then
						(d :: any).Transparency = t
					end
				end
			end
			figure.model.Name = "Bearer"
			local body = ActingBody.new(figure.model)
			if body == nil then
				figure.model:Destroy()
				break
			end
			local bearer: Bearer = { body = body, model = figure.model, figure = figure, face = figure, sole = body.sole, spotter = real[i] }
			QueenKit.place(bearer, CFrame.new(near - UP * 60 + V(i * 8, 0, 0)))
			table.insert(list, bearer)
			task.wait()
		end
	end)
	return list, function()
		if not over then
			over = true
			for spotter in pairs(table.clone(crew.hidden)) do
				SenpuKit.seeSpotter(crew, spotter)
			end
			for _, bearer in ipairs(list) do
				if not bearer.lent then
					bearer.model:Destroy()
				end
			end
			table.clear(list)
		end
	end, function(bearer: Bearer)
		-- (one of them alone: the real one is there again and his copy is gone, in the same frame)
		if bearer.spotter then
			SenpuKit.seeSpotter(crew, bearer.spotter)
		end
		bearer.model:Destroy()
	end
end

-- He stands on `floor`, ready to be posed this frame.
function QueenKit.place(bearer: Bearer, floor: CFrame)
	local root: BasePart = bearer.figure.root
	bearer.model:PivotTo(floor * CFrame.new(0, bearer.sole, 0) * root.CFrame:ToObjectSpace(bearer.model:GetPivot()))
	bearer.body:begin(false)
end

-- Turns the whole posed man about a line through his feet: falling flat on his face (`down` 0..1).
function QueenKit.fall(bearer: Bearer, floor: CFrame, down: number)
	local goal = floor * CFrame.new(0, 0.55 * bearer.body.tall * down, 0) * CFrame.Angles(-rad(88) * down, 0, 0)
	local body = bearer.body
	local joint = body.joints.Root
	local frame = body.root.CFrame * (joint.Attachment0 :: Attachment).CFrame
	joint.Transform = frame:Inverse() * goal * floor:Inverse() * frame * joint.Transform
end

return QueenKit
