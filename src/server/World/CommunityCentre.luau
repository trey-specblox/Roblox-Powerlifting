--!strict
--[[
	CommunityCentre
	Server / World

	Builds the campus Community Center in the middle of the circle (campus stage 3, 2026-12-03, GAME_DESIGN 44.6;
	CommunityCentreConfig has the user's brief and the performance numbers). StarterGymBuilder calls build() after
	CampusDressing. In Workspace.CommunityCentre:

	  - the building (CommCentre_02: ONE big glass hall), turned to face the plaza
	  - its furniture from CommunityCentreLayout (the list the approved Blender pictures were made from): the media wall
	    over the Hall of Fame's balcony, the hanging screen cube, desk, map totem, display cases, banners and zone signs
	    in the atrium; 14 trading booths (west); sofas, photo wall and juice bar (east); the bronze plate sculptures in
	    the ring benches under the Hall of Fame (no indoor trees); upstairs THE HALL OF FAME (photo walls, statue
	    plinths, trophy cases) and the galleries' sofas
	  - hidden collision: the walls (the glass too; the doors stay open), the floors (the U-shaped upper floor and the
	    stairs' landings), the stairs' flights as walkable slopes, the balconies' guards, the columns, the furniture;
	    seats (booth stools, sofas, bar stools, ring benches), shrubs in the planters
	  - 14 warm lights (no shadows), live writing on the screens in the Community Center's own style (CentreStyle: the
	    media wall and the cube take turns between a welcome page and how many lifters are online), the map totem's
	    directions (the Hall of Fame's frames and plinths have modelled placeholders, no screens)
	  - meet trophies and medals in the display cases, a champion's trophy on each statue plinth (until its statue)
	  - its floating name over the roof (CentreStyle's warm civic style).

	Visual only: no game state, nothing a player can change. The trading system itself is a later job.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local Config = require(ConfigFolder:WaitForChild("CommunityCentreConfig"))
local Layout = require(ConfigFolder:WaitForChild("CommunityCentreLayout"))
local RoomProps = require(script.Parent:WaitForChild("RoomProps"))
local StyledScreen = require(script.Parent:WaitForChild("StyledScreen")) -- (faceToward)
local CentreStyle = require(script.Parent:WaitForChild("CentreStyle"))
local CampusDressing = require(script.Parent:WaitForChild("CampusDressing"))
local Trophies = require(script.Parent.Parent:WaitForChild("Meet"):WaitForChild("Trophies"))

type Item = Layout.Item

local CommunityCentre = {}

local O = Config.Origin

-- ---------------------------------------------------------------------------------------------- building space

-- A building point (x across, y from the front wall back, z up) in the game: the building faces the plaza (north).
local function world(x: number, y: number, z: number): Vector3
	return Vector3.new(O.X + x, O.Y + z, O.Z - y)
end

-- A building-space direction in the game (flat).
local function worldDir(v: Vector2): Vector3
	return Vector3.new(v.X, 0, -v.Y)
end

-- The turn of an item set at `yaw` degrees in building space (0 = its front toward the entrance).
local function turn(yaw: number): CFrame
	return CFrame.Angles(0, math.rad(180 + yaw), 0)
end

-- `v` turned `yaw` degrees in building space (counter-clockwise seen from above, as in Blender).
local function rotate(v: Vector2, yaw: number): Vector2
	local c, s = math.cos(math.rad(yaw)), math.sin(math.rad(yaw))
	return Vector2.new(v.X * c - v.Y * s, v.X * s + v.Y * c)
end

-- A point of `entry`'s own space (from the point the item was built round, before its yaw) in building space.
local function itemPoint(entry: Item, x: number, y: number): Vector2
	local centre = Config.ItemCentre[entry.item] or Vector2.zero
	return Vector2.new(entry.x, entry.y) - rotate(centre, entry.yaw) + rotate(Vector2.new(x, y), entry.yaw)
end

-- ---------------------------------------------------------------------------------------------- parts

local function hidden(parent: Instance, name: string, className: string?): BasePart
	local part = Instance.new(className or "Part") :: BasePart
	part.Name = name
	part.Anchored = true
	part.Transparency = 1
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local blockCount = 0

-- An invisible solid box, or an upright cylinder of diameter size.X (size.Y high).
local function block(parent: Instance, name: string, centre: Vector3, size: Vector3, rotation: CFrame?, round: boolean?)
	local part = hidden(parent, name)
	if round then
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(size.Y, size.X, size.X) -- a cylinder's axis is its X
		part.CFrame = CFrame.new(centre) * CFrame.Angles(0, 0, math.pi / 2)
	else
		part.Size = size
		part.CFrame = CFrame.new(centre) * (rotation or CFrame.identity)
	end
	blockCount += 1
end

local seatCount = 0

-- A seat whose top is at `top` (game y) at building point (x, y), the sitter facing along `face` (building space).
local function seat(parent: Instance, x: number, y: number, top: number, face: Vector2)
	local s = hidden(parent, "CentreSeat", "Seat") :: Seat
	s.CanCollide = false
	s.CanTouch = true -- (a seat sits whoever touches it)
	s.Size = Vector3.new(2, 0.4, 2)
	local at = world(x, y, top - 0.2)
	s.CFrame = CFrame.lookAt(at, at + worldDir(face))
	seatCount += 1
end

-- ---------------------------------------------------------------------------------------------- the building

local function building(parent: Instance): boolean
	local shell = RoomProps.propCopy("CommCentre", 1)
	if shell == nil then
		warn("[CommunityCentre] the building's model (CommCentre_02) didn't load: only its hidden walls are built")
		return false
	end
	shell.Name = "CommunityCentreBuilding"
	local b = Config.ModelBounds
	shell:PivotTo(CFrame.new(world((b.x0 + b.x1) / 2, (b.y0 + b.y1) / 2, b.z0)) * turn(0))
	-- NO FLICKER ON THE STAIRS (user 2026-12-08, with pictures of the grand stairs' sides flashing between wood and
	-- black steel). In the uploaded model the timber treads end at x 13 and 21, exactly in the plane of the steel
	-- stringers' outer side faces, so the two were drawn through each other. Until the building is uploaded again
	-- (art/scripts/build_community_centre_02.py now sets the stringers 0.05 proud of the treads' ends), the stairs'
	-- piece is made 0.5% narrower about the building's middle: the outer tread ends go 0.1 inside the steel, the
	-- inner ones stand 0.065 proud of it. Looks only: the stairs' walkable slopes are HiddenBlocks.
	local treads = shell:FindFirstChild("CommCentre_Stairs", true)
	if treads and treads:IsA("BasePart") then
		treads.Size = Vector3.new(treads.Size.X * 0.995, treads.Size.Y, treads.Size.Z)
	end
	-- The glass lets the sun in; the floor, ceilings, inlays and glowing strips cast no shadow (the walls, roofs,
	-- trusses and window frames do: the sun through the glass front draws the frames on the floor).
	for _, name in ipairs({ "Glass", "Glow", "Floor", "Ceiling", "InlayRing", "InlayWest", "InlayEast" }) do
		local piece = shell:FindFirstChild("CommCentre_" .. name, true)
		if piece and piece:IsA("BasePart") then
			piece.CastShadow = false
		end
	end
	shell.Parent = parent
	return true
end

local function walls(parent: Instance)
	for _, f in ipairs(Config.Floors) do
		local part = hidden(parent, "Floor")
		part.Size = Vector3.new(f.x1 - f.x0, 1, f.y1 - f.y0)
		part.CFrame = CFrame.new(world((f.x0 + f.x1) / 2, (f.y0 + f.y1) / 2, f.top - 0.5))
		blockCount += 1
	end
	for _, w in ipairs(Config.Walls) do
		local z0 = (w :: any).z or 0
		block(parent, w.name, world((w.x0 + w.x1) / 2, (w.y0 + w.y1) / 2, z0 + w.height / 2),
			Vector3.new(w.x1 - w.x0, w.height, w.y1 - w.y0))
	end
	for _, c in ipairs(Config.Columns) do
		block(parent, "Column", world(c.X, c.Y, Config.ColumnHeight / 2 + 0.12), Vector3.new(0.9, Config.ColumnHeight, 0.9),
			nil, true)
	end
	-- The stairs' flights: one tilted slab each, its top face on the line from the bottom to the top step.
	for _, r in ipairs(Config.Ramps) do
		local bottom, top = world((r.x0 + r.x1) / 2, r.y0, r.z0), world((r.x0 + r.x1) / 2, r.y1, r.z1)
		local along = top - bottom
		local slab = hidden(parent, "StairSlope")
		slab.Size = Vector3.new(r.x1 - r.x0, 1, along.Magnitude)
		local look = CFrame.lookAt((bottom + top) / 2, top)
		slab.CFrame = look * CFrame.new(0, -0.5, 0)
		blockCount += 1
	end
	for _, r in ipairs(Config.Rails) do
		block(parent, "BalconyGuard", world((r.x0 + r.x1) / 2, (r.y0 + r.y1) / 2, 16.12 + Config.RailHeight / 2),
			Vector3.new(r.x1 - r.x0, Config.RailHeight, r.y1 - r.y0))
	end
end

-- ---------------------------------------------------------------------------------------------- the furniture

local function furnitureBlocks(parent: Instance, entry: Item)
	for _, b in ipairs(Config.Blocks[entry.item] or {}) do
		local p = itemPoint(entry, b.x, b.y)
		local z0 = entry.z + (b.z or 0)
		block(parent, entry.item, world(p.X, p.Y, z0 + b.h / 2), Vector3.new(b.w, b.h, b.d), turn(entry.yaw), b.round)
	end
	if entry.item == "HelpDesk" then
		local arc = Config.DeskArc
		local step = (arc.to - arc.from) / arc.pieces
		for k = 0, arc.pieces - 1 do
			local a = math.rad(arc.from + step * (k + 0.5))
			local p = itemPoint(entry, arc.radius * math.cos(a), arc.radius * math.sin(a))
			local tangent = worldDir(rotate(Vector2.new(-math.sin(a), math.cos(a)), entry.yaw))
			local centre = world(p.X, p.Y, entry.z + arc.height / 2)
			local length = arc.radius * math.rad(math.abs(step)) + 0.2
			local part = hidden(parent, "HelpDesk")
			part.Size = Vector3.new(length, arc.height, arc.depth)
			part.CFrame = CFrame.fromMatrix(centre, tangent, Vector3.yAxis)
			blockCount += 1
		end
	end
end

local function furnitureSeats(parent: Instance, entry: Item)
	for _, spot in ipairs(Config.Seats[entry.item] or {}) do
		local p = itemPoint(entry, spot.x, spot.y)
		seat(parent, p.X, p.Y, entry.z + spot.top, rotate(Vector2.new(0, spot.faceY or -1), entry.yaw))
	end
	if entry.item == "RingBench" then
		local ring = Config.RingSeats
		for k = 0, ring.count - 1 do
			local a = 2 * math.pi * (k + 0.5) / ring.count
			local out = Vector2.new(math.cos(a), math.sin(a))
			local p = itemPoint(entry, out.X * ring.radius, out.Y * ring.radius)
			seat(parent, p.X, p.Y, entry.z + ring.top, rotate(out, entry.yaw))
		end
	end
end

-- ---------------------------------------------------------------------------------------------- screens

type Page = { tag: string, lines: { string } }
type Screen = { handle: CentreStyle.Handle, pages: { Page } }

local screens: { Screen } = {}

local function onlineText(): string
	local n = #Players:GetPlayers()
	return string.format("%d lifter%s", n, if n == 1 then "" else "s")
end

local function show(screen: Screen, index: number)
	local page = screen.pages[(index - 1) % #screen.pages + 1]
	local lines = {}
	for _, line in ipairs(page.lines) do
		table.insert(lines, (string.gsub(line, "{online}", onlineText())))
	end
	screen.handle.setTag(page.tag)
	screen.handle.setLines(lines)
end

local function addScreen(part: BasePart, direction: Vector3, pages: { Page }?, _mark: string, pixelsPerStud: number)
	if pages == nil or #pages == 0 then
		return
	end
	local face = StyledScreen.faceToward(part, direction)
	local handle = CentreStyle.screen(part, face, pages[1].tag, {}, pixelsPerStud)
	handle.gui.Name = "CentreScreen_" .. face.Name
	local screen = { handle = handle, pages = pages }
	show(screen, 1)
	table.insert(screens, screen)
end

local function screensFor(copy: Model, entry: Item)
	local front = worldDir(rotate(Vector2.new(0, -1), entry.yaw)) -- the item's front
	local right = worldDir(rotate(Vector2.new(1, 0), entry.yaw))
	-- The Hall of Fame's photo walls and statue plinths show MODELLED placeholders (a silhouette in every frame,
	-- CHAMPION on every plinth): no screens until there are champions to name (108 of them were far over the world-
	-- screen budget, Studio 2026-12-03). The saved-leaderboards job writes names with CentreStyle.portrait / .plaque on
	-- the HallOfFame_PortraitN / _PlaqueN and StatuePlinth_Plaque pieces, only where there is a champion.
	if entry.item == "HallOfFame" or entry.item == "StatuePlinth" then
		return
	end
	local part = copy:FindFirstChild(entry.item .. "_Screen", true)
	if part == nil or not part:IsA("BasePart") then
		return
	end
	local S = Config.Screens
	if entry.screen == "MediaWall" then
		addScreen(part, front, S.MediaWall, "star", 36)
	elseif entry.screen == "HangCube" then
		for _, d in ipairs({ front, -front, right, -right }) do
			addScreen(part, d, S.HangCube, "chevron", 40)
		end
	elseif entry.screen == "TradeBoard" then
		addScreen(part, front, S.TradeBoard, "bar", 40)
	elseif entry.screen == "InfoTotem" then
		addScreen(part, front, S.InfoTotemIn, "dots", 60)
		addScreen(part, -front, S.InfoTotemOut, "dots", 60)
	end
end

local pagesRunning = false

local function runPages()
	if pagesRunning then
		return
	end
	pagesRunning = true
	task.spawn(function()
		local index = 1
		while true do
			task.wait(Config.PageSeconds)
			index += 1
			for _, screen in ipairs(screens) do
				if screen.handle.gui.Parent then
					show(screen, index)
				end
			end
		end
	end)
end

-- ---------------------------------------------------------------------------------------------- display cases

-- Puts `model` (any orientation, front toward its -Z) in the case at building point (x, y) on the case at `z`:
-- scaled to fit, a trophy standing on the case's lit floor, a medal hanging by its ribbon from the case's top (not
-- floating: it touches the cap), facing out of `yaw`.
local function display(parent: Instance, model: Model, x: number, y: number, z: number, yaw: number, standing: boolean)
	local space = Config.DisplaySpace
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part.Massless = true
		end
	end
	local _, size = model:GetBoundingBox()
	local biggest = math.max(size.X, size.Y, size.Z)
	if biggest > 0 then
		model:ScaleTo(model:GetScale() * space.fit / biggest)
	end
	local box, fitted = model:GetBoundingBox()
	model.WorldPivot = CFrame.new(box.Position)
	local middle = if standing then z + space.floor + fitted.Y / 2 + 0.02 else z + space.top - fitted.Y / 2 - 0.02
	model:PivotTo(CFrame.new(world(x, y, middle)) * turn(yaw))
	model.Parent = parent
end

-- A champion's trophy on each Hall of Fame statue plinth until it has its statue (Config.PlinthTrophy), standing on
-- the plinth's top, facing the plinth's front.
local function fillPlinths(parent: Instance, plinths: { Item })
	task.spawn(function() -- (the trophy model may still be loading: it yields)
		local settings = Config.PlinthTrophy
		for k, entry in ipairs(plinths) do
			local model = Trophies.copy(settings.kinds[(k - 1) % #settings.kinds + 1])
			if model then
				model.Name = "PlinthTrophy"
				for _, part in ipairs(model:GetDescendants()) do
					if part:IsA("BasePart") then
						part.Anchored = true
						part.CanCollide = false
						part.CanQuery = false
						part.CanTouch = false
						part.Massless = true
					end
				end
				local _, size = model:GetBoundingBox()
				local biggest = math.max(size.X, size.Y, size.Z)
				if biggest > 0 then
					model:ScaleTo(model:GetScale() * settings.fit / biggest)
				end
				local box, fitted = model:GetBoundingBox()
				model.WorldPivot = CFrame.new(box.Position)
				model:PivotTo(CFrame.new(world(entry.x, entry.y, entry.z + Config.PlinthTop + fitted.Y / 2 + 0.02))
					* turn(entry.yaw))
				model.Parent = parent
			end
		end
	end)
end

local function fillCases(parent: Instance, cases: { Item })
	task.spawn(function() -- (the trophy model may still be loading: it yields)
		for k, entry in ipairs(cases) do
			local what = Config.Displays[k]
			local model: Model? = nil
			if what and what.trophy then
				model = Trophies.copy(what.trophy)
			elseif what and what.medal then
				model = RoomProps.propCopy("Medal", what.medal)
			end
			if model then
				model.Name = "CaseDisplay"
				display(parent, model, entry.x, entry.y, entry.z, entry.yaw, what ~= nil and what.trophy ~= nil)
			end
		end
	end)
end

-- ---------------------------------------------------------------------------------------------- build

function CommunityCentre.build(): string
	local existing = Workspace:FindFirstChild("CommunityCentre")
	if existing then
		existing:Destroy() -- (only ever our own folder: built again on a restart of the builder)
	end
	blockCount, seatCount = 0, 0
	table.clear(screens)
	local folder = Instance.new("Folder")
	folder.Name = "CommunityCentre"
	local furniture = Instance.new("Folder")
	furniture.Name = "Furniture"
	furniture.Parent = folder
	local solid = Instance.new("Folder")
	solid.Name = "HiddenBlocks"
	solid.Parent = folder
	local seats = Instance.new("Folder")
	seats.Name = "Seats"
	seats.Parent = folder
	local planting = Instance.new("Folder")
	planting.Name = "Planting"
	planting.Parent = folder

	local built = building(folder)
	walls(solid)

	local placed, missing = 0, {}
	local cases: { Item } = {}
	local plinths: { Item } = {}
	for _, entry in ipairs(Layout) do
		local copy = RoomProps.propCopy(entry.item, entry.colourway)
		if copy == nil then
			table.insert(missing, entry.item)
			continue
		end
		-- (a smaller or bigger copy of its model. The media wall, user 2026-12-08: "the plaza sign is huge and blocks
		--  the walkway": it hung 4.6 above the Hall of Fame's balcony floor, lower than a lifter's head, 42 wide)
		if entry.scale ~= nil then
			copy:ScaleTo(entry.scale)
		end
		copy:PivotTo(CFrame.new(world(entry.x, entry.y, entry.z)) * turn(entry.yaw))
		copy.Parent = furniture
		placed += 1
		furnitureBlocks(solid, entry)
		furnitureSeats(seats, entry)
		if entry.screen then
			screensFor(copy, entry)
		end
		if entry.item == "Showcase" then
			table.insert(cases, entry)
		end
		if entry.item == "StatuePlinth" then
			table.insert(plinths, entry)
		end
		if entry.shrub then
			local s = Config.PlanterShrub
			CampusDressing.plant(planting, "Shrub", 1, CFrame.new(world(entry.x, entry.y, entry.z + s.soilTop))
				* CFrame.Angles(0, math.rad((entry.x * 13) % 360), 0), s.scale)
		end
	end

	-- The lights.
	for _, l in ipairs(Config.Lights) do
		local anchor = hidden(folder, "CentreLight")
		anchor.CanCollide = false
		anchor.Size = Vector3.new(1, 1, 1)
		anchor.Position = world(l.x, l.y, l.z)
		local light = Instance.new("PointLight")
		light.Range = l.range
		light.Brightness = l.brightness
		light.Color = Config.LightColour
		light.Shadows = false
		light.Parent = anchor
	end

	-- Its name over the roof, in its own style.
	local b = Config.ModelBounds
	local sign = Config.Sign
	CentreStyle.floatAbove(folder, world(0, sign.middleY, 0), O.Y + b.z1, sign.name, sign.parts, sign.width, sign.height,
		sign.gap, sign.maxDistance)

	folder.Parent = Workspace
	fillCases(furniture, cases)
	fillPlinths(furniture, plinths)
	runPages()

	return string.format("building %s, %d of %d furniture copies%s, %d hidden blocks, %d seats, %d screen faces, "
		.. "%d statue plinths, %d lights",
		if built then "placed" else "MISSING", placed, #Layout,
		if #missing > 0 then " (not loaded: " .. table.concat(missing, ", ") .. ")" else "", blockCount, seatCount,
		#screens, #plinths, #Config.Lights)
end

return CommunityCentre
