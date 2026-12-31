--!strict
--[[
	CrateOpening
	Client / UI

	Opening a gear crate from the INVENTORY (user 2026-11-29: "When a player buys a crate I want them to have to go to
	inventory, and press on the crate to open it. Because when they open it, then the character opening the crate
	animation plays, then the little animation where you can see what the crate lands on plays"; GAME_DESIGN §35.12 and
	§40.3). The server has already rolled and saved the piece (ShopRemotes.OpenCrateItem); everything here only shows it.

		IN THE WORLD  the crate, in its own colour, sits in front of the player's character; the character squats,
		              grips it, lifts it to the waist, sets it down, flicks its two latches open and leans back as the
		              lid flies up, while a close camera watches; then a burst of light fills the screen (about 3.3 s;
		              the animation Crate_Open, GearStatsConfig.CrateOpen; the crate starts in the hands).
		              Until the animation is uploaded the crate drops in by itself instead (CrateIntro).
		THE REEL      gear cards race past a marker and slow onto the prize (the reel the Shop had, §35.12): display only,
		              the other cards rolled on the same odds, so it never fakes a near miss. A legendary goes by as
		              a gold "???"; a player's first crate shows them one first, with its odds (REEL.Mystery).
		A LEGENDARY   the light is its set's colour, and instead of the reel its set's cutscene plays and it is on your lifter
		              (LegendaryReveal).
		THE RESULT    the piece's picture, rarity, name and stats, with WEAR, SCRAP and CLOSE.

	A SEASON CRATE (playSeason; PlateDesignConfig.Crates) opens the same way: mostly ordinary gear on its reel, its own things
	the gold "???". The first of each of those plays the season's own scene (LegendaryReveal); one they have had before
	stops on the reel: gear is a second piece, plates or a bar pay coins.

	SKIP SPIN (StoreConfig, §40.3): its owner goes straight to the result. A Legendary's cutscene still plays, until they have
	that piece already (`had`), and a player's first crate always plays. Nobody else can skip.
	While it plays the player stands still and the other screens step aside (MenuKeys.setTalking), and the camera is the
	opening's own; all of it is put back afterwards.
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local GearStatsConfig = require(ConfigFolder:WaitForChild("GearStatsConfig"))
local ShopConfig = require(ConfigFolder:WaitForChild("ShopConfig"))
local TutorialConfig = require(ConfigFolder:WaitForChild("TutorialConfig"))
local PlateDesignConfig = require(ConfigFolder:WaitForChild("PlateDesignConfig"))
local BattlePassConfig = require(ConfigFolder:WaitForChild("BattlePassConfig"))
local MuscleMoveAnimations = require(ConfigFolder:WaitForChild("MuscleMoveAnimations"))
local EconomyFolder = Shared:WaitForChild("Economy")
local GearStats = require(EconomyFolder:WaitForChild("GearStats"))
local GearRemotes = require(EconomyFolder:WaitForChild("GearRemotes"))
local ShopRemotes = require(EconomyFolder:WaitForChild("ShopRemotes"))
local InventoryRemotes = require(EconomyFolder:WaitForChild("InventoryRemotes"))

local Gamepad = require(script.Parent:WaitForChild("Gamepad"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local GearPreview = require(script.Parent:WaitForChild("GearPreview"))
local MenuKeys = require(script.Parent:WaitForChild("MenuKeys"))
local PromptController = require(script.Parent:WaitForChild("PromptController"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local UIMotion = require(script.Parent:WaitForChild("UIMotion"))
local StoreConfig = require(ConfigFolder:WaitForChild("StoreConfig"))
local LegendaryReveal = require(script.Parent:WaitForChild("LegendaryReveal"))
local CrateBurst = require(script.Parent:WaitForChild("CrateBurst"))
local SceneFigure = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("SceneFigure"))
local PlayerSettings = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("PlayerSettings"))
local C = UIStyle.Colours
local SIZES = UIStyle.TextSizes

local CrateOpening = {}

local INTRO = GearStatsConfig.CrateIntro
local REEL = GearStatsConfig.Reel
-- The reel panel's design size (scaled down to fit smaller screens).
local PANEL_W, PANEL_H = 960, 420
local CARDS_PER_FRAME = 6
-- How far in front of the character the crate lands, and the close camera's place beside them (studs).
local CRATE_AHEAD = 5
local CONFIRM_SECONDS = 3

local FLASH_COLOUR = Color3.fromRGB(255, 240, 185)

local player = Players.LocalPlayer
local busy = false

-- The opening's camera. Set in a render step of its own, not after the frame (RenderStepped): those run after
-- World/CinemaSmoother, whose gentle way in was written over, so the opening began with a hard cut (2026-12-23).
local CAMERA_NAME = "CrateOpeningCamera"
local cameraView: CFrame? = nil

local function takeCamera(view: CFrame)
	cameraView = view
	RunService:BindToRenderStep(CAMERA_NAME, Enum.RenderPriority.Camera.Value + 2, function()
		local camera = Workspace.CurrentCamera
		if cameraView then
			camera.CameraType = Enum.CameraType.Scriptable
			camera.CFrame = cameraView
		end
	end)
end

local function releaseCamera()
	if cameraView then
		cameraView = nil
		RunService:UnbindFromRenderStep(CAMERA_NAME)
		Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	end
end

-- The crate's meshes load in the background from the start (Studio 2026-11-29: loaded on the first opening, it stood still
-- for about 2 s first).
task.spawn(function()
	local template = ReplicatedStorage:WaitForChild(ShopRemotes.CRATE_MODEL_NAME, 120)
	if template then
		pcall(function()
			ContentProvider:PreloadAsync({ template })
		end)
	end
end)

function CrateOpening.isBusy(): boolean
	return busy
end

-- ---------------------------------------------------------------- the screen (made on first use)
type Screen = {
	gui: ScreenGui,
	flash: Frame,
	shade: Frame,
	panel: Frame,
	scale: UIScale,
	title: TextLabel,
	window: Frame,
	strip: Frame,
	marker: Frame,
	result: Frame,
	sounds: { [string]: Sound },
}
local screen: Screen? = nil

local function make(className: string, props: { [string]: any }): any
	local made = Instance.new(className)
	for key, value in pairs(props) do
		if key ~= "Parent" then
			(made :: any)[key] = value
		end
	end
	made.Parent = props.Parent
	return made
end

local function buildScreen(): Screen
	local gui = make("ScreenGui", { Name = "CrateOpening", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 46,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, Enabled = false, Parent = player:WaitForChild("PlayerGui") })
	local shade = make("Frame", { Name = "Shade", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(6, 8, 18),
		BackgroundTransparency = 1, BorderSizePixel = 0, Parent = gui })
	UIStyle.toTheGlass(shade)
	local panel = make("Frame", { Name = "Panel", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(PANEL_W, PANEL_H), BackgroundColor3 = C.navyDeep, BorderSizePixel = 0, Visible = false, Parent = gui })
	make("UICorner", { CornerRadius = UDim.new(0, 12), Parent = panel })
	UIStyle.stroke(panel, C.yellow, 3, 0)
	local scale = make("UIScale", { Parent = panel })
	local title = UIStyle.text(panel, "Title", UDim2.fromOffset(20, 16), UDim2.new(1, -40, 0, 40), SIZES.heading, C.white, UIStyle.heading())
	title.TextXAlignment = Enum.TextXAlignment.Center
	local window = make("Frame", { Name = "Window", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.5, 14),
		Size = UDim2.new(1, -28, 0, REEL.CardHeight + 16), BackgroundColor3 = C.ink, BorderSizePixel = 0, ClipsDescendants = true,
		Parent = panel })
	local strip = make("Frame", { Name = "Strip", BackgroundTransparency = 1,
		Size = UDim2.fromOffset(REEL.Cards * (REEL.CardWidth + REEL.Gap), REEL.CardHeight), Parent = window })
	local marker = UIStyle.frame(panel, "Marker", UDim2.new(0.5, -2, 0.5, 14 - (REEL.CardHeight / 2 + 16)),
		UDim2.fromOffset(4, REEL.CardHeight + 32), C.yellow)
	marker.ZIndex = 5
	for _, y in ipairs({ -8, REEL.CardHeight + 24 }) do
		UIStyle.frame(marker, "Notch", UDim2.fromOffset(-6, y), UDim2.fromOffset(16, 16), C.yellow, 45).ZIndex = 5
	end
	local result = make("Frame", { Name = "Result", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false,
		ZIndex = 6, Parent = panel })
	local flash = make("Frame", { Name = "Flash", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		SizeConstraint = Enum.SizeConstraint.RelativeXX, Size = UDim2.fromScale(0, 0), BackgroundColor3 = FLASH_COLOUR,
		BorderSizePixel = 0, Visible = false, ZIndex = 20, Parent = gui })
	make("UICorner", { CornerRadius = UDim.new(0.5, 0), Parent = flash })
	local sounds: { [string]: Sound } = {}
	for name, id in pairs(GearStatsConfig.Sounds) do
		if id ~= "" then
			sounds[name] = make("Sound", { Name = name, SoundId = id, Volume = 0.8, Parent = gui })
		end
	end
	-- (a legendary's own sound, small and high: the gold ??? going by)
	sounds.Glint = make("Sound", { Name = "Glint", SoundId = GearStatsConfig.Sounds.Big, Volume = 0.35, PlaybackSpeed = 1.7, Parent = gui })
	return { gui = gui, flash = flash, shade = shade, panel = panel, scale = scale, title = title, window = window, strip = strip,
		marker = marker, result = result, sounds = sounds }
end

local function fit(s: Screen)
	local camera = Workspace.CurrentCamera
	local view = if camera then camera.ViewportSize else Vector2.new(1280, 720)
	s.scale.Scale = math.min(1, (view.X - 32) / PANEL_W, (view.Y - 40) / PANEL_H)
end

local function play(s: Screen, name: string)
	local sound = s.sounds[name]
	if sound then
		sound:Play()
	end
end

local function stop(s: Screen, name: string)
	local sound = s.sounds[name]
	if sound then
		sound:Stop()
	end
end

-- ---------------------------------------------------------------- in the world
local function swung(hinge: Vector3, degrees: number): CFrame
	return CFrame.new(hinge) * CFrame.Angles(math.rad(degrees), 0, 0) * CFrame.new(-hinge)
end

local function backOut(u: number): number
	local over = 1.4
	return 1 + (over + 1) * (u - 1) ^ 3 + over * (u - 1) ^ 2
end

-- What the world's crate needs to know of any crate: whose labels it has, and its colour.
-- `trim` = a season crate's own colour for the corners, with its panels made of `material` (a gear crate's corners are yellow).
type Look = { id: string, colour: Color3, trim: Color3?, material: Enum.Material? }

local function paintCrate(part: BasePart, piece: string, crate: Look)
	if piece == "Body" or piece == "Lid" then
		part.Color = crate.colour
	elseif crate.trim and (piece == "Yellow" or piece == "LidYellow") then
		part.Color = crate.trim
	else
		return
	end
	if crate.material then
		part.Material = crate.material
	end
end

-- The crate drops in front of the character, rattles, unlatches and opens, then the light fills the screen. Yields.
local function worldOpening(s: Screen, crate: Look)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local template = ReplicatedStorage:FindFirstChild(ShopRemotes.CRATE_MODEL_NAME)
	if character == nil or root == nil or not root:IsA("BasePart") or template == nil or not template:IsA("Model") then
		play(s, "Open")
		return
	end
	pcall(function()
		ContentProvider:PreloadAsync({ template })
	end)
	local model = template:Clone()
	model:PivotTo(CFrame.new())
	-- This crate's colour and labels, and which pieces move how (as the Shop's old intro did); no platform in the world.
	local still: { { part: BasePart, base: CFrame } } = {}
	local lid: { { part: BasePart, base: CFrame } } = {}
	local latches: { { part: BasePart, base: CFrame, hinge: Vector3, delay: number } } = {}
	local body: BasePart? = nil
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			local piece = string.match(part.Name, "_(%w+)$") or ""
			local labelOf = string.match(piece, "^LidLabel(%w+)$") or string.match(piece, "^Label(%w+)$")
			if (labelOf and labelOf ~= crate.id) or string.sub(piece, 1, 8) == "Platform" or string.sub(piece, 1, 5) == "Plate"
				or string.sub(piece, 1, 4) == "Glow" then
				part:Destroy()
				continue
			end
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			if piece == "LatchLeft" or piece == "LatchRight" then
				local hinge = Vector3.new(0, part.Position.Y - part.Size.Y / 2 + 0.08, part.Position.Z + part.Size.Z / 2)
				table.insert(latches, { part = part, base = part.CFrame, hinge = hinge, delay = if piece == "LatchLeft" then 0 else INTRO.LatchGap })
			elseif string.sub(piece, 1, 3) == "Lid" then
				paintCrate(part, piece, crate)
				table.insert(lid, { part = part, base = part.CFrame })
			else
				paintCrate(part, piece, crate)
				if piece == "Body" then
					body = part
				end
				table.insert(still, { part = part, base = part.CFrame })
			end
		end
	end
	if body == nil then
		model:Destroy()
		play(s, "Open")
		return
	end
	local bodyPart = body :: BasePart
	local lidHinge = Vector3.new(0, bodyPart.Position.Y + bodyPart.Size.Y / 2, bodyPart.Position.Z + bodyPart.Size.Z / 2)
	local boxCf, boxSize = model:GetBoundingBox()
	local bottom = boxCf.Position.Y - boxSize.Y / 2

	-- Where it lands: on the floor a few studs in front of the character, its front (-Z) toward them. In front first; if
	-- a counter or wall is in the way (Studio 2026-11-29: at the Shop counter it landed out of sight), the first clear
	-- way of left, right or behind.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
	local ahead = look
	for _, way in ipairs({ look, look:Cross(Vector3.yAxis), -look:Cross(Vector3.yAxis), -look }) do
		if Workspace:Raycast(root.Position, way * (CRATE_AHEAD + 2.5), params) == nil then
			ahead = way
			break
		end
	end
	if ahead ~= look then
		root.CFrame = CFrame.lookAt(root.Position, root.Position + ahead) -- (turned to face where it lands)
	end
	local spot = root.Position + ahead * CRATE_AHEAD
	local hit = Workspace:Raycast(spot + Vector3.new(0, 3, 0), Vector3.new(0, -20, 0), params)
	local ground = if hit then hit.Position else spot - Vector3.new(0, 3, 0)
	local facing = Vector3.new(root.Position.X, ground.Y, root.Position.Z)
	local place = CFrame.lookAt(ground, facing) * CFrame.new(-boxCf.Position.X, -bottom, -boxCf.Position.Z)
	for _, entry in ipairs(still) do
		entry.part.CFrame = place * CFrame.new(0, INTRO.DropHeight, 0) * entry.base
	end
	for _, entry in ipairs(lid) do
		entry.part.CFrame = place * CFrame.new(0, INTRO.DropHeight, 0) * entry.base
	end
	for _, entry in ipairs(latches) do
		entry.part.CFrame = place * CFrame.new(0, INTRO.DropHeight, 0) * entry.base
	end
	model.Parent = Workspace

	-- The close camera: beside the player and the crate, looking between them, moving in as it rattles.
	local camera = Workspace.CurrentCamera
	local mid = (root.Position + ground) / 2 + Vector3.new(0, 1, 0)
	-- (the side with a clear view of both, so the camera isn't behind a wall)
	local side = ahead:Cross(Vector3.yAxis)
	params.FilterDescendantsInstances = { character, model }
	if Workspace:Raycast(mid, (side * 10 + Vector3.new(0, 3.6, 0)), params) ~= nil
		and Workspace:Raycast(mid, (-side * 10 + Vector3.new(0, 3.6, 0)), params) == nil then
		side = -side
	end
	local farEye = mid + side * 10 + Vector3.new(0, 3.6, 0) - ahead * 2
	local nearEye = mid + side * 8 + Vector3.new(0, 3, 0) - ahead * 1.5
	takeCamera(CFrame.lookAt(farEye, mid))
	camera.Focus = CFrame.new(mid)

	local dropAt = INTRO.DropSeconds
	local rattleAt = dropAt + INTRO.BounceSeconds
	local latchAt = rattleAt + INTRO.RattleSeconds
	local lidAt = latchAt + INTRO.LidAfter
	local flashAt = lidAt + INTRO.FlashAfter
	local filledAt = flashAt + INTRO.FlashSeconds
	s.flash.Size = UDim2.fromScale(0, 0)
	s.flash.BackgroundTransparency = 0
	s.flash.Visible = false
	local dropped, rattled, unlatched = false, false, false
	local started = os.clock()
	while true do
		local t = os.clock() - started
		local crateMove = CFrame.new()
		if t < dropAt then
			crateMove = CFrame.new(0, INTRO.DropHeight * (1 - (t / dropAt) ^ 2), 0)
		elseif t < rattleAt then
			crateMove = CFrame.new(0, INTRO.BounceHeight * math.sin(math.pi * (t - dropAt) / INTRO.BounceSeconds), 0)
		elseif t < latchAt then
			local u = (t - rattleAt) / INTRO.RattleSeconds
			local swing = math.rad(INTRO.RattleDegrees) * u * math.sin(t * 70)
			crateMove = CFrame.Angles(0, swing * 0.5, swing) * CFrame.new(0, 0.05 * u * math.abs(math.sin(t * 55)), 0)
		end
		for _, entry in ipairs(still) do
			entry.part.CFrame = place * crateMove * entry.base
		end
		local lidU = math.clamp((t - lidAt) / INTRO.LidSeconds, 0, 1)
		local lidSwing = if lidU <= 0 then crateMove else crateMove * swung(lidHinge, INTRO.LidDegrees * backOut(lidU))
		for _, entry in ipairs(lid) do
			entry.part.CFrame = place * lidSwing * entry.base
		end
		for _, entry in ipairs(latches) do
			local u = math.clamp((t - latchAt - entry.delay) / INTRO.LatchSeconds, 0, 1)
			entry.part.CFrame = place * crateMove * swung(entry.hinge, -INTRO.LatchDegrees * (1 - (1 - u) ^ 2)) * entry.base
		end
		local push = math.clamp((t - dropAt) / (latchAt - dropAt), 0, 1)
		cameraView = CFrame.lookAt(farEye:Lerp(nearEye, push * push * (3 - 2 * push)), mid)
		camera.Focus = CFrame.new(mid)
		if not dropped and t >= dropAt then
			dropped = true
			play(s, "Drop")
		end
		if not rattled and t >= rattleAt then
			rattled = true
			play(s, "Rattle")
		end
		if not unlatched and t >= latchAt then
			unlatched = true
			stop(s, "Rattle") -- (the recording runs longer than the rattle)
			play(s, "Open")
		end
		if t >= flashAt then
			local u = math.min(1, (t - flashAt) / INTRO.FlashSeconds)
			s.flash.Visible = true
			local size = 2.4 * u * u
			s.flash.Size = UDim2.fromScale(size, size)
		end
		if t >= filledAt then
			break
		end
		RunService.RenderStepped:Wait()
	end
	-- Behind the full light: the crate goes and the camera comes back.
	model:Destroy()
	releaseCamera()
end

-- ---------------------------------------------------------------- the character opening it (GearStatsConfig.CrateOpen)
local OPEN = GearStatsConfig.CrateOpen

-- The opening animation: the uploaded one, or in Studio a KeyframeSequence "StudioCrateOpen" in Shared (to try a new one
-- before it is uploaded). nil: none yet.
local function openAnimation(): Animation?
	local id = OPEN.AnimationId
	if id == "" and RunService:IsStudio() then
		local sequence = Shared:FindFirstChild("StudioCrateOpen")
		if sequence and sequence:IsA("KeyframeSequence") then
			local ok, made = pcall(function()
				return game:GetService("KeyframeSequenceProvider"):RegisterKeyframeSequence(sequence)
			end)
			id = if ok then made else ""
		end
	end
	if id == "" then
		return nil
	end
	local animation = Instance.new("Animation")
	animation.AnimationId = MuscleMoveAnimations.swap(player.Character, id)
	return animation
end

-- The crate model in `crate`'s colour and labels, scaled, with which pieces move how; nil without the model.
type CrateParts = {
	model: Model,
	still: { { part: BasePart, base: CFrame } },
	lid: { { part: BasePart, base: CFrame } },
	latches: { { part: BasePart, base: CFrame, hinge: Vector3, delay: number } },
	lidHinge: Vector3,
	centre: Vector3,
	bottom: number,
}
local function buildCrate(crate: Look, scale: number): CrateParts?
	local template = ReplicatedStorage:FindFirstChild(ShopRemotes.CRATE_MODEL_NAME)
	if template == nil or not template:IsA("Model") then
		return nil
	end
	local model = template:Clone()
	model:PivotTo(CFrame.new())
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			local piece = string.match(part.Name, "_(%w+)$") or ""
			local labelOf = string.match(piece, "^LidLabel(%w+)$") or string.match(piece, "^Label(%w+)$")
			if (labelOf and labelOf ~= crate.id) or string.sub(piece, 1, 8) == "Platform" or string.sub(piece, 1, 5) == "Plate"
				or string.sub(piece, 1, 4) == "Glow" then
				part:Destroy()
			end
		end
	end
	if scale ~= 1 then
		model:ScaleTo(scale)
		model:PivotTo(CFrame.new())
	end
	local parts: CrateParts = { model = model, still = {}, lid = {}, latches = {}, lidHinge = Vector3.zero, centre = Vector3.zero,
		bottom = 0 }
	local body: BasePart? = nil
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			local piece = string.match(part.Name, "_(%w+)$") or ""
			if piece == "LatchLeft" or piece == "LatchRight" then
				local hinge = Vector3.new(0, part.Position.Y - part.Size.Y / 2 + 0.08 * scale, part.Position.Z + part.Size.Z / 2)
				table.insert(parts.latches, { part = part, base = part.CFrame, hinge = hinge, delay = if piece == "LatchLeft" then 0 else INTRO.LatchGap })
			elseif string.sub(piece, 1, 3) == "Lid" then
				paintCrate(part, piece, crate)
				table.insert(parts.lid, { part = part, base = part.CFrame })
			else
				paintCrate(part, piece, crate)
				if piece == "Body" then
					body = part
				end
				table.insert(parts.still, { part = part, base = part.CFrame })
			end
		end
	end
	if body == nil then
		model:Destroy()
		return nil
	end
	local bodyPart = body :: BasePart
	parts.lidHinge = Vector3.new(0, bodyPart.Position.Y + bodyPart.Size.Y / 2, bodyPart.Position.Z + bodyPart.Size.Z / 2)
	local boxCf, boxSize = model:GetBoundingBox()
	parts.centre = boxCf.Position
	parts.bottom = boxCf.Position.Y - boxSize.Y / 2
	return parts
end

-- Puts every piece of the crate at `at` (the crate's whole move), the lid swung `lidDegrees`, the latches `latchU` open.
local function poseCrate(parts: CrateParts, at: CFrame, lidDegrees: number, latchT: number?)
	for _, entry in ipairs(parts.still) do
		entry.part.CFrame = at * entry.base
	end
	local lidSwing = if lidDegrees > 0 then at * swung(parts.lidHinge, lidDegrees) else at
	for _, entry in ipairs(parts.lid) do
		entry.part.CFrame = lidSwing * entry.base
	end
	for _, entry in ipairs(parts.latches) do
		local u = if latchT then math.clamp((latchT - entry.delay) / INTRO.LatchSeconds, 0, 1) else 0
		entry.part.CFrame = at * swung(entry.hinge, -INTRO.LatchDegrees * (1 - (1 - u) ^ 2)) * entry.base
	end
end

--[[
	Where THIS body's hands land at the grip, in its root's frame (left, right): an invisible copy of the character is
	posed at that moment of the animation for a frame or two and measured. Every body (the six builds, any avatar)
	lands its hands somewhere else (Studio 2026-11-29: Skinny's at +-0.65 where the pose engine planned +-1.15), so the
	crate is sized and placed between the hands the player really has. nil when it can't be measured.
]]
local function measureGrip(character: Model, animation: Animation): (Vector3?, Vector3?, number?)
	local archivable = character.Archivable
	character.Archivable = true
	local ok, copy = pcall(function()
		return character:Clone()
	end)
	character.Archivable = archivable
	if not ok or copy == nil then
		return nil, nil, nil
	end
	local copyRoot = copy:FindFirstChild("HumanoidRootPart")
	local humanoid = copy:FindFirstChildOfClass("Humanoid")
	local left, right = copy:FindFirstChild("LeftHand"), copy:FindFirstChild("RightHand")
	if copyRoot == nil or not copyRoot:IsA("BasePart") or humanoid == nil or left == nil or right == nil
		or not left:IsA("BasePart") or not right:IsA("BasePart") then
		copy:Destroy()
		return nil, nil, nil
	end
	for _, d in ipairs(copy:GetDescendants()) do
		if d:IsA("BaseScript") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Transparency = 1
			d.CanCollide, d.CanQuery, d.CanTouch, d.CastShadow = false, false, false, false
			d.Anchored = false
		elseif d:IsA("Decal") or d:IsA("Texture") then
			d.Transparency = 1
		end
	end
	copyRoot.Anchored = true
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	copy.Name = "CrateGripProbe"
	copy.Parent = Workspace
	local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator")
	animator.Parent = humanoid
	local track = animator:LoadAnimation(animation)
	track:Play(0)
	track:AdjustSpeed(0)
	-- (an uploaded animation must have arrived before it can pose anything: on a first opening it is still downloading,
	-- Studio 2026-11-29, and the hands were measured at rest)
	local waited = 0
	while track.Length <= 0 and waited < 5 do
		waited += RunService.Heartbeat:Wait()
	end
	if track.Length <= 0 then
		copy:Destroy()
		return nil, nil, nil
	end
	track.TimePosition = OPEN.SetDown -- (the hands as the crate touches the floor)
	for _ = 1, 3 do
		RunService.Heartbeat:Wait()
	end
	local l = copyRoot.CFrame:PointToObjectSpace(left.Position)
	local r = copyRoot.CFrame:PointToObjectSpace(right.Position)
	local handWidth = math.min(left.Size.X, left.Size.Z)
	copy:Destroy()
	return l, r, handWidth
end

-- The character lifts the crate, sets it down and unlocks it (GearStatsConfig.CrateOpen), then the light fills the
-- screen. Yields. Returns false (nothing done) when it can't play, so the drop-in plays instead.
local function characterOpening(s: Screen, crate: Look, animation: Animation, legendary: LegendaryReveal.Prize?): (boolean, CrateBurst.Crate?)
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	local leftHand = character and character:FindFirstChild("LeftHand")
	local rightHand = character and character:FindFirstChild("RightHand")
	if character == nil or root == nil or not root:IsA("BasePart") or animator == nil or leftHand == nil or rightHand == nil
		or not leftHand:IsA("BasePart") or not rightHand:IsA("BasePart") then
		return false
	end
	-- The crate's size and place from this body's grip: as wide as the gap between its palms, its centre a little beyond
	-- the hands (they hold the near half of its sides). Without a measurement, GearStatsConfig's.
	local scale, distance = OPEN.Scale, OPEN.Ahead
	-- the animation downloaded first (a phone's first opening), so the measuring and the opening both have it
	pcall(function()
		ContentProvider:PreloadAsync({ animation })
	end)
	if legendary then
		LegendaryReveal.fetch(legendary)
	end
	local gripLeft, gripRight, handWidth = measureGrip(character, animation)
	local template = ReplicatedStorage:FindFirstChild(ShopRemotes.CRATE_MODEL_NAME)
	if gripLeft and gripRight and handWidth and template and template:IsA("Model") then
		local fullWidth = 5.36 -- (the Shop's crate without its platform, measured 2026-11-29)
		local gap = (gripRight.X - gripLeft.X) - handWidth - 0.04
		scale = math.clamp(gap / fullWidth, 0.22, 0.6)
		distance = math.clamp(-((gripLeft.Z + gripRight.Z) / 2) + 0.2, 1.2, 3.5)
	end
	local parts = buildCrate(crate, scale)
	if parts == nil then
		return false
	end
	local track = animator:LoadAnimation(animation)
	track.Priority = Enum.AnimationPriority.Action4
	track.Looped = false

	-- Where it sits: in front of the character if that way is clear, else the first clear side; the character faces it.
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { character }
	local look = root.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
	local ahead = look
	for _, way in ipairs({ look, look:Cross(Vector3.yAxis), -look:Cross(Vector3.yAxis), -look }) do
		if Workspace:Raycast(root.Position, way * (distance + 2), params) == nil then
			ahead = way
			break
		end
	end
	root.CFrame = CFrame.lookAt(root.Position, root.Position + ahead)
	local below = Workspace:Raycast(root.Position, Vector3.new(0, -12, 0), params)
	local floorY = if below then below.Position.Y else root.Position.Y - 3
	-- the character's floor frame (as the animation's: -Z ahead), and the crate in it, its latch side toward them
	local floor = CFrame.lookAt(Vector3.new(root.Position.X, floorY, root.Position.Z),
		Vector3.new(root.Position.X, floorY, root.Position.Z) + ahead)
	local home = floor * CFrame.new(0, 0, -distance) * CFrame.Angles(0, math.pi, 0)
		* CFrame.new(-parts.centre.X, -parts.bottom, -parts.centre.Z)
	-- In the hands from the start (user 2026-11-29: "he just puts it down. then opens it"): the crate against the hands'
	-- midpoint as it will sit on the floor when they set it down (from the measured grip), so it lands exactly at home.
	local turn = home - home.Position
	local holdOffset: CFrame? = nil
	if gripLeft and gripRight then
		local handsAtFloor = root.CFrame:PointToWorldSpace((gripLeft + gripRight) / 2)
		holdOffset = (CFrame.new(handsAtFloor) * turn):ToObjectSpace(home)
	end
	-- (it fades in over the first moment: it comes out of the inventory)
	local looks: { [BasePart]: number } = {}
	for _, d in ipairs(parts.model:GetDescendants()) do
		if d:IsA("BasePart") then
			looks[d] = d.Transparency
			d.Transparency = 1
		end
	end
	poseCrate(parts, home, 0, nil)
	parts.model.Parent = Workspace

	-- The close camera: beside them, looking between the character and the crate.
	local camera = Workspace.CurrentCamera
	local cratePos = home.Position + Vector3.new(0, 0.6, 0)
	local mid = (root.Position + cratePos) / 2 + Vector3.new(0, 0.3, 0)
	local side = ahead:Cross(Vector3.yAxis)
	params.FilterDescendantsInstances = { character, parts.model }
	if Workspace:Raycast(mid, side * 9 + Vector3.new(0, 3, 0), params) ~= nil
		and Workspace:Raycast(mid, -side * 9 + Vector3.new(0, 3, 0), params) == nil then
		side = -side
	end
	local farEye = mid + side * 9 + Vector3.new(0, 3.2, 0) - ahead * 1.5
	local nearEye = mid + side * 7.5 + Vector3.new(0, 2.6, 0) - ahead * 1
	takeCamera(CFrame.lookAt(farEye, mid))

	track:Play(0.1)
	local loading = 0
	while track.Length <= 0 and loading < 3 do
		loading += RunService.Heartbeat:Wait()
	end
	local started = os.clock()
	local lifted: CFrame = home
	local shown = false
	local setDownAt: number? = nil
	local latched, lidded, thudded = false, false, false
	local filledAt = OPEN.Flash + INTRO.FlashSeconds
	s.flash.Size = UDim2.fromScale(0, 0)
	s.flash.BackgroundTransparency = 0
	s.flash.Visible = false
	while true do
		local t = os.clock() - started
		-- Studio only: the workspace attribute StudioCrateFreezeAt holds the opening at that second until it is cleared
		-- (to look at a moment closely).
		local freeze = if RunService:IsStudio() then Workspace:GetAttribute("StudioCrateFreezeAt") else nil
		if typeof(freeze) == "number" and t >= freeze then
			track:AdjustSpeed(0)
			local held = os.clock()
			while Workspace:GetAttribute("StudioCrateFreezeAt") == freeze do
				RunService.RenderStepped:Wait()
			end
			track:AdjustSpeed(1)
			started += os.clock() - held
			t = os.clock() - started
		end
		-- the crate: in the hands, then set on the floor
		local at = home
		if not shown then
			local u = math.clamp(t / 0.2, 0, 1)
			for part, look in pairs(looks) do
				part.Transparency = 1 - (1 - look) * u
			end
			shown = u >= 1
		end
		if t < OPEN.SetDown and holdOffset then
			local hands = (leftHand.Position + rightHand.Position) / 2
			at = CFrame.new(hands) * turn * (holdOffset :: CFrame)
			-- never into the floor (the hands swing a little lower on the way down: it sank 0.19, Studio 2026-11-29)
			if at.Position.Y < home.Position.Y then
				at += Vector3.new(0, home.Position.Y - at.Position.Y, 0)
			end
			lifted = at
		elseif t >= OPEN.SetDown then
			setDownAt = setDownAt or t
			local u = math.clamp((t - (setDownAt :: number)) / 0.12, 0, 1)
			at = lifted:Lerp(home, u)
			if u >= 1 and not thudded then
				thudded = true
				play(s, "Drop")
			end
		end
		-- (a Legendary does not open: it starts to shake)
		if legendary and t >= OPEN.Lid then
			track:AdjustSpeed(0)
			break
		end
		local lidU = math.clamp((t - OPEN.Lid) / INTRO.LidSeconds, 0, 1)
		poseCrate(parts, at, if lidU > 0 then INTRO.LidDegrees * backOut(lidU) else 0,
			if t >= OPEN.Latches then t - OPEN.Latches else nil)
		if not latched and t >= OPEN.Latches then
			latched = true
			play(s, "Open")
		end
		if not lidded and t >= OPEN.Lid then
			lidded = true
		end
		local push = math.clamp(t / OPEN.Lid, 0, 1)
		cameraView = CFrame.lookAt(farEye:Lerp(nearEye, push * push * (3 - 2 * push)), mid)
		camera.Focus = CFrame.new(mid)
		if t >= OPEN.Flash then
			local u = math.min(1, (t - OPEN.Flash) / INTRO.FlashSeconds)
			s.flash.Visible = true
			local size = 2.4 * u * u
			s.flash.Size = UDim2.fromScale(size, size)
		end
		if t >= filledAt then
			break
		end
		RunService.RenderStepped:Wait()
	end
	local kept: CrateBurst.Crate? = nil
	if legendary then
		local middle, size = parts.model:GetBoundingBox()
		local one: CrateBurst.Crate = {
			model = parts.model,
			pose = function(at: CFrame, lidDegrees: number)
				poseCrate(parts, at, lidDegrees, 9)
			end,
			home = home,
			middle = Vector3.new(middle.X, floorY, middle.Z),
			size = size,
			ahead = ahead,
			colour = LegendaryReveal.colourOf(legendary),
			tracks = LegendaryReveal.crateTracks(legendary),
		}
		kept = one
		CrateBurst.pullIn(one, character, nearEye, mid, function(view: CFrame)
			cameraView = view
			camera.Focus = view * CFrame.new(0, 0, -6)
		end, function(filled: number)
			s.flash.Visible = filled > 0
			s.flash.Size = UDim2.fromScale(2.4 * filled * filled, 2.4 * filled * filled)
		end)
		track:Stop(0.1)
		releaseCamera()
		return true, kept
	end
	-- Behind the full light: the crate goes, the character stands back up and the camera comes back.
	track:Stop(0.3)
	parts.model:Destroy()
	releaseCamera()
	return true
end

-- ---------------------------------------------------------------- the reel
local fillerRandom = Random.new()

local function reelCard(s: Screen, index: number, piece: GearStats.Piece): (Frame?, UIStroke?)
	local rarity = GearStats.rarity(piece.rarity)
	local look = ShopConfig.find(piece.look)
	if rarity == nil or look == nil then
		return nil, nil
	end
	local step = REEL.CardWidth + REEL.Gap
	local card = UIStyle.frame(s.strip, "Card_" .. index, UDim2.fromOffset((index - 1) * step, 8),
		UDim2.fromOffset(REEL.CardWidth, REEL.CardHeight), C.navyDeep:Lerp(rarity.colour, 0.16))
	card.Visible = false
	local edge = UIStyle.stroke(card, rarity.colour, 1, 0.5)
	local shown = GearPreview.build(card, look, UDim2.fromOffset(6, 6), UDim2.new(1, -12, 0, REEL.CardHeight - 62))
	shown.BackgroundTransparency = 1
	local name = UIStyle.text(card, "Name", UDim2.new(0, 8, 1, -54), UDim2.new(1, -16, 0, 36), SIZES.small, C.white, UIStyle.heading())
	name.Text = string.upper(look.name)
	name.TextXAlignment = Enum.TextXAlignment.Center
	UIStyle.frame(card, "Bar", UDim2.new(0, 0, 1, -12), UDim2.new(1, 0, 0, 12), rarity.colour)
	return card, edge
end

-- The gold ??? card: what every legendary in a reel looks like. The crate's own legendary as a dark shape, "???" over it.
-- (`picture`: a season crate's own thing instead)
local function mysteryCard(s: Screen, index: number, crate: GearStatsConfig.Crate, picture: string?): (Frame?, UIStroke?)
	local piece = GearStats.roll(fillerRandom, crate, 1, "Legendary")
	local rarity, look = GearStats.rarity("Legendary"), ShopConfig.find(piece.look)
	if rarity == nil or look == nil then
		return nil, nil
	end
	local card = UIStyle.frame(s.strip, "Card_" .. index, UDim2.fromOffset((index - 1) * (REEL.CardWidth + REEL.Gap), 8),
		UDim2.fromOffset(REEL.CardWidth, REEL.CardHeight), rarity.colour)
	card.Visible = false
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(150, 92, 24)), Parent = card })
	local edge = UIStyle.stroke(card, C.white, 3, 0)
	if picture then
		make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Image = picture, ImageColor3 = Color3.new(0, 0, 0), ImageTransparency = 0.25,
			ScaleType = Enum.ScaleType.Fit, Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, REEL.CardHeight - 66), Parent = card })
	else
		local shown = GearPreview.build(card, look, UDim2.fromOffset(6, 6), UDim2.new(1, -12, 0, REEL.CardHeight - 62))
		shown.BackgroundTransparency = 1
		shown.ImageColor3 = Color3.new(0, 0, 0)
		for _, one in ipairs(shown:GetDescendants()) do
			if one:IsA("ImageLabel") then
				one.ImageColor3, one.ImageTransparency = Color3.new(0, 0, 0), 0.25
			end
		end
	end
	local words = UIFancy.words(card, "Mystery", UDim2.fromOffset(0, 34), UDim2.new(1, 0, 0, 84), 78, 5, UIFancy.White)
	words.Text, words.ZIndex = REEL.Mystery.Words, 4
	local name = UIFancy.words(card, "Name", UDim2.new(0, 4, 1, -50), UDim2.new(1, -8, 0, 38), 24, 3, UIFancy.White)
	name.Text, name.ZIndex = "LEGENDARY", 4
	return card, edge
end


-- The card of plates, a bar or a piece of gear (a season crate's reel).
local function plateCard(s: Screen, index: number, design: PlateDesignConfig.Design): (Frame?, UIStroke?)
	local card = UIStyle.frame(s.strip, "Card_" .. index, UDim2.fromOffset((index - 1) * (REEL.CardWidth + REEL.Gap), 8),
		UDim2.fromOffset(REEL.CardWidth, REEL.CardHeight), C.navyDeep:Lerp(design.colour, 0.22))
	card.Visible = false
	local edge = UIStyle.stroke(card, design.colour, 1, 0.5)
	make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Image = PlateDesignConfig.pictureOf(design) or "", ScaleType = Enum.ScaleType.Fit,
		Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 0, REEL.CardHeight - 66), Parent = card })
	local name = UIStyle.text(card, "Name", UDim2.new(0, 8, 1, -54), UDim2.new(1, -16, 0, 36), SIZES.small, C.white, UIStyle.heading())
	name.Text = design.name
	name.TextXAlignment = Enum.TextXAlignment.Center
	UIStyle.frame(card, "Bar", UDim2.new(0, 0, 1, -12), UDim2.new(1, 0, 0, 12), design.colour)
	return card, edge
end

-- Spins the strip onto the prize's card. Yields until it has stopped. `cardAt` makes card `index`, the prize's at
-- REEL.PrizeAt. `first`: a player's first crate, in which a gold ??? card goes by.
local function runReel(s: Screen, title: string, cardAt: (index: number) -> (Frame?, UIStroke?), first: boolean?)
	local step = REEL.CardWidth + REEL.Gap
	s.title.Text = title
	s.strip:ClearAllChildren()
	s.window.Visible, s.marker.Visible, s.result.Visible = true, true, false
	local cards: { Frame } = {}
	local prizeEdge: UIStroke? = nil
	for index = 1, REEL.Cards do
		local card, edge = cardAt(index)
		if card then
			cards[index] = card
		end
		if index == REEL.PrizeAt then
			prizeEdge = edge
		end
		if index % CARDS_PER_FRAME == 0 then
			RunService.RenderStepped:Wait()
		end
	end
	local scale = math.max(s.strip.AbsoluteSize.X / (REEL.Cards * step), 0.01)
	local windowWidth = s.window.AbsoluteSize.X / scale
	local stopOffset = fillerRandom:NextNumber(-REEL.StopOffset, REEL.StopOffset)
	local endX = windowWidth / 2 - ((REEL.PrizeAt - 1) * step + REEL.CardWidth / 2 + stopOffset)
	local firstShown, lastShown = 1, 0
	local function place(x: number)
		s.strip.Position = UDim2.fromOffset(x, 0)
		local from = math.max(1, math.floor(-x / step) + 1)
		local last = math.min(REEL.Cards, math.floor((windowWidth - x) / step) + 1)
		if from ~= firstShown or last ~= lastShown then
			for index = firstShown, lastShown do
				if cards[index] and (index < from or index > last) then
					cards[index].Visible = false
				end
			end
			for index = from, last do
				if cards[index] then
					cards[index].Visible = true
				end
			end
			firstShown, lastShown = from, last
		end
	end
	local startX = 0
	place(startX)
	local started = os.clock()
	local lastCard, lastTick = 0, 0
	while true do
		local u = math.min(1, (os.clock() - started) / REEL.Seconds)
		local x = startX + (endX - startX) * (1 - (1 - u) ^ 4) -- fast at first, then a long slow finish
		place(x)
		local passing = math.floor((windowWidth / 2 - x) / step)
		if passing ~= lastCard then
			lastCard = passing
			-- (the gold ??? going by under the marker: a glint and a high ring, and it is gone)
			local mystery = first and table.find(REEL.Mystery.Cards, passing + 1) ~= nil
			if mystery then
				player:SetAttribute(TutorialConfig.SawMysteryAttribute, true)
				UIMotion.sparkle(s.window, UDim2.fromScale(0.5, 0.35), 5, C.yellow)
				play(s, "Glint")
			end
			if os.clock() - lastTick >= 1 / REEL.TicksPerSecond then
				lastTick = os.clock()
				play(s, "Tick")
			end
		end
		if u >= 1 then
			break
		end
		RunService.RenderStepped:Wait()
	end
	place(endX)
	if prizeEdge then
		prizeEdge.Transparency = 0
		prizeEdge.Thickness = 4
	end
	task.wait(REEL.HoldSeconds)
	s.strip:ClearAllChildren()
end

-- Card `index` of a gear crate's reel: the prize in its place, the rest rolled on the same odds, every legendary a ???.
local function gearCards(s: Screen, crate: GearStatsConfig.Crate, prize: GearStats.Piece, first: boolean?)
	return function(index: number): (Frame?, UIStroke?)
		local piece = if index == REEL.PrizeAt then prize else GearStats.roll(fillerRandom, crate)
		local mystery = index ~= REEL.PrizeAt
			and (piece.rarity == "Legendary" or (first and table.find(REEL.Mystery.Cards, index) ~= nil))
		if mystery then
			return mysteryCard(s, index, crate)
		end
		return reelCard(s, index, piece)
	end
end

-- ---------------------------------------------------------------- the result
-- Shows the piece with WEAR / SCRAP / CLOSE. Yields until CLOSE (or the piece was scrapped).
-- `title`: the panel's words, else YOU GOT.
-- OPEN NEXT, on the right of a result card while the player has more of the same crate (user 2026-12-30: "so they can just
-- keep clicking open"): always the same spot, so it can be pressed again and again.
local NEXT_W, NEXT_X = 250, 178
local function nextButton(s: Screen, more: number, onClick: () -> ())
	local button = UIStyle.button(s.result, "Next", string.format("OPEN NEXT (%d)", more), UDim2.new(0.5, NEXT_X, 0, PANEL_H - 58), UDim2.fromOffset(NEXT_W, 46),
		"primary", onClick)
	button.BackgroundColor3 = Color3.fromRGB(120, 230, 90) -- (the Inventory's OPEN)
end

-- `more`: how many more of this crate they have. True = they pressed OPEN NEXT.
local function showResult(s: Screen, pieceId: string, piece: GearStats.Piece, title: string?, more: number?): boolean
	local rarity = GearStats.rarity(piece.rarity)
	local look = ShopConfig.find(piece.look)
	if rarity == nil or look == nil then
		return false
	end
	local again = (more or 0) > 0
	local gearRemotes = GearRemotes.waitForClient(ReplicatedStorage)
	s.window.Visible, s.marker.Visible = false, false
	s.result:ClearAllChildren()
	s.result.Visible = true
	s.title.Text = title or "YOU GOT"
	local art = make("Frame", { Name = "Art", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 62), Size = UDim2.fromOffset(420, 180), Parent = s.result })
	local shown = GearPreview.build(art, look, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
	shown.BackgroundTransparency = 1
	UIMotion.pop(art, 0, 0.5)
	local function line(name: string, y: number, height: number, text: string, colour: Color3, size: number, heading: boolean)
		local label = UIStyle.text(s.result, name, UDim2.fromOffset(20, y), UDim2.new(1, -40, 0, height), size, colour,
			if heading then UIStyle.heading() else nil)
		label.Text = text
		label.TextXAlignment = Enum.TextXAlignment.Center
		return label
	end
	local mythic = PlateDesignConfig.sectionOfGear(piece.look)
	line("Rarity", 246, 34, if mythic then mythic.name else string.upper(rarity.id), if mythic then mythic.colour else rarity.colour, SIZES.heading, true)
	line("Name", 280, 26, string.upper(look.name), C.white, SIZES.body, true)
	line("Stats", 306, 22, table.concat({ GearStats.pieceText(piece) }, "  ·  "), C.yellow, SIZES.small, false)
	local note = line("Note", 330, 20, "", C.yellow, SIZES.small, false)
	-- The rarity's colour flashes round the panel, longer and brighter the better it is.
	local edge = s.panel:FindFirstChildOfClass("UIStroke")
	if edge then
		edge.Color = rarity.colour
		edge.Thickness = 3 + GearStats.rank(piece.rarity) * 3
		TweenService:Create(edge, TweenInfo.new(0.5 + GearStats.rank(piece.rarity) * 0.15), { Thickness = 3 }):Play()
	end
	if GearStats.rank(piece.rarity) >= GearStats.rank(GearStatsConfig.BigFrom) then
		play(s, "Big")
	end
	UIMotion.sparkle(s.result, UDim2.new(0.5, 150, 0, 90), 4, rarity.colour)

	local closed, onward = false, false
	local working = false
	-- Worn or scrapped: read for a moment, then it closes by itself (it waited for a second press on CLOSE, and a new player's
	-- card, hidden under it, could not tell them to; play test 2026-12-29).
	-- (with more to open the card stays, for OPEN NEXT)
	local function doneWith()
		if again then
			return
		end
		task.delay(1.2, function()
			closed = true
		end)
	end
	local y = PANEL_H - 58 -- (a controller's yellow outline round the button must not cover the note above it)
	local left = if again then -428 else -300
	local wear = UIStyle.button(s.result, "Wear", "WEAR", UDim2.new(0.5, left, 0, y), UDim2.fromOffset(190, 46), "primary", function() end)
	local scrap = UIStyle.button(s.result, "Scrap", "SCRAP +" .. rarity.scrap, UDim2.new(0.5, left + 202, 0, y), UDim2.fromOffset(190, 46),
		"outline", function() end)
	local close = UIStyle.button(s.result, "Close", "CLOSE", UDim2.new(0.5, left + 404, 0, y), UDim2.fromOffset(190, 46), "outline", function() end)
	if again then
		nextButton(s, more :: number, function()
			if not working then
				closed, onward = true, true
			end
		end)
	end
	UIMotion.hoverAll(s.result)
	wear.Activated:Connect(function()
		if working then
			return
		end
		working = true
		local ok, done, message = pcall(function()
			return gearRemotes.setPiece:InvokeServer(pieceId)
		end)
		working = false
		note.TextColor3 = if ok and done then C.yellow else C.red
		note.Text = if ok and typeof(message) == "string" then message else "That didn't go through. Try again."
		if ok and done then
			wear.Visible, scrap.Visible = false, false
			if not again then
				close.Position = UDim2.new(0.5, -95, 0, y) -- (the only button left: in the middle)
			end
			doneWith()
		end
	end)
	local sureUntil = 0
	scrap.Activated:Connect(function()
		if working then
			return
		end
		if os.clock() >= sureUntil then
			sureUntil = os.clock() + CONFIRM_SECONDS
			scrap.Text = "SURE? +" .. rarity.scrap
			task.delay(CONFIRM_SECONDS + 0.05, function()
				if os.clock() >= sureUntil and scrap.Parent then
					scrap.Text = "SCRAP +" .. rarity.scrap
				end
			end)
			return
		end
		working = true
		local ok, done, message = pcall(function()
			return gearRemotes.scrap:InvokeServer(pieceId)
		end)
		working = false
		note.TextColor3 = if ok and done then C.yellow else C.red
		note.Text = if ok and typeof(message) == "string" then message else "That didn't go through. Try again."
		if ok and done then
			wear.Visible, scrap.Visible = false, false
			if not again then
				close.Position = UDim2.new(0.5, -95, 0, y) -- (the only button left: in the middle)
			end
			doneWith()
		end
	end)
	close.Activated:Connect(function()
		closed = true
	end)
	Gamepad.onBack(close, function()
		closed = true
	end)
	while not closed and s.gui.Enabled do
		task.wait(0.05)
	end
	if edge then
		edge.Color = C.yellow
	end
	return onward
end

-- What the server says a season crate held (server PlateOperations.Prize).
export type SeasonPrize = { design: string?, again: boolean?, coins: number?, pieceId: string?, piece: GearStats.Piece? }

-- Plates or a bar they already had, and the coins it paid. Yields until CLOSE, or OPEN NEXT (true).
local function showRepeat(s: Screen, crate: PlateDesignConfig.Crate, design: PlateDesignConfig.Design, more: number?): boolean
	s.window.Visible, s.marker.Visible = false, false
	s.result:ClearAllChildren()
	s.result.Visible = true
	s.title.Text = "YOU ALREADY HAVE THIS"
	local art = make("ImageLabel", { Name = "Art", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 58), Size = UDim2.fromOffset(200, 200), ScaleType = Enum.ScaleType.Fit,
		Image = PlateDesignConfig.pictureOf(design) or "", Parent = s.result })
	UIMotion.pop(art, 0, 0.5)
	local function line(name: string, y: number, height: number, text: string, colour: Color3, size: number, heading: boolean)
		local label = UIStyle.text(s.result, name, UDim2.fromOffset(20, y), UDim2.new(1, -40, 0, height), size, colour,
			if heading then UIStyle.heading() else nil)
		label.Text = text
		label.TextXAlignment = Enum.TextXAlignment.Center
	end
	line("Name", 258, 30, PlateDesignConfig.fullName(design), design.colour, SIZES.body, true)
	line("Coins", 288, 40, "+" .. PlateDesignConfig.repeatText(crate), C.yellow, SIZES.heading, true)
	play(s, "Big")
	UIMotion.sparkle(s.result, UDim2.new(0.5, 130, 0, 90), 6, design.colour)
	local closed, onward = false, false
	local again = (more or 0) > 0
	UIStyle.button(s.result, "Close", "CLOSE", UDim2.new(0.5, if again then -24 else -95, 0, PANEL_H - 58), UDim2.fromOffset(190, 46), if again then "outline" else "primary", function()
		closed = true
	end)
	if again then
		nextButton(s, more :: number, function()
			closed, onward = true, true
		end)
	end
	UIMotion.hoverAll(s.result)
	while not closed and s.gui.Enabled do
		task.wait(0.05)
	end
	return onward
end

-- After OPEN NEXT everything stays as it is, the card too, until the next one opens over it (or CrateOpening.finish): the menus
-- would flash up for a moment in between. What puts it all back:
local putBack: (() -> ())? = nil

-- Lets go of the screen after an opening whose OPEN NEXT was pressed, when no other follows. Safe to call any time.
function CrateOpening.finish()
	local back = putBack
	putBack = nil
	if back then
		back()
	end
end

-- Runs `show` with the player standing still and the menus and prompts away, and puts everything back whatever happens; true
-- = OPEN NEXT was pressed.
local function staged(show: (s: Screen) -> boolean?): boolean
	if busy and putBack == nil then
		return false
	end
	local before = putBack
	putBack = nil
	busy = true
	local s = screen or buildScreen()
	screen = s
	fit(s)
	s.gui.Enabled = true
	s.panel.Visible = false
	s.shade.BackgroundTransparency = 1
	MenuKeys.setTalking(true)
	PromptController.hide("CrateOpening", true)
	-- The player stands still while it plays.
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local walk, jump, power = 16, 7.2, 50
	if humanoid then
		walk, jump, power = humanoid.WalkSpeed, humanoid.JumpHeight, humanoid.JumpPower
		humanoid.WalkSpeed, humanoid.JumpHeight, humanoid.JumpPower = 0, 0, 0
	end
	local ok, onward = pcall(show, s)
	if not ok then
		warn("[CrateOpening] " .. tostring(onward))
	end
	s.flash.Visible = false
	releaseCamera()
	-- (the first of several knows how fast they walked)
	local back = before or function()
		s.gui.Enabled = false
		s.result:ClearAllChildren()
		if humanoid and humanoid.Parent then
			humanoid.WalkSpeed, humanoid.JumpHeight, humanoid.JumpPower = walk, jump, power
		end
		PromptController.hide("CrateOpening", false)
		MenuKeys.setTalking(false)
		busy = false
	end
	if ok and onward == true then
		putBack = back
		return true
	end
	back()
	return false
end

-- The crate opened in the world, by the character or (without the animation) by itself. `prize` = a Legendary with a scene.
local function openInWorld(s: Screen, crate: Look, prize: LegendaryReveal.Prize?): CrateBurst.Crate?
	local animation = openAnimation()
	local opened, kept = false, nil :: CrateBurst.Crate?
	if animation then
		opened, kept = characterOpening(s, crate, animation, prize)
	end
	if not opened then
		worldOpening(s, crate)
	end
	return kept
end

-- A Legendary's scene and unlock, in place of the reel.
local function showLegendary(s: Screen, prize: LegendaryReveal.Prize, kept: CrateBurst.Crate?)
	LegendaryReveal.play(prize, function()
		s.flash.Visible = false
	end, kept)
	if kept then
		kept.model:Destroy()
	end
	if player.Character then
		SceneFigure.show(player.Character) -- (whatever happened, they are seen again)
	end
end

-- The SKIP SPIN pass, unless its owner turned it off on the settings page (looks only: the server has rolled and saved the
-- prize already).
local function skips(): boolean
	return player:GetAttribute(StoreConfig.attribute("SkipSpin")) == true and not PlayerSettings.isOff("Skip")
end

-- No crate and no reel: the panel, for the result to show on.
local function straightTo(s: Screen)
	s.flash.Visible = false
	s.shade.BackgroundTransparency = 0.35
	s.panel.Visible = true
end

-- The reel's panel comes up behind the light, which then fades off it.
local function panelUp(s: Screen)
	s.shade.BackgroundTransparency = 0.35
	s.panel.Visible = true
	TweenService:Create(s.flash, TweenInfo.new(INTRO.FadeSeconds), { BackgroundTransparency = 1 }):Play()
end

--[[
	Plays the whole opening of `crate`, landing on `piece` (already saved by the server as `pieceId`). Yields until the
	player closes the result. Does nothing while another opening is playing. `first`: the player's first crate ever. `had`: they
	had a piece like this one already. `more`: how many more of this crate they have; true comes back when they pressed OPEN
	NEXT (then open the next one, or call CrateOpening.finish).
]]
function CrateOpening.play(crate: GearStatsConfig.Crate, pieceId: string, piece: GearStats.Piece, first: boolean?, had: boolean?, more: number?): boolean
	return staged(function(s: Screen): boolean?
		local prize: LegendaryReveal.Prize? = if LegendaryReveal.isFor(piece) then { pieceId = pieceId, piece = piece } else nil
		if skips() and not first and (prize == nil or had) then
			straightTo(s)
			return showResult(s, pieceId, piece, nil, more)
		end
		s.flash.BackgroundColor3 = if prize then LegendaryReveal.colourOf(prize) else FLASH_COLOUR
		local kept = openInWorld(s, crate, prize)
		if prize then
			showLegendary(s, prize, kept)
			return nil
		end
		panelUp(s)
		runReel(s, crate.name, gearCards(s, crate, piece, first), first)
		s.flash.Visible = false
		return showResult(s, pieceId, piece, nil, more)
	end)
end

--[[
	Opens a season crate onto `prize` (already saved by the server). The reel's other cards are rolled on the crate's own
	chances, every Legendary and every one of its own things a "???". Yields until the player closes the result.
]]
function CrateOpening.playSeason(crate: PlateDesignConfig.Crate, won: SeasonPrize, had: boolean?, more: number?): boolean
	return staged(function(s: Screen): boolean?
		local design = PlateDesignConfig.find(won.design)
		local function result(): boolean?
			if design and won.coins then
				return showRepeat(s, crate, design, more)
			elseif won.pieceId and won.piece then
				return showResult(s, won.pieceId, won.piece, if won.again then "YOU GOT ANOTHER" else nil, more)
			end
			return nil
		end
		local prize: LegendaryReveal.Prize? = nil
		if design and not won.again then
			prize = { pieceId = won.pieceId, piece = won.piece, design = design, from = crate }
		elseif design == nil and won.piece and LegendaryReveal.isFor(won.piece) then
			prize = { pieceId = won.pieceId, piece = won.piece }
		end
		if skips() and (prize == nil or (had and design == nil)) then
			straightTo(s)
			return result()
		end
		s.flash.BackgroundColor3 = if prize then LegendaryReveal.colourOf(prize) else crate.colour:Lerp(Color3.new(1, 1, 1), 0.6)
		local kept = openInWorld(s, crate, prize)
		if prize then
			showLegendary(s, prize, kept)
			return nil
		end
		panelUp(s)
		runReel(s, crate.name, function(index: number): (Frame?, UIStroke?)
			if index == REEL.PrizeAt then
				if design then
					return plateCard(s, index, design)
				end
				return reelCard(s, index, won.piece :: GearStats.Piece)
			end
			local from = GearStatsConfig.Crates[fillerRandom:NextInteger(1, #GearStatsConfig.Crates)]
			local own, rarity = PlateDesignConfig.roll(crate, fillerRandom:NextNumber())
			if own or rarity == "Legendary" then
				return mysteryCard(s, index, from, if own then PlateDesignConfig.pictureOf(own) else nil)
			end
			return reelCard(s, index, GearStats.rollAny(fillerRandom, rarity :: string))
		end)
		s.flash.Visible = false
		return result()
	end)
end

-- A Legendary's cutscene again, for a piece the player owns (the INVENTORY's REPLAY).
function CrateOpening.replay(piece: GearStats.Piece)
	staged(function(): boolean?
		LegendaryReveal.replay(piece)
		return nil
	end)
end

return CrateOpening
