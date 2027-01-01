--!strict
--[[
	StarterGymBuilder
	Server / World

	Builds the Starter Gym, "version 2" (GAME_DESIGN.md §27, approved
	2026-10-21), as Workspace.StarterGym at server start. Every size comes from
	StarterGymConfig.footprint (worked out from TrainingStationConfig.GymLayout);
	nothing is placed by hand.

	STAGE 1 (this file, now):
	  Floors  Floor_Hall (rubber, under the racks), Floor_Lobby, the rooms'
	          floors, the upper floor slabs (Slab_*).
	  Roofs   the room blocks' ceilings (Ceiling_*, hidden under the roof).
	          STAGE 2: ONE pitched roof over the whole building (Roof_*, with
	          Roof_*_Skylight_* glass over the hall), the gables on the outer
	          side walls (Gable_*), walls closing the hall off up to the roof
	          (HallWall_*) and the steel beams over the hall (RoofBeams).
	  Walls   outer walls (dark band + painted wall), the lobby's glass front
	          with the entrance, the glass fronts between the hall and every
	          room (one door per room, both floors), and the walls between rooms.
	  Rooms   one invisible, non-solid region part per room, "Room_<Name>",
	          with attributes Floor (1 or 2), DoorCentre and DoorAlongX, for
	          NPCs, signs and checks later.
	STAGE 3:
	  Balcony the U-shaped walkway at the upper floor's level round the hall's
	          left, front and right sides, glass railing, steel columns.
	  Stairs  two glass staircases from the hall's front corners up to the
	          side balconies (upstairs is now reachable).
	STAGE 4:
	  Reception the reception desk and the gym-name wall in the lobby, and
	          the name floating on top of the building over the entrance
	          ("ELITE PREP GYM", StyledScreen.floatAbove; 2026-11-18, was a
	          board on the wall: the FrontSign* settings are unused now).
	  Doors   automatic sliding glass doors (2026-10-23) in the entrance and
	          in the lobby's opening into the hall, moved by the client's
	          AutoDoorAnimator.
	STAGE 5:
	  Lights  white ceilings under the ground-floor rooms (Ceiling_Room_*)
	          and the balcony (Soffit_*), LED bars under the hall's beams and
	          an LED panel in every room. The Lighting service's settings
	          are in default.project.json.
	STEP 6 (RoomProps):
	  Props   the rooms' furniture, one folder per room (6a: ground floor).

	Visual and physical only: no gameplay rule, credit or player data changes.
	FAILS CLOSED: if anything goes wrong the half-built gym is removed with a
	warning, and the racks and every other system still start. Runtime only:
	nothing is saved into the place. Call build() once; later calls do nothing.
]]

local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local TrainingStationConfig = require(ConfigFolder:WaitForChild("TrainingStationConfig"))
local LightingConfig = require(ConfigFolder:WaitForChild("LightingConfig"))
local StarterGymConfig = require(ConfigFolder:WaitForChild("StarterGymConfig"))
local BuildParts = require(script.Parent:WaitForChild("BuildParts"))
local RoomProps = require(script.Parent:WaitForChild("RoomProps"))
local StyledScreen = require(script.Parent:WaitForChild("StyledScreen"))
local HallFinish = require(script.Parent:WaitForChild("HallFinish"))
local LobbyFinish = require(script.Parent:WaitForChild("LobbyFinish"))
local OutdoorFinish = require(script.Parent:WaitForChild("OutdoorFinish"))
local CampusGround = require(script.Parent:WaitForChild("CampusGround"))
local GymExterior = require(script.Parent:WaitForChild("GymExterior"))
local CampusDressing = require(script.Parent:WaitForChild("CampusDressing"))
local CommunityCentre = require(script.Parent:WaitForChild("CommunityCentre"))
local ChampionsWalk = require(script.Parent:WaitForChild("ChampionsWalk"))

local StarterGymBuilder = {}

local MODEL_NAME = "StarterGym"

type Opening = { centre: number, width: number, height: number, bottom: number }
-- A corridor's floor-to-ceiling box (the spa wing's), lit by buildLights.
type Corridor = { low: Vector3, high: Vector3 }
-- "Outer": dark band at the bottom, painted above. "Paint": painted only. "Glass": glass only.
type WallKind = "Outer" | "Paint" | "Glass"

local built = false

-- Part-making helpers, shared with RoomProps (see BuildParts).
local placed, box = BuildParts.placed, BuildParts.box
local surfaceLight, decor = BuildParts.surfaceLight, BuildParts.decor

--[[
	The Blender structural steel (Steel_01; user 2026-10-28: blocks to Blender): `item` ("SteelBeam", an
	I-beam, or "Handrail", a round tube) stretched over `part`, which stays hidden under it (for collision and
	the names the verify script looks for). The part's longest side is the steel's length; of its other two
	sides the one nearest upright is an I-beam's depth. Returns the part (still a visible block if the model did
	not load).
]]
local function steelOver(part: BasePart, item: string, look: StarterGymConfig.Look): BasePart
	local cf, size = part.CFrame, part.Size
	local axes = { { dir = cf.RightVector, length = size.X }, { dir = cf.UpVector, length = size.Y },
		{ dir = cf.LookVector, length = size.Z } }
	table.sort(axes, function(a, b)
		return a.length > b.length
	end)
	local along, up, across = axes[1], axes[2], axes[3]
	if math.abs(across.dir.Y) > math.abs(up.dir.Y) + 1e-6 then
		up, across = across, up
	end
	local upDir = if up.dir.Y < 0 then -up.dir else up.dir
	local copy = RoomProps.propCopy(item, 1, Vector3.new(across.length, up.length, along.length))
	if copy == nil then
		return part
	end
	copy.Name = part.Name .. "_Steel"
	copy:PivotTo(CFrame.fromMatrix(cf.Position, along.dir:Cross(upDir), upDir) * CFrame.new(0, -up.length / 2, 0))
	for _, piece in ipairs(copy:GetDescendants()) do
		if piece:IsA("BasePart") then
			piece.Material = look.material
			piece.MaterialVariant = look.variant or ""
			piece.Color = look.color
		end
	end
	copy.Parent = part.Parent
	part.Transparency = 1
	part.CastShadow = false
	return part
end

--[[
	One straight wall from y0 to y1. `alongX` walls run from `from` to `to` in
	X on the Z line `line`; the others run in Z on the X line `line`. Openings
	are gaps from their `bottom` up to bottom + height, closed above (a lintel
	of the wall's own kind).
]]
local function wall(parent: Instance, name: string, alongX: boolean, line: number, from: number, to: number,
	y0: number, y1: number, kind: WallKind, openings: { Opening })
	local cfg = StarterGymConfig
	local half = cfg.WallThicknessStuds / 2
	local looks = cfg.Looks
	local mainLook = if kind == "Glass" then looks.Glass else looks.WallPaint
	local bandTop = y0 + cfg.WallBandHeightStuds

	local function corners(a: number, b: number, low: number, high: number): (Vector3, Vector3)
		if alongX then
			return Vector3.new(a, low, line - half), Vector3.new(b, high, line + half)
		end
		return Vector3.new(line - half, low, a), Vector3.new(line + half, high, b)
	end

	local piece = 0
	local function solid(a: number, b: number, low: number, high: number)
		if b - a <= 0.001 or high - low <= 0.001 then
			return
		end
		piece += 1
		if kind == "Outer" and low < bandTop then
			local bandLow, bandHigh = corners(a, b, low, math.min(bandTop, high))
			box(parent, string.format("%s_%d_Band", name, piece), bandLow, bandHigh, looks.WallBand)
			low = bandTop
			if high - low <= 0.001 then
				return
			end
		end
		local partLow, partHigh = corners(a, b, low, high)
		box(parent, string.format("%s_%d", name, piece), partLow, partHigh, mainLook)
	end

	table.sort(openings, function(p, q)
		return p.centre < q.centre
	end)
	local cursor = from
	for index, opening in ipairs(openings) do
		local a, b = opening.centre - opening.width / 2, opening.centre + opening.width / 2
		assert(a >= cursor - 0.001 and b <= to + 0.001, string.format("%s: opening %d does not fit in the wall", name, index))
		solid(cursor, a, y0, y1)
		-- Below the opening (an upper-floor door starts well above y0; a ground-floor
		-- door only 0.05 above it, too thin to bother with) and above it. It stops 0.05
		-- under the doorway's floor: the upper floor's slab runs through the wall there,
		-- and two tops at the same height flickered in the doorway (flicker check, 2026-11-22).
		if opening.bottom - y0 > 0.1 then
			solid(a, b, y0, opening.bottom - 0.05)
		end
		solid(a, b, opening.bottom + opening.height, y1)
		cursor = b
	end
	solid(cursor, to, y0, y1)
end

-- An invisible region for one room, with where its door is.
local function room(parent: Instance, name: string, floorNumber: number, low: Vector3, high: Vector3,
	doorCentre: Vector3, doorAlongX: boolean)
	local part = box(parent, "Room_" .. name, low, high, StarterGymConfig.Looks.WallPaint)
	part.Transparency = 1
	part.CanCollide = false
	part.CanQuery = false
	part.CastShadow = false
	part:SetAttribute("Floor", floorNumber)
	part:SetAttribute("DoorCentre", doorCentre)
	part:SetAttribute("DoorAlongX", doorAlongX)
end

--[[
	STAGE 2: ONE pitched roof over the WHOLE building (GAME_DESIGN §27: no flat
	roof tops, user 2026-10-21). The ridge runs along X over the middle of the
	building; each slope runs from its eave (the front or back outer wall's top)
	up to the ridge. A slope is described by where its eave is, the unit
	direction up the slope (`along`) and its outward normal.
]]
type Slope = { name: string, eaveY: number, eaveZ: number, along: Vector3, normal: Vector3, length: number }

-- The frame of a point in a slope: `x` along the ridge, `s` up the slope from
-- the eave, `offset` out of the slope's underside (negative = below it).
-- Its X axis runs along the ridge and its Y axis is the slope's normal.
local function slopeFrame(slope: Slope, x: number, s: number, offset: number): CFrame
	local position = Vector3.new(x, slope.eaveY, slope.eaveZ) + slope.along * s + slope.normal * offset
	return CFrame.fromMatrix(position, Vector3.xAxis, slope.normal)
end

-- The sunbeams under one roof window (LightingConfig.Sunbeams). LightingSetup has set the sun before this runs.
local function addSunbeams(glass: BasePart)
	local cfg = LightingConfig.Sunbeams
	if not cfg.Enabled then
		return
	end
	local down = -Lighting:GetSunDirection()
	local top = Instance.new("Attachment")
	top.Name = "SunbeamTop"
	top.Parent = glass
	top.WorldPosition = glass.Position - Vector3.yAxis * 1.5
	local bottom = Instance.new("Attachment")
	bottom.Name = "SunbeamBottom"
	bottom.Parent = glass
	bottom.WorldPosition = top.WorldPosition + down * (cfg.Drop / math.max(-down.Y, 0.3))
	for layer = 1, cfg.Layers do
		local share = (layer - 1) / math.max(cfg.Layers - 1, 1)
		local beam = Instance.new("Beam")
		beam.Name = "Sunbeam"
		beam.Attachment0, beam.Attachment1 = top, bottom
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Width0 = cfg.TopWidth[1] + (cfg.TopWidth[2] - cfg.TopWidth[1]) * share
		beam.Width1 = cfg.BottomWidth[1] + (cfg.BottomWidth[2] - cfg.BottomWidth[1]) * share
		beam.LightInfluence, beam.LightEmission, beam.Brightness = 0, 1, 1
		beam.Color = ColorSequence.new(cfg.Color)
		beam.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, cfg.Transparency),
			NumberSequenceKeypoint.new(0.55, cfg.Transparency + (1 - cfg.Transparency) / 3),
			NumberSequenceKeypoint.new(1, 1),
		})
		beam.Parent = glass
	end
end

local function buildRoof(roofs: Folder, plan: StarterGymConfig.Footprint): number
	local cfg = StarterGymConfig
	local looks = cfg.Looks
	local t = cfg.WallThicknessStuds
	local thickness = cfg.RoofThicknessStuds
	local cx, hallHalf, outerHalf = plan.centreX, plan.hallHalfWidth, plan.outerHalfWidth

	-- The eaves sit on the front and back outer walls.
	local eaveY = plan.roofY
	local frontEaveZ, backEaveZ = plan.frontZ - t, plan.hallBackZ + t
	local ridgeZ = (frontEaveZ + backEaveZ) / 2
	local run, rise = ridgeZ - frontEaveZ, cfg.RoofRiseStuds
	local ridgeY = eaveY + rise
	local length = math.sqrt(run * run + rise * rise)
	local xMin = cx - outerHalf - t - cfg.RoofOverhangStuds
	local xMax = cx + outerHalf + t + cfg.RoofOverhangStuds
	local hallMinX, hallMaxX = cx - hallHalf, cx + hallHalf

	-- How high the roof's underside is above the eaves at depth z.
	local function heightAt(z: number): number
		return rise * (1 - math.abs(z - ridgeZ) / run)
	end

	local slopes: { Slope } = {
		{ name = "Front", eaveY = eaveY, eaveZ = frontEaveZ, along = Vector3.new(0, rise, run).Unit,
			normal = Vector3.new(0, run, -rise).Unit, length = length },
		{ name = "Back", eaveY = eaveY, eaveZ = backEaveZ, along = Vector3.new(0, rise, -run).Unit,
			normal = Vector3.new(0, run, rise).Unit, length = length },
	}
	-- How far up a slope (from its eave) depth z is.
	local function slopeDistance(slope: Slope, z: number): number
		return math.abs(z - slope.eaveZ) / run * length
	end

	local skylights = 0
	local function panel(slope: Slope, name: string, x0: number, x1: number, s0: number, s1: number,
		look: StarterGymConfig.Look): BasePart
		return placed(roofs, string.format("Roof_%s_%s", slope.name, name),
			Vector3.new(x1 - x0, thickness, s1 - s0),
			slopeFrame(slope, (x0 + x1) / 2, (s0 + s1) / 2, thickness / 2), look)
	end

	for _, slope in ipairs(slopes) do
		-- The skylight band: over the hall only, the same distance from the ridge on both slopes.
		local towardEave = if slope.name == "Front" then -1 else 1
		local bandNearZ = ridgeZ + towardEave * cfg.SkylightStartFromRidgeStuds
		local bandFarZ = bandNearZ + towardEave * cfg.SkylightDepthStuds
		assert(bandFarZ > plan.hallFrontZ and bandFarZ < plan.hallBackZ,
			"the skylight band reaches past the rack hall; make SkylightDepthStuds smaller")
		local bandStart, bandEnd = slopeDistance(slope, bandFarZ), slopeDistance(slope, bandNearZ)

		panel(slope, "Lower", xMin, xMax, 0, bandStart, looks.HallRoof)
		panel(slope, "Upper", xMin, xMax, bandEnd, length, looks.HallRoof)
		-- Beside the band, over the side blocks: plain roof.
		panel(slope, "BandLeft", hallMaxX, xMax, bandStart, bandEnd, looks.HallRoof)
		panel(slope, "BandRight", xMin, hallMinX, bandStart, bandEnd, looks.HallRoof)
		-- Over the hall: gap, skylight, gap, skylight, ..., gap.
		local count, gap = cfg.SkylightsPerSlope, cfg.SkylightGapStuds
		local skylightLength = ((hallMaxX - hallMinX) - (count + 1) * gap) / count
		assert(skylightLength > 0, "the skylights do not fit along the hall")
		local x = hallMinX
		for index = 1, count do
			panel(slope, string.format("Gap_%d", index), x, x + gap, bandStart, bandEnd, looks.HallRoof)
			x += gap
			local glass = panel(slope, string.format("Skylight_%d", index), x, x + skylightLength, bandStart, bandEnd,
				looks.Skylight)
			glass.CastShadow = false -- let the sunlight through
			addSunbeams(glass)
			skylights += 1
			x += skylightLength
		end
		panel(slope, string.format("Gap_%d", count + 1), x, hallMaxX, bandStart, bandEnd, looks.HallRoof)
	end

	-- A cap along the ridge, over the seam where the two slopes meet.
	box(roofs, "Roof_RidgeCap", Vector3.new(xMin, ridgeY, ridgeZ - thickness),
		Vector3.new(xMax, ridgeY + thickness * 1.2, ridgeZ + thickness), looks.HallRoof)

	--[[
		Walls up to the roof's underside, between eave height and the roof.
		A WedgePart is full height at its back (+Z) and zero at its front; a
		piece whose high end is toward -Z is turned round.
	]]
	local function underRoof(name: string, line: number, z0: number, z1: number, look: StarterGymConfig.Look?)
		local wallLook = look or looks.WallPaint
		local pieces = if z0 < ridgeZ and z1 > ridgeZ then { { z0, ridgeZ }, { ridgeZ, z1 } } else { { z0, z1 } }
		for index, piece in ipairs(pieces) do
			local za, zb = piece[1], piece[2]
			local ha, hb = heightAt(za), heightAt(zb)
			local low, high = math.min(ha, hb), math.max(ha, hb)
			local middleZ = (za + zb) / 2
			if low > 0.01 then
				box(roofs, string.format("%s_%d_Base", name, index), Vector3.new(line - t / 2, eaveY, za),
					Vector3.new(line + t / 2, eaveY + low, zb), wallLook)
			end
			local turn = if hb >= ha then CFrame.identity else CFrame.Angles(0, math.pi, 0)
			placed(roofs, string.format("%s_%d", name, index), Vector3.new(t, high - low, zb - za),
				CFrame.new(line, eaveY + low + (high - low) / 2, middleZ) * turn, wallLook, "WedgePart")
		end
	end

	-- The gables: the two outer side walls, closed up to the roof.
	underRoof("Gable_Left", cx + outerHalf + t / 2, frontEaveZ, backEaveZ)
	underRoof("Gable_Right", cx - outerHalf - t / 2, frontEaveZ, backEaveZ)
	-- Inside: close the hall off from the space under the roof over the rooms,
	-- above the side glass fronts and above the front block's glass front. Painted brick (the hall's finish,
	-- 2026-12-02): only their hall side shows, the other side is in the dark under the roof over the rooms.
	underRoof("HallWall_Left", cx + hallHalf + t / 2, plan.hallFrontZ - t, plan.hallBackZ, looks.HallWallBrick)
	underRoof("HallWall_Right", cx - hallHalf - t / 2, plan.hallFrontZ - t, plan.hallBackZ, looks.HallWallBrick)
	box(roofs, "HallWall_Front", Vector3.new(hallMinX - t, eaveY, plan.hallFrontZ - t),
		Vector3.new(hallMaxX + t, eaveY + heightAt(plan.hallFrontZ), plan.hallFrontZ), looks.HallWallBrick)

	-- Exposed steel over the hall: per bay, a rafter under each slope (only
	-- above the hall) and a tie beam across; one ridge beam along the hall.
	local beams = Instance.new("Folder")
	beams.Name = "RoofBeams"
	beams.Parent = roofs
	local beamWidth, beamDepth = cfg.RoofBeamWidthStuds, cfg.RoofBeamDepthStuds
	local bayWidth = 2 * hallHalf / cfg.RoofBeamCount
	for index = 1, cfg.RoofBeamCount do
		local x = hallMinX + (index - 0.5) * bayWidth
		for _, slope in ipairs(slopes) do
			local hallEdgeZ = if slope.name == "Front" then plan.hallFrontZ else plan.hallBackZ
			local s0 = slopeDistance(slope, hallEdgeZ)
			steelOver(placed(beams, string.format("Rafter_%s_%d", slope.name, index), Vector3.new(beamWidth, beamDepth, length - s0),
				slopeFrame(slope, x, (s0 + length) / 2, -beamDepth / 2), looks.SteelBeam), "SteelBeam", looks.SteelBeam)
		end
		steelOver(box(beams, string.format("TieBeam_%d", index), Vector3.new(x - beamWidth / 2, eaveY - beamDepth, plan.hallFrontZ),
			Vector3.new(x + beamWidth / 2, eaveY, plan.hallBackZ), looks.SteelBeam), "SteelBeam", looks.SteelBeam)
	end
	steelOver(box(beams, "RidgeBeam", Vector3.new(hallMinX, ridgeY - 2 * beamDepth, ridgeZ - beamWidth / 2),
		Vector3.new(hallMaxX, ridgeY - beamDepth / 2, ridgeZ + beamWidth / 2), looks.SteelBeam), "SteelBeam", looks.SteelBeam)

	return skylights
end

--[[
	A straight part from point `a` to point `b` (both in one vertical plane):
	`height` across the line, pointing up, and `thickness` out of the plane,
	raised `lift` above the line (negative = below it). For the stairs' sloped
	railings, handrails and stringers.
]]
local function between(parent: Instance, name: string, a: Vector3, b: Vector3, height: number, thickness: number,
	lift: number, look: StarterGymConfig.Look): BasePart
	local offset = b - a
	local length = offset.Magnitude
	local direction = offset / length
	local side = direction:Cross(Vector3.yAxis)
	side = if side.Magnitude < 1e-6 then Vector3.zAxis else side.Unit
	local up = side:Cross(direction).Unit
	if up.Y < 0 then
		up = -up
	end
	local centre = (a + b) / 2 + up * (lift + height / 2)
	return placed(parent, name, Vector3.new(length, height, thickness), CFrame.fromMatrix(centre, direction, up), look)
end

--[[
	STAGE 3: the balcony and the two glass staircases (GAME_DESIGN §27). The
	balcony is the upper floor's level carried round the hall's left, front and
	right sides, in front of every upstairs room, with a glass railing and steel
	columns under its inner edge. Each staircase starts in the hall's front
	area, runs toward its front corner just behind the front balcony, and lands
	on the side balcony. Returns the number of steps per staircase.
]]
local function buildBalconyAndStairs(model: Model, plan: StarterGymConfig.Footprint): number
	local cfg = StarterGymConfig
	local looks = cfg.Looks
	local cx, hallHalf = plan.centreX, plan.hallHalfWidth
	local floorY, upperY, slabBottom = plan.floorY, plan.upperFloorY, plan.upperSlabBottomY
	local depth = cfg.BalconyDepthStuds
	local frontEdgeZ = plan.hallFrontZ + depth -- the front balcony's inner edge
	local innerHalf = hallHalf - depth -- the side balconies' inner edge, from the middle
	local railHeight, railThickness, hand = cfg.RailingHeightStuds, cfg.RailingThicknessStuds, cfg.HandrailSizeStuds

	local stairZ0, stairZ1 = frontEdgeZ, frontEdgeZ + cfg.StairWidthStuds
	local steps = math.round((upperY - floorY) / cfg.StairStepRiseStuds)
	local rise = (upperY - floorY) / steps
	local bottomOffset, topOffset = hallHalf - cfg.StairBottomFromSideStuds, innerHalf
	assert(topOffset > bottomOffset, "the staircase has no length: StairBottomFromSideStuds must exceed BalconyDepthStuds")
	local run = (topOffset - bottomOffset) / steps

	local balcony = Instance.new("Folder")
	balcony.Name = "Balcony"
	balcony.Parent = model
	local stairs = Instance.new("Folder")
	stairs.Name = "Stairs"
	stairs.Parent = model

	-- The walkway, level with the upper floor.
	box(balcony, "Balcony_Front", Vector3.new(cx - hallHalf, slabBottom, plan.hallFrontZ),
		Vector3.new(cx + hallHalf, upperY, frontEdgeZ), looks.RoomFloor)
	box(balcony, "Balcony_Left", Vector3.new(cx + innerHalf, slabBottom, frontEdgeZ),
		Vector3.new(cx + hallHalf, upperY, plan.hallBackZ), looks.RoomFloor)
	box(balcony, "Balcony_Right", Vector3.new(cx - hallHalf, slabBottom, frontEdgeZ),
		Vector3.new(cx - innerHalf, upperY, plan.hallBackZ), looks.RoomFloor)

	-- A straight glass railing with a steel handrail on top, along the balcony's inner edge.
	local function railing(name: string, alongX: boolean, line: number, from: number, to: number)
		if to - from < 0.01 then
			return
		end
		local half = railThickness / 2
		local glassTop = upperY + railHeight - hand
		local function corners(low: number, high: number, halfWidth: number): (Vector3, Vector3)
			if alongX then
				return Vector3.new(from, low, line - halfWidth), Vector3.new(to, high, line + halfWidth)
			end
			return Vector3.new(line - halfWidth, low, from), Vector3.new(line + halfWidth, high, to)
		end
		local glassLow, glassHigh = corners(upperY, glassTop, half)
		box(balcony, name, glassLow, glassHigh, looks.Glass)
		local railLow, railHigh = corners(glassTop, upperY + railHeight, hand / 2)
		steelOver(box(balcony, name .. "_Handrail", railLow, railHigh, looks.SteelBeam), "Handrail", looks.SteelBeam)
	end
	railing("Railing_Front", true, frontEdgeZ - railThickness / 2, cx - innerHalf, cx + innerHalf)
	for _, sign in ipairs({ 1, -1 }) do
		local label = if sign == 1 then "Left" else "Right"
		-- Open where the staircase lands (stairZ0..stairZ1), closed behind it.
		railing("Railing_" .. label, false, cx + sign * (innerHalf + railThickness / 2), stairZ1, plan.hallBackZ)
	end

	-- Steel columns under the inner edge: between the side rooms' doors, and
	-- under the front upper rooms' dividers.
	local column = cfg.ColumnSizeStuds
	local sideDepth = (plan.hallBackZ - plan.hallFrontZ) / 4
	for _, sign in ipairs({ 1, -1 }) do
		local label = if sign == 1 then "Left" else "Right"
		local x = cx + sign * (innerHalf + column / 2)
		for k = 1, 3 do
			local z = plan.hallFrontZ + k * sideDepth
			steelOver(box(balcony, string.format("Column_%s_%d", label, k), Vector3.new(x - column / 2, floorY, z - column / 2),
				Vector3.new(x + column / 2, slabBottom, z + column / 2), looks.SteelBeam), "SteelBeam", looks.SteelBeam)
		end
		local frontX = cx + sign * hallHalf / 3
		steelOver(box(balcony, "Column_Front_" .. label, Vector3.new(frontX - column / 2, floorY, frontEdgeZ - column),
			Vector3.new(frontX + column / 2, slabBottom, frontEdgeZ), looks.SteelBeam), "SteelBeam", looks.SteelBeam)
	end

	-- The two glass staircases.
	for _, sign in ipairs({ 1, -1 }) do
		local label = if sign == 1 then "Left" else "Right"
		for index = 1, steps do
			local a, b = cx + sign * (bottomOffset + (index - 1) * run), cx + sign * (bottomOffset + index * run)
			local top = floorY + index * rise
			local tread = box(stairs, string.format("Stairs_%s_Tread_%02d", label, index),
				Vector3.new(math.min(a, b), top - cfg.TreadThicknessStuds, stairZ0),
				Vector3.new(math.max(a, b), top, stairZ1), looks.StairGlass)
			-- The steps are only for looks: a character hops up separate steps, which
			-- felt choppy (user, 2026-10-21). They walk on the ramp below instead.
			tread.CanCollide = false
		end
		-- The steps' front edges, first to last: railings follow this line.
		local firstX = cx + sign * bottomOffset
		local lastX = cx + sign * (bottomOffset + (steps - 1) * run)

		--[[
			The walking surface: an invisible ramp whose top runs through every
			step's front edge, from the floor one step before the first step up
			to the top step's front edge (level with the balcony; the top step and
			the balcony are flat from there). It is solid, so raycasts and
			spatial queries still see it (Roblox only honours CanQuery = false on
			parts that are not solid); the verify script leaves it out where a
			ramp is meant to be walked on.
		]]
		local zMiddle = (stairZ0 + stairZ1) / 2
		local ramp = between(stairs, string.format("Stairs_%s_Ramp", label),
			Vector3.new(cx + sign * (bottomOffset - run), floorY, zMiddle), Vector3.new(lastX, upperY, zMiddle),
			1, stairZ1 - stairZ0, -1, looks.StairGlass)
		ramp.Transparency = 1
		ramp.CastShadow = false
		for _, edge in ipairs({ { name = "Front", z = stairZ0 + 0.3 }, { name = "Back", z = stairZ1 - 0.3 } }) do
			local a = Vector3.new(firstX, floorY + rise, edge.z)
			local b = Vector3.new(lastX, upperY, edge.z)
			local prefix = string.format("Stairs_%s_%s", label, edge.name)
			between(stairs, prefix .. "_Railing", a, b, railHeight - hand, railThickness, 0, looks.Glass)
			steelOver(between(stairs, prefix .. "_Handrail", a, b, hand, hand, railHeight - hand, looks.SteelBeam), "Handrail",
				looks.SteelBeam)
			-- A steel stringer under the steps' ends.
			steelOver(between(stairs, prefix .. "_Stringer", Vector3.new(firstX, floorY, edge.z),
				Vector3.new(cx + sign * topOffset, upperY - cfg.TreadThicknessStuds, edge.z), 0.8, 0.4, -0.8,
				looks.SteelBeam), "SteelBeam", looks.SteelBeam)
		end
	end

	return steps
end

-- Uploaded pictures cut into pieces (shared with RoomProps, see BuildParts).
local piecesReady, addImagePieces = BuildParts.piecesReady, BuildParts.addImagePieces

--[[
	The gym's name on one face of a sign panel: big white letters with a short
	red line under them, over the panel's background art when it has any
	(`art`, `artHeightPixels` tall: at the panel's full height, in the middle,
	as wide as its shape allows up to the panel's width; the letters then get
	a black outline to stand out from it). The sign ignores the room's light
	(LightInfluence 0), so it stays readable in the dim lobby and at night.
]]
local function nameOnPanel(panel: BasePart, face: Enum.NormalId, text: string, art: { StarterGymConfig.ImagePiece }?,
	artHeightPixels: number?)
	local cfg = StarterGymConfig
	local gui = Instance.new("SurfaceGui")
	gui.Name = "GymName"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 25
	gui.LightInfluence = 0
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = panel

	local hasArt = art ~= nil and artHeightPixels ~= nil and piecesReady(art)
	if art and artHeightPixels and hasArt then
		-- The face's size in studs: Left/Right faces run along Z, Front/Back along X.
		local width = if face == Enum.NormalId.Left or face == Enum.NormalId.Right then panel.Size.Z else panel.Size.X
		local artPixels = 0
		for _, piece in ipairs(art) do
			artPixels += piece.widthPixels
		end
		local artWidth = math.min(width, panel.Size.Y * artPixels / artHeightPixels)
		local background = Instance.new("Frame")
		background.Name = "Art"
		background.AnchorPoint = Vector2.new(0.5, 0.5)
		background.Position = UDim2.fromScale(0.5, 0.5)
		background.Size = UDim2.fromScale(artWidth / width, 1)
		background.BackgroundTransparency = 1
		background.ZIndex = 1
		background.Parent = gui
		addImagePieces(background, art)
	end

	local label = Instance.new("TextLabel")
	label.Name = "Name"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.44)
	label.Size = UDim2.fromScale(0.88, 0.5)
	label.BackgroundTransparency = 1
	label.Text = text
	label.TextColor3 = cfg.SignTextColor
	label.TextScaled = true
	label.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
	label.ZIndex = 2
	label.Parent = gui
	if hasArt then
		local outline = Instance.new("UIStroke")
		outline.Color = Color3.fromRGB(0, 0, 0)
		outline.Thickness = 3
		outline.Parent = label
	end

	local accent = Instance.new("Frame")
	accent.Name = "Accent"
	accent.AnchorPoint = Vector2.new(0.5, 0.5)
	accent.Position = UDim2.fromScale(0.5, 0.8)
	accent.Size = UDim2.fromScale(0.3, 0.045)
	accent.BorderSizePixel = 0
	accent.BackgroundColor3 = cfg.SignAccentColor
	accent.ZIndex = 2
	accent.Parent = gui
end

--[[
	STAGE 4: the reception and the gym's name (GAME_DESIGN §27), styled after
	the Academia 2.0 reception photo the user picked. See StarterGymConfig for
	the list. The name wall stands on the lobby's left wall (+X, your left as
	you walk in), with the desk in front of it facing the middle of the lobby.
]]

-- The check-in screen on the reception monitor (facing the receptionist).
local function checkInScreen(screen: BasePart, face: Enum.NormalId)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "CheckInScreen"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 100
	gui.LightInfluence = 0
	gui.Parent = screen
	local background = Instance.new("Frame")
	background.Size = UDim2.fromScale(1, 1)
	background.BorderSizePixel = 0
	background.BackgroundColor3 = Color3.fromRGB(16, 24, 40)
	background.Parent = gui
	local function line(text: string, y: number, height: number, color: Color3)
		local label = Instance.new("TextLabel")
		label.BackgroundTransparency = 1
		label.Position = UDim2.fromScale(0.08, y)
		label.Size = UDim2.fromScale(0.84, height)
		label.Text = text
		label.TextColor3 = color
		label.TextScaled = true
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)
		label.Parent = background
	end
	line(StarterGymConfig.GymName, 0.1, 0.16, Color3.fromRGB(255, 255, 255))
	line("Member check-in", 0.32, 0.11, Color3.fromRGB(160, 175, 200))
	line("Ready", 0.62, 0.12, Color3.fromRGB(80, 220, 120))
end

--[[
	The desk's front: one picture covering the whole face (the user's logo and
	its background, drawn by art/scripts/build_desk_front.ps1), from the
	uploaded pieces in StarterGymConfig.DeskFrontPieces. Nothing is added
	(a plain white front) until every piece's image ID is set.
]]
local function deskFront(front: BasePart, face: Enum.NormalId)
	local cfg = StarterGymConfig
	if not piecesReady(cfg.DeskFrontPieces) then
		return
	end
	local gui = Instance.new("SurfaceGui")
	gui.Name = "DeskFront"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 100
	gui.LightInfluence = 0
	gui.Parent = front

	local picture = Instance.new("Frame")
	picture.Name = "Picture"
	picture.Size = UDim2.fromScale(1, 1)
	picture.BackgroundTransparency = 1
	picture.Parent = gui
	addImagePieces(picture, cfg.DeskFrontPieces)
end

--[[
	A sign that stands off its wall with a glowing halo behind it. `out` is the
	unit direction from the wall into the room or street; `face` is the sign
	face that points that way. The panel and halo are given by their centre,
	width (along the wall) and height.
]]
local function haloSign(parent: Instance, name: string, wallPoint: Vector3, out: Vector3, alongWall: Vector3,
	width: number, height: number, face: Enum.NormalId, art: { StarterGymConfig.ImagePiece }?,
	artHeightPixels: number?): BasePart
	local cfg = StarterGymConfig
	local function slab(partName: string, fromWall: number, toWall: number, w: number, h: number,
		look: StarterGymConfig.Look): BasePart
		local a = wallPoint + out * fromWall - alongWall * (w / 2) - Vector3.new(0, h / 2, 0)
		local b = wallPoint + out * toWall + alongWall * (w / 2) + Vector3.new(0, h / 2, 0)
		local low = Vector3.new(math.min(a.X, b.X), math.min(a.Y, b.Y), math.min(a.Z, b.Z))
		local high = Vector3.new(math.max(a.X, b.X), math.max(a.Y, b.Y), math.max(a.Z, b.Z))
		return box(parent, partName, low, high, look)
	end
	local halo = slab(name .. "_Halo", 0.05, cfg.SignStandOffStuds - 0.05, width + 2 * cfg.SignHaloStuds,
		height + 2 * cfg.SignHaloStuds, cfg.Looks.GlowWhite)
	local glow = Instance.new("PointLight")
	glow.Range = 10
	glow.Brightness = 1
	glow.Color = cfg.LightColor
	glow.Shadows = false
	glow.Parent = halo
	local panel = slab(name, cfg.SignStandOffStuds, cfg.SignStandOffStuds + cfg.SignThicknessStuds, width, height,
		cfg.Looks.SignPanel)
	nameOnPanel(panel, face, cfg.GymName, art, artHeightPixels)
	return panel
end

local function buildReception(model: Model, plan: StarterGymConfig.Footprint)
	local cfg = StarterGymConfig
	local looks = cfg.Looks
	local t = cfg.WallThicknessStuds
	local cx, floorY = plan.centreX, plan.floorY
	local lobbyHalf = plan.lobbyHalfWidth
	local lobbyFrontZ, lobbyBackZ = plan.frontZ, plan.hallFrontZ - t
	local ceilingY = plan.upperSlabBottomY
	local leftWallX, rightWallX = cx + lobbyHalf - t / 2, cx - lobbyHalf + t / 2 -- the lobby walls' inner faces

	local reception = Instance.new("Folder")
	reception.Name = "Reception"
	reception.Parent = model

	-- ---------------------------------------------------------------- the desk
	local deskZ = lobbyFrontZ + cfg.DeskCentreFromFrontStuds
	local z0, z1 = deskZ - cfg.DeskLengthStuds / 2, deskZ + cfg.DeskLengthStuds / 2
	local backX = leftWallX - cfg.DeskGapToWallStuds
	local frontX = backX - cfg.DeskDepthStuds -- the side customers stand at (-X)
	local counterY, workY = floorY + cfg.DeskCounterHeightStuds, floorY + cfg.DeskWorkHeightStuds

	-- The Blender pieces (Reception_01, user 2026-10-28: blocks to Blender): `item` as `name` in the
	-- reception, its pivot (the bottom centre of its bounds) at `pivot`, stretched to `stretch` when given.
	-- Decor; nil when the model did not load (the caller builds the old blocks).
	local function prop(name: string, item: string, pivot: CFrame, stretch: Vector3?): Model?
		local copy = RoomProps.propCopy(item, 1, stretch)
		if copy then
			copy.Name = name
			copy:PivotTo(pivot)
			copy.Parent = reception
		end
		return copy
	end
	-- An invisible solid block where a model stands in for old solid blocks.
	local function solid(name: string, low: Vector3, high: Vector3)
		local part = box(reception, name, low, high, looks.DeskBody)
		part.Transparency = 1
		part.CastShadow = false
	end

	-- The picture front stays a block (the logo picture is drawn on it).
	local frontPanel = box(reception, "Desk_Front", Vector3.new(frontX, floorY + 0.3, z0), Vector3.new(frontX + 0.6, counterY, z1),
		looks.DeskBody)
	deskFront(frontPanel, Enum.NormalId.Left) -- Left = -X, the customers' side
	-- Round it, the ReceptionDesk model: from the ledge's yellow line (0.165 in front of the picture) to the
	-- work top's back (0.3 behind the cabinet), facing the customers (-X), on hidden solid blocks.
	local deskMiddle = Vector3.new((frontX - 0.165 + backX + 0.3) / 2, floorY, deskZ)
	local desk = prop("Desk", "ReceptionDesk", CFrame.lookAt(deskMiddle, deskMiddle - Vector3.xAxis))
	local deskGlow = desk and desk:FindFirstChild("ReceptionDesk_Glow", true) :: BasePart?
	if desk and deskGlow then
		surfaceLight(deskGlow, StyledScreen.faceToward(deskGlow, -Vector3.xAxis), 6, 1.5, 150)
		solid("Desk_Solid", Vector3.new(frontX + 0.6, floorY, z0), Vector3.new(backX + 0.3, workY, z1))
		solid("Desk_LedgeSolid", Vector3.new(frontX - 0.15, counterY, z0), Vector3.new(frontX + 1.4, counterY + 0.2, z1))
		solid("Desk_EndSolid_1", Vector3.new(frontX + 0.6, workY, z0), Vector3.new(backX, counterY, z0 + 0.5))
		solid("Desk_EndSolid_2", Vector3.new(frontX + 0.6, workY, z1 - 0.5), Vector3.new(backX, counterY, z1))
	else
		if desk then
			desk:Destroy()
		end
		-- A dark plinth set back under the desk, with a glowing strip along the front: the desk seems to float.
		box(reception, "Desk_Plinth", Vector3.new(frontX + 0.5, floorY, z0 + 0.3), Vector3.new(backX - 0.2, floorY + 0.3, z1 - 0.3),
			looks.DeskPlinth)
		local baseGlow = box(reception, "Desk_BaseGlow", Vector3.new(frontX + 0.45, floorY, z0 + 0.3),
			Vector3.new(frontX + 0.6, floorY + 0.25, z1 - 0.3), looks.GlowWhite)
		surfaceLight(baseGlow, Enum.NormalId.Left, 6, 1.5, 150)
		box(reception, "Desk_Ledge", Vector3.new(frontX - 0.15, counterY, z0), Vector3.new(frontX + 1.4, counterY + 0.2, z1),
			looks.DeskBody)
		box(reception, "Desk_Cabinet", Vector3.new(frontX + 0.6, floorY + 0.3, z0 + 0.5), Vector3.new(backX, workY - 0.2, z1 - 0.5),
			looks.DeskBody)
		box(reception, "Desk_Work", Vector3.new(frontX + 0.6, workY - 0.2, z0), Vector3.new(backX + 0.3, workY, z1), looks.DeskWork)
		-- The end panels start behind the front panel: sharing its face made the picture flicker.
		box(reception, "Desk_End_1", Vector3.new(frontX + 0.6, floorY + 0.3, z0), Vector3.new(backX, counterY, z0 + 0.5),
			looks.DeskBody)
		box(reception, "Desk_End_2", Vector3.new(frontX + 0.6, floorY + 0.3, z1 - 0.5), Vector3.new(backX, counterY, z1),
			looks.DeskBody)
	end

	-- On the desk: a monitor and keyboard for the receptionist (the Furniture_01 Workstation, its screen 1.075
	-- in from the back and its pivot 0.475 in front of the screen), a card reader on the ledge.
	local m = deskZ - 3
	local stationAt = Vector3.new(backX - 0.6, workY, m)
	local station = prop("Monitor", "Workstation", CFrame.lookAt(stationAt, stationAt + Vector3.xAxis))
	local stationScreen = station and station:FindFirstChild("Workstation_Screen", true) :: BasePart?
	if station and stationScreen then
		checkInScreen(stationScreen, StyledScreen.faceToward(stationScreen, Vector3.xAxis)) -- toward the receptionist
	else
		if station then
			station:Destroy()
		end
		decor(box(reception, "Monitor_Base", Vector3.new(backX - 1.3, workY, m - 0.4), Vector3.new(backX - 0.5, workY + 0.08, m + 0.4),
			looks.Gadget))
		decor(box(reception, "Monitor_Neck", Vector3.new(backX - 1.0, workY, m - 0.08), Vector3.new(backX - 0.85, workY + 1.0, m + 0.08),
			looks.Gadget))
		local screen = decor(box(reception, "Monitor_Screen", Vector3.new(backX - 1.15, workY + 0.8, m - 1.2),
			Vector3.new(backX - 1.0, workY + 2.2, m + 1.2), looks.Gadget))
		checkInScreen(screen, Enum.NormalId.Right) -- Right = +X, toward the receptionist
		decor(box(reception, "Keyboard", Vector3.new(backX - 0.6, workY, m - 0.9), Vector3.new(backX - 0.25, workY + 0.07, m + 0.9),
			looks.Gadget))
	end
	local reader = deskZ + 6
	local readerAt = Vector3.new(frontX + 0.35, counterY + 0.2, reader)
	if prop("CardReader", "CardReader", CFrame.lookAt(readerAt, readerAt - Vector3.xAxis)) == nil then
		decor(box(reception, "CardReader", Vector3.new(frontX + 0.1, counterY + 0.2, reader - 0.3),
			Vector3.new(frontX + 0.6, counterY + 0.35, reader + 0.3), looks.Gadget))
		decor(box(reception, "CardReader_Screen", Vector3.new(frontX + 0.2, counterY + 0.35, reader - 0.15),
			Vector3.new(frontX + 0.5, counterY + 0.37, reader + 0.15), looks.GlowGreen))
	end

	-- A light bar hanging over the desk on two thin cables (the Lights_01 LED bar, stretched).
	local barX = frontX + 1.8
	local barY = counterY + 5.4
	local bar = RoomProps.fitting(reception, "Desk_LightBar", "LightBar", "Diffuser", CFrame.new(barX, barY, deskZ),
		Vector3.new(0.5, ceilingY - 0.2 - barY, z1 - z0 - 4))
	if bar then
		surfaceLight(bar, StyledScreen.faceToward(bar, -Vector3.yAxis), 10, 1.3, 120)
	else
		local block = box(reception, "Desk_LightBar", Vector3.new(barX - 0.2, barY, z0 + 2), Vector3.new(barX + 0.2, barY + 0.2, z1 - 2),
			looks.GlowWhite)
		surfaceLight(block, Enum.NormalId.Bottom, 10, 1.3, 120)
		for index, z in ipairs({ z0 + 4, z1 - 4 }) do
			decor(box(reception, string.format("Desk_LightCable_%d", index), Vector3.new(barX - 0.04, barY + 0.2, z - 0.04),
				Vector3.new(barX + 0.04, ceilingY - 0.2, z + 0.04), looks.Stainless))
		end
	end

	-- ---------------------------------------------------------------- the name wall
	-- As long as the desk, high enough to be seen over it.
	haloSign(reception, "NameWall",
		Vector3.new(leftWallX, floorY + cfg.NameWallBottomStuds + cfg.NameWallHeightStuds / 2, deskZ),
		-Vector3.xAxis, Vector3.zAxis, cfg.DeskLengthStuds, cfg.NameWallHeightStuds, Enum.NormalId.Left, cfg.NameSignArt,
		cfg.NameSignArtHeightPixels)

	-- ---------------------------------------------------------------- the ceiling and its lights
	box(reception, "Lobby_Ceiling", Vector3.new(rightWallX, ceilingY - 0.2, lobbyFrontZ), Vector3.new(leftWallX, ceilingY, lobbyBackZ),
		looks.Ceiling)
	local stripSpacing = 2 * lobbyHalf / cfg.CeilingStripCount
	for index = 1, cfg.CeilingStripCount do
		local x = cx - lobbyHalf + (index - 0.5) * stripSpacing
		local half = cfg.CeilingStripWidthStuds / 2
		local stripName = string.format("Lobby_LightStrip_%d", index)
		-- The Reception_01 light strip (0.12 deep, 0.1 wider than the old block), stretched to the length.
		local strip = RoomProps.fitting(reception, stripName, "LightStrip", "Diffuser",
			CFrame.new(x, ceilingY - 0.32, (lobbyFrontZ + lobbyBackZ) / 2),
			Vector3.new(2 * half + 0.1, 0.12, (lobbyBackZ - 2) - (lobbyFrontZ + 2)))
		if strip then
			surfaceLight(strip, StyledScreen.faceToward(strip, -Vector3.yAxis), 16, 1, 160)
		else
			local block = decor(box(reception, stripName,
				Vector3.new(x - half, ceilingY - 0.3, lobbyFrontZ + 2), Vector3.new(x + half, ceilingY - 0.2, lobbyBackZ - 2),
				looks.GlowWhite))
			surfaceLight(block, Enum.NormalId.Bottom, 16, 1, 160)
		end
	end

	-- ---------------------------------------------------------------- the entrance gates
	-- Across the lobby, in front of the hall: a free middle lane, then per side
	-- turnstiles with lanes, then a railing to the wall (on the desk's side, to
	-- the desk's front, leaving the receptionist's way behind the desk open).
	local gateZ = lobbyBackZ - cfg.GateLineFromHallStuds
	local function railing(name: string, xa: number, xb: number)
		local x0, x1 = math.min(xa, xb), math.max(xa, xb)
		local posts = math.max(1, math.ceil((x1 - x0) / 6))
		-- The Reception_01 rails (from 1.6 to 3.4 up, stretched to the run) and round posts, on a hidden solid block.
		local rails = prop(name .. "_Rails", "RailRun", CFrame.new((x0 + x1) / 2, floorY + 1.6, gateZ),
			Vector3.new(x1 - x0, 1.8, 0.2))
		if rails then
			for index = 0, posts do
				prop(string.format("%s_Post_%d", name, index), "RailPost", CFrame.new(x0 + (x1 - x0) * index / posts, floorY, gateZ))
			end
			solid(name .. "_Solid", Vector3.new(x0, floorY, gateZ - 0.15), Vector3.new(x1, floorY + 3.4, gateZ + 0.15))
			return
		end
		for index = 0, posts do
			local x = x0 + (x1 - x0) * index / posts
			box(reception, string.format("%s_Post_%d", name, index), Vector3.new(x - 0.15, floorY, gateZ - 0.15),
				Vector3.new(x + 0.15, floorY + 3.4, gateZ + 0.15), looks.Stainless)
		end
		box(reception, name .. "_TopRail", Vector3.new(x0, floorY + 3.2, gateZ - 0.1), Vector3.new(x1, floorY + 3.4, gateZ + 0.1),
			looks.Stainless)
		box(reception, name .. "_MidRail", Vector3.new(x0, floorY + 1.6, gateZ - 0.08), Vector3.new(x1, floorY + 1.75, gateZ + 0.08),
			looks.Stainless)
	end
	for _, sign in ipairs({ 1, -1 }) do
		local label = if sign == 1 then "Left" else "Right"
		local offset = cfg.GateFreeLaneStuds / 2
		for index = 1, cfg.TurnstilesPerSide do
			local a, b = cx + sign * offset, cx + sign * (offset + 1)
			local x0, x1 = math.min(a, b), math.max(a, b)
			local prefix = string.format("Turnstile_%s_%d", label, index)
			-- The arm reaches across its lane; it is not solid, so the lane is always open.
			local armA, armB = cx + sign * (offset + 1), cx + sign * (offset + 1 + cfg.GateLaneStuds - 0.6)
			-- The Reception_01 cabinet (on a hidden solid block) and its arm (the caps' bottom 0.09 under its middle).
			local cabinet = prop(prefix, "Turnstile", CFrame.new((x0 + x1) / 2, floorY, gateZ))
			local arm = cabinet and prop(prefix .. "_Arm", "TurnstileArm", CFrame.new((armA + armB) / 2, floorY + 2.685, gateZ),
				Vector3.new(math.abs(armB - armA), 0.18, 0.18))
			if cabinet and arm then
				solid(prefix .. "_Solid", Vector3.new(x0, floorY, gateZ - 0.6), Vector3.new(x1, floorY + 3.35, gateZ + 0.6))
			else
				if cabinet then
					cabinet:Destroy()
				end
				box(reception, prefix, Vector3.new(x0, floorY, gateZ - 0.6), Vector3.new(x1, floorY + 3.2, gateZ + 0.6),
					looks.TurnstileBody)
				box(reception, prefix .. "_Cap", Vector3.new(x0 - 0.05, floorY + 3.2, gateZ - 0.65),
					Vector3.new(x1 + 0.05, floorY + 3.35, gateZ + 0.65), looks.Stainless)
				decor(box(reception, prefix .. "_Light", Vector3.new(x0 + 0.3, floorY + 3.35, gateZ - 0.15),
					Vector3.new(x1 - 0.3, floorY + 3.42, gateZ + 0.15), looks.GlowGreen))
				decor(box(reception, prefix .. "_Arm", Vector3.new(math.min(armA, armB), floorY + 2.7, gateZ - 0.07),
					Vector3.new(math.max(armA, armB), floorY + 2.85, gateZ + 0.07), looks.Stainless))
			end
			offset += 1 + cfg.GateLaneStuds
		end
		local railEnd = if sign == 1 then frontX - 0.5 else rightWallX
		railing("GateRailing_" .. label, cx + sign * offset, railEnd)
	end

	-- ---------------------------------------------------------------- the merch wall
	-- Opposite the desk: a dark back panel, three white shelves lit from below,
	-- shakers on top, folded shirts below.
	local merchZ = deskZ
	-- The Reception_01 merch wall (navy, CENTRAL in yellow; 1.5 deep, from 2.5 up), on hidden solid blocks.
	local merchAt = Vector3.new(rightWallX + 0.75, floorY + 2.5, merchZ)
	local merch = prop("MerchWall", "MerchWall", CFrame.lookAt(merchAt, merchAt + Vector3.xAxis))
	if merch then
		solid("Merch_BackSolid", Vector3.new(rightWallX, floorY + 2.5, merchZ - 7),
			Vector3.new(rightWallX + 0.2, floorY + 9.5, merchZ + 7))
		for shelf, height in ipairs({ 7.5, 5.5, 3.5 }) do
			solid(string.format("Merch_ShelfSolid_%d", shelf), Vector3.new(rightWallX + 0.2, floorY + height, merchZ - 6),
				Vector3.new(rightWallX + 1.5, floorY + height + 0.2, merchZ + 6))
		end
	else
		box(reception, "Merch_Back", Vector3.new(rightWallX, floorY + 2.5, merchZ - 7),
			Vector3.new(rightWallX + 0.2, floorY + 9.5, merchZ + 7), looks.SignPanel)
		local shirtLooks = { looks.ShirtBlack, looks.ShirtWhite, looks.ShirtRed }
		for shelf, height in ipairs({ 7.5, 5.5, 3.5 }) do
			local y = floorY + height
			box(reception, string.format("Merch_Shelf_%d", shelf), Vector3.new(rightWallX + 0.2, y, merchZ - 6),
				Vector3.new(rightWallX + 1.5, y + 0.2, merchZ + 6), looks.DeskBody)
			decor(box(reception, string.format("Merch_ShelfGlow_%d", shelf), Vector3.new(rightWallX + 0.3, y - 0.06, merchZ - 5.8),
				Vector3.new(rightWallX + 1.3, y, merchZ + 5.8), looks.GlowWhite))
			for item = 0, 5 do
				local z = merchZ - 5 + item * 2
				if shelf == 1 then
					-- A cylinder runs along its X axis, so it is turned upright.
					local shaker: any = decor(placed(reception, string.format("Merch_Shaker_%d", item + 1),
						Vector3.new(0.9, 0.45, 0.45), CFrame.new(rightWallX + 0.85, y + 0.2 + 0.45, z) * CFrame.Angles(0, 0, math.pi / 2),
						if item % 2 == 0 then looks.Gadget else looks.ShirtRed))
					shaker.Shape = Enum.PartType.Cylinder
				else
					for fold = 0, 2 do
						decor(box(reception, string.format("Merch_Shirt_%d_%d_%d", shelf, item + 1, fold + 1),
							Vector3.new(rightWallX + 0.35, y + 0.2 + fold * 0.3, z - 0.7),
							Vector3.new(rightWallX + 1.35, y + 0.2 + (fold + 1) * 0.3 - 0.02, z + 0.7),
							shirtLooks[(item + fold + shelf) % 3 + 1]))
					end
				end
			end
		end
	end

	-- ---------------------------------------------------------------- outside
	-- The gym's name as huge floating text high in the sky over the MIDDLE of the gym (user 2026-11-18: "make it bigger
	-- with the ui in the sky in the middle of the gym, like high up in the air. Just make sure floating names dont
	-- overlap"; it was a board on the front wall, then floated just over the front edge). Its bottom is 45 above the
	-- roof's eaves (about 25 over the ridge); the other buildings' names float over their own roofs, 150+ studs away and
	-- lower, so none overlap. Seen from far across the plaza.
	StyledScreen.floatAbove(reception, Vector3.new(cx, 0, (plan.frontZ + plan.hallBackZ) / 2), plan.roofY, cfg.GymName, {},
		"slashes", 120, 24, 45, 1500)
end

--[[
	A Blender piece of a door or a plaque (Doors_01, RoomProps.propCopy): `item`
	stretched to `stretch` when given, its pivot (the bottom centre) at `pivot`,
	in `parent` as `name`, every piece "<item>_<Piece>" painted like a block of
	looks[Piece]. Decor (not solid). Returns nil when the model did not load (the
	caller builds the old blocks).
]]
local function doorPiece(parent: Instance, name: string, item: string, pivot: CFrame, stretch: Vector3?,
	looks: { [string]: StarterGymConfig.Look }): Model?
	local copy = RoomProps.propCopy(item, 1, stretch)
	if copy == nil then
		return nil
	end
	copy.Name = name
	copy:PivotTo(pivot)
	for _, part in ipairs(copy:GetDescendants()) do
		local look = if part:IsA("BasePart") then looks[string.match(part.Name, "_(%a+)$") or ""] else nil
		if look then
			local piece = part :: BasePart
			piece.Material = look.material
			piece.MaterialVariant = look.variant or ""
			piece.Color = look.color
			piece.Transparency = look.transparency or 0
			piece.Reflectance = look.reflectance or 0
		end
	end
	copy.Parent = parent
	return copy
end

-- A door's panel is no wall to the path finder: it opens as they come near. (Studio 2026-12-27: with the entrance shut there
-- was no way out of the gym, so a new player's path to W Chews never showed; client TutorialGuide.)
local function noWallToPaths(panel: Instance)
	for _, piece in ipairs(panel:GetDescendants()) do
		if piece:IsA("BasePart") and piece.CanCollide then
			local modifier = Instance.new("PathfindingModifier")
			modifier.PassThrough = true
			modifier.Parent = piece
		end
	end
end

--[[
	The automatic sliding doors (user, 2026-10-23: like the ones in stores),
	in the entrance and in the lobby's wide opening into the hall. Glass panels
	in aluminium frames close an opening in a glass wall, on one side of it.
	When someone comes near, the client's AutoDoorAnimator slides them apart
	behind the fixed glass (each panel model by its OpenOffset from its
	ClosedPivot). The invisible Sensor part is the zone that opens them; a steel
	header with a small sensor runs above them. Here, on the server, the panels
	always stay closed (and solid).

	`face` is the Z of the glass wall's face the doors stand in front of and
	`out` (+1 or -1) the direction from that face to the doors' side. With
	`perSide` panels per side, they telescope: each panel is on its own layer,
	and when open they all stack up just past the opening's edge.
]]
local function autoDoor(parent: Instance, name: string, centreX: number, floorY: number, face: number, out: number,
	width: number, height: number, perSide: number, reachIn: number?, reachOut: number?)
	local cfg = StarterGymConfig
	local looks = cfg.Looks
	local t = cfg.WallThicknessStuds
	local frame, thickness, overlap = cfg.DoorFrameStuds, cfg.DoorPanelThicknessStuds, cfg.DoorPanelOverlapStuds
	local topY = floorY + height
	local half = width / 2
	local step = half / perSide -- how much of the opening each panel closes
	local layerStuds = thickness + 0.12 -- panel layers: 0.08 between their frames
	-- A Vector3 at `x`, `y` and `d` studs out from the wall's face.
	local function at(x: number, y: number, d: number): Vector3
		return Vector3.new(x, y, face + out * d)
	end
	-- An axis-aligned part between two such corners (in any order).
	local function part(holder: Instance, partName: string, a: Vector3, b: Vector3, look: StarterGymConfig.Look): BasePart
		return box(holder, partName, a:Min(b), a:Max(b), look)
	end

	local door = Instance.new("Model")
	door.Name = name
	-- Sent to players as a whole, so a player's screen never moves half a door.
	door.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	door.Parent = parent

	-- The header the panels hang from (as long as the panels reach when open),
	-- with the sensor's small box and lamp under the middle of its outer edge.
	local headerHalf = half + step + overlap + 0.5
	local headerDepth = 0.85 + (perSide - 1) * layerStuds
	part(door, "Header", at(centreX - headerHalf, topY, 0.05), at(centreX + headerHalf, topY + 1.2, headerDepth), looks.DoorFrame)
	-- The sensor (Doors_01's DoorSensor); its lamp goes straight under the door as "SensorLamp", where the
	-- client's AutoDoorAnimator looks for it. Blocks if the model did not load.
	local sensorBox = doorPiece(door, "SensorBox", "DoorSensor", CFrame.new(at(centreX, topY - 0.34, headerDepth - 0.175)), nil,
		{ Box = looks.Gadget, Lamp = looks.GlowRed })
	local sensorLamp = sensorBox and sensorBox:FindFirstChild("DoorSensor_Lamp", true)
	if sensorLamp then
		sensorLamp.Name = "SensorLamp"
		sensorLamp.Parent = door
	else
		if sensorBox then
			sensorBox:Destroy()
		end
		decor(part(door, "SensorBox", at(centreX - 0.6, topY - 0.3, headerDepth - 0.35), at(centreX + 0.6, topY, headerDepth),
			looks.Gadget))
		decor(part(door, "SensorLamp", at(centreX - 0.12, topY - 0.34, headerDepth - 0.23),
			at(centreX + 0.12, topY - 0.3, headerDepth - 0.11), looks.GlowRed))
	end

	-- The zone that opens the doors: the opening and a little past its sides,
	-- DoorSensorReachStuds out on both sides of the wall (reachIn: behind the wall, reachOut: on the panels' side).
	local side = cfg.DoorSensorSideStuds
	local sensor = part(door, "Sensor", at(centreX - half - side, floorY, -t - (reachIn or cfg.DoorSensorReachStuds)),
		at(centreX + half + side, topY, reachOut or cfg.DoorSensorReachStuds), looks.Glass)
	sensor.Transparency = 1
	sensor.CanCollide = false
	sensor.CanQuery = false
	sensor.CastShadow = false

	local y0, y1 = floorY + 0.05, topY - 0.05
	for _, sign in ipairs({ 1, -1 }) do
		local label = if sign == 1 then "Left" else "Right"
		for index = 1, perSide do
			-- Panel 1 meets the other side's in the middle; the last one reaches behind the fixed glass.
			local inner = if index == 1 then 0.03 else (index - 1) * step
			local outer = index * step + overlap
			local function xs(a: number, b: number): (number, number)
				return centreX + sign * a, centreX + sign * b
			end
			local d0 = 0.15 + (index - 1) * layerStuds
			local d1 = d0 + thickness
			local panel = Instance.new("Model")
			panel.Name = if perSide == 1 then "Panel_" .. label else string.format("Panel_%s_%d", label, index)
			panel.Parent = door
			local xa, xb = xs(inner, outer)
			-- The glass sits inside its frame; the frame is a little thicker, so no faces are shared.
			local glass = part(panel, "Glass", at(math.min(xa, xb) + 0.1, y0 + 0.1, d0), at(math.max(xa, xb) - 0.1, y1 - 0.1, d1),
				looks.Glass)
			local f0, f1 = d0 - 0.02, d1 + 0.02
			-- The aluminium frame: Doors_01's SlideDoorFrame stretched round the glass, or four blocks.
			local frameAt = at((xa + xb) / 2, y0, (f0 + f1) / 2)
			if not doorPiece(panel, "Frame", "SlideDoorFrame", CFrame.new(frameAt), Vector3.new(math.abs(xb - xa), y1 - y0, f1 - f0),
				{ Frame = looks.DoorFrame }) then
				decor(part(panel, "Frame_Top", at(xa, y1 - frame, f0), at(xb, y1, f1), looks.DoorFrame))
				decor(part(panel, "Frame_Bottom", at(xa, y0, f0), at(xb, y0 + frame, f1), looks.DoorFrame))
				local ma, mb = xs(inner, inner + frame)
				decor(part(panel, "Frame_Inner", at(ma, y0, f0), at(mb, y1, f1), looks.DoorFrame))
				local sa, sb = xs(outer - frame, outer)
				decor(part(panel, "Frame_Outer", at(sa, y0, f0), at(sb, y1, f1), looks.DoorFrame))
			end

			panel.PrimaryPart = glass
			panel:SetAttribute("ClosedPivot", panel:GetPivot())
			noWallToPaths(panel)
			-- Open: slid out until its inner edge is just past the opening's edge, behind the fixed glass.
			panel:SetAttribute("OpenOffset", Vector3.new(sign * (half + 0.2 - (index - 1) * step), 0, 0))
		end
	end

	door:AddTag(cfg.AutoDoorTag)
end

--[[
	Real swing doors in a room's doorway (StarterGymConfig.swingDoorFor; user
	2026-10-23: the sauna must not have an open door; 2026-10-25: bigger,
	double doors; the lockers: a solid door, nobody sees in; 2026-10-26: every
	closed room, a solid door in its own colour). A frame fills the
	rest of the doorway, through the wall and the room's 0.55 inset up to its
	inside wall boards. Each door leaf (a panel, with a window if the spec says
	so) hangs on its outer edge; the client's AutoDoorAnimator swings the
	leaves into the room (each panel model from ClosedPivot to OpenPivot, both
	at its hinge) when someone is near.
]]
local function swingDoor(parent: Instance, room: BasePart, spec: StarterGymConfig.SwingDoorSpec)
	local cfg = StarterGymConfig
	local looks = cfg.Looks
	local leafLook, frameLook, handleLook = looks[spec.look], looks[spec.frame], looks[spec.handle]
	assert(leafLook and frameLook and handleLook, room.Name .. ": SwingDoors names a look that does not exist")
	local centre = room:GetAttribute("DoorCentre") :: Vector3
	local alongX = room:GetAttribute("DoorAlongX") :: boolean
	local inward = if alongX
		then Vector3.new(0, 0, math.sign(room.Position.Z - centre.Z))
		else Vector3.new(math.sign(room.Position.X - centre.X), 0, 0)
	local along = if alongX then Vector3.xAxis else Vector3.zAxis -- across the doorway
	local floorY = room.Position.Y - room.Size.Y / 2
	local t = cfg.WallThicknessStuds
	local openingHalf, openingHeight = spec.openingWidth / 2, spec.openingHeight
	local doorHalf, doorHeight = spec.width / 2, spec.height
	-- Depth from the hall-side face of the wall through to the room's inside boards.
	local hallFace, roomFace = -t / 2, t / 2 + 0.55
	local wallLine = Vector3.new(centre.X, floorY, centre.Z)
	-- A box `u0..u1` across the doorway, `v0..v1` deep (into the room), `y0..y1` up.
	local function slab(holder: Instance, name: string, u0: number, u1: number, v0: number, v1: number, y0: number,
		y1: number, look: StarterGymConfig.Look): BasePart
		local p = wallLine + along * u0 + inward * v0 + Vector3.yAxis * y0
		local q = wallLine + along * u1 + inward * v1 + Vector3.yAxis * y1
		return box(holder, name, p:Min(q), p:Max(q), look)
	end

	local door = Instance.new("Model")
	door.Name = string.sub(room.Name, 6) .. "Door"
	door.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	door.Parent = parent
	-- The frame filling the doorway around the door.
	slab(door, "Frame_Jamb_1", -openingHalf, -doorHalf, hallFace, roomFace, 0, openingHeight, frameLook)
	slab(door, "Frame_Jamb_2", doorHalf, openingHalf, hallFace, roomFace, 0, openingHeight, frameLook)
	slab(door, "Frame_Header", -doorHalf, doorHalf, hallFace, roomFace, doorHeight, openingHeight, frameLook)
	-- A plaque with the room's name on the hall side of the header (unless the spec says no).
	if spec.plaque ~= false then
		-- Doors_01's DoorSign facing the hall, or a block; out in front of any finish on that face (the spa corridor's
		-- lining: the room's DoorFaceLining), so the two never share a plane.
		local lining = room:GetAttribute("DoorFaceLining")
		local out = if typeof(lining) == "number" then lining else 0
		local signAt = wallLine + inward * (hallFace - out - 0.025) + Vector3.yAxis * (doorHeight + 0.15)
		local sign = doorPiece(door, "PlaqueSign", "DoorSign", CFrame.lookAt(signAt, signAt - inward), nil,
			{ Plate = looks.SignPanel })
		local plaque = (sign and sign:FindFirstChild("DoorSign_Plate", true) :: BasePart?)
			or decor(slab(door, "Plaque", -1.2, 1.2, hallFace - out - 0.05, hallFace - out, doorHeight + 0.15, doorHeight + 0.85,
				looks.SignPanel))
		local gui = Instance.new("SurfaceGui")
		gui.Face = StyledScreen.faceToward(plaque, -inward)
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 50
		gui.LightInfluence = 0
		gui.Parent = plaque
		local label = Instance.new("TextLabel")
		label.Size = UDim2.fromScale(1, 1)
		label.BackgroundTransparency = 1
		label.Text = cfg.roomLabel(string.sub(room.Name, 6))
		label.TextColor3 = cfg.SignTextColor
		label.TextScaled = true
		label.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Heavy)
		label.Parent = gui
	end

	-- The leaves: panels (with a window if the spec says so), each hinged on its
	-- outer edge (a single door: on its first edge). `hingeU` is the hinge edge
	-- across the doorway, `latchU` the edge that swings.
	local leaves = spec.leaves
	local leafWidth = 2 * doorHalf / leaves
	local d0, d1 = -0.125, 0.125
	local y0, y1 = 0.05, doorHeight - 0.02
	local windowLow, windowHigh = doorHeight * 0.55, doorHeight * 0.87
	for leaf = 1, leaves do
		local panel = Instance.new("Model")
		panel.Name = if leaves == 1 then "Panel" else "Panel_" .. leaf
		panel.Parent = door
		local left = -doorHalf + (leaf - 1) * leafWidth + 0.02
		local right = -doorHalf + leaf * leafWidth - 0.02
		local hingeU, latchU = left, right
		if leaves > 1 and leaf == leaves then
			hingeU, latchU = right, left
		end
		local inwardU = math.sign(latchU - hingeU) -- from the hinge toward the latch edge
		local handleU = latchU - inwardU * 0.375
		-- The leaf and its pull bars: Doors_01's models (stretched to the leaf, in the door's looks) with an
		-- invisible solid slab, all inside the panel model the client swings. Blocks if they did not load.
		local leafAt = wallLine + along * ((left + right) / 2) + Vector3.yAxis * y0
		local handleAt = wallLine + along * handleU + Vector3.yAxis * 3
		local leafModel = doorPiece(panel, "Leaf", if spec.window then "DoorLeafGlazed" else "DoorLeaf",
			CFrame.lookAt(leafAt, leafAt - inward), Vector3.new(right - left, y1 - y0, d1 - d0),
			{ Leaf = leafLook, Kick = handleLook, Glass = looks.SaunaGlass })
		local handleModel = leafModel and doorPiece(panel, "Handles", "DoorHandle", CFrame.lookAt(handleAt, handleAt - inward), nil,
			{ Bar = handleLook })
		if leafModel and handleModel then
			local solid = slab(panel, "Leaf_Solid", left, right, d0, d1, y0, y1, leafLook)
			solid.Transparency = 1
			solid.CastShadow = false
		else
			if leafModel then
				leafModel:Destroy()
			end
			slab(panel, "Stile_Hinge", hingeU, hingeU + inwardU * 0.6, d0, d1, y0, y1, leafLook)
			slab(panel, "Stile_Latch", latchU - inwardU * 0.6, latchU, d0, d1, y0, y1, leafLook)
			if spec.window then
				slab(panel, "Rail_Bottom", left + 0.6, right - 0.6, d0, d1, y0, windowLow, leafLook)
				slab(panel, "Rail_Top", left + 0.6, right - 0.6, d0, d1, windowHigh, y1, leafLook)
				slab(panel, "Window", left + 0.6, right - 0.6, -0.04, 0.04, windowLow, windowHigh, looks.SaunaGlass)
			else
				slab(panel, "Middle", left + 0.6, right - 0.6, d0, d1, y0, y1, leafLook)
			end
			for index, side in ipairs({ -1, 1 }) do
				local v = side * 0.125
				decor(slab(panel, "Handle_" .. index, handleU - 0.075, handleU + 0.075, v, v + side * 0.3, 3, 5, handleLook))
			end
		end
		-- The hinge: the room-side corner of the hinge edge. The open angle turns
		-- the leaf's width (from the hinge toward the latch) to point into the room.
		local hinge = wallLine + along * hingeU + inward * d1 + Vector3.yAxis * (doorHeight / 2)
		local closed = CFrame.new(hinge)
		local towardLatch = along * inwardU
		local angle = if CFrame.Angles(0, math.rad(90), 0):VectorToWorldSpace(towardLatch):Dot(inward) > 0
			then math.rad(90)
			else math.rad(-90)
		panel.WorldPivot = closed
		panel:SetAttribute("ClosedPivot", closed)
		noWallToPaths(panel)
		panel:SetAttribute("OpenPivot", closed * CFrame.Angles(0, angle, 0))
	end

	local reach = cfg.SwingDoorSensorReachStuds
	local sensor = slab(door, "Sensor", -openingHalf, openingHalf, -reach, reach, 0, openingHeight, looks.Glass)
	sensor.Transparency = 1
	sensor.CanCollide = false
	sensor.CanQuery = false
	sensor.CastShadow = false
	door:AddTag(cfg.AutoDoorTag)
end

--[[
	The hall side of a closed room's solid front (GAME_DESIGN §27: the lockers,
	user 2026-10-25; every closed room, 2026-10-26): the wall painted in the
	room's own colour with a dark trim round the doorway and a dark skirting
	(the lockers: oak slats with vertical battens), from the floor to the
	ceiling or the balcony's soffit, and a big sign with the room's name in
	glowing letters above the door. Decoration only (not solid), on the wall's
	hall face. `alongX` as for wall(): the face runs from `from` to `to` along
	it, at `face` across it; `outward` (+1 or -1) points from the wall into the
	hall.
]]
local function hallFront(parent: Instance, roomName: string, alongX: boolean, from: number, to: number, face: number,
	outward: number, y0: number, y1: number, opening: Opening)
	local cfg = StarterGymConfig
	local looks = cfg.Looks
	local closed = cfg.ClosedRooms[roomName]
	local name = "HallFront_" .. roomName
	local function slab(part: string, a: number, b: number, t0: number, t1: number, low: number, high: number,
		look: StarterGymConfig.Look): BasePart
		local fa, fb = face + outward * t0, face + outward * t1
		local p = if alongX then Vector3.new(a, low, math.min(fa, fb)) else Vector3.new(math.min(fa, fb), low, a)
		local q = if alongX then Vector3.new(b, high, math.max(fa, fb)) else Vector3.new(math.max(fa, fb), high, b)
		return decor(box(parent, name .. "_" .. part, p, q, look))
	end
	local holeA, holeB = opening.centre - opening.width / 2, opening.centre + opening.width / 2
	local doorTop = opening.bottom + opening.height
	if closed and closed.slats then
		local holeTop = doorTop + 0.7 -- a band of slats over the doorway
		-- The slats, around the doorway.
		slab("Slats_1", from, holeA, 0, 0.08, y0, y1, looks.LockersSlats)
		slab("Slats_2", holeB, to, 0, 0.08, y0, y1, looks.LockersSlats)
		slab("Slats_OverDoor", holeA, holeB, 0, 0.08, holeTop, y1, looks.LockersSlats)
		local batten, x = 0, from + 0.6
		while x + 0.15 <= to do
			batten += 1
			local low = if x + 0.15 > holeA and x - 0.15 < holeB then holeTop else y0
			slab("Batten_" .. batten, x - 0.15, x + 0.15, 0.08, 0.3, low, y1, looks.LockersSlats)
			x += 1.2
		end
	else
		-- The paint (or the themed front's base texture), a trim round the
		-- doorway and a skirting along the floor.
		local paint = (closed and closed.face and looks[closed.face]) or looks["HallFront_" .. roomName] or looks.WallPaint
		slab("Paint_1", from, holeA, 0, 0.06, y0, y1, paint)
		slab("Paint_2", holeB, to, 0, 0.06, y0, y1, paint)
		slab("Paint_OverDoor", holeA, holeB, 0, 0.06, doorTop, y1, paint)
		slab("Trim_1", holeA - 0.35, holeA, 0.06, 0.14, y0, doorTop + 0.35, looks.SignPanel)
		slab("Trim_2", holeB, holeB + 0.35, 0.06, 0.14, y0, doorTop + 0.35, looks.SignPanel)
		slab("Trim_Top", holeA, holeB, 0.06, 0.14, doorTop, doorTop + 0.35, looks.SignPanel)
		slab("Skirting_1", from, holeA - 0.35, 0.06, 0.12, y0, y0 + 0.5, looks.SignPanel)
		slab("Skirting_2", holeB + 0.35, to, 0.06, 0.12, y0, y0 + 0.5, looks.SignPanel)
	end
	-- The name plaque beside the door (StarterGymConfig.NamePlaque; it replaced
	-- the big glowing sign over the door, user 2026-10-26): a steel back plate
	-- on stand-offs, a black face with a steel strip, the name in pale gold.
	if closed and closed.plaque == false then
		return
	end
	local spec = cfg.NamePlaque
	-- The world direction along the wall of "right as you face the wall", times the room's side.
	local side = (if alongX then outward else -outward) * (closed and closed.plaqueSide or 1)
	local near = opening.width / 2 + 0.35 + (closed and closed.plaqueOffset or spec.offsetStuds)
	local a0, a1 = opening.centre + side * near, opening.centre + side * (near + spec.widthStuds)
	local lo, hi = math.min(a0, a1), math.max(a0, a1)
	local bottom, top, out = y0 + spec.bottomStuds, y0 + spec.bottomStuds + spec.heightStuds, spec.standOffStuds
	-- Doors_01's NamePlaque (made to NamePlaque's size, 0.37 deep from the wall), or blocks.
	local outDir = if alongX then Vector3.new(0, 0, outward) else Vector3.new(outward, 0, 0)
	local middle = (lo + hi) / 2
	local plaqueAt = if alongX then Vector3.new(middle, bottom, face + outward * 0.185)
		else Vector3.new(face + outward * 0.185, bottom, middle)
	local model = doorPiece(parent, name .. "_Plaque", "NamePlaque", CFrame.lookAt(plaqueAt, plaqueAt + outDir), nil,
		{ Steel = looks.Stainless, Face = looks.SignPanel })
	local plate = model and model:FindFirstChild("NamePlaque_Face", true) :: BasePart?
	if plate == nil then
		if model then
			model:Destroy()
		end
		for index, corner in ipairs({ { lo + 0.2, bottom + 0.2 }, { hi - 0.32, bottom + 0.2 }, { lo + 0.2, top - 0.32 },
			{ hi - 0.32, top - 0.32 } }) do
			slab("Plaque_StandOff_" .. index, corner[1], corner[1] + 0.12, 0, out, corner[2], corner[2] + 0.12, looks.Stainless)
		end
		slab("Plaque_Back", lo, hi, out, out + 0.06, bottom, top, looks.Stainless)
		plate = slab("Plaque", lo + 0.12, hi - 0.12, out + 0.06, out + 0.12, bottom + 0.12, top - 0.12, looks.SignPanel)
		slab("Plaque_Strip", lo + 0.12, hi - 0.12, out + 0.12, out + 0.13, top - 0.42, top - 0.38, looks.Stainless)
	end
	local namePlate = plate :: BasePart
	local gui = Instance.new("SurfaceGui")
	gui.Face = StyledScreen.faceToward(namePlate, outDir)
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 80
	gui.LightInfluence = 0.3
	gui.Parent = namePlate
	local letters = Instance.new("TextLabel")
	letters.AnchorPoint = Vector2.new(0.5, 0.5)
	letters.Position = UDim2.fromScale(0.5, 0.58)
	letters.Size = UDim2.fromScale(0.88, 0.6)
	letters.BackgroundTransparency = 1
	letters.Text = cfg.roomLabel(roomName)
	letters.TextScaled = true
	letters.TextWrapped = true
	letters.TextColor3 = spec.textColour
	letters.FontFace = Font.new("rbxasset://fonts/families/Montserrat.json", Enum.FontWeight.Bold)
	letters.Parent = gui
end

local function buildDoors(model: Model, plan: StarterGymConfig.Footprint)
	local cfg = StarterGymConfig
	local doors = Instance.new("Folder")
	doors.Name = "Doors"
	doors.Parent = model
	-- The entrance: on the lobby side (+Z) of the glass front.
	autoDoor(doors, "EntranceDoor", plan.centreX, plan.floorY, plan.frontZ, 1, cfg.EntranceWidthStuds,
		cfg.EntranceHeightStuds, cfg.EntranceDoorPanelsPerSide, cfg.EntranceOpensFromStuds, nil)
	-- The wide opening into the hall: on the lobby side (-Z) of the front block's glass.
	autoDoor(doors, "HallDoor", plan.centreX, plan.floorY, plan.hallFrontZ - cfg.WallThicknessStuds, -1,
		cfg.LobbyOpeningWidthStuds, cfg.LobbyOpeningHeightStuds, cfg.HallDoorPanelsPerSide, nil, cfg.HallOpensFromStuds)
	-- A real swing door in every room's doorway but the open ones (StarterGymConfig.swingDoorFor).
	local rooms = model:FindFirstChild("Rooms") :: Folder
	local fronts = model:FindFirstChild("Fronts")
	for name in pairs(cfg.SwingDoors) do
		assert(rooms:FindFirstChild("Room_" .. name), "SwingDoors: no room named " .. name)
	end
	for _, room in ipairs(rooms:GetChildren()) do
		local name = string.sub(room.Name, 6)
		local spec = cfg.swingDoorFor(name)
		if spec and room:IsA("BasePart") then
			-- A room with a wall onto the hall has its name plaque on that wall (hallFront), not over the door.
			if fronts and fronts:FindFirstChild("Front_" .. name) then
				spec = table.clone(spec)
				spec.plaque = false
			end
			swingDoor(doors, room, spec)
		end
	end
end

--[[
	STAGE 5: ceilings and lights (StarterGymConfig "Lighting"; the Lighting
	service's own settings are in default.project.json). White ceilings under
	the ground-floor rooms and the balcony, LED bars hanging under the hall's
	steel beams, and one LED panel per room (not the lobby: it has its own
	strips). Returns the number of lights added.
]]
local function buildLights(model: Model, plan: StarterGymConfig.Footprint, corridors: { Corridor }): number
	local cfg = StarterGymConfig
	local looks = cfg.Looks
	local cx, hallHalf = plan.centreX, plan.hallHalfWidth
	local slabBottom = plan.upperSlabBottomY
	local thickness = cfg.CeilingThicknessStuds
	local roofs = model:FindFirstChild("Roofs") :: Folder
	local balcony = model:FindFirstChild("Balcony") :: Folder
	local rooms = model:FindFirstChild("Rooms") :: Folder
	local lights = Instance.new("Folder")
	lights.Name = "Lights"
	lights.Parent = model
	local count = 0
	local function shining(part: BasePart, range: number, brightness: number, angle: number)
		-- The fittings' pieces may be turned, so take the part's own face that looks down.
		surfaceLight(part, StyledScreen.faceToward(part, -Vector3.yAxis), range, brightness, angle)
		count += 1
	end

	-- Under the balcony: a white ceiling instead of the walkway's tiles.
	local frontEdgeZ = plan.hallFrontZ + cfg.BalconyDepthStuds
	local innerHalf = hallHalf - cfg.BalconyDepthStuds
	local soffitLow, soffitHigh = slabBottom - thickness, slabBottom
	box(balcony, "Soffit_Front", Vector3.new(cx - hallHalf, soffitLow, plan.hallFrontZ),
		Vector3.new(cx + hallHalf, soffitHigh, frontEdgeZ), looks.Ceiling)
	box(balcony, "Soffit_Left", Vector3.new(cx + innerHalf, soffitLow, frontEdgeZ),
		Vector3.new(cx + hallHalf, soffitHigh, plan.hallBackZ), looks.Ceiling)
	box(balcony, "Soffit_Right", Vector3.new(cx - hallHalf, soffitLow, frontEdgeZ),
		Vector3.new(cx - innerHalf, soffitHigh, plan.hallBackZ), looks.Ceiling)

	-- The rooms: a white ceiling under each ground-floor room (the upper rooms
	-- already have their plaster Ceiling_*), and an LED panel in its middle.
	local lobbyName = "Room_" .. cfg.Rooms.FrontGround[2]
	local half = cfg.RoomLightPanelStuds / 2
	for _, room in ipairs(rooms:GetChildren()) do
		if room:IsA("BasePart") and room.Name ~= lobbyName then
			local name = string.sub(room.Name, 6) -- without "Room_"
			local low, high = room.Position - room.Size / 2, room.Position + room.Size / 2
			local underside = high.Y
			if room:GetAttribute("Floor") == 1 then
				box(roofs, "Ceiling_Room_" .. name, Vector3.new(low.X, high.Y - thickness, low.Z), high, looks.Ceiling)
				underside = high.Y - thickness
			end
			-- Rooms with their own warm lights (the sauna) get no white panel; a long
			-- zone open to the hall gets a row of them along its length.
			if not cfg.OwnLightRooms[name] then
				local mx, mz = room.Position.X, room.Position.Z
				local spots = { Vector3.new(mx, 0, mz) }
				if cfg.OpenToHall[name] then
					local alongX = room.Size.X > room.Size.Z
					local length = if alongX then room.Size.X else room.Size.Z
					local panels = math.max(1, math.round(length / 14))
					spots = {}
					for k = 1, panels do
						local at = -length / 2 + (k - 0.5) * length / panels
						table.insert(spots, if alongX then Vector3.new(mx + at, 0, mz) else Vector3.new(mx, 0, mz + at))
					end
				end
				for index, spot in ipairs(spots) do
					local panelName = if index == 1 then "RoomLight_" .. name else string.format("RoomLight_%s_%d", name, index)
					-- The Blender ceiling panel (Lights_01), or a glowing block if it did not load.
					local panel = RoomProps.fitting(lights, panelName, "CeilingPanel", "Diffuser",
						CFrame.new(spot.X, underside - 0.12, spot.Z), Vector3.new(2 * half, 0.12, 2 * half))
						or decor(box(lights, panelName, Vector3.new(spot.X - half, underside - 0.1, spot.Z - half),
							Vector3.new(spot.X + half, underside, spot.Z + half), looks.GlowWhite))
					shining(panel, cfg.RoomLightRange, cfg.RoomLightBrightness, 150)
				end
			end
		end
	end

	-- Corridors: small LED panels along the middle, about every 12 studs.
	for index, corridor in ipairs(corridors) do
		local size = corridor.high - corridor.low
		local alongX = size.X > size.Z
		local length = if alongX then size.X else size.Z
		local panels = math.max(1, math.round(length / 12))
		local mid = (corridor.low + corridor.high) / 2
		for k = 1, panels do
			local at = (if alongX then corridor.low.X else corridor.low.Z) + (k - 0.5) * length / panels
			local centre = if alongX then Vector3.new(at, corridor.high.Y, mid.Z) else Vector3.new(mid.X, corridor.high.Y, at)
			local panelHalf = if alongX then Vector3.new(1.5, 0, 1) else Vector3.new(1, 0, 1.5)
			local panelName = string.format("CorridorLight_%d_%d", index, k)
			local panel = RoomProps.fitting(lights, panelName, "CeilingPanel", "Diffuser",
				CFrame.new(centre - Vector3.new(0, 0.12, 0)), Vector3.new(2 * panelHalf.X, 0.12, 2 * panelHalf.Z))
				or decor(box(lights, panelName, centre - panelHalf - Vector3.new(0, 0.1, 0), centre + panelHalf, looks.GlowWhite))
			shining(panel, cfg.RoomLightRange, cfg.RoomLightBrightness, 150)
		end
	end

	-- The rack hall: light bars hanging under every steel beam (StarterGymBuilder
	-- buildRoof's TieBeams), front to back, behind the front balcony.
	local beamBottom = plan.roofY - cfg.RoofBeamDepthStuds
	local barTop = beamBottom - cfg.HallLightDropStuds
	local barBottom = barTop - 0.25
	local width = cfg.HallLightWidthStuds
	local z0, z1 = frontEdgeZ + 2, plan.hallBackZ - 2
	local segments, gap = cfg.HallLightSegmentsPerRow, cfg.HallLightGapStuds
	local segmentLength = ((z1 - z0) - (segments - 1) * gap) / segments
	assert(segmentLength > 2, "the hall's light bars do not fit; use fewer segments or smaller gaps")
	local bayWidth = 2 * hallHalf / cfg.RoofBeamCount
	for index = 1, cfg.RoofBeamCount do
		local x = cx - hallHalf + (index - 0.5) * bayWidth
		for segment = 1, segments do
			local za = z0 + (segment - 1) * (segmentLength + gap)
			local zb = za + segmentLength
			local barName = string.format("HallLight_%d_%d", index, segment)
			-- The Blender LED bar with its cables (Lights_01), stretched to the segment; blocks if it did not load.
			local bar = RoomProps.fitting(lights, barName, "LightBar", "Diffuser", CFrame.new(x, barBottom, (za + zb) / 2),
				Vector3.new(width, beamBottom - barBottom, segmentLength))
			if bar == nil then
				bar = decor(box(lights, barName, Vector3.new(x - width / 2, barBottom, za), Vector3.new(x + width / 2, barTop, zb),
					looks.GlowWhite))
				for cable, z in ipairs({ za + 1, zb - 1 }) do
					decor(box(lights, string.format("HallLight_%d_%d_Cable_%d", index, segment, cable),
						Vector3.new(x - 0.04, barTop, z - 0.04), Vector3.new(x + 0.04, beamBottom, z + 0.04), looks.Stainless))
				end
			end
			shining(bar :: BasePart, cfg.HallLightRange, cfg.HallLightBrightness, 140)
		end
	end

	return count
end

-- Builds the gym into `model` and returns a one-line summary for the Output.
local function buildGym(model: Model): string
	local cfg = StarterGymConfig
	local looks = cfg.Looks
	local plan = cfg.footprint(TrainingStationConfig.GymLayout)
	local t = cfg.WallThicknessStuds
	local cx = plan.centreX
	local hallFrontZ, hallBackZ, frontZ = plan.hallFrontZ, plan.hallBackZ, plan.frontZ
	local hallHalf, outerHalf, lobbyHalf = plan.hallHalfWidth, plan.outerHalfWidth, plan.lobbyHalfWidth
	local floorY, upperY = plan.floorY, plan.upperFloorY
	local upperSlabBottom, roofSlabBottom, roofY = plan.upperSlabBottomY, plan.roofSlabBottomY, plan.roofY
	local floorLow = floorY - cfg.FloorThicknessStuds
	local blockBackZ = hallFrontZ - t -- the front block's inside back face
	local doorWidth, doorHeight = cfg.RoomDoorWidthStuds, cfg.RoomDoorHeightStuds

	local function folder(name: string): Folder
		local f = Instance.new("Folder")
		f.Name = name
		f.Parent = model
		return f
	end
	local floors, roofs, walls, rooms = folder("Floors"), folder("Roofs"), folder("Walls"), folder("Rooms")
	local fronts = folder("Fronts") -- the closed rooms' fronts onto the hall (regions for RoomProps.buildFronts)

	local function door(centre: number, bottom: number): Opening
		return { centre = centre, width = doorWidth, height = doorHeight, bottom = bottom }
	end
	-- A room's doorway: sized for its swing door where it has one.
	local function doorFor(roomName: string, centre: number, bottom: number): Opening
		local spec = cfg.swingDoorFor(roomName)
		if spec then
			return { centre = centre, width = spec.openingWidth, height = spec.openingHeight, bottom = bottom }
		end
		return door(centre, bottom)
	end

	-- ---------------------------------------------------------------- floors and roofs
	-- (HallFloor since 2026-12-02: rubber tiles; HallFinish lays the platforms and aisles on it.)
	box(floors, "Floor_Hall", Vector3.new(cx - hallHalf, floorLow, hallFrontZ), Vector3.new(cx + hallHalf, floorY, hallBackZ),
		looks.HallFloor)
	box(floors, "Floor_Lobby", Vector3.new(cx - lobbyHalf, floorLow, frontZ), Vector3.new(cx + lobbyHalf, floorY, blockBackZ),
		looks.LobbyFloor)
	box(floors, "Floor_FrontLeft", Vector3.new(cx + lobbyHalf, floorLow, frontZ), Vector3.new(cx + outerHalf, floorY, blockBackZ),
		looks.RoomFloor)
	box(floors, "Floor_FrontRight", Vector3.new(cx - outerHalf, floorLow, frontZ), Vector3.new(cx - lobbyHalf, floorY, blockBackZ),
		looks.RoomFloor)
	-- The side blocks: room tiles, but under a room open to the hall (OpenToHall) the
	-- gym's rubber, right up to the hall (no wall stands there).
	local slotDepth = (hallBackZ - hallFrontZ) / 4
	for _, block in ipairs({ { name = "LeftBlock", sign = 1, rooms = cfg.Rooms.LeftGround },
		{ name = "RightBlock", sign = -1, rooms = cfg.Rooms.RightGround } }) do
		local first = 1
		while first <= 4 do
			local open = cfg.OpenToHall[block.rooms[first]] == true
			local last = first
			while last < 4 and (cfg.OpenToHall[block.rooms[last + 1]] == true) == open do
				last += 1
			end
			local inner = cx + block.sign * (hallHalf + (if open then 0 else t))
			local outer = cx + block.sign * outerHalf
			box(floors, string.format("Floor_%s_%d", block.name, first),
				Vector3.new(math.min(inner, outer), floorLow, hallFrontZ + (first - 1) * slotDepth),
				Vector3.new(math.max(inner, outer), floorY, hallFrontZ + last * slotDepth), if open then looks.HallFloor else looks.RoomFloor)
			first = last + 1
		end
	end

	-- The upper floor and the ceiling of each room block. The ceilings reach under the walls
	-- and are hidden under the one pitched roof: no flat roof shows outside.
	-- The upper floor's slab stops at the INSIDE faces of the walls round it (the outer
	-- walls, the slab-edge walls onto the hall and the front block's back wall: they all
	-- pass it at full height, so nothing opens up). Reaching to their outer faces, its
	-- edges lay in the same planes as theirs and showed through them as a flickering band
	-- of tiles round the outside of the gym and along the hall (the whole-map flicker
	-- check, 2026-11-22).
	local blocks = {
		{ name = "LeftBlock", low = Vector2.new(cx + hallHalf, hallFrontZ), high = Vector2.new(cx + outerHalf + t, hallBackZ),
			slabLow = Vector2.new(cx + hallHalf + t, hallFrontZ), slabHigh = Vector2.new(cx + outerHalf, hallBackZ) },
		{ name = "RightBlock", low = Vector2.new(cx - outerHalf - t, hallFrontZ), high = Vector2.new(cx - hallHalf, hallBackZ),
			slabLow = Vector2.new(cx - outerHalf, hallFrontZ), slabHigh = Vector2.new(cx - hallHalf - t, hallBackZ) },
		{ name = "FrontBlock", low = Vector2.new(cx - outerHalf - t, frontZ - t), high = Vector2.new(cx + outerHalf + t, hallFrontZ),
			slabLow = Vector2.new(cx - outerHalf, frontZ), slabHigh = Vector2.new(cx + outerHalf, blockBackZ) },
	}
	for _, block in ipairs(blocks) do
		box(floors, "Slab_" .. block.name, Vector3.new(block.slabLow.X, upperSlabBottom, block.slabLow.Y),
			Vector3.new(block.slabHigh.X, upperY, block.slabHigh.Y), looks.RoomFloor)
		box(roofs, "Ceiling_" .. block.name, Vector3.new(block.low.X, roofSlabBottom, block.low.Y),
			Vector3.new(block.high.X, roofY, block.high.Y), looks.WallPaint)
	end

	-- ---------------------------------------------------------------- outer walls
	local outerMinX, outerMaxX = cx - outerHalf - t, cx + outerHalf + t
	local frontLine = frontZ - t / 2
	-- The front: solid on both sides of the lobby; the lobby has a glass front with the entrance.
	wall(walls, "Wall_Front_Left", true, frontLine, cx + lobbyHalf, outerMaxX, 0, roofY, "Outer", {})
	wall(walls, "Wall_Front_Right", true, frontLine, outerMinX, cx - lobbyHalf, 0, roofY, "Outer", {})
	wall(walls, "Glass_Lobby_Front", true, frontLine, cx - lobbyHalf, cx + lobbyHalf, 0, upperSlabBottom, "Glass", {
		{ centre = cx, width = cfg.EntranceWidthStuds, height = cfg.EntranceHeightStuds, bottom = floorY },
	})
	wall(walls, "Wall_Front_AboveLobby", true, frontLine, cx - lobbyHalf, cx + lobbyHalf, upperSlabBottom, roofY, "Paint", {})
	wall(walls, "Wall_Back", true, hallBackZ + t / 2, outerMinX, outerMaxX, 0, roofY, "Outer", {})
	wall(walls, "Wall_Left", false, cx + outerHalf + t / 2, frontZ, hallBackZ, 0, roofY, "Outer", {})
	wall(walls, "Wall_Right", false, cx - outerHalf - t / 2, frontZ, hallBackZ, 0, roofY, "Outer", {})

	-- The region in front of a themed front (RoomProps.buildFronts): the hall side
	-- of its wall's face, FrontDepthStuds out, with where its door is.
	local function frontRegion(roomName: string, alongX: boolean, face: number, outward: number, faceFrom: number,
		faceTo: number, faceTop: number, opening: Opening)
		local depth = cfg.FrontDepthStuds
		local out = if alongX then Vector3.zAxis * outward else Vector3.xAxis * outward
		local function at(along: number, y: number, off: number): Vector3
			return (if alongX then Vector3.new(along, y, face) else Vector3.new(face, y, along)) + out * off
		end
		local a, b = at(faceFrom, opening.bottom, 0), at(faceTo, faceTop, depth)
		local region = box(fronts, "Front_" .. roomName, a:Min(b), a:Max(b), looks.WallPaint)
		region.Transparency = 1
		region.CanCollide = false
		region.CanQuery = false
		region.CastShadow = false
		region:SetAttribute("Outward", out)
		region:SetAttribute("DoorAt", at(opening.centre, opening.bottom, 0))
		region:SetAttribute("DoorWidth", opening.width)
		region:SetAttribute("DoorTop", opening.height)
	end

	-- One room's stretch of the wall onto the hall (GAME_DESIGN §27, user
	-- 2026-10-26): glass for the shop windows (StarterGymConfig.GlassFrontRooms),
	-- otherwise a solid painted wall with the room's colour and name plaque on its
	-- hall side (hallFront, from `faceFrom` to `faceTo`, up to `faceTop`).
	local function hallStretch(blockName: string, roomName: string, alongX: boolean, line: number, from: number,
		to: number, y0: number, y1: number, opening: Opening, faceFrom: number, faceTo: number, faceTop: number)
		local floorName = if y0 < upperY - 0.5 then "Ground" else "Upper"
		if cfg.GlassFrontRooms[roomName] then
			wall(walls, string.format("Glass_%s_%s_%s", blockName, floorName, roomName), alongX, line, from, to, y0, y1,
				"Glass", { opening })
			return
		end
		wall(walls, string.format("Wall_%s_%s_%s", blockName, floorName, roomName), alongX, line, from, to, y0, y1, "Paint",
			{ opening })
		-- The hall is on the side of the line toward the building's middle.
		local outward = if alongX then 1 else math.sign(cx - line)
		local face = line + outward * t / 2
		hallFront(walls, roomName, alongX, faceFrom, faceTo, face, outward, opening.bottom, faceTop, opening)
		frontRegion(roomName, alongX, face, outward, faceFrom, faceTo, faceTop, opening)
	end

	-- ---------------------------------------------------------------- the side blocks
	local sideDepth = (hallBackZ - hallFrontZ) / 4
	local corridors: { Corridor } = {} -- the spa wing's corridor (it is not a room)
	local function sideBlock(sideName: string, sign: number, groundNames: { string }, upperNames: { string })
		local glassLine = cx + sign * (hallHalf + t / 2)
		local innerX, outerX = cx + sign * (hallHalf + t), cx + sign * outerHalf
		local minX, maxX = math.min(innerX, outerX), math.max(innerX, outerX)
		-- One floor's rooms. A name repeated in neighbouring places is one room
		-- across them, with its door in the middle, and its own stretch of the
		-- wall onto the hall (wall from y0 to y1, its hall side up to faceTop).
		--[[
			The Recovery & Spa wing (StarterGymConfig.SpaWing) from z0 to z1 on
			one floor: the reception across the block at the front end, with the
			wing's one door onto the hall (its hall stretch is the whole wing's);
			behind it a corridor along the hall wall, and the rooms off it, each
			with its door in the corridor wall.
		]]
		local function spaWing(floorNumber: number, z0: number, z1: number, y0: number, y1: number, wallLow: number,
			faceFrom: number, faceTo: number, faceTop: number)
			local wing = cfg.SpaWing
			local zBack = z0 + wing.receptionDepthStuds -- the reception's back wall
			local zc = (z0 + zBack) / 2
			room(rooms, wing.reception, floorNumber, Vector3.new(minX, y0, z0), Vector3.new(maxX, y1, zBack),
				Vector3.new(glassLine, y0 + doorHeight / 2, zc), false)
			hallStretch(sideName, wing.reception, false, glassLine, z0, z1, wallLow, y1, doorFor(wing.reception, zc, y0),
				faceFrom, faceTo, faceTop)
			local corridorLine = innerX + sign * wing.corridorWidthStuds
			local roomInner, wallInner = corridorLine, corridorLine + sign * t / 2
			local doors: { Opening } = {}
			local z = zBack
			for index, wingRoom in ipairs(wing.rooms) do
				local zEnd = if index == #wing.rooms then z1 else z + (wingRoom.lengthStuds :: number)
				local mid = (z + zEnd) / 2
				room(rooms, wingRoom.name, floorNumber, Vector3.new(math.min(roomInner, outerX), y0, z),
					Vector3.new(math.max(roomInner, outerX), y1, zEnd), Vector3.new(corridorLine, y0 + doorHeight / 2, mid),
					false)
				table.insert(doors, doorFor(wingRoom.name, mid, y0))
				-- Its front wall (the reception's back wall for the first room), from the corridor wall out.
				wall(walls, string.format("Wall_SpaWing_Across_%d", index), true, z, math.min(wallInner, outerX),
					math.max(wallInner, outerX), y0, y1, "Paint", {})
				z = zEnd
			end
			wall(walls, "Wall_SpaWing_Corridor", false, corridorLine, zBack - t / 2, z1, y0, y1, "Paint", doors)
			-- The corridor's finish, like the spa rooms (decoration): the light wood
			-- floor and warm limewash on both long walls (holes for the doors) and
			-- on the end wall. 0.06 thick on both sides (a thinner layer can shimmer
			-- down the 70-stud corridor, 2026-11-22); the rooms' doors put their name
			-- plaques that much further out (the room's DoorFaceLining, swingDoor).
			local LINING = 0.06
			for _, wingRoom in ipairs(wing.rooms) do
				local roomPart = rooms:FindFirstChild("Room_" .. wingRoom.name)
				if roomPart then
					roomPart:SetAttribute("DoorFaceLining", LINING)
				end
			end
			local looks = cfg.Looks
			local hallFace, roomFace = innerX, corridorLine - sign * t / 2
			local function lining(name: string, x: number, from: number, to: number, thickness: number)
				local x0, x1 = math.min(x, x + sign * thickness), math.max(x, x + sign * thickness)
				decor(box(walls, name, Vector3.new(x0, y0 + 0.06, from), Vector3.new(x1, y1, to), looks.MassageWall))
			end
			decor(box(walls, "SpaWing_Corridor_Floor", Vector3.new(math.min(hallFace, roomFace), y0, zBack),
				Vector3.new(math.max(hallFace, roomFace), y0 + 0.06, z1), looks.MassageFloor))
			lining("SpaWing_Corridor_HallSide", hallFace, zBack, z1, 0.06)
			local cursor, piece = zBack + t / 2, 0
			for _, opening in ipairs(doors) do
				piece += 1
				local a, b = opening.centre - opening.width / 2, opening.centre + opening.width / 2
				lining("SpaWing_Corridor_RoomSide_" .. piece, roomFace - sign * LINING, cursor, a, LINING)
				decor(box(walls, "SpaWing_Corridor_OverDoor_" .. piece,
					Vector3.new(math.min(roomFace, roomFace - sign * LINING), opening.bottom + opening.height, a),
					Vector3.new(math.max(roomFace, roomFace - sign * LINING), y1, b), looks.MassageWall))
				cursor = b
			end
			lining("SpaWing_Corridor_RoomSide_End", roomFace - sign * LINING, cursor, z1, LINING)
			decor(box(walls, "SpaWing_Corridor_EndWall", Vector3.new(math.min(hallFace, roomFace), y0 + 0.06, z1 - 0.06),
				Vector3.new(math.max(hallFace, roomFace), y1, z1), looks.MassageWall))
			table.insert(corridors, {
				low = Vector3.new(math.min(innerX, corridorLine), y0, zBack),
				high = Vector3.new(math.max(innerX, corridorLine), y1, z1),
			})
		end

		-- A zone open to the hall (StarterGymConfig.OpenToHall) from z0 to z1: its
		-- region (its "door" is the middle of the open side) and steel columns
		-- along the hall's edge under the floor above, each with a yellow safety
		-- band at the bottom; no wall, no door.
		local function openZone(name: string, floorNumber: number, z0: number, z1: number, y0: number, y1: number)
			room(rooms, name, floorNumber, Vector3.new(minX, y0, z0), Vector3.new(maxX, y1, z1),
				Vector3.new(glassLine, y0 + doorHeight / 2, (z0 + z1) / 2), false)
			local bays = math.max(1, math.round((z1 - z0) / cfg.OpenZoneColumnSpacingStuds))
			if bays % 2 == 0 then
				bays += 1 -- an odd number of bays: no column in the middle (the zone's "door")
			end
			local half = cfg.OpenZoneColumnStuds / 2
			for k = 1, bays - 1 do
				local z = z0 + k * (z1 - z0) / bays
				box(walls, string.format("Column_%s_%d", name, k), Vector3.new(glassLine - half, y0, z - half),
					Vector3.new(glassLine + half, y1, z + half), cfg.Looks.SteelBeam)
				-- (0.05 proud of the column: seen from right across the hall, a thinner band can shimmer.)
				decor(box(walls, string.format("Column_%s_%d_Band", name, k), Vector3.new(glassLine - half - 0.05, y0, z - half - 0.05),
					Vector3.new(glassLine + half + 0.05, y0 + 1.2, z + half + 0.05), cfg.Looks.PlateYellow))
			end
		end

		local function floorRooms(names: { string }, floorNumber: number, y0: number, y1: number, wallLow: number,
			faceTop: number)
			local first = 1
			while first <= 4 do
				local last = first
				while last < 4 and names[last + 1] == names[first] do
					last += 1
				end
				local z0, z1 = hallFrontZ + (first - 1) * sideDepth, hallFrontZ + last * sideDepth
				local zc = (z0 + z1) / 2
				-- The hall side stays off the front block's own (first room) and the back wall (last).
				local faceFrom, faceTo = if first == 1 then z0 + 0.5 else z0, if last == 4 then z1 - 0.05 else z1
				if names[first] == cfg.SpaWing.name then
					spaWing(floorNumber, z0, z1, y0, y1, wallLow, faceFrom, faceTo, faceTop)
				elseif cfg.OpenToHall[names[first]] then
					openZone(names[first], floorNumber, z0, z1, y0, y1)
				else
					room(rooms, names[first], floorNumber, Vector3.new(minX, y0, z0), Vector3.new(maxX, y1, z1),
						Vector3.new(glassLine, y0 + doorHeight / 2, zc), false)
					hallStretch(sideName, names[first], false, glassLine, z0, z1, wallLow, y1, doorFor(names[first], zc, y0),
						faceFrom, faceTo, faceTop)
				end
				first = last + 1
			end
		end
		local soffit = upperSlabBottom - cfg.CeilingThicknessStuds -- under the balcony
		floorRooms(groundNames, 1, floorY, upperSlabBottom, 0, soffit)
		floorRooms(upperNames, 2, upperY, roofSlabBottom, upperY, roofSlabBottom)
		-- Between two rooms: through both floors, or only on the floor where they are different rooms.
		for index = 1, 3 do
			local splitGround = groundNames[index] ~= groundNames[index + 1]
			local splitUpper = upperNames[index] ~= upperNames[index + 1]
			local y0 = if splitGround then 0 else upperY
			local y1 = if splitUpper then roofY else upperSlabBottom
			if splitGround or splitUpper then
				wall(walls, string.format("Wall_%s_Divider_%d", sideName, index), true, hallFrontZ + index * sideDepth,
					minX, maxX, y0, y1, "Paint", {})
			end
		end
		-- Onto the hall, between the rooms' stretches: the slab edge and the roof edge.
		wall(walls, "Wall_" .. sideName .. "_SlabEdge", false, glassLine, hallFrontZ, hallBackZ, upperSlabBottom, upperY, "Paint", {})
		wall(walls, "Wall_" .. sideName .. "_RoofEdge", false, glassLine, hallFrontZ, hallBackZ, roofSlabBottom, roofY, "Paint", {})
	end
	sideBlock("LeftBlock", 1, cfg.Rooms.LeftGround, cfg.Rooms.LeftUpper)
	sideBlock("RightBlock", -1, cfg.Rooms.RightGround, cfg.Rooms.RightUpper)
	-- The records wall: a front region over the hall's back wall (no door), for RoomProps.
	frontRegion(cfg.RecordsWall.name, true, hallBackZ, -1, cx - hallHalf, cx + hallHalf, floorY + cfg.RecordsWall.heightStuds,
		{ centre = cx, width = 0, height = 0, bottom = floorY })

	-- ---------------------------------------------------------------- the front block
	local frontGlassLine = hallFrontZ - t / 2
	local middleZ = (frontZ + blockBackZ) / 2
	-- Ground floor, left to right as you walk in (+X to -X): lockers, lobby, cafe.
	local lockersCentre = cx + (lobbyHalf + hallHalf) / 2
	local frontGround = cfg.Rooms.FrontGround
	local groundSpans = {
		{ name = frontGround[1], x0 = cx + lobbyHalf, x1 = cx + hallHalf },
		{ name = frontGround[2], x0 = cx - lobbyHalf, x1 = cx + lobbyHalf },
		{ name = frontGround[3], x0 = cx - hallHalf, x1 = cx - lobbyHalf },
	}
	local frontGroundOpenings: { Opening } = {
		doorFor(frontGround[1], lockersCentre, floorY),
		{ centre = cx, width = cfg.LobbyOpeningWidthStuds, height = cfg.LobbyOpeningHeightStuds, bottom = floorY },
		doorFor(frontGround[3], 2 * cx - lockersCentre, floorY),
	}
	-- Each room's door is in the middle of its stretch of glass (the lobby's is its wide opening).
	for _, span in ipairs(groundSpans) do
		local centre = (span.x0 + span.x1) / 2
		room(rooms, span.name, 1, Vector3.new(span.x0, floorY, frontZ), Vector3.new(span.x1, upperSlabBottom, blockBackZ),
			Vector3.new(centre, floorY + doorHeight / 2, frontGlassLine), true)
	end
	-- Upper floor: three equal rooms across the hall's width.
	local third = 2 * hallHalf / 3
	local frontUpper = cfg.Rooms.FrontUpper
	local upperOpenings: { Opening } = {}
	for index = 1, 3 do
		local x1 = cx + hallHalf - (index - 1) * third
		local x0 = x1 - third
		local centre = (x0 + x1) / 2
		table.insert(upperOpenings, doorFor(frontUpper[index], centre, upperY))
		room(rooms, frontUpper[index], 2, Vector3.new(x0, upperY, frontZ), Vector3.new(x1, roofSlabBottom, blockBackZ),
			Vector3.new(centre, upperY + doorHeight / 2, frontGlassLine), true)
		if index < 3 then
			wall(walls, string.format("Wall_FrontUpper_Divider_%d", index), false, x0, frontZ, blockBackZ,
				upperY, roofSlabBottom, "Paint", {})
		end
	end
	-- The front onto the hall, a stretch per room (it also closes the corners
	-- where the side walls meet it): the lobby's glass with its wide opening,
	-- the other rooms glass or closed (hallStretch). The rooms' hall sides stay
	-- inside the hall's width.
	local glassMinX, glassMaxX = cx - hallHalf - t, cx + hallHalf + t
	local soffit = upperSlabBottom - cfg.CeilingThicknessStuds -- under the balcony
	local frontStretches = {
		{ name = frontGround[1], x0 = cx + lobbyHalf, x1 = glassMaxX, opening = frontGroundOpenings[1] },
		{ name = frontGround[3], x0 = glassMinX, x1 = cx - lobbyHalf, opening = frontGroundOpenings[3] },
	}
	wall(walls, "Glass_FrontBlock_Ground_" .. frontGround[2], true, frontGlassLine, cx - lobbyHalf, cx + lobbyHalf, 0,
		upperSlabBottom, "Glass", { frontGroundOpenings[2] })
	for _, stretch in ipairs(frontStretches) do
		hallStretch("FrontBlock", stretch.name, true, frontGlassLine, stretch.x0, stretch.x1, 0, upperSlabBottom,
			stretch.opening, math.max(stretch.x0, cx - hallHalf) + 0.05, math.min(stretch.x1, cx + hallHalf) - 0.05, soffit)
	end
	for index = 1, 3 do
		local x1 = if index == 1 then glassMaxX else cx + hallHalf - (index - 1) * third
		local x0 = if index == 3 then glassMinX else cx + hallHalf - index * third
		hallStretch("FrontBlock", frontUpper[index], true, frontGlassLine, x0, x1, upperY, roofSlabBottom,
			upperOpenings[index], math.max(x0, cx - hallHalf) + 0.05, math.min(x1, cx + hallHalf) - 0.05, roofSlabBottom)
	end
	wall(walls, "Wall_FrontBlock_SlabEdge", true, frontGlassLine, glassMinX, glassMaxX, upperSlabBottom, upperY, "Paint", {})
	wall(walls, "Wall_FrontBlock_RoofEdge", true, frontGlassLine, glassMinX, glassMaxX, roofSlabBottom, roofY, "Paint", {})
	-- Behind the corner rooms: a plain wall to the side blocks' front rooms.
	wall(walls, "Wall_FrontBlock_BackLeft", true, frontGlassLine, glassMaxX, cx + outerHalf, 0, roofY, "Paint", {})
	wall(walls, "Wall_FrontBlock_BackRight", true, frontGlassLine, cx - outerHalf, glassMinX, 0, roofY, "Paint", {})
	-- The lobby's side walls (ground floor).
	wall(walls, "Wall_Lobby_Left", false, cx + lobbyHalf, frontZ, blockBackZ, 0, upperSlabBottom, "Paint", {})
	wall(walls, "Wall_Lobby_Right", false, cx - lobbyHalf, frontZ, blockBackZ, 0, upperSlabBottom, "Paint", {})

	-- The corner rooms, both floors: a door into the next front room.
	local corners = {
		{ sign = 1, ground = cfg.Rooms.CornerGround.Left, upper = cfg.Rooms.CornerUpper.Left, label = "Left" },
		{ sign = -1, ground = cfg.Rooms.CornerGround.Right, upper = cfg.Rooms.CornerUpper.Right, label = "Right" },
	}
	for _, corner in ipairs(corners) do
		local dividerX = cx + corner.sign * (hallHalf + t / 2)
		local innerX, outerX = cx + corner.sign * (hallHalf + t), cx + corner.sign * outerHalf
		local minX, maxX = math.min(innerX, outerX), math.max(innerX, outerX)
		wall(walls, "Wall_Corner" .. corner.label, false, dividerX, frontZ, blockBackZ, 0, roofY, "Paint", {
			doorFor(corner.ground, middleZ - doorWidth, floorY),
			doorFor(corner.upper, middleZ + doorWidth, upperY),
		})
		room(rooms, corner.ground, 1, Vector3.new(minX, floorY, frontZ), Vector3.new(maxX, upperSlabBottom, blockBackZ),
			Vector3.new(dividerX, floorY + doorHeight / 2, middleZ - doorWidth), false)
		room(rooms, corner.upper, 2, Vector3.new(minX, upperY, frontZ), Vector3.new(maxX, roofSlabBottom, blockBackZ),
			Vector3.new(dividerX, upperY + doorHeight / 2, middleZ + doorWidth), false)
	end

	-- ---------------------------------------------------------------- the strongman shed
	-- Its own building beside the gym (StarterGymConfig.StrongmanShed; GAME_DESIGN
	-- §27, user 2026-10-26), its front level with the gym's front: rubber floor;
	-- walls of weathered timber along the bottom and dark corrugated steel above;
	-- gable ends front and back under a pitched corrugated roof; steel trusses
	-- with hanging lamps; a big roller door, always rolled up, with the sign over
	-- it; and its region "Shed_<name>" (like a room's: RoomProps furnishes it
	-- from the door).
	-- (Not built since campus master plan v4: StrongmanShed.enabled = false; strongman is on the beach.)
	if cfg.StrongmanShed.enabled ~= false then
	local shedCfg = cfg.StrongmanShed
	local shedName = shedCfg.name
	local shed = folder("Shed")
	local nearX = cx + shedCfg.side * (outerHalf + t + shedCfg.gapStuds) -- its side nearest the gym
	local farX = nearX + shedCfg.side * shedCfg.widthStuds
	local shedX0, shedX1 = math.min(nearX, farX), math.max(nearX, farX)
	local shedZ0, shedZ1 = frontZ - t, frontZ - t + shedCfg.depthStuds
	local shedX = (shedX0 + shedX1) / 2
	local wallTop = floorY + shedCfg.wallHeightStuds
	local bandTop = floorY + shedCfg.timberBandStuds
	local doorHalf = shedCfg.doorWidthStuds / 2
	local doorTop = floorY + shedCfg.doorHeightStuds
	box(floors, "Floor_Shed", Vector3.new(shedX0, floorLow, shedZ0), Vector3.new(shedX1, floorY, shedZ1), looks.RecoveryFloor)
	-- A wall piece: weathered timber below the band's top, corrugated steel above.
	local function cladding(name: string, low: Vector3, high: Vector3)
		if low.Y < bandTop then
			box(shed, name .. "_Timber", low, Vector3.new(high.X, math.min(high.Y, bandTop), high.Z), looks.StrongmanTimber)
		end
		if high.Y > bandTop then
			box(shed, name .. "_Steel", Vector3.new(low.X, math.max(low.Y, bandTop), low.Z), high, looks.ShedSteel)
		end
	end
	cladding("Wall_Left", Vector3.new(shedX1 - t, floorY, shedZ0), Vector3.new(shedX1, wallTop, shedZ1))
	cladding("Wall_Right", Vector3.new(shedX0, floorY, shedZ0), Vector3.new(shedX0 + t, wallTop, shedZ1))
	cladding("Wall_Back", Vector3.new(shedX0 + t, floorY, shedZ1 - t), Vector3.new(shedX1 - t, wallTop, shedZ1))
	cladding("Wall_Front_1", Vector3.new(shedX0 + t, floorY, shedZ0), Vector3.new(shedX - doorHalf, wallTop, shedZ0 + t))
	cladding("Wall_Front_2", Vector3.new(shedX + doorHalf, floorY, shedZ0), Vector3.new(shedX1 - t, wallTop, shedZ0 + t))
	cladding("Wall_Front_OverDoor", Vector3.new(shedX - doorHalf, doorTop, shedZ0), Vector3.new(shedX + doorHalf, wallTop, shedZ0 + t))
	-- The gable ends (two wedges each, tall at the ridge) and the roof's two slopes.
	local half, rise = (shedX1 - shedX0) / 2, shedCfg.roofRiseStuds
	for _, gable in ipairs({ { name = "Front", z = shedZ0 + t / 2 }, { name = "Back", z = shedZ1 - t / 2 } }) do
		for index, edge in ipairs({ shedX0, shedX1 }) do
			local toward = math.sign(shedX - edge)
			local centre = Vector3.new((edge + shedX) / 2, wallTop + rise / 2, gable.z)
			placed(shed, string.format("Gable_%s_%d", gable.name, index), Vector3.new(t, rise, half),
				CFrame.fromMatrix(centre, Vector3.new(0, 0, -toward), Vector3.yAxis), looks.ShedSteel, "WedgePart")
		end
	end
	local slope = math.sqrt(half * half + rise * rise)
	local angle = math.atan2(rise, half)
	local over = shedCfg.roofOverhangStuds
	local roofThick = 0.6
	for index, sign in ipairs({ -1, 1 }) do
		-- From the ridge down to the eave on this side, plus the overhang past the eave.
		local along = Vector3.new(sign * math.cos(angle), -math.sin(angle), 0)
		local normal = Vector3.new(sign * math.sin(angle), math.cos(angle), 0)
		local ridge = Vector3.new(shedX, wallTop + rise, (shedZ0 + shedZ1) / 2)
		local centre = ridge + along * ((slope + over) / 2) + normal * (roofThick / 2)
		placed(shed, "Roof_Slope_" .. index, Vector3.new(slope + over, roofThick, shedCfg.depthStuds + 2 * over),
			CFrame.fromMatrix(centre, along, normal), looks.ShedSteel)
	end
	box(shed, "Roof_Ridge", Vector3.new(shedX - 0.5, wallTop + rise, shedZ0 - over), Vector3.new(shedX + 0.5, wallTop + rise + 0.8,
		shedZ1 + over), looks.SteelBeam)
	-- Steel trusses across the inside, a ridge beam, and two lamps hanging under each truss.
	local trusses = math.floor((shedCfg.depthStuds - 2) / shedCfg.trussSpacingStuds)
	for k = 1, trusses do
		local z = shedZ0 + (k - 0.5) * (shedCfg.depthStuds / trusses)
		steelOver(box(shed, "Truss_" .. k .. "_Tie", Vector3.new(shedX0 + t, wallTop - 0.6, z - 0.3),
			Vector3.new(shedX1 - t, wallTop, z + 0.3), looks.SteelBeam), "SteelBeam", looks.SteelBeam)
		steelOver(box(shed, "Truss_" .. k .. "_Post", Vector3.new(shedX - 0.3, wallTop, z - 0.3),
			Vector3.new(shedX + 0.3, wallTop + rise - 0.3, z + 0.3), looks.SteelBeam), "SteelBeam", looks.SteelBeam)
		for index, offset in ipairs({ -half / 2, half / 2 }) do
			local x = shedX + offset
			local id = string.format("Lamp_%d_%d", k, index)
			-- The Blender dome lamp on its cable (Lights_01), or blocks if it did not load.
			local lens = RoomProps.fitting(shed, id .. "_Lens", "HighBayLamp", "Lens", CFrame.new(x, wallTop - 3.7, z))
			if lens == nil then
				decor(box(shed, id .. "_Cable", Vector3.new(x - 0.05, wallTop - 3, z - 0.05), Vector3.new(x + 0.05, wallTop - 0.6,
					z + 0.05), looks.Gadget))
				decor(box(shed, id .. "_Shade", Vector3.new(x - 1, wallTop - 3.6, z - 1), Vector3.new(x + 1, wallTop - 3, z + 1),
					looks.Gadget))
				lens = decor(box(shed, id .. "_Lens", Vector3.new(x - 0.8, wallTop - 3.7, z - 0.8), Vector3.new(x + 0.8,
					wallTop - 3.6, z + 0.8), looks.GlowWhite))
			end
			local glow = lens :: BasePart
			surfaceLight(glow, StyledScreen.faceToward(glow, -Vector3.yAxis), 28, 1.3, 120)
		end
	end
	steelOver(box(shed, "Ridge_Beam", Vector3.new(shedX - 0.3, wallTop + rise - 0.9, shedZ0 + t),
		Vector3.new(shedX + 0.3, wallTop + rise - 0.3, shedZ1 - t), looks.SteelBeam), "SteelBeam", looks.SteelBeam)
	-- The roller door: a steel frame outside, guide rails and the rolled-up shutter's drum inside,
	-- its bottom edge just showing at the top of the opening.
	for index, sign in ipairs({ -1, 1 }) do
		local x = shedX + sign * (doorHalf + 0.25)
		box(shed, "Door_Frame_" .. index, Vector3.new(x - 0.25, floorY, shedZ0 - 0.3), Vector3.new(x + 0.25, doorTop + 0.5, shedZ0),
			looks.SteelBeam)
		local rail = shedX + sign * (doorHalf - 0.2)
		decor(box(shed, "Door_Rail_" .. index, Vector3.new(rail - 0.2, floorY, shedZ0 + t), Vector3.new(rail + 0.2, doorTop + 0.2,
			shedZ0 + t + 0.4), looks.SteelBeam))
	end
	box(shed, "Door_Frame_Top", Vector3.new(shedX - doorHalf - 0.5, doorTop, shedZ0 - 0.3), Vector3.new(shedX + doorHalf + 0.5,
		doorTop + 0.5, shedZ0), looks.SteelBeam)
	box(shed, "Door_Drum", Vector3.new(shedX - doorHalf, doorTop + 0.1, shedZ0 + t), Vector3.new(shedX + doorHalf, doorTop + 1.8,
		shedZ0 + t + 1.6), looks.ShedShutter)
	decor(box(shed, "Door_ShutterEdge", Vector3.new(shedX - doorHalf + 0.1, doorTop - 0.5, shedZ0 + 0.35),
		Vector3.new(shedX + doorHalf - 0.1, doorTop, shedZ0 + 0.65), looks.ShedShutter))
	decor(box(shed, "Door_ShutterBar", Vector3.new(shedX - doorHalf + 0.1, doorTop - 0.65, shedZ0 + 0.3),
		Vector3.new(shedX + doorHalf - 0.1, doorTop - 0.5, shedZ0 + 0.7), looks.SteelBeam))
	-- No sign over the door (user, 2026-10-27: the plain STRONGMAN lettering looked bland).
	-- Its region: the inside, from the walls in, as high as the walls (like a room's).
	local shedRegion = box(shed, "Shed_" .. shedName, Vector3.new(shedX0 + t, floorY, shedZ0 + t),
		Vector3.new(shedX1 - t, wallTop, shedZ1 - t), looks.WallPaint)
	shedRegion.Transparency = 1
	shedRegion.CanCollide = false
	shedRegion.CanQuery = false
	shedRegion.CastShadow = false
	shedRegion:SetAttribute("Floor", 1)
	shedRegion:SetAttribute("DoorCentre", Vector3.new(shedX, floorY + doorHeight / 2, shedZ0 + t / 2))
	shedRegion:SetAttribute("DoorAlongX", true)
	end

	local skylights = buildRoof(roofs, plan)
	local steps = buildBalconyAndStairs(model, plan)
	buildReception(model, plan)
	buildDoors(model, plan)
	local lights = buildLights(model, plan, corridors)
	local furnished = RoomProps.build(model)
	local themed = RoomProps.buildFronts(model)
	-- The main hall's finish (platforms, aisles, back-wall brick): after the fronts, as it goes round the records board.
	print("[StarterGymBuilder] hall finish: " .. HallFinish.build(model, plan))
	print("[StarterGymBuilder] lobby finish: " .. LobbyFinish.build(model, plan))
	print("[StarterGymBuilder] outdoor finish: " .. OutdoorFinish.build(model, plan))
	-- The gym's new high-tech outside (a skin: walls, entrance, roof; StarterGymConfig.GymExterior).
	print("[StarterGymBuilder] gym exterior: " .. GymExterior.build(model))
	-- The ring road, parking, beach and sea round the campus (CampusConfig.Ground; campus master plan v2).
	print("[StarterGymBuilder] campus ground: " .. CampusGround.build())
	-- The campus outside: street furniture, flower beds, hedges and trees (CampusConfig).
	print("[StarterGymBuilder] campus dressing: " .. CampusDressing.build())
	-- The Community Center on the Trading market slab (CommunityCentreConfig; after the dressing: its trees use it).
	print("[StarterGymBuilder] community centre: " .. CommunityCentre.build())
	-- The Champions Walk on the plaza (a podium and a board per weight class; CampusConfig.ChampionsWalk).
	print("[StarterGymBuilder] champions walk: " .. ChampionsWalk.build())

	for name, value in pairs({
		HallMin = Vector3.new(cx - hallHalf, floorY, hallFrontZ),
		HallMax = Vector3.new(cx + hallHalf, floorY, hallBackZ),
		LobbyMin = Vector3.new(cx - lobbyHalf, floorY, frontZ),
		LobbyMax = Vector3.new(cx + lobbyHalf, floorY, blockBackZ),
	}) do
		model:SetAttribute(name, value)
	end
	return string.format(
		"hall X %.1f..%.1f, Z %.1f..%.1f; building X %.1f..%.1f, Z %.1f..%.1f; %d wall parts, %d rooms, roof with %d skylights, 2 glass staircases of %d steps, %d room and hall lights, %d rooms furnished, %d themed fronts",
		cx - hallHalf, cx + hallHalf, hallFrontZ, hallBackZ, outerMinX, outerMaxX, frontZ - t, hallBackZ + t,
		#walls:GetChildren(), #rooms:GetChildren(), skylights, steps, lights, furnished, themed)
end

--[[
	Builds Workspace.StarterGym. Call once from the server entry point; later
	calls (or an existing StarterGym) leave everything as it is.
]]
function StarterGymBuilder.build(): Model?
	if built then
		warn("[StarterGymBuilder] build() was called again; ignored")
		return nil
	end
	built = true

	if Workspace:FindFirstChild(MODEL_NAME) ~= nil then
		warn("[StarterGymBuilder] Workspace." .. MODEL_NAME .. " already exists; nothing built, nothing changed")
		return nil
	end
	if TrainingStationConfig.GymLayout.facingDegrees ~= 0 then
		warn("[StarterGymBuilder] the gym only fits racks at facingDegrees 0 (entrance at -Z); nothing built")
		return nil
	end

	local model = Instance.new("Model")
	model.Name = MODEL_NAME
	-- xpcall with a traceback, so a failure says exactly which line went wrong.
	local ok, result = xpcall(buildGym, debug.traceback, model)
	if not ok then
		model:Destroy()
		warn("[StarterGymBuilder] gym NOT built: " .. tostring(result))
		return nil
	end
	-- Parented only once complete, so nobody ever sees half a gym.
	model.Parent = Workspace
	print("[StarterGymBuilder] built: " .. result)
	return model
end

return StarterGymBuilder
