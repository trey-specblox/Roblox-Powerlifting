--!strict
--[[
	ShadowKit
	Client / Meet

	What the Shadow Step's scenes share (EclipseWalk, ShadowLeaves): the dark pool with its gold rim, sinking through it, the
	cracks, dust and glints, and the hall's look while a scene goes on. Everything lives in the scene's own folder.
]]

local Lighting = game:GetService("Lighting")

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local Tools = require(WorldFolder:WaitForChild("SceneTools"))

local V = Vector3.new
local UP = Vector3.yAxis
local DARK, GOLD, PALE = Color3.fromRGB(7, 12, 24), Color3.fromRGB(255, 190, 62), Color3.fromRGB(255, 232, 170)

local ShadowKit = {}

ShadowKit.Deep = 8.2 -- (studs down at which nobody shows any more, at size 1)

export type Pool = { dark: Part, rim: Part }
function ShadowKit.pool(folder: Instance, name: string): Pool
	local function disc(called: string, colour: Color3): Part
		local part = Tools.spot(folder, called, V(0.04, 1, 1))
		part.Shape, part.Color, part.Material = Enum.PartType.Cylinder, colour, Enum.Material.Neon
		return part
	end
	return { dark = disc(name, DARK), rim = disc(name .. "Rim", GOLD) }
end

-- The pool lies at `foot`, `radius` wide, its gold rim `rim` studs wide; `share` of it is there.
function ShadowKit.lay(one: Pool, foot: Vector3, radius: number, rim: number, share: number)
	local there = share > 0.01 and radius > 0.05
	one.dark.Transparency, one.rim.Transparency = if there then 1 - share else 1, if there then 1 - share else 1
	if there then
		local flatTurn = CFrame.Angles(0, 0, math.rad(90))
		one.dark.Size, one.rim.Size = V(0.04, radius * 2, radius * 2), V(0.04, (radius + rim) * 2, (radius + rim) * 2)
		one.dark.CFrame, one.rim.CFrame = CFrame.new(foot + UP * 0.05) * flatTurn, CFrame.new(foot + UP * 0.025) * flatTurn
	end
end

-- Straight down by `studs`, whichever way the body lies (on the bench it is on its back).
function ShadowKit.sink(body: any, studs: number)
	if studs > 0 then
		local joint = body.joints.Root
		joint.Transform = CFrame.new(body.root.CFrame:VectorToObjectSpace(-UP * studs)) * joint.Transform
	end
end

-- Takes the lifter out of sight (and the bar, while it goes with them), and puts everything back as it was.
function ShadowKit.hider(figure: Model): { hide: (boolean) -> (), unhide: () -> () }
	local hidden: { [any]: number }? = nil
	local function hide(withBar: boolean)
		if hidden == nil then
			local was: { [any]: number } = {}
			local sources: { Instance } = { figure }
			local rack = figure:FindFirstChild("MeetRack")
			local barbell = if withBar and rack and rack:IsA("ObjectValue") and rack.Value then rack.Value:FindFirstChild("Barbell") else nil
			if barbell then
				table.insert(sources, barbell)
			end
			for _, source in ipairs(sources) do
				for _, item in ipairs(source:GetDescendants()) do
					if item:IsA("BasePart") or item:IsA("Decal") then
						was[item] = (item :: any).LocalTransparencyModifier
					elseif item:IsA("ParticleEmitter") or item:IsA("Beam") or item:IsA("Trail") then
						-- (the aura and the cloak's strips with the body: they went on alone, flames standing where nobody was,
						-- user 2026-12-29 "a lot of flickering")
						was[item] = (item :: any).LocalTransparencyModifier
						if item:IsA("ParticleEmitter") then
							item:Clear()
						end
					end
				end
			end
			hidden = was
		end
		for item in pairs(hidden :: { [any]: number }) do
			item.LocalTransparencyModifier = 1
		end
	end
	return {
		hide = hide,
		unhide = function()
			if hidden then
				for item, was in pairs(hidden) do
					item.LocalTransparencyModifier = was
					if item:IsA("ParticleEmitter") then
						item:Clear()
					end
				end
				hidden = nil
			end
		end,
	}
end

export type Bursts = { splash: (Vector3, number) -> (), dust: (Vector3, number) -> (), motes: (Vector3, number) -> () }
-- Glints thrown up, dust pushed out along the floor, and gold motes rising (their rate, each frame).
function ShadowKit.bursts(folder: Instance, k: number): Bursts
	local splashAt = Tools.spot(folder, "Splash", V(2.4, 0.3, 2.4) * k)
	local splash = Tools.emitter(splashAt, { Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(GOLD, PALE),
		LightEmission = 0.7, LightInfluence = 0, Size = NumberSequence.new(0.36 * k, 0), Lifetime = NumberRange.new(0.4, 0.9), Speed = NumberRange.new(6 * k, 14 * k),
		SpreadAngle = Vector2.new(38, 38), Acceleration = V(0, -26, 0), EmissionDirection = Enum.NormalId.Top, Shape = Enum.ParticleEmitterShape.Box })
	local dustAt = Tools.spot(folder, "Dust", V(1.2, 0.2, 1.2) * k)
	local dust = Tools.emitter(dustAt, { Texture = "rbxasset://textures/particles/smoke_main.dds", Color = ColorSequence.new(Color3.fromRGB(120, 122, 138), Color3.fromRGB(40, 44, 60)),
		LightInfluence = 0.8, Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.7 * k), NumberSequenceKeypoint.new(1, 3.2 * k) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.45), NumberSequenceKeypoint.new(1, 1) }), Lifetime = NumberRange.new(0.7, 1.3),
		Speed = NumberRange.new(6 * k, 11 * k), Drag = 4, SpreadAngle = Vector2.new(180, 4), Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-40, 40),
		EmissionDirection = Enum.NormalId.Front, Acceleration = V(0, 1.2, 0) })
	local motesAt = Tools.spot(folder, "Motes", V(6, 0.2, 6) * k)
	local motes = Tools.emitter(motesAt, { Texture = "rbxasset://textures/particles/sparkles_main.dds", Color = ColorSequence.new(PALE, GOLD), LightEmission = 1, LightInfluence = 0,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.2, 0.17 * k), NumberSequenceKeypoint.new(1, 0) }),
		Lifetime = NumberRange.new(1.0, 1.9), Speed = NumberRange.new(3 * k, 7 * k), SpreadAngle = Vector2.new(8, 8), EmissionDirection = Enum.NormalId.Top,
		Shape = Enum.ParticleEmitterShape.Box })
	return {
		splash = function(at, count)
			splashAt.CFrame = CFrame.new(at + UP * 0.2)
			splash:Emit(count)
		end,
		dust = function(at, count)
			dustAt.CFrame = CFrame.new(at + UP * 0.25)
			dust:Emit(count)
		end,
		motes = function(at, rate)
			motesAt.CFrame = CFrame.new(at + UP * 0.1)
			Tools.steady(motes, if rate > 0.5 then rate else 0)
		end,
	}
end

-- Cracks running out from one point of the floor: `out` 0..1 how far they have run, `glow` 0..1 how bright.
function ShadowKit.cracks(folder: Instance, k: number, seed: number, colour: Color3?): (Vector3, number, number) -> ()
	local rays, joints = 9, 3
	local dice = Random.new(seed)
	local parts: { { part: Part, from: Vector3, to: Vector3, starts: number, ends: number, wide: number } } = {}
	for r = 1, rays do
		local angle = (r + dice:NextNumber(-0.3, 0.3)) / rays * math.pi * 2
		local at, reach = Vector3.zero, dice:NextNumber(3.4, 6.2) * k
		for j = 1, joints do
			local a = angle + dice:NextNumber(-0.42, 0.42)
			local to = at + V(math.cos(a), 0, math.sin(a)) * reach / joints
			local part = Tools.spot(folder, "Crack", V(0.1, 0.05, 1))
			part.Color, part.Material = colour or GOLD, Enum.Material.Neon
			table.insert(parts, { part = part, from = at, to = to, starts = (j - 1) / joints, ends = j / joints, wide = (0.24 - 0.06 * j) * k })
			at = to
		end
	end
	return function(foot: Vector3, out: number, glow: number)
		for _, one in ipairs(parts) do
			local u = Tools.clamp01((out - one.starts) / (one.ends - one.starts))
			one.part.Transparency = if u > 0.02 and glow > 0.02 then 1 - glow else 1
			if u > 0.02 then
				local to = one.from:Lerp(one.to, u)
				one.part.Size = V(one.wide, 0.05, (to - one.from).Magnitude)
				one.part.CFrame = CFrame.lookAt(foot + (one.from + to) / 2 + UP * 0.07, foot + to + UP * 0.07)
			end
		end
	end
end

-- The hall while the player's own lifter acts: colder, darker, and one gold light from the floor. `set(u, gold, at)`.
function ShadowKit.look(folder: Instance, k: number): { set: (number, number, Vector3) -> (), clean: () -> () }
	local tint = Instance.new("ColorCorrectionEffect")
	tint.Name, tint.Enabled = "ShadowLook", false
	tint.Parent = Lighting
	-- (how much of the darkening this room needs: a dim meet hall little, the daylight gym all of it)
	local bright = math.clamp((Lighting.ExposureCompensation + Lighting.Brightness * 0.5 + Lighting.Ambient.G) / 1.6, 0.45, 1)
	local DARK = Color3.fromRGB(128, 134, 172)
	local lamp = Tools.spot(folder, "GoldLamp")
	local light = Instance.new("PointLight")
	light.Color, light.Range, light.Brightness, light.Shadows, light.Enabled = GOLD, 15 * k, 0, false, false
	light.Parent = lamp
	return {
		set = function(u, gold, at)
			tint.Enabled = u > 0.01
			-- (a bright room goes dark too: white walls stay white under a plain tint)
			tint.Brightness, tint.Contrast, tint.Saturation = -0.10 * u, 0.30 * u, -0.38 * u
			tint.TintColor = Color3.new(1, 1, 1):Lerp(DARK, u * bright)
			light.Enabled, light.Brightness = gold > 0.02, gold * 3.2
			lamp.CFrame = CFrame.new(at)
		end,
		clean = function()
			tint:Destroy()
		end,
	}
end

-- The clear side for a camera: of the places offered (from, to), the first that sees `chest` from both.
function ShadowKit.clearSide(chest: Vector3, places: { { Vector3 } }, ignore: { Instance }): number
	local params = RaycastParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, ignore
	local best, score = 1, -1
	for i, place in ipairs(places) do
		local least = 1
		for _, eye in ipairs(place) do
			local way = eye - chest
			local hit = workspace:Raycast(chest, way * 1.1, params)
			least = math.min(least, if hit then hit.Distance / way.Magnitude else 1)
		end
		if least > score + 0.02 then
			best, score = i, least
		end
	end
	return best
end

return ShadowKit
