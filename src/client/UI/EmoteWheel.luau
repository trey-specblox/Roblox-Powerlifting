--!strict
--[[
	EmoteWheel
	Client / UI

	The emote wheel (EmoteConfig; user 2026-11-11: "Emote wheel on a key", 8 gym emotes, collected), and the pages for
	everything else you collect (LoadoutConfig; user 2026-11-12: "In the "emotes" section, add a Arrow, and a indicator
	that tells users that they can switch between emotes, Entrances, celebrations etc. And they can collect them. Give the
	user 3 slots ... 1st attempt celebration, 2nd attempt celebration 3rd attempt. Do the same for walk outs").

	B (or EMOTES on the bottom bar) opens it. It is a full menu like the others (user 2026-11-29: "overhaul the emote panel
	as well, make it in the style of the others, but with its own personality"): a UIStyle panel given the shared look by
	UIScreen.adopt (cut-out title, open motion, the bottom bar stepping aside), and its personality is a DJ HYPE DECK
	(UIScreen "deck": a black deck casing with party lights), as the emotes, walk-outs and celebrations are the show-off
	side of the game and Hype Man hands them out. Inside (the kit's chunky gradient buttons, outlined Fredoka text, glows):

		pads         EMOTES · WALK-OUTS · CELEBRATIONS · FAILS across the top as a deck's pads, the open one lit purple
		speakers     a speaker cabinet each side: a tweeter, a woofer whose cone thumps to a beat, its dust cap the gold
		             < or > page arrow, and a level meter bouncing under it
		EMOTES       a spinning record: the ring of round buttons on it (the ones you have in their rarity's colour,
		             the others dark and locked, "win it at Hype Man"), the record's label in the middle saying what you
		             point at, a tonearm resting on its edge. Pick one and your character does it for everyone; walking
		             ends it.
		the others   three slot circles in a row, 1ST / 2ND / 3RD ATTEMPT, each showing what is in it; under them your
		             collection (the ones you have lit, the rest dark and locked); under that the deck's LCD display
		             saying what you point at, and WATCH (CelebrationViewer, all of them played on your avatar).
		             Click a slot, then one you have: it goes in that slot.
		BACK         the panel's own BACK, as every menu; a tap outside the panel also closes it (phones).

	It only asks: the server checks the emote is yours (EmoteRemotes.PlayEmote) and that you own what goes in a slot
	(CelebrationRemotes SetLoadoutSlot). It also plays every emote's sound, locked to the animation, for whoever does one
	nearby (client CelebrationFx). Sounds: a tick on every page or slot click, a drop when a slot is filled.
	PERFORMANCE: nothing runs while the panel is closed but one key listener; the record's spin, the woofers' thump, the
	arrows' pulse and the level meters (10 bars, a tween each half beat) run only while it is open.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local EmoteConfig = require(ConfigFolder:WaitForChild("EmoteConfig"))
local GearStatsConfig = require(ConfigFolder:WaitForChild("GearStatsConfig"))
local LoadoutConfig = require(ConfigFolder:WaitForChild("LoadoutConfig"))
local LocalMeetConfig = require(ConfigFolder:WaitForChild("LocalMeetConfig"))
local MusicConfig = require(ConfigFolder:WaitForChild("MusicConfig"))
local EmoteRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("EmoteRemotes"))
local CelebrationRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("CelebrationRemotes"))

local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local UIPhone = require(script.Parent:WaitForChild("UIPhone"))
local UIScreen = require(script.Parent:WaitForChild("UIScreen"))
local UIMotion = require(script.Parent:WaitForChild("UIMotion"))
local MenuKeys = require(script.Parent:WaitForChild("MenuKeys"))
local HudBar = require(script.Parent:WaitForChild("HudBar"))
local CelebrationViewer = require(script.Parent:WaitForChild("CelebrationViewer"))
local CelebrationFx = require(script.Parent.Parent:WaitForChild("Meet"):WaitForChild("CelebrationFx"))
local C = UIStyle.Colours
local SIZES = UIStyle.TextSizes

local EmoteWheel = {}

-- Under the GEAR tab (each tab sits 72 px under the one above).
local TAB_OFFSET_Y = 216
-- The panel (design pixels; UIStyle.fitToScreen shrinks it on small screens) and its accent (the bottom bar's EMOTES).
local PANEL_WIDTH, PANEL_HEIGHT = 1040, 640
local CX = PANEL_WIDTH / 2
local ACCENT = Color3.fromRGB(170, 90, 255)
local PINK = Color3.fromRGB(255, 96, 196)
-- The pads across the top.
local PAD_W, PAD_H, PAD_GAP, PAD_Y = 168, 46, 10, 18
-- The speaker cabinets either side (in a cabinet: the tweeter's and woofer's centres, the level meter's floor).
local SPEAKER_W, SPEAKER_X, SPEAKER_TOP, SPEAKER_H = 160, 24, 84, 532
local TWEETER, TWEETER_Y = 64, 70
local WOOFER, WOOFER_Y = 140, 250
local ARROW = 78
local EQ_BARS, EQ_W, EQ_GAP, EQ_BOTTOM, EQ_MAX = 5, 18, 8, 504, 150
-- The beat the woofers and meters keep (124 a minute).
local BEAT = 60 / 124
-- The record (EMOTES): the platter's size and centre, the ring of emotes on it, the label in the middle.
local PLATTER, PLATTER_Y = 536, 352
local SLOT = 118
-- (the emotes' records, as big as they can be side by side without touching: eight had 126, eleven have 111)
local RADIUS = if #EmoteConfig.List <= 8 then 186 else 206
local EMOTE_RECORD = math.min(126, math.floor(2 * RADIUS * math.sin(math.pi / #EmoteConfig.List)) - 5)
local HUB = 164
-- The other pages: the three slots in a row, the collection under them (round cells, five a row, two rows showing, it
-- scrolls), then the LCD display and WATCH.
local SLOTS_Y, SLOT_STEP = 180, 170
local CELL = 100
local CELL_GAP = 10
local GRID_COLUMNS = 5
-- (a phone draws the panel at two fifths: its small words were 5 to 8 points high, Studio 2026-12-28)
local PHONE = UIStyle.isTouchOnly()
local GRID_TOP = 266
local GRID_HEIGHT = 2 * CELL + CELL_GAP + 6
local LCD_X, LCD_Y, LCD_W, LCD_H = CX - 300, 500, 440, 96
local LCD_TEXT = Color3.fromRGB(130, 250, 220)
local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(12, 12, 16)
local FREE_COLOUR = Color3.fromRGB(150, 196, 255)
local GOLD_TOP = Color3.fromRGB(255, 226, 92)
local GOLD_BOTTOM = Color3.fromRGB(232, 150, 20)
local LOCKED_TOP = Color3.fromRGB(64, 70, 86)
local LOCKED_BOTTOM = Color3.fromRGB(30, 33, 44)
local BAD = Color3.fromRGB(255, 120, 120)
local TITLE_FONT = Font.new("rbxasset://fonts/families/FredokaOne.json", Enum.FontWeight.Bold)

type SlotButton = { button: TextButton, record: any, badge: Frame, badgeFill: UIGradient, glow: UIShadow, pop: UIScale }
type Cell = { button: TextButton, record: any, item: LoadoutConfig.Item }

local started = false
local remotes: EmoteRemotes.RemoteSet? = nil
local spinRemotes: CelebrationRemotes.SpinRemotes? = nil
local wheel: Frame? = nil -- (the panel's holder)
local hubTitle: TextLabel? = nil
local hubText: TextLabel? = nil
local lcdTitle: TextLabel? = nil
local lcdText: TextLabel? = nil
local emotePage: Frame? = nil
local loadoutPage: Frame? = nil
local grid: ScrollingFrame? = nil
local chips: { [string]: { fill: UIGradient, label: TextLabel, glow: UIShadow, led: Frame, button: TextButton } } = {}
-- What moves while it is open (the record's spin, the woofers' thump, the arrows' pulse), and the level meters' bars.
local liveTweens: { Tween } = {}
local eqBars: { Frame } = {}
local speakers: { Frame } = {}
local hubFrame: Frame? = nil
local openToken = 0
local sounds: { [string]: Sound } = {}
local emoteSlots: { [string]: { record: any, button: TextButton } } = {}
local slotButtons: { SlotButton } = {}
local cells: { Cell } = {}
local owned: { [string]: boolean } = {}
-- What the server last said they own and have in their slots (LoadoutConfig.Kinds), and the page and slot open.
local ownedLoadout: { [string]: { [string]: boolean } } = {}
local slotIds: { [string]: { string } } = {}
local page = "Emote"
local selectedSlot = 1
local asking = false

for _, kind in ipairs(LoadoutConfig.Kinds) do
	ownedLoadout[kind] = { [LoadoutConfig.defaultOf(kind)] = true }
	local default = LoadoutConfig.defaultOf(kind)
	slotIds[kind] = { default, default, default }
end

local function rarityColour(rarity: string): Color3
	for _, entry in ipairs(GearStatsConfig.Rarities) do
		if entry.id == rarity then
			return entry.colour
		end
	end
	return FREE_COLOUR
end

local function itemOf(kind: string, id: string): LoadoutConfig.Item?
	for _, item in ipairs(LoadoutConfig.items(kind)) do
		if item.id == id then
			return item
		end
	end
	return nil
end

local function play(name: string)
	local sound = sounds[name]
	if sound then
		sound.TimePosition = 0
		sound:Play()
	end
end

local function outlined(parent: Instance, name: string, text: string, size: number, position: UDim2, frameSize: UDim2): TextLabel
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Position = position
	label.Size = frameSize
	label.FontFace = TITLE_FONT
	label.TextSize = size
	label.TextColor3 = WHITE
	label.TextWrapped = true
	label.Text = text
	label.Parent = parent
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Color = INK
	stroke.LineJoinMode = Enum.LineJoinMode.Round
	stroke.Parent = label
	return label
end

local function round(target: GuiObject)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = target
end

-- A round, chunky button in the kit's style: a gradient fill, a thick dark outline and a soft shine over the top half.
local function roundButton(parent: Instance, name: string, size: number, position: UDim2): (TextButton, UIGradient, UIStroke)
	local button = Instance.new("TextButton")
	button.Name = name
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = position
	button.Size = UDim2.fromOffset(size, size)
	button.BackgroundColor3 = WHITE
	button.AutoButtonColor = false
	button.Text = ""
	button.Parent = parent
	round(button)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 3
	stroke.Color = INK
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = button
	local fill = Instance.new("UIGradient")
	fill.Rotation = 90
	fill.Parent = button
	local shine = Instance.new("Frame")
	shine.Name = "Shine"
	shine.BackgroundColor3 = WHITE
	shine.BorderSizePixel = 0
	shine.Position = UDim2.fromScale(0.12, 0.06)
	shine.Size = UDim2.fromScale(0.76, 0.42)
	shine.Parent = button
	round(shine)
	local shineFade = Instance.new("UIGradient")
	shineFade.Rotation = 90
	shineFade.Transparency = NumberSequence.new(0.55, 1)
	shineFade.Parent = shine
	return button, fill, stroke
end

-- Grows a little under the pointer.
local function hoverPop(button: GuiObject, onEnter: (() -> ())?): UIScale
	local pop = Instance.new("UIScale")
	pop.Parent = button
	button.MouseEnter:Connect(function()
		TweenService:Create(pop, TweenInfo.new(0.12), { Scale = 1.08 }):Play()
		if onEnter then
			onEnter()
		end
	end)
	button.MouseLeave:Connect(function()
		TweenService:Create(pop, TweenInfo.new(0.12), { Scale = 1 }):Play()
	end)
	return pop
end

--[[
	A mini vinyl record (user 2026-11-29: the pale circles with small text were to "change up"; they picked mini records):
	every emote, attempt slot and collection piece is a small black grooved record with a shine, its round label in the
	piece's rarity colour, the name across it in large outlined text, a small pill at the bottom (its rarity, LOCKED, or
	which attempts it is on) and a padlock at the top when locked. Under the pointer the record spins once.
]]
type Record = { button: TextButton, labelFill: UIGradient, ring: UIStroke, name: TextLabel, pill: Frame, tag: TextLabel,
	lock: Frame }
local GROOVE = Color3.fromRGB(18, 18, 22)
local LOCK_METAL = Color3.fromRGB(214, 216, 224)

local function recordButton(parent: Instance, id: string, size: number, position: UDim2, title: string): Record
	local button = Instance.new("TextButton")
	button.Name = id
	button.AnchorPoint = Vector2.new(0.5, 0.5)
	button.Position = position
	button.Size = UDim2.fromOffset(size, size)
	button.BackgroundColor3 = WHITE
	button.AutoButtonColor = false
	button.Text = ""
	button.Parent = parent
	round(button)
	local ring = Instance.new("UIStroke")
	ring.Thickness = 3
	ring.Color = INK
	ring.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ring.Parent = button
	local sheen = Instance.new("UIGradient")
	sheen.Rotation = 45
	sheen.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, GROOVE), ColorSequenceKeypoint.new(0.36, GROOVE),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(86, 86, 102)), ColorSequenceKeypoint.new(0.64, GROOVE),
		ColorSequenceKeypoint.new(1, GROOVE),
	})
	sheen.Parent = button
	for _, share in ipairs({ 0.9, 0.8 }) do
		local groove = Instance.new("Frame")
		groove.Name = "Groove"
		groove.AnchorPoint = Vector2.new(0.5, 0.5)
		groove.Position = UDim2.fromScale(0.5, 0.5)
		groove.Size = UDim2.fromScale(share, share)
		groove.BackgroundTransparency = 1
		groove.Parent = button
		round(groove)
		local line = Instance.new("UIStroke")
		line.Thickness = 1
		line.Color = WHITE
		line.Transparency = 0.84
		line.Parent = groove
	end
	-- the round label in the middle, in the rarity's colour
	local label = Instance.new("Frame")
	label.Name = "Label"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.5)
	label.Size = UDim2.fromScale(0.64, 0.64)
	label.BackgroundColor3 = WHITE
	label.BorderSizePixel = 0
	label.Parent = button
	round(label)
	local labelEdge = Instance.new("UIStroke")
	labelEdge.Thickness = 2
	labelEdge.Color = INK
	labelEdge.Parent = label
	local labelFill = Instance.new("UIGradient")
	labelFill.Rotation = 90
	labelFill.Parent = label
	-- the name, large, across the whole record
	local name = outlined(button, "Name", title, 20, UDim2.new(0.05, 0, 0.5, -size * 0.2), UDim2.new(0.9, 0, 0, size * 0.4))
	name.TextScaled = true
	name.ZIndex = 2
	local nameSize = Instance.new("UITextSizeConstraint")
	nameSize.MaxTextSize = math.floor(size * (if PHONE then 0.2 else 0.17))
	nameSize.Parent = name
	-- the pill at the bottom
	local pill = Instance.new("Frame")
	pill.Name = "Pill"
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = UDim2.new(0.5, 0, 1, -size * 0.12)
	pill.Size = if PHONE then UDim2.fromOffset(size * 0.8, size * 0.24) else UDim2.fromOffset(size * 0.66, math.max(15, size * 0.17))
	pill.BackgroundColor3 = INK
	pill.ZIndex = 3
	pill.Parent = button
	round(pill)
	local pillEdge = Instance.new("UIStroke")
	pillEdge.Thickness = 1.5
	pillEdge.Color = WHITE
	pillEdge.Transparency = 0.55
	pillEdge.Parent = pill
	local tag = Instance.new("TextLabel")
	tag.Name = "Tag"
	tag.BackgroundTransparency = 1
	tag.Position = UDim2.fromOffset(4, 1)
	tag.Size = UDim2.new(1, -8, 1, -2)
	tag.FontFace = TITLE_FONT
	tag.TextScaled = true
	tag.TextColor3 = WHITE
	tag.Text = ""
	tag.ZIndex = 3
	tag.Parent = pill
	local tagSize = Instance.new("UITextSizeConstraint")
	tagSize.MaxTextSize = if PHONE then 25 else 13
	tagSize.Parent = tag
	-- the padlock at the top (its shackle behind its body)
	local lock = Instance.new("Frame")
	lock.Name = "Lock"
	lock.AnchorPoint = Vector2.new(0.5, 0.5)
	lock.Position = UDim2.new(0.5, 0, 0, size * 0.13)
	lock.Size = UDim2.fromOffset(size * 0.17, size * 0.2)
	lock.BackgroundTransparency = 1
	lock.ZIndex = 3
	lock.Parent = button
	local shackle = Instance.new("Frame")
	shackle.Name = "Shackle"
	shackle.AnchorPoint = Vector2.new(0.5, 0)
	shackle.Position = UDim2.fromScale(0.5, 0)
	shackle.Size = UDim2.fromScale(0.66, 0.7)
	shackle.BackgroundTransparency = 1
	shackle.ZIndex = 3
	shackle.Parent = lock
	round(shackle)
	local shackleLine = Instance.new("UIStroke")
	shackleLine.Thickness = math.max(2, size * 0.03)
	shackleLine.Color = LOCK_METAL
	shackleLine.Parent = shackle
	local body = Instance.new("Frame")
	body.Name = "Body"
	body.AnchorPoint = Vector2.new(0.5, 1)
	body.Position = UDim2.fromScale(0.5, 1)
	body.Size = UDim2.fromScale(1, 0.58)
	body.BackgroundColor3 = LOCK_METAL
	body.BorderSizePixel = 0
	body.ZIndex = 4
	body.Parent = lock
	local bodyCorner = Instance.new("UICorner")
	bodyCorner.CornerRadius = UDim.new(0, 3)
	bodyCorner.Parent = body
	local bodyEdge = Instance.new("UIStroke")
	bodyEdge.Thickness = 2
	bodyEdge.Color = INK
	bodyEdge.Parent = body
	-- under the pointer the record spins once (its shine goes round)
	local spinning = false
	button.MouseEnter:Connect(function()
		if spinning then
			return
		end
		spinning = true
		sheen.Rotation = 45
		local spin = TweenService:Create(sheen, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Rotation = 405 })
		spin.Completed:Once(function()
			sheen.Rotation = 45
			spinning = false
		end)
		spin:Play()
	end)
	return { button = button, labelFill = labelFill, ring = ring, name = name, pill = pill, tag = tag, lock = lock }
end

-- Lights a record in `colour` (nil: locked, grey with the padlock), with `tag` on its pill (nil or "": no pill).
local function setRecord(record: Record, colour: Color3?, tag: string?, tagColour: Color3?)
	if colour then
		record.labelFill.Color = ColorSequence.new(colour:Lerp(WHITE, 0.3), colour:Lerp(INK, 0.25))
	else
		record.labelFill.Color = ColorSequence.new(LOCKED_TOP, LOCKED_BOTTOM)
	end
	record.name.TextTransparency = if colour then 0 else 0.3
	record.lock.Visible = colour == nil
	record.pill.Visible = tag ~= nil and tag ~= ""
	record.tag.Text = tag or ""
	record.tag.TextColor3 = tagColour or WHITE
end

-- What you point at: on the record's label (EMOTES) and on the LCD display (the other pages).
local function setHub(text: string, colour: Color3?)
	local label = hubText
	if label then
		label.Text = text
		label.TextColor3 = colour or WHITE
	end
	local screenText = lcdText
	if screenText then
		screenText.Text = text
		screenText.TextColor3 = if colour then colour:Lerp(WHITE, 0.35) else LCD_TEXT
	end
end

local function countOwned(kind: string): (number, number)
	local have, total = 0, 0
	for _, item in ipairs(LoadoutConfig.items(kind)) do
		if not ownedLoadout[kind][item.id] and LoadoutConfig.isAway(kind, item.id) then
			continue
		end
		total += 1
		if ownedLoadout[kind][item.id] then
			have += 1
		end
	end
	return have, total
end

-- A 2nd attempt has no walk out at a Local meet (LocalMeetConfig.Quick): say where this one plays.
local function slotLine(index: number): string
	return if page == "Entrance" and LocalMeetConfig.Quick.AtBarAttempts[index] then "Regional and up" else ""
end

-- A dance with a song (EmoteConfig `looped`) starts on `figure`: whether this screen plays its song. One at a time, none for
-- somebody who turned the music off or is out of its hearing; the area's own music steps back until it is over (MusicPlayer).
local DANCE_HEARD = 60
local dancing = false
local function danceSong(figure: Model): boolean
	local player = Players.LocalPlayer
	local root = figure:FindFirstChild("HumanoidRootPart")
	local camera = workspace.CurrentCamera
	if dancing or player:GetAttribute(MusicConfig.OffAttribute) == true or root == nil or not root:IsA("BasePart")
		or camera == nil or (camera.CFrame.Position - root.Position).Magnitude > DANCE_HEARD then
		return false
	end
	dancing = true
	player:SetAttribute(MusicConfig.DanceMusicAttribute, true)
	task.spawn(function()
		local waited = 0
		repeat -- (its sound comes with the animation, 2.5 s at the latest, and is gone when they stop)
			waited += task.wait(0.2)
		until root.Parent == nil or (root:FindFirstChild("CelebrationSoundtrack") == nil and waited > 3) or waited > 20
		dancing = false
		player:SetAttribute(MusicConfig.DanceMusicAttribute, nil)
	end)
	return true
end

-- What the hub says on a slot page when nothing is pointed at.
local function hubForPage()
	if page == "Emote" then
		local have = 0
		for _, emote in ipairs(EmoteConfig.List) do
			if owned[emote.id] then
				have += 1
			end
		end
		setHub(string.format("%d / %d collected\nPick one", have, #EmoteConfig.List))
		return
	end
	local have, total = countOwned(page)
	local item = itemOf(page, slotIds[page][selectedSlot])
	setHub(string.format("%d / %d collected\n%s:\n%s", have, total, LoadoutConfig.SlotNames[selectedSlot],
		if item then item.name else "?") .. (if slotLine(selectedSlot) ~= "" then "\n" .. slotLine(selectedSlot) else ""))
end

-- Lights the emotes you have, darkens the others.
local function refreshEmotes()
	for id, slot in pairs(emoteSlots) do
		local emote = EmoteConfig.byId[id]
		local have = owned[id] == true
		setRecord(slot.record, if have then rarityColour(emote.rarity) else nil,
			if have then string.upper(emote.rarity) else "LOCKED")
	end
end

-- Draws the three slots and the collection of the open page.
local function refreshLoadout()
	if page == "Emote" then
		return
	end
	for index, slot in ipairs(slotButtons) do
		local item = itemOf(page, slotIds[page][index])
		setRecord(slot.record, rarityColour(if item then item.rarity else "Default"), if item then string.upper(item.rarity) else nil)
		slot.record.name.Text = if item then string.upper(item.name) else "?"
		local chosen = index == selectedSlot
		slot.badgeFill.Color = if chosen then ColorSequence.new(GOLD_TOP, GOLD_BOTTOM)
			else ColorSequence.new(Color3.fromRGB(70, 78, 96), Color3.fromRGB(34, 38, 50))
		slot.record.ring.Color = if chosen then GOLD_TOP else INK
		slot.record.ring.Thickness = if chosen then 5 else 3
		slot.glow.Enabled = chosen
	end
	-- The collection: the ones you have first, then the locked ones (each in rarity order).
	local list = grid
	if list == nil then
		return
	end
	for _, cell in ipairs(cells) do
		cell.button:Destroy()
	end
	table.clear(cells)
	local items = LoadoutConfig.items(page)
	local order = 0
	for pass = 1, 2 do
		for _, item in ipairs(items) do
			local have = ownedLoadout[page][item.id] == true
			if (pass == 1) == have and (have or not LoadoutConfig.isAway(page, item.id)) then
				order += 1
				local record = recordButton(list, item.id, CELL, UDim2.new(), string.upper(item.name))
				local button = record.button
				-- (The grid places it: no centring anchor.)
				button.AnchorPoint = Vector2.zero
				button.LayoutOrder = order
				if have then
					-- which attempts it is on: "ON 1ST" for one, "ON 1·2·3" for more (the long form didn't fit the pill)
					local inSlots = {}
					for index, id in ipairs(slotIds[page]) do
						if id == item.id then
							table.insert(inSlots, index)
						end
					end
					if #inSlots > 0 then
						local on = if #inSlots == 1 then ({ "1ST", "2ND", "3RD" })[inSlots[1]] else table.concat(inSlots, "·")
						setRecord(record, rarityColour(item.rarity), "ON " .. on, GOLD_TOP)
					else
						setRecord(record, rarityColour(item.rarity), string.upper(item.rarity))
					end
				else
					setRecord(record, nil, "LOCKED")
				end
				hoverPop(button, function()
					if have then
						setHub(string.format("%s\nput it on your\n%s", string.upper(item.name), LoadoutConfig.SlotNames[selectedSlot]),
							rarityColour(item.rarity))
					else
						setHub(string.format("%s\n%s\nwin it at Russ Swole", string.upper(item.name), string.upper(item.rarity)),
							rarityColour(item.rarity))
					end
				end)
				button.MouseLeave:Connect(hubForPage)
				local kind = page
				button.Activated:Connect(function()
					task.spawn(EmoteWheel.equip, kind, item.id)
				end)
				table.insert(cells, { button = button, record = record, item = item })
			end
		end
	end
end

-- Takes the server's view of what they own and have in their slots.
local function takeView(view: any)
	if typeof(view) ~= "table" then
		return
	end
	if typeof(view.emotes) == "table" then
		table.clear(owned)
		for _, id in ipairs(view.emotes) do
			owned[id] = true
		end
	end
	for _, kind in ipairs(LoadoutConfig.Kinds) do
		local list = if typeof(view.owned) == "table" then view.owned[kind] else nil
		if typeof(list) == "table" then
			local set = { [LoadoutConfig.defaultOf(kind)] = true }
			for _, id in ipairs(list) do
				set[id] = true
			end
			ownedLoadout[kind] = set
		end
		local slots = if typeof(view.slots) == "table" then view.slots[kind] else nil
		if typeof(slots) == "table" then
			for index = 1, LoadoutConfig.Slots do
				local id = slots[index]
				slotIds[kind][index] = if typeof(id) == "string" then id else LoadoutConfig.defaultOf(kind)
			end
		end
	end
end

local function close()
	local frame = wheel
	if frame and frame.Visible then
		frame.Visible = false
	end
	openToken += 1
	for _, live in ipairs(liveTweens) do
		live:Pause()
	end
end

-- The level meters, each bar jumping to a new height every half beat (higher on the beat) while the panel is open.
local function runMeters(token: number)
	task.spawn(function()
		local half = 0
		while openToken == token do
			half += 1
			for _, bar in ipairs(eqBars) do
				local level = math.random() * 0.65 + (if half % 2 == 1 then 0.35 else 0)
				TweenService:Create(bar, TweenInfo.new(BEAT * 0.45, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
					{ Size = UDim2.fromOffset(EQ_W, 14 + level * (EQ_MAX - 14)) }):Play()
			end
			task.wait(BEAT / 2)
		end
	end)
end

-- Shows a page: the ring of emotes, or a kind's three slots and collection.
local function showPage(newPage: string)
	page = newPage
	-- the open page's pad lit up purple and glowing, its light on; the others dark rubber
	for name, chip in pairs(chips) do
		local on = name == newPage
		chip.fill.Color = if on then ColorSequence.new(ACCENT:Lerp(WHITE, 0.3), ACCENT:Lerp(INK, 0.3))
			else ColorSequence.new(Color3.fromRGB(58, 60, 72), Color3.fromRGB(24, 25, 32))
		chip.label.TextTransparency = if on then 0 else 0.35
		chip.glow.Enabled = on
		chip.led.BackgroundColor3 = if on then WHITE else Color3.fromRGB(70, 60, 90)
	end
	if hubTitle then
		hubTitle.Text = LoadoutConfig.Titles[newPage]
	end
	if lcdTitle then
		lcdTitle.Text = LoadoutConfig.Titles[newPage]
	end
	if emotePage then
		emotePage.Visible = newPage == "Emote"
	end
	if loadoutPage then
		loadoutPage.Visible = newPage ~= "Emote"
	end
	if newPage == "Emote" then
		refreshEmotes()
	else
		if grid then
			grid.CanvasPosition = Vector2.zero
		end
		refreshLoadout()
	end
	hubForPage()
end

local function turnPage(step: number)
	local index = table.find(LoadoutConfig.Pages, page) or 1
	local count = #LoadoutConfig.Pages
	play("Tick")
	showPage(LoadoutConfig.Pages[(index - 1 + step) % count + 1])
end

local function playEmote(id: string)
	local set = remotes
	if set == nil or asking then
		return
	end
	if not owned[id] then
		local emote = EmoteConfig.byId[id]
		setHub(string.format("%s\nwin it at Russ Swole", string.upper(emote.name)), rarityColour(emote.rarity))
		return
	end
	asking = true
	local ok, done, message = pcall(function()
		return set.play:InvokeServer(id)
	end)
	asking = false
	if ok and done then
		close()
	else
		setHub(if ok and typeof(message) == "string" then message else "Try again.", BAD)
	end
end

-- Puts one they own in the chosen slot of `kind` (the server checks they own it).
function EmoteWheel.equip(kind: string, id: string)
	local set = spinRemotes
	if set == nil or asking or kind ~= page then
		return
	end
	if not ownedLoadout[kind][id] then
		play("Tick")
		return
	end
	local slot = selectedSlot
	if slotIds[kind][slot] == id then
		hubForPage()
		return
	end
	asking = true
	local ok, done, message, view = pcall(function()
		return set.setSlot:InvokeServer(kind, slot, id)
	end)
	asking = false
	if ok and done then
		takeView(view)
		slotIds[kind][slot] = id
		play("Drop")
		if page == kind then
			refreshLoadout()
			hubForPage()
			local button = slotButtons[slot]
			if button then
				button.pop.Scale = 1.25
				TweenService:Create(button.pop, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			end
		end
	else
		setHub(if ok and typeof(message) == "string" then message else "Try again.", BAD)
	end
end

-- A plain circle (a disc of the deck: the platter, the record, a speaker's parts), centred at `position`.
local function disc(parent: Instance, name: string, size: UDim2, position: UDim2, colour: Color3): Frame
	local made = Instance.new("Frame")
	made.Name = name
	made.AnchorPoint = Vector2.new(0.5, 0.5)
	made.Position = position
	made.Size = size
	made.BackgroundColor3 = colour
	made.BorderSizePixel = 0
	made.Parent = parent
	round(made)
	return made
end

local function inkStroke(target: GuiObject, thickness: number, colour: Color3?, transparency: number?): UIStroke
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = thickness
	stroke.Color = colour or INK
	stroke.Transparency = transparency or 0
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = target
	return stroke
end

local function gradient(target: GuiObject, top: Color3, bottom: Color3, rotation: number?): UIGradient
	local made = Instance.new("UIGradient")
	made.Rotation = rotation or 90
	made.Color = ColorSequence.new(top, bottom)
	made.Parent = target
	return made
end

local function build(): (ScreenGui, Frame)
	local screen = Instance.new("ScreenGui")
	screen.Name = "EmoteWheel"
	screen.ResetOnSpawn = false
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.DisplayOrder = 6
	UIStyle.fitToScreen(screen)

	for name, id in pairs({ Tick = GearStatsConfig.Sounds.Tick, Drop = GearStatsConfig.Sounds.Drop }) do
		local sound = Instance.new("Sound")
		sound.Name = name
		sound.SoundId = id
		sound.Volume = if name == "Tick" then 0.5 else 0.7
		sound.Parent = screen
		sounds[name] = sound
	end

	-- The EMOTES tab on the left edge (as GEAR's).
	local tab = Instance.new("TextButton")
	tab.Name = "Tab"
	tab.AnchorPoint = Vector2.new(0, 0.5)
	tab.Position = UDim2.new(0, 0, 0.5, TAB_OFFSET_Y)
	tab.Size = UDim2.fromOffset(150, 44)
	tab.BackgroundColor3 = C.ink
	tab.BorderSizePixel = 0
	tab.AutoButtonColor = true
	tab.Text = ""
	tab.Parent = screen
	UIStyle.stroke(tab, C.yellow, 2)
	local tabText = UIStyle.text(tab, "Text", UDim2.fromOffset(10, 0), UDim2.new(1, -40, 1, 0), SIZES.body, C.white, UIStyle.heading())
	tabText.Text = "EMOTES"
	UIStyle.cue(tab, "star", UDim2.new(1, -30, 0, 10), 24)
	local keyHint = UIStyle.text(tab, "Key", UDim2.new(0, 10, 1, 2), UDim2.fromOffset(100, 16), SIZES.small, C.muted)
	keyHint.Text = "[" .. EmoteConfig.WheelKey.Name .. "]"
	keyHint.Visible = not UIStyle.isTouchOnly()
	tab.Activated:Connect(function()
		EmoteWheel.toggle()
	end)
	HudBar.add(tab, { id = "Emotes", label = "EMOTES", key = EmoteConfig.WheelKey, order = 5,
		accent = ACCENT, onPress = function()
			EmoteWheel.toggle()
		end, isOpen = function()
			return EmoteWheel.isOpen()
		end })

	-- The panel (UIScreen gives it the shared title, motion and the deck round it, below).
	local holder, body = UIStyle.panel(screen, "Panel", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(PANEL_WIDTH, PANEL_HEIGHT))
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Visible = false
	UIStyle.titleTag(holder, "Tag", "EMOTES", UDim2.fromOffset(-18, -30), UDim2.fromOffset(260, 52), nil, "star")

	-- THE PADS: one per page, the open one lit (showPage), each clickable.
	local padRow = Instance.new("Frame")
	padRow.Name = "Pads"
	padRow.AnchorPoint = Vector2.new(0.5, 0)
	padRow.Position = UDim2.fromOffset(CX, PAD_Y)
	padRow.Size = UDim2.fromOffset(4 * PAD_W + 3 * PAD_GAP, PAD_H)
	padRow.BackgroundTransparency = 1
	padRow.ZIndex = 2
	padRow.Parent = body
	local padLayout = Instance.new("UIListLayout")
	padLayout.FillDirection = Enum.FillDirection.Horizontal
	padLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	padLayout.Padding = UDim.new(0, PAD_GAP)
	padLayout.SortOrder = Enum.SortOrder.LayoutOrder
	padLayout.Parent = padRow
	for index, name in ipairs(LoadoutConfig.Pages) do
		local pad = Instance.new("TextButton")
		pad.Name = name
		pad.LayoutOrder = index
		pad.Size = UDim2.fromOffset(PAD_W, PAD_H)
		pad.BackgroundColor3 = WHITE
		pad.AutoButtonColor = false
		pad.Text = ""
		pad.ZIndex = 2
		pad.Parent = padRow
		local padCorner = Instance.new("UICorner")
		padCorner.CornerRadius = UDim.new(0, 10)
		padCorner.Parent = pad
		inkStroke(pad, 3)
		local padFill = gradient(pad, WHITE, WHITE)
		local padGlow = Instance.new("UIShadow")
		padGlow.Color = ACCENT
		padGlow.BlurRadius = UDim.new(0, 22)
		padGlow.Transparency = 0.3
		padGlow.Enabled = false
		padGlow.Parent = pad
		-- the pad's light, a strip along its bottom
		local led = Instance.new("Frame")
		led.Name = "Light"
		led.AnchorPoint = Vector2.new(0.5, 1)
		led.Position = UDim2.new(0.5, 0, 1, -5)
		led.Size = UDim2.new(0.5, 0, 0, 4)
		led.BorderSizePixel = 0
		led.ZIndex = 3
		led.Parent = pad
		round(led)
		local padLabel = outlined(pad, "Label", LoadoutConfig.Titles[name], if PHONE then 25 else 20, UDim2.fromOffset(4, -3), UDim2.new(1, -8, 1, -4))
		padLabel.ZIndex = 3
		hoverPop(pad)
		pad.Activated:Connect(function()
			if page ~= name then
				play("Tick")
				showPage(name)
			end
		end)
		chips[name] = { fill = padFill, label = padLabel, glow = padGlow, led = led, button = pad }
	end

	-- THE SPEAKERS, one each side: a tweeter, a woofer (its cone thumps to the beat, its dust cap the page arrow) and a
	-- level meter.
	for _, side in ipairs({ -1, 1 }) do
		local cabinet = Instance.new("Frame")
		cabinet.Name = if side < 0 then "LeftSpeaker" else "RightSpeaker"
		cabinet.Position = UDim2.fromOffset(if side < 0 then SPEAKER_X else PANEL_WIDTH - SPEAKER_X - SPEAKER_W, SPEAKER_TOP)
		cabinet.Size = UDim2.fromOffset(SPEAKER_W, SPEAKER_H)
		cabinet.BackgroundColor3 = WHITE
		cabinet.BorderSizePixel = 0
		cabinet.ZIndex = 2
		cabinet.Parent = body
		local cabinetCorner = Instance.new("UICorner")
		cabinetCorner.CornerRadius = UDim.new(0, 14)
		cabinetCorner.Parent = cabinet
		inkStroke(cabinet, 3)
		gradient(cabinet, Color3.fromRGB(56, 57, 68), Color3.fromRGB(18, 18, 23))
		table.insert(speakers, cabinet)
		for _, at in ipairs({ UDim2.fromOffset(12, 12), UDim2.new(1, -12, 0, 12), UDim2.new(0, 12, 1, -12), UDim2.new(1, -12, 1, -12) }) do
			local screw = disc(cabinet, "Screw", UDim2.fromOffset(9, 9), at, Color3.fromRGB(150, 154, 166))
			inkStroke(screw, 1, Color3.fromRGB(40, 42, 50))
		end
		-- the tweeter: a metal ring, a dark cone, a small dome
		local tweeter = disc(cabinet, "Tweeter", UDim2.fromOffset(TWEETER, TWEETER), UDim2.fromOffset(SPEAKER_W / 2, TWEETER_Y), WHITE)
		inkStroke(tweeter, 3)
		gradient(tweeter, Color3.fromRGB(226, 230, 238), Color3.fromRGB(110, 116, 128), 45)
		disc(tweeter, "Cone", UDim2.fromScale(0.68, 0.68), UDim2.fromScale(0.5, 0.5), Color3.fromRGB(22, 22, 28))
		local dome = disc(tweeter, "Dome", UDim2.fromScale(0.3, 0.3), UDim2.fromScale(0.5, 0.5), WHITE)
		gradient(dome, Color3.fromRGB(200, 204, 214), Color3.fromRGB(70, 74, 86), 45)
		-- the woofer: its rubber surround, then the cone, which thumps
		local surround = disc(cabinet, "Woofer", UDim2.fromOffset(WOOFER, WOOFER), UDim2.fromOffset(SPEAKER_W / 2, WOOFER_Y),
			Color3.fromRGB(30, 30, 36))
		inkStroke(surround, 3)
		local rim = disc(surround, "Rim", UDim2.fromScale(0.92, 0.92), UDim2.fromScale(0.5, 0.5), WHITE)
		rim.BackgroundTransparency = 1
		inkStroke(rim, 2, WHITE, 0.82)
		local cone = disc(surround, "Cone", UDim2.fromScale(0.8, 0.8), UDim2.fromScale(0.5, 0.5), WHITE)
		gradient(cone, Color3.fromRGB(84, 84, 98), Color3.fromRGB(14, 14, 18))
		inkStroke(cone, 2)
		local thump = Instance.new("UIScale")
		thump.Name = "Thump"
		thump.Parent = cone
		table.insert(liveTweens, TweenService:Create(thump, TweenInfo.new(BEAT / 2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out,
			-1, true), { Scale = 1.06 }))
		-- the page arrow, the woofer's gold dust cap
		local arrow, arrowFill = roundButton(cone, if side < 0 then "PreviousPage" else "NextPage", ARROW, UDim2.fromScale(0.5, 0.5))
		arrowFill.Color = ColorSequence.new(GOLD_TOP, GOLD_BOTTOM)
		local glow = Instance.new("UIShadow")
		glow.Color = GOLD_TOP
		glow.BlurRadius = UDim.new(0, 22)
		glow.Transparency = 0.45
		glow.Parent = arrow
		local glyph = outlined(arrow, "Glyph", if side < 0 then "<" else ">", 46, UDim2.fromOffset(0, -2), UDim2.fromScale(1, 1))
		glyph.ZIndex = 2
		local pop = hoverPop(arrow)
		table.insert(liveTweens, TweenService:Create(glyph, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true),
			{ Position = UDim2.fromOffset(side * 5, -2) }))
		arrow.Activated:Connect(function()
			pop.Scale = 0.9
			TweenService:Create(pop, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
			turnPage(side)
		end)
		-- the level meter: five bars on a dark floor, purple at the foot, pink at the top
		local left = (SPEAKER_W - (EQ_BARS * EQ_W + (EQ_BARS - 1) * EQ_GAP)) / 2
		local well = Instance.new("Frame")
		well.Name = "Meter"
		well.Position = UDim2.fromOffset(left - 8, EQ_BOTTOM - EQ_MAX - 8)
		well.Size = UDim2.fromOffset(SPEAKER_W - 2 * left + 16, EQ_MAX + 16)
		well.BackgroundColor3 = Color3.fromRGB(10, 10, 14)
		well.BorderSizePixel = 0
		well.Parent = cabinet
		local wellCorner = Instance.new("UICorner")
		wellCorner.CornerRadius = UDim.new(0, 8)
		wellCorner.Parent = well
		inkStroke(well, 2)
		for k = 1, EQ_BARS do
			local bar = Instance.new("Frame")
			bar.Name = "Bar"
			bar.AnchorPoint = Vector2.new(0, 1)
			bar.Position = UDim2.fromOffset(8 + (k - 1) * (EQ_W + EQ_GAP), EQ_MAX + 8)
			bar.Size = UDim2.fromOffset(EQ_W, 14 + (k % 3) * 20)
			bar.BackgroundColor3 = WHITE
			bar.BorderSizePixel = 0
			bar.Parent = well
			local barCorner = Instance.new("UICorner")
			barCorner.CornerRadius = UDim.new(0, 4)
			barCorner.Parent = bar
			gradient(bar, PINK, ACCENT)
			table.insert(eqBars, bar)
		end
	end

	-- EMOTES: the record, the ring of eight on it.
	local emotes = Instance.new("Frame")
	emotes.Name = "EmotePage"
	emotes.BackgroundTransparency = 1
	emotes.Size = UDim2.fromScale(1, 1)
	emotes.ZIndex = 2
	emotes.Parent = body
	emotePage = emotes
	-- the platter (brushed metal) and on it a purple felt slipmat printed CENTRAL SOUND, slowly turning (user 2026-11-29:
	-- the emotes are mini records now, so the big black record under them became a mat they stand out on)
	local platter = disc(emotes, "Platter", UDim2.fromOffset(PLATTER, PLATTER), UDim2.fromOffset(CX, PLATTER_Y), WHITE)
	inkStroke(platter, 3)
	gradient(platter, Color3.fromRGB(222, 226, 234), Color3.fromRGB(106, 112, 124), 45)
	local mat = disc(platter, "Slipmat", UDim2.fromOffset(PLATTER - 26, PLATTER - 26), UDim2.fromScale(0.5, 0.5), WHITE)
	inkStroke(mat, 2)
	gradient(mat, ACCENT:Lerp(INK, 0.35), ACCENT:Lerp(INK, 0.72))
	local matEdge = disc(mat, "Edge", UDim2.fromScale(0.95, 0.95), UDim2.fromScale(0.5, 0.5), WHITE)
	matEdge.BackgroundTransparency = 1
	inkStroke(matEdge, 2, PINK, 0.55)
	for _, side in ipairs({ 1, -1 }) do
		local printed = Instance.new("TextLabel")
		printed.Name = "Print"
		printed.AnchorPoint = Vector2.new(0.5, 0.5)
		printed.Position = UDim2.new(0.5, 0, 0.5, -side * (PLATTER / 2 - 46))
		printed.Size = UDim2.fromOffset(220, 26)
		printed.Rotation = if side > 0 then 0 else 180
		printed.BackgroundTransparency = 1
		printed.FontFace = TITLE_FONT
		printed.Text = "CENTRAL SOUND"
		printed.TextSize = 22
		printed.TextColor3 = WHITE
		printed.TextTransparency = 0.72
		printed.Parent = mat
	end
	table.insert(liveTweens, TweenService:Create(mat, TweenInfo.new(14, Enum.EasingStyle.Linear, Enum.EasingDirection.InOut, -1),
		{ Rotation = 360 }))
	-- the tonearm, its pivot off the platter's top-right corner and its head resting on the record's edge
	local pivotAt = Vector2.new(CX + 272, PLATTER_Y - 242)
	local headAt = Vector2.new(CX + 250, PLATTER_Y - 90)
	local along = headAt - pivotAt
	local arm = Instance.new("Frame")
	arm.Name = "Tonearm"
	arm.AnchorPoint = Vector2.new(0.5, 0.5)
	arm.Position = UDim2.fromOffset((pivotAt.X + headAt.X) / 2, (pivotAt.Y + headAt.Y) / 2)
	arm.Size = UDim2.fromOffset(9, along.Magnitude)
	arm.Rotation = math.deg(math.atan2(-along.X, along.Y))
	arm.BackgroundColor3 = WHITE
	arm.BorderSizePixel = 0
	arm.Parent = emotes
	round(arm)
	inkStroke(arm, 2)
	gradient(arm, Color3.fromRGB(236, 238, 244), Color3.fromRGB(130, 136, 150), 0)
	local head = Instance.new("Frame")
	head.Name = "Head"
	head.AnchorPoint = Vector2.new(0.5, 0.5)
	head.Position = UDim2.fromOffset(headAt.X, headAt.Y)
	head.Size = UDim2.fromOffset(22, 32)
	head.Rotation = arm.Rotation
	head.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
	head.BorderSizePixel = 0
	head.Parent = emotes
	local headCorner = Instance.new("UICorner")
	headCorner.CornerRadius = UDim.new(0, 5)
	headCorner.Parent = head
	inkStroke(head, 2, ACCENT)
	local pivot = disc(emotes, "Pivot", UDim2.fromOffset(44, 44), UDim2.fromOffset(pivotAt.X, pivotAt.Y), WHITE)
	inkStroke(pivot, 3)
	gradient(pivot, Color3.fromRGB(236, 238, 244), Color3.fromRGB(110, 116, 128), 45)
	-- the label in the middle: what you point at
	local hub = disc(emotes, "Hub", UDim2.fromOffset(HUB, HUB), UDim2.fromOffset(CX, PLATTER_Y), WHITE)
	hub.ZIndex = 4
	-- (dark with a purple edge: on the purple mat a purple label didn't stand out, and the names it shows are in their
	-- rarity colours)
	inkStroke(hub, 4, ACCENT)
	gradient(hub, Color3.fromRGB(40, 40, 52), Color3.fromRGB(12, 12, 18))
	local hubGlow = Instance.new("UIShadow")
	hubGlow.Color = ACCENT
	hubGlow.BlurRadius = UDim.new(0, 36)
	hubGlow.Transparency = 0.45
	hubGlow.Parent = hub
	local hubRing = disc(hub, "Ring", UDim2.fromScale(0.88, 0.88), UDim2.fromScale(0.5, 0.5), WHITE)
	hubRing.BackgroundTransparency = 1
	hubRing.ZIndex = 4
	inkStroke(hubRing, 2, WHITE, 0.6)
	hubFrame = hub
	local title = outlined(hub, "Title", "EMOTES", 24, UDim2.fromOffset(14, 26), UDim2.new(1, -28, 0, 30))
	title.TextScaled = true
	title.ZIndex = 4
	local titleSize = Instance.new("UITextSizeConstraint")
	titleSize.MaxTextSize = 24
	titleSize.Parent = title
	hubTitle = title
	local text = outlined(hub, "Text", "Pick one", if PHONE then 24 else 18, UDim2.fromOffset(14, 58), UDim2.new(1, -28, 0, 84))
	text.TextYAlignment = Enum.TextYAlignment.Top
	text.ZIndex = 4
	hubText = text
	for index, emote in ipairs(EmoteConfig.List) do
		local angle = math.rad(-90 + (index - 1) * 360 / #EmoteConfig.List)
		local record = recordButton(emotes, emote.id, EMOTE_RECORD,
			UDim2.fromOffset(CX + math.cos(angle) * RADIUS, PLATTER_Y + math.sin(angle) * RADIUS), string.upper(emote.name))
		local button = record.button
		button.ZIndex = 3
		button.LayoutOrder = index
		hoverPop(button, function()
			setHub(string.upper(emote.name) .. (if owned[emote.id] then "" else "\nwin it at Russ Swole"), rarityColour(emote.rarity))
		end)
		button.MouseLeave:Connect(hubForPage)
		button.Activated:Connect(function()
			task.spawn(playEmote, emote.id)
		end)
		emoteSlots[emote.id] = { record = record, button = button }
	end

	-- WALK-OUTS / CELEBRATIONS / FAILS: three slots in a row, the collection under them, the display and WATCH under that.
	local loadout = Instance.new("Frame")
	loadout.Name = "LoadoutPage"
	loadout.BackgroundTransparency = 1
	loadout.Size = UDim2.fromScale(1, 1)
	loadout.Visible = false
	loadout.ZIndex = 2
	loadout.Parent = body
	loadoutPage = loadout
	for index = 1, LoadoutConfig.Slots do
		local record = recordButton(loadout, "Slot" .. index, SLOT, UDim2.fromOffset(CX + (index - 2) * SLOT_STEP, SLOTS_Y), "")
		local button = record.button
		local slotGlow = Instance.new("UIShadow")
		slotGlow.Color = GOLD_TOP
		slotGlow.BlurRadius = UDim.new(0, 30)
		slotGlow.Transparency = 0.35
		slotGlow.Enabled = false
		slotGlow.Parent = button
		-- The attempt's sticker on top of the record.
		local badge = Instance.new("Frame")
		badge.Name = "Badge"
		badge.AnchorPoint = Vector2.new(0.5, 0.5)
		badge.Position = UDim2.new(0.5, 0, 0, 2)
		badge.Size = UDim2.fromOffset(104, 26)
		badge.BackgroundColor3 = WHITE
		badge.ZIndex = 3
		badge.Parent = button
		local badgeCorner = Instance.new("UICorner")
		badgeCorner.CornerRadius = UDim.new(0, 9)
		badgeCorner.Parent = badge
		inkStroke(badge, 2.5)
		local badgeFill = Instance.new("UIGradient")
		badgeFill.Rotation = 90
		badgeFill.Parent = badge
		local badgeText = outlined(badge, "Text", LoadoutConfig.SlotNames[index], 13, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
		badgeText.ZIndex = 4
		local pop = hoverPop(button, function()
			local item = itemOf(page, slotIds[page][index])
			setHub(string.format("%s:\n%s\n%s", LoadoutConfig.SlotNames[index], if item then item.name else "?",
				if slotLine(index) ~= "" then slotLine(index) elseif index == selectedSlot then "pick one below" else "click to change"), GOLD_TOP)
		end)
		button.MouseLeave:Connect(hubForPage)
		button.Activated:Connect(function()
			play("Tick")
			selectedSlot = index
			refreshLoadout()
			setHub(string.format("%s:\nnow pick one below", LoadoutConfig.SlotNames[index])
				.. (if slotLine(index) ~= "" then "\n" .. slotLine(index) else ""), GOLD_TOP)
		end)
		slotButtons[index] = { button = button, record = record, badge = badge, badgeFill = badgeFill, glow = slotGlow, pop = pop }
	end

	local list = Instance.new("ScrollingFrame")
	list.Name = "Collection"
	list.AnchorPoint = Vector2.new(0.5, 0)
	list.Position = UDim2.fromOffset(CX, GRID_TOP)
	list.Size = UDim2.fromOffset(GRID_COLUMNS * CELL + (GRID_COLUMNS - 1) * CELL_GAP + 22, GRID_HEIGHT)
	list.BackgroundTransparency = 1
	list.BorderSizePixel = 0
	list.ScrollBarThickness = 6
	list.ScrollBarImageColor3 = ACCENT
	list.ScrollingDirection = Enum.ScrollingDirection.Y
	list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y
	list.Parent = loadout
	local padding = Instance.new("UIPadding")
	padding.PaddingTop = UDim.new(0, 4)
	padding.PaddingLeft = UDim.new(0, 4)
	padding.Parent = list
	local layout = Instance.new("UIGridLayout")
	layout.CellSize = UDim2.fromOffset(CELL, CELL)
	layout.CellPadding = UDim2.fromOffset(CELL_GAP, CELL_GAP)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = list
	grid = list

	-- the deck's LCD display: the page's name and what you point at, in glowing green on dark glass, with scan lines
	local lcd = Instance.new("Frame")
	lcd.Name = "Display"
	lcd.Position = UDim2.fromOffset(LCD_X, LCD_Y)
	lcd.Size = UDim2.fromOffset(LCD_W, LCD_H)
	lcd.BackgroundColor3 = WHITE
	lcd.BorderSizePixel = 0
	lcd.Parent = loadout
	local lcdCorner = Instance.new("UICorner")
	lcdCorner.CornerRadius = UDim.new(0, 10)
	lcdCorner.Parent = lcd
	inkStroke(lcd, 3)
	gradient(lcd, Color3.fromRGB(22, 52, 48), Color3.fromRGB(8, 20, 19))
	local function lcdLabel(name: string, size: number, position: UDim2, frameSize: UDim2): TextLabel
		local label = Instance.new("TextLabel")
		label.Name = name
		label.BackgroundTransparency = 1
		label.Position = position
		label.Size = frameSize
		label.FontFace = TITLE_FONT
		label.TextSize = size
		label.TextColor3 = LCD_TEXT
		label.TextXAlignment = Enum.TextXAlignment.Left
		label.TextYAlignment = Enum.TextYAlignment.Top
		label.TextWrapped = true
		label.Text = ""
		label.Parent = lcd
		inkStroke(label, 2, LCD_TEXT, 0.82).ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
		return label
	end
	local screenTitle = lcdLabel("Title", 18, UDim2.fromOffset(16, 8), UDim2.new(1, -32, 0, 22))
	screenTitle.TextColor3 = Color3.fromRGB(200, 255, 240)
	lcdTitle = screenTitle
	lcdText = lcdLabel("Text", 19, UDim2.fromOffset(16, 32), UDim2.new(1, -32, 1, -36))
	local scan = Instance.new("Frame")
	scan.Name = "Scanlines"
	scan.BackgroundTransparency = 1
	scan.ClipsDescendants = true
	scan.Size = UDim2.fromScale(1, 1)
	scan.ZIndex = 2
	scan.Parent = lcd
	local scanLayout = Instance.new("UIListLayout")
	scanLayout.Padding = UDim.new(0, 2)
	scanLayout.Parent = scan
	for k = 1, math.ceil(LCD_H / 3) do
		local line = Instance.new("Frame")
		line.Name = "Line"
		line.LayoutOrder = k
		line.Size = UDim2.new(1, 0, 0, 1)
		line.BackgroundColor3 = Color3.new(0, 0, 0)
		line.BackgroundTransparency = 0.78
		line.BorderSizePixel = 0
		line.ZIndex = 2
		line.Parent = scan
	end

	-- WATCH: every one of the page's kind, played on your avatar (the spin screen's SEE ALL viewer).
	local watch = Instance.new("TextButton")
	watch.Name = "Watch"
	watch.AnchorPoint = Vector2.new(0.5, 0.5)
	watch.Position = UDim2.fromOffset(LCD_X + LCD_W + 90, LCD_Y + LCD_H / 2)
	watch.Size = UDim2.fromOffset(140, 52)
	watch.BackgroundColor3 = WHITE
	watch.AutoButtonColor = false
	watch.Text = ""
	watch.Parent = loadout
	local watchCorner = Instance.new("UICorner")
	watchCorner.CornerRadius = UDim.new(0, 12)
	watchCorner.Parent = watch
	inkStroke(watch, 3)
	gradient(watch, Color3.fromRGB(120, 220, 255), Color3.fromRGB(40, 130, 220))
	outlined(watch, "Label", "WATCH", 20, UDim2.fromScale(0, 0), UDim2.fromScale(1, 1))
	hoverPop(watch)
	watch.Activated:Connect(function()
		local kind = page
		play("Tick")
		close()
		CelebrationViewer.open(false, function()
			EmoteWheel.open(kind)
		end, kind)
	end)

	local back = UIStyle.exitButton(holder, "BackButton", "BACK", UDim2.new(1, 20, 1, 20), function()
		play("Tick")
		close()
	end)
	back.AnchorPoint = Vector2.new(1, 0)
	if UIStyle.isTouchOnly() then
		-- (on a phone the panel is drawn at about a third, so BACK was 59 x 14 px, too small for a thumb, Studio
		-- 2026-11-29: half as big again there, growing left and down, clear of the panel's buttons)
		local bigger = Instance.new("UIScale")
		bigger.Scale = 1.5
		bigger.Parent = back
	end

	-- As it opens: the speakers slide in from the sides, the pads pop in one after another, then the record's buttons
	-- (or the three slots) round it, the label last.
	local function popIn()
		for index, cabinet in ipairs(speakers) do
			UIMotion.slideIn(cabinet, Vector2.new(if index == 1 then -50 else 50, 0), 0.04)
		end
		local pads = {}
		for _, name in ipairs(LoadoutConfig.Pages) do
			table.insert(pads, chips[name].button)
		end
		UIMotion.stagger(pads, 0.04, 0.6)
		if page == "Emote" then
			local ring = {}
			for _, emote in ipairs(EmoteConfig.List) do
				table.insert(ring, emoteSlots[emote.id].button)
			end
			for index, button in ipairs(ring) do
				UIMotion.pop(button, 0.12 + (index - 1) * 0.035, 0.5)
			end
			if hubFrame then
				UIMotion.pop(hubFrame, 0.1, 0.7)
			end
		else
			for index, slot in ipairs(slotButtons) do
				UIMotion.pop(slot.button, 0.12 + (index - 1) * 0.05, 0.5)
			end
		end
	end
	if PHONE then
		UIPhone.sides(screen, holder)
	end
	UIScreen.adopt(screen, holder, { title = "EMOTES", accent = ACCENT, icon = HudBar.icon("Emotes"), personality = "deck",
		button = "Emotes", inPanel = true, picture = false, onOpen = popIn })

	--[[
		A tap outside the panel closes it too (user 2026-11-29, phones: "there is no way to back out the emote panel"; its
		BACK is the panel's own now, as every menu's). A full-screen see-through button on its own screen just under the
		menu (UIScreen raises the menu's screen to 40 while open, its backdrop's to 39), only while the panel is open.
	]]
	local exitScreen = Instance.new("ScreenGui")
	exitScreen.Name = "EmoteWheelExit"
	exitScreen.ResetOnSpawn = false
	exitScreen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	exitScreen.DisplayOrder = 38
	exitScreen.Enabled = false
	exitScreen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local dismiss = Instance.new("TextButton")
	dismiss.Name = "Dismiss"
	dismiss.Size = UDim2.fromScale(1, 1)
	dismiss.BackgroundTransparency = 1
	dismiss.Text = ""
	dismiss.AutoButtonColor = false
	dismiss.ZIndex = 0
	dismiss.Parent = exitScreen
	dismiss.Activated:Connect(function(input: InputObject)
		-- (only well outside the panel, its title above it and its BACK under it: a near miss doesn't close it; a tap's
		-- position and the panel's AbsolutePosition are both measured below the top bar)
		local at, size = holder.AbsolutePosition, holder.AbsoluteSize
		local margin = 0.08 * size.Y
		local x, y = input.Position.X, input.Position.Y
		if x < at.X - margin or x > at.X + size.X + margin or y < at.Y - 3 * margin or y > at.Y + size.Y + 2 * margin then
			play("Tick")
			close()
		end
	end)
	local function syncExit()
		exitScreen.Enabled = holder.Visible and screen.Enabled
	end
	holder:GetPropertyChangedSignal("Visible"):Connect(syncExit)
	screen:GetPropertyChangedSignal("Enabled"):Connect(syncExit)

	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	return screen, holder
end

function EmoteWheel.isOpen(): boolean
	local frame = wheel
	return frame ~= nil and frame.Visible
end

-- Shows where `id` is on the open page: scrolled to, its edge gold and growing a few times, and what to do with it on the display.
local function pointAt(id: string)
	local list = grid
	for _, cell in ipairs(cells) do
		if list and cell.item.id == id then
			-- (an AbsolutePosition and a CanvasPosition both count screen pixels)
			local button, record = cell.button, cell.record
			task.wait()
			local down = button.AbsolutePosition.Y - list.AbsolutePosition.Y + list.CanvasPosition.Y
			list.CanvasPosition = Vector2.new(0, math.max(0, down - (list.AbsoluteSize.Y - button.AbsoluteSize.Y) / 2))
			local on: { string } = {}
			for slot, worn in ipairs(slotIds[page]) do
				if worn == id then
					table.insert(on, ({ "1ST", "2ND", "3RD" })[slot])
				end
			end
			setHub(if #on > 0 then string.format("%s\nIT IS ON: attempt %s.\nPick another attempt, then tap it", string.upper(cell.item.name), table.concat(on, " and "))
				else string.format("%s\nTAP IT: it goes on your\n%s", string.upper(cell.item.name), LoadoutConfig.SlotNames[selectedSlot]), rarityColour(cell.item.rarity))
			record.ring.Color = GOLD_TOP
			TweenService:Create(record.ring, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, 5, true), { Thickness = 9 }):Play()
			return
		end
	end
end

-- Opens the wheel on `onPage` (else the page it was left on), asking the server what is theirs. `show`: one of that page's, pointed out.
function EmoteWheel.open(onPage: string?, show: string?)
	local frame = wheel
	if frame == nil or CelebrationViewer.isOpen() then
		return
	end
	-- (the page first: UIScreen pops the page's buttons in as the panel turns visible)
	showPage(if onPage and table.find(LoadoutConfig.Pages, onPage) then onPage else page)
	frame.Visible = true
	openToken += 1
	runMeters(openToken)
	for _, live in ipairs(liveTweens) do
		live:Play()
	end
	task.spawn(function()
		local set = spinRemotes
		if set == nil then
			return
		end
		local ok, view = pcall(function()
			return set.loadout:InvokeServer()
		end)
		if ok and typeof(view) == "table" and EmoteWheel.isOpen() then
			takeView(view)
			showPage(page)
			if show and page == onPage then
				pointAt(show)
			end
		end
	end)
end

-- Opens the wheel or closes it.
function EmoteWheel.toggle()
	if wheel == nil or remotes == nil then
		return
	end
	if EmoteWheel.isOpen() then
		close()
	else
		EmoteWheel.open()
	end
end

function EmoteWheel.start()
	if started then
		return
	end
	started = true
	remotes = EmoteRemotes.waitForClient(ReplicatedStorage)
	local set = remotes :: EmoteRemotes.RemoteSet
	for id, emote in pairs(EmoteConfig.byId) do
		owned[id] = emote.rarity == "Free"
	end
	local _, frame = build()
	wheel = frame
	-- (The spin's folder holds the slot remotes; the wheel's emote page works before it arrives.)
	task.spawn(function()
		spinRemotes = CelebrationRemotes.waitForSpinClient(ReplicatedStorage)
	end)
	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if input.KeyCode == EmoteConfig.WheelKey and MenuKeys.allowed(gameProcessed) then
			EmoteWheel.toggle()
		elseif input.KeyCode == Enum.KeyCode.Escape then
			close()
		end
	end)
	-- Every emote's sound, from whoever does it, locked to their animation; it ends when they walk off.
	set.started.OnClientEvent:Connect(function(id: any, startedAt: any, figure: any)
		local emote = if typeof(id) == "string" then EmoteConfig.byId[id] else nil
		if emote and emote.soundtrack and typeof(startedAt) == "number" and typeof(figure) == "Instance" and figure:IsA("Model") then
			if emote.looped and not danceSong(figure) then
				return
			end
			CelebrationFx.playLockedSound(figure, emote.animationId, emote.soundtrack, emote.seconds, startedAt, true, emote.loudness)
		end
	end)
end

return EmoteWheel
