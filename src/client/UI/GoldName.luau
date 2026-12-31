--!strict
--[[
	GoldName
	Client / UI

	COLOURED NAMES (user 2026-12-30: "premium only gets gold name, and premium plus gets a rainbow name that like switches between
	colors"): PREMIUM gives a GOLD name and PREMIUM PLUS a RAINBOW one that keeps changing colour. Everybody sees it, over their head
	(RankNameTags) and in the chat. It gives nothing else. The server says who has which (PassService.nameLook).

	They choose what to wear (user 2026-12-30: "where do we equipt gold name you didnt even add that to the customization"): RANKS >
	TITLES has WHITE, GOLD and RAINBOW. SETTINGS and the card after buying (UI/PurchaseCard) switch the coloured name on and off. The
	choice is saved (SettingsConfig "GoldName": coloured at all, "RainbowName": rainbow and not gold).

		GoldName.best(player)          what they own: "Rainbow" (gold too), "Gold" or nil
		GoldName.look(player)          what they wear now, or nil (white)
		GoldName.wear(look)            this player's own choice (nil: white)
		GoldName.paint(label, look, plain)   draws a TextLabel that way; `plain` is its colour without one
		GoldName.connect(player, redraw)     calls redraw whenever what they own or wear changes; returns the connections

	PERFORMANCE: one slow loop colours every rainbow name on the screen, and only while there is one.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextChatService = game:GetService("TextChatService")

local SettingsConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("SettingsConfig"))

local GoldName = {}

local COLOURED, RAINBOW = "GoldName", "RainbowName"
local ATTRIBUTE = "GoldName"
-- The rainbow: a name shows SPREAD of all colours at once, and every colour has gone by after CYCLE seconds.
local CYCLE, SPREAD, STEPS = 5, 0.4, 5
local STEP_SECONDS = 1 / 20

GoldName.Colour = Color3.fromRGB(255, 208, 46)
GoldName.Words = { Gold = "GOLD NAME", Rainbow = "RAINBOW NAME" } :: { [string]: string }

local painted: { [TextLabel]: UIGradient } = {}
local running = false

local function hue(at: number): Color3
	return Color3.fromHSV(at % 1, 0.7, 1)
end

local function colours(): ColorSequence
	local start = -os.clock() / CYCLE
	local points = {}
	for i = 0, STEPS do
		table.insert(points, ColorSequenceKeypoint.new(i / STEPS, hue(start + i / STEPS * SPREAD)))
	end
	return ColorSequence.new(points)
end

local function run()
	if running then
		return
	end
	running = true
	task.spawn(function()
		while next(painted) do
			local now = colours()
			for label, gradient in pairs(painted) do
				if label:IsDescendantOf(game) and gradient.Parent == label then
					gradient.Color = now
				else
					painted[label] = nil
				end
			end
			task.wait(STEP_SECONDS)
		end
		running = false
	end)
end

function GoldName.best(player: Player): string?
	local look = player:GetAttribute(ATTRIBUTE)
	return if look == "Rainbow" or look == "Gold" then look else nil
end

function GoldName.look(player: Player): string?
	local best = GoldName.best(player)
	if best == nil or player:GetAttribute(SettingsConfig.attribute(COLOURED)) == true then
		return nil
	end
	return if best == "Rainbow" and player:GetAttribute(SettingsConfig.attribute(RAINBOW)) == true then "Gold" else best
end

local function switch(id: string, on: boolean)
	local attribute = SettingsConfig.attribute(id)
	if (Players.LocalPlayer:GetAttribute(attribute) ~= true) == on then
		return
	end
	Players.LocalPlayer:SetAttribute(attribute, not on) -- (at once; the server's own answer follows)
	local remote = ReplicatedStorage:FindFirstChild(SettingsConfig.RemoteName)
	if remote and remote:IsA("RemoteEvent") then
		remote:FireServer(id, not on)
	end
end

function GoldName.wear(look: string?)
	if look then
		switch(RAINBOW, look == "Rainbow")
	end
	switch(COLOURED, look ~= nil)
end

function GoldName.paint(label: TextLabel, look: string?, plain: Color3?)
	local old = painted[label]
	if old then
		painted[label] = nil
		old:Destroy()
	end
	if look == "Rainbow" then
		local gradient = Instance.new("UIGradient")
		gradient.Name = "Rainbow"
		gradient.Color = colours()
		gradient.Parent = label
		label.TextColor3 = Color3.new(1, 1, 1)
		-- (a moment later: the label may not be on the screen yet)
		task.defer(function()
			if gradient.Parent == label then
				painted[label] = gradient
				run()
			end
		end)
	else
		label.TextColor3 = if look == "Gold" then GoldName.Colour else plain or Color3.new(1, 1, 1)
	end
end

function GoldName.connect(player: Player, redraw: () -> ()): { RBXScriptConnection }
	local out = {}
	for _, attribute in ipairs({ ATTRIBUTE, SettingsConfig.attribute(COLOURED), SettingsConfig.attribute(RAINBOW) }) do
		table.insert(out, player:GetAttributeChangedSignal(attribute):Connect(redraw))
	end
	return out
end

-- A name for the chat, each letter its own colour (a chat line can't move). Names with rich text signs in them stay whole.
local function chatName(text: string, look: string): string
	if look == "Gold" or string.find(text, "[<&]") or utf8.len(text) == nil then
		return string.format('<font color="#%s"><b>%s</b></font>', (if look == "Gold" then GoldName.Colour else hue(0.8)):ToHex(), text)
	end
	local count, index, out = utf8.len(text) :: number, 0, {}
	for from, to in utf8.graphemes(text) do
		table.insert(out, string.format('<font color="#%s">%s</font>', hue(index / math.max(count, 1) * 0.9):ToHex(), string.sub(text, from, to)))
		index += 1
	end
	return "<b>" .. table.concat(out) .. "</b>"
end

function GoldName.start()
	TextChatService.OnIncomingMessage = function(message: TextChatMessage): TextChatMessageProperties?
		local source = message.TextSource
		local player = source and Players:GetPlayerByUserId(source.UserId)
		local look = player and GoldName.look(player)
		if look == nil or message.PrefixText == "" then
			return nil
		end
		local properties = Instance.new("TextChatMessageProperties")
		properties.PrefixText = chatName(message.PrefixText, look)
		return properties
	end
end

return GoldName
