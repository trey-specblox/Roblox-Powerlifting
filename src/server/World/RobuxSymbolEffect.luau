--!strict
--[[
	RobuxSymbolEffect
	Server / World

	The show on the big golden Robux symbol that floats over the Champions Walk's "MOST ROBUX SPENT" board (user
	2026-12-08: "have the barbell be replaced with a big robux symbol that has robux vfx like the ... bazooka item that
	shoots robux"). ChampionsWalk places the model (RobuxSymbol_01, made in Blender) and the client turns and bobs it
	(PodiumFloatSpin); this module only adds what flies out of it:

	  (THE ITEM THE USER MEANT, 2026-12-08: "It's the Davy Bazooka - Bazooka", Roblox's own back accessory, which
	  "periodically fires golden, flashing Robux particles". Only that idea is used: nothing of the item is copied.)
	  - SHOTS: every `burstEvery` seconds a volley of `burstCount` little Robux fired up and out of the symbol's
	    middle, spinning, arcing over and fading as they fall back to the symbol's height (so none drifts down in
	    front of the board's text), with a gold flash at the moment of the shot;
	  - a thin steady stream of the same Robux between the volleys (`stream` a second), so it never looks dead;
	  - gold sparkles round the rim and a warm glow.

	Looks only: nothing here reads or changes player data.

	PERFORMANCE: one symbol in the whole map. Three emitters and one light with no shadows; about 25 Robux, 15
	sparkles and (for half a second after a shot) 20 flash sparks in the air at most. One server thread wakes every
	`burstEvery` seconds to fire the volley.
]]

local RobuxSymbolEffect = {}

export type Settings = {
	texture: string, -- the little Robux picture
	burstEvery: number,
	burstCount: number,
	stream: number,
}

local SPARKLES = "rbxasset://textures/particles/sparkles_main.dds"
local GOLD = Color3.fromRGB(255, 196, 40) -- (Studio 2026-12-08: a paler gold washed out against the sky)
local GOLD_DEEP = Color3.fromRGB(255, 176, 40)
local GOLD_BRIGHT = Color3.fromRGB(255, 244, 170)

--[[
	Dresses `symbol` (a copy of the RobuxSymbol prop, already at its place). Its pieces are anchored and cast no
	shadow. Does nothing but that when the model has no RobuxSymbol_Core piece.
]]
function RobuxSymbolEffect.dress(symbol: Model, settings: Settings)
	local core: BasePart? = nil
	local ring: BasePart? = nil
	for _, part in ipairs(symbol:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CastShadow = false
			part.Massless = true
			if part.Name == "RobuxSymbol_Core" then
				core = part
			elseif part.Name == "RobuxSymbol_Ring" then
				ring = part
			end
		end
	end
	if core == nil then
		return
	end

	-- The Robux themselves: up and out of the middle, pulled back down, gone by the time they are level again.
	local shots = Instance.new("ParticleEmitter")
	shots.Name = "RobuxShots"
	shots.Texture = settings.texture
	-- (FLASHING, like the item the user named, the Davy Bazooka back accessory, which "periodically fires golden,
	-- flashing Robux": each Robux blinks between deep gold and a pale bright gold as it flies)
	-- (our own picture is gold already, so it blinks between its own colours and a dimmer shade; a white stand-in
	-- picture, one of Roblox's built-in marks, is tinted gold and blinks to a pale gold instead)
	local ownPicture = string.find(settings.texture, "^rbxassetid://") ~= nil
	local lit = if ownPicture then Color3.new(1, 1, 1) else GOLD_BRIGHT
	local dim = if ownPicture then Color3.fromRGB(196, 168, 110) else GOLD
	local blink = {}
	for step = 0, 8 do
		table.insert(blink, ColorSequenceKeypoint.new(step / 8, if step % 2 == 0 then lit else dim))
	end
	shots.Color = ColorSequence.new(blink)
	shots.LightEmission = 0 -- (solid, not see-through: with any glow they vanished against a bright sky)
	shots.LightInfluence = 0
	shots.Brightness = 1.6
	shots.Size = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.12, 1.6), NumberSequenceKeypoint.new(0.8, 1.5),
		NumberSequenceKeypoint.new(1, 0.4),
	})
	shots.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.75, 0), NumberSequenceKeypoint.new(1, 1),
	})
	shots.Lifetime = NumberRange.new(1.2, 1.5)
	shots.Rate = settings.stream
	shots.Speed = NumberRange.new(14, 20)
	shots.EmissionDirection = Enum.NormalId.Top
	shots.SpreadAngle = Vector2.new(50, 50)
	shots.Acceleration = Vector3.new(0, -24, 0)
	shots.Drag = 0.3
	shots.Rotation = NumberRange.new(-40, 40)
	shots.RotSpeed = NumberRange.new(-260, 260)
	shots.Parent = core

	-- The flash of each shot.
	local flash = Instance.new("ParticleEmitter")
	flash.Name = "ShotFlash"
	flash.Texture = SPARKLES
	flash.Color = ColorSequence.new(Color3.fromRGB(255, 250, 210), GOLD_DEEP)
	flash.LightEmission = 1
	flash.LightInfluence = 0
	flash.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2.4), NumberSequenceKeypoint.new(1, 0) })
	flash.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(1, 1) })
	flash.Lifetime = NumberRange.new(0.35, 0.6)
	flash.Rate = 0
	flash.Speed = NumberRange.new(5, 11)
	flash.SpreadAngle = Vector2.new(180, 180)
	flash.Rotation = NumberRange.new(0, 360)
	flash.RotSpeed = NumberRange.new(-180, 180)
	flash.Parent = core

	-- Gold sparkles round the rim, always.
	local sparkles = Instance.new("ParticleEmitter")
	sparkles.Name = "Sparkles"
	sparkles.Texture = SPARKLES
	sparkles.Color = ColorSequence.new(Color3.fromRGB(255, 240, 170), GOLD_DEEP)
	sparkles.LightEmission = 1
	sparkles.LightInfluence = 0
	sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 0) })
	sparkles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	sparkles.Lifetime = NumberRange.new(0.8, 1.4)
	sparkles.Rate = 12
	sparkles.Speed = NumberRange.new(0.3, 1.0)
	sparkles.SpreadAngle = Vector2.new(180, 180)
	sparkles.Rotation = NumberRange.new(0, 360)
	sparkles.RotSpeed = NumberRange.new(-90, 90)
	sparkles.Shape = Enum.ParticleEmitterShape.Box
	sparkles.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	sparkles.Parent = ring or core

	local glow = Instance.new("PointLight")
	glow.Name = "Glow"
	glow.Color = Color3.fromRGB(255, 214, 120)
	glow.Brightness = 1.4
	glow.Range = 14
	glow.Shadows = false
	glow.Parent = core

	-- The volleys, for as long as the symbol is in the world. (ChampionsWalk puts it there right after this call.)
	task.spawn(function()
		task.wait(settings.burstEvery)
		while symbol:IsDescendantOf(game) do
			flash:Emit(20)
			shots:Emit(settings.burstCount)
			task.wait(settings.burstEvery)
		end
	end)
end

return RobuxSymbolEffect
