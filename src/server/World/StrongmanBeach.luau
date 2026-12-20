--!strict
--[[
	StrongmanBeach
	Server / World

	Places the strongman beach's filler props (StrongmanBeachConfig; models StrongmanBeach_01, GAME_DESIGN §45): the
	arch, flags and banners at the way in, the event lane, the loading race, the heavy corner, the camp and the sea
	edge's rope fence.

	PERFORMANCE: every copy reuses its item's one mesh set (RoomProps.propCopy clones the template); every piece is
	decor (BuildParts.decor: no collision, no touch, no query; no shadow when small or flat). Only items marked
	`collide` get ONE hidden block each, from their bounds, so players can't walk through them. The light towers' lamps only
	glow (no lights: the budget is near full). Only the landmarks (StrongmanBeachConfig.Landmarks) and the hidden blocks
	stay in the world for everyone; the filler is drawn only for players near the beach (StrongmanBeachConfig.NearOnly,
	client World/NearOnlyDecor; performance pass 2026-12-20). The writing on the arch, banners, boards, timer and markers looks like the real
	thing (printOn: printed banner, LED, whiteboard, painted plate), never the game's screen panel.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local CampusConfig = require(ConfigFolder:WaitForChild("CampusConfig"))
local StrongmanBeachConfig = require(ConfigFolder:WaitForChild("StrongmanBeachConfig"))

local RoomProps = require(script.Parent:WaitForChild("RoomProps"))
local StyledScreen = require(script.Parent:WaitForChild("StyledScreen"))

local StrongmanBeach = {}

local function beachFrame(): (Vector3, Vector3, Vector3, number)
	local sb = CampusConfig.StrongmanBeach
	local a = math.rad(sb.angle)
	local outDir = Vector3.new(math.sin(a), 0, math.cos(a))
	local middle = CampusConfig.Ring.centre + outDir * sb.radius
	local acrossDir = Vector3.new(-outDir.Z, 0, outDir.X)
	return middle, outDir, acrossDir, CampusConfig.Ground.heights.sand
end

local function hiddenBlock(parent: Instance, cf: CFrame, size: Vector3)
	local block = Instance.new("Part")
	block.Name = "Collider"
	block.Anchored = true
	block.Transparency = 1
	block.CanQuery = false
	block.CanTouch = false
	block.CastShadow = false
	block.Size = size
	block.CFrame = cf
	block.Parent = parent
end

-- ------------------------------------------------------------------------------------------- the writing
--[[
	Writing that looks like the real object (user 2026-12-07: "stop using that generic sign for everything ... its a
	banner why would there be a box with another box"): never the game's navy screen panel here.
		banner      printed letters edge to edge on the banner's own colour (read from its *_Banner piece), a thin
		            darker hem; the big word, a smaller line under it. Lit like cloth.
		led         a black LED face with glowing amber digits (the timer, the scoreboard).
		whiteboard  marker writing on a white board: a heading underlined, then the lines.
		plate       a painted number on a white plate.
]]
local PRINT = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Heavy, Enum.FontStyle.Italic)
local PRINT_SMALL = Font.new("rbxasset://fonts/families/GothamSSm.json", Enum.FontWeight.Bold)
local LED = Font.fromEnum(Enum.Font.Arcade)
local MARKER = Font.fromEnum(Enum.Font.PermanentMarker)
local AMBER = Color3.fromRGB(255, 176, 40)

local function label(parent: Instance, text: string, pos: UDim2, size: UDim2, font: Font, colour: Color3,
	stroke: Color3?, align: Enum.TextXAlignment?): TextLabel
	local l = Instance.new("TextLabel")
	l.BackgroundTransparency = 1
	l.Position = pos
	l.Size = size
	l.Text = text
	l.FontFace = font
	l.TextColor3 = colour
	l.TextScaled = true
	l.TextXAlignment = align or Enum.TextXAlignment.Center
	l.Parent = parent
	if stroke then
		local edge = Instance.new("UIStroke")
		edge.Color = stroke
		edge.Thickness = 3
		edge.Parent = l
	end
	return l
end

local function printOn(copy: Model, item: string, screen: BasePart, face: Enum.NormalId, spec: any)
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Print"
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	local back = Instance.new("Frame")
	back.Size = UDim2.fromScale(1, 1)
	back.BorderSizePixel = 0
	back.Parent = gui
	local lines: { string } = spec.lines or {}
	if spec.style == "led" then
		gui.LightInfluence = 0
		gui.Brightness = 2
		back.BackgroundColor3 = Color3.fromRGB(8, 8, 10)
		local headH = if #lines == 0 then 0.62 else 0.34
		label(back, spec.tag, UDim2.fromScale(0.04, 0.06), UDim2.fromScale(0.92, headH), LED, AMBER)
		local rest = 0.86 - headH
		for k, line in ipairs(lines) do
			label(back, string.upper(line), UDim2.fromScale(0.05, 0.08 + headH + (k - 1) * rest / #lines),
				UDim2.fromScale(0.9, rest / #lines * 0.8), LED, Color3.fromRGB(255, 120, 40))
		end
	elseif spec.style == "whiteboard" then
		gui.LightInfluence = 1
		back.BackgroundColor3 = Color3.fromRGB(244, 244, 238)
		label(back, spec.tag, UDim2.fromScale(0.06, 0.04), UDim2.fromScale(0.88, 0.16), MARKER, Color3.fromRGB(196, 32, 40),
			nil, Enum.TextXAlignment.Left)
		local rule = Instance.new("Frame")
		rule.BorderSizePixel = 0
		rule.BackgroundColor3 = Color3.fromRGB(196, 32, 40)
		rule.Position = UDim2.fromScale(0.06, 0.205)
		rule.Size = UDim2.new(0.6, 0, 0, 4)
		rule.Rotation = -1
		rule.Parent = back
		for k, line in ipairs(lines) do
			label(back, line, UDim2.fromScale(0.06, 0.25 + (k - 1) * 0.145), UDim2.fromScale(0.9, 0.11), MARKER,
				if k % 2 == 1 then Color3.fromRGB(24, 40, 120) else Color3.fromRGB(20, 20, 24), nil, Enum.TextXAlignment.Left)
		end
	elseif spec.style == "plate" then
		gui.LightInfluence = 1
		back.BackgroundColor3 = Color3.fromRGB(240, 240, 236)
		label(back, spec.tag, UDim2.fromScale(0.06, 0.1), UDim2.fromScale(0.88, 0.8), PRINT, Color3.fromRGB(16, 16, 18))
	else -- "banner"
		gui.LightInfluence = 1
		local cloth = copy:FindFirstChild(item .. "_Banner", true) :: BasePart?
		local colour = if cloth then cloth.Color else Color3.fromRGB(20, 40, 110)
		back.BackgroundColor3 = colour
		local hem = Instance.new("UIStroke")
		hem.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		hem.Color = colour:Lerp(Color3.new(0, 0, 0), 0.35)
		hem.Thickness = 6
		hem.Parent = back
		local light = (colour.R * 0.3 + colour.G * 0.59 + colour.B * 0.11) > 0.6
		local ink = if light then Color3.fromRGB(16, 16, 20) else Color3.new(1, 1, 1)
		local edge = if light then nil else Color3.fromRGB(10, 10, 14)
		if #lines == 0 then
			label(back, spec.tag, UDim2.fromScale(0.04, 0.1), UDim2.fromScale(0.92, 0.8), PRINT, ink, edge)
		else
			label(back, spec.tag, UDim2.fromScale(0.04, 0.06), UDim2.fromScale(0.92, 0.58), PRINT, ink, edge)
			label(back, lines[1], UDim2.fromScale(0.1, 0.68), UDim2.fromScale(0.8, 0.24), PRINT_SMALL,
				if light then Color3.fromRGB(40, 40, 48) else Color3.fromRGB(250, 206, 36))
		end
	end
	gui.Parent = screen
end

-- Returns how many props it placed, how many were missing (their model piece did not load) and the screens drawn.
-- The landmarks (StrongmanBeachConfig.Landmarks) and the hidden blocks go in Workspace.StrongmanBeachProps; the filler
-- goes in ReplicatedStorage.NearOnlyDecor.StrongmanBeachDecor, which each client shows only near the beach
-- (StrongmanBeachConfig.NearOnly, client World/NearOnlyDecor).
function StrongmanBeach.build(): (number, number, number)
	local existing = Workspace:FindFirstChild("StrongmanBeachProps")
	if existing then
		existing:Destroy() -- (only ever our own folder)
	end
	local store = ReplicatedStorage:FindFirstChild("NearOnlyDecor")
	if store == nil then
		store = Instance.new("Folder")
		store.Name = "NearOnlyDecor"
		store.Parent = ReplicatedStorage
	end
	local oldFiller = store:FindFirstChild("StrongmanBeachDecor")
	if oldFiller then
		oldFiller:Destroy() -- (only ever our own folder)
	end
	local folder = Instance.new("Folder")
	folder.Name = "StrongmanBeachProps"
	local filler = Instance.new("Folder")
	filler.Name = "StrongmanBeachDecor"
	local middle, outDir, acrossDir, sand = beachFrame()
	filler:SetAttribute("Middle", Vector3.new(middle.X, sand, middle.Z))
	filler:SetAttribute("ShowWithin", StrongmanBeachConfig.NearOnly.showWithin)
	filler:SetAttribute("HideBeyond", StrongmanBeachConfig.NearOnly.hideBeyond)
	local placed, missing, screens = 0, 0, 0
	for index, spot in ipairs(StrongmanBeachConfig.Spots) do
		local copy = RoomProps.propCopy(spot.item, spot.colourway or 1)
		if copy == nil then
			missing += 1
			continue
		end
		local at = Vector3.new(middle.X, sand + (spot.up or 0), middle.Z) + acrossDir * spot.across + outDir * spot.out
		-- yaw 0 = its front faces the land side (propCopy's front is its pivot's -Z)
		local cf = CFrame.lookAt(at, at - outDir) * CFrame.Angles(0, math.rad(spot.yaw or 0), 0)
		copy:PivotTo(cf)
		copy.Name = string.format("%s_%d", spot.item, index)
		copy.Parent = if StrongmanBeachConfig.Landmarks[spot.item] then folder else filler
		placed += 1
		if spot.collide then
			local box, size = copy:GetBoundingBox()
			hiddenBlock(folder, box, size)
		end
		if spot.screen then
			local screen = copy:FindFirstChild(spot.item .. "_Screen", true) :: BasePart?
			if screen then
				printOn(copy, spot.item, screen, StyledScreen.faceToward(screen, cf.LookVector), spot.screen)
				screens += 1
			end
		end
		-- (the light towers' lamps glow by their Neon paint only: no SpotLight. The lights budget is close to full,
		-- 186 / 200 at the beach, PerformanceAudit 2026-12-07, and the user's sky is daytime.)
	end
	folder.Parent = Workspace
	-- (the flicker nudges FlickerFixes lists for StrongmanBeachProps, done here: the watcher only sees the world)
	require(script.Parent:WaitForChild("FlickerFixer")).nudgeUnder(filler, "StrongmanBeachProps")
	filler.Parent = store
	print(string.format("[StrongmanBeach] %d props placed (%d near-only), %d missing, %d screens", placed,
		#filler:GetChildren(), missing, screens))
	return placed, missing, screens
end

return StrongmanBeach
