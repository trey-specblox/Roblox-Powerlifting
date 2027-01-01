--!strict
--[[
	MeetResultsCard
	Client / Meet

	WHAT THE MEET GAVE, on one simple card (user 2027-01-01, with a friend's phone picture of the end of a meet: "there is just so
	much information going on at once ... there's gotta be another way to approach this"). That screen showed fifteen lines, the
	same gains once more in a list beside it, a coin pop-up and a new rank on top of it all. Now one thing at a time:

		this card   the place and the total; what each lift gained (its number, or its technique when the number stayed); the
		            coins; and the one thing that matters next (a spot earned, a rare drop, or the State points)
		DETAILS     everything else the meet gave, for whoever wants it
		CONTINUE    closes it. Only then come a new rank, titles and the rest (UI/RankMoment waits: MeetResultsCard.isOpen)

	IT STANDS ON ITS OWN SCREEN: the podium and the winner's picture come first, and the server is done with the meet soon after
	them (tied to the meet's own screen it was gone before anybody saw it, Studio 2027-01-01). So it waits for a calm moment,
	steps aside for a menu or a lift, and goes only with CONTINUE or when the next meet begins.

	It is filled from the server's own line about the meet, cut into pieces (MockMeetUI). Display only.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local MeetConfig = require(Config:WaitForChild("MeetConfig"))

local GearStatsConfig = require(Config:WaitForChild("GearStatsConfig"))

local UIStyle = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIStyle"))
local MenuKeys = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("MenuKeys"))
local MeetPanelParts = require(script.Parent:WaitForChild("MeetPanelParts"))
local P = MeetPanelParts.Colours
local frame, text, slant = MeetPanelParts.frame, MeetPanelParts.text, MeetPanelParts.slant

local MeetResultsCard = {}

MeetResultsCard.W, MeetResultsCard.H = 600, 358
local PAD, CENTER = 24, Enum.TextXAlignment.Center
local INNER = MeetResultsCard.W - 2 * PAD
-- What may stand as the one thing that matters next: the first of these that the meet gave.
local BIG = { "RARE DROP", "WORLDS SPOT", "NATIONALS SPOT", "QUALIFIED FOR STATE", "STATE POINTS" }
-- (everything: two to a row)
local LIST_ROWS, LIST_STEP = 7, 29

-- A phone shrinks every screen to under half size: its words need this much more.
local PHONE_GROWN = 1.3
local LOOK_SECONDS, CALM_LOOKS = 0.15, 4 -- (calm this many looks in a row before it comes)

-- `open`: on its way or on the screen. `read`: this meet's card was closed with CONTINUE.
local open, read = false, false
local first: { () -> boolean } = {}
local watchers: { () -> () } = {}

-- Whether a finished meet's card is on its way or on the screen: nothing else may open over it.
function MeetResultsCard.isOpen(): boolean
	return open
end

-- Whether it is on the screen right now, and who wants to know when that changes (the meet hall's own panels step aside for it).
local shown = false
function MeetResultsCard.isShown(): boolean
	return shown
end
function MeetResultsCard.onShown(callback: () -> ())
	table.insert(watchers, callback)
end
local function setShown(gui: ScreenGui, on: boolean)
	gui.Enabled = on
	if on ~= shown then
		shown = on
		for _, callback in ipairs(watchers) do
			callback()
		end
	end
end

-- Whether this meet's card has been closed with CONTINUE.
function MeetResultsCard.wasRead(): boolean
	return read
end

-- Something that comes before the card (the podium, the coach's scene at the end).
function MeetResultsCard.waitFor(check: () -> boolean)
	table.insert(first, check)
end

local function calm(): boolean
	local camera = Workspace.CurrentCamera
	if camera == nil or camera.CameraType == Enum.CameraType.Scriptable or MenuKeys.menuOpen() or MenuKeys.screenBusy() then
		return false
	end
	for _, check in ipairs(first) do
		if check() then
			return false
		end
	end
	return true
end

type Card = {
	holder: Frame,
	-- `pieces`: every line of the meet, the place first. `best`: a new best total.
	draw: (place: number?, totalKg: number?, pieces: { string }) -> (),
}

-- "+8,258 COINS", "SQUAT NUMBER +5.0 KG": whether `piece` belongs on the card itself.
local function find(pieces: { string }, what: string): string?
	for _, piece in ipairs(pieces) do
		if string.find(string.upper(piece), what, 1, true) then
			return string.upper(piece)
		end
	end
	return nil
end

local function build(parent: Instance, onContinue: () -> ()): Card
	local panel = MeetPanelParts.panel(parent, "ResultsCard", MeetResultsCard.W, MeetResultsCard.H)
	local body = panel.body

	-- ------------------------------------------------ the card
	local simple = frame(body, "Simple", 0, 0, MeetResultsCard.W, MeetResultsCard.H)
	local placeBack = slant(simple, "Place", PAD, 24, 262, 78, P.noPlace, 16)
	local placeText = text(placeBack, "Text", 22, 6, 218, 66, 50, P.ink, CENTER)
	local total = text(simple, "Total", PAD + 274, 22, INNER - 274, 52, 46, P.white, CENTER)
	local totalName = text(simple, "TotalName", PAD + 274, 74, INNER - 274, 26, 21, P.muted, CENTER, true)
	local lifts: { [string]: { name: TextLabel, value: TextLabel, kind: TextLabel } } = {}
	local w = (INNER + 2 * 6) / #MeetConfig.LiftOrder
	for index, lift in ipairs(MeetConfig.LiftOrder) do
		local back = slant(simple, "Lift_" .. lift, PAD + (index - 1) * (w - 6), 114, w, 92, P.row, 14)
		local name = text(back, "Name", 14, 5, w - 28, 24, 20, P.white, CENTER)
		name.Text = string.upper(lift)
		lifts[lift] = { name = name, value = text(back, "Value", 12, 28, w - 24, 36, 30, P.green, CENTER),
			kind = text(back, "Kind", 12, 64, w - 24, 23, 18, P.muted, CENTER, true) }
	end
	local coins = text(simple, "Coins", PAD, 217, INNER, 38, 30, P.yellow, CENTER)
	local nextLine = text(simple, "Next", PAD, 254, INNER, 26, 21, P.white, CENTER, true)

	-- ------------------------------------------------ everything
	local all = frame(body, "All", 0, 0, MeetResultsCard.W, MeetResultsCard.H)
	all.Visible = false
	local allTitle = text(all, "Title", PAD, 22, INNER, 32, 28, P.white)
	allTitle.Text = "EVERYTHING YOU GOT"
	local bars: { { back: Frame, label: TextLabel } } = {}
	for index = 1, LIST_ROWS * 2 do
		local barW = INNER / 2
		local back = slant(all, "Row_" .. index, PAD + ((index - 1) % 2) * (barW - 2), 62 + ((index - 1) // 2) * LIST_STEP, barW,
			LIST_STEP - 4, P.row, 8)
		bars[index] = { back = back, label = text(back, "Text", 14, 1, barW - 28, LIST_STEP - 6, 18, P.white, CENTER) }
	end

	-- ------------------------------------------------ the buttons
	local buttonY = MeetResultsCard.H - 68
	local details = MeetPanelParts.button(body, "Details", PAD, buttonY, 190, 52, function() end, 1.03)
	slant(details, "Fill", 0, 0, 190, 52, P.key, 14)
	local detailsText = text(details, "Text", 22, 4, 146, 44, 24, P.white, CENTER)
	local go = MeetPanelParts.button(body, "Continue", PAD + 196, buttonY, INNER - 196, 52, onContinue, 1.02)
	slant(go, "Fill", 0, 0, INNER - 196, 52, P.yellow, 14)
	text(go, "Text", 30, 4, INNER - 256, 44, 29, P.ink, CENTER).Text = "CONTINUE"
	UIStyle.cue(go, "chevron", UDim2.fromOffset(INNER - 196 - 52, 15), 22, P.ink)
	local function show(everything: boolean)
		simple.Visible, all.Visible = not everything, everything
		detailsText.Text = if everything then "BACK" else "DETAILS"
	end
	details.Activated:Connect(function()
		show(simple.Visible)
	end)

	local drawn = ""
	local card = { holder = panel.holder } :: Card
	card.draw = function(place: number?, totalKg: number?, pieces: { string })
		-- (the server sends the end again whenever something in it changes: whoever reads the details stays there)
		local now = table.concat(pieces, "|")
		if now == drawn then
			return
		end
		drawn = now
		show(false)
		placeBack.BackgroundColor3 = MeetPanelParts.placeColour(place)
		placeText.TextColor3 = MeetPanelParts.placeInk(place)
		placeText.Text = if place then MeetPanelParts.ordinal(place) .. " PLACE" else "FINISHED"
		total.Text = MeetPanelParts.kg(totalKg or 0) .. " KG"
		local best = find(pieces, "NEW BEST TOTAL") ~= nil
		totalName.Text = if best then "NEW BEST TOTAL!" else "TOTAL"
		totalName.TextColor3 = if best then P.yellow else P.muted
		for _, lift in ipairs(MeetConfig.LiftOrder) do
			local cell = lifts[lift]
			local number = string.match(find(pieces, string.upper(lift) .. " NUMBER") or "", "%+[%d%.]+")
			local technique = string.match(find(pieces, string.upper(lift) .. " TECHNIQUE") or "", "%+[%d%.]+")
			cell.value.Text = if number then number .. " KG" elseif technique then technique else "—"
			cell.value.TextColor3 = if number or technique then P.green else P.muted
			cell.kind.Text = if number then "NUMBER" elseif technique then "TECHNIQUE" else "NO GAIN"
		end
		coins.Text = find(pieces, "COINS") or ""
		nextLine.Text = ""
		for _, what in ipairs(BIG) do
			local line = find(pieces, what)
			if line then
				nextLine.Text = line
				nextLine.TextColor3 = if what == "STATE POINTS" then P.white else P.yellow
				break
			end
		end
		for index, bar in ipairs(bars) do
			local piece = pieces[index]
			bar.back.Visible = piece ~= nil
			if piece then
				local words = string.upper(piece)
				bar.label.Text = words
				bar.label.TextColor3 = if string.find(words, " NUMBER %+") or string.find(words, " TECHNIQUE %+") then P.green
					elseif string.find(words, "COINS") then P.yellow else P.white
			end
		end
	end
	return card
end

local made: { gui: ScreenGui, card: Card }? = nil
local function screen(): { gui: ScreenGui, card: Card }
	if made then
		return made
	end
	local gui = Instance.new("ScreenGui")
	gui.Name = "MeetResults"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 24
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	UIStyle.fitToScreen(gui)
	local grown = if UIStyle.isTouchOnly() then PHONE_GROWN else 1
	local holder = frame(gui, "Holder", 0, 0, MeetResultsCard.W * grown, MeetResultsCard.H * grown)
	holder.AnchorPoint, holder.Position = Vector2.new(0.5, 0.5), UDim2.fromScale(0.5, 0.5)
	local inner = frame(holder, "Inner", 0, 0, 10, 10)
	local scale = Instance.new("UIScale")
	scale.Scale = grown
	scale.Parent = inner
	local card = build(inner, function()
		open, read = false, true
		setShown(gui, false)
	end)
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	local one = { gui = gui, card = card }
	made = one
	return one
end

-- The meet is over: its card comes as soon as nothing else has the screen. (Called again with every word from the server.)
function MeetResultsCard.offer(place: number?, totalKg: number?, pieces: { string })
	if read then
		return
	end
	local one = screen()
	one.card.draw(place, totalKg, pieces)
	if open then
		return
	end
	open = true
	for _, callback in ipairs(watchers) do
		callback()
	end
	task.spawn(function()
		local looks, heard = 0, false
		while open do
			looks = if calm() then looks + 1 else 0
			local on = looks >= CALM_LOOKS
			if on and not heard then
				heard = true
				local sound = Instance.new("Sound")
				sound.SoundId, sound.Volume, sound.PlayOnRemove = GearStatsConfig.Sounds.Big, 0.5, true
				sound.Parent = SoundService
				sound:Destroy()
			end
			setShown(one.gui, on)
			task.wait(LOOK_SECONDS)
		end
		setShown(one.gui, false)
	end)
end

-- A meet is going on again: the last one's card is over.
function MeetResultsCard.newMeet()
	open, read = false, false
end

return MeetResultsCard
