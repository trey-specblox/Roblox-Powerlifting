--!strict
--[[
	AdminFilmPage
	Client / UI

	The admin panel's CINEMATIC page (user 2026-12-29, for TikTok and Instagram videos). M opens it while the free camera is on.

		CAMERA     the free camera, the screens and your own body out of the picture, the tall 9:16 frame, how long a camera move takes
		ACTORS     you, a set character or a made-up lifter, in any set, put where the camera looks; then their moves, any time
		STATE      the State arena full of computer lifters, with whoever is picked under ACTORS as the star

	Only asks: the server checks the account and every value (server Admin/FilmStudio). Offers what FilmConfig lists.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local AdminConfig = require(Config:WaitForChild("AdminConfig"))
local AdminPlacesConfig = require(Config:WaitForChild("AdminPlacesConfig"))
local EmoteConfig = require(Config:WaitForChild("EmoteConfig"))
local FilmConfig = require(Config:WaitForChild("FilmConfig"))
local LoadoutConfig = require(Config:WaitForChild("LoadoutConfig"))
local MeetConfig = require(Config:WaitForChild("MeetConfig"))
local AdminFreecam = require(script.Parent.Parent:WaitForChild("Admin"):WaitForChild("AdminFreecam"))
local AdminSetsPages = require(script.Parent:WaitForChild("AdminSetsPages"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local C = UIStyle.Colours
local SIZES = UIStyle.TextSizes

local AdminFilmPage = {}

local MARGIN, GAP = 24, 8
local ROW = 42

type Choice = { label: string, value: any }

-- Builds the page and returns what to call with the names of the actors out now.
function AdminFilmPage.build(page: Instance, top: number, cell: AdminSetsPages.Cell, ask: AdminSetsPages.Ask): (names: { string }) -> ()
	local y = top + 2

	local function light(button: TextButton, isOn: boolean)
		button.BackgroundColor3 = if isOn then C.yellow else C.navyDeep
		button.TextColor3 = if isOn then C.ink else C.white
	end
	local function heading(name: string, text: string, about: string?, lines: number?)
		local label = UIStyle.text(page, name, UDim2.fromOffset(MARGIN, y), UDim2.new(1, -2 * MARGIN, 0, 30), SIZES.heading, C.yellow, UIStyle.heading())
		label.TextWrapped = false
		label.Text = text
		y += 32
		if about then
			local tall = 20 * (lines or 1)
			local words = UIStyle.text(page, name .. "About", UDim2.fromOffset(MARGIN, y), UDim2.new(1, -2 * MARGIN, 0, tall), SIZES.small, C.muted)
			words.TextYAlignment = Enum.TextYAlignment.Top
			words.Text = about
			y += tall + 6
		end
	end
	local function label(name: string, text: string)
		local small = UIStyle.text(page, name, UDim2.fromOffset(MARGIN, y), UDim2.new(1, -2 * MARGIN, 0, 22), SIZES.small, C.white, UIStyle.heading())
		small.TextWrapped = false
		small.Text = text
		y += 24
	end
	-- One of several: the chosen one is yellow.
	local function choices(key: string, title: string, perRow: number, list: { Choice }, at: number, pick: (any) -> ())
		label(key .. "Label", title)
		local buttons: { TextButton } = {}
		for index, choice in ipairs(list) do
			local position, size = cell((index - 1) % perRow + 1, perRow, y + (index - 1) // perRow * (ROW + GAP), ROW)
			buttons[index] = UIStyle.button(page, key .. index, choice.label, position, size, "outline", function()
				pick(choice.value)
				for other, button in ipairs(buttons) do
					light(button, other == index)
				end
			end)
			light(buttons[index], index == at)
		end
		pick(list[at].value)
		y += math.ceil(#list / perRow) * (ROW + GAP) + 6
	end
	local function row(key: string, list: { { text: string, press: () -> () } })
		for index, one in ipairs(list) do
			local position, size = cell(index, #list, y, ROW + 6)
			UIStyle.button(page, key .. index, one.text, position, size, "outline", one.press)
		end
		y += ROW + 6 + GAP
	end
	-- Where the camera is and looks (the free camera's while that is on).
	local function view(value: { [string]: any }): { [string]: any }
		local camera = Workspace.CurrentCamera
		value.origin = camera.CFrame.Position
		value.direction = camera.CFrame.LookVector
		return value
	end

	-- ------------------------------------------------------------ CAMERA
	heading("CameraTitle", "CAMERA", "Shift+F starts it, M opens this page. K drops a point, P plays the camera move. L locks on to a lifter, F follows them. "
		.. "G plays the last move again, R plays both together. H hides the screens, Z frees the mouse, Shift+F ends it.", 3)
	local switches: { { button: TextButton, text: string, get: () -> boolean } } = {}
	local pointsButton: TextButton
	local function refresh()
		for _, switch in ipairs(switches) do
			switch.button.Text = switch.text .. (if switch.get() then ": ON" else ": OFF")
			light(switch.button, switch.get())
		end
		pointsButton.Text = string.format("CLEAR CAMERA POINTS (%d)", AdminFreecam.pointCount())
	end
	for index, one in ipairs({
		{ "FREE CAMERA", AdminFreecam.isOn, function() AdminFreecam.toggle() end },
		{ "HIDE ALL UI", AdminFreecam.getHideUi, function() AdminFreecam.setHideUi(not AdminFreecam.getHideUi()) end },
		{ "HIDE ME", AdminFreecam.getHideMe, function() AdminFreecam.setHideMe(not AdminFreecam.getHideMe()) end },
		{ "TIKTOK FRAME", AdminFreecam.getTallFrame, function() AdminFreecam.setTallFrame(not AdminFreecam.getTallFrame()) end },
	} :: { any }) do
		local position, size = cell((index - 1) % 2 + 1, 2, y, ROW)
		local button = UIStyle.button(page, "Switch" .. index, "", position, size, "outline", function()
			one[3]()
			refresh()
		end)
		table.insert(switches, { button = button, text = one[1], get = one[2] })
		if index % 2 == 0 then
			y += ROW + GAP
		end
	end
	local seconds: { Choice } = {}
	for _, value in ipairs({ 4, 6, 8, 12, 20 }) do
		table.insert(seconds, { label = value .. " S", value = value })
	end
	choices("Seconds", "HOW LONG THE CAMERA MOVE TAKES", #seconds, seconds, 3, AdminFreecam.setPathSeconds)
	local position, size = cell(1, 1, y, ROW)
	pointsButton = UIStyle.button(page, "ClearPoints", "", position, size, "outline", function()
		AdminFreecam.clearPoints()
		refresh()
	end)
	y += ROW + 22
	AdminFreecam.onChanged(refresh)
	page:GetPropertyChangedSignal("Visible"):Connect(refresh)
	refresh()

	-- ------------------------------------------------------------ ACTORS
	heading("ActorsTitle", "ACTORS", "Pick who and what they wear, look at the floor, then ADD. ME is a copy of you.", 1)
	local spec: { who: string, set: string?, kg: number, level: number } = { who = "Me", kg = 93, level = 0.75 }
	local who: { Choice }, gear: { Choice }, classes: { Choice }, levels: { Choice } = {}, {}, {}, {}
	for _, one in ipairs(FilmConfig.Who) do
		table.insert(who, { label = one.label, value = one.id })
	end
	for _, one in ipairs(FilmConfig.Gear) do
		table.insert(gear, { label = one.label, value = one.id })
	end
	for _, kg in ipairs(AdminConfig.BodyPreviewClasses) do
		table.insert(classes, { label = tostring(kg), value = kg })
	end
	for _, level in ipairs(AdminConfig.BodyPreviewLevels) do
		table.insert(levels, { label = string.format("%d%%", level * 100), value = level })
	end
	choices("Who", "WHO", 3, who, 1, function(value)
		spec.who = value
	end)
	choices("Gear", "GEAR", 3, gear, 1, function(value)
		spec.set = value
	end)
	choices("Class", "WEIGHT CLASS IN KG (NOT FOR ME)", #classes, classes, 6, function(value)
		spec.kg = value
	end)
	choices("Level", "HOW TRAINED (NOT FOR ME)", #levels, levels, 4, function(value)
		spec.level = value
	end)
	local chosen = 1
	row("Add", { { text = "ADD WHERE I LOOK", press = function()
		ask("FilmAdd", view({ who = spec.who, set = spec.set, kg = spec.kg, level = spec.level }))
	end } })

	label("CastLabel", "THE ACTORS OUT NOW: PICK ONE")
	local cast: { TextButton } = {}
	local count = 0
	for index = 1, FilmConfig.MostActors do
		local at, wide = cell((index - 1) % 4 + 1, 4, y + (index - 1) // 4 * (ROW + GAP), ROW)
		cast[index] = UIStyle.button(page, "Actor" .. index, "-", at, wide, "outline", function()
			if index <= count then
				chosen = index
				for other, button in ipairs(cast) do
					light(button, other == chosen)
				end
			end
		end)
		cast[index].TextTruncate = Enum.TextTruncate.AtEnd
	end
	y += math.ceil(FilmConfig.MostActors / 4) * (ROW + GAP) + 4
	row("Place", {
		{ text = "MOVE THEM HERE", press = function()
			ask("FilmMark", view({ actor = chosen }))
		end },
		{ text = "FACE THE CAMERA", press = function()
			ask("FilmMark", view({ actor = chosen, turn = true }))
		end },
	})
	row("Gone", {
		{ text = "REMOVE THEM", press = function()
			ask("FilmRemove", { actor = chosen })
		end },
		{ text = "REMOVE EVERYBODY", press = function()
			ask("FilmClear", nil)
		end },
	})
	y += 8

	-- Their moves. The last one played is G's.
	local take: { [string]: any }? = nil
	local function playIt(kind: string, id: string)
		take = { actor = chosen, kind = kind, id = id }
		ask("FilmAct", take, true)
	end
	AdminFreecam.setTake(function()
		if take then
			ask("FilmAct", take)
		end
	end)
	local first: { [string]: number } = {}
	for index, fighter in ipairs(AdminPlacesConfig.Fighters) do
		for _, id in ipairs({ fighter.entrance or "", fighter.celebration or "" }) do
			first[id] = index
		end
	end
	local function moves(kind: string): { any }
		local list: { any } = {}
		for index, item in ipairs(LoadoutConfig.items(kind)) do
			table.insert(list, { id = item.id, name = item.name, about = item.rarity, at = first[item.id] or 100 + index })
		end
		-- (the set characters' own first)
		table.sort(list, function(a, b)
			return a.at < b.at
		end)
		return list
	end
	local exits: { any }, emotes: { any } = {}, {}
	for _, fighter in ipairs(AdminPlacesConfig.Fighters) do
		for _, leave in ipairs(fighter.leaves or {}) do
			table.insert(exits, { id = leave.id, name = fighter.name, about = leave.label })
		end
	end
	for _, emote in ipairs(EmoteConfig.List) do
		table.insert(emotes, { id = emote.id, name = emote.name, about = emote.rarity })
	end
	for _, one in ipairs({
		{ "Entrance", "WALK-OUTS", moves("Entrance") }, { "Celebration", "CELEBRATIONS", moves("Celebration") },
		{ "Leave", "WAYS OFF THE PLATFORM", exits }, { "Emote", "EMOTES", emotes },
	} :: { any }) do
		y = AdminSetsPages.picker(page, cell, y, "Film" .. one[1], one[2], one[3], { { text = "PLAY IT", press = function(id: string)
			playIt(one[1], id)
		end } })
	end

	-- ------------------------------------------------------------ STATE
	heading("StateTitle", "FILL STATE", "A State meet full of computer lifters, to fly around or to lift in. I LIFT TOO: you choose your weights, walk out and "
		.. "lift, first every round. I FILM: the one picked under ACTORS goes first. Nothing in it is saved. More lifters need a stronger PC.", 3)
	local state: { [string]: any } = {}
	local counts: { Choice }, lifts: { Choice } = {}, { { label = "ALL THREE", value = nil } }
	for _, value in ipairs(FilmConfig.StateCounts) do
		table.insert(counts, { label = value .. " LIFTERS", value = value })
	end
	for _, lift in ipairs(MeetConfig.LiftOrder) do
		table.insert(lifts, { label = string.upper(lift), value = lift })
	end
	choices("Me", "WHAT YOU DO", 2, { { label = "I FILM", value = false }, { label = "I LIFT TOO", value = true } }, 1, function(value)
		state.me = value
	end)
	choices("Count", "HOW MANY", #counts, counts, 2, function(value)
		state.count = value
	end)
	choices("Crowd", "WHAT THE OTHERS WEAR", 3, { { label = "NORMAL GEAR", value = "Normal" }, { label = "A MIX", value = "Mix" }, { label = "ANIME SETS", value = "Sets" } },
		2, function(value)
			state.crowd = value
		end)
	choices("Lift", "WHICH LIFT", #lifts, lifts, 1, function(value)
		state.lift = value
	end)
	choices("Result", "HOW THE LIFTS GO", 3, { { label = "NORMAL", value = nil }, { label = "ALL GOOD", value = "Pass" }, { label = "ALL MISSED", value = "Fail" } },
		1, function(value)
			state.result = value
		end)
	choices("Only", "WHO LIFTS", 2, { { label = "EVERYBODY", value = false }, { label = "JUST THE FIRST ONE", value = true } }, 1, function(value)
		state.only = value
	end)
	row("State", {
		{ text = "START STATE", press = function()
			state.star = { who = spec.who, set = spec.set, kg = spec.kg, level = spec.level }
			ask("FilmState", state)
		end },
		{ text = "STOP STATE", press = function()
			ask("FilmStateStop", nil)
		end },
	})
	local spacer = Instance.new("Frame")
	spacer.Name = "BottomSpace"
	spacer.BackgroundTransparency = 1
	spacer.Position = UDim2.fromOffset(0, y)
	spacer.Size = UDim2.new(1, 0, 0, 20)
	spacer.Parent = page

	return function(names: { string })
		-- (the one just added is picked)
		if #names > count then
			chosen = #names
		end
		count = #names
		chosen = math.clamp(chosen, 1, math.max(1, count))
		for index, button in ipairs(cast) do
			button.Text = if names[index] then index .. " " .. string.upper(names[index]) else "-"
			light(button, names[index] ~= nil and index == chosen)
		end
	end
end

return AdminFilmPage
