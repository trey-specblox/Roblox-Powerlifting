--!strict
--[[
	CoachPage
	Client / UI

	The COACH page of the stats card (user 2026-12-28: "for player stats, we need a coach tab so players can know that they need a
	coach"): the Gym Owner and the three lift coaches, each with their face, where to find them, what they cost or how far the
	player is with them, and what a bond with them gives now and at the top. Every number is CoachingConfig's; hiring itself stays
	a talk with the coach (CoachDialogue).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local CoachingConfig = require(Config:WaitForChild("CoachingConfig"))
local CoinConfig = require(Config:WaitForChild("CoinConfig"))
local QuestConfig = require(Config:WaitForChild("QuestConfig"))
local StarterGymConfig = require(Config:WaitForChild("StarterGymConfig"))
local CoachingRemotes = require(Shared:WaitForChild("Progression"):WaitForChild("CoachingRemotes"))
local PersonFace = require(script.Parent:WaitForChild("PersonFace"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local C = UIStyle.Colours
local SIZES = UIStyle.TextSizes

local CoachPage = {}

local GREEN = Color3.fromRGB(96, 214, 120)

export type Page = {
	-- Asks the server and draws. Yields.
	refresh: (coins: number) -> (),
}

type Card = { id: string, face: Frame, where: TextLabel, chip: Frame, chipText: TextLabel, one: TextLabel, two: TextLabel, bond: TextLabel,
	fill: Frame }

local function percent(share: number): string
	local value = share * 100
	return if math.abs(value - math.floor(value + 0.5)) < 0.05 then string.format("%d%%", math.floor(value + 0.5)) else string.format("%.1f%%", value)
end

-- Whether they have a lift coach of their own (the COACH tab's mark goes once they do).
function CoachPage.hasLiftCoach(view: CoachingRemotes.CoachingView?): boolean
	for _, record in pairs(if view then view.coaches else {}) do
		if record.stage == "hired" then
			return true
		end
	end
	return false
end

-- Builds the page inside `parent` (640 x 460; a phone's page 1160 x 470). `onView`: told what the server said.
function CoachPage.make(parent: Frame, phone: boolean, onView: (CoachingRemotes.CoachingView) -> ()): Page
	local cards: { Card } = {}
	local cardW, cardH, gap = if phone then 572 else 310, if phone then 210 else 192, if phone then 14 else 10
	local top = if phone then 0 else 34
	if not phone then
		UIStyle.sectionHead(parent, "Head", "COACHES", UDim2.fromOffset(0, 0), 106, 630, "corner")
	end
	for index, id in ipairs(CoachingConfig.BondCoaches) do
		local lift = if CoachingConfig.isLift(id) then id else nil
		local coach: any = if lift then QuestConfig.Coaches[lift] else CoachingConfig.Owner
		local colour = if lift then UIStyle.LiftColours[lift] or C.yellow else C.white
		local card = UIStyle.frame(parent, "Coach_" .. id, UDim2.fromOffset(((index - 1) % 2) * (cardW + gap), top + ((index - 1) // 2) * (cardH + gap)),
			UDim2.fromOffset(cardW, cardH), C.navyDeep)
		UIStyle.stroke(card, colour, 1)
		local faceSize = if phone then 118 else 84
		local face = UIStyle.frame(card, "Face", UDim2.fromOffset(12, 12), UDim2.fromOffset(faceSize, faceSize), colour:Lerp(C.navyDeep, 0.55))
		face.ClipsDescendants = true
		UIStyle.stroke(face, colour, 2)
		local x = faceSize + 26
		local wide = cardW - x - 10
		local small = if phone then 22 else SIZES.small
		local function words(name: string, atX: number, y: number, width: number, height: number, size: number, tint: Color3, bold: boolean?): TextLabel
			local label = UIStyle.text(card, name, UDim2.fromOffset(atX, y), UDim2.fromOffset(width, height), size, tint,
				if bold then UIStyle.heading() else nil)
			label.TextWrapped = false
			return label
		end
		words("Name", x, 8, wide, if phone then 34 else 24, if phone then 28 else SIZES.body - 2, C.white, true).Text = string.upper(coach.name)
		local where = words("Where", x, if phone then 42 else 32, wide, if phone then 28 else 20, small, colour, true)
		where:SetAttribute("Title", coach.title)
		where:SetAttribute("Short", if lift then string.upper(lift) else "COINS")
		local chip = UIStyle.frame(card, "Stage", UDim2.fromOffset(x, if phone then 80 else 62), UDim2.fromOffset(wide, if phone then 48 else 32), C.ink)
		local chipText = UIStyle.text(chip, "Text", UDim2.fromOffset(8, 0), UDim2.new(1, -16, 1, 0), if phone then 24 else SIZES.small, C.white,
			UIStyle.heading(), Enum.TextXAlignment.Center)
		local y, step = if phone then 138 else 104, if phone then 32 else 22
		local one = words("PerkOne", 12, y, cardW - 24, step, small, C.white)
		local two = words("PerkTwo", 12, y + step, cardW - 24, step, small, C.white)
		local bond = words("Bond", 12, 150, cardW - 24, 18, SIZES.small, C.muted, true)
		local bar = UIStyle.frame(card, "BondBar", UDim2.fromOffset(12, 172), UDim2.fromOffset(cardW - 24, 8), C.ink)
		local fill = UIStyle.frame(bar, "Fill", UDim2.fromOffset(0, 0), UDim2.fromScale(0, 1), colour)
		bond.Visible, bar.Visible = not phone, not phone
		table.insert(cards, { id = id, face = face, where = where, chip = chip, chipText = chipText, one = one, two = two, bond = bond, fill = fill })
	end
	local hint = UIStyle.text(parent, "How", UDim2.fromOffset(0, top + 2 * (cardH + gap) + (if phone then -4 else 0)),
		UDim2.fromOffset(cardW * 2 + gap, if phone then 34 else 24), if phone then 24 else SIZES.small, C.yellow)
	hint.Text = "Talk to a coach to hire them. Pay, pass 2 trials, then level up your bond at meets."

	local function chip(card: Card, text: string, back: Color3, front: Color3)
		card.chipText.Text = text
		card.chip.BackgroundColor3 = back
		card.chipText.TextColor3 = front
	end

	local function draw(view: CoachingRemotes.CoachingView, coins: number)
		local rules = CoachingConfig.Bond
		for _, card in ipairs(cards) do
			local lift = if CoachingConfig.isLift(card.id) then card.id else nil
			local bond = view.bonds and view.bonds[card.id]
			local level = if bond then bond.level else 0
			local best = rules.MaxLevel
			if lift then
				card.one.Text = string.format("%s number gained: +%s, up to +%s", lift, percent(level * rules.GainsPerLevel), percent(best * rules.GainsPerLevel))
				card.two.Text = string.format("%s at meets: %s easier, up to %s", lift, percent(level * rules.TechniquePerLevel), percent(best * rules.TechniquePerLevel))
			else
				card.one.Text = string.format("Coins from meets: +%s, up to +%s", percent(level * rules.CoinsPerLevel), percent(best * rules.CoinsPerLevel))
				card.two.Text = "Your free coach from day one"
			end
			local figure = PersonFace.figureOf("Coach_" .. card.id)
			local room = figure and figure:GetAttribute("Room")
			local title = card.where:GetAttribute("Title") :: string
			card.where.Text = if phone then string.format("%s  ·  BOND %d / %d", title, level, best)
				elseif typeof(room) == "string" then string.format("%s  ·  %s", card.where:GetAttribute("Short") :: string, StarterGymConfig.roomLabel(room))
				else title
			card.bond.Text = string.format("BOND LEVEL %d / %d", level, best)
			card.fill.Size = UDim2.fromScale(math.clamp(level / best, 0, 1), 1)
			local record = lift and view.coaches[lift]
			local stage = if record then record.stage else "none"
			if view.active == card.id then
				chip(card, "YOUR COACH NOW", C.yellow, C.ink)
			elseif lift == nil then
				chip(card, "FREE  ·  ASK HIM", C.ink, C.white)
			elseif stage == "hired" then
				chip(card, "HIRED  ·  ASK HIM", C.ink, GREEN)
			elseif stage == "trial1" then
				chip(card, string.format("TRIAL 1: %d LIFTS IN A ROW", CoachingConfig.Trial1.Lifts), C.ink, C.yellow)
			elseif stage == "trial2" then
				chip(card, "TRIAL 2: 3 FOR 3 AT A MEET", C.ink, C.yellow)
			else
				chip(card, "HIRE: " .. CoinConfig.format(view.price) .. " COINS", if coins >= view.price then GREEN else C.ink,
					if coins >= view.price then C.ink else C.white)
			end
			if card.face:FindFirstChild("Face") == nil then
				local face = PersonFace.of("Coach_" .. card.id)
				if face then
					local copy = face:Clone()
					copy.CurrentCamera = copy:FindFirstChildOfClass("Camera")
					copy.Parent = card.face
				end
			end
		end
	end

	return {
		refresh = function(coins: number)
			local ok, view = pcall(function()
				return CoachingRemotes.waitForClient(ReplicatedStorage).get:InvokeServer()
			end)
			if ok and typeof(view) == "table" and typeof(view.coaches) == "table" and Players.LocalPlayer.Parent then
				draw(view :: any, coins)
				onView(view :: any)
			end
		end,
	}
end

return CoachPage
