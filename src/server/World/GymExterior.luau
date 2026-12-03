--!strict
--[[
	GymExterior
	Server / World

	Elite Prep Gym's new outside (campus master plan v4 stage 2, 2026-12-03; user: "It is supposed to be a high-tech,
	futureized luxury fancy gym ... I also think the roof just looks very plain"; "Yes, upload it"). A SKIN over the
	code-built gym (StarterGymBuilder): the hall, the rooms, the roof's underside and its skylights stay as they are.
	StarterGymBuilder calls build() after OutdoorFinish (which no longer lays the brick) and after the rooms are furnished.

	Model GymExterior (StarterGymConfig.PropAssets; built in game coordinates, so it needs no turning), three parts,
	each at its pivot from StarterGymConfig.GymExterior:
	  - GymSkin: the walls all round (granite plinth, white panels, two ribbons of frosted glass with clear windows in
	    them, aluminium fins, an LED line) and the glazed gable ends
	  - GymEntry: the dark portal round the lobby's glass front, the glass above it, the canopy with its warm timber
	    soffit, the two stone fins with ELITE and PREP lit on them
	  - GymRoof: dark standing seam over both slopes (the skylights left open and glazed), the glass ridge lantern, the
	    white fascia with LED lines.

	REAL WINDOWS (user 2026-12-03: "Make it see through like glass", then "Windows where it fits"): most rooms use the
	outer walls as their feature walls (showers, lockers, shelves, TVs, mirrors), so only the free stretches of the
	furnished, non-private rooms get windows (StarterGymConfig.GymExterior.windows): the café over its booths, the
	coach's office above it, the cardio room either side of its TV, the mock meet room either side of its board. For
	each window this module cuts the opening through the old outer wall and the room's wall lining (each cut block is
	replaced by up to four blocks round the opening; the original is hidden, not deleted) and fills the opening with an
	invisible blocker so nobody can jump out. The rest of the glass is frosted.

	Every model piece is decor (no collision); hidden blocks stop players walking through the fins and the portal's
	jambs. Only the fins, the canopy and the wall fins cast shadows. Returns a summary for the Output.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local StarterGymConfig = require(ConfigFolder:WaitForChild("StarterGymConfig"))
local RoomProps = require(script.Parent:WaitForChild("RoomProps"))

local GymExterior = {}

-- A block's world-space box (it must be turned only in quarter turns). Nil for anything else.
local function boxOf(part: BasePart): (Vector3?, Vector3?)
	if not part:IsA("Part") or part.Shape ~= Enum.PartType.Block then
		return nil, nil
	end
	local cf, size = part.CFrame, part.Size
	local extent = Vector3.zero
	for index, axis in ipairs({ cf.RightVector, cf.UpVector, cf.LookVector }) do
		local x, y, z = math.abs(axis.X), math.abs(axis.Y), math.abs(axis.Z)
		local biggest = math.max(x, y, z)
		if biggest < 0.999 then
			return nil, nil -- turned at an angle: not cut
		end
		local s = if index == 1 then size.X elseif index == 2 then size.Y else size.Z
		extent += Vector3.new(if x == biggest then s else 0, if y == biggest then s else 0, if z == biggest then s else 0)
	end
	return part.Position - extent / 2, part.Position + extent / 2
end

-- A copy of `part` filling the world box lo..hi (same turn, material, colour, textures; no screens or lights).
local function piece(part: BasePart, lo: Vector3, hi: Vector3, name: string): BasePart
	local copy = part:Clone()
	for _, child in ipairs(copy:GetChildren()) do
		if not (child:IsA("Texture") or child:IsA("Decal")) then
			child:Destroy()
		end
	end
	local cf = part.CFrame
	local world = hi - lo
	local function along(axis: Vector3): number
		local x, y, z = math.abs(axis.X), math.abs(axis.Y), math.abs(axis.Z)
		return if x >= y and x >= z then world.X elseif y >= z then world.Y else world.Z
	end
	copy.Size = Vector3.new(along(cf.RightVector), along(cf.UpVector), along(cf.LookVector))
	copy.CFrame = cf.Rotation + (lo + hi) / 2
	copy.Name = name
	copy.Parent = part.Parent
	return copy
end

-- Cuts the window box wLo..wHi out of every block in `roots` that it overlaps (thin wall blocks and linings).
-- `cutAxes` are the two axes of the window's face ("X"/"Z" along, "Y" up). Returns the names of the cut blocks.
local function cutWindow(roots: { Instance }, wLo: Vector3, wHi: Vector3, alongAxis: string): { string }
	local cut = {}
	local candidates = {}
	for _, root in ipairs(roots) do
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("Part") and d.Transparency < 1 and not d:GetAttribute("WindowCut") then
				table.insert(candidates, d)
			end
		end
	end
	for _, part in ipairs(candidates) do
		local lo, hi = boxOf(part)
		if lo and hi and hi.X > wLo.X and lo.X < wHi.X and hi.Y > wLo.Y and lo.Y < wHi.Y and hi.Z > wLo.Z
			and lo.Z < wHi.Z
		then
			local p0, p1 = lo :: Vector3, hi :: Vector3
			-- The opening inside this block (along and up); the block keeps its own depth.
			local a0 = math.max((p0 :: any)[alongAxis], (wLo :: any)[alongAxis])
			local a1 = math.min((p1 :: any)[alongAxis], (wHi :: any)[alongAxis])
			local y0, y1 = math.max(p0.Y, wLo.Y), math.min(p1.Y, wHi.Y)
			local function box(alo: number, ahi: number, ylo: number, yhi: number): (Vector3, Vector3)
				if alongAxis == "X" then
					return Vector3.new(alo, ylo, p0.Z), Vector3.new(ahi, yhi, p1.Z)
				end
				return Vector3.new(p0.X, ylo, alo), Vector3.new(p1.X, yhi, ahi)
			end
			local pa0, pa1 = (p0 :: any)[alongAxis], (p1 :: any)[alongAxis]
			local rects = {
				{ pa0, pa1, p0.Y, y0, "Below" },
				{ pa0, pa1, y1, p1.Y, "Above" },
				{ pa0, a0, y0, y1, "Side1" },
				{ a1, pa1, y0, y1, "Side2" },
			}
			for _, r in ipairs(rects) do
				if r[2] - r[1] > 0.01 and r[4] - r[3] > 0.01 then
					local bl, bh = box(r[1], r[2], r[3], r[4])
					piece(part, bl, bh, part.Name .. "_" .. r[5])
				end
			end
			-- The original stays (hidden, walked through) so nothing that looks for it breaks.
			part.Transparency = 1
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part:SetAttribute("WindowCut", true)
			for _, child in ipairs(part:GetChildren()) do
				if child:IsA("Texture") or child:IsA("Decal") then
					child.Transparency = 1
				end
			end
			table.insert(cut, part.Name)
		end
	end
	return cut
end

function GymExterior.build(model: Model): string
	local cfg = StarterGymConfig.GymExterior
	local existing = model:FindFirstChild("GymExterior")
	if existing then
		existing:Destroy()
	end
	local folder = Instance.new("Folder")
	folder.Name = "GymExterior"
	local placed, missing = 0, {}
	for _, item in ipairs({ "GymSkin", "GymEntry", "GymRoof" }) do
		local copy = RoomProps.propCopy(item, 1)
		if copy then
			copy:PivotTo(CFrame.new(cfg.pivots[item]))
			for _, part in ipairs(copy:GetDescendants()) do
				if part:IsA("BasePart") then
					part.CastShadow = cfg.shadows[part.Name] == true
				end
			end
			copy.Parent = folder
			placed += 1
		else
			table.insert(missing, item)
		end
	end
	for index, corners in ipairs(cfg.blocks) do
		local lo, hi = corners[1], corners[2]
		local block = Instance.new("Part")
		block.Name = "GymExteriorBlock_" .. index
		block.Anchored = true
		block.Transparency = 1
		block.CanQuery = false
		block.CanTouch = false
		block.CastShadow = false
		block.Size = hi - lo
		block.CFrame = CFrame.new((lo + hi) / 2)
		block.Parent = folder
	end

	-- The real windows: cut the old walls and the rooms' linings, then block each opening.
	local roots = {}
	for _, name in ipairs({ "Walls", "Props" }) do
		local holder = model:FindFirstChild(name)
		if holder then
			table.insert(roots, holder)
		end
	end
	local windows, cutCount = 0, 0
	for index, w in ipairs(cfg.windows) do
		local lo, hi = w.lo, w.hi
		local cut = cutWindow(roots, lo, hi, w.along)
		cutCount += #cut
		if #cut == 0 then
			warn(string.format("[GymExterior] window %d (%s) cut nothing", index, w.name))
		end
		-- The invisible pane in the old wall's thickness.
		local wallLo, wallHi = w.wallLo, w.wallHi
		local blocker = Instance.new("Part")
		blocker.Name = "GymWindowBlocker_" .. index
		blocker.Anchored = true
		blocker.Transparency = 1
		blocker.CanQuery = false
		blocker.CanTouch = false
		blocker.CastShadow = false
		blocker.Size = wallHi - wallLo
		blocker.CFrame = CFrame.new((wallLo + wallHi) / 2)
		blocker.Parent = folder
		-- A dark aluminium frame round the opening, from the wall's outer face to the room's lining (hides the gap).
		local paint = StarterGymConfig.PropPaints.GeFin
		local t = 0.15
		local function frame(name: string, flo: Vector3, fhi: Vector3)
			local part = Instance.new("Part")
			part.Name = name
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part.Material = paint.material or Enum.Material.SmoothPlastic
			part.Color = paint.color
			part.TopSurface = Enum.SurfaceType.Smooth
			part.BottomSurface = Enum.SurfaceType.Smooth
			part.Size = fhi - flo
			part.CFrame = CFrame.new((flo + fhi) / 2)
			part.Parent = folder
		end
		local d0, d1 = if w.along == "X" then lo.Z else lo.X, if w.along == "X" then hi.Z else hi.X
		local a0, a1 = if w.along == "X" then lo.X else lo.Z, if w.along == "X" then hi.X else hi.Z
		local function at(a: number, y: number, d: number): Vector3
			return if w.along == "X" then Vector3.new(a, y, d) else Vector3.new(d, y, a)
		end
		local function span(alo: number, ahi: number, ylo: number, yhi: number): (Vector3, Vector3)
			local p, q = at(alo, ylo, d0), at(ahi, yhi, d1)
			return p:Min(q), p:Max(q)
		end
		frame("GymWindowFrame_" .. index .. "_Sill", span(a0, a1, lo.Y, lo.Y + t))
		frame("GymWindowFrame_" .. index .. "_Head", span(a0, a1, hi.Y - t, hi.Y))
		frame("GymWindowFrame_" .. index .. "_Jamb1", span(a0, a0 + t, lo.Y + t, hi.Y - t))
		frame("GymWindowFrame_" .. index .. "_Jamb2", span(a1 - t, a1, lo.Y + t, hi.Y - t))
		windows += 1
	end

	folder.Parent = model
	return string.format("%d of 3 parts placed%s, %d hidden blocks, %d windows (%d blocks cut)", placed,
		if #missing > 0 then " (NOT LOADED: " .. table.concat(missing, ", ") .. ")" else "", #cfg.blocks, windows,
		cutCount)
end

return GymExterior
