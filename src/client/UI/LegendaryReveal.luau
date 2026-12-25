--!strict
--[[
	LegendaryReveal
	Client / UI

	What happens when a crate holds a LEGENDARY (GAME_DESIGN §40.3; user 2026-11-19 and 2026-12-23), in place of the reel:

		THE SCENE   its set's own cutscene (World/LavaForge). While it plays the piece is put on for real, on the server.
		THROWN OUT  back in the gym your crate bursts and throws your lifter out, wearing it (UI/CrateBurst).
		THE UNLOCK  the camera swings slowly round your lifter wearing it, and a card at the side says what
		            it is, what it gives and how much of its set you have.

	The first Legendary is never skippable (a later one only with the skip pass, which isn't built). replay() plays the scene
	again for a piece you own, from the INVENTORY. The caller (CrateOpening) has the player standing still and the menus and
	prompts away; this turns every other screen off too, and back on. The camera and screens always come back.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local GearStatsConfig = require(ConfigFolder:WaitForChild("GearStatsConfig"))
local GearSkinConfig = require(ConfigFolder:WaitForChild("GearSkinConfig"))
local ShopConfig = require(ConfigFolder:WaitForChild("ShopConfig"))
local WornGearConfig = require(ConfigFolder:WaitForChild("WornGearConfig"))
local EconomyFolder = Shared:WaitForChild("Economy")
local GearStats = require(EconomyFolder:WaitForChild("GearStats"))
local GearRemotes = require(EconomyFolder:WaitForChild("GearRemotes"))
local ClothesRemotes = require(EconomyFolder:WaitForChild("ClothesRemotes"))
local SceneFigure = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("SceneFigure"))
local LavaForge = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("LavaForge"))
local CrateBurst = require(script.Parent:WaitForChild("CrateBurst"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local UIMotion = require(script.Parent:WaitForChild("UIMotion"))
local C = UIStyle.Colours
local SIZES = UIStyle.TextSizes

local LegendaryReveal = {}

local CAMERA_NAME = "LegendaryRevealCamera"
local NO_SMOOTH = "CinemaSmoothOff"
-- The slow swing round the lifter: how far, how long, and how far off the camera is (times the lifter's height).
local SWING_DEGREES, SWING_SECONDS, AWAY = 45, 9, 1.75
-- The card's design size, and the space it keeps from the screen's edge.
local CARD_W, CARD_H, EDGE = 330, 364, 24

local player = Players.LocalPlayer

-- Whether this piece gets the unlock instead of the reel.
function LegendaryReveal.isFor(piece: GearStats.Piece): boolean
	local set = if piece.rarity == "Legendary" then GearStats.setOf(piece.look) else nil
	return set ~= nil and set.scene == "LavaForge"
end

-- Every other screen off; returns what puts them back.
local function screensAway(keep: { [string]: boolean }): () -> ()
	local hidden: { ScreenGui } = {}
	for _, gui in ipairs(player:WaitForChild("PlayerGui"):GetChildren()) do
		if gui:IsA("ScreenGui") and gui.Enabled and not keep[gui.Name] then
			gui.Enabled = false
			table.insert(hidden, gui)
		end
	end
	return function()
		for _, gui in ipairs(hidden) do
			gui.Enabled = true
		end
	end
end

-- The scene for `slot`; returns what fades its last light away, or nil when it can't play here.
local function scene(slot: string, started: () -> (), from: Color3?): (() -> ())?
	local character = player.Character
	if character == nil or not LavaForge.ready() then
		started()
		return nil
	end
	local ok, fade = pcall(LavaForge.play, character, slot, function(): Model?
		local now = player.Character
		return if now and LavaForge.wears(now, slot) then now else nil
	end, started, from)
	if not ok then
		warn("[LegendaryReveal] " .. tostring(fade))
		return nil
	end
	return fade
end

-- The way round the lifter with the most room: its starting angle (0 = straight in front) and how far off the camera can be.
local function clearSwing(root: BasePart, height: number): (number, number)
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { player.Character :: Instance }
	local want = height * AWAY
	local bestAt, bestRoom = -SWING_DEGREES / 2, -1
	for _, middle in ipairs({ 0, 30, -30, 60, -60, 100, -100, 180 }) do
		local room = want
		for step = -2, 2 do
			local way = (root.CFrame * CFrame.Angles(0, math.rad(middle + step * SWING_DEGREES / 4), 0)).LookVector
			local hit = Workspace:Raycast(root.Position, (way + Vector3.new(0, 0.12, 0)) * (want + 1), params)
			if hit then
				room = math.min(room, hit.Distance - 1)
			end
		end
		if room > bestRoom + 0.5 then
			bestAt, bestRoom = middle - SWING_DEGREES / 2, room
		end
		if bestRoom >= want then
			break
		end
	end
	return bestAt, math.max(bestRoom, 4)
end

-- The camera, slowly round the lifter, who stays in the middle; returns what lets go of it. `crate` = the crate that throws
-- them out first: the camera is already on its way round, and goes along with them.
local function swing(crate: CrateBurst.Crate?): () -> ()
	local camera = Workspace.CurrentCamera
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if character == nil or root == nil or not root:IsA("BasePart") then
		return function() end
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local foot = root.Position.Y - root.Size.Y / 2 - (if humanoid then humanoid.HipHeight else 2)
	local head = character:FindFirstChild("Head")
	local top = if head and head:IsA("BasePart") then head.Position.Y + head.Size.Y / 2 else root.Position.Y + 3
	local height = top - foot
	local from, away = clearSwing(root, height)
	local thrown = Vector3.zero -- (how far from their place they still are)
	if crate then
		CrateBurst.throwOut(crate, character, function(where: Vector3)
			thrown = where - root.Position
		end)
	end
	local lead = thrown
	local front = root.CFrame
	local wasLens = camera.FieldOfView
	local began = os.clock()
	camera:SetAttribute(NO_SMOOTH, true)
	RunService:BindToRenderStep(CAMERA_NAME, Enum.RenderPriority.Camera.Value + 3, function()
		local u = math.clamp((os.clock() - began) / SWING_SECONDS, 0, 1)
		local round = from + SWING_DEGREES * (1 - (1 - u) ^ 3)
		lead = lead:Lerp(thrown * 0.55, 0.16)
		local middle = Vector3.new(root.Position.X, foot + height * 0.52, root.Position.Z) + lead
		local way = (front * CFrame.Angles(0, math.rad(round), 0)).LookVector
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = 44
		camera.CFrame = CFrame.lookAt(middle + way * away + Vector3.new(0, height * 0.1, 0), middle)
		camera.Focus = CFrame.new(middle)
	end)
	return function()
		RunService:UnbindFromRenderStep(CAMERA_NAME)
		camera.FieldOfView = wasLens
		camera:SetAttribute(NO_SMOOTH, nil) -- (from here the game's smoother brings it back to the player)
		camera.CameraType = Enum.CameraType.Custom
	end
end

local function slotLabel(id: string): string
	for _, slot in ipairs(WornGearConfig.Slots) do
		if slot.id == id then
			return string.upper(slot.label)
		end
	end
	return string.upper(id)
end

-- The card. `view` = the player's gear as the server answered; `problem` = why it isn't on, or nil. Yields until CONTINUE.
local function card(piece: GearStats.Piece, set: GearStatsConfig.Set, view: GearRemotes.GearView?, problem: string?)
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder = "LegendaryReveal", false, true, 58
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	local panel = Instance.new("Frame")
	panel.Name = "Card"
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.Position = UDim2.new(1, -EDGE, 0.5, 0)
	panel.Size = UDim2.fromOffset(CARD_W, CARD_H)
	panel.BackgroundColor3 = C.navyDeep
	panel.BackgroundTransparency = 0.12
	panel.BorderSizePixel = 0
	panel.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = panel
	UIStyle.stroke(panel, set.colour, 3, 0)
	local size = Instance.new("UIScale")
	local view2 = if Workspace.CurrentCamera then Workspace.CurrentCamera.ViewportSize else Vector2.new(1280, 720)
	-- (never past a third of the screen: the lifter is in the middle)
	size.Scale = math.clamp(math.min((view2.Y - 40) / CARD_H, (view2.X * 0.36 - EDGE) / CARD_W), 0.5, 1.35)
	size.Parent = panel

	local function line(name: string, y: number, height: number, text: string, colour: Color3, textSize: number, heading: boolean): TextLabel
		local label = UIStyle.text(panel, name, UDim2.fromOffset(18, y), UDim2.new(1, -36, 0, height), textSize, colour,
			if heading then UIStyle.heading() else nil)
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.TextWrapped = true
		label.Text = text
		return label
	end
	local look = ShopConfig.find(piece.look)
	line("Unlocked", 16, 24, "YOU UNLOCKED", C.white, SIZES.small, true)
	line("Name", 40, 44, if look then string.upper(look.name) else string.upper(piece.look), set.colour, SIZES.heading, true)
	local rarity = GearStats.rarity(piece.rarity)
	line("Rarity", 84, 26, string.upper(piece.rarity), if rarity then rarity.colour else C.yellow, SIZES.body, true)
	line("Stats", 116, 44, table.concat({ GearStats.pieceText(piece) }, "\n"), C.yellow, SIZES.small, false)

	-- Its set: one box a piece, lit when you have it.
	local owned: { [string]: boolean } = { [piece.slot] = true }
	local worn: { [string]: string } = {}
	if view then
		for id, one in pairs(view.pieces) do
			local item = ShopConfig.find(one.look)
			if item and item.set == set.id then
				owned[one.slot] = true
			end
			if view.wearingPieces[one.slot] == id then
				worn[one.slot] = one.look
			end
		end
	end
	local count = 0
	local gap = 8
	local width = (CARD_W - 36 - gap * (#set.slots - 1)) / #set.slots
	for i, slot in ipairs(set.slots) do
		local have = owned[slot] == true
		count += if have then 1 else 0
		local box = UIStyle.frame(panel, "Piece_" .. slot, UDim2.fromOffset(18 + (i - 1) * (width + gap), 200), UDim2.fromOffset(width, 34),
			if have then set.colour else C.empty)
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0, 6)
		round.Parent = box
		local label = UIStyle.text(box, "Label", UDim2.fromOffset(2, 0), UDim2.new(1, -4, 1, 0), SIZES.small, if have then C.ink else C.muted,
			UIStyle.heading())
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.TextWrapped = true
		label.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 13
		limit.Parent = label
		label.Text = slotLabel(slot)
	end
	line("Set", 172, 24, string.format("%s  %d / %d", set.name, count, #set.slots), C.white, SIZES.small, true)
	local full = GearStats.fullSet(worn) == set
	line("Bonus", 240, 40, if full then string.format("FULL SET ON: +%s technique on every lift!", GearStats.shown(set.technique))
		else string.format("Wear all %d: +%s technique on every lift.", #set.slots, GearStats.shown(set.technique)), if full then C.yellow else C.muted, SIZES.small, false)
	if problem then
		line("Note", 280, 20, problem, C.yellow, SIZES.small, false)
	end
	local done = false
	local button = UIStyle.button(panel, "Continue", "CONTINUE", UDim2.fromOffset(65, CARD_H - 62), UDim2.fromOffset(CARD_W - 130, 46), "primary",
		function()
			done = true
		end)
	UIMotion.hover(button)
	UIMotion.pop(panel, 0.1, 0.7)
	local sound = Instance.new("Sound")
	sound.SoundId, sound.Volume, sound.Parent = GearStatsConfig.Sounds.Big, 0.8, gui
	sound:Play()
	UIMotion.sparkle(panel, UDim2.new(0.5, 0, 0, 60), 5, set.colour)
	while not done and gui.Parent do
		task.wait(0.05)
	end
	gui:Destroy()
end

--[[
	The whole unlock of `piece` (already saved by the server as `pieceId`). `cover` = the light filling the screen now, taken
	away once something is behind it. `crate` = the crate that pulled them in, still theirs to be thrown out of. Yields until
	CONTINUE.
]]
function LegendaryReveal.play(pieceId: string, piece: GearStats.Piece, cover: () -> (), crate: CrateBurst.Crate?)
	local set = GearStats.setOf(piece.look)
	if set == nil then
		return
	end
	local back = screensAway({ CrateOpening = true, LavaForge = true })
	local release: (() -> ())? = nil
	local ok, problem = pcall(function()
		-- Put on for real while the scene plays, with the gear toggle on so it shows.
		local answered = false
		local note: string? = nil
		local view: GearRemotes.GearView? = nil
		local function wear()
			task.spawn(function()
				local worked, done, message, now = pcall(function(): (boolean, string, GearRemotes.GearView?)
					local clothes = ClothesRemotes.waitForClient(ReplicatedStorage)
					local wearing = clothes.get:InvokeServer()
					if wearing and wearing.gearOn == false then
						clothes.gear:InvokeServer(true)
						task.wait(0.6)
					end
					local gear = GearRemotes.waitForClient(ReplicatedStorage)
					local isOn, said, after = gear.setPiece:InvokeServer(pieceId)
					if not isOn then -- (too soon after another request: once more)
						task.wait(1.2)
						isOn, said, after = gear.setPiece:InvokeServer(pieceId)
					end
					return isOn, said, after
				end)
				view = if worked then now else nil
				note = if worked and done then nil elseif worked and typeof(message) == "string" then message
					else "Put it on from your INVENTORY."
				answered = true
			end)
		end
		local fade = scene(piece.slot, function()
			wear()
			if LavaForge.ready() then
				cover() -- (the scene's own dark is over the crate's light now)
			end
		end, set.colour)
		-- (its picture is behind the light: the piece must be on before the gym is seen)
		local from = os.clock()
		while os.clock() - from < 10 do
			local character = player.Character
			if answered and (note ~= nil or GearSkinConfig.find(set.id) == nil or (character and LavaForge.wears(character, piece.slot))) then
				break
			end
			task.wait(0.1)
		end
		if crate == nil and player.Character then
			SceneFigure.show(player.Character)
		end
		release = swing(crate)
		task.wait(0.05)
		cover()
		if fade then
			fade()
		end
		task.wait(if crate then 2.5 else 0.9)
		card(piece, set, view, note)
	end)
	if release then
		(release :: () -> ())()
	end
	cover()
	back()
	if not ok then
		warn("[LegendaryReveal] " .. tostring(problem))
	end
end

-- The scene again, for a piece they own.
function LegendaryReveal.replay(piece: GearStats.Piece)
	local back = screensAway({ LavaForge = true })
	local fade = scene(piece.slot, function() end)
	Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	task.wait(0.15)
	back()
	if fade then
		fade()
	end
end

-- Fetches the scene's sounds and models while the crate is still being opened. Never yields.
function LegendaryReveal.fetch()
	LavaForge.fetch()
end

-- Whether the scene can be watched here now.
function LegendaryReveal.canReplay(piece: GearStats.Piece): boolean
	return LegendaryReveal.isFor(piece) and LavaForge.ready()
end

return LegendaryReveal
