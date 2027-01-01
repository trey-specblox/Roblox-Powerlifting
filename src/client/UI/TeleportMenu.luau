--!strict
--[[
	TeleportMenu
	Client / UI

	The TELEPORT menu (user 2026-10-30: "a teleport button on the left, where
	you can tp to any place"). A TELEPORT tab on the left edge under the STATS
	tab, or OPEN_KEY, opens a panel with every place in TeleportConfig, by
	section. Pressing a place asks the server (TeleportRemotes.REQUEST); the
	server checks and moves the player, and says why not when it can't. Built
	from UIStyle. It decides nothing.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local TeleportConfig = require(Shared:WaitForChild("Config"):WaitForChild("TeleportConfig"))
local TeleportRemotes = require(Shared:WaitForChild("World"):WaitForChild("TeleportRemotes"))

local ArrivalView = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("ArrivalView"))

local UIPhone = require(script.Parent:WaitForChild("UIPhone"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local MenuKeys = require(script.Parent:WaitForChild("MenuKeys"))
local HudBar = require(script.Parent:WaitForChild("HudBar"))
local UIScreen = require(script.Parent:WaitForChild("UIScreen"))
local UIMotion = require(script.Parent:WaitForChild("UIMotion"))
local C = UIStyle.Colours
local SIZES = UIStyle.TextSizes

local TeleportMenu = {}

local OPEN_KEY = Enum.KeyCode.T
-- Five picture tiles in a row (user 2026-11-29: "I don't like the text font, can you just have icons, and text").
-- (bigger, user 2026-11-29: "expand the teleport rectangle make it bigger"; its stripes and pin are inside it now)
local TILE_W, TILE_H, TILE_GAP = 200, 272, 20
-- (taller, user 2026-11-29: "make it a bigger square like increase it vertically so you can have the background with the
-- lines and icon behind the choices": the tiles sit in the middle with the stripes and the pin round them)
local PANEL_WIDTH, PANEL_HEIGHT = 5 * TILE_W + 4 * TILE_GAP + 64, 620
local TILES_Y = math.floor((PANEL_HEIGHT - TILE_H) / 2)
local PICTURE = 160
-- Each place's picture (art/scripts/draw_teleport_places_01.py, art/ui/teleport/teleport_place_icons.json); a place
-- without one shows the bottom bar's teleport pin.
local PLACE_ICONS: { [string]: string } = {
	Lobby = "rbxassetid://135089805026233",
	Shop = "rbxassetid://130325980509572",
	MockMeet = "rbxassetid://99255105002183",
	LocalMeet = "rbxassetid://137667422448972",
	Kitchen = "rbxassetid://104041073334908",
}
local GREEN = Color3.fromRGB(70, 214, 96)
-- Under the STATS tab (StatsScreen: centred on the left edge, 44 px tall, its key hint below it).
local TAB_OFFSET_Y = 72
local started = false

function TeleportMenu.start()
	if started then
		return
	end
	started = true

	local player = Players.LocalPlayer
	local remote = TeleportRemotes.waitForClient(ReplicatedStorage)

	local gui = Instance.new("ScreenGui")
	gui.Name = "Teleport"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 5
	UIStyle.fitToScreen(gui)

	-- The TELEPORT tab on the left edge.
	local tab = Instance.new("TextButton")
	tab.Name = "Tab"
	tab.AnchorPoint = Vector2.new(0, 0.5)
	tab.Position = UDim2.new(0, 0, 0.5, TAB_OFFSET_Y)
	tab.Size = UDim2.fromOffset(150, 44)
	tab.BackgroundColor3 = C.ink
	tab.BorderSizePixel = 0
	tab.AutoButtonColor = true
	tab.Text = ""
	tab.Parent = gui
	UIStyle.stroke(tab, C.yellow, 2)
	local tabText = UIStyle.text(tab, "Text", UDim2.fromOffset(10, 0), UDim2.new(1, -40, 1, 0), SIZES.body, C.white,
		UIStyle.heading())
	tabText.Text = "TELEPORT"
	UIStyle.cue(tab, "chevron", UDim2.new(1, -30, 0, 10), 24)
	local keyHint = UIStyle.text(tab, "Key", UDim2.new(0, 10, 1, 2), UDim2.fromOffset(100, 16), SIZES.small, C.muted)
	keyHint.Text = "[" .. OPEN_KEY.Name .. "]"
	keyHint.Visible = not UIStyle.isTouchOnly()

	-- The panel: a picture tile per place (the place's icon, its name under it); pressing one asks the server. The tiles
	-- pop in one after another as it opens (UIScreen's "map" frame round it).
	local holder, body = UIStyle.panel(gui, "Panel", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(PANEL_WIDTH, PANEL_HEIGHT))
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Visible = false
	UIStyle.titleTag(holder, "Tag", "TELEPORT", UDim2.fromOffset(-18, -30), UDim2.fromOffset(260, 52), nil, "chevron")

	local hint = UIStyle.text(body, "Hint", UDim2.fromOffset(32, 22), UDim2.new(1, -64, 0, 30), 24, C.muted, UIStyle.heading())
	hint.Text = "PICK A PLACE"
	local status = UIStyle.text(body, "Status", UDim2.new(0, 28, 1, -42), UDim2.new(1, -230, 0, 34), SIZES.body, C.muted)
	status.TextYAlignment = Enum.TextYAlignment.Center

	type Tile = { button: TextButton, edge: UIStroke }
	local asking = false
	local tiles: { Tile } = {}
	local function go(destination: TeleportConfig.Destination, tile: Tile)
		if asking then
			return
		end
		asking = true
		status.TextColor3 = GREEN
		status.Text = "GOING TO " .. destination.label .. "..."
		tile.edge.Color = GREEN
		local ok, went, message = pcall(function()
			return ArrivalView.ask(remote, destination.id)
		end)
		asking = false
		tile.edge.Color = C.yellow
		if ok and went then
			status.Text = ""
			holder.Visible = false
		else
			tile.edge.Color = C.red
			task.delay(0.6, function()
				tile.edge.Color = C.yellow
			end)
			status.TextColor3 = C.red
			status.Text = if ok and typeof(message) == "string" then message else "Can't teleport right now."
		end
	end

	-- (hidden places are only for news buttons)
	local shown = {}
	for _, destination in ipairs(TeleportConfig.Destinations) do
		if not destination.hidden then
			table.insert(shown, destination)
		end
	end
	local count = #shown
	local startX = (PANEL_WIDTH - (count * TILE_W + (count - 1) * TILE_GAP)) / 2
	for index, destination in ipairs(shown) do
		local button = Instance.new("TextButton")
		button.Name = destination.id
		button.Text = ""
		button.AutoButtonColor = false
		button.Position = UDim2.fromOffset(startX + (index - 1) * (TILE_W + TILE_GAP), TILES_Y)
		button.Size = UDim2.fromOffset(TILE_W, TILE_H)
		button.BackgroundColor3 = Color3.new(1, 1, 1)
		button.BorderSizePixel = 0
		button.Parent = body
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0, 12)
		round.Parent = button
		local edge = UIStyle.stroke(button, C.yellow, 3)
		local fill = Instance.new("UIGradient")
		fill.Rotation = 90
		fill.Color = ColorSequence.new(Color3.fromRGB(70, 82, 128), Color3.fromRGB(20, 22, 34))
		fill.Parent = button
		local picture = Instance.new("ImageLabel")
		picture.Name = "Picture"
		picture.BackgroundTransparency = 1
		picture.AnchorPoint = Vector2.new(0.5, 0)
		picture.Position = UDim2.new(0.5, 0, 0, 20)
		picture.Size = UDim2.fromOffset(PICTURE, PICTURE)
		picture.ScaleType = Enum.ScaleType.Fit
		local icon = PLACE_ICONS[destination.id]
		picture.Image = if icon and icon ~= "rbxassetid://0" then icon else (HudBar.icon("Teleport") or "")
		picture.Parent = button
		-- the name under the picture, on two lines when it needs them (MOCK MEET DESK)
		local name = UIStyle.text(button, "Name", UDim2.new(0, 10, 0, PICTURE + 32), UDim2.new(1, -20, 0, 70), 30, C.white,
			UIStyle.heading())
		name.Text = destination.label
		name.TextXAlignment = Enum.TextXAlignment.Center
		name.TextYAlignment = Enum.TextYAlignment.Center
		name.TextWrapped = true
		name.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 30
		limit.Parent = name
		local tile: Tile = { button = button, edge = edge }
		table.insert(tiles, tile)
		button.Activated:Connect(function()
			task.spawn(go, destination, tile)
		end)
	end

	-- The tiles pop in one after another, each with a sparkle.
	local function popIn()
		status.Text = ""
		for index, tile in ipairs(tiles) do
			tile.edge.Color = C.yellow
			UIMotion.pop(tile.button, 0.08 + (index - 1) * 0.05, 0.6)
			task.delay(0.22 + (index - 1) * 0.05, function()
				UIMotion.sparkle(tile.button, UDim2.fromScale(0.82, 0.1), 1, C.yellow)
			end)
		end
	end

	UIStyle.exitButton(holder, "Back", "BACK", UDim2.new(1, -150, 1, 20), function()
		holder.Visible = false
	end)
	-- (on a phone the goal line stood half behind it, play test 2027-01-01)
	if UIStyle.isTouchOnly() then
		UIPhone.sides(gui, holder)
	end
	UIScreen.adopt(gui, holder, { title = "TELEPORT", accent = Color3.fromRGB(70, 214, 96), icon = HudBar.icon("Teleport"),
		personality = "map", button = "Teleport", inPanel = true, onOpen = popIn })

	local function toggle()
		holder.Visible = not holder.Visible
		if holder.Visible then
			status.Text = ""
		end
	end
	tab.Activated:Connect(toggle)
	HudBar.add(tab, { id = "Teleport", label = "TELEPORT", key = OPEN_KEY, order = 4, accent = Color3.fromRGB(70, 214, 96),
		onPress = toggle, isOpen = function()
			return holder.Visible
		end })
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		-- Not while typing in a box (chat, the meet's weight box, the deadlift typing).
		if not MenuKeys.allowed(gameProcessed) then
			return
		end
		if input.KeyCode == OPEN_KEY then
			toggle()
		end
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
end

return TeleportMenu
