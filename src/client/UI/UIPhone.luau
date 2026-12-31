--!strict
--[[
	UIPhone
	Client / UI

	Helpers for the big menus' PHONE LAYOUTS (user 2026-12-23: "yea if its hard to read then yea"; Stats, Ranks, Daily
	Rewards and the Pass had words about 7 points high on a phone). A phone shrinks every screen to a little under half
	(UIStyle.fitToScreen), so a phone layout is WIDER and LOWER than the desktop one, shows less at once behind big tabs,
	and draws its pieces bigger. The desktop layouts are not touched.

		PANEL    the size a full menu's panel gets on a phone (it then fills the screen between the top bar and BACK)
		take     moves the pieces standing in a rectangle of the desktop layout into a box of their own, `scale` times as big
		sides    hides the coin chip the REWARDS and QUESTS buttons and the small quest list while the menu is open (half of them stuck out behind it)
		tabs     a row of big tabs; returns the buttons and a function that marks one as picked
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local C = UIStyle.Colours

local UIPhone = {}

UIPhone.PANEL = Vector2.new(1560, 585)
UIPhone.TEXT = 24 -- small words in a phone layout that are not in a scaled box

-- Roblox's own buttons lie over the top left corner of a panel that fills a phone (they hid "SKIP SPIN" and "LEGENDARY 6.8%",
-- Studio 2026-12-30). How far in from its left edge a panel's words must start to be clear of them, in the panel's own pixels;
-- 0 = they don't reach it. `wide`, `tall`: the panel's size before `scale`; it stands in the middle of the screen.
function UIPhone.besideRobloxButtons(wide: number, tall: number, scale: number): number
	local camera = workspace.CurrentCamera
	local space = if camera then camera.ViewportSize else Vector2.new(1920, 1080)
	local free = GuiService.TopbarInset
	if (space.Y - tall * scale) / 2 >= free.Max.Y then
		return 0
	end
	return math.max(0, (free.Min.X + 14 - (space.X - wide * scale) / 2) / scale)
end

-- A clear box at (x, y), its contents drawn `scale` times as big; `size` is counted before the scaling.
function UIPhone.box(parent: Instance?, name: string, x: number, y: number, size: Vector2, scale: number): (Frame, UIScale)
	local box = Instance.new("Frame")
	box.Name = name
	box.BackgroundTransparency = 1
	box.Position = UDim2.fromOffset(x, y)
	box.Size = UDim2.fromOffset(size.X, size.Y)
	local made = Instance.new("UIScale")
	made.Scale = scale
	made.Parent = box
	box.Parent = parent
	return box, made
end

function UIPhone.take(body: Instance, name: string, from: Vector2, to: Vector2, x: number, y: number, scale: number): Frame
	local pieces: { GuiObject } = {}
	for _, child in ipairs(body:GetChildren()) do
		if child:IsA("GuiObject") then
			local at = child.Position
			if at.X.Offset >= from.X and at.X.Offset < to.X and at.Y.Offset >= from.Y and at.Y.Offset < to.Y then
				table.insert(pieces, child)
			end
		end
	end
	local box = UIPhone.box(body, name, x, y, to - from, scale)
	for _, piece in ipairs(pieces) do
		piece.Position -= UDim2.fromOffset(from.X, from.Y)
		piece.Parent = box
	end
	return box
end

-- (shared by every menu: going straight from one menu to another, the first one closing must not bring the buttons back over
-- the second; Studio 2026-12-28, the Shop)
local hidden: { [Instance]: string } = {}
local openMenus: { [GuiObject]: boolean } = {}
function UIPhone.sides(gui: ScreenGui, holder: GuiObject)
	local function sync()
		local open = holder.Visible and gui.Enabled
		openMenus[holder] = if open then true else nil
		-- (the bottom bar too: a card like the luck wheel's fills a phone down to it. Required here: HudBar needs this one's
		-- neighbours to load first)
		local HudBar = require(script.Parent:WaitForChild("HudBar")) :: any
		HudBar.setMenuOpen("Phone " .. gui.Name, open)
		if next(openMenus) then
			local screens = Players.LocalPlayer:WaitForChild("PlayerGui")
			local coins = screens:FindFirstChild("Coins")
			if coins and coins:IsA("ScreenGui") and coins.Enabled then
				coins.Enabled = false
				hidden[coins] = "Enabled"
			end
			for _, at in ipairs({ { "DailyRewards", "Tab" }, { "DailyRewards", "BoostNote" }, { "Quests", "Tab" }, { "InviteFriends", "Tab" }, { "Store", "Tab" }, { "QuestTracker", "Box" }, { "Boosts", "Chips" } }) do
				local screen = screens:FindFirstChild(at[1])
				local piece = screen and screen:FindFirstChild(at[2], true)
				if piece and piece:IsA("GuiObject") and piece.Visible then
					piece.Visible = false
					hidden[piece] = "Visible"
				end
			end
		else
			for piece, property in pairs(hidden) do
				(piece :: any)[property] = piece:GetAttribute("Away") ~= true
			end
			table.clear(hidden)
		end
	end
	holder:GetPropertyChangedSignal("Visible"):Connect(sync)
	gui:GetPropertyChangedSignal("Enabled"):Connect(sync)
end

function UIPhone.tabs(parent: Instance, x: number, y: number, tabSize: Vector2, names: { { id: string, text: string } },
	onPick: (id: string) -> ()): ({ [string]: TextButton }, (id: string) -> ())
	local buttons: { [string]: TextButton } = {}
	for index, tab in ipairs(names) do
		local button = Instance.new("TextButton")
		button.Name = "Tab_" .. tab.id
		button.Position = UDim2.fromOffset(x + (index - 1) * (tabSize.X + 12), y)
		button.Size = UDim2.fromOffset(tabSize.X, tabSize.Y)
		button.BorderSizePixel = 0
		button.AutoButtonColor = true
		button.FontFace = UIStyle.heading()
		button.TextSize = 28
		button.Text = tab.text
		button.Parent = parent
		UIStyle.stroke(button, C.yellow, 2)
		button.Activated:Connect(function()
			onPick(tab.id)
		end)
		buttons[tab.id] = button
	end
	local function mark(id: string)
		for name, button in pairs(buttons) do
			button.BackgroundColor3 = if name == id then C.yellow else C.ink
			button.TextColor3 = if name == id then C.ink else C.white
		end
	end
	return buttons, mark
end

return UIPhone
