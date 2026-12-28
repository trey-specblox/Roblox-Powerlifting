--!strict
--[[
	IndexMenu
	Client / UI

	THE INDEX: the gym owner's binder that tells a player what everything in the game is (user 2026-12-23: "the gym owner
	can be in his office because he will have another interactive where players can ask about the index which is the index
	of stuff that tells players what everything is"). Opened only by talking to him (GymPeopleTalk): no button of its own
	on the screen. Its words are IndexConfig's.

		PAGES    down the left, one colour each (START HERE first); the page it was last on is remembered
		ENTRIES  the picked page's cards, scrolling: picture, name, what it is, its facts as chips, and where to find it
		PHONE    (UIPhone) the same two sides, fewer things at once and bigger words

	Looks only: nothing is asked of the server. A page's cards are made as it is opened, never all at once.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local IndexConfig = require(Shared:WaitForChild("Config"):WaitForChild("IndexConfig"))
local Gamepad = require(script.Parent:WaitForChild("Gamepad"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local UIScreen = require(script.Parent:WaitForChild("UIScreen"))
local UIPhone = require(script.Parent:WaitForChild("UIPhone"))
local MenuKeys = require(script.Parent:WaitForChild("MenuKeys"))
local C = UIStyle.Colours
local make = UIFancy.make

local IndexMenu = {}

local PHONE = UIStyle.isTouchOnly()
local PANEL = if PHONE then UIPhone.PANEL else Vector2.new(1060, 620)
local NAMES_WIDTH = if PHONE then 340 else 262
local NAME_HEIGHT, NAME_GAP = if PHONE then 66 else 40, if PHONE then 10 else 6
local TEXT, HEADING, SMALL = if PHONE then 28 else 20, if PHONE then 34 else 25, if PHONE then 24 else 17
local PICTURE = if PHONE then 116 else 88
local CARD, CARD_EDGE = Color3.fromRGB(20, 29, 66), Color3.fromRGB(58, 78, 140)
local PAD, BAR = 16, 10

local started = false
local holder: Frame
local show: (id: string) -> ()
local current: string? = nil

-- How high `text` stands in a column this wide.
local function heightOf(text: string, size: number, font: Font, width: number): number
	local params = Instance.new("GetTextBoundsParams")
	-- (a little narrower than it is: drawn smaller on a phone the letters round up, and a last word fell off the card)
	params.Text, params.Font, params.Size, params.Width = text, font, size, width * 0.95
	local ok, bounds = pcall(function()
		return TextService:GetTextBoundsAsync(params)
	end)
	return if ok then math.ceil(bounds.Y) + 4 else math.ceil(#text * size * 0.6 / width) * math.ceil(size * 1.25)
end

local function widthOf(text: string, size: number, font: Font): number
	local params = Instance.new("GetTextBoundsParams")
	params.Text, params.Font, params.Size, params.Width = text, font, size, 4000
	local ok, bounds = pcall(function()
		return TextService:GetTextBoundsAsync(params)
	end)
	return if ok then math.ceil(bounds.X) + 2 else math.ceil(#text * size * 0.62)
end

-- One entry's card at `y`, `width` wide; returns how high it is.
local function card(parent: Instance, entry: IndexConfig.Entry, colour: Color3, y: number, width: number): number
	local frame = make("Frame", {
		Name = "Entry", BackgroundColor3 = CARD, BorderSizePixel = 0, Position = UDim2.fromOffset(2, y), Parent = parent,
	})
	UIFancy.corner(frame, UDim.new(0, 12))
	UIFancy.outline(frame, 2, CARD_EDGE)
	local stripe = make("Frame", {
		Name = "Stripe", BackgroundColor3 = colour, BorderSizePixel = 0, Position = UDim2.fromOffset(8, 12), Size = UDim2.new(0, 6, 1, -24),
		Parent = frame,
	})
	UIFancy.corner(stripe, UDim.new(0, 3))
	local left = 14 + PAD
	if entry.icon then
		make("ImageLabel", {
			Name = "Picture", BackgroundTransparency = 1, Image = entry.icon, ScaleType = Enum.ScaleType.Fit,
			Position = UDim2.fromOffset(left - 4, 12), Size = UDim2.fromOffset(PICTURE, PICTURE), Parent = frame,
		})
		left += PICTURE + 8
	end
	local room = width - left - PAD
	local down = 11
	local headingHeight = math.ceil(HEADING * 1.25)
	local name = UIStyle.text(frame, "Title", UDim2.fromOffset(left, down), UDim2.fromOffset(room, headingHeight), HEADING, colour,
		UIStyle.heading(), Enum.TextXAlignment.Left)
	name.Text = entry.name
	down += headingHeight + 3
	local font = UIStyle.font(Enum.FontWeight.SemiBold)
	local textHeight = heightOf(Gamepad.say(entry.text), TEXT, font, room)
	local text = UIStyle.text(frame, "Words", UDim2.fromOffset(left, down), UDim2.fromOffset(room, textHeight), TEXT, C.white, font,
		Enum.TextXAlignment.Left)
	text.TextYAlignment = Enum.TextYAlignment.Top
	text.Text = Gamepad.say(entry.text)
	down += textHeight + 8
	-- The facts, side by side, on to a new row when one is full.
	local chipHeight, x = math.ceil(SMALL * 1.75), left
	local bold = UIStyle.font(Enum.FontWeight.Heavy)
	for i, fact in ipairs(entry.facts or {}) do
		local labelWidth, valueWidth = widthOf(fact.label, SMALL, bold), widthOf(fact.value, SMALL, bold)
		local chipWidth = labelWidth + valueWidth + 30
		if i > 1 and x + chipWidth > width - PAD then
			x = left
			down += chipHeight + 6
		end
		local chip = make("Frame", {
			Name = "Fact", BackgroundColor3 = C.navyDeep, BorderSizePixel = 0, Position = UDim2.fromOffset(x, down),
			Size = UDim2.fromOffset(chipWidth, chipHeight), Parent = frame,
		})
		UIFancy.corner(chip, UDim.new(0, 7))
		local label = UIStyle.text(chip, "Label", UDim2.fromOffset(10, 0), UDim2.new(0, labelWidth + 2, 1, 0), SMALL, colour, bold,
			Enum.TextXAlignment.Left)
		label.TextWrapped = false
		label.Text = fact.label
		local value = UIStyle.text(chip, "Value", UDim2.fromOffset(labelWidth + 20, 0), UDim2.new(0, valueWidth + 2, 1, 0), SMALL, C.white,
			bold, Enum.TextXAlignment.Left)
		value.TextWrapped = false
		value.Text = fact.value
		x += chipWidth + 8
	end
	if entry.facts and #entry.facts > 0 then
		down += chipHeight + 7
	end
	if entry.where then
		local line = math.ceil(SMALL * 1.4)
		local where = UIStyle.text(frame, "Where", UDim2.fromOffset(left, down), UDim2.fromOffset(room, line), SMALL,
			Color3.fromRGB(184, 196, 230), UIStyle.font(Enum.FontWeight.Bold, true), Enum.TextXAlignment.Left)
		where.Text = "WHERE:  " .. entry.where
		down += line + 2
	end
	local height = math.max(down + 9, if entry.icon then PICTURE + 24 else 0)
	frame.Size = UDim2.fromOffset(width, height)
	return height
end

-- Opens the binder, on page `id` (nil: the page it was last on).
function IndexMenu.open(id: string?)
	if not started or MenuKeys.isOnTurn() then
		return
	end
	MenuKeys.closeMenus()
	holder.Visible = true
	show(id or current or IndexConfig.Pages[1].id)
end

function IndexMenu.start()
	if started then
		return
	end
	local gui = make("ScreenGui", { Name = "Index", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 6 })
	UIStyle.fitToScreen(gui)
	local panel, body = UIStyle.panel(gui, "Panel", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(PANEL.X, PANEL.Y))
	holder = panel
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Visible = false
	local function close()
		holder.Visible = false
	end
	UIStyle.titleTag(holder, "Tag", "THE INDEX", UDim2.fromOffset(-18, -30), UDim2.fromOffset(300, 52), nil, "star")
	UIStyle.exitButton(holder, "Back", "BACK", UDim2.new(1, -150, 1, 20), close)
	UIScreen.adopt(gui, holder, { title = "THE INDEX", accent = C.yellow, picture = false })
	MenuKeys.onCloseMenus(close)
	if PHONE then
		UIPhone.sides(gui, holder)
	end

	local top = if PHONE then 44 else 48
	local names = make("ScrollingFrame", {
		Name = "Pages", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(20, top),
		Size = UDim2.fromOffset(NAMES_WIDTH, PANEL.Y - top - 20), ScrollBarThickness = if PHONE then 8 else 0,
		ScrollBarImageColor3 = C.yellow, ScrollingDirection = Enum.ScrollingDirection.Y,
		CanvasSize = UDim2.fromOffset(0, #IndexConfig.Pages * (NAME_HEIGHT + NAME_GAP)), Parent = body,
	})
	local listLeft = 20 + NAMES_WIDTH + 18
	local listWidth = PANEL.X - listLeft - 20
	local list = make("ScrollingFrame", {
		Name = "Entries", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(listLeft, top),
		Size = UDim2.fromOffset(listWidth, PANEL.Y - top - 20), ScrollBarThickness = BAR, ScrollBarImageColor3 = C.yellow,
		ScrollingDirection = Enum.ScrollingDirection.Y, CanvasSize = UDim2.new(), Parent = body,
	})

	local buttons: { [string]: { button: TextButton, text: TextLabel, colour: Color3 } } = {}
	for i, page in ipairs(IndexConfig.Pages) do
		local button = make("TextButton", {
			Name = page.id, BackgroundColor3 = CARD, BorderSizePixel = 0, AutoButtonColor = true, Text = "",
			Position = UDim2.fromOffset(2, (i - 1) * (NAME_HEIGHT + NAME_GAP) + 2), Size = UDim2.fromOffset(NAMES_WIDTH - 14, NAME_HEIGHT),
			Parent = names,
		})
		UIFancy.corner(button, UDim.new(0, 10))
		local stripe = make("Frame", {
			Name = "Stripe", BackgroundColor3 = page.colour, BorderSizePixel = 0, Position = UDim2.fromOffset(8, 9),
			Size = UDim2.new(0, 6, 1, -18), Parent = button,
		})
		UIFancy.corner(stripe, UDim.new(0, 3))
		local text = UIStyle.text(button, "Text", UDim2.fromOffset(24, 0), UDim2.new(1, -28, 1, 0), if PHONE then 25 else 19, C.white,
			UIStyle.heading(), Enum.TextXAlignment.Left)
		text.TextWrapped = false
		text.Text = page.title
		button.Activated:Connect(function()
			show(page.id)
		end)
		buttons[page.id] = { button = button, text = text, colour = page.colour }
	end

	local drawing = 0
	function show(id: string)
		local page = IndexConfig.Pages[1]
		for _, one in ipairs(IndexConfig.Pages) do
			if one.id == id then
				page = one
			end
		end
		current = page.id
		for name, one in pairs(buttons) do
			local picked = name == page.id
			one.button.BackgroundColor3 = if picked then one.colour else CARD
			one.text.TextColor3 = if picked then C.ink else C.white
		end
		drawing += 1
		local mine = drawing
		for _, child in ipairs(list:GetChildren()) do
			child:Destroy()
		end
		list.CanvasPosition = Vector2.zero
		local y = 2
		for _, entry in ipairs(page.entries) do
			-- (measuring words waits a moment the first time: another page may have been picked meanwhile)
			local stage = Instance.new("Folder")
			local height = card(stage, entry, page.colour, y, listWidth - BAR - 10)
			if drawing ~= mine then
				stage:Destroy()
				return
			end
			for _, made in ipairs(stage:GetChildren()) do
				made.Parent = list
			end
			stage:Destroy()
			y += height + 10
			list.CanvasSize = UDim2.fromOffset(0, y)
		end
	end

	started = true
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
end

return IndexMenu
