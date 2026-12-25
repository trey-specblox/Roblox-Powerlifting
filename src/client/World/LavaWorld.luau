--!strict
--[[
	LavaWorld
	Client / World

	The land the Lava set's cutscene happens in (World/LavaForge plays it; user 2026-12-23: "the dimension just looks
	extremely boring, its just one volcano and a floor"). The forge giant's own country, a titan's gym in ruins: black rock
	with lava running between its plates, spikes, more volcanoes on the horizon, rocks hanging in the sky with lava pouring
	out of them, held by colossal chains, a barbell as tall as the mountain stuck in the ground, and plates half sunk round it,
	under a storm of ash with lightning in it.

	`build` makes all of it once, on this player's screen only, inside the scene's folder (destroyed with it); the function it
	returns moves what moves, from the scene's own clock. Models: art/scripts/build_lava_world_01.py.

	PERFORMANCE: 11 meshes, about 60,000 triangles with every copy, no shadows, no collisions, nothing thinks for itself.
]]

local LavaWorld = {}

local V, rad = Vector3.new, math.rad
local FOOT = -27 -- (just under the lava's surface)
local WHITE = Color3.new(1, 1, 1)

-- Spikes: x, z, how tall (1 = 100 studs), turned.
local SPIRES = {
	{ -62, -58, 0.5, 20 }, { 70, -44, 0.62, 200 }, { -88, 24, 0.85, 90 }, { 96, 34, 1.0, 310 }, { -196, -96, 1.0, 140 }, { 142, -128, 1.05, 60 },
	{ -250, -300, 1.4, 250 }, { 178, -236, 1.2, 10 }, { -66, -150, 0.34, 300 }, { 92, -178, 0.5, 170 }, { -268, -70, 1.7, 40 }, { 276, -30, 1.5, 120 },
	{ -318, -330, 2.0, 200 }, { 330, -318, 1.9, 280 }, { -214, 118, 1.5, 70 }, { 226, 150, 1.6, 220 }, { -120, 262, 1.7, 330 }, { 130, 290, 1.9, 100 },
} :: { { number } }
-- Rocks in the sky: x, y, z, size, turned, whether lava pours out of it, and which way its chains go (0 = none).
local ISLANDS = {
	{ -318, 150, -250, 1.1, 40, 1, 1 }, { 236, 138, -290, 1.1, 200, 1, -1 }, { -300, 178, -120, 1.3, 120, 1, 1 }, { 262, 96, -84, 0.8, 300, 0, -1 },
	{ -150, 118, 150, 1.0, 80, 1, 1 }, { 172, 142, 196, 1.2, 10, 1, -1 }, { 392, 226, -430, 1.7, 160, 1, 0 }, { -420, 236, -420, 1.8, 250, 1, 0 },
	{ -230, 96, -420, 0.5, 20, 0, 0 }, { 112, 84, -330, 0.36, 90, 0, 0 }, { 60, 170, 330, 0.9, 200, 1, 0 },
} :: { { number } }
-- Plates: x, y, z, size (1 = 100 studs across), then how it lies.
local PLATES = {
	{ 116, -8, -104, 0.72, 74, 30, 8 }, { 168, -21, -176, 0.95, 12, 0, 9 }, { -78, -14, -92, 0.42, 66, 40, 10 }, { -152, -4, 66, 0.8, 80, 120, 14 },
	{ 176, 0, 76, 0.9, 70, 220, -12 }, { 66, -19, -246, 0.5, 60, 10, 0 }, { -226, -12, -300, 1.1, 66, 60, 20 }, { 84, -22, 74, 0.34, 16, 0, 12 },
} :: { { number } }
-- More volcanoes, far off: x, y, z, size, turned.
local VOLCANOES = { { -640, -14, -560, 0.72, 40 }, { 610, -14, -640, 0.85, 160 }, { -600, -14, 330, 0.7, 250 }, { 560, -14, 420, 0.8, 320 } } :: { { number } }
-- The storm: x, y, z, size.
local CLOUDS = {
	{ -330, 300, -620, 3.6 }, { 60, 350, -760, 4.2 }, { 420, 310, -600, 3.4 }, { -560, 290, -300, 3.8 }, { 600, 300, -240, 3.9 }, { -180, 330, -330, 2.6 },
	{ 230, 345, -360, 2.8 }, { -520, 300, 120, 3.6 }, { 520, 310, 160, 3.7 }, { -300, 290, 470, 4.0 }, { 120, 310, 560, 4.3 }, { 420, 300, 470, 3.6 },
	{ -90, 340, 160, 2.8 }, { 180, 350, -20, 2.6 },
} :: { { number } }
-- Lightning: when, and where it comes down from (x, y, z).
local BOLTS = { { 3.2, 240, 300, 330 }, { 4.7, -110, 290, 60 }, { 6.5, -300, 300, -560 }, { 7.4, 330, 300, -590 }, { 9.1, -240, 320, -600 }, { 10.4, 150, 290, 330 }, { 11.7, -130, 290, 280 },
	{ 13.6, -260, 290, 420 }, { 17.7, 260, 300, -560 }, { 20.5, -260, 300, -580 }, { 22.9, 120, 320, -640 }, { 29.1, -320, 300, -520 }, { 30.7, 300, 300, -560 }, { 32.9, 160, 290, 470 } } :: { { number } }
local BOLT_COLOUR = Color3.fromRGB(226, 206, 255)

export type Tools = {
	folder: Instance,
	place: CFrame,
	models: Instance,
	-- (gives a model the Lava gear's glowing picture, this strong)
	molten: (MeshPart, number) -> MeshPart,
}

-- Returns the function that moves it: the scene's second, and how hard the volcano is erupting (0..1).
function LavaWorld.build(tools: Tools): (number, number) -> ()
	local place, models = tools.place, tools.models
	local function copy(name: string, size: Vector3 | number, at: CFrame, material: Enum.Material?): MeshPart
		local part = (models:FindFirstChild(name) :: MeshPart):Clone()
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Material, part.Color = material or Enum.Material.Basalt, WHITE
		part.Size *= size
		part.CFrame = place * at
		part.Parent = tools.folder
		return part
	end
	-- (a model whose own middle is not where it stands: `foot` = its middle over its foot, at size 1)
	local function stand(name: string, foot: Vector3, size: number, at: CFrame, material: Enum.Material?): MeshPart
		return copy(name, size, at * CFrame.new(foot * size), material)
	end

	copy("Land_Near", 1, CFrame.new(7.954, -11.425, -26.213))
	copy("Land_Far", 1, CFrame.new(6.57, 22.561, -141.28))
	local sea = tools.molten(copy("Sea_Lava", 1, CFrame.new(0, -24, -151)), 2.4)
	local seaAt = sea.CFrame
	for _, one in ipairs(SPIRES) do
		stand("Spire_Rock", V(-1.5, 50, 2.2), one[3], CFrame.new(one[1], FOOT, one[2]) * CFrame.Angles(0, rad(one[4]), 0))
	end
	stand("Arch_Rock", V(0.2, 38.7, -0.9), 1, CFrame.new(-23, -22, -200) * CFrame.Angles(0, rad(8), 0))
	for _, one in ipairs(VOLCANOES) do
		local at = CFrame.new(one[1], one[2], one[3]) * CFrame.Angles(0, rad(one[5]), 0)
		stand("Volcano_Rock", V(0.783, 106.9, 0.284), one[4], at)
		local lava = stand("Volcano_Lava", V(-14.427, 106.286, 130.384), one[4], at, Enum.Material.Neon)
		lava.Color = Color3.fromRGB(255, 92, 20)
		copy("Ash_Cloud", V(1.9, 2.4, 1.9) * one[4], at * CFrame.new(20, 262 * one[4], 0), Enum.Material.SmoothPlastic)
	end
	-- The barbell, one end deep in the lava, leaning; and what fell off it.
	copy("Titan_Bar", 0.86, CFrame.new(-128, 66, -214) * CFrame.Angles(rad(6), rad(16), 0) * CFrame.Angles(0, 0, rad(27)), Enum.Material.Metal)
	for _, one in ipairs(PLATES) do
		copy("Titan_Plate", one[4], CFrame.new(one[1], one[2], one[3]) * CFrame.Angles(0, rad(one[6]), 0) * CFrame.Angles(rad(one[5]), 0, rad(one[7])), Enum.Material.Metal)
	end

	local floating, falls = {}, {}
	for i, one in ipairs(ISLANDS) do
		local size = one[4]
		local at = CFrame.new(one[1], one[2], one[3]) * CFrame.Angles(0, rad(one[5]), 0)
		local rock = stand("Island_Rock", V(1.3, -38.5, 1.5), size, at)
		table.insert(floating, { part = rock, at = rock.CFrame, phase = i * 1.7 })
		if one[6] == 1 then
			-- (its top stays inside the rock, its end under the lava, however far it has slid)
			local wide = 0.8 * size
			local fall = tools.molten(copy("Fall_Lava", V(wide, 1, wide), CFrame.new()), 3)
			table.insert(falls, { part = fall, at = place * at * CFrame.new(20 * size, 0, 14 * size), phase = i * 11 })
		end
		if one[7] ~= 0 then
			for _, back in ipairs({ -1, 1 }) do
				local from = V(one[1], one[2] - 20 * size, one[3]) + V(-34 * one[7] * size, 0, 30 * back * size)
				local to = V(one[1] - 78 * one[7] * size, FOOT, one[3] + 74 * back * size)
				local along = (to - from).Unit
				for link = 0, math.ceil((to - from).Magnitude / 100) - 1 do
					copy("Titan_Chain", 1, CFrame.lookAt(from + along * (50 + link * 100), to) * CFrame.Angles(math.pi / 2, 0, 0), Enum.Material.Metal)
				end
			end
		end
	end

	local storm = {}
	for i, one in ipairs(CLOUDS) do
		local cloud = copy("Ash_Cloud", one[4], CFrame.new(one[1], one[2], one[3]) * CFrame.Angles(0, i * 1.9, 0), Enum.Material.SmoothPlastic)
		table.insert(storm, { part = cloud, at = cloud.CFrame, phase = i * 2.3 })
	end
	-- The plume over the crater: small and lazy, and then it is not.
	local plume = {}
	for i = 1, 6 do
		local cloud = copy("Ash_Cloud", 1, CFrame.new(0, 200, -430), Enum.Material.SmoothPlastic)
		table.insert(plume, { part = cloud, size = cloud.Size, up = i })
	end

	local bolts = {}
	for i, one in ipairs(BOLTS) do
		local parts = {}
		local from = V(one[2], one[3], one[4])
		local rng = Random.new(i * 7)
		local steps = 8
		for step = 1, steps do
			local to = V(one[2] + rng:NextNumber(-34, 34), one[3] + (FOOT - one[3]) * step / steps, one[4] + rng:NextNumber(-16, 16))
			local part = Instance.new("Part")
			part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
			part.Material, part.Color, part.Transparency = Enum.Material.Neon, BOLT_COLOUR, 1
			part.Size = V(3.4 - step * 0.28, 3.4 - step * 0.28, (to - from).Magnitude + 1)
			part.CFrame = place * CFrame.lookAt((from + to) / 2, to)
			part.Parent = tools.folder
			parts[step] = part
			from = to
		end
		bolts[i] = { at = one[1], parts = parts, lit = false }
	end

	return function(t: number, erupting: number)
		sea.CFrame = seaAt * CFrame.new(24 * math.sin(t * 0.09), 0, 16 * math.sin(t * 0.07))
		for _, one in ipairs(floating) do
			one.part.CFrame = one.at + V(0, 1.6 * math.sin(t * 0.5 + one.phase), 0)
		end
		for _, one in ipairs(falls) do
			one.part.CFrame = one.at * CFrame.new(0, -12 - (t * 30 + one.phase) % 40 - one.part.Size.Y / 2, 0)
		end
		for _, one in ipairs(storm) do
			one.part.CFrame = one.at * CFrame.new(9 * math.sin(t * 0.13 + one.phase), 0, t * 1.5)
		end
		for _, one in ipairs(plume) do
			local rise = (t * (0.10 + 0.05 * erupting) + one.up / 6) % 1
			local big = (0.55 + 1.5 * rise) * (0.75 + 0.9 * erupting) * math.min(1, rise * 6, (1 - rise) * 6)
			one.part.Size = one.size * math.max(big, 0.02)
			one.part.CFrame = place * CFrame.new(26 * rise, 196 + 190 * rise, -436 - 30 * rise) * CFrame.Angles(0, one.up * 1.3 + t * 0.12, 0)
		end
		for _, bolt in ipairs(bolts) do
			local since = t - bolt.at
			local lit = since > 0 and since < 0.34 and (since < 0.08 or since > 0.15)
			if lit ~= bolt.lit then
				bolt.lit = lit
				for _, part in ipairs(bolt.parts) do
					part.Transparency = if lit then 0 else 1
				end
			end
		end
	end
end

return LavaWorld
