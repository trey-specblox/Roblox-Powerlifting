--!strict
--[[
	AdminBuyPage
	Client / UI

	The admin panel's BUY TEST page (user 2026-12-30): START FRESH (own nothing), CALL THE STRONGMAN (Titan Fuel is
	sold in his bag), and everything the game sells for Robux with BUY and TAKE BACK. BUY closes the panel, so its scene is seen.
	Only asks: the server checks the account, and plays on a copy of the save from the first press (server Admin/AdminBuy).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local BattlePassConfig = require(Config:WaitForChild("BattlePassConfig"))
local StoreConfig = require(Config:WaitForChild("StoreConfig"))
local AdminSetsPages = require(script.Parent:WaitForChild("AdminSetsPages"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local C = UIStyle.Colours
local SIZES = UIStyle.TextSizes

local AdminBuyPage = {}

local MARGIN, GAP, ROW = 24, 10, 56

-- Returns what to call with the keys owned now.
function AdminBuyPage.build(page: Instance, top: number, cell: AdminSetsPages.Cell, ask: AdminSetsPages.Ask): (owned: { [string]: boolean }) -> ()
	local y = top + 2
	local note = UIStyle.text(page, "Note", UDim2.fromOffset(MARGIN, y), UDim2.new(1, -2 * MARGIN, 0, 76), SIZES.small, C.white)
	note.TextYAlignment = Enum.TextYAlignment.Top
	note.Text = "No Robux is used. From your first press here NOTHING YOU DO IS SAVED until you leave and join again. "
		.. "To buy like a player does, press START FRESH, close this, and use the STORE, the PASS or the strongman's bag."
	y += 82
	local position, size = cell(1, 2, y, ROW)
	UIStyle.button(page, "Fresh", "START FRESH: OWN NOTHING", position, size, "outline", function()
		ask("BuyTestFresh", nil)
	end)
	position, size = cell(2, 2, y, ROW)
	UIStyle.button(page, "Strongman", "CALL THE STRONGMAN", position, size, "outline", function()
		ask("SpawnStrongman", nil)
	end)
	y += ROW + GAP + 8

	local list: { { key: string, name: string } } = {}
	for _, kind in ipairs({ "Premium", "PremiumPlus" }) do
		table.insert(list, { key = kind, name = BattlePassConfig.Products[kind].name })
	end
	for _, item in ipairs(StoreConfig.Items) do
		table.insert(list, { key = item.key, name = item.name })
	end
	for _, key in ipairs({ "LuckSpin", "QuestReset", "CookSkip" }) do
		table.insert(list, { key = key, name = StoreConfig.Extras[key].name })
	end
	local states: { [string]: TextLabel } = {}
	for _, one in ipairs(list) do
		local at, wide = cell(1, 2, y, ROW)
		local name = UIStyle.text(page, "Name_" .. one.key, at, UDim2.new(wide.X.Scale, wide.X.Offset, 0, 30), SIZES.body, C.white, UIStyle.heading())
		name.TextWrapped = false
		name.TextTruncate = Enum.TextTruncate.AtEnd
		name.Text = one.name
		local state = UIStyle.text(page, "State_" .. one.key, at + UDim2.fromOffset(0, 28), UDim2.new(wide.X.Scale, wide.X.Offset, 0, 24), SIZES.small, C.muted)
		state.TextWrapped = false
		states[one.key] = state
		for index, what in ipairs({ { "BUY", "Buy" }, { "TAKE BACK", "Take" } }) do
			local where, big = cell(2 + index, 4, y, ROW)
			UIStyle.button(page, what[2] .. "_" .. one.key, what[1], where, big, "outline", function()
				ask("BuyTest", { id = one.key, value = what[2] }, what[2] == "Buy")
			end)
		end
		y += ROW + GAP
	end
	local spacer = Instance.new("Frame")
	spacer.Name = "BottomSpace"
	spacer.BackgroundTransparency = 1
	spacer.Position = UDim2.fromOffset(0, y)
	spacer.Size = UDim2.new(1, 0, 0, 20)
	spacer.Parent = page

	return function(owned: { [string]: boolean })
		for key, state in pairs(states) do
			-- (the last three are used up: they only show while one waits)
			state.Text = if StoreConfig.Extras[key] then (if owned[key] then "ONE WAITING" else "NONE WAITING") elseif owned[key] then "YOURS" else "NOT YOURS"
			state.TextColor3 = if owned[key] then C.yellow else C.muted
		end
	end
end

return AdminBuyPage
