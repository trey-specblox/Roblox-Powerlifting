--!strict
--[[
	EclipseKit
	Client / Meet

	What the Last Eclipse set's moves are made of (References/Ryo Tachi (Ichigo) Study.md, second study): standing columns of
	black ink, a blade of the same black, flakes, and the set's own wisps. Everything is drawn on this screen only.
]]

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local DrumKit = require(script.Parent:WaitForChild("DrumKit"))

local V = Vector3.new
local rgb = Color3.fromRGB

local EclipseKit = {}

EclipseKit.WISPS = "rbxassetid://126601309395050" -- (art/ui/ryo/ryo_wisps.png, four in one)
EclipseKit.INK = rgb(3, 3, 5)

export type Ink = { model: Model?, pieces: { any }, shown: number }

-- One of the set's ink models (WornPropConfig, art/scripts/build_eclipse_props_01.py), out of sight at first.
function EclipseKit.ink(context: any, name: string): Ink
	local model: Model? = context.prop(name, 1)
	if model then
		Tools.see(model, 0)
	end
	return { model = model, pieces = if model then DrumKit.pieces(model) else {}, shown = 0 }
end

-- Where it stands, how big along each of its own ways, and how much of it is there (0..1).
function EclipseKit.set(ink: Ink, foot: CFrame, scale: Vector3, share: number)
	if ink.model == nil then
		return
	end
	if share > 0 then
		DrumKit.scaled(ink.pieces, foot, scale)
	end
	if share ~= ink.shown then
		ink.shown = share
		Tools.see(ink.model, share)
	end
end

--[[
	A standing column at second `t`: it winds slowly (so its strands seem to climb), leans about and breathes. `up` 0..1 how far
	it has risen; `wide` and `tall` its size (1 = 1.3 studs round, 12 high).
]]
function EclipseKit.column(ink: Ink, at: CFrame, t: number, seed: number, wide: number, tall: number, up: number)
	local lean = 0.075
	local foot = at * CFrame.Angles(lean * math.sin(t * 1.1 + seed), 0, lean * math.cos(t * 0.9 + seed * 1.7)) * CFrame.Angles(0, seed - t * 0.85, 0)
	local breathe = 1 + 0.07 * math.sin(t * 2.3 + seed * 2)
	EclipseKit.set(ink, foot, V(wide * breathe * (0.6 + 0.4 * up), math.max(tall * up * (1 + 0.05 * math.sin(t * 1.7 + seed)), 0.02), wide * breathe * (0.6 + 0.4 * up)),
		if up > 0.06 then 1 else 0)
end

-- Slow black wisps from `parent`.
function EclipseKit.wisps(parent: Instance, k: number): ParticleEmitter
	return Tools.emitter(parent, { Texture = EclipseKit.WISPS, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2, FlipbookMode = Enum.ParticleFlipbookMode.Random,
		FlipbookFramerate = NumberRange.new(1), FlipbookStartRandom = true, Color = ColorSequence.new(rgb(3, 3, 7), rgb(26, 20, 60)), LightEmission = 0, LightInfluence = 0,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.6 * k), NumberSequenceKeypoint.new(0.4, 2.2 * k), NumberSequenceKeypoint.new(1, 1.4 * k) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.2, 0.15), NumberSequenceKeypoint.new(0.6, 0.45), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.9, 1.5), Speed = NumberRange.new(1.4 * k, 3.2 * k), SpreadAngle = Vector2.new(14, 14), Rotation = NumberRange.new(-20, 20),
		RotSpeed = NumberRange.new(-25, 25), Shape = Enum.ParticleEmitterShape.Box, ShapeInOut = Enum.ParticleEmitterShapeInOut.InAndOut, EmissionDirection = Enum.NormalId.Top })
end

-- Flakes of it, coming off and falling up and away.
function EclipseKit.flakes(parent: Instance, k: number): ParticleEmitter
	return Tools.emitter(parent, { Texture = EclipseKit.WISPS, FlipbookLayout = Enum.ParticleFlipbookLayout.Grid2x2, FlipbookMode = Enum.ParticleFlipbookMode.Random,
		FlipbookFramerate = NumberRange.new(1), FlipbookStartRandom = true, Color = ColorSequence.new(rgb(6, 6, 10), rgb(58, 46, 130)), LightEmission = 0, LightInfluence = 0,
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.42 * k), NumberSequenceKeypoint.new(1, 0.06) }), Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0), NumberSequenceKeypoint.new(0.7, 0.1), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.8, 1.7), Speed = NumberRange.new(0.8 * k, 3 * k), SpreadAngle = Vector2.new(70, 70), Acceleration = V(1.2, 1.6, 0), Drag = 1.2,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-200, 200), Shape = Enum.ParticleEmitterShape.Box, EmissionDirection = Enum.NormalId.Top })
end

--[[
	What stands inside the dark (a meet's wall, its signs, a referee, the coach: they stuck out of the black in a real State meet)
	fades from this screen. Call the returned function with 0 (all there) to 1 (gone); 0 puts everything back as it was.
	Floors stay. What is out of sight already (the rack) is left alone.
]]
function EclipseKit.empties(keep: { Instance }, middle: Vector3, radius: number, floorY: number): (number) -> ()
	local params = OverlapParams.new()
	params.FilterType, params.FilterDescendantsInstances = Enum.RaycastFilterType.Exclude, keep
	local was: { [any]: number } = {}
	local screens: { any } = {}
	local found: { [BasePart]: boolean } = {}
	for _, part in ipairs(workspace:GetPartBoundsInRadius(middle, radius, params)) do
		found[part] = true
	end
	-- (people: their body parts are not found by the search above, so they are added whole, by their figure)
	for _, item in ipairs(workspace:QueryDescendants("Humanoid")) do
		local figure = item:IsA("Humanoid") and item.Parent
		if figure and figure:IsA("Model") and not table.find(keep, figure) and (figure:GetPivot().Position - middle).Magnitude < radius then
			for _, part in ipairs(figure:GetDescendants()) do
				if part:IsA("BasePart") then
					found[part] = true
				end
			end
		end
	end
	-- (furniture that no search sees, CanQuery off: the referees' chairs stood red in the dark, State meet 2026-12-25)
	for _, part in ipairs(workspace:QueryDescendants("BasePart[CanQuery = false]")) do
		if part:IsA("BasePart") and (part.Position - middle).Magnitude < radius then
			local kept = false
			for _, item in ipairs(keep) do
				kept = kept or part == item or part:IsDescendantOf(item)
			end
			if not kept then
				found[part] = true
			end
		end
	end
	for part in pairs(found) do
		local top = part.Position.Y + (math.abs(part.CFrame.RightVector.Y) * part.Size.X + math.abs(part.CFrame.UpVector.Y) * part.Size.Y + math.abs(part.CFrame.LookVector.Y) * part.Size.Z) / 2
		if top > floorY + 0.4 and part.Transparency < 1 and part.LocalTransparencyModifier < 1 then
			was[part] = part.LocalTransparencyModifier
			for _, on in ipairs(part:GetChildren()) do
				if on:IsA("Decal") then
					was[on] = (on :: any).LocalTransparencyModifier
				elseif on:IsA("SurfaceGui") and on.Enabled then
					table.insert(screens, on)
				end
			end
		end
	end
	local shown = 0
	return function(share: number)
		share = math.floor(share * 6 + 0.5) / 6 -- (in six steps: a hundred parts are not touched every frame)
		if share == shown then
			return
		end
		shown = share
		for item, before in pairs(was) do
			item.LocalTransparencyModifier = math.max(before, share)
		end
		for _, screen in ipairs(screens) do
			screen.Enabled = share < 0.5
		end
	end
end

return EclipseKit
