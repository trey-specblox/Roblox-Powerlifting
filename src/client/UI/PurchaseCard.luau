--!strict
--[[
	PurchaseCard
	Client / UI

	WHAT YOU GOT, AND WHERE IT IS (user 2026-12-30: "the '3 moves, + quest, gold name' is too broad, give players indications on where to
	look for these '3 moves' 'quest', and what gold name, where do we equipt gold name"). Once the scene of something bought is over:

		PurchaseCard.open(got)    one card. Each thing has its picture, where it is, and a button that goes there: a move is pointed out in
		                          EMOTES, golden arrows on the floor lead to the character with the quest line, the gold name is
		                          switched on or off right on the card. Open until they close it
		PurchaseCard.note(...)    the small passes, which "do not need a cutscene": what they have now, in one small card at the top that
		                          goes by itself and never takes their controls
		PurchaseCard.close() / isOpen()

	One card for PC and phone, like StoreOffer: its smallest words are 25 of its own pixels, about 10 on a phone.
	PERFORMANCE: flat frames; the arrows are the first day's (World/TutorialGuide), only until they are there.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local GymPeopleConfig = require(Config:WaitForChild("GymPeopleConfig"))
local GymQuestConfig = require(Config:WaitForChild("GymQuestConfig"))
local LoadoutConfig = require(Config:WaitForChild("LoadoutConfig"))
local LocalMeetConfig = require(Config:WaitForChild("LocalMeetConfig"))
local StoreConfig = require(Config:WaitForChild("StoreConfig"))
local TutorialConfig = require(Config:WaitForChild("TutorialConfig"))
local Gamepad = require(script.Parent:WaitForChild("Gamepad"))
local GoldName = require(script.Parent:WaitForChild("GoldName"))
local MenuKeys = require(script.Parent:WaitForChild("MenuKeys"))
local PersonFace = require(script.Parent:WaitForChild("PersonFace"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local UIMotion = require(script.Parent:WaitForChild("UIMotion"))
local UIPhone = require(script.Parent:WaitForChild("UIPhone"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local make, words = UIFancy.make, UIFancy.words

local PurchaseCard = {}

-- One thing they got: `press` = its button.
export type Row = { picture: string, big: string, small: string, button: string?, press: (() -> ())? }
export type Got = { title: string, colour: Color3, deep: Color3, person: string?, rows: { Row }? }

local W = 1240
local HEAD, GAP, SIDE = 100, 18, 20
local BODY, TILE = Color3.fromRGB(18, 20, 30), Color3.fromRGB(38, 41, 58)
local WHITE, SOFT = Color3.fromRGB(250, 250, 250), Color3.fromRGB(205, 209, 224)
local YELLOW = UIStyle.Colours.yellow
local GREEN, GREEN_DEEP = Color3.fromRGB(70, 214, 96), Color3.fromRGB(30, 150, 60)
local GREY, GREY_DEEP = Color3.fromRGB(120, 124, 140), Color3.fromRGB(70, 74, 90)
local LEFT = Enum.TextXAlignment.Left
local MOVE_WORDS = { Entrance = "WALK-OUT", Celebration = "CELEBRATION", Fail = "FAIL" } :: { [string]: string }
-- (LiftJuice's reward sound: a deep boom and a rising sparkle)
local NOTE_SOUND = "rbxassetid://121784300908637"
local NOTE_SECONDS = 8

local player = Players.LocalPlayer
local gui: ScreenGui? = nil

function PurchaseCard.isOpen(): boolean
	return gui ~= nil
end

function PurchaseCard.close()
	if gui then
		gui:Destroy()
		gui = nil
	end
end

-- Whether what they just bought is the first thing of all: only then is the gold name new.
function PurchaseCard.goldIsNew(): boolean
	local count = 0
	for _, item in ipairs(StoreConfig.Items) do
		if player:GetAttribute(StoreConfig.attribute(item.key)) == true then
			count += 1
		end
	end
	for _, kind in ipairs({ "Premium", "PremiumPlus" }) do
		if player:GetAttribute(StoreConfig.attribute(kind)) == true then
			count += 1
		end
	end
	return count <= 1
end

-- ------------------------------------------------------------------------------------------------------------ the way there

local ARRIVED = 13
local LEAD_SECONDS = 240
local leading = 0
-- (W Chews is no walk from the gym: there with the TELEPORT menu's own trip first. The strongman beach is, and its quick trip
-- belongs to STRONGMAN ALERT)
local TRIPS = { WChews = "Kitchen" } :: { [string]: string }

local function feetOf(character: Model, root: BasePart): Vector3
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	return root.Position - Vector3.new(0, root.Size.Y / 2 + (if humanoid then humanoid.HipHeight else 2), 0)
end

-- Golden arrows to `person`, until they stand there, lift, or go to a meet.
local function leadTo(person: string)
	local TutorialGuide = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("TutorialGuide"))
	leading += 1
	local mine = leading
	local until_ = os.clock() + LEAD_SECONDS
	task.spawn(function()
		while mine == leading and os.clock() < until_ do
			local figure = PersonFace.figureOf(person)
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if player:GetAttribute(LocalMeetConfig.VenueAttribute) ~= nil or MenuKeys.isLifting() or MenuKeys.isInMeet() then
				break
			end
			-- (just joined, they are not in the world yet: a moment)
			if figure and figure:IsA("Model") and character and root and root:IsA("BasePart") then
				local at = figure:GetPivot()
				local front = at.Position + Vector3.new(at.LookVector.X, 0, at.LookVector.Z).Unit * 4
				if (root.Position - at.Position).Magnitude < ARRIVED then
					break
				end
				local look = RaycastParams.new()
				look.FilterType = Enum.RaycastFilterType.Exclude
				look.FilterDescendantsInstances = { figure, character }
				local floor = Workspace:Raycast(front, Vector3.new(0, -14, 0), look)
				TutorialGuide.showPath(feetOf(character, root), if floor then floor.Position else front - Vector3.new(0, 3, 0))
			end
			RunService.Heartbeat:Wait()
		end
		if mine == leading then
			TutorialGuide.hidePath()
		end
	end)
end

-- ---------------------------------------------------------------------------------------------------------------- the card

local function fitted(label: TextLabel, most: number)
	label.TextScaled = true
	make("UITextSizeConstraint", { MaxTextSize = most, Parent = label })
end

local function line(parent: Instance, name: string, x: number, y: number, wide: number, high: number, size: number, colour: Color3, text: string, head: boolean?): TextLabel
	local label = words(parent, name, UDim2.fromOffset(x, y), UDim2.fromOffset(wide, high), size, if head then 2.5 else 0, colour, if head then UIStyle.heading() else nil)
	label.Text, label.TextXAlignment = text, LEFT
	fitted(label, size)
	return label
end

local function tileAt(parent: Instance, name: string, x: number, y: number, wide: number, high: number, edge: Color3): Frame
	local tile = make("Frame", { Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(wide, high), BackgroundColor3 = TILE, BorderSizePixel = 0, Parent = parent })
	UIFancy.corner(tile, UDim.new(0, 14))
	UIFancy.outline(tile, 3, edge)
	return tile
end

-- Their own name in gold, and the switch.
local function goldTile(panel: Instance, x: number, y: number, wide: number, high: number): Frame
	local tile = tileAt(panel, "GoldName", x, y, wide, high, GoldName.Colour)
	local buttonW = 170
	line(tile, "Big", 26, 14, wide - buttonW - 66, 36, 30, YELLOW, "GOLD NAME", true)
	local name = line(tile, "Name", 26, 52, wide - buttonW - 66, 48, 42, GoldName.Colour, player.DisplayName, true)
	line(tile, "Small", 26, 104, wide - 52, high - 114, 26, SOFT, "Everybody sees it over your head and in the chat. Change it any time in RANKS, TITLES.")
	local press, fill, label = UIFancy.button(tile, "Gold", "", UDim2.fromOffset(wide - buttonW - 20, 20), UDim2.fromOffset(buttonW, 76), GREEN, GREEN_DEEP, 34, function()
		GoldName.wear(not GoldName.has(player))
	end)
	local function draw()
		local on = GoldName.has(player)
		label.Text = if on then "ON" else "OFF"
		fill.Color = if on then ColorSequence.new(GREEN, GREEN_DEEP) else ColorSequence.new(GREY, GREY_DEEP)
		name.TextColor3 = if on then GoldName.Colour else WHITE
	end
	draw()
	local changed = player:GetAttributeChangedSignal(GoldName.OffAttribute):Connect(draw)
	press.Destroying:Connect(function()
		changed:Disconnect()
	end)
	return tile
end

-- A pack: its three moves, each with the page it is on, then the quest line and the gold name.
local function packParts(panel: Instance, got: Got, tiles: { GuiObject }): number
	local quest = GymQuestConfig.Lines[got.person :: string]
	local who
	for _, person in ipairs(GymPeopleConfig.People) do
		if person.id == got.person then
			who = person
		end
	end
	local y = HEAD + 16
	line(panel, "Where", 28, y, W - 56, 36, 30, YELLOW, "YOUR 3 MOVES ARE IN EMOTES. PUT EACH ONE ON AN ATTEMPT AND YOUR LIFTER DOES IT AT MEETS.")
	y += 46
	local wide, high = (W - 2 * SIDE - 2 * GAP) // 3, 268
	for index, move in ipairs(quest.rolls) do
		local tile = tileAt(panel, "Move" .. index, SIDE + (index - 1) * (wide + GAP), y, wide, high, got.colour)
		tile.ClipsDescendants = true
		local picture = make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Image = LoadoutConfig.pictureOf(move.kind, move.id) or "", ScaleType = Enum.ScaleType.Crop,
			Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(148, high - 24), Parent = tile })
		UIFancy.corner(picture, UDim.new(0, 10))
		line(tile, "Kind", 176, 18, wide - 190, 32, 26, YELLOW, MOVE_WORDS[move.kind])
		line(tile, "Name", 176, 52, wide - 190, 74, 34, WHITE, move.name, true)
		line(tile, "Page", 176, 128, wide - 190, 56, 25, SOFT, "EMOTES, page " .. LoadoutConfig.Titles[move.kind])
		UIFancy.button(tile, "Show", "SHOW ME", UDim2.fromOffset(176, high - 76), UDim2.fromOffset(wide - 190, 62), GREEN, GREEN_DEEP, 28, function()
			PurchaseCard.close()
			require(script.Parent:WaitForChild("EmoteWheel")).open(move.kind, move.id)
		end)
		table.insert(tiles, tile)
	end
	y += high + GAP

	local gold = PurchaseCard.goldIsNew()
	local questW, questH = if gold then (W - 2 * SIDE - GAP) // 2 else W - 2 * SIDE, 190
	local tile = tileAt(panel, "Quest", SIDE, y, questW, questH, got.colour)
	local shows = PersonFace.of(got.person :: string)
	local textX = 26
	if shows then
		local box = make("Frame", { Name = "Face", Position = UDim2.fromOffset(14, 14), Size = UDim2.fromOffset(100, 100), BackgroundColor3 = got.deep, BorderSizePixel = 0, ClipsDescendants = true, Parent = tile })
		UIFancy.corner(box, UDim.new(0, 12))
		shows:Clone().Parent = box
		textX = 130
	end
	local QuestsMenu = require(script.Parent:WaitForChild("QuestsMenu"))
	local buttonW = 214
	line(tile, "Big", textX, 12, questW - textX - 20, 40, 34, WHITE, "QUEST LINE", true)
	line(tile, "Small", textX, 52, questW - textX - 20, 60, 26, SOFT, string.format("Talk to %s: %s. That's how you earn the gear.", if who then who.name else "", QuestsMenu.placeOf(got.person :: string)))
	line(tile, "Also", 20, 118, questW - buttonW - 52, 60, 25, YELLOW, "Every step is in QUESTS, page GEAR SETS.")
	local trip = if who then TRIPS[who.room] else nil
	UIFancy.button(tile, "Way", if trip then "TAKE ME THERE" else "SHOW THE WAY", UDim2.fromOffset(questW - buttonW - 16, 116), UDim2.fromOffset(buttonW, 62), GREEN, GREEN_DEEP, 26, function()
		PurchaseCard.close()
		-- (the first day has arrows of its own)
		if player:GetAttribute(TutorialConfig.StepAttribute) ~= nil then
			QuestsMenu.openSets()
		else
			if trip then
				local TeleportRemotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("World"):WaitForChild("TeleportRemotes"))
				local ArrivalView = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("ArrivalView"))
				local ok, went = pcall(function()
					return ArrivalView.ask(TeleportRemotes.waitForClient(ReplicatedStorage), trip)
				end)
				if not (ok and went) then
					QuestsMenu.openSets()
					return
				end
			end
			leadTo(got.person :: string)
		end
	end)
	table.insert(tiles, tile)
	if gold then
		table.insert(tiles, goldTile(panel, SIDE + questW + GAP, y, questW, questH))
	end
	return y + questH + SIDE
end

local function rowParts(panel: Instance, got: Got, tiles: { GuiObject }): number
	local y, high = HEAD + SIDE, 160
	for index, row in ipairs(got.rows or {}) do
		local tile = tileAt(panel, "Row" .. index, SIDE, y, W - 2 * SIDE, high, got.colour)
		make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Image = row.picture, ScaleType = Enum.ScaleType.Fit, Position = UDim2.fromOffset(18, 14), Size = UDim2.fromOffset(150, high - 28), Parent = tile })
		local room = W - 2 * SIDE - 190 - (if row.button then 300 else 26)
		line(tile, "Big", 190, 22, room, 48, 42, WHITE, row.big, true)
		line(tile, "Small", 190, 76, room, 66, 28, SOFT, row.small)
		local press = row.press
		if row.button and press then
			UIFancy.button(tile, "Go", row.button, UDim2.fromOffset(W - 2 * SIDE - 280, 40), UDim2.fromOffset(260, 80), GREEN, GREEN_DEEP, 30, function()
				PurchaseCard.close()
				press()
			end)
		end
		table.insert(tiles, tile)
		y += high + GAP
	end
	if PurchaseCard.goldIsNew() then
		table.insert(tiles, goldTile(panel, SIDE, y, W - 2 * SIDE, 156))
		y += 156 + GAP
	end
	return y - GAP + SIDE
end

function PurchaseCard.open(got: Got)
	PurchaseCard.close()
	local screen = make("ScreenGui", { Name = "PurchaseCard", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 200, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	gui = screen
	-- ("Screen": MenuKeys.menuOpen looks for it, so nothing opens by itself over the card)
	local shade = make("TextButton", { Name = "Screen", Text = "", AutoButtonColor = false, BackgroundColor3 = Color3.new(), BackgroundTransparency = 0.45, BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1), Parent = screen })
	UIStyle.toTheGlass(shade)
	local panel = make("TextButton", { Name = "Panel", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		BackgroundColor3 = BODY, BorderSizePixel = 0, Parent = shade })
	UIFancy.corner(panel, UDim.new(0, 18))
	UIFancy.outline(panel, 4, got.colour)
	local scale = make("UIScale", { Parent = panel })
	local head = make("Frame", { Name = "Head", Size = UDim2.new(1, 0, 0, HEAD), BackgroundColor3 = WHITE, BorderSizePixel = 0, Parent = panel })
	UIFancy.corner(head, UDim.new(0, 18))
	make("UIGradient", { Rotation = 20, Color = ColorSequence.new(got.colour:Lerp(got.deep, 0.25), got.deep), Parent = head })
	local close = make("TextButton", { Name = "Close", AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -16, 0, 16), Size = UDim2.fromOffset(64, 64),
		BackgroundColor3 = Color3.fromRGB(214, 40, 50), BorderSizePixel = 0, FontFace = UIStyle.font(Enum.FontWeight.Heavy), TextSize = 34, TextColor3 = WHITE, Text = "X", ZIndex = 3, Parent = panel })
	UIFancy.corner(close, UDim.new(0, 12))
	close.Activated:Connect(PurchaseCard.close)
	Gamepad.onBack(close, PurchaseCard.close)

	local tiles: { GuiObject } = {}
	local high = if got.person then packParts(panel, got, tiles) else rowParts(panel, got, tiles)
	panel.Size = UDim2.fromOffset(W, high)
	local camera = Workspace.CurrentCamera
	local space = if camera then camera.ViewportSize else Vector2.new(1920, 1080)
	local full = math.clamp(math.min((space.X - 24) / W, (space.Y - 24) / high), 0.3, 1.15)
	screen.Parent = player:WaitForChild("PlayerGui")
	local left = math.max(28, UIPhone.besideRobloxButtons(W, high, full))
	line(head, "Title", left, 16, 1108 - left, 68, 56, WHITE, got.title .. " IS YOURS", true)
	scale.Scale = full * 0.85
	TweenService:Create(scale, TweenInfo.new(0.25, Enum.EasingStyle.Back), { Scale = full }):Play()
	UIMotion.stagger(tiles, 0.06, 0.7)
end

-- -------------------------------------------------------------------------------------------------------- the small passes

local noted: ScreenGui? = nil

local function showNote(name: string, picture: string, colour: Color3, deep: Color3, text: string)
	if noted then
		noted:Destroy()
	end
	local screen = make("ScreenGui", { Name = "PurchaseNote", ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 215, ZIndexBehavior = Enum.ZIndexBehavior.Sibling })
	noted = screen
	local camera = Workspace.CurrentCamera
	local space = if camera then camera.ViewportSize else Vector2.new(1920, 1080)
	local gold = PurchaseCard.goldIsNew()
	local wide, high = 720, if gold then 172 else 140
	-- (under the news line at the top)
	local at, away = UDim2.new(0.5, 0, 0.13, 0), UDim2.new(0.5, 0, 0, -high - 40)
	local card = make("TextButton", { Name = "Card", Text = "", AutoButtonColor = false, AnchorPoint = Vector2.new(0.5, 0), Position = away, Size = UDim2.fromOffset(wide, high), BackgroundColor3 = BODY, BorderSizePixel = 0, Parent = screen })
	UIFancy.corner(card, UDim.new(0, 16))
	UIFancy.outline(card, 4, colour)
	make("UIScale", { Scale = math.clamp(math.min(space.X / 1920, space.Y / 1080) * 1.1, 0.42, 1.3), Parent = card })
	local box = make("Frame", { Name = "Box", Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(116, high - 24), BackgroundColor3 = WHITE, BorderSizePixel = 0, Parent = card })
	UIFancy.corner(box, UDim.new(0, 12))
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(colour, deep), Parent = box })
	make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Image = picture, ScaleType = Enum.ScaleType.Fit, Position = UDim2.fromOffset(8, 8), Size = UDim2.new(1, -16, 1, -16), Parent = box })
	line(card, "Big", 146, 14, wide - 164, 44, 38, WHITE, name .. " IS YOURS", true)
	line(card, "Small", 146, 60, wide - 164, 62, 26, SOFT, text)
	if gold then
		line(card, "Gold", 146, 126, wide - 164, 32, 25, GoldName.Colour, "Your name is gold now. Change it in RANKS, TITLES.")
	end
	screen.Parent = player:WaitForChild("PlayerGui")
	local sound = make("Sound", { Name = "PurchaseNote", SoundId = NOTE_SOUND, Volume = 0.7, Parent = SoundService })
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
	TweenService:Create(card, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Position = at }):Play()
	local gone = false
	local function leave()
		if gone or screen.Parent == nil then
			return
		end
		gone = true
		TweenService:Create(card, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Position = away }):Play()
		task.delay(0.35, function()
			screen:Destroy()
			if noted == screen then
				noted = nil
			end
		end)
	end
	card.Activated:Connect(leave)
	task.spawn(function()
		local until_ = os.clock() + NOTE_SECONDS
		while os.clock() < until_ and screen.Parent ~= nil do
			task.wait(0.1)
			if MenuKeys.menuOpen() then
				screen:Destroy()
				break
			end
		end
		leave()
	end)
end

-- Never over another screen: the STORE shuts, anything else that is up (Daily Rewards) is waited for, and the note goes when a menu
-- is opened.
function PurchaseCard.note(name: string, picture: string, colour: Color3, deep: Color3, text: string)
	MenuKeys.closeMenus()
	task.spawn(function()
		while MenuKeys.menuOpen() or MenuKeys.screenBusy() do
			task.wait(0.3)
		end
		showNote(name, picture, colour, deep, text)
	end)
end

MenuKeys.onCloseMenus(PurchaseCard.close)

return PurchaseCard
