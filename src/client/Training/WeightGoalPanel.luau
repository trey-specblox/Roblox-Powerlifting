--!strict
--[[
	WeightGoalPanel
	Client / Training

	The BODYWEIGHT panel of the rack's menu (GAME_DESIGN §38.3, user 2026-12-28: "Were gonna add a panel. and when players are
	training at a rack, and they pick weight gain to a weight class. they will afk at a rack, and the gains will slowly increase
	or decrease"): what they weigh, the class they are heading for, how long that takes, and one button a class (STAY keeps the
	weight they have). Beside the menu on a computer; over it on a phone, opened by a button on its top edge.

	It only asks: the server checks the class, warns about a Nationals or Worlds spot, and moves the weight while they train
	(StatsRemotes.SET_WEIGHT_GOAL, the same goal as the STATS screen's).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BodyweightConfig = require(Shared:WaitForChild("Config"):WaitForChild("BodyweightConfig"))
local WeightClass = require(Shared:WaitForChild("Progression"):WaitForChild("WeightClass"))
local StatsRemotes = require(Shared:WaitForChild("Stats"):WaitForChild("StatsRemotes"))
local UIStyle = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIStyle"))
local C = UIStyle.Colours
local SIZES = UIStyle.TextSizes

local WeightGoalPanel = {}

WeightGoalPanel.Width = 300
local HEIGHT = 430
local COLUMNS = 3
local EPS = 0.005

export type Panel = {
	-- What the server says they weigh and are heading for (kg).
	show: (weightKg: number?, goalKg: number?) -> (),
}

-- "53.01 KG", and a time as "12 HOURS", "40 MINUTES".
local function timeText(hours: number): string
	if hours < 1 then
		return string.format("%d MINUTES", math.max(1, math.ceil(hours * 60)))
	end
	local whole = math.floor(hours + 0.5)
	return string.format("%d HOUR%s", whole, if whole == 1 then "" else "S")
end

-- `holder`: the menu's panel. `cover`: a phone, the panel lies over the menu and opens with its own button.
function WeightGoalPanel.make(holder: Frame, cover: boolean): Panel
	local weightKg: number?, goalKg: number? = nil, nil
	local pending: string? = nil
	local sending = false

	local panel, body = UIStyle.panel(holder, "Weight", if cover then UDim2.fromOffset(0, 0) else UDim2.new(1, 26, 0, 0),
		if cover then UDim2.fromScale(1, 1) else UDim2.fromOffset(WeightGoalPanel.Width, HEIGHT))
	panel.ZIndex = 20
	panel.Active = true -- (a press on it never reaches the menu under it)
	panel.Visible = not cover
	UIStyle.titleTag(panel, "Tag", "BODYWEIGHT", UDim2.fromOffset(-12, -28), UDim2.fromOffset(236, 48), nil, "chevron")

	-- (left: what they weigh; the classes under it, or beside it on a phone)
	local textWidth = if cover then 400 else WeightGoalPanel.Width - 44
	local weight = UIStyle.text(body, "Kg", UDim2.fromOffset(22, 30), UDim2.fromOffset(textWidth, 38), 32, C.yellow, UIStyle.heading())
	local class = UIStyle.text(body, "Class", UDim2.fromOffset(22, 68), UDim2.fromOffset(textWidth, 24), SIZES.body, C.white)
	local goal = UIStyle.text(body, "Goal", UDim2.fromOffset(22, if cover then 112 else 306), UDim2.fromOffset(textWidth, 26), SIZES.body,
		C.white, UIStyle.heading())
	local note = UIStyle.text(body, "Note", UDim2.fromOffset(22, if cover then 144 else 334), UDim2.fromOffset(textWidth, 100), SIZES.small,
		C.muted)
	note.TextWrapped = true
	note.TextYAlignment = Enum.TextYAlignment.Top

	local grid = Instance.new("Frame")
	grid.Name = "Classes"
	grid.BackgroundTransparency = 1
	grid.Position = if cover then UDim2.fromOffset(470, 34) else UDim2.fromOffset(22, 138)
	grid.Size = if cover then UDim2.new(0, 600, 1, -56) else UDim2.fromOffset(textWidth, 160)
	grid.Parent = body
	if not cover then
		UIStyle.sectionHead(body, "Pick", "PICK YOUR CLASS", UDim2.fromOffset(22, 106), 190, textWidth, "bar")
	end
	local layout = Instance.new("UIGridLayout")
	layout.CellPadding = UDim2.fromOffset(8, 8)
	layout.CellSize = UDim2.new(1 / COLUMNS, -8, 1 / 3, -8)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = grid

	local buttons: { [string]: TextButton } = {}

	local function goalNow(): string?
		if weightKg == nil or goalKg == nil or math.abs(goalKg - weightKg) < EPS then
			return BodyweightConfig.Maintain
		end
		return WeightClass.resolve(goalKg).label
	end

	local function draw(message: string?, colour: Color3?)
		if weightKg == nil then
			return
		end
		local now: number = weightKg
		weight.Text = string.upper(BodyweightConfig.text(now))
		class.Text = string.upper(WeightClass.resolve(now).label) .. " CLASS"
		local chosen = goalNow()
		for key, button in pairs(buttons) do
			local on = key == chosen
			button.BackgroundColor3 = if on then C.yellow else C.navyDeep
			button.TextColor3 = if on then C.ink else C.white
		end
		if chosen == BodyweightConfig.Maintain or goalKg == nil then
			goal.Text = "STAYING THE SAME"
			note.Text = message or "Pick a class. Your weight moves toward it the whole time you train at a rack, even when you're away."
		else
			local target: number = goalKg
			local up = target > now
			goal.Text = (if up then "GAINING TO " else "LOSING TO ") .. string.upper(chosen :: string)
			local hours = math.abs(target - now) / BodyweightConfig.KgPerHour
			local open = target >= BodyweightConfig.OpenClassCeilingKg - EPS
			note.Text = message or string.format("%s%g kg every hour you train at a rack.%s", if up then "+" else "-",
				BodyweightConfig.KgPerHour, if open then " Goes on until you pick STAY." else " Done in " .. string.lower(timeText(hours)) .. ".")
		end
		note.TextColor3 = colour or C.muted
	end

	local function ask(key: string)
		if sending then
			return
		end
		sending = true
		local confirmed = pending == key
		task.spawn(function()
			local ok, reply = pcall(function()
				return StatsRemotes.waitForClient(ReplicatedStorage).setWeightGoal:InvokeServer(key, confirmed)
			end)
			sending = false
			pending = nil
			local answer = if ok and typeof(reply) == "table" then reply :: StatsRemotes.WeightGoalReply else nil
			if answer == nil then
				draw("Couldn't reach the server. Try again.", C.red)
			elseif answer.outcome == "NeedsConfirm" then
				pending = key
				draw(answer.message .. " Press it again to go anyway.", C.yellow)
			elseif answer.outcome == "Set" then
				goalKg = answer.targetKg or goalKg
				draw()
			else
				draw(answer.message, C.red)
			end
		end)
	end

	local function add(key: string, words: string, order: number)
		local button = UIStyle.button(grid, "Class_" .. order, words, UDim2.new(), UDim2.new(), "outline", function()
			ask(key)
		end)
		button.TextScaled = false
		button.TextSize = if cover then SIZES.body + 4 else SIZES.body
		button.LayoutOrder = order
		buttons[key] = button
	end
	add(BodyweightConfig.Maintain, "STAY", 0)
	for index, label in ipairs(BodyweightConfig.classLabels()) do
		add(label, string.upper(label), index)
	end

	local open: TextButton? = nil
	if cover then
		-- (what stands out of the menu's edges would show round this one: its title, its EXIT and the button itself)
		local under: { GuiObject } = {}
		for _, name in ipairs({ "Tag", "Exit" }) do
			local one = holder:FindFirstChild(name)
			if one and one:IsA("GuiObject") then
				table.insert(under, one)
			end
		end
		local function setOpen(on: boolean)
			panel.Visible = on
			for _, one in ipairs(under) do
				one.Visible = not on
			end
		end
		open = UIStyle.button(holder, "WeightOpen", "BODYWEIGHT", UDim2.new(1, -360, 0, -26), UDim2.fromOffset(340, 48), "primary", function()
			setOpen(true)
		end)
		table.insert(under, open :: TextButton)
		UIStyle.button(panel, "WeightClose", "DONE", UDim2.new(1, -190, 0, -26), UDim2.fromOffset(170, 48), "primary", function()
			setOpen(false)
		end)
		holder:GetPropertyChangedSignal("Visible"):Connect(function()
			setOpen(false)
		end)
	end

	return {
		show = function(kg: number?, target: number?)
			if kg == nil then
				return
			end
			local moved = weightKg == nil or math.abs(kg - (weightKg :: number)) > EPS or goalKg ~= target
			weightKg, goalKg = kg, target
			if open then
				open.Text = "WEIGHT: " .. string.upper(BodyweightConfig.text(kg))
			end
			-- (a warning waiting for its second press stays readable while the weight ticks)
			if moved and pending == nil then
				draw()
			end
		end,
	}
end

return WeightGoalPanel
