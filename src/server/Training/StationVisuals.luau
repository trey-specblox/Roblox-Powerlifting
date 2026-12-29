--!strict
--[[
	StationVisuals
	Server / Training

	Makes a rack LOOK like the lift its occupant selected (GAME_DESIGN.md
	§34.12, decision 15). Visual only: it changes no rule, credit, presence or
	collision, and every station stays universal.

	  free / no lift yet   bench shown, J-cups at the bench hole, bar in the J-cups
	  Bench                bench shown, J-cups at the bench hole, bar in the J-cups
	  Squat                bench hidden, J-cups and bar at the squat hole (as modelled)
	  Deadlift             bench hidden, bar on the floor in front of the rack
	                       (a meet's platform: the whole rack gone, only the bar; see show)

	Every rack with a layout gets its own barbell (a "Barbell" Model inside the
	rack), built from ServerStorage.BarbellTemplates.Barbell_01. It is decoration:
	anchored, not solid, not queryable.

	What is on it (loadBar, user 2026-11-07): the plates and collars for the weight
	being lifted (BarLoad), or until someone lifts on it, one of
	TrainingStationConfig.BarbellIdleLoadsKg.

	A deadlift starts with the hands a full plate's radius off the floor. A bar with
	only smaller plates on it lies lower than that, so it goes up on a stack of flat
	rubber plates ("BarBlocks", next to the barbell) to that same height, as a gym does.

	Runs on the server, so every player sees the same rack. Positions come from
	StationLayout; a rack without a layout (PowerRack_01) is left as it is.
	The lifter's position is StationPoses' job.
]]

local CollectionService = game:GetService("CollectionService")
local InsertService = game:GetService("InsertService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TrainingStationConfig = require(Shared:WaitForChild("Config"):WaitForChild("TrainingStationConfig"))
local BarLoad = require(Shared:WaitForChild("Training"):WaitForChild("BarLoad"))
local StationLayout = require(script.Parent.StationLayout)
local LifterBodyService = require(script.Parent.Parent:WaitForChild("Economy"):WaitForChild("LifterBodyService"))
local MuscleBody = require(script.Parent.Parent:WaitForChild("Economy"):WaitForChild("MuscleBody"))
local ClothesConfig = require(Shared:WaitForChild("Config"):WaitForChild("ClothesConfig"))
local PlateDesignConfig = require(Shared:WaitForChild("Config"):WaitForChild("PlateDesignConfig"))
local MuscleLiftAnimations = require(Shared:WaitForChild("Config"):WaitForChild("MuscleLiftAnimations"))

local StationVisuals = {}

local BARBELL_FOLDER, BARBELL_TEMPLATE = "BarbellTemplates", "Barbell_01"
local BARBELL_MODEL_NAME = "Barbell"
local BLOCKS_MODEL_NAME = "BarBlocks"
-- Each barbell part's place relative to the bar's centre, for clients (StationPoseAnimator).
local BAR_OFFSET_ATTRIBUTE = "BarOffset"
-- The flat stacks under a light deadlift bar: from the bar's middle, wide enough for whatever is on the sleeve.
local BLOCK_ALONG_BAR = 3.9
local BLOCK_DIAMETER = 1.7
local BLOCK_PLATE_THICKNESS = 0.18
local BLOCK_COLOUR = Color3.fromRGB(32, 32, 34)

--[[
	BARBELL_02 (user 2026-12-06 "make the bar thicker ... like an actual weight bar", plates approved the same day;
	2026-12-08 "Upload the new bar and plates", then "The new bar and plates replace the old bar and plates entirely",
	"Yes everywhere"): the detailed power bar with the CENTRAL competition plates, uploaded as one group Model asset
	(art/materials/materials.json models.Barbell_02, from art/blender/Barbell_02.blend). It is THE game's bar now, for
	every lifter and rack. Its shaft is 0.10 thick (Barbell_01: 0.07): the bar rests and the cartoon bodies' bar
	clearances are moved out by that 0.03 (StationLayout.barRest, ClothesConfig.BarThicker).

	The asset is loaded once, when the server starts, and made into the template ServerStorage.BarbellTemplates.
	Barbell_02 (its 12 mesh parts straight under one Model with the shaft as its pivot, anchored, with the looks of the
	four untextured parts; the shaft and the plates carry their own texture sets). Racks built before it arrived are
	rebuilt with it then. Only if it cannot be loaded do racks keep Barbell_01 (the fallback, still in the place). The
	part names are Barbell_01's, plus Bar_EndCaps and Bar_EndCapLogos (FIXED_EXTRA below).
]]
local BARBELL_02_TEMPLATE = "Barbell_02"
-- (2026-12-08, user: "update the collar model. I want it like real collars", "Yes, upload it": models.Barbell_02B, the
--  same bar and plates with the new lock collar, which brings its own texture set like the shaft and the plates. The
--  first upload was 134080593883815.)
local BARBELL_02_ASSET_ID = 70702559998232
local BARBELL_02_LOOKS: { [string]: { any } } = {
	Bar_Sleeves = { Enum.Material.Metal, Color3.fromRGB(222, 224, 228) },
	Bar_EndCaps = { Enum.Material.SmoothPlastic, Color3.fromRGB(24, 24, 27) },
	Bar_EndCapLogos = { Enum.Material.SmoothPlastic, Color3.fromRGB(238, 238, 238) },
}
--[[
	THE LIGHT BAR (user 2026-12-29 "Upload it"; models.Barbell_RackLight, art/blender/Barbell_RackLight.blend): the bar on a
	rack nobody is lifting at. The same sizes, part names and pictures as Barbell_02 with about half the triangles, and the
	pictures are Barbell_02's own, so nothing extra is downloaded for them. Whoever steps up to the rack gets the detailed
	bar in its place, and so do meet platforms and scenes. If it can't be loaded, every rack has Barbell_02.
]]
local LIGHT_TEMPLATE = "Barbell_RackLight"
local LIGHT_ASSET_ID = 72237568655220
-- Parts of the bar itself a template may have besides Bar_Shaft and Bar_Sleeves.
local FIXED_EXTRA = { "Bar_EndCaps", "Bar_EndCapLogos" }
local barbell02Asked = false
-- What each rack was last shown as (to show it again when the bar's template arrives), and the look it last got.
local shown: { [Instance]: { lift: string?, noRack: boolean?, lifter: Model? } } = {}
local lastLook: { [Instance]: string } = {}

-- The racks shown so far get the bar that has just arrived.
local function showAllAgain()
	for rack, info in pairs(table.clone(shown)) do
		StationVisuals.show(rack, info.lift, info.noRack, info.lifter)
	end
end

local function loadLightBar(folder: Instance, detailed: Model)
	local ok, loaded = pcall(function()
		return InsertService:LoadAsset(LIGHT_ASSET_ID)
	end)
	if not ok or typeof(loaded) ~= "Instance" then
		warn("[StationVisuals] the light rack bar could not be loaded; every rack keeps Barbell_02: " .. tostring(loaded))
		return
	end
	local template = Instance.new("Model")
	template.Name = LIGHT_TEMPLATE
	for _, part in ipairs(loaded:GetDescendants()) do
		local same = part:IsA("MeshPart") and detailed:FindFirstChild(part.Name)
		if part:IsA("MeshPart") and same and same:IsA("MeshPart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			part.Material = same.Material
			part.Color = same.Color
			local old, surface = part:FindFirstChildOfClass("SurfaceAppearance"), same:FindFirstChildOfClass("SurfaceAppearance")
			if old then
				old:Destroy()
			end
			if surface then
				surface:Clone().Parent = part
			end
			part.Parent = template
		end
	end
	loaded:Destroy()
	for _, part in ipairs(detailed:GetChildren()) do
		if template:FindFirstChild(part.Name) == nil then
			warn("[StationVisuals] the light rack bar arrived without its " .. part.Name .. "; every rack keeps Barbell_02")
			template:Destroy()
			return
		end
	end
	template.PrimaryPart = template:FindFirstChild("Bar_Shaft") :: BasePart
	template.Parent = folder
	showAllAgain()
end

-- Where clients copy bars and plates from, and fetch them before they are needed (client World/SkinPreload).
local function readyFolder(): Instance
	local ready = ReplicatedStorage:FindFirstChild(PlateDesignConfig.ReadyFolder)
	if ready then
		return ready
	end
	local made = Instance.new("Folder")
	made.Name = PlateDesignConfig.ReadyFolder
	made.Parent = ReplicatedStorage
	return made
end

-- Once, when the detailed bar is there (it may already be saved in the place).
local function detailedBarReady(folder: Instance, detailed: Model)
	-- (so that it is there at once when somebody steps up to a rack with the light one)
	detailed:Clone().Parent = readyFolder()
	-- the racks built with the fallback while it loaded get the real bar now
	showAllAgain()
	loadLightBar(folder, detailed)
end

local function barbell02(): Instance?
	local folder = ServerStorage:FindFirstChild(BARBELL_FOLDER)
	if folder == nil then
		return nil
	end
	local made = folder:FindFirstChild(BARBELL_02_TEMPLATE)
	if made then
		if not barbell02Asked and made:IsA("Model") then
			barbell02Asked = true
			task.defer(detailedBarReady, folder, made)
		end
		return made
	end
	if not barbell02Asked then
		barbell02Asked = true
		task.spawn(function()
			local ok, loaded = pcall(function()
				return InsertService:LoadAsset(BARBELL_02_ASSET_ID)
			end)
			if not ok or typeof(loaded) ~= "Instance" then
				warn("[StationVisuals] Barbell_02 could not be loaded; racks keep Barbell_01: " .. tostring(loaded))
				return
			end
			local template = Instance.new("Model")
			template.Name = BARBELL_02_TEMPLATE
			for _, part in ipairs(loaded:GetDescendants()) do
				if part:IsA("MeshPart") then
					part.Anchored = true
					part.CanCollide = false
					part.CanTouch = false
					part.CanQuery = false
					local look = BARBELL_02_LOOKS[part.Name]
					if look then
						part.Material = look[1]
						part.Color = look[2]
					end
					part.Parent = template
				end
			end
			loaded:Destroy()
			if template:FindFirstChild("Bar_Shaft") == nil or template:FindFirstChild("Bar_Sleeves") == nil then
				warn("[StationVisuals] Barbell_02 arrived without its bar parts; racks keep Barbell_01")
				template:Destroy()
				return
			end
			template.PrimaryPart = template:FindFirstChild("Bar_Shaft") :: BasePart     -- (its pivot: the bar's middle)
			template.Parent = folder
			detailedBarReady(folder, template)
		end)
	end
	return nil
end

-- The template a rack's bar is built from now: Barbell_02 (`light`: the light bar once it is here), or Barbell_01 until
-- that has arrived (or if it never does).
local function wantedTemplate(light: boolean?): Instance?
	local folder = ServerStorage:FindFirstChild(BARBELL_FOLDER)
	local lightBar = if light and folder then folder:FindFirstChild(LIGHT_TEMPLATE) else nil
	return lightBar or barbell02() or (folder and folder:FindFirstChild(BARBELL_TEMPLATE))
end

--[[
	THE PLATE DESIGNS (PlateDesignConfig, GAME_DESIGN §35.2): the plates and collars of the bar somebody lifts are cloned
	from the design they wear instead of the bar's own template; the bar itself stays the same. A design's model is loaded
	as soon as somebody in the server wears it, and copied to ReplicatedStorage (PlateDesignConfig.ReadyFolder) so every
	client fetches its pictures before a lift (client World/SkinPreload): without that it was plain white for its first
	seconds on a bar (Studio 2026-12-27). Until it arrives (or if it can't) they have the CENTRAL plates.
	PERFORMANCE: one template for each design in use, and the same number of parts on the bar as before.

	THE BAR SKINS (`kind` "Bar") work the same way for the bar itself: one mesh, BarSkin, goes on with the load, and the plain
	bar's own parts stay where they are, unseen, because clients find the bar by its Bar_Shaft.
]]
local designAsked: { [string]: boolean } = {}
-- A design that didn't load is asked for again after this long, the next time somebody steps up wearing it.
local DESIGN_RETRY_SECONDS = 30
-- Every part a load can need. A design without one of them would leave a gap on the bar, so it is not used.
local LOAD_PARTS = { "Collar_Lock" }
for _, plate in ipairs(BarLoad.Plates) do
	table.insert(LOAD_PARTS, plate.part)
end

local BAR_SKIN_PART = "BarSkin"

-- What a design's template is called in the templates folder.
local function templateName(design: PlateDesignConfig.Design): string
	return (if design.kind == "Bar" then "Bar_" else "Plates_") .. design.id
end

local function wholeDesign(design: PlateDesignConfig.Design, template: Instance): boolean
	if design.kind == "Bar" then
		return template:FindFirstChild(BAR_SKIN_PART) ~= nil
	end
	for _, name in ipairs(LOAD_PARTS) do
		local part = template:FindFirstChild(name)
		if part == nil or not part:IsA("BasePart") then
			return false
		end
	end
	return true
end

local function loadDesign(design: PlateDesignConfig.Design, folder: Instance)
	task.delay(DESIGN_RETRY_SECONDS, function()
		if folder:FindFirstChild(templateName(design)) == nil then
			designAsked[design.id] = nil
		end
	end)
	local ok, loaded = pcall(function()
		return InsertService:LoadAsset(design.assetId :: number)
	end)
	if not ok or typeof(loaded) ~= "Instance" then
		warn(string.format("[StationVisuals] design %s could not be loaded: %s", design.id, tostring(loaded)))
		return
	end
	local template = Instance.new("Model")
	template.Name = templateName(design)
	local looks = ServerStorage:FindFirstChild("GearLooks")
	local own = design.look and looks and looks:FindFirstChild(design.look)
	if design.look and own == nil then
		warn(string.format("[StationVisuals] no look %s for the design %s", design.look, design.id))
	end
	for _, part in ipairs(loaded:GetDescendants()) do
		if part:IsA("MeshPart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
			local surface = part:FindFirstChildOfClass("SurfaceAppearance")
			if own and own:IsA("SurfaceAppearance") then
				if surface then
					surface:Destroy()
				end
				surface = own:Clone()
				surface.EmissiveStrength = design.glow or 1
				surface.Parent = part
			end
			if surface and design.tint then
				surface.Color = design.tint
			end
			if design.kind == "Bar" then
				part.Name = BAR_SKIN_PART
			end
			part.Parent = template
		end
	end
	template:SetAttribute("Rise", design.rise)
	loaded:Destroy()
	if not wholeDesign(design, template) then
		warn(string.format("[StationVisuals] design %s arrived without all their parts; not used", design.id))
		template:Destroy()
		return
	end
	template.Parent = folder
	template:Clone().Parent = readyFolder()
	-- (whoever is at a bar with them on gets them now)
	for rack, info in pairs(table.clone(shown)) do
		if info.lifter then
			StationVisuals.show(rack, info.lift, info.noRack, info.lifter)
		end
	end
end

-- A design's template, or nil while it isn't here (it is then asked for).
local function templateOf(design: PlateDesignConfig.Design): Instance?
	local folder = ServerStorage:FindFirstChild(BARBELL_FOLDER)
	if design.assetId == nil or folder == nil then
		return nil
	end
	local made = folder:FindFirstChild(templateName(design))
	if made == nil and not designAsked[design.id] then
		designAsked[design.id] = true
		task.spawn(loadDesign, design, folder)
	end
	return made
end

-- Puts a design's model where the clients can copy it (PlateDesignConfig.ReadyFolder), for the scene a season crate plays with it.
function StationVisuals.fetchDesign(design: PlateDesignConfig.Design)
	templateOf(design)
end

-- The template of the plates `player` wears (or with BarAttribute, of their bar skin), or nil for the bar's own; and its design.
local function designOf(player: Player?, attribute: string): (Instance?, PlateDesignConfig.Design?)
	local design = player and PlateDesignConfig.find(player:GetAttribute(attribute))
	if design == nil or design.assetId == nil then
		return nil, nil
	end
	return templateOf(design), design
end

local function designFor(lifter: Model?, attribute: string): (Instance?, PlateDesignConfig.Design?)
	return designOf(if lifter then Players:GetPlayerFromCharacter(lifter) else nil, attribute)
end

-- What a player wears is loaded when they put it on (or join with it on), not when they step up to a bar.
local function watchSkins(player: Player)
	for _, attribute in ipairs({ PlateDesignConfig.Attribute, PlateDesignConfig.BarAttribute }) do
		player:GetAttributeChangedSignal(attribute):Connect(function()
			designOf(player, attribute)
		end)
		designOf(player, attribute)
	end
end
Players.PlayerAdded:Connect(watchSkins)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(watchSkins, player)
end

type Barbell = {
	model: Model,
	template: Instance,
	-- The plate design its load is made from; nil = the template's own plates.
	design: Instance?,
	-- The bar skin on it; nil = the plain bar.
	skin: Instance?,
	shaft: BasePart,
	-- Each part with its place relative to the bar's centre. The first `fixed` are the bar itself, the rest its load.
	parts: { { part: BasePart, offset: CFrame } },
	fixed: number,
	-- The weight it is loaded with, what it weighs lying down, and where it is now (nil until first placed).
	kg: number,
	restRadius: number,
	frame: CFrame?,
	-- Where the stacks go, in the rack's floor space, while the bar lies on the floor for a deadlift.
	floorZ: number?,
}

--[[
	Ordinary (strong) tables, NOT weak ones. Roblox may drop an Instance key from
	a weak table while the Instance still exists (once no script holds its Lua
	handle). A forgotten base CFrame was then re-read from the already lowered
	J-cups, which dropped them a second time (GymRack_28 at -0.70 in the
	2026-10-19 stress test). Entries are removed when the rack is destroyed.
]]
-- Each moving part's modelled (squat-hole) CFrame, remembered the first time the rack is shown.
local baseCFrames: { [BasePart]: CFrame } = {}
-- (lastLook, the look each rack last got so repeated sign refreshes change nothing, is declared with Barbell_02 above)
local barbells: { [Instance]: Barbell } = {}
-- The parts of a rack hidden for a meet's deadlift, and how each looked before.
local hiddenParts: { [BasePart]: { transparency: number, castShadow: boolean, canCollide: boolean } } = {}
local watchedRacks: { [Instance]: boolean } = {}
local warnedMissingTemplate = false

local function forgetWhenDestroyed(rack: Model)
	if watchedRacks[rack] then
		return
	end
	watchedRacks[rack] = true
	rack.Destroying:Connect(function()
		watchedRacks[rack] = nil
		shown[rack] = nil
		lastLook[rack] = nil
		barbells[rack] = nil
		for part in pairs(baseCFrames) do
			if part:IsDescendantOf(rack) then
				baseCFrames[part] = nil
			end
		end
		for part in pairs(hiddenParts) do
			if part:IsDescendantOf(rack) then
				hiddenParts[part] = nil
			end
		end
	end)
end

local function findPart(rack: Instance, name: string): BasePart?
	local part = rack:FindFirstChild(name, true)
	if part ~= nil and part:IsA("BasePart") then
		return part
	end
	return nil
end

local function decorate(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanTouch = false
	part.CanQuery = false
end

-- A part of the bar, or of its load: a clone of `source`, placed if the bar already has a place.
local function addToBar(barbell: Barbell, source: BasePart, offset: CFrame, size: Vector3?)
	local part = source:Clone()
	decorate(part)
	if size then
		part.Size = size
	end
	part:SetAttribute(BAR_OFFSET_ATTRIBUTE, offset)
	if barbell.frame then
		part.CFrame = barbell.frame * offset
	end
	part.Parent = barbell.model
	table.insert(barbell.parts, { part = part, offset = offset })
end

-- The plain bar's own parts seen, or not seen while a bar skin is on.
local function showPlainBar(barbell: Barbell, seen: boolean)
	for index = 1, barbell.fixed do
		barbell.parts[index].part.Transparency = if seen then 0 else 1
	end
end

-- Takes the old load off and puts on the one for `kg`. Does nothing if that is what is on it.
local function setLoad(barbell: Barbell, load: BarLoad.Load, design: Instance?, skin: Instance?)
	if barbell.kg == load.kg and barbell.design == design and barbell.skin == skin then
		return
	end
	barbell.kg = load.kg
	barbell.design = design
	barbell.skin = skin
	barbell.restRadius = load.restRadius
	for index = #barbell.parts, barbell.fixed + 1, -1 do
		barbell.parts[index].part:Destroy()
		barbell.parts[index] = nil
	end
	local bar = skin and skin:FindFirstChild(BAR_SKIN_PART)
	if skin and bar and bar:IsA("BasePart") then
		addToBar(barbell, bar, CFrame.new(0, skin:GetAttribute("Rise") or 0, 0))
	end
	showPlainBar(barbell, bar == nil)
	local template: Instance = design or barbell.template
	-- (Barbell_02's plates have a lettered face, toward -X in the mesh: the ones on the +X sleeve turn round, so both
	-- ends show their faces outward. Barbell_01's plates are the same both ways.)
	local faced = design ~= nil or template.Name ~= BARBELL_TEMPLATE
	-- (what the bar's line runs through in this template: a design has no shaft of its own, its plates are centred on it)
	local line = (if design then design:FindFirstChild("Plate_25") else barbell.shaft) :: BasePart
	for _, side in ipairs({ 1, -1 }) do
		local x = BarLoad.SleeveStart
		local turn = if faced and side == 1 then CFrame.Angles(0, math.pi, 0) else CFrame.identity
		for _, plate in ipairs(load.plates) do
			local source = template:FindFirstChild(plate.part)
			if source and source:IsA("BasePart") then
				local width = plate.thickness * load.squeeze
				-- (Barbell_02's plates keep their own modelled diameter: squeezing one to BarLoad's number would shrink
				-- its bore under the thicker sleeve and warp its lettering. They differ by at most 0.1 across.)
				local diameter = if faced then source.Size.Y else plate.diameter
				addToBar(barbell, source, CFrame.new(side * (x + width / 2), 0, 0) * turn,
					Vector3.new(width, diameter, diameter))
				x += width
			else
				warn("[StationVisuals] barbell template has no part " .. plate.part .. "; skipped")
			end
		end
		local collar = template:FindFirstChild("Collar_Lock")
		if load.collar and collar and collar:IsA("BasePart") then
			-- The collar's round part is on the bar's line; its lever makes the mesh's middle sit a little above that.
			-- (Barbell_02's collar is modelled for its thicker sleeve: full size; Barbell_01's was scaled down)
			local scale = if faced then 1 else BarLoad.CollarScale
			local lift = line.CFrame:ToObjectSpace(collar.CFrame).Y * scale
			-- (the new collar, 2026-12-08, has a front: its knurled wheel goes against the plates and its label ring faces
			-- the bar's end, so the one on the +X sleeve turns round like the plates do)
			addToBar(barbell, collar, CFrame.new(side * (x + collar.Size.X / 2), lift, 0) * turn,
				Vector3.new(collar.Size.X, collar.Size.Y * scale, collar.Size.Z * scale))
			-- PERFORMANCE (audit 2026-11-16): too small for a visible shadow, right beside the plates' own.
			barbell.parts[#barbell.parts].part.CastShadow = false
		end
	end
end

-- The load a rack shows until someone lifts on it. Always the same for the same rack.
local function idleKg(rack: Model): number
	local loads = TrainingStationConfig.BarbellIdleLoadsKg
	local hash = 0
	for _, byte in ipairs({ string.byte(rack:GetFullName(), 1, -1) }) do
		hash = (hash * 31 + byte) % 1000003
	end
	return loads[hash % #loads + 1]
end

--[[
	The flat stacks that bring a light bar up to deadlift height, on the floor under
	each end of it, or none when it isn't lying there or its plates reach the floor.
]]
local function placeBlocks(rack: Model, barbell: Barbell)
	local old = rack:FindFirstChild(BLOCKS_MODEL_NAME)
	if old then
		old:Destroy()
	end
	local height = BarLoad.FullPlateRadius - barbell.restRadius
	local source = barbell.template:FindFirstChild("Plate_25")
	local z = barbell.floorZ
	if z == nil or height < 0.01 or source == nil or not source:IsA("BasePart") then
		return
	end
	local model = Instance.new("Model")
	model.Name = BLOCKS_MODEL_NAME
	local count = math.ceil(height / BLOCK_PLATE_THICKNESS - 0.001)
	local thickness = height / count
	local floor = StationLayout.floorFrame(rack)
	for _, side in ipairs({ 1, -1 }) do
		for level = 1, count do
			local plate = source:Clone()
			decorate(plate)
			plate.Name = "BarBlock"
			-- (a textured plate, Barbell_02: the stack is plain dark rubber, so its texture set comes off)
			for _, child in ipairs(plate:GetChildren()) do
				if child:IsA("SurfaceAppearance") then
					child:Destroy()
				end
			end
			plate.Material = Enum.Material.SmoothPlastic
			plate.Color = BLOCK_COLOUR
			plate.CastShadow = false
			plate.Size = Vector3.new(thickness, BLOCK_DIAMETER, BLOCK_DIAMETER)
			-- Lying flat: the plate's own thickness (its X) straight up.
			plate.CFrame = floor * CFrame.new(side * BLOCK_ALONG_BAR, thickness * (level - 0.5), z) * CFrame.Angles(0, 0, math.pi / 2)
			plate.Parent = model
		end
	end
	model.Parent = rack
end

-- Makes the bar itself (no load) out of `template`, in place of whatever it was made of. The Model stays the same one, so
-- players' screens keep following it (StationPoseAnimator).
local function makeBar(barbell: Barbell, template: Instance, shaft: BasePart, sleeves: BasePart)
	local old = barbell.parts
	barbell.template, barbell.shaft, barbell.parts, barbell.fixed = template, shaft, {}, 2
	barbell.kg, barbell.design, barbell.skin = 0, nil, nil
	-- The bar, placed relative to the shaft's centre (the template's bar lies along its X).
	addToBar(barbell, shaft, CFrame.identity)
	addToBar(barbell, sleeves, shaft.CFrame:ToObjectSpace(sleeves.CFrame))
	for _, name in ipairs(FIXED_EXTRA) do
		local extra = template:FindFirstChild(name)
		if extra and extra:IsA("BasePart") then
			addToBar(barbell, extra, shaft.CFrame:ToObjectSpace(extra.CFrame))
			barbell.parts[#barbell.parts].part.CastShadow = false     -- (tiny, inside the sleeve ends)
			barbell.fixed += 1
		end
	end
	for _, entry in ipairs(old) do
		entry.part:Destroy()
	end
end

--[[
	Builds the rack's barbell from the template, with its idle load.
	Returns nil (after one warning per server) if the template is missing; the
	rack then simply has no bar.
]]
local function buildBarbell(rack: Model, template: Instance?): Barbell?
	local shaft = template and template:FindFirstChild("Bar_Shaft")
	local sleeves = template and template:FindFirstChild("Bar_Sleeves")
	if template == nil or shaft == nil or sleeves == nil or not shaft:IsA("BasePart") or not sleeves:IsA("BasePart") then
		if not warnedMissingTemplate then
			warnedMissingTemplate = true
			warn(string.format("[StationVisuals] ServerStorage.%s.%s is missing or incomplete; racks get no barbell",
				BARBELL_FOLDER, BARBELL_TEMPLATE))
		end
		return nil
	end

	local model = Instance.new("Model")
	model.Name = BARBELL_MODEL_NAME
	local barbell: Barbell = { model = model, template = template :: Instance, shaft = shaft, parts = {}, fixed = 2, kg = 0,
		restRadius = BarLoad.FullPlateRadius, frame = nil, floorZ = nil }

	makeBar(barbell, template, shaft, sleeves)
	setLoad(barbell, BarLoad.forKg(idleKg(rack)))

	model.Parent = rack
	return barbell
end

local function placeBarbell(barbell: Barbell, rack: Model, centre: Vector3)
	local frame = StationLayout.floorFrame(rack) * CFrame.new(centre)
	barbell.frame = frame
	for _, entry in ipairs(barbell.parts) do
		entry.part.CFrame = frame * entry.offset
	end
	-- Where the bar rests, for clients: StationPoseAnimator moves the bar with the
	-- lifter's hands locally and puts it back here when it is not in the hands.
	local model = barbell.parts[1].part.Parent
	if model then
		model:SetAttribute("RestCFrame", frame)
	end
end

--[[
	Hides every part of the rack but its barbell (invisible and not solid, so
	nobody walks into it), or puts them back as they were.
]]
local function setRackHidden(rack: Model, hidden: boolean)
	for _, part in ipairs(rack:GetDescendants()) do
		if part:IsA("BasePart") and part.Parent and part.Parent.Name ~= BARBELL_MODEL_NAME
			and part.Parent.Name ~= BLOCKS_MODEL_NAME then
			local before = hiddenParts[part]
			if hidden and before == nil then
				hiddenParts[part] = {
					transparency = part.Transparency,
					castShadow = part.CastShadow,
					canCollide = part.CanCollide,
				}
				part.Transparency = 1
				part.CastShadow = false
				part.CanCollide = false
			elseif not hidden and before ~= nil then
				hiddenParts[part] = nil
				part.Transparency = before.transparency
				part.CastShadow = before.castShadow
				part.CanCollide = before.canCollide
			end
		end
	end
end

--[[
	How far the bar hooks (and the racked bar) stand above where they are modelled, for this lift and lifter.

	RACK HEIGHT FOLLOWS THE LIFTER (GAME_DESIGN §34.12 decision 15, user 2026-12-08: "if a player is taller they need a
	taller rack"; "the tip of the rack can just be the lifters height, and the barbell alined with their upper chest
	but lower than neck"). A muscle body's lifts are made for its own weight class with the racked bar at ITS upper
	chest: the squat 0.11 under the bar's place on the shoulder blades (4.25 x the class's height), the bench under its
	lockout (1.7 + 1.09 x the class's height). These are art/scripts/station_animations.py's BAR_REST_SQUAT_Y and
	BAR_REST_BENCH_Y for the "v2" rig: change them together. On the new rack (ComboRack_02) the fork's tall rear plate
	then ends at about the top of the lifter's head.

	Every other body keeps the two fixed heights: the block bodies' (as modelled, and benchJCupDrop) or, while the
	cartoon bodies are on, the taller ones (StationLayout tall*).
]]
local function hookRaise(layout: StationLayout.Layout, lift: string?, lifter: Model?): number
	-- A rack nobody is lifting on (or whose lifter has not picked a lift yet) stands as a SQUAT rack at a 59 kg
	-- lifter's squat height, its bench still in place (user 2026-12-12: "by default can you just make it a squat rack
	-- instead, with the height of how a 59kg lifter would squat it ... the bench is there"; racks looked small set for
	-- the bench). The same rule as a 59 kg muscle body's squat below.
	if lift == nil then
		return 4.25 * MuscleBody.classSize(59).Y - 0.11 - layout.barRest.Y
	end
	if lifter ~= nil and lifter:GetAttribute(ClothesConfig.MuscleBodyAttribute) == true then
		local kg = lifter:GetAttribute(ClothesConfig.MuscleClassAttribute)
		local height = MuscleBody.classSize(if typeof(kg) == "number" then kg else 59).Y
		local rest = if lift == "Squat" then 4.25 * height - 0.11 else 1.7 + 1.09 * height
		if lift ~= "Squat" then
			-- (2026-12-09: the bench hooks sit just under THIS body's own lockout, a number its lift set carries:
			-- MuscleLiftAnimations benchBarRest, from station_animations.py. The rule above is the old, lower lockout's.)
			local set = MuscleLiftAnimations.forCharacter(lifter)
			if set and set.benchBarRest then
				rest = set.benchBarRest
			end
		end
		return rest - layout.barRest.Y
	end
	local tall = LifterBodyService.enabled()
	return if lift == "Squat" then (if tall then layout.tallSquatJCupRaise else 0)
		else (if tall then layout.tallBenchJCupDrop else layout.benchJCupDrop)
end

--[[
	Shows `rack` for `lift` ("Squat", "Bench", "Deadlift", or nil for a free rack
	or one whose occupant has not picked a lift yet). Safe to call as often as
	the sign refreshes; it only changes parts when the look changes.

	`noRackForDeadlift`: a meet's platform (GAME_DESIGN §37.5, user 2026-11-03):
	for deadlift the whole rack goes, only the bar stays. A gym rack stays standing.

	`lifter`: the character lifting here, if any. A muscle body's rack is set to ITS height (hookRaise).
]]
function StationVisuals.show(rack: Instance, lift: string?, noRackForDeadlift: boolean?, lifter: Model?)
	local layout = StationLayout.of(rack)
	if layout == nil or not rack:IsA("Model") then
		return
	end
	local raise = hookRaise(layout, lift, lifter)

	-- (the bar's template is part of the look: a rack built with Barbell_01 gets Barbell_02 once that has arrived, and a
	-- rack nobody is lifting at has the light bar; never a meet's platform)
	local template = wantedTemplate(lifter == nil and noRackForDeadlift ~= true)
	local design, plates = designFor(lifter, PlateDesignConfig.Attribute)
	local skin = designFor(lifter, PlateDesignConfig.BarAttribute)
	shown[rack] = { lift = lift, noRack = noRackForDeadlift, lifter = lifter }
	local look = (lift or "Free") .. "|" .. (if template then template.Name else "") .. "|" .. string.format("%.3f", raise)
		.. (if design then "|" .. design.Name else "") .. (if skin then "|" .. skin.Name else "")
	if lastLook[rack] == look then
		return
	end
	lastLook[rack] = look
	forgetWhenDestroyed(rack)

	-- First, so that coming back from it the bench below still gets the look of the new lift.
	setRackHidden(rack, noRackForDeadlift == true and lift == "Deadlift")

	local benchVisible = lift ~= "Squat" and lift ~= "Deadlift"
	for _, name in ipairs(layout.benchParts) do
		local part = findPart(rack, name)
		if part then
			part.Transparency = if benchVisible then 0 else 1
			part.CastShadow = benchVisible
		end
	end

	-- (the bar hooks' height: hookRaise above)
	-- Up along the rack's own vertical (its StandPoint pivot), so a turned rack works too.
	local up = rack:GetPivot().UpVector
	for _, name in ipairs(layout.jCupParts) do
		local part = findPart(rack, name)
		if part then
			local base: CFrame = baseCFrames[part] or part.CFrame
			baseCFrames[part] = base
			part.CFrame = base + up * raise
		end
	end

	local barbell: Barbell? = barbells[rack]
	if barbell ~= nil and template ~= nil and barbell.template ~= template then
		-- another bar now, with the same load, where the old one is
		local shaft, sleeves = template:FindFirstChild("Bar_Shaft"), template:FindFirstChild("Bar_Sleeves")
		if shaft and sleeves and shaft:IsA("BasePart") and sleeves:IsA("BasePart") then
			local kg = barbell.kg
			makeBar(barbell, template, shaft, sleeves)
			setLoad(barbell, BarLoad.forKg(kg), design, skin)
		end
	end
	if barbell == nil then
		barbell = buildBarbell(rack, template)
		if barbell ~= nil then
			barbells[rack] = barbell
		end
	end
	if barbell then
		-- (this lifter's own plates, or the CENTRAL ones back after somebody who had theirs)
		setLoad(barbell, BarLoad.forKg(barbell.kg), design, skin)
		-- (what the air round it does: every client draws it, World/PlateAura)
		local aura = if design and plates then plates.aura else nil
		barbell.model:SetAttribute(PlateDesignConfig.AuraAttribute, aura)
		if aura then
			CollectionService:AddTag(barbell.model, PlateDesignConfig.AuraAttribute)
		else
			CollectionService:RemoveTag(barbell.model, PlateDesignConfig.AuraAttribute)
		end
		local floorZ = if lift == "Deadlift" then (StationLayout.deadliftZ(rack, layout)) else nil
		local centre = if floorZ
			then Vector3.new(0, BarLoad.FullPlateRadius, floorZ)
			else layout.barRest + Vector3.new(0, raise, 0)
		barbell.floorZ = floorZ
		placeBarbell(barbell, rack, centre)
		placeBlocks(rack, barbell)
	end
end

--[[
	Loads `rack`'s bar for `kg` (BarLoad: the right plates and collars, to the
	nearest 2.5 kg). Safe to call as often as you like: it only changes parts when
	the load changes, and the bar stays wherever it is.
]]
function StationVisuals.loadBar(rack: Instance, kg: number)
	if StationLayout.of(rack) == nil or not rack:IsA("Model") then
		return
	end
	if barbells[rack] == nil then
		StationVisuals.show(rack, nil)
	end
	local barbell = barbells[rack]
	if barbell then
		local before = barbell.restRadius
		setLoad(barbell, BarLoad.forKg(kg), barbell.design, barbell.skin)
		if barbell.restRadius ~= before then
			placeBlocks(rack, barbell)
		end
	end
end

-- A loaded bar of its own, no rack: for a scene shown away from a platform (SetSceneProps' DemoBar, client Meet/SenpuWalk).
-- Its middle is at the world's origin. Nil when the template is missing.
function StationVisuals.demoBar(kg: number): Model?
	local template = wantedTemplate()
	local shaft = template and template:FindFirstChild("Bar_Shaft")
	local sleeves = template and template:FindFirstChild("Bar_Sleeves")
	if template == nil or shaft == nil or sleeves == nil or not shaft:IsA("BasePart") or not sleeves:IsA("BasePart") then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = "DemoBar"
	local barbell: Barbell = { model = model, template = template, shaft = shaft, parts = {}, fixed = 2, kg = 0,
		restRadius = BarLoad.FullPlateRadius, frame = CFrame.identity, floorZ = nil }
	addToBar(barbell, shaft, CFrame.identity)
	addToBar(barbell, sleeves, shaft.CFrame:ToObjectSpace(sleeves.CFrame))
	setLoad(barbell, BarLoad.forKg(kg))
	model.WorldPivot = CFrame.identity
	return model
end

-- The game's bar is asked for as soon as the server starts, so it is there before the first rack is built.
barbell02()

return StationVisuals
