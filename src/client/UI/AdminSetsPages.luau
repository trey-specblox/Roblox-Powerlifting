--!strict
--[[
	AdminSetsPages
	Client / UI

	The admin panel's GO TO and SETS pages (user 2026-12-24, for testing on a phone). Built into two scrolling pages AdminPanel
	makes; big buttons, two to a row, so a thumb hits the right one.

		GO TO   everyone in the gym by name and room, the set people first in yellow: takes you there and closes the panel
		SETS    NEXT SPINS ARE LEGENDARY (Hype Man's sure one, without the 250 spins); a card for each fighter: what they can do, GO TO THEM, WEAR THE SET, watch the walk-out, celebration and
		        exits here, USE ALL AT MEETS (which also opens their quests), FINISH THEIR QUEST, START THEIR SET OVER; then EVERY WALK-OUT / CELEBRATION / FAIL and EVERY PIECE OF GEAR, one at a time
	Only asks: the server checks the account and every value (AdminSets).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local AdminPlacesConfig = require(Config:WaitForChild("AdminPlacesConfig"))
local GearStatsConfig = require(Config:WaitForChild("GearStatsConfig"))
local LoadoutConfig = require(Config:WaitForChild("LoadoutConfig"))
local ShopConfig = require(Config:WaitForChild("ShopConfig"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local C = UIStyle.Colours
local SIZES = UIStyle.TextSizes

local AdminSetsPages = {}

export type Cell = (index: number, count: number, y: number, height: number?) -> (UDim2, UDim2)
-- Asks the server; true when it was done. `watch`: closes the panel when it was.
export type Ask = (action: string, value: any, watch: boolean?) -> ()

local MARGIN, GAP = 24, 10
local TALL = 62

local function heading(page: Instance, name: string, text: string, y: number, colour: Color3?): TextLabel
	local label = UIStyle.text(page, name, UDim2.fromOffset(MARGIN, y), UDim2.new(1, -2 * MARGIN, 0, 30), SIZES.heading, colour or C.white, UIStyle.heading())
	label.TextWrapped = false
	label.Text = text
	return label
end

local function space(page: Instance, y: number)
	local spacer = Instance.new("Frame")
	spacer.Name = "BottomSpace"
	spacer.BackgroundTransparency = 1
	spacer.Position = UDim2.fromOffset(0, y)
	spacer.Size = UDim2.new(1, 0, 0, 20)
	spacer.Parent = page
end

function AdminSetsPages.goTo(page: Instance, top: number, cell: Cell, ask: Ask)
	local y = top + 4
	for index, place in ipairs(AdminPlacesConfig.Places) do
		local column = (index - 1) % 2 + 1
		local position, size = cell(column, 2, y, TALL + 20)
		local button = UIStyle.button(page, "GoTo_" .. place.id, "", position, size, "outline", function()
			ask("GoTo", place.id, true)
		end)
		-- (the button keeps a fifth of its height free above and below its own words)
		local name = UIStyle.text(button, "Who", UDim2.fromOffset(6, -9), UDim2.new(1, -12, 0, 34), SIZES.heading, if place.set then C.yellow else C.white,
			UIStyle.heading(), Enum.TextXAlignment.Left)
		name.TextWrapped = false
		name.TextTruncate = Enum.TextTruncate.AtEnd
		name.Text = string.upper(place.name)
		local where = UIStyle.text(button, "Where", UDim2.fromOffset(6, 25), UDim2.new(1, -12, 0, 28), SIZES.body, C.muted, nil, Enum.TextXAlignment.Left)
		where.TextWrapped = false
		where.TextTruncate = Enum.TextTruncate.AtEnd
		where.Text = place.where
		if column == 2 or index == #AdminPlacesConfig.Places then
			y += TALL + 20 + GAP
		end
	end
	space(page, y)
end

-- One kind of thing at a time: < NAME >, what it is, and its buttons.
function AdminSetsPages.picker(page: Instance, cell: Cell, y: number, key: string, title: string, items: { { id: string, name: string, about: string } },
	buttons: { { text: string, press: (string) -> () } }): number
	if #items == 0 then
		return y
	end
	heading(page, key .. "Title", string.format("%s  (%d)", title, #items), y)
	local at = 1
	local name = UIStyle.text(page, key .. "Name", UDim2.fromOffset(MARGIN + 84, y + 36), UDim2.new(1, -2 * MARGIN - 168, 0, TALL), SIZES.heading, C.yellow,
		UIStyle.heading(), Enum.TextXAlignment.Center)
	name.TextYAlignment = Enum.TextYAlignment.Center
	local function show()
		name.Text = string.upper(items[at].name) .. (if items[at].about ~= "" then "\n" .. items[at].about else "")
	end
	UIStyle.button(page, key .. "Back", "<", UDim2.fromOffset(MARGIN, y + 36), UDim2.fromOffset(74, TALL), "outline", function()
		at = (at - 2) % #items + 1
		show()
	end)
	UIStyle.button(page, key .. "Next", ">", UDim2.new(1, -MARGIN - 74, 0, y + 36), UDim2.fromOffset(74, TALL), "outline", function()
		at = at % #items + 1
		show()
	end)
	for index, button in ipairs(buttons) do
		local position, size = cell(index, #buttons, y + 36 + TALL + GAP, TALL)
		UIStyle.button(page, key .. "Do" .. index, button.text, position, size, "outline", function()
			button.press(items[at].id)
		end)
	end
	show()
	return y + 36 + 2 * (TALL + GAP) + 14
end

function AdminSetsPages.sets(page: Instance, top: number, cell: Cell, ask: Ask)
	local colours: { [string]: Color3 } = {}
	for _, set in ipairs(GearStatsConfig.Sets) do
		colours[set.id] = set.colour
	end
	local y = top + 2
	local surePosition, sureSize = cell(1, 1, y, TALL)
	UIStyle.button(page, "SureSpins", "NEXT SPINS ARE LEGENDARY", surePosition, sureSize, "outline", function()
		ask("SureSpins", nil)
	end)
	y += TALL + GAP + 8
	for _, fighter in ipairs(AdminPlacesConfig.Fighters) do
		heading(page, "Fighter_" .. fighter.set, fighter.name, y, colours[fighter.set])
		local about = UIStyle.text(page, "Ability_" .. fighter.set, UDim2.fromOffset(MARGIN, y + 32), UDim2.new(1, -2 * MARGIN, 0, 66), SIZES.body, C.white)
		about.TextYAlignment = Enum.TextYAlignment.Top
		about.Text = fighter.ability
		y += 32 + (if #fighter.ability > 70 then 72 else 32)
		local all: { { text: string, press: () -> () } } = {}
		local function add(text: string, action: string, value: any, watch: boolean?)
			table.insert(all, { text = text, press = function()
				ask(action, value, watch)
			end })
		end
		if fighter.person then
			add("GO TO THEM", "GoTo", fighter.person, true)
		end
		add("WEAR THE SET", "WearSet", fighter.set)
		if fighter.entrance then
			add("WATCH WALK-OUT", "PlayMove", { kind = "Entrance", id = fighter.entrance }, true)
		end
		if fighter.celebration then
			add("WATCH CELEBRATION", "PlayMove", { kind = "Celebration", id = fighter.celebration }, true)
		end
		for _, leave in ipairs(fighter.leaves or {}) do
			add(leave.label, "PlayMove", { kind = "Leave", id = leave.id }, true)
		end
		if fighter.entrance then
			add("USE ALL AT MEETS", "UseMoves", { Entrance = fighter.entrance, Celebration = fighter.celebration, Fail = fighter.fail })
		end
		if fighter.person then
			add("FINISH THEIR QUEST", "FinishSetQuest", fighter.person)
			add("START THEIR SET OVER", "StartSetOver", fighter.person)
		end
		for index, one in ipairs(all) do
			local last = index == #all and index % 2 == 1
			local position, size = cell(if last then 1 else (index - 1) % 2 + 1, if last then 1 else 2, y, TALL)
			UIStyle.button(page, "Set_" .. fighter.set .. "_" .. index, one.text, position, size, "outline", one.press)
			if index % 2 == 0 or index == #all then
				y += TALL + GAP
			end
		end
		y += 18
	end

	for _, kind in ipairs({ { "Entrance", "EVERY WALK-OUT" }, { "Celebration", "EVERY CELEBRATION" }, { "Fail", "EVERY MISS" } }) do
		local id = kind[1]
		local items = {}
		for _, item in ipairs(LoadoutConfig.items(id)) do
			table.insert(items, { id = item.id, name = item.name, about = item.rarity })
		end
		local buttons: { { text: string, press: (string) -> () } } = {}
		if id ~= "Fail" then
			table.insert(buttons, { text = "WATCH IT", press = function(chosen: string)
				ask("PlayMove", { kind = id, id = chosen }, true)
			end })
		end
		table.insert(buttons, { text = "USE IT AT MEETS", press = function(chosen: string)
			ask("UseMoves", { [id] = chosen })
		end })
		y = AdminSetsPages.picker(page, cell, y, id, kind[2], items, buttons)
	end

	for _, category in ipairs(AdminPlacesConfig.LookOrder) do
		local items = {}
		for _, item in ipairs(ShopConfig.Items) do
			if item.category == category then
				table.insert(items, { id = item.id, name = item.name, about = "" })
			end
		end
		y = AdminSetsPages.picker(page, cell, y, (string.gsub(category, " ", "")), "EVERY " .. category, items, { { text = "WEAR IT", press = function(chosen: string)
			ask("WearLook", chosen)
		end } })
	end
	space(page, y)
end

return AdminSetsPages
