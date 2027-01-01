--!strict
--[[
	GearGlow
	Client / World

	Legendary gear is alive (user 2026-11-06: "legendaries get VFX on them"): what is molten in it breathes, slowly brighter
	and dimmer, and a few embers rise off it. For every part tagged GearSkin (server Economy/MuscleSkin), on every
	character near the camera.

	PERFORMANCE: ten times a second, only within NEAR studs, one number a part; embers on the belt and the singlet alone, a
	couple a second each, and none further off. The flames, the cloak and Brunhild's aura only for the nearest few, and calm
	while their wearer walks (AuraPace).
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local GearSkinConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("GearSkinConfig"))

local AuraPace = require(script.Parent:WaitForChild("AuraPace"))
local LavaTrail = require(script.Parent:WaitForChild("LavaTrail"))
local ChakraCloak = require(script.Parent:WaitForChild("ChakraCloak"))
local QueenAura = require(script.Parent:WaitForChild("QueenAura"))
local SetSceneFetch = require(script.Parent:WaitForChild("SetSceneFetch"))

local GearGlow = {}

local STEP_SECONDS, NEAR = 0.1, 90
local EMBERS_ON = { MuscleBelt = 2, MuscleSinglet = 3 } :: { [string]: number }

local function emberOn(part: BasePart): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	e.Name = "Embers"
	e.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(255, 190, 90), Color3.fromRGB(255, 60, 10))
	e.LightEmission = 1
	e.Size = NumberSequence.new(0.13, 0)
	e.Lifetime = NumberRange.new(0.9, 1.7)
	e.Speed = NumberRange.new(0.5, 1.4)
	e.SpreadAngle = Vector2.new(35, 35)
	e.Acceleration = Vector3.new(0, 1.2, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = 0
	e.Parent = part
	return e
end

-- Black smoke (Ryo Tachi's set): slow, dark, never lit.
local WISPS = "rbxassetid://126601309395050" -- (art/ui/ryo/ryo_wisps.png, four in one)
local SMOKE_ON = { MuscleBelt = 9, MuscleSinglet = 18, LeftKneeSleeve = 6, RightKneeSleeve = 6, LeftWristWrap = 4, RightWristWrap = 4 } :: { [string]: number }
local function smokeOn(part: BasePart): ParticleEmitter
	-- (small pieces, small wisps)
	local size = math.clamp(part.Size.X / 2.6, 0.45, 1) * 1.3
	local e = Instance.new("ParticleEmitter")
	e.Name = "Smoke"
	e.Texture = WISPS
	e.FlipbookLayout, e.FlipbookMode = Enum.ParticleFlipbookLayout.Grid2x2, Enum.ParticleFlipbookMode.Random
	e.FlipbookFramerate, e.FlipbookStartRandom = NumberRange.new(1), true
	e.Color = ColorSequence.new(Color3.fromRGB(3, 3, 7), Color3.fromRGB(20, 16, 44))
	e.LightEmission, e.LightInfluence = 0, 0
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5 * size), NumberSequenceKeypoint.new(0.35, 1.5 * size), NumberSequenceKeypoint.new(1, 0.9 * size) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.02), NumberSequenceKeypoint.new(0.6, 0.25), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(1.0, 1.7)
	e.Speed = NumberRange.new(0.6, 1.5)
	e.SpreadAngle = Vector2.new(8, 8)
	e.Rotation, e.RotSpeed = NumberRange.new(-14, 14), NumberRange.new(-16, 16)
	-- (NOT fastened to the body: every flame stays where it was lit and goes up from there. Fastened, a jump or a swinging arm
	-- dragged the whole aura about with it. User 2026-12-28: "it moves based on ur body movement and not just a aura that stays place")
	e.LockedToPart = false
	e.VelocityInheritance = 0
	e.Acceleration = Vector3.new(0, 1.6, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = 0
	e.Parent = part
	return e
end

-- FLAMES (a set's aura): all round the outline of every piece, behind it, so the light stands off the body and never fogs what
-- is on it.
-- (Let out by hand, not with a Rate: Roblox lets no Rate through at low graphics settings, and there was no aura at all on
--  this screen, nor would there be on a phone, Studio 2026-12-24. Colour, not light, or it vanishes in a bright room.)
local FLAME = "rbxassetid://129918537976953" -- (art/ui/senpu/senpu_flame.png, four in one)
type Aura = { rate: number, from: number, to: number, back: number } -- flames a second, their size as they start and at their biggest, how far behind
local GALE_ON = {
	MuscleSinglet = { rate = 32, from = 1.5, to = 3.2, back = 1.2 }, MuscleBelt = { rate = 6, from = 0.9, to = 1.8, back = 1.0 },
	LeftKneeSleeve = { rate = 7, from = 0.7, to = 1.5, back = 0.6 }, RightKneeSleeve = { rate = 7, from = 0.7, to = 1.5, back = 0.6 },
	LeftWristWrap = { rate = 6, from = 0.55, to = 1.2, back = 0.5 }, RightWristWrap = { rate = 6, from = 0.55, to = 1.2, back = 0.5 },
} :: { [string]: Aura }
-- THE WHOLE OUTLINE (user 2026-12-25: "if a character has aura, lets make it more visible"): off the bare parts of the body too,
-- from the feet to over the head, for whoever wears a set's singlet.
local OUTLINE = {
	Head = { rate = 7, from = 1.0, to = 2.2, back = 1.1 },
	LeftUpperArm = { rate = 7, from = 0.8, to = 1.9, back = 0.9 }, RightUpperArm = { rate = 7, from = 0.8, to = 1.9, back = 0.9 },
	LeftLowerLeg = { rate = 6, from = 0.8, to = 1.6, back = 0.7 }, RightLowerLeg = { rate = 6, from = 0.8, to = 1.6, back = 0.7 },
} :: { [string]: Aura }
-- THE CHAKRA CLOAK (Haruki Senpu's set, user 2026-12-31: "i dont think naruto needs this much aura around him, thats sun wukongs
-- aura. he has his chakra cloak"): a thin ragged shell of flame that hugs the whole body, a hand wide, lighter by the skin and red
-- at its points (References/Haruki Senpu (Naruto) Study.md, "The close shroud"). Never a fire over the head. It is let out of the
-- body's own parts, so it fits whoever wears it.
local SHROUD = {
	Head = { rate = 16, wide = 0.70, back = 0.80 }, UpperTorso = { rate = 36, wide = 0.80, back = 0.80 }, LowerTorso = { rate = 20, wide = 0.67, back = 0.70 },
	LeftUpperArm = { rate = 28, wide = 0.67, back = 0.55 }, RightUpperArm = { rate = 28, wide = 0.67, back = 0.55 },
	LeftLowerArm = { rate = 26, wide = 0.58, back = 0.55 }, RightLowerArm = { rate = 26, wide = 0.58, back = 0.55 },
	LeftHand = { rate = 12, wide = 0.47, back = 0.50 }, RightHand = { rate = 12, wide = 0.47, back = 0.50 },
	LeftUpperLeg = { rate = 28, wide = 0.70, back = 0.55 }, RightUpperLeg = { rate = 28, wide = 0.70, back = 0.55 },
	LeftLowerLeg = { rate = 28, wide = 0.62, back = 0.55 }, RightLowerLeg = { rate = 28, wide = 0.62, back = 0.55 },
	LeftFoot = { rate = 14, wide = 0.54, back = 0.50 }, RightFoot = { rate = 14, wide = 0.54, back = 0.50 },
} :: { [string]: { rate: number, wide: number, back: number } }
-- THE SKYFIRE (Sun Wukong's set): the same way, but tall straight blades of white-gold that go up fast and end crimson, and
-- jade sparks snapping over the body now and then.
local BLADE, SPARK = "rbxassetid://105078005637084", "rbxassetid://117973839154526" -- (art/ui/wukong/skyfire_flame.png, skyfire_bolt.png, four in one each)
local SPARKS_ON = { MuscleSinglet = 4.5, LeftKneeSleeve = 0.9, RightKneeSleeve = 0.9, LeftWristWrap = 0.7, RightWristWrap = 0.7 } :: { [string]: number }
local function galeOn(part: BasePart, how: Aura): ParticleEmitter
	local e = smokeOn(part)
	e.Name = "Gale"
	e.Texture = FLAME
	e.EmissionDirection = Enum.NormalId.Top
	e.Rotation, e.RotSpeed = NumberRange.new(-8, 8), NumberRange.new(-10, 10)
	e.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 140, 20)), ColorSequenceKeypoint.new(0.4, Color3.fromRGB(255, 84, 0)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(222, 36, 0)) })
	e.LightEmission, e.Brightness = 0.3, 1.8
	e.ZOffset = -how.back
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, how.from), NumberSequenceKeypoint.new(0.35, how.to), NumberSequenceKeypoint.new(1, how.from * 0.35) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.15, 0.04), NumberSequenceKeypoint.new(0.6, 0.22), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.6, 1.05)
	e.Speed = NumberRange.new(1.8, 3.6)
	return e
end
local function shroudOn(part: BasePart, wide: number, back: number): ParticleEmitter
	local e = galeOn(part, { rate = 0, from = wide, to = wide * 1.5, back = back })
	e.Name = "Shroud"
	e.Shape, e.ShapeStyle = Enum.ParticleEmitterShape.Box, Enum.ParticleEmitterShapeStyle.Surface
	e.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 150, 30)), ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 86, 0)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(212, 28, 0)) })
	e.LightEmission, e.Brightness = 0.15, 1.6
	e.Lifetime = NumberRange.new(0.32, 0.55)
	e.Speed = NumberRange.new(0.3, 0.8)
	e.Rotation, e.RotSpeed = NumberRange.new(-22, 22), NumberRange.new(-20, 20)
	return e
end
local function surgeOn(part: BasePart, how: Aura): ParticleEmitter
	local e = galeOn(part, how)
	e.Name = "Surge"
	e.Texture = BLADE
	e.Rotation, e.RotSpeed = NumberRange.new(-5, 5), NumberRange.new(0)
	e.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 206, 70)), ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 154, 0)),
		ColorSequenceKeypoint.new(0.65, Color3.fromRGB(232, 30, 10)), ColorSequenceKeypoint.new(1, Color3.fromRGB(160, 0, 20)) })
	-- (light on light went lemon yellow and thin in the bright gym: nearly all colour, hardly any light)
	e.LightEmission, e.Brightness = 0.1, 1.25
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.12, 0), NumberSequenceKeypoint.new(0.6, 0.12), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, how.from), NumberSequenceKeypoint.new(0.3, how.to * 1.35), NumberSequenceKeypoint.new(1, how.to * 0.95) })
	e.Lifetime = NumberRange.new(0.38, 0.66)
	e.Speed = NumberRange.new(2.6, 4.6)
	e.Acceleration = Vector3.new(0, 4, 0)
	return e
end
local function sparksOn(part: BasePart): ParticleEmitter
	local e = Instance.new("ParticleEmitter")
	local size = math.clamp(part.Size.X * 0.62, 0.7, 1.9)
	e.Name = "Sparks"
	e.Texture = SPARK
	e.FlipbookLayout, e.FlipbookMode = Enum.ParticleFlipbookLayout.Grid2x2, Enum.ParticleFlipbookMode.Random
	e.FlipbookFramerate, e.FlipbookStartRandom = NumberRange.new(16), true
	e.Color = ColorSequence.new(Color3.new(1, 1, 1))
	e.LightEmission, e.LightInfluence, e.Brightness = 0, 0, 1.5
	e.Size = NumberSequence.new(size, size * 1.1)
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.6, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(0.16, 0.30)
	e.Speed = NumberRange.new(0)
	e.Rotation = NumberRange.new(-80, 80)
	e.LockedToPart = true
	e.ZOffset = 0.9
	e.Rate = 0
	e.Parent = part
	return e
end
-- (a scene can put the fire out for a moment: attribute AuraOutUntil on the figure, this player's own clock)
local function isOut(part: Instance): boolean
	local figure = part:FindFirstAncestorOfClass("Model")
	while figure and figure:GetAttribute("AuraOutUntil") == nil and figure.Parent and figure.Parent:IsA("Model") and figure.Parent ~= Workspace do
		figure = figure.Parent
	end
	local out = figure and figure:GetAttribute("AuraOutUntil")
	return typeof(out) == "number" and os.clock() < out
end
-- THE BREATHING: every change of a look's glow makes Roblox build that look again. Ten lifters breathing ten times a second cost
-- 4 ms of every frame (Studio 2026-12-24), so only those right by the camera breathe, two pieces at a time; the others hold
-- the middle of it. A skin with flames on it (`gale`) never does: the flames are its life.
local BREATHES_STUDS, BREATH_STEPS, BREATHS_A_STEP = 14, 5, 2
local owed: { [ParticleEmitter]: number } = setmetatable({}, { __mode = "k" }) :: any
local function let(e: ParticleEmitter, rate: number)
	local due = (owed[e] or 0) + rate * STEP_SECONDS
	local whole = math.floor(due)
	owed[e] = due - whole
	if whole > 0 then
		e:Emit(whole)
	end
end

-- (whose body a piece is on: looked up once a piece)
local owners: { [Instance]: Model } = setmetatable({}, { __mode = "k" }) :: any
local function ownerOf(part: Instance): Model?
	local known = owners[part]
	if known and part:IsDescendantOf(known) then
		return known
	end
	local figure = part:FindFirstAncestorOfClass("Model")
	while figure and figure:FindFirstChild("UpperTorso") == nil do
		figure = figure:FindFirstAncestorOfClass("Model")
	end
	owners[part] = figure :: any
	return figure
end
-- A flame of an aura: as many as its wearer gets now.
local function flame(e: ParticleEmitter, rate: number, figure: Model, close: boolean?)
	local share = AuraPace.tune(e, figure, close)
	if share > 0 then
		let(e, rate * share)
	end
end

-- THE SLIM AURA (WornPropConfig `aura`): the same flames close round the whole body, up and off it. Made on this player's
-- screen for every wearer near the camera, gone with what they wear.
-- (user 2026-12-25, of this very one: "if a character has aura, lets make it more visible": taller, denser, head to feet, and
-- gold going crimson, so it is not the Gold Gale's orange)
local AURA_ON = { UpperTorso = 22, LowerTorso = 9, Head = 9, LeftUpperArm = 9, RightUpperArm = 9, LeftLowerArm = 6, RightLowerArm = 6,
	LeftUpperLeg = 8, RightUpperLeg = 8, LeftLowerLeg = 7, RightLowerLeg = 7 } :: { [string]: number }
local function auraOn(part: BasePart): ParticleEmitter
	local wide = math.clamp(part.Size.X, 0.7, 2.4)
	local e = galeOn(part, { rate = 0, from = 0.75 * wide, to = 1.55 * wide, back = 1.1 })
	e.Name = "BodyAura"
	e.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 200, 40)), ColorSequenceKeypoint.new(0.35, Color3.fromRGB(255, 150, 0)),
		ColorSequenceKeypoint.new(0.7, Color3.fromRGB(236, 44, 8)), ColorSequenceKeypoint.new(1, Color3.fromRGB(170, 0, 16)) })
	e.LightEmission, e.Brightness = 0.15, 1.6
	e.Speed = NumberRange.new(2.4, 4.4)
	return e
end
local auras: { [Instance]: { ParticleEmitter } } = {}
local function stepAuras(eye: Vector3)
	for _, worn in ipairs(CollectionService:GetTagged("WornAura")) do
		local figure = worn:FindFirstAncestorOfClass("Model")
		if auras[worn] == nil and figure and figure:FindFirstChild("UpperTorso") and worn:IsDescendantOf(Workspace) then
			local list = {}
			for name in pairs(AURA_ON) do
				local part = figure:FindFirstChild(name)
				if part and part:IsA("BasePart") then
					table.insert(list, auraOn(part))
				end
			end
			auras[worn] = list
		end
	end
	for worn, list in pairs(auras) do
		local there = worn:IsDescendantOf(Workspace) and worn:IsA("BasePart")
		local on = there and (worn :: BasePart).Transparency < 1 and (worn :: BasePart).LocalTransparencyModifier < 1
			and ((worn :: BasePart).Position - eye).Magnitude < NEAR
		local figure = if on then ownerOf(worn) else nil
		local out = figure ~= nil and isOut(worn)
		for _, e in ipairs(list) do
			if there and e.Parent then
				if figure and not out then
					flame(e, AURA_ON[e.Parent.Name] or 0, figure)
				end
			else
				e:Destroy()
			end
		end
		if not there then
			auras[worn] = nil
		end
	end
end

-- The rest of a set wearer's outline, and the Gold Gale's cloak. `list`: every piece of gear seen this time, by whose it is.
type Worn = { singlet: BasePart?, skin: any, pieces: { BasePart } }
local outlines: { [BasePart]: { { e: ParticleEmitter, rate: number } } } = {}
local function stepOutlines(worn: { [Model]: Worn }, eye: Vector3)
	for figure, one in pairs(worn) do
		local singlet = one.singlet
		local seen = singlet ~= nil and singlet.Transparency < 1 and singlet.LocalTransparencyModifier < 1
		-- (the light on the gear stays, also while a scene has put the flames out)
		if seen and one.skin.gale then
			ChakraCloak.keep(figure, one.pieces)
		end
		if singlet and seen and not isOut(singlet) then
			local list = outlines[singlet]
			-- (a part of the body built anew took its flames with it)
			for _, lit in ipairs(list or {}) do
				if not lit.e:IsDescendantOf(figure) then
					for _, old in ipairs(list :: any) do
						old.e:Destroy()
					end
					list = nil :: any
					break
				end
			end
			if list == nil then
				list = {}
				for name, how in pairs(if one.skin.gale then SHROUD else {}) do
					local part = figure:FindFirstChild(name)
					if part and part:IsA("BasePart") then
						table.insert(list, { e = shroudOn(part, how.wide, how.back), rate = how.rate })
					end
				end
				for name, how in pairs(if one.skin.gale then {} else OUTLINE) do
					local part = figure:FindFirstChild(name)
					if part and part:IsA("BasePart") then
						local e = if one.skin.surge then surgeOn(part, how) else smokeOn(part)
						e.Name = "OutlineAura"
						table.insert(list, { e = e, rate = if one.skin.smoke then how.rate * 0.8 else how.rate })
					end
				end
				outlines[singlet] = list
			end
			for _, lit in ipairs(list) do
				flame(lit.e, lit.rate, figure, one.skin.gale)
			end
		end
	end
	for singlet, list in pairs(outlines) do
		if not singlet:IsDescendantOf(Workspace) then
			for _, lit in ipairs(list) do
				lit.e:Destroy()
			end
			outlines[singlet] = nil
		end
	end
end

function GearGlow.start()
	task.spawn(function()
		while true do
			task.wait(STEP_SECONDS)
			local camera = Workspace.CurrentCamera
			if camera then
				local eye = camera.CFrame.Position
				local now = os.clock()
				local breaths = 0
				stepAuras(eye)
				local worn: { [Model]: Worn } = {}
				for _, part in ipairs(CollectionService:GetTagged(GearSkinConfig.Tag)) do
					if part:IsA("BasePart") and part:IsDescendantOf(Workspace) then
						local skin = GearSkinConfig.find(part:GetAttribute(GearSkinConfig.SkinAttribute))
						local near = (part.Position - eye).Magnitude < NEAR
						local look = if skin and near then part:FindFirstChildOfClass("SurfaceAppearance") else nil
						if skin and look then
							local up = 0.5
							if not skin.gale and not skin.surge and (part.Position - eye).Magnitude < BREATHES_STUDS then
								up = math.round((0.5 + 0.5 * math.sin(now * 2 * math.pi / skin.breathSeconds)) * BREATH_STEPS) / BREATH_STEPS
							end
							local strength = skin.strength + (skin.breath - skin.strength) * up
							if breaths < BREATHS_A_STEP and math.abs(look.EmissiveStrength - strength) > 0.004 then
								look.EmissiveStrength = strength
								breaths += 1
							end
						end
						local figure = if skin and near then ownerOf(part) else nil
						if skin and skin.look == "Lava" and figure and part.Transparency < 1 and part.LocalTransparencyModifier < 1 and not isOut(part) then
							LavaTrail.saw(figure, part.Name)
						end
						if skin and near and part.Name == "MuscleSinglet" then
							if figure then
								SetSceneFetch.near(part:GetAttribute(GearSkinConfig.SkinAttribute), figure)
							end
						end
						if skin and near and (skin.gale or skin.surge or skin.smoke) then
							if figure then
								local one = worn[figure] or { singlet = nil, skin = skin, pieces = {} }
								worn[figure] = one
								if part.Name == "MuscleSinglet" then
									one.singlet, one.skin = part, skin
								end
								if part.Name ~= "MuscleBelt" then
									table.insert(one.pieces, part)
								end
							end
						end
						if skin and skin.regal and near and part.Name == "MuscleSinglet" and part.Transparency < 1 and part.LocalTransparencyModifier < 1 and not isOut(part) then
							local share = if figure then AuraPace.share(figure) else 0
							if figure and share > 0 then
								local how = AuraPace.how(figure)
								QueenAura.keep(figure, part, if how == "still" then share else share * 0.45, STEP_SECONDS, how ~= "still")
							end
						end
						local smokeRate = SMOKE_ON[part.Name]
						if smokeRate then
							local smoke = part:FindFirstChild("Smoke")
							if smoke == nil and skin and skin.smoke and near then
								smoke = smokeOn(part)
							end
							if smoke and smoke:IsA("ParticleEmitter") then
								if near and part.Transparency < 1 and part.LocalTransparencyModifier < 1 and not isOut(part) then
									if figure then
										flame(smoke, smokeRate, figure)
									end
								end
							end
						end
						local gale = GALE_ON[part.Name]
						if gale and skin and skin.surge and figure and near and part.Transparency < 1 and part.LocalTransparencyModifier < 1 and not isOut(part) then
							if part.Name ~= "MuscleBelt" then
								flame((part:FindFirstChild("Surge") or surgeOn(part, gale)) :: ParticleEmitter, gale.rate, figure)
							end
							local sparks = SPARKS_ON[part.Name]
							if sparks and AuraPace.share(figure) >= 0.8 then
								let((part:FindFirstChild("Sparks") or sparksOn(part)) :: ParticleEmitter, sparks)
							end
						end
						local rate = EMBERS_ON[part.Name]
						if rate then
							local embers = part:FindFirstChild("Embers")
							if embers == nil and skin and skin.embers and near then
								embers = emberOn(part)
							end
							if embers and embers:IsA("ParticleEmitter") then
								if near and part.Transparency < 1 and part.LocalTransparencyModifier < 1 and not isOut(part) then
									let(embers, rate)
								end
							end
						end
					end
				end
				stepOutlines(worn, eye)
				LavaTrail.step(eye)
				QueenAura.tidy()
			end
		end
	end)
end

return GearGlow
