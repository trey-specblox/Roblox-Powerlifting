--!strict
--[[
	SettingsMenu
	Client / UI

	THE SETTINGS PAGE (user 2026-12-30: "add settings so players can actually customize their thing like if they want to toggle
	skip on or off, music n if they want to mute certain things like celebration song"): one row for each switch in
	SettingsConfig, what it is, one line on what it does, and an ON/OFF switch. A change counts at once and is kept with the
	save (server SettingsService). The cog that opens it is beside the music note, by the coins (World/MusicPlayer's button).

	The last row is a button: REPLAY TUTORIAL (the same day: "add a Replay Tutorial for players who left or something"). It asks
	"SURE?" first; server World/TutorialService plays it from the dream again and pays each gift once ever.

	One column on PC, two on a phone (UIPhone: a wide, low panel with bigger words).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local SettingsConfig = require(Config:WaitForChild("SettingsConfig"))
local MusicConfig = require(Config:WaitForChild("MusicConfig"))
local StoreConfig = require(Config:WaitForChild("StoreConfig"))
local TutorialConfig = require(Config:WaitForChild("TutorialConfig"))
local PromptController = require(script.Parent:WaitForChild("PromptController"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local UIMotion = require(script.Parent:WaitForChild("UIMotion"))
local UIPhone = require(script.Parent:WaitForChild("UIPhone"))
local UIScreen = require(script.Parent:WaitForChild("UIScreen"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local make, words = UIFancy.make, UIFancy.words
local C = UIStyle.Colours

local SettingsMenu = {}

local PHONE = UIStyle.isTouchOnly()
local COLUMNS = if PHONE then 2 else 1
local ROW_H = if PHONE then 126 else 82
local GAP, MARGIN, TOP = 10, 20, 26
local SHOWN: { SettingsConfig.Setting } = {}
for _, setting in ipairs(SettingsConfig.List) do
	if not setting.hidden then
		table.insert(SHOWN, setting)
	end
end
local SIZE = if PHONE then UIPhone.PANEL else Vector2.new(780, TOP + (#SHOWN + 1) * (ROW_H + GAP) + 14)
local NAME, TEXT = if PHONE then 38 else 26, if PHONE then 27 else 19
local SWITCH = if PHONE then Vector2.new(150, 72) else Vector2.new(100, 46)
local GREEN, GREEN_DEEP = Color3.fromRGB(70, 214, 96), Color3.fromRGB(30, 150, 60)
local GREY, GREY_DEEP = Color3.fromRGB(96, 100, 118), Color3.fromRGB(62, 66, 82)
local ROW = Color3.fromRGB(24, 28, 44)
local WHITE = Color3.fromRGB(250, 250, 250)
local SOFT = Color3.fromRGB(200, 204, 220)
local BUTTON = 44 -- (the music note's size)

local started = false

local function attributeOf(id: string): string
	return if id == "Music" then MusicConfig.OffAttribute else SettingsConfig.attribute(id)
end

-- A cog out of plain shapes: eight teeth, a wheel and its hole.
local function cog(parent: Instance, size: number, colour: Color3, hole: Color3)
	local box = make("Frame", { Name = "Cog", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size, size), Parent = parent })
	local function piece(name: string, wide: number, high: number, tint: Color3, turn: number, round: number)
		local one = make("Frame", { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = turn,
			Size = UDim2.fromScale(wide, high), BackgroundColor3 = tint, BorderSizePixel = 0, Parent = box })
		UIFancy.corner(one, UDim.new(round, 0))
	end
	for turn = 0, 135, 45 do
		piece("Teeth", 0.24, 1, colour, turn, 0.25)
	end
	piece("Wheel", 0.74, 0.74, colour, 0, 0.5)
	piece("Hole", 0.32, 0.32, hole, 0, 0.5)
end

function SettingsMenu.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local remote = ReplicatedStorage:WaitForChild(SettingsConfig.RemoteName) :: RemoteEvent
	local music = ReplicatedStorage:WaitForChild(MusicConfig.RemoteName) :: RemoteEvent

	local gui = Instance.new("ScreenGui")
	gui.Name = "Settings"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 6
	UIStyle.fitToScreen(gui)
	local holder, body = UIStyle.panel(gui, "Panel", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(SIZE.X, SIZE.Y))
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Visible = false
	UIStyle.titleTag(holder, "Tag", "SETTINGS", UDim2.fromOffset(-18, -30), UDim2.fromOffset(240, 52), nil, "star")

	local rows: { GuiObject } = {}
	local wide = (SIZE.X - 2 * MARGIN - (COLUMNS - 1) * GAP) // COLUMNS
	for index, setting in ipairs(SHOWN) do
		local column, line = (index - 1) % COLUMNS, (index - 1) // COLUMNS
		-- (the whole row is the button: easy to hit on a phone)
		local row = make("TextButton", { Name = setting.id, Text = "", AutoButtonColor = false, Position = UDim2.fromOffset(MARGIN + column * (wide + GAP), TOP + line * (ROW_H + GAP)),
			Size = UDim2.fromOffset(wide, ROW_H), BackgroundColor3 = ROW, BorderSizePixel = 0, Parent = body })
		UIFancy.corner(row, UDim.new(0, 14))
		local edge = UIFancy.outline(row, 2, C.white, 0.75)
		local textW = UDim2.new(1, -SWITCH.X - 56, 0, NAME + 8)
		local name = words(row, "Name", UDim2.fromOffset(20, if PHONE then 10 else 11), textW, NAME, 2, WHITE, UIStyle.heading())
		name.Text, name.TextXAlignment = setting.name, Enum.TextXAlignment.Left
		local about = words(row, "About", UDim2.fromOffset(20, if PHONE then 56 else 45), UDim2.new(1, -SWITCH.X - 56, 0, if PHONE then 64 else 26), TEXT, 0, SOFT)
		about.TextXAlignment, about.TextYAlignment = Enum.TextXAlignment.Left, if PHONE then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center
		about.TextWrapped, about.TextScaled = true, true
		make("UITextSizeConstraint", { MaxTextSize = TEXT, Parent = about })

		local track = make("Frame", { Name = "Switch", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -18, 0.5, 0), Size = UDim2.fromOffset(SWITCH.X, SWITCH.Y),
			BackgroundColor3 = WHITE, BorderSizePixel = 0, Parent = row })
		UIFancy.corner(track, UDim.new(0.5, 0))
		UIFancy.outline(track, 2)
		local fill = make("UIGradient", { Rotation = 90, Parent = track })
		local state = words(track, "State", UDim2.fromOffset(0, 0), UDim2.new(1, -SWITCH.Y, 1, 0), if PHONE then 32 else 21, 2, WHITE, UIStyle.heading())
		local knob = make("Frame", { Name = "Knob", AnchorPoint = Vector2.new(0, 0.5), Size = UDim2.fromOffset(SWITCH.Y - 10, SWITCH.Y - 10), BackgroundColor3 = WHITE,
			BorderSizePixel = 0, ZIndex = 3, Parent = track })
		UIFancy.corner(knob, UDim.new(0.5, 0))
		UIFancy.outline(knob, 2)

		local function has(): boolean
			local needs = if setting.pass then StoreConfig.attribute(setting.pass) else setting.attribute
			return needs == nil or player:GetAttribute(needs) ~= nil
		end
		local function draw(glide: boolean)
			local mine = has()
			local on = mine and player:GetAttribute(attributeOf(setting.id)) ~= true
			about.Text = if mine then setting.text else setting.needs or setting.text
			about.TextColor3 = if mine then SOFT else C.yellow
			fill.Color = if on then ColorSequence.new(GREEN, GREEN_DEEP) else ColorSequence.new(GREY, GREY_DEEP)
			state.Text = if on then "ON" else "OFF"
			state.Position = UDim2.fromOffset(if on then 4 else SWITCH.Y - 8, 0)
			edge.Color = if on then GREEN else C.white
			name.TextTransparency = if mine then 0 else 0.35
			local at = if on then UDim2.new(1, -SWITCH.Y + 5, 0.5, 0) else UDim2.new(0, 5, 0.5, 0)
			if glide then
				TweenService:Create(knob, TweenInfo.new(0.14), { Position = at }):Play()
			else
				knob.Position = at
			end
		end
		draw(false)
		player:GetAttributeChangedSignal(attributeOf(setting.id)):Connect(function()
			draw(holder.Visible)
		end)
		local needs = if setting.pass then StoreConfig.attribute(setting.pass) else setting.attribute
		if needs then
			player:GetAttributeChangedSignal(needs):Connect(function()
				draw(false)
			end)
		end
		local pressedAt = -math.huge
		row.Activated:Connect(function()
			-- (the server takes one change of a switch every 0.15 seconds)
			if not has() or os.clock() - pressedAt < 0.22 then
				return
			end
			pressedAt = os.clock()
			local off = player:GetAttribute(attributeOf(setting.id)) ~= true
			player:SetAttribute(attributeOf(setting.id), off) -- (at once; the server's own answer follows)
			if setting.id == "Music" then
				music:FireServer(off)
			else
				remote:FireServer(setting.id, off)
			end
		end)
		table.insert(rows, row)
	end

	-- REPLAY TUTORIAL
	do
		local column, line = #SHOWN % COLUMNS, #SHOWN // COLUMNS
		local row = make("Frame", { Name = "ReplayTutorial", Position = UDim2.fromOffset(MARGIN + column * (wide + GAP), TOP + line * (ROW_H + GAP)),
			Size = UDim2.fromOffset(wide, ROW_H), BackgroundColor3 = ROW, BorderSizePixel = 0, Parent = body })
		UIFancy.corner(row, UDim.new(0, 14))
		UIFancy.outline(row, 2, C.white, 0.75)
		local buttonW = if PHONE then 176 else 150
		local name = words(row, "Name", UDim2.fromOffset(20, if PHONE then 10 else 11), UDim2.new(1, -buttonW - 48, 0, NAME + 8), NAME, 2, WHITE, UIStyle.heading())
		name.Text, name.TextXAlignment = "REPLAY TUTORIAL", Enum.TextXAlignment.Left
		name.TextScaled = true
		make("UITextSizeConstraint", { MaxTextSize = NAME, Parent = name })
		local about = words(row, "About", UDim2.fromOffset(20, if PHONE then 56 else 45), UDim2.new(1, -buttonW - 48, 0, if PHONE then 64 else 26), TEXT, 0, SOFT)
		about.TextXAlignment, about.TextYAlignment = Enum.TextXAlignment.Left, if PHONE then Enum.TextYAlignment.Top else Enum.TextYAlignment.Center
		about.TextWrapped, about.TextScaled = true, true
		make("UITextSizeConstraint", { MaxTextSize = TEXT, Parent = about })
		local ABOUT = "From the start again. Each gift is given only once"
		about.Text = ABOUT
		local sureTill, saidTill = 0, 0
		local label: TextLabel
		local function rest()
			label.Text = "PLAY"
			about.Text, about.TextColor3 = ABOUT, SOFT
		end
		local request = ReplicatedStorage:WaitForChild(TutorialConfig.RemoteName) :: RemoteEvent
		local _, _, playLabel = UIFancy.button(row, "Play", "PLAY", UDim2.new(1, -18 - buttonW, 0.5, -SWITCH.Y / 2), UDim2.fromOffset(buttonW, SWITCH.Y), GREEN, GREEN_DEEP,
			if PHONE then 32 else 24, function()
				local now = os.clock()
				if now > sureTill then
					label.Text = "SURE?"
					sureTill = now + 3
				else
					sureTill = 0
					rest()
					request:FireServer(TutorialConfig.Requests.Replay)
					-- (the server says yes by starting the dream; it says no to somebody at a rack or in a meet)
					while player:GetAttribute(TutorialConfig.DreamAttribute) == nil and os.clock() - now < 1.5 do
						task.wait()
					end
					if player:GetAttribute(TutorialConfig.DreamAttribute) ~= nil then
						holder.Visible = false
						return
					end
					about.Text, about.TextColor3 = "Go to the lobby first, away from the racks", C.yellow
					saidTill = os.clock() + 3
				end
				task.delay(3.05, function()
					if os.clock() > sureTill and os.clock() > saidTill then
						rest()
					end
				end)
			end)
		label = playLabel
		table.insert(rows, row)
	end

	holder:GetPropertyChangedSignal("Visible"):Connect(function()
		PromptController.hide("Settings", holder.Visible)
	end)
	if PHONE then
		UIPhone.sides(gui, holder)
	end
	UIStyle.exitButton(holder, "Back", "BACK", UDim2.new(1, -150, 1, 20), function()
		holder.Visible = false
	end)
	UIScreen.adopt(gui, holder, { title = "SETTINGS", inPanel = true, picture = false, onOpen = function()
		UIMotion.stagger(rows, 0.03, 0.8)
	end })
	gui.Parent = player:WaitForChild("PlayerGui")

	-- The cog, right of the music note.
	local coins = player:WaitForChild("PlayerGui"):WaitForChild("Coins", 60)
	local badge = coins and coins:WaitForChild("Badge", 10)
	if badge and badge:IsA("GuiObject") then
		local tile = make("TextButton", { Name = "Settings", AutoButtonColor = false, Text = "", BackgroundColor3 = C.ink, BorderSizePixel = 0,
			Position = UDim2.new(1, 8 + BUTTON + 8, 0, 0), Size = UDim2.fromOffset(BUTTON, BUTTON), Parent = badge })
		UIFancy.outline(tile, 2, C.yellow)
		cog(tile, 30, WHITE, C.ink)
		tile.Activated:Connect(function()
			holder.Visible = not holder.Visible
		end)
	end
end

return SettingsMenu
