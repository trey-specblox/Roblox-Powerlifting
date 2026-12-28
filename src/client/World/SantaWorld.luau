--!strict
--[[
	SantaWorld
	Client / World

	The place the Winter Crate's cutscene happens in (World/SantaFactory plays it; user 2026-12-27: "a north pole ... a huge
	Christmas factory where you can see the Christmas gear be manufactured"). Outside: snow, pines and lamps, two nutcrackers as
	tall as houses at the doors, an aurora, smoke out of candy cane chimneys. Inside: one long hall with galleries, turning
	brass wheels, and the line down its middle: the press stamps singlets out of red velvet, the striper puts candy cane
	stripes on sleeves and wraps, the hammer finishes the belts, elves at it on both sides, and a tree as high as the roof.

	`build` makes all of it once, on this player's screen only, inside the scene's folder (destroyed with it); the function it
	returns moves what moves, from the scene's own clock, so the same second always looks the same. Models:
	art/scripts/build_santa_pole_01.py and build_santa_factory_01.py; the gear on the line is copied off Santa himself.

	PERFORMANCE: meshes used many times over, no shadows but the figures', no collisions. The hall is out of sight until you
	stand before its doors, and the outside is put away once you are in.
]]

local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("SantaFactoryConfig"))

local SantaWorld = {}

local T, OFFS = Config.Times, Config.Offs
local V, rad = Vector3.new, math.rad
local rgb = Color3.fromRGB
local WHITE = Color3.new(1, 1, 1)
local BRICK = rgb(150, 82, 66)
local GLASS = rgb(74, 104, 176)
local WARM = rgb(255, 104, 52)
local WOODEN = Enum.Material.Wood
local AWAY = CFrame.new(0, -900, 0)

-- The line: where the belt is, where it starts and ends, and its three machines.
local BELT_X, BELT_FROM, BELT_LONG, BELT_TOP = 8, -110, 96, 3.25
SantaWorld.BeltEnd = V(BELT_X, BELT_TOP, BELT_FROM - BELT_LONG)
local PRESS_Z, STRIPER_Z, HAMMER_Z = -133, -160, -181
local SPEED, STRIKE = Config.BeltSpeed, Config.Strike
local PIECES, GAP = 24, 4
-- (this one is yours: it gets to the end of the belt at Times.Drop)
local YOURS = 23

local function ease(from: number, to: number, t: number): number
	local u = math.clamp((t - from) / math.max(to - from, 1e-3), 0, 1)
	return u * u * u * (u * (u * 6 - 15) + 10)
end

-- How far down a tool is, that strikes at `at` and then every `every` seconds: 0 up, 1 on the piece.
local function struck(t: number, at: number, every: number): number
	local since = (t - at) % every
	if every - since < 0.13 then
		return (1 - (every - since) / 0.13) ^ 2
	end
	return 1 - ease(0.1, 0.75, since)
end

export type Tools = {
	folder: Instance,
	place: CFrame,
	models: Instance,
	-- A model of one of the set's pieces ("Singlet", "Belt" ...), this wide; `plain` = before it is finished.
	piece: (slot: string, wide: number, plain: Color3?) -> Model,
	-- The thing in the crate, this wide.
	prize: (wide: number) -> Model,
}

function SantaWorld.build(tools: Tools): (t: number) -> ()
	local place, models = tools.place, tools.models
	local function group(name: string): Folder
		local made = Instance.new("Folder")
		made.Name = name
		return made
	end
	local outside, inside = group("Outside"), group("Inside")
	outside.Parent = tools.folder
	-- A model at `at` (its own zero), `scale` times its size.
	local function put(parent: Instance, name: string, at: CFrame, scale: number?, material: Enum.Material?, colour: Color3?): MeshPart
		local part = (models:FindFirstChild(name) :: MeshPart):Clone()
		local s = scale or 1
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Material, part.Color = material or Enum.Material.SmoothPlastic, colour or WHITE
		part.Size *= s
		part.CFrame = place * at * CFrame.new(OFFS[name] * s)
		part.Parent = parent
		return part
	end
	local function move(part: MeshPart, name: string, at: CFrame, scale: number?)
		part.CFrame = place * at * CFrame.new(OFFS[name] * (scale or 1))
	end
	local function turned(x: number, y: number, z: number, degrees: number?): CFrame
		return CFrame.new(x, y, z) * CFrame.Angles(0, rad(degrees or 0), 0)
	end
	local function block(parent: Instance, name: string, size: Vector3, at: CFrame, material: Enum.Material, colour: Color3, clear: number?): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Size, part.CFrame, part.Material, part.Color, part.Transparency = size, place * at, material, colour, clear or 0
		part.Parent = parent
		return part
	end
	local zero = CFrame.identity

	-- ------------------------------------------------------------ the North Pole
	local SNOW = Enum.Material.Snow
	put(outside, "Pole_Ground", zero, 1, SNOW)
	local peaks = put(outside, "Pole_Peaks", zero, 1, SNOW)
	-- (put away from under the hall as you go in: they stand where it is)
	local backs = { put(outside, "Pole_BackBrick", zero, 1, Enum.Material.Brick, BRICK), put(outside, "Pole_BackSnow", zero, 1, SNOW),
		put(outside, "Pole_BackGlow", zero, 1, Enum.Material.Neon, WARM), put(outside, "Pole_Chimneys", zero),
		put(outside, "Pole_Land", zero, 1, SNOW) }
	-- (the snow goes on under the mountains)
	block(outside, "Far", V(2040, 1, 2040), CFrame.new(0, -5, -100), Enum.Material.SmoothPlastic, rgb(176, 192, 226))
	put(outside, "Pole_Brick", zero, 1, Enum.Material.Brick, BRICK)
	put(outside, "Pole_Snow", zero, 1, SNOW)
	put(outside, "Pole_Glow", zero, 1, Enum.Material.Neon, WARM)
	put(outside, "Pole_Trim", zero)
	local bulbs = put(outside, "Pole_Bulbs", zero, 1, Enum.Material.Neon)
	local random = Random.new(3)
	for i = 1, 30 do
		local side = if i % 2 == 0 then 1 else -1
		local z = 22 - i * 3.6
		local out = 21 + random:NextNumber() * 46 + (if z < -58 then 22 elseif side > 0 and z < -14 then 20 else 0) -- (nothing between the camera and the doors)
		put(outside, "Pole_Pine", turned(side * out, 1.2 + math.max(0, out - 60) * 0.09, z, random:NextNumber() * 360), 0.8 + 0.7 * random:NextNumber())
	end
	for _, z in ipairs({ -20, -52 }) do
		for _, side in ipairs({ -1, 1 }) do
			put(outside, "Pole_Lamp", turned(side * (10 - 0.05 * z) + (if side > 0 and z < -40 then 13 else 0), 0.3, z))
		end
	end
	for _, side in ipairs({ -1, 1 }) do
		put(outside, "Pole_Nutcracker", turned(side * 20, 0.2, -88))
	end
	local barn = put(outside, "Pole_Barn", zero, 1, Enum.Material.Brick, BRICK)
	-- The doors, each on its own hinge, opening inward.
	local leaves = { put(tools.folder, "Pole_Door", zero), put(tools.folder, "Pole_Door", zero) }
	-- (the light behind them: at first nothing else can be seen in there)
	local blaze = block(outside, "Blaze", V(60, 50, 1), CFrame.new(0, 24, -114), Enum.Material.Neon, rgb(255, 140, 90))

	-- The night: a sky from violet down to a pale horizon, on walls all the way round, and the aurora in front of it.
	local skies: { SurfaceGui } = {}
	for turn = 0, 11 do
		local wall = block(tools.folder, "Sky", V(601, 1200, 1), CFrame.new(0, 0, -100) * CFrame.Angles(0, turn * rad(30), 0) * CFrame.new(0, 500, -1120) * CFrame.Angles(0, math.pi, 0),
			Enum.Material.SmoothPlastic, WHITE, 1)
		local picture = Instance.new("SurfaceGui")
		picture.Face, picture.SizingMode, picture.CanvasSize = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(240, 480)
		picture.LightInfluence, picture.Brightness, picture.MaxDistance = 0, 1, 0
		local air = Instance.new("Frame")
		air.Size, air.BorderSizePixel, air.BackgroundColor3 = UDim2.fromScale(1, 1), 0, WHITE
		local shade = Instance.new("UIGradient")
		shade.Rotation = 90
		shade.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(10, 12, 40)), ColorSequenceKeypoint.new(0.45, rgb(22, 30, 82)),
			ColorSequenceKeypoint.new(0.74, rgb(50, 72, 144)), ColorSequenceKeypoint.new(0.9, rgb(116, 138, 200)), ColorSequenceKeypoint.new(1, rgb(150, 168, 214)) })
		shade.Parent = air
		air.Parent = picture
		for k = 1, 26 do
			local star = Instance.new("Frame")
			local big = if k % 6 == 0 then 2 else 1
			star.Size, star.BorderSizePixel, star.BackgroundColor3 = UDim2.fromOffset(big, big), 0, rgb(232, 238, 255)
			star.Position = UDim2.fromScale((k * 0.6180 + turn * 0.37) % 1, 0.66 * ((k * 0.7549 + turn * 0.21) % 1))
			star.BackgroundTransparency = 0.15 + 0.5 * ((k * 0.317) % 1)
			star.Parent = picture
		end
		picture.Parent = wall
		table.insert(skies, picture)
	end
	-- (well in front of the sky: side by side with it, the sky is drawn over some of them)
	local curtains: { { part: Part, frame: Frame, at: CFrame, k: number, row: number } } = {}
	for row = 1, 2 do
		for k = 1, 40 do
			local angle = rad((k - 20.5) * 2.6 + row * 6)
			local at = CFrame.new(0, 0, -100) * CFrame.Angles(0, -angle, 0) * CFrame.new(0, 196 + 60 * row, -580 - row * 46) * CFrame.Angles(0, math.pi, 0)
			local part = block(outside, "Aurora", V(2 * (580 + row * 46) * math.tan(rad(1.3)), 200, 1), at, Enum.Material.SmoothPlastic, WHITE, 1)
			local gui = Instance.new("SurfaceGui")
			gui.Face, gui.SizingMode, gui.CanvasSize = Enum.NormalId.Front, Enum.SurfaceGuiSizingMode.FixedSize, Vector2.new(8, 200)
			gui.LightInfluence, gui.Brightness, gui.MaxDistance = 0, 1.6, 0
			local frame = Instance.new("Frame")
			frame.Size, frame.BorderSizePixel, frame.BackgroundColor3 = UDim2.fromScale(1, 1), 0, WHITE
			local shade = Instance.new("UIGradient")
			shade.Rotation = 90
			shade.Color = ColorSequence.new({ ColorSequenceKeypoint.new(0, rgb(150, 70, 230)), ColorSequenceKeypoint.new(0.45, rgb(54, 190, 220)),
				ColorSequenceKeypoint.new(0.8, rgb(70, 250, 160)), ColorSequenceKeypoint.new(1, rgb(150, 255, 190)) })
			shade.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.72), NumberSequenceKeypoint.new(0.86, 0.32),
				NumberSequenceKeypoint.new(1, 1) })
			shade.Parent = frame
			frame.Parent = gui
			gui.Parent = part
			table.insert(curtains, { part = part, frame = frame, at = at, k = k, row = row })
		end
	end

	local function emitter(parent: Instance, at: Vector3, box: Vector3, props: { [string]: any }): ParticleEmitter
		local spot = block(parent, "Spot", box, CFrame.new(at), Enum.Material.SmoothPlastic, WHITE, 1)
		local made = Instance.new("ParticleEmitter")
		for key, value in pairs(props) do
			(made :: any)[key] = value
		end
		made.Parent = spot
		return made
	end
	local DOT, SMOKE = "rbxasset://textures/particles/sparkles_main.dds", "rbxasset://textures/particles/smoke_main.dds"
	local snowing = emitter(outside, V(0, 46, -28), V(130, 1, 124), { Texture = DOT, Rate = 420, Lifetime = NumberRange.new(6, 8), Speed = NumberRange.new(5, 8),
		Size = NumberSequence.new(0.42), Color = ColorSequence.new(rgb(240, 246, 255)), LightInfluence = 0, LightEmission = 0.3, EmissionDirection = Enum.NormalId.Bottom,
		SpreadAngle = Vector2.new(14, 14), Acceleration = V(0.6, 0, 0.3), Rotation = NumberRange.new(0, 360) })
	snowing:Emit(60)
	for _, stack in ipairs({ { -56, 78, -112 }, { 58, 74, -112 }, { -22, 110, -120 }, { 22, 100, -126 }, { 68, 66, -116 } }) do
		emitter(outside, V(stack[1], stack[2], stack[3]), V(3, 1, 3), { Texture = SMOKE, Rate = 7, Lifetime = NumberRange.new(5, 7), Speed = NumberRange.new(6, 9),
			Size = NumberSequence.new(5, 17), Color = ColorSequence.new(rgb(206, 214, 238)), LightEmission = 0.1, LightInfluence = 0.4, Transparency = NumberSequence.new(0.45, 1),
			SpreadAngle = Vector2.new(8, 8), Acceleration = V(2.4, 0, 0), RotSpeed = NumberRange.new(-20, 20), Rotation = NumberRange.new(0, 360) }):Emit(6)
	end

	-- ------------------------------------------------------------ the hall
	-- (a little over the snow, which goes on under it inside the doors: level with each other they flickered, user 2026-12-27)
	block(inside, "Floor", V(94, 1, 220), CFrame.new(0, -0.44, -207), Enum.Material.WoodPlanks, rgb(150, 98, 62))
	-- (a red runner where you walk, edged with gold)
	-- (side by side, neither lies in the other)
	block(inside, "Runner", V(6.6, 0.12, 112), CFrame.new(-2.5, 0.06, -154), Enum.Material.Fabric, rgb(150, 24, 32))
	for _, x in ipairs({ -6, 1 }) do
		block(inside, "Edge", V(0.4, 0.14, 112), CFrame.new(x, 0.06, -154), Enum.Material.Fabric, rgb(226, 178, 84))
	end
	put(inside, "Front_Brick", CFrame.new(0, 0, -99.6) * CFrame.Angles(0, math.pi, 0), 1, Enum.Material.Brick, BRICK)
	put(inside, "Front_Wood", CFrame.new(0, 0, -99.6) * CFrame.Angles(0, math.pi, 0), 1, WOODEN)
	for k = 0, 5 do
		local z = -117 - 36 * k
		for _, side in ipairs({ -1, 1 }) do
			local at = turned(side * 46, 0, z, if side < 0 then 90 else -90)
			put(inside, "Hall_Brick", at, 1, Enum.Material.Brick, BRICK)
			put(inside, "Hall_Wood", at, 1, WOODEN)
			put(inside, "Hall_Glass", at, 1, Enum.Material.Glass, GLASS)
			put(inside, "Hall_Gallery", at)
		end
		put(inside, "Hall_Swag", CFrame.new(0, 0, z))
	end
	for k = 0, 6 do
		local z = -99 - 36 * k
		put(inside, "Hall_Truss", CFrame.new(0, 0, z), 1, WOODEN)
		for _, side in ipairs({ -1, 1 }) do
			put(inside, "Hall_Column", CFrame.new(side * 30, 0, z))
		end
	end
	put(inside, "End_Brick", CFrame.new(0, 0, -315), 1, Enum.Material.Brick, BRICK)
	put(inside, "End_Wood", CFrame.new(0, 0, -315), 1, WOODEN)
	put(inside, "End_Glass", CFrame.new(0, 0, -315), 1, Enum.Material.Glass, GLASS)
	put(inside, "Hall_Roof", zero, 1, WOODEN)
	put(inside, "Tree_Big", CFrame.new(0, 0, -292))
	local treeLights = put(inside, "Tree_Lights", CFrame.new(0, 0, -292), 1, Enum.Material.Neon, WARM)
	-- Brass wheels: x, y, z, size, how fast they turn.
	local wheels: { { part: MeshPart, at: CFrame, scale: number, speed: number } } = {}
	for _, w in ipairs({ { -31, 46, -313, 1, 1 }, { -20, 57, -312.5, 0.7, -1.43 }, { 31, 46, -313, 1, -1 }, { 20, 57, -312.5, 0.7, 1.43 } }) do
		local at = CFrame.new(w[1], w[2], w[3])
		table.insert(wheels, { part = put(inside, "Gear_Brass", at, w[4], Enum.Material.Metal), at = at, scale = w[4], speed = w[5] })
	end

	local slats: { { part: MeshPart, z: number } } = {}
	for k = 0, 3 do
		local z = -122 - 24 * k
		put(inside, "Belt_Frame", CFrame.new(BELT_X, 0, z), 1, Enum.Material.Metal)
		table.insert(slats, { part = put(inside, "Belt_Slats", CFrame.new(BELT_X, 0, z), 1, Enum.Material.DiamondPlate), z = z })
	end
	put(inside, "Press_Body", CFrame.new(BELT_X, 0, PRESS_Z), 1, Enum.Material.Metal)
	local head = put(inside, "Press_Head", CFrame.new(BELT_X, 9, PRESS_Z), 1, Enum.Material.Metal)
	put(inside, "Striper_Body", CFrame.new(BELT_X, 0, STRIPER_Z))
	local roller = put(inside, "Striper_Roller", CFrame.new(BELT_X, 7.4, STRIPER_Z))
	put(inside, "Hammer_Post", CFrame.new(14.4, 0, HAMMER_Z), 1, WOODEN)
	local arm = put(inside, "Hammer_Arm", CFrame.new(14.4, 9.4, HAMMER_Z))

	-- Gifts in heaps along the walls.
	for k = 1, 58 do
		local side = if k % 2 == 0 then 1 else -1
		local out, z = 20 + random:NextNumber() * 14, -112 - random:NextNumber() * 168
		if side < 0 and z < -190 and z > -216 then
			z -= 30 -- (the camera is there for the box)
		end
		put(inside, ({ "Gift_Red", "Gift_Green", "Gift_White" })[k % 3 + 1], turned(side * out, 0, z, random:NextNumber() * 90), 1 + random:NextNumber() * 1.6)
	end
	for _, one in ipairs({ { -9, -221, 2.2, 20 }, { -14, -224, 2.6, 50 }, { 13.4, -219, 2.4, 10 }, { 16.5, -211, 1.8, 35 }, { 9, -224, 1.7, 70 } }) do
		put(inside, ({ "Gift_Green", "Gift_White", "Gift_Red" })[math.floor(one[4]) % 3 + 1], turned(one[1], 0, one[2], one[4]), one[3])
	end

	-- The elves: where each stands and faces, and what it is at.
	type Elf = { body: MeshPart, left: MeshPart, right: MeshPart, tool: MeshPart?, at: CFrame, job: string, beat: number }
	local elves: { Elf } = {}
	local function elf(x: number, y: number, z: number, degrees: number, job: string)
		local at = turned(x, y, z, degrees)
		table.insert(elves, { body = put(inside, "Elf_Body", at), left = put(inside, "Elf_Arm", at), right = put(inside, "Elf_Arm", at),
			tool = if job == "Hammer" then put(inside, "Elf_Mallet", at) else nil, at = at, job = job, beat = #elves * 0.37 % 1 })
	end
	for k, z in ipairs({ -114, -121, -141, -147, -171.5, -188, -194, -200 }) do
		elf(13.0, 0, z, -90, if k % 3 == 0 then "Sort" else "Hammer")
	end
	-- (carrying on along the hall, up on the galleries, and round Santa)
	for _, one in ipairs({ { -13, -127, 80 }, { -15, -146, 60 }, { -12.5, -170, 100 }, { 20, -186, -60 } }) do
		elf(one[1], 0, one[2], one[3], "Wave")
	end
	for _, one in ipairs({ { 3.7, -186, 200 }, { 3.5, -190.2, 200 }, { 3.7, -194.6, 215 }, { -7.4, -177, 165 }, { -4.2, -175, 175 }, { -10.4, -179, 150 } }) do
		elf(one[1], 0, one[2], one[3], "Cheer")
	end

	-- What the line makes. Even places: red velvet, stamped into a singlet. Odd ones by turns: plain sleeves or wraps that
	-- the striper colours, and brown leather the hammer finishes into a belt.
	type Made = { raw: Instance?, rawPart: MeshPart?, rawModel: Model?, done: Model, at: number, lies: CFrame, size: number }
	local made: { [number]: Made } = {}
	local LEATHER, CLOTH = rgb(132, 84, 50), rgb(238, 234, 226)
	-- (standing on the belt)
	local function stood(model: Model): CFrame
		return CFrame.new(0, model:GetExtentsSize().Y / 2, 0)
	end
	for k = 0, PIECES - 1 do
		if k == YOURS then
			local yours = tools.prize(2.7)
			made[k] = { done = yours, at = 0, lies = stood(yours), size = yours:GetScale() }
		elseif k % 2 == 0 then
			local roll = put(inside, "Roll_Velvet", AWAY, 0.5, Enum.Material.Fabric)
			local done = tools.piece("Singlet", 2.9)
			made[k] = { rawPart = roll, done = done, at = PRESS_Z, lies = stood(done), size = done:GetScale() }
		elseif k % 4 == 1 then
			local slot = if k % 8 == 1 then "KneeSleeves" else "WristWraps"
			local done = tools.piece(slot, 2.7)
			made[k] = { rawModel = tools.piece(slot, 2.7, CLOTH), done = done, at = STRIPER_Z, lies = stood(done), size = done:GetScale() }
		else
			local done = tools.piece("Belt", 2.8)
			made[k] = { rawModel = tools.piece("Belt", 2.8, LEATHER), done = done, at = HAMMER_Z, lies = stood(done), size = done:GetScale() }
		end
		made[k].done.Parent = inside
		if made[k].rawModel then
			(made[k].rawModel :: Model).Parent = inside
		end
	end

	local sparkle = { Texture = DOT, Enabled = false, LightEmission = 1, LightInfluence = 0, Lifetime = NumberRange.new(0.35, 0.9), Speed = NumberRange.new(8, 22),
		Size = NumberSequence.new(0.55, 0), SpreadAngle = Vector2.new(180, 60), Acceleration = V(0, -24, 0), Drag = 1.5 } :: { [string]: any }
	local function burst(at: Vector3, first: Color3, last: Color3): ParticleEmitter
		local one = emitter(inside, at, V(3, 0.4, 3), sparkle)
		one.Color = ColorSequence.new(first, last)
		return one
	end
	local pressed = burst(V(BELT_X, BELT_TOP + 0.6, PRESS_Z), rgb(255, 214, 120), rgb(255, 70, 60))
	local hammered = burst(V(BELT_X + 0.8, BELT_TOP + 0.8, HAMMER_Z), rgb(255, 236, 170), rgb(255, 150, 40))
	local steam = emitter(inside, V(BELT_X, BELT_TOP + 0.6, PRESS_Z), V(5, 0.6, 5), { Texture = SMOKE, Enabled = false, Lifetime = NumberRange.new(0.6, 1.2),
		Speed = NumberRange.new(7, 14), Size = NumberSequence.new(0.9, 3.4), Transparency = NumberSequence.new(0.55, 1), Color = ColorSequence.new(rgb(255, 244, 230)),
		SpreadAngle = Vector2.new(180, 10), Drag = 3 })
	local dust = emitter(inside, V(0, 26, -190), V(60, 34, 170), { Texture = DOT, Rate = 60, Lifetime = NumberRange.new(5, 8), Speed = NumberRange.new(0.3, 1.2),
		Size = NumberSequence.new(0.18), Color = ColorSequence.new(rgb(255, 216, 140)), LightEmission = 1, LightInfluence = 0, SpreadAngle = Vector2.new(180, 180),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.3, 0.3), NumberSequenceKeypoint.new(1, 1) }) })
	dust.Enabled = false

	local strikes = { press = -1, hammer = -1 }
	local isIn, gone = false, false
	return function(t: number)
		-- the hall appears behind shut doors; the towers and wings go once the camera is under the roof
		if not isIn and t >= T.Doors - 0.2 then
			isIn = true
			inside.Parent = tools.folder
			barn.Transparency = 1
			dust.Enabled = true
			dust:Emit(120)
		end
		if not gone and t >= T.In + 1.7 then
			gone = true
			for _, part in ipairs(backs) do
				part.Transparency = 1
			end
			for _, one in ipairs(curtains) do
				one.part:Destroy()
			end
			peaks.Transparency = 1
			snowing.Enabled = false
			snowing:Clear() -- (none drifts about indoors)
		end
		-- (a push, a wait on the latch, then they swing with their own weight)
		local swing = 162 * ease(T.Open - 0.75, T.Open + 3.3, t)
		if t < T.Line then
			-- (still night outside, however bright it is in here)
			for _, picture in ipairs(skies) do
				picture.Brightness = 1 - 0.62 * ease(T.Open, T.In + 1.6, t)
			end
		end
		blaze.Transparency = ease(T.Light + 0.5, T.Light + 2.2, t)
		for i, leaf in ipairs(leaves) do
			local side = if i == 1 then 1 else -1
			local hinge = CFrame.new(side * 13, 0, -95.5) * CFrame.Angles(0, rad(-side * swing), 0) * CFrame.new(-side * 13, 0, 0)
			move(leaf, "Pole_Door", hinge * CFrame.Angles(0, if side > 0 then 0 else math.pi, 0))
		end
		if not gone then
			for _, one in ipairs(curtains) do
				local wave = math.sin(t * 0.5 + one.k * 0.21 + one.row * 2) + 0.5 * math.sin(t * 0.83 - one.k * 0.13)
				one.part.CFrame = place * one.at * CFrame.new(0, 17 * wave, 0)
				-- (side by side like folds of one cloth, thin at both ends)
				local thin = math.abs(one.k - 20.5) / 20
				one.frame.BackgroundTransparency = math.min(1, 0.26 + 0.14 * math.sin(t * 0.9 + one.k * 0.36 + one.row) + 0.74 * thin * thin)
			end
			bulbs.Color = WHITE:Lerp(rgb(150, 150, 150), 0.5 + 0.5 * math.sin(t * 5))
		end
		if not isIn then
			return
		end

		for _, w in ipairs(wheels) do
			move(w.part, "Gear_Brass", w.at * CFrame.Angles(0, 0, t * 0.6 * w.speed), w.scale)
		end
		treeLights.Color = WARM:Lerp(rgb(255, 236, 180), 0.5 + 0.5 * math.sin(t * 3))
		local run = SPEED * t
		for _, one in ipairs(slats) do
			move(one.part, "Belt_Slats", CFrame.new(BELT_X, 0, one.z - run % 1.5 + 0.75))
		end
		local down = struck(t, T.Press, STRIKE)
		move(head, "Press_Head", CFrame.new(BELT_X, 9 - (9 - BELT_TOP - 0.35) * down, PRESS_Z))
		move(roller, "Striper_Roller", CFrame.new(BELT_X, 7.4, STRIPER_Z) * CFrame.Angles(-t * 4, 0, 0))
		local hit = if t >= T.Yours then 1 else struck(t, T.Hammer, STRIKE * 2) -- (it rests at the end: it is right behind your head)
		move(arm, "Hammer_Arm", CFrame.new(14.4, 9.4, HAMMER_Z) * CFrame.Angles(0, 0, rad(-26 + 60 * hit)))
		local nth = math.floor((t - T.Press) / STRIKE)
		if nth ~= strikes.press then
			strikes.press = nth
			pressed:Emit(34)
			steam:Emit(22)
		end
		nth = math.floor((t - T.Hammer) / (STRIKE * 2))
		if nth ~= strikes.hammer and t < T.Yours then
			strikes.hammer = nth
			hammered:Emit(26)
		end

		for k, one in pairs(made) do
			local far = (run + GAP * k + 6.452) % BELT_LONG
			local z = BELT_FROM - far
			local finished = z <= one.at
			local at = CFrame.new(BELT_X, BELT_TOP, z)
			if k == YOURS and t >= T.Drop then
				one.done:PivotTo(AWAY) -- (from here it is the scene's: into the box)
			else
				-- (a singlet springs up as the press lifts off it)
				local sprung = if one.rawPart and finished then ease(0, 1.5, one.at - z - 0.7) else 1
				if one.rawPart then
					one.done:ScaleTo(one.size * (0.12 + 0.88 * sprung))
				end
				one.done:PivotTo(if finished or one.at == 0 then place * at * CFrame.new(one.lies.Position * (0.12 + 0.88 * sprung)) else AWAY)
			end
			if one.rawPart then
				move(one.rawPart, "Roll_Velvet", if finished then AWAY else at * CFrame.new(0, 0.05, 0), 0.5)
			elseif one.rawModel then
				one.rawModel:PivotTo(if finished then AWAY else place * at * one.lies)
			end
		end

		-- the elves: bobbing on their feet, arms at work, waving, or thrown up when it is yours
		local joy = ease(T.Pop, T.Pop + 0.4, t)
		for _, one in ipairs(elves) do
			local beat = t * 2.2 * math.pi + one.beat * 6.28
			local hop = math.abs(math.sin(beat * 0.5)) * 0.12
			local left, right = 40, 40
			local out = 6
			if one.job == "Hammer" then
				right = 74 + 34 * math.sin(beat)
				left = 48
			elseif one.job == "Sort" then
				left, right = 62 + 16 * math.sin(beat), 62 - 16 * math.sin(beat)
			elseif one.job == "Wave" then
				right, left = 158 + 8 * math.sin(beat * 0.6), 14
				out = 16 + 14 * math.sin(beat)
			elseif one.job == "Cheer" then
				hop += joy * math.abs(math.sin(beat * 0.72)) * 0.9
				left, right = 30 + 132 * joy + 10 * math.sin(beat), 30 + 132 * joy - 10 * math.sin(beat)
				out = 6 + 34 * joy
			end
			local at = one.at * CFrame.new(0, hop, 0)
			move(one.body, "Elf_Body", at * CFrame.Angles(0, 0, rad(3 * math.sin(beat * 0.5))))
			-- (they look along their own +Z)
			local l = at * CFrame.new(0.55, 1.8, 0) * CFrame.Angles(0, 0, rad(out)) * CFrame.Angles(rad(-left), 0, 0)
			local r = at * CFrame.new(-0.55, 1.8, 0) * CFrame.Angles(0, 0, rad(-out)) * CFrame.Angles(rad(-right), 0, 0)
			move(one.left, "Elf_Arm", l)
			move(one.right, "Elf_Arm", r)
			if one.tool then
				move(one.tool, "Elf_Mallet", r * CFrame.new(0, -1, 0) * CFrame.Angles(rad(90), 0, 0))
			end
		end
	end
end

return SantaWorld
