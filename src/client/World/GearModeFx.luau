--!strict
--[[
	GearModeFx
	Client / World

	The moment gear with modes changes (Brunhild's set, server Economy/GearModes): a ring of fire runs up the body from the
	feet to over the head in RISE seconds, in the new mode's colours, and the new gear is there. It starts in the very frame
	this player's game shows the new outfit (MuscleWearGate marks it), so the fire and the change belong together.

	EACH DRESS ARRIVES IN ITS OWN WAY (user 2026-12-25: "make sure you make the changing modes for the gear to match the character"):
	rose petals whirl up round her, crystal splinters burst off her, snow drifts down, swan feathers float away and sink.
	Each has its own sound under the fire's.

	Looks only, on this screen, for characters within NEAR studs. PERFORMANCE: two invisible parts, two emitters and two sounds for a few seconds.
]]

local CollectionService = game:GetService("CollectionService")
local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local ClothesConfig = require(Config:WaitForChild("ClothesConfig"))
local GearSkinConfig = require(Config:WaitForChild("GearSkinConfig"))

local MuscleWearGate = require(script.Parent:WaitForChild("MuscleWearGate"))

local GearModeFx = {}

local SHOWN = "MuscleWearShown" -- (MuscleWearGate)
local NEAR, RISE = 90, 0.75
local FLAMES_A_SECOND = 230
local FLAME = "rbxassetid://129918537976953" -- (art/ui/senpu/senpu_flame.png, four in one)
local CHANGE = "rbxassetid://128882051173491" -- (art/sounds/brunhild/gear_change_01.wav, ElevenLabs: the fire goes up, the gear rings shut)
local rgb = Color3.fromRGB
-- the fire's colours in each mode: hot, body, end. "" = the default mode.
local COLOURS: { [string]: { Color3 } } = {
	[""] = { rgb(255, 214, 120), rgb(240, 60, 60), rgb(130, 0, 24) },
	Squat = { rgb(255, 236, 246), rgb(255, 120, 186), rgb(196, 30, 112) },
	Bench = { rgb(236, 252, 255), rgb(84, 226, 190), rgb(70, 90, 224) },
	Deadlift = { rgb(255, 232, 160), rgb(255, 146, 70), rgb(236, 70, 84) },
}
-- (her miss: the dress goes to ash from the head down, and what it was made of falls off her. No fire, no sound of its own)
local ASH = { rgb(255, 150, 90), rgb(120, 92, 88), rgb(58, 52, 54) }

-- (her aura is in them too: client World/QueenAura)
GearModeFx.Colours = COLOURS

-- What flies with the fire: four pictures in one (art/scripts/make_queen_flourish_01.py). `count` in all, `size` in studs, `life` in
-- seconds, `speed` = outward from her, `fall` = pull downward (minus: it rises), `drag` = how soon the air holds it, `spin` in degrees a second,
-- `whirl` = it is thrown round her instead of straight off. `sound` = art/sounds/brunhild/change_*.mp3, ElevenLabs.
type Flourish = { picture: string, count: number, size: number, life: NumberRange, speed: NumberRange, fall: number, drag: number, spin: number,
	whirl: boolean?, light: number, sound: string, volume: number }
local FLOURISH: { [string]: Flourish } = {
	[""] = { picture = "rbxassetid://101526096130294", count = 46, size = 0.62, life = NumberRange.new(1.0, 1.7), speed = NumberRange.new(5, 8), fall = -1.5, drag = 2.2,
		spin = 200, whirl = true, light = 0.1, sound = "rbxassetid://130422564349144", volume = 0.6 },
	Squat = { picture = "rbxassetid://71873512080266", count = 40, size = 0.50, life = NumberRange.new(0.6, 1.1), speed = NumberRange.new(9, 15), fall = 16, drag = 1.6,
		spin = 320, light = 0.35, sound = "rbxassetid://106285643393085", volume = 0.6 },
	Bench = { picture = "rbxassetid://135052290070119", count = 52, size = 0.46, life = NumberRange.new(1.5, 2.4), speed = NumberRange.new(2.5, 5), fall = 1.8, drag = 1.4,
		spin = 60, light = 0.5, sound = "rbxassetid://87527959956331", volume = 0.6 },
	Deadlift = { picture = "rbxassetid://115610749584245", count = 34, size = 0.80, life = NumberRange.new(1.5, 2.3), speed = NumberRange.new(6, 9), fall = 3.2, drag = 2.6,
		spin = 90, light = 0.1, sound = "rbxassetid://118021899647718", volume = 0.6 },
}

local function play(character: Model, mode: string, before: string)
	local crumbles = mode == GearSkinConfig.AsleepMode
	local root = character:FindFirstChild("HumanoidRootPart")
	local head, foot, other = character:FindFirstChild("Head"), character:FindFirstChild("LeftFoot"), character:FindFirstChild("RightFoot")
	local camera = Workspace.CurrentCamera
	if not (root and root:IsA("BasePart") and head and head:IsA("BasePart") and foot and foot:IsA("BasePart")
		and other and other:IsA("BasePart") and camera)
		or (root.Position - camera.CFrame.Position).Magnitude > NEAR then
		return
	end
	local c = if crumbles then ASH else COLOURS[mode] or COLOURS[""]
	-- (along the body, from the feet to the head: lying on the bench the ring runs that way too)
	local function ends(): (Vector3, Vector3)
		local feet = (foot.Position + other.Position) / 2
		return feet, head.Position + (head.Position - feet).Unit * head.Size.Y * 0.6
	end
	local wide = math.max(3.4, root.Size.X * 1.9)
	local ring = Instance.new("Part")
	ring.Name = "GearModeRing"
	ring.Anchored, ring.CanCollide, ring.CanQuery, ring.CanTouch, ring.Transparency = true, false, false, false, 1
	ring.Size = Vector3.new(wide, 0.2, wide)
	local e = Instance.new("ParticleEmitter")
	e.Texture = FLAME
	e.FlipbookLayout, e.FlipbookMode, e.FlipbookStartRandom = Enum.ParticleFlipbookLayout.Grid2x2, Enum.ParticleFlipbookMode.Random, true
	e.FlipbookFramerate = NumberRange.new(14)
	e.Shape, e.ShapeStyle, e.ShapePartial = Enum.ParticleEmitterShape.Disc, Enum.ParticleEmitterShapeStyle.Volume, 1
	e.EmissionDirection = Enum.NormalId.Top
	e.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, c[1]), ColorSequenceKeypoint.new(0.35, c[2]), ColorSequenceKeypoint.new(1, c[3]) })
	e.LightEmission, e.LightInfluence, e.Brightness = if crumbles then 0.05 else 0.35, if crumbles then 0.6 else 0, if crumbles then 1 else 1.8
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7), NumberSequenceKeypoint.new(0.3, 1.5), NumberSequenceKeypoint.new(1, 0.3) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.05), NumberSequenceKeypoint.new(0.6, 0.25), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime, e.Speed = NumberRange.new(0.28, 0.5), NumberRange.new(1.5, 3)
	e.Rotation = NumberRange.new(-10, 10)
	e.Rate = 0
	e.Parent = ring
	-- (the petals, splinters, snow or feathers: from a part of their own, turned to throw them the way they should go)
	local f = FLOURISH[if crumbles then before else mode] or FLOURISH[""]
	local thrower = Instance.new("Part")
	thrower.Name = "GearModeFlourish"
	thrower.Anchored, thrower.CanCollide, thrower.CanQuery, thrower.CanTouch, thrower.Transparency = true, false, false, false, 1
	thrower.Size = Vector3.new(0.6, 0.6, 0.6)
	local p = Instance.new("ParticleEmitter")
	p.Texture = f.picture
	p.FlipbookLayout, p.FlipbookMode, p.FlipbookStartRandom = Enum.ParticleFlipbookLayout.Grid2x2, Enum.ParticleFlipbookMode.Random, true
	p.FlipbookFramerate = NumberRange.new(0) -- (each keeps the one picture it was born with)
	p.FlipbookBlendFrames = false -- (or it is a mix of two of them, their edges showing)
	p.EmissionDirection = Enum.NormalId.Front
	p.SpreadAngle = Vector2.new(16, 24)
	p.LightEmission, p.LightInfluence, p.Brightness = f.light, 0.2, 1.25
	p.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, f.size * 0.5, f.size * 0.1), NumberSequenceKeypoint.new(0.15, f.size, f.size * 0.28),
		NumberSequenceKeypoint.new(1, f.size * 0.85, f.size * 0.2) })
	p.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.05), NumberSequenceKeypoint.new(1, 1) })
	p.Lifetime, p.Speed, p.Drag = f.life, if crumbles then NumberRange.new(1.0, 3.0) else f.speed, if crumbles then 0.6 else f.drag
	p.Acceleration = Vector3.new(0, if crumbles then -9 else -f.fall, 0)
	p.Rotation, p.RotSpeed = NumberRange.new(0, 360), NumberRange.new(-f.spin, f.spin)
	p.Rate = 0
	p.Parent = thrower
	local low, high = ends()
	ring.CFrame = CFrame.new(low)
	thrower.CFrame = CFrame.new(low)
	thrower.Parent = Workspace
	Debris:AddItem(thrower, RISE + f.life.Max + 0.5)
	ring.Parent = Workspace
	Debris:AddItem(ring, RISE + 1.5)
	-- (from the body, so a rack away it is quieter; its own part, or it would go with the ring)
	for _, heard in ipairs({ { "GearModeChange", CHANGE, 0.42 }, { "GearModeFlourish", f.sound, f.volume } } :: { { any } }) do
		if crumbles then
			break
		end
		local sound = Instance.new("Sound")
		sound.Name, sound.SoundId, sound.Volume = heard[1], heard[2], heard[3]
		sound.RollOffMode, sound.RollOffMinDistance, sound.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 12, 80
		sound.Parent = root
		sound:Play()
		Debris:AddItem(sound, 4)
	end
	local t, owed, thrown = 0, 0, 0
	local step: RBXScriptConnection
	step = RunService.Heartbeat:Connect(function(dt)
		t += dt
		if t > RISE or character.Parent == nil then
			step:Disconnect()
			return
		end
		low, high = ends()
		local up = (high - low).Unit
		local share = t / RISE
		local where = if crumbles then 1 - share else share
		local side = if math.abs(up.Y) > 0.98 then Vector3.xAxis else Vector3.yAxis
		local right = up:Cross(side).Unit
		ring.CFrame = CFrame.fromMatrix(low:Lerp(high, where * where * (3 - 2 * where)), right, up)
		-- (by hand: Roblox lets no Rate through at low graphics settings)
		owed += dt * FLAMES_A_SECOND
		local n = math.floor(owed)
		owed -= n
		e:Emit(n)
		-- (one at a time as the fire climbs, each off another side of her)
		while thrown < f.count * share do
			thrown += 1
			local a = thrown * 2.4
			local out = right * math.cos(a) + up:Cross(right) * math.sin(a)
			local way = if f.whirl then up:Cross(out) * 0.85 + out * 0.4 + up * 0.35 else out + up * 0.25
			local from = low:Lerp(high, math.clamp(where + math.sin(a * 3.1) * 0.12, 0, 1)) + out * wide * 0.32
			thrower.CFrame = CFrame.lookAt(from, from + way, up)
			p:Emit(1)
		end
	end)
end

-- The pictures of every mode, loaded as soon as anyone here wears such gear: long before the first lift.
local warmed = false
local function warmAll()
	if warmed then
		return
	end
	warmed = true
	-- (what flies and what is heard too: the first change of the day had no petals, their picture was still on its way, Studio 2026-12-25)
	task.spawn(function()
		local list: { any } = { FLAME }
		local function heard(id: string)
			local sound = Instance.new("Sound") -- (a sound is only fetched for a Sound that has it)
			sound.SoundId = id
			table.insert(list, sound)
		end
		heard(CHANGE)
		for _, f in pairs(FLOURISH) do
			table.insert(list, f.picture)
			heard(f.sound)
		end
		-- (and what her scenes are played with: the stone was not there yet the first time they came in with it, Studio 2026-12-25)
		local props = ReplicatedStorage:WaitForChild("SetSceneProps", 20)
		for _, prop in ipairs(if props then props:GetChildren() else {}) do
			if string.sub(prop.Name, 1, 5) == "Queen" and prop.Name ~= "QueenBearer" then
				table.insert(list, prop:Clone())
			end
		end
		ContentProvider:PreloadAsync(list)
		for _, item in ipairs(list) do
			if typeof(item) == "Instance" then
				item:Destroy()
			end
		end
	end)
	task.spawn(function()
		local folder = ReplicatedStorage:WaitForChild(GearSkinConfig.ModeLooksFolder, 20)
		for _, look in ipairs(if folder then folder:GetChildren() else {}) do
			if look:IsA("SurfaceAppearance") then
				MuscleWearGate.warmLook(look)
				task.wait(0.4)
			end
		end
	end)
end

function GearModeFx.start()
	local last: { [Instance]: string } = setmetatable({}, { __mode = "k" }) :: any
	local function look(folder: Instance)
		local character = folder.Parent
		if folder:GetAttribute(SHOWN) ~= true or character == nil or not character:IsA("Model") or not character:IsDescendantOf(Workspace) then
			return
		end
		local mode = if character:GetAttribute("GearHasModes") == true then tostring(character:GetAttribute(GearSkinConfig.ModeAttribute) or "") else nil
		if mode then
			warmAll()
		end
		local before = last[character]
		last[character] = mode :: any
		if mode and before and before ~= mode then
			play(character, mode, before)
		end
	end
	local function add(folder: Instance)
		folder:GetAttributeChangedSignal(SHOWN):Connect(function()
			look(folder)
		end)
		look(folder)
	end
	CollectionService:GetInstanceAddedSignal(ClothesConfig.OutfitTag):Connect(add)
	for _, folder in ipairs(CollectionService:GetTagged(ClothesConfig.OutfitTag)) do
		add(folder)
	end
end

return GearModeFx
