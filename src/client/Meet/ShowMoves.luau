--!strict
--[[
	ShowMoves
	Client / Meet

	What happens to a lifter who has just bought premium or Titan Fuel (user 2026-12-30: "why would a player feel accomplished
	after buying premium just to have a icon be on the left of their screen"). Their own body does it, with the real thing in its
	hands, and everybody near sees it (server Economy/PurchaseShow; played by Meet/ActedMoves, filmed by Meet/CelebrationCinema).

		TheGoldBelt     the gym goes dark, one lamp on them. A gold belt comes down out of the dark; they take it in both hands, pull it
		                in, and throw it up over their head. PREMIUM PLUS: its five Golden Crates come down round them
		TheTitanFuel    they drink a whole can of it and blow up: one arm, the other, the trunk, then all of them, to a giant twice their size
		                (user 2026-12-30: "show the character drinking it and then growing extremely buff adn big, then just deflate back to
		                original size"; Meet/BodySwell, server Economy/TitanBody)

	PERFORMANCE: one belt (and five crates), or one can and one stand-in body; one lamp, a few emitters, for six to ten seconds.
]]

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local GearStatsConfig = require(Config:WaitForChild("GearStatsConfig"))
local MeetSoundConfig = require(Config:WaitForChild("MeetSoundConfig"))
local MusicConfig = require(Config:WaitForChild("MusicConfig"))
local LiftJuiceConfig = require(Config:WaitForChild("LiftJuiceConfig"))
local StoreConfig = require(Config:WaitForChild("StoreConfig"))
local ShopRemotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Economy"):WaitForChild("ShopRemotes"))
local WorldFolder = script.Parent.Parent:WaitForChild("World")
local PlayerSettings = require(WorldFolder:WaitForChild("PlayerSettings"))
local SceneCamera = require(WorldFolder:WaitForChild("SceneCamera"))
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local BodySwell = require(script.Parent:WaitForChild("BodySwell"))
local SenpuKit = require(script.Parent:WaitForChild("SenpuKit"))
local ShadowKit = require(script.Parent:WaitForChild("ShadowKit"))

local V, UP, rgb = Vector3.new, Vector3.yAxis, Color3.fromRGB
local ease, clamp01, mix = Tools.ease, Tools.clamp01, Tools.mix
local during = SenpuKit.during
local GOLD = rgb(255, 200, 70)
local PREMIUM_CHIME = "rbxassetid://100303701387145"
-- Premium's own music, from the belt going up until the scene is over, then slowly away (user 2026-12-30: "it should last until the
-- animation ends then fade out slowly"). Its file is 16 seconds long.
local PREMIUM_THEME, THEME_VOLUME, THEME_FADE = "rbxassetid://127638317898616", 0.8, 5
local THEME_REACH = 60 -- studs: whoever is this near hears it instead of the gym's music

local ShowMoves = {}

local function sound(root: BasePart, id: string, volume: number, speed: number?, group: string?): Sound
	local made = Instance.new("Sound")
	made.Name = "ShowSound"
	PlayerSettings.put(made, group or "Celebrations")
	made.SoundId, made.Volume, made.PlaybackSpeed = id, volume, speed or 1
	made.RollOffMode, made.RollOffMinDistance, made.RollOffMaxDistance = Enum.RollOffMode.InverseTapered, 14, 110
	made.Parent = root
	-- (always to its own end: the ring of a chime goes on after the scene)
	made.Ended:Once(function()
		made:Destroy()
	end)
	made:Play()
	task.delay(30, function()
		made:Destroy()
	end)
	return made
end

-- The game's own music makes room for a scene's (World/MusicPlayer), or comes back.
local function roomForMusic(at: Vector3, on: boolean)
	local camera = Workspace.CurrentCamera
	local hears = camera ~= nil and (camera.CFrame.Position - at).Magnitude < THEME_REACH and not PlayerSettings.isOff("Celebrations")
	Players.LocalPlayer:SetAttribute(MusicConfig.OwnMusicAttribute, if on and hears then true else nil)
end

-- The room's own light goes down round them and only the lamp on them is left: on their own screen only.
-- (the gym's rooms have lamps of their own, which Lighting can't turn down: the exposure takes those, and the scene's lamp is that much stronger)
local LIGHT = { "Brightness", "EnvironmentDiffuseScale", "EnvironmentSpecularScale" }
local EXPOSURE, LAMP = -2.6, 5
local COLOURS = { "Ambient", "OutdoorAmbient" }
local function darkness(): ((number, number) -> (), () -> ())
	local lighting = game:GetService("Lighting") :: any
	local was: { [string]: any } = {}
	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name = "ShowDark"
	tint.Parent = lighting
	return function(dark: number, warm: number)
		if next(was) == nil then
			was.ExposureCompensation = lighting.ExposureCompensation
			for _, list in ipairs({ LIGHT, COLOURS }) do
				for _, name in ipairs(list) do
					was[name] = lighting[name]
				end
			end
		end
		for _, name in ipairs(LIGHT) do
			lighting[name] = was[name] * (1 - 0.94 * dark)
		end
		lighting.ExposureCompensation = was.ExposureCompensation + EXPOSURE * dark
		for _, name in ipairs(COLOURS) do
			lighting[name] = was[name]:Lerp(rgb(9, 9, 14), 0.96 * dark)
		end
		tint.Contrast = 0.12 * dark
		tint.Saturation = 0.12 * warm
	end, function()
		for name, value in pairs(was) do
			lighting[name] = value
		end
		tint:Destroy()
	end
end

local function lampOver(figure: Model, folder: Folder, base: CFrame, k: number, colour: Color3): (number) -> ()
	local at = Tools.spot(folder, "ShowLamp")
	-- (under the room's ceiling, however low that is: a lamp above it lights nothing)
	local look = RaycastParams.new()
	look.FilterType = Enum.RaycastFilterType.Exclude
	look.FilterDescendantsInstances = { folder, figure }
	look.RespectCanCollide = false
	local from = base * V(0, 6 * k, -5 * k)
	local roof = Workspace:Raycast(from, Vector3.yAxis * 9 * k, look)
	local high = 6 * k + (if roof then math.max(roof.Distance - 0.8, 0) else 9 * k)
	at.CFrame = CFrame.lookAt(base * V(0, high, -5 * k), base * V(0, 3 * k, 0), base.RightVector)
	local lamp = Instance.new("SpotLight")
	lamp.Face, lamp.Angle, lamp.Range, lamp.Color, lamp.Brightness, lamp.Shadows = Enum.NormalId.Front, 46, 34 * k, colour, 0, true
	lamp.Parent = at
	return function(power: number)
		lamp.Brightness = power * LAMP
	end
end

local function glitter(folder: Folder, k: number, colour: Color3): (Part, ParticleEmitter)
	local at = Tools.spot(folder, "Glitter", V(2.4, 0.6, 2.0) * k)
	return at, Tools.emitter(at, { Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(colour), LightEmission = 0.7,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.26 * k), NumberSequenceKeypoint.new(1, 0) }), Lifetime = NumberRange.new(0.5, 1.2),
		Speed = NumberRange.new(2 * k, 13 * k), Drag = 3, SpreadAngle = Vector2.new(180, 180), Acceleration = V(0, -9, 0), Rotation = NumberRange.new(0, 360) })
end

local function facesOf(figure: Model): any
	local head = figure:FindFirstChild("Head")
	return { face = head and head:FindFirstChildOfClass("FaceControls") }
end

-- ------------------------------------------------------------------------------------------------------------ THE GOLD BELT
-- In seconds (6.6 in all: CelebrationConfig.Shows)
local TAKES, PULLS, THROWS, HIGH, CRATES = 1.75, 2.25, 2.75, 3.02, 3.35
local BELT_SIZE = 2.0
local SPOTS = { V(-4.6, 0, -2.2), V(4.7, 0, -1.6), V(-6.4, 0, 1.6), V(6.6, 0, 2.0), V(0.4, 0, 5.4) }

local function goldenCrate(folder: Folder, scale: number): (Model?, number)
	local template = ReplicatedStorage:FindFirstChild(ShopRemotes.CRATE_MODEL_NAME)
	if template == nil or not template:IsA("Model") then
		return nil, 0
	end
	local model = template:Clone()
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			local piece = string.match(part.Name, "_(%w+)$") or ""
			local label = string.match(piece, "^LidLabel(%w+)$") or string.match(piece, "^Label(%w+)$")
			if label or string.sub(piece, 1, 8) == "Platform" or string.sub(piece, 1, 5) == "Plate" or string.sub(piece, 1, 4) == "Glow" then
				part:Destroy()
			else
				part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
				if piece == "Body" or piece == "Lid" then
					part.Color = rgb(232, 164, 34)
				end
			end
		end
	end
	model:ScaleTo(model:GetScale() * scale)
	local box, size = model:GetBoundingBox()
	model.WorldPivot = box * CFrame.new(0, -size.Y / 2, 0)
	model.Parent = folder
	return model, size.Y
end

function ShowMoves.TheGoldBelt(context: any): any
	local figure: Model, body, base: CFrame, folder: Folder = context.figure, context.body, context.base, context.folder
	local k: number = context.size
	local root = figure:FindFirstChild("HumanoidRootPart") :: BasePart
	local own = Players.LocalPlayer.Character == figure
	local once, face = SenpuKit.onces(), facesOf(figure)
	local belt: Model? = context.prop("GoldBelt", BELT_SIZE * k)
	local dark, darkOff = darkness()
	local lamp = lampOver(figure, folder, base, k, rgb(255, 243, 220))
	local sparkAt, sparks = glitter(folder, k, GOLD)
	local dust = SenpuKit.dust(folder, k)
	local theme: Sound? = nil
	local crates: { Model } = {}
	if figure:GetAttribute("ShowKind") == "PremiumPlus" then
		for _ = 1, #SPOTS do
			local one = goldenCrate(folder, 1)
			if one then
				table.insert(crates, one)
				Tools.see(one, 0)
			end
		end
	end

	-- Where the belt's middle is (from the floor under them, their size): out of the dark, into the hands, in to the chest, up.
	local shoulder = body.shoulder / k
	local top = shoulder + 2.05
	local PATH = { { 0.25, V(0, top + 8.5, -1.15) }, { TAKES, V(0, top - 0.35, -1.15) }, { PULLS, V(0, shoulder - 0.62, -1.72) }, { THROWS, V(0, shoulder - 0.72, -1.72) },
		{ HIGH, V(0, top, -0.42) }, { 6.2, V(0, top - 0.03, -0.42) } }
	local function beltAt(t: number): CFrame
		local p: Vector3
		if t < TAKES then
			local u = Tools.arrive(0.25, TAKES, t)
			p = PATH[1][2]:Lerp(PATH[2][2], u)
		elseif t < PULLS then
			p = PATH[2][2]:Lerp(PATH[3][2], ease(TAKES, PULLS, t))
		elseif t < THROWS then
			p = PATH[3][2]:Lerp(PATH[4][2], ease(PULLS, THROWS, t))
		else
			local u = Tools.arrive(THROWS, HIGH, t)
			p = PATH[4][2]:Lerp(PATH[5][2], u) + V(0, 0, -0.5 * math.sin(math.pi * u))
		end
		local swing = (1 - ease(1.1, TAKES, t))
		local tip = mix(0, 16, ease(TAKES, PULLS, t)) * (1 - ease(THROWS, HIGH, t)) + 14 * ease(THROWS, HIGH, t)
		return base * CFrame.new(p * k) * CFrame.Angles(math.rad(tip), math.rad(300 * swing), math.rad(5 * math.sin(t * 2.4) * swing))
	end
	local HALF = 0.665 * BELT_SIZE

	local function step(t: number, _: number, _: number)
		local at = beltAt(t)
		local reach = ease(0.85, TAKES - 0.06, t)
		local heavy = during(TAKES, TAKES + 0.18, TAKES + 0.18, PULLS + 0.2, t)
		local gather = during(PULLS, THROWS - 0.05, THROWS - 0.02, HIGH, t)
		local proud = ease(THROWS, HIGH + 0.1, t)
		body:hips(V(0, -0.10 - 0.34 * heavy - 0.52 * gather - 0.06 * proud, 0) * k, 5 * heavy + 10 * gather - 5 * proud, 0, 0)
		body:spine(V(-4 * gather + 7 * proud, 0, 0), V(-14 * (1 - ease(0.45, 0.95, t)) + 26 * during(0.45, 0.95, TAKES, PULLS, t) - 10 * during(TAKES + 0.1, PULLS, THROWS - 0.1, HIGH, t) + 12 * proud, 0, 0))
		body:stand(body.hipOut * mix(1.2, 1.75, ease(TAKES - 0.4, PULLS, t)), 0, 16)
		local chest: CFrame = body:chest()
		for _, side in ipairs({ "Left", "Right" }) do
			local o = if side == "Right" then 1 else -1
			local hang = chest * V(o * (body.shoulderOut + 0.42 * k), -1.72 * k, -0.30 * k)
			local flat = CFrame.new(at.Position) * base.Rotation -- (while it still turns, the hands wait where its sides will be)
			local grip = (if t < TAKES then flat else at) * V(o * (HALF + 0.05) * k, 0, 0.08 * k)
			if t < TAKES then
				grip = (base * CFrame.new(PATH[2][2] * k)) * V(o * (HALF + 0.05) * k, 0, 0.08 * k)
			end
			local spot = hang:Lerp(grip, reach) + chest:VectorToWorldSpace(V(o * 0.5, 0, -0.9)) * k * math.sin(math.pi * reach) * (1 - reach)
			local fingers = chest:VectorToWorldSpace(V(o * 0.05, -1, -0.12)):Lerp(base:VectorToWorldSpace(V(0, 0.62, -0.78)), reach)
			local palm = chest:VectorToWorldSpace(V(-o, 0, 0)):Lerp(base:VectorToWorldSpace(V(-o, 0, 0)), reach)
			body:hand(side, spot, chest:VectorToWorldSpace(V(o, -0.45, 0.35)), fingers.Unit, palm.Unit, 1)
			body:shape(side, if t > TAKES - 0.1 then "Grip" else nil)
		end
		SceneFigure.face(face, "calm", "proud", ease(TAKES, PULLS, t))
		if belt then
			belt:PivotTo(at)
			Tools.see(belt, 1 - ease(6.05, 6.25, t)) -- (behind the black, before the hands let go of it)
		end
		sparkAt.CFrame = CFrame.new(at.Position)
		Tools.steady(sparks, if t > 0.4 and t < TAKES then 16 elseif t > HIGH then 10 else 0)

		if own then
			dark(ease(0, 0.4, t), ease(THROWS, HIGH, t))
			SceneCamera.black(ease(6.0, 6.25, t))
		end
		lamp(mix(0, 9, ease(0.35, 0.6, t)) + 9 * during(THROWS, HIGH, HIGH + 0.15, HIGH + 0.9, t))

		once("lamp", t >= 0.36, function()
			sound(root, GearStatsConfig.Sounds.Drop, 0.7, 0.8)
		end)
		once("take", t >= TAKES, function()
			sound(root, GearStatsConfig.Sounds.Tick, 1, 0.7)
			SceneCamera.shake(0.5, 0.3, base.Position)
		end)
		once("hush", t >= HIGH - 0.6, function()
			roomForMusic(base.Position, true)
		end)
		once("high", t >= HIGH, function()
			sparks:Emit(110)
			dust(base.Position, 40)
			-- (its own chime, user 2026-12-30: "accomplished and luxurious"; no yell, no breathing and no "boring stupid cheering")
			sound(root, PREMIUM_CHIME, 1)
			theme = sound(root, PREMIUM_THEME, THEME_VOLUME)
			SceneCamera.shake(1.2, 0.6, base.Position)
		end)
		for index, one in ipairs(crates) do
			local falls = CRATES + (index - 1) * 0.24
			local u = clamp01((t - falls) / 0.34)
			local after = math.max(t - falls - 0.34, 0)
			local bounce = if u >= 1 then 0.55 * math.exp(-after * 7) * math.abs(math.sin(after * 13)) else 0
			local spot = SPOTS[index]
			Tools.see(one, if u > 0 then 1 else 0)
			one:PivotTo(base * CFrame.new(spot.X * k, 16 * (1 - u * u) + bounce, spot.Z * k) * CFrame.Angles(0, math.rad(180 + index * 47), math.rad(18 * (1 - u))))
			once("crate" .. index, u >= 1, function()
				dust(base * V(spot.X * k, 0, spot.Z * k), 22)
				sound(root, GearStatsConfig.Sounds.Drop, 1, 0.8 + index * 0.05)
				SceneCamera.shake(1.1, 0.3, base.Position)
			end)
		end
	end

	-- One camera: close under the face looking up at what is coming, then back and low as it goes up.
	local function view(t: number): (Vector3, Vector3, number)
		local back = ease(THROWS - 0.15, HIGH + 0.45, t)
		local drift = ease(0, 6.6, t)
		local turn = math.rad(mix(24, -8, drift))
		local far = mix(mix(9.0, 7.4, ease(0, THROWS, t)), if #crates > 0 then 13.5 else 9.6, back)
		return base * V(math.sin(turn) * far * k, mix(2.6, 1.5, back) * k, -math.cos(turn) * far * k), base * V(0, mix(shoulder + 0.75, shoulder - 0.55, back) * k, 0), mix(44, 54, back)
	end
	return { step = step, view = view, clean = function()
		darkOff()
		if own then
			SceneCamera.black(0)
		end
		SceneFigure.face(face, "calm", "calm", 0)
		local music = theme
		theme = nil
		if music and music.Parent then
			TweenService:Create(music, TweenInfo.new(THEME_FADE, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Volume = 0 }):Play()
			task.delay(THEME_FADE, function()
				music:Destroy()
			end)
		end
		task.delay(if music then THEME_FADE * 0.7 else 0, roomForMusic, base.Position, false)
	end }
end

-- ------------------------------------------------------------------------------------------------------------ TITAN FUEL
-- (9.8 in all.) The can comes up and blows its own cap off; three long gulps; the can is thrown away. A quiet moment. Then the right arm
-- blows up, the left one, the trunk, and all of them shoots up to a giant who roars and flexes. It springs a leak: the air goes out, and
-- they are who they were.
local POPS, TIPS, LIPS, GULPS, LOWERS, TOSSES, LANDS = 0.72, 0.95, 1.38, { 1.52, 1.98, 2.44 }, 2.88, 3.12, 3.56
local ARM_1, ARM_2, TRUNK, SHOOTS, GIANT, LEAKS, LETS_GO, FLAT = 3.98, 4.36, 4.74, 5.12, 5.62, 7.36, 7.6, 8.7
local CAN = 1.3
local HAND = 0.68
-- (the can's mouth, from the middle of its bottom, art/scripts/build_titan_can_01.py)
local MOUTH = V(-0.391, 1.227, 0)
local GIANT_SIZE = 1.62 -- times the biggest trained body, where the ceiling lets it
local FUEL = rgb(255, 150, 24)
-- (its own three sounds; an empty one falls back to the nearest the game has)
local OWN_SOUNDS = { Gulp = "rbxassetid://72810540440218", Swell = "rbxassetid://123964235934162", Air = "rbxassetid://139643018913436" }

type ArmPose = { spot: Vector3, elbow: Vector3, fingers: Vector3, palm: Vector3 }

-- 0 before `from`, then up to 1, past it and back, like something blown up in one breath.
local function blow(from: number, t: number): number
	local a = t - from
	return if a <= 0 then 0 else 1 - math.exp(-7.5 * a) * math.cos(12 * a)
end

function ShowMoves.TheTitanFuel(context: any): any
	local figure: Model, body, base: CFrame, folder: Folder = context.figure, context.body, context.base, context.folder
	local k: number = context.size
	local root = figure:FindFirstChild("HumanoidRootPart") :: BasePart
	local own = Players.LocalPlayer.Character == figure
	local once, face = SenpuKit.onces(), facesOf(figure)
	local dark, darkOff = darkness()
	local lamp = lampOver(figure, folder, base, k, rgb(255, 243, 220))
	local cracks = ShadowKit.cracks(folder, k * 2.4, 12, rgb(255, 150, 20))
	local dust = SenpuKit.dust(folder, k * 1.3)
	local sparkAt, sparks = glitter(folder, k, FUEL)

	-- (big hands get a big can, or a heavy lifter's fingers reach right past it)
	local palm = figure:FindFirstChild("RightHand")
	local canSize = CAN * k * (if palm and palm:IsA("BasePart") then math.clamp(palm.Size.X / k / HAND, 1, 1.3) else 1)
	local can: Model? = context.prop("TitanCan", canSize)
	local cap: BasePart? = nil
	local capIn = CFrame.identity
	if can then
		for _, piece in ipairs(can:GetDescendants()) do
			if piece:IsA("BasePart") and string.find(piece.Name, "Cap") then
				cap, capIn = piece, can:GetPivot():ToObjectSpace(piece.CFrame)
			end
		end
	end
	local drops = Tools.emitter(Tools.spot(folder, "FuelDrops", V(0.2, 0.1, 0.2) * k), { Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(FUEL),
		LightEmission = 0.5, Size = NumberSequence.new(0.16 * k), Lifetime = NumberRange.new(0.4, 0.7), Speed = NumberRange.new(0.5, 2.5), SpreadAngle = Vector2.new(70, 70),
		Acceleration = V(0, -24, 0) })
	-- (the air as it goes out: from the fists and the top of the head, hard)
	local jets: { { at: Part, puff: ParticleEmitter } } = {}
	for _ = 1, 3 do
		local at = Tools.spot(folder, "Air", V(0.3, 0.3, 0.3) * k)
		table.insert(jets, { at = at, puff = Tools.emitter(at, { Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(rgb(255, 236, 206)), LightInfluence = 0.5,
			Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35 * k), NumberSequenceKeypoint.new(1, 2.2 * k) }),
			Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }), Lifetime = NumberRange.new(0.35, 0.7),
			Speed = NumberRange.new(16 * k, 26 * k), Drag = 5, SpreadAngle = Vector2.new(13, 13), Rotation = NumberRange.new(0, 360), EmissionDirection = Enum.NormalId.Front }) })
	end
	local inside = Tools.spot(folder, "FuelLight")
	local glow = Instance.new("PointLight")
	glow.Color, glow.Brightness, glow.Range, glow.Shadows = rgb(255, 170, 60), 0, 9 * k, false
	glow.Parent = inside

	-- The giant (server Economy/TitanBody), out of sight until the first arm blows up; or a copy of them, where it isn't there in time.
	local swell: any = nil
	local bodies = ReplicatedStorage:FindFirstChild(StoreConfig.TitanBodies)
	local owner = Players:GetPlayerFromCharacter(figure)
	local mine = bodies and owner and bodies:FindFirstChild(tostring(owner.UserId))
	local giant = mine and mine:FindFirstChild("Giant")
	if giant and giant:IsA("Model") then
		swell = BodySwell.new(figure, giant, folder)
	end
	local copied = false
	local size = GIANT_SIZE
	local look = RaycastParams.new()
	look.FilterType = Enum.RaycastFilterType.Exclude
	look.FilterDescendantsInstances = { folder, figure }
	look.RespectCanCollide = false
	local roof = Workspace:Raycast(base * V(0, 6.5 * k, 0), UP * 20, look)
	local function fit()
		if swell and roof then
			size = math.clamp((6.5 * k + roof.Distance - 0.7) / swell.height, 1.05, GIANT_SIZE)
		end
	end
	fit()
	local last: { number } = {}

	-- The can: `lean` = where its bottom-to-top points in the plane they look along: 90 upright, 0 lying with its top at their face, below that
	-- tipped up over it. Its neck is on the far side from them and its picture to their right: tipped, its handle is under their chin, not in their face.
	local function canAt(mouth: Vector3, lean: number): CFrame
		local back, a = -base.LookVector, math.rad(lean)
		local y = back * math.cos(a) + UP * math.sin(a)
		local x = back * math.sin(a) - UP * math.cos(a)
		local frame = CFrame.fromMatrix(Vector3.zero, x, y, x:Cross(y))
		return frame + (mouth - frame * (MOUTH * canSize))
	end
	local function canNow(t: number, head: CFrame, hs: number): CFrame
		local lips = head.Position + head.LookVector * 0.62 * hs - head.UpVector * 0.24 * hs
		local chestHigh = base * V(0.02 * k, body.shoulder + 0.1 * k, -1.75 * k)
		local up = ease(TIPS, LIPS, t) * (1 - ease(LOWERS, TOSSES, t))
		local gulp = 0
		for _, at in ipairs(GULPS) do
			gulp += during(at, at + 0.16, at + 0.2, at + 0.4, t)
		end
		local lean = mix(84, -44 - 14 * ease(LIPS, LOWERS, t) - 5 * gulp, up) + 5 * math.sin(t * 48) * during(0.3, 0.5, POPS - 0.02, POPS, t)
		local mouth = chestHigh:Lerp(lips, up) + base.LookVector * 0.4 * k * math.sin(math.pi * up)
		return canAt(mouth, lean)
	end
	local thrown: CFrame? = nil
	local lies = base * CFrame.new(3.6 * k, 0.27 * canSize, -2.3 * k) * CFrame.Angles(0, math.rad(35), 0) * CFrame.Angles(math.rad(-90), 0, 0)

	-- The arms' poses, seen from the chest: `o` = +1 the right one.
	local function arms(b: any, o: number): { [string]: ArmPose }
		local kk = b.tall
		local trunk = b.model:FindFirstChild("UpperTorso") :: BasePart
		local out, front = b.shoulderOut, trunk.Size.Z / 2
		return {
			hang = { spot = V(o * (out + 0.42 * kk), -1.72 * kk, -0.30 * kk), elbow = V(o, -0.35, 0.45), fingers = V(-0.05 * o, -1, -0.12), palm = V(-o, 0, 0) },
			shown = { spot = V(o * (out + 0.95 * kk), 0.10 * kk, -1.05 * kk), elbow = V(o * 0.7, -1, 0), fingers = V(-0.15 * o, 0.95, -0.2), palm = V(-o * 0.5, 0.15, 0.85) },
			crab = { spot = V(o * 0.42 * kk, -1.25 * kk, -front - 0.55 * kk), elbow = V(o, 0.25, 0.15), fingers = V(-o * 0.9, -0.4, -0.1), palm = V(0, -0.35, 0.9) },
			biceps = { spot = V(o * (out + 1.05 * kk), 0.98 * kk, -0.30 * kk), elbow = V(o, -0.32, -0.05), fingers = V(-o * 0.5, 0.85, 0), palm = V(-o * 0.8, -0.5, 0.1) },
			wide = { spot = V(o * (out + 1.75 * kk), -0.55 * kk, -0.45 * kk), elbow = V(o * 0.5, -0.6, 0.6), fingers = V(o * 0.75, -0.6, -0.2), palm = V(0, -0.5, -0.85) },
			flop = { spot = V(o * (out + 1.35 * kk), 1.15 * kk, -0.2 * kk), elbow = V(o, -0.3, 0.3), fingers = V(o * 0.4, 0.9, 0), palm = V(0, 0.2, -1) },
		}
	end
	local function arm(b: any, side: string, weights: { { any } })
		local o = if side == "Right" then 1 else -1
		local poses, chest = arms(b, o), b:chest() :: CFrame
		local now = poses.hang
		local spot, elbow, fingers, palm = now.spot, now.elbow, now.fingers, now.palm
		for _, one in ipairs(weights) do
			local to, share = poses[one[1]], one[2]
			spot, elbow, fingers, palm = spot:Lerp(to.spot, share), elbow:Lerp(to.elbow, share), fingers:Lerp(to.fingers, share), palm:Lerp(to.palm, share)
		end
		local f = chest:VectorToWorldSpace(fingers).Unit
		local p = chest:VectorToWorldSpace(palm)
		p -= f * p:Dot(f)
		b:hand(side, chest * spot, chest:VectorToWorldSpace(elbow), f, if p.Magnitude > 0.05 then p.Unit else chest.RightVector * -o, 1)
	end

	local function pose(b: any, t: number, real: boolean)
		local kk: number = b.tall
		local sip = ease(TIPS, LIPS, t) * (1 - ease(LOWERS, LOWERS + 0.2, t))
		local wipe = during(TOSSES + 0.02, TOSSES + 0.2, TOSSES + 0.34, TOSSES + 0.6, t)
		local first = during(ARM_1 - 0.12, ARM_1 + 0.1, ARM_2 + 0.1, TRUNK, t)
		local second = during(ARM_2 - 0.1, ARM_2 + 0.12, TRUNK - 0.02, TRUNK + 0.15, t)
		local crush = during(TRUNK - 0.1, TRUNK + 0.14, SHOOTS + 0.1, GIANT - 0.02, t)
		local flex = during(GIANT - 0.22, GIANT + 0.08, LEAKS, LEAKS + 0.2, t)
		local shout = during(GIANT - 0.1, GIANT + 0.1, GIANT + 0.95, GIANT + 1.3, t)
		local leak = during(LEAKS, LEAKS + 0.18, LETS_GO - 0.02, LETS_GO + 0.1, t)
		local air = during(LETS_GO, LETS_GO + 0.12, FLAT - 0.14, FLAT + 0.08, t)
		local after = ease(FLAT + 0.05, FLAT + 0.35, t)
		local hit = math.exp(-math.max(t - ARM_1, 0) * 9) * (if t > ARM_1 then 1 else 0)
		local hit2 = math.exp(-math.max(t - ARM_2, 0) * 9) * (if t > ARM_2 then 1 else 0)
		local swing, w = (t - LETS_GO) * 17, air * (1 - 0.5 * ease(LETS_GO, FLAT, t))
		local shiver = 0.012 * math.sin(t * 61) * math.max(shout, crush)
		b:hips(V(0.10 * (hit2 - hit) + shiver + 0.26 * w * math.sin(swing), -0.10 - 0.55 * crush - 0.10 * flex - 0.16 * w * (1 + math.sin(swing * 1.3)), 0.05 * sip) * kk,
			-5 * sip + 17 * crush - 4 * flex + 7 * w * math.cos(swing * 0.8), 9 * w * math.sin(swing * 0.7), 9 * w * math.sin(swing))
		b:spine(V(5 * sip - 13 * crush + 6 * flex + 7 * w * math.sin(swing * 1.2), -7 * first + 7 * second, 7 * w * math.cos(swing)),
			V(-6 * ease(0.1, 0.5, t) * (1 - ease(TIPS, LIPS, t)) + 13 * sip - 9 * first - 9 * second - 6 * crush + 13 * shout - 17 * leak + 9 * w * math.sin(swing * 1.5) - 7 * after,
				-31 * first + 58 * second * ease(ARM_2 - 0.05, ARM_2 + 0.15, t) - 20 * after, 9 * w * math.sin(swing * 1.1)))
		b:stand(b.hipOut * mix(1.25, 1.9, ease(TRUNK - 0.2, TRUNK + 0.1, t) * (1 - ease(FLAT - 0.4, FLAT, t))), 0, 17)

		local holds = real and can ~= nil and thrown == nil and t < TOSSES
		if holds then
			local frame = canNow(t, b:head(), k)
			local x, y, z = frame.RightVector, frame.UpVector, frame.LookVector * -1
			local chest: CFrame = b:chest()
			local c = canSize
			-- (the right under it: under its bottom as it stands, under its belly as it lies; the left flat on its far side)
			local under = sip
			b:hand("Right", frame * (V(0.03, 0, -0.04):Lerp(V(0.54, 0.46, 0.02), under) * c) - (y:Lerp(-x, under)).Unit * 0.12 * k, chest:VectorToWorldSpace(V(0.9, -1, 0.1):Lerp(V(0.12, -1, -0.25), under)),
				(z * 0.6 - x):Lerp(z * 0.35 - y, under).Unit, y:Lerp(-x, under).Unit, 1)
			b:hand("Left", frame * (V(0.02, 0.50, 0.25) * c) + z * 0.10 * k, chest:VectorToWorldSpace(V(-1, -1, 0)), (-x - y * 0.6 * sip + UP * 0.2).Unit, -z, 1)
		else
			-- (hanging loose, and thrown about as the air goes)
			local flap = 0.5 + 0.5 * math.sin(swing * 1.4)
			arm(b, "Right", { { "shown", first }, { "crab", crush }, { "biceps", flex }, { "wide", 0.75 * leak }, { "flop", w * flap + 0.2 * w }, { "shown", after } })
			arm(b, "Left", { { "shown", second }, { "crab", crush }, { "biceps", flex }, { "wide", 0.75 * leak }, { "flop", w * (1 - flap) + 0.2 * w } })
			if real and wipe > 0 then
				local head: CFrame = b:head()
				local chest: CFrame = b:chest()
				local rest = chest * V(b.shoulderOut + 0.42 * k, -1.72 * k, -0.30 * k)
				local lips = head.Position + head.LookVector * 0.80 * k - head.UpVector * 0.26 * k + head.RightVector * mix(-0.35, 0.35, ease(TOSSES + 0.2, TOSSES + 0.36, t)) * k
				b:hand("Right", rest:Lerp(lips, wipe), chest:VectorToWorldSpace(V(1, -0.3, -0.2)), (chest:VectorToWorldSpace(V(0, -1, -0.1))):Lerp(-chest.RightVector, wipe).Unit,
					(chest:VectorToWorldSpace(V(-1, 0, 0))):Lerp(chest:VectorToWorldSpace(V(0, 0.1, -1)), wipe).Unit, 1)
			end
		end
		return shout, first + second + crush, leak, air, after, flex
	end

	local function step(t: number, _: number, _: number)
		local shout, strain, leak, air, after, flex = pose(body, t, true)
		local onNow = t >= ARM_1 and t < FLAT
		if not copied and (swell == nil and t > ARM_1 - 0.25 or (swell and onNow and not swell.on and not swell.ready())) then
			copied = true
			if swell then
				swell.model:Destroy()
			end
			swell = BodySwell.new(figure, nil, folder)
			fit()
		end
		-- (one whose clothes can't be drawn here yet is never put in their place: better no giant than nobody at all)
		if swell and onNow and (swell.on or swell.ready()) then
			local left = 1 - ease(LETS_GO, FLAT, t)
			local flutter = 0.07 * air * math.sin(t * 34) * left
			local grow = 0.3 * blow(TRUNK, t) + 0.7 * blow(SHOOTS + 0.12, t)
			local share = { right = blow(ARM_1, t) * left + flutter, left = blow(ARM_2, t) * left - flutter, trunk = blow(TRUNK, t) * left + flutter, grow = grow * left }
			local same = #last == 4
			for index, name in ipairs({ "right", "left", "trunk", "grow" }) do
				local value = (share :: any)[name]
				if last[index] == nil or math.abs(value - last[index]) > 0.0015 then
					same = false
					last[index] = value
				end
			end
			if not same then
				swell.set(share, size)
			end
			if not swell.on then
				swell.show(true)
			end
			swell.fists(t < LEAKS + 0.05, t < LEAKS + 0.05)
			swell.stand(base)
			swell.body:begin()
			pose(swell.body, t, false)
			swell.body:finish(1)
		elseif swell and swell.on then
			swell.show(false)
		end
		for _, side in ipairs({ "Left", "Right" }) do
			body:shape(side, if (t > TOSSES + 0.7 and t < FLAT) or (side == "Right" and after > 0.4) then "Fist" else nil)
		end
		local shown: any = if swell and swell.on then swell.face else face
		if t < LOWERS then
			SceneFigure.face(shown, "calm", "grit", 0.3 * ease(0, 0.4, t))
		elseif shout > 0.05 then
			SceneFigure.face(shown, "grit", "proud", shout)
		elseif t < LEAKS then
			SceneFigure.face(shown, "calm", "grit", math.max(strain, flex))
		elseif t < FLAT then
			SceneFigure.face(shown, "calm", "scream", 0.75 * math.max(leak, air))
		else
			SceneFigure.face(shown, "calm", "proud", after)
		end

		-- the can and its cap
		local middle = base * V(0, body.shoulder - 0.7 * k, 0)
		if can then
			local at: CFrame
			if t < TOSSES then
				at = canNow(t, body:head(), k)
				if t > TOSSES - 0.2 then
					last = {}
				end
			else
				if thrown == nil then
					thrown = canNow(TOSSES, body:head(), k)
				end
				local u = clamp01((t - TOSSES) / (LANDS - TOSSES))
				local from = thrown :: CFrame
				local spin = from.Rotation:Lerp(lies.Rotation, u) * CFrame.Angles(0, 0, math.rad(360) * u)
				local bounce = if u >= 1 then 0.32 * math.exp(-(t - LANDS) * 8) * math.abs(math.sin((t - LANDS) * 15)) else 0
				at = spin + from.Position:Lerp(lies.Position, u) + UP * (1.3 * k * 4 * u * (1 - u) + bounce)
			end
			can:PivotTo(at)
			if cap then
				local a = t - POPS
				if a > 0 then
					local from = canNow(POPS, CFrame.new(base * V(0, body.shoulder + k, 0)) * base.Rotation, k) * capIn
					local p = from.Position + (base.UpVector * 15 + base.RightVector * 6 + base.LookVector * 4) * a - UP * 22 * a * a
					cap.CFrame = CFrame.new(p) * from.Rotation * CFrame.Angles(a * 21, 0, a * 13)
					Tools.see(cap, if p.Y > base.Y + 0.1 then 1 else 0)
				end
			end
			local lips = at * (MOUTH * canSize)
			local spot = drops.Parent :: BasePart
			spot.CFrame = CFrame.new(lips)
			Tools.steady(drops, if t > LIPS and t < LOWERS + 0.1 then 14 else 0)
		end

		-- the fuel, inside them: a little more light with every gulp
		local full = 0
		for _, at in ipairs(GULPS) do
			full += ease(at, at + 0.35, t) / 3
		end
		local alive = full * (1 - ease(LETS_GO, FLAT, t))
		inside.CFrame = CFrame.new(middle + base.LookVector * 1.5 * k)
		glow.Brightness = alive * (1.1 + 0.5 * math.sin(t * 7)) + 5 * during(ARM_1, ARM_1 + 0.04, ARM_1 + 0.06, ARM_1 + 0.3, t) + 5 * during(ARM_2, ARM_2 + 0.04, ARM_2 + 0.06, ARM_2 + 0.3, t)
			+ 7 * during(TRUNK, TRUNK + 0.04, TRUNK + 0.06, TRUNK + 0.35, t) + 10 * during(GIANT - 0.3, GIANT - 0.1, GIANT, GIANT + 0.6, t)
		sparkAt.CFrame = CFrame.new(middle)
		Tools.steady(sparks, if t > GIANT and t < LEAKS then 24 else 0)
		cracks(base.Position, clamp01((t - GIANT + 0.15) / 0.3), ease(GIANT - 0.15, GIANT - 0.08, t) * (1 - ease(LETS_GO, FLAT, t)))

		if swell and swell.on then
			local b = swell.body
			local spots = { swell.model:FindFirstChild("RightHand"), swell.model:FindFirstChild("LeftHand"), swell.model:FindFirstChild("Head") }
			for index, jet in ipairs(jets) do
				local from = spots[index]
				if from and from:IsA("BasePart") then
					local away = if index == 3 then UP else (from.Position - (b:chest() :: CFrame).Position).Unit
					jet.at.CFrame = CFrame.lookAlong(from.Position + away * from.Size.Y * 0.5, away, if index == 3 then base.LookVector else UP)
				end
			end
		end
		for index, jet in ipairs(jets) do
			Tools.steady(jet.puff, if t > LETS_GO and t < FLAT - 0.1 then 46 elseif index == 1 and t > LEAKS and t < LETS_GO then 22 else 0)
		end

		if own then
			dark(ease(0, 0.4, t), ease(ARM_1, GIANT, t) * (1 - ease(LETS_GO, FLAT, t)))
			SceneCamera.black(ease(9.42, 9.68, t)) -- (the can on the floor goes behind the black)
		end
		lamp(8 * ease(0.05, 0.35, t) + 8 * during(GIANT - 0.1, GIANT, GIANT + 0.2, GIANT + 1, t))

		once("pop", t >= POPS, function()
			sound(root, GearStatsConfig.Sounds.Tick, 1.2, 0.7)
			drops:Emit(26)
		end)
		for index, at in ipairs(GULPS) do
			once("gulp" .. index, t >= at, function()
				sound(root, if OWN_SOUNDS.Gulp ~= "" then OWN_SOUNDS.Gulp else GearStatsConfig.Sounds.Tick, 1.2, 0.92 + 0.05 * index)
			end)
		end
		once("lands", t >= LANDS, function()
			sound(root, GearStatsConfig.Sounds.Drop, 0.8, 1.35)
		end)
		once("heart", t >= LANDS + 0.05, function()
			sound(root, LiftJuiceConfig.Sounds.Heartbeat.id, 1.2, 1.1)
		end)
		for index, at in ipairs({ ARM_1, ARM_2, TRUNK }) do
			once("blow" .. index, t >= at, function()
				sound(root, if OWN_SOUNDS.Swell ~= "" then OWN_SOUNDS.Swell else GearStatsConfig.Sounds.Drop, 1.1, 1.12 - 0.1 * index)
				SceneCamera.shake(0.8 + 0.3 * index, 0.35, base.Position)
				sparks:Emit(24)
			end)
		end
		once("giant", t >= GIANT - 0.18, function()
			sparks:Emit(120)
			dust(base.Position, 70)
			sound(root, MeetSoundConfig.Cues.BarThud4.id, 1.2, 0.8)
			sound(root, GearStatsConfig.Sounds.Big, 1.1, 0.8)
			sound(root, MeetSoundConfig.Cues.CrowdCheer.id, 1.3, 1, "Crowd")
			SceneCamera.shake(3, 1.1, base.Position)
		end)
		once("air", t >= LEAKS, function()
			if OWN_SOUNDS.Air ~= "" then
				sound(root, OWN_SOUNDS.Air, 1.2)
			end
		end)
		once("flat", t >= FLAT, function()
			dust(base.Position, 26)
		end)
	end

	-- (how far back there is room for it in front of the giant: a wall, a pillar or a glass door ends it, and the lens opens wider instead)
	local room = 60
	for _, degrees in ipairs({ 22, 13, 3 }) do
		local a = math.rad(degrees)
		local hit = Workspace:Spherecast(base * V(0, 3 * k, 0), 0.7, base:VectorToWorldSpace(V(math.sin(a), -0.08, -math.cos(a))) * 40, look)
		if hit then
			room = math.min(room, hit.Distance - 0.6)
		end
	end
	room = math.max(room, 7)

	-- One camera: beside the can as they drink, round to the front as they blow up, back and low for the giant, and in again.
	local function view(t: number): (Vector3, Vector3, number)
		local round = ease(LOWERS, ARM_1 + 0.1, t)
		local back = ease(ARM_2 + 0.1, SHOOTS + 0.32, t) * (1 - ease(LETS_GO + 0.35, FLAT + 0.35, t))
		local shoulder = body.shoulder / k
		local high = if swell then size * swell.height / k else shoulder * 1.5
		local turn = math.rad(mix(mix(74, 62, ease(0, LOWERS, t)), mix(20, 4, ease(ARM_1, LEAKS, t)), round))
		local far = mix(mix(7.4 + 5 * (canSize / k - CAN), 9.0, round), math.min(high * 1.34, room / k), back)
		local wide = math.clamp(2 * math.deg(math.atan(high * 0.62 / math.min(high * 1.34, room / k))), 48, 80)
		local aim = V(0.05, mix(shoulder + 0.05 + (canSize / k - CAN) * (1 - round), high * 0.50, back), -0.45 * (1 - round))
		return base * V(math.sin(turn) * far * k, mix(shoulder + 0.35, 0.9, math.max(back, 0.45 * round)) * k, -math.cos(turn) * far * k), base * (aim * k), mix(44, wide, back)
	end
	return { step = step, view = view, clean = function()
		darkOff()
		if swell and swell.on then
			swell.show(false)
		end
		if own then
			SceneCamera.black(0)
		end
		SceneFigure.face(face, "calm", "calm", 0)
	end }
end

return ShowMoves
