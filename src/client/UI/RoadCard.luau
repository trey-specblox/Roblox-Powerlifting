--!strict
--[[
	RoadCard
	Client / UI

	THE ROAD TO NATIONALS in one picture (user, 2027-01-01): three stops with their meet's picture (LOCAL MEETS, STATE, NATIONALS), what
	to do at each, how far along this player is, what a meet there pays, a YOU ARE HERE tag, the next step in one sentence, and one big
	button that takes them there.

	It opens when the first day is over, with the Gym Owner's last words (UI/Tutorial), and whenever the ROAD TO NATIONALS line on the
	right is pressed (UI/WhatsNext). The X closes it.

	Display only: the numbers are the server's (LocalMeetRemotes.LobbyState); the button asks for a trip like the MEETS menu's cards.

	PERFORMANCE: built when it opens, gone when it closes; no loop but the clock once a second.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local BattlePassConfig = require(Shared:WaitForChild("Config"):WaitForChild("BattlePassConfig"))
local GearStatsConfig = require(Shared:WaitForChild("Config"):WaitForChild("GearStatsConfig"))
local RoadConfig = require(Shared:WaitForChild("Config"):WaitForChild("RoadConfig"))

local Gamepad = require(script.Parent:WaitForChild("Gamepad"))
local MenuKeys = require(script.Parent:WaitForChild("MenuKeys"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))

local RoadCard = {}

local make = UIFancy.make
local C = UIStyle.Colours
local W = RoadConfig.Words
local SCENE = "RoadCard"
local BOX = Vector2.new(1120, 560)
local CARD = Vector2.new(334, 318)
local CARD_Y, PICTURE_H = 124, 150
local ART = Vector2.new(1280, 720) -- the size of MeetPickerConfig.Art
local GAP = 32 -- (between two stops; the arrow stands in it)
local EDGE = 14
local GREEN_TOP, GREEN_BOTTOM = Color3.fromRGB(126, 226, 92), Color3.fromRGB(54, 158, 52)
local DONE = Color3.fromRGB(84, 200, 92)

-- Where the player is. `share` 0 to 1 and `text` of each bar; `go`: what the button does, answering why not when it can't.
export type Road = {
	at: RoadConfig.StopId,
	counts: { [string]: { have: number, need: number } },
	next: () -> string, -- (asked every second: it holds a clock)
	button: string,
	go: () -> string?,
}

local gui: ScreenGui? = nil

function RoadCard.isOpen(): boolean
	return gui ~= nil
end

function RoadCard.close()
	local was = gui
	gui = nil
	if was then
		was:Destroy()
		MenuKeys.setScene(SCENE, false)
	end
end

-- `said`: somebody's words in place of the line under the title. `news`: a stop was just reached: the title says so, and its
-- DONE is stamped on.
function RoadCard.open(road: Road, said: string?, news: string?)
	if gui then
		return
	end
	local screen = make("ScreenGui", { Name = SCENE, ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.None,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 60 }) :: ScreenGui
	screen:SetAttribute("StaysInScenes", true)
	gui = screen
	local dim = make("Frame", { Name = "Dim", BackgroundColor3 = C.navyDeep, BackgroundTransparency = 1, BorderSizePixel = 0, Active = true,
		Size = UDim2.fromScale(1, 1), Parent = screen })
	TweenService:Create(dim, TweenInfo.new(0.25), { BackgroundTransparency = 0.35 }):Play()

	local box = make("Frame", { Name = "Box", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(BOX.X, BOX.Y),
		BackgroundColor3 = C.navy, BorderSizePixel = 0, Active = true, ZIndex = 2, Parent = screen })
	UIFancy.corner(box, UDim.new(0, 26))
	UIFancy.outline(box, 5, C.yellow)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(UIFancy.White, Color3.fromRGB(165, 172, 210)), Parent = box })
	local scale = make("UIScale", { Parent = box })
	local function whole(): number
		local size = screen.AbsoluteSize
		return math.min(1.3, (size.X - 2 * EDGE) / BOX.X, (size.Y - 2 * EDGE) / (BOX.Y + 24))
	end

	local title = UIFancy.words(box, "Title", UDim2.fromOffset(28, 14), UDim2.fromOffset(BOX.X - 130, 50), 46, 4, C.yellow)
	title.Text, title.ZIndex, title.TextXAlignment = news or W.Title, 3, Enum.TextXAlignment.Left
	local why = UIFancy.words(box, "Why", UDim2.fromOffset(28, 64), UDim2.fromOffset(BOX.X - 130, 32), 25, 0, nil, UIFancy.BodyFont)
	why.TextScaled = true -- (the Gym Owner's whole sentence on one line: it ended in "Nationals! Just", phone test 2027-01-01)
	make("UITextSizeConstraint", { MaxTextSize = 25, MinTextSize = 14, Parent = why })
	why.Text, why.ZIndex, why.TextXAlignment = said or W.Why, 3, Enum.TextXAlignment.Left

	local here = 1
	for index, stop in ipairs(RoadConfig.Stops) do
		if stop.id == road.at then
			here = index
		end
	end
	local left = (BOX.X - 3 * CARD.X - 2 * GAP) / 2
	for index, stop in ipairs(RoadConfig.Stops) do
		local x = left + (index - 1) * (CARD.X + GAP)
		local current, passed = index == here, index < here
		local card = make("Frame", { Name = "Stop_" .. stop.id, Position = UDim2.fromOffset(x, CARD_Y), Size = UDim2.fromOffset(CARD.X, CARD.Y),
			BackgroundColor3 = if current then Color3.fromRGB(58, 78, 150) else Color3.fromRGB(38, 50, 98), BorderSizePixel = 0, ZIndex = 3, Parent = box })
		UIFancy.corner(card, UDim.new(0, 18))
		UIFancy.outline(card, if current then 5 else 3, if current then C.yellow else nil)
		local picture = make("ImageLabel", { Name = "Picture", BackgroundColor3 = C.ink, BorderSizePixel = 0, Position = UDim2.fromOffset(8, 8),
			Size = UDim2.fromOffset(CARD.X - 16, PICTURE_H), ScaleType = Enum.ScaleType.Stretch, Image = stop.picture,
			-- (from the picture's top edge down: cut in the middle, the tag stood over the first lifter's eyes)
			ImageRectSize = Vector2.new(ART.X, ART.X * PICTURE_H / (CARD.X - 16)),
			ImageColor3 = if index > here then Color3.fromRGB(150, 150, 165) else UIFancy.White, ZIndex = 4, Parent = card })
		UIFancy.corner(picture, UDim.new(0, 13))
		local function line(name: string, y: number, high: number, size: number, stroke: number, colour: Color3?, font: Font?): TextLabel
			local words = UIFancy.words(card, name, UDim2.fromOffset(12, y), UDim2.fromOffset(CARD.X - 24, high), size, stroke, colour, font)
			words.ZIndex, words.TextScaled = 4, true
			make("UITextSizeConstraint", { MaxTextSize = size, MinTextSize = 12, Parent = words })
			return words
		end
		line("Name", PICTURE_H + 12, 36, 34, 3).Text = stop.name
		line("Task", PICTURE_H + 48, 28, 23, 0, nil, UIFancy.BodyFont).Text = stop.task
		local count = road.counts[stop.id]
		if stop.count and count then
			local track = make("Frame", { Name = "Track", Position = UDim2.fromOffset(16, PICTURE_H + 82), Size = UDim2.fromOffset(CARD.X - 32, 34),
				BackgroundColor3 = C.ink, BorderSizePixel = 0, ZIndex = 4, Parent = card })
			UIFancy.corner(track, UDim.new(0.5, 0))
			UIFancy.outline(track, 2.5)
			local share = if passed then 1 else math.clamp(count.have / math.max(count.need, 1), 0, 1)
			if share > 0 then
				local fill = make("Frame", { Name = "Fill", Size = UDim2.fromScale(0.1, 1), BackgroundColor3 = if passed then DONE else C.yellow,
					BorderSizePixel = 0, ZIndex = 5, Parent = track })
				UIFancy.corner(fill, UDim.new(0.5, 0))
				TweenService:Create(fill, TweenInfo.new(0.7, Enum.EasingStyle.Quad, Enum.EasingDirection.Out, 0, false, 0.3),
					{ Size = UDim2.fromScale(math.max(0.1, share), 1) }):Play()
			end
			local words = UIFancy.words(track, "Count", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 21, 3)
			words.Text, words.ZIndex = if passed then W.Done else string.format("%d / %d %s", count.have, count.need, stop.count), 6
		elseif stop.prize then
			line("Prize", PICTURE_H + 82, 34, 21, 3, C.yellow).Text = stop.prize
		end
		make("ImageLabel", { Name = "Coin", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 0.5), Position = UDim2.fromOffset(20, PICTURE_H + 142),
			Size = UDim2.fromOffset(34, 34), ScaleType = Enum.ScaleType.Fit, Image = BattlePassConfig.Icons.Coins, ZIndex = 4, Parent = card })
		local pays = line("Pays", PICTURE_H + 126, 32, 23, 2.5)
		pays.Position, pays.Size = UDim2.fromOffset(60, PICTURE_H + 126), UDim2.fromOffset(CARD.X - 76, 32)
		pays.Text, pays.TextXAlignment = stop.pays, Enum.TextXAlignment.Left
		if current or passed then
			local tag = make("Frame", { Name = "Tag", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(CARD.X / 2, -5), Size = UDim2.fromOffset(if current then 190 else 104, 34),
				BackgroundColor3 = if current then C.yellow else DONE, BorderSizePixel = 0, ZIndex = 7, Parent = card })
			UIFancy.corner(tag, UDim.new(0.5, 0))
			UIFancy.outline(tag, 3)
			local words = UIFancy.words(tag, "Words", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 21, 0, UIFancy.Ink)
			words.Text, words.ZIndex = if current then W.Here else W.Done, 8
			-- (the stop just reached gets its DONE stamped on, then the next one its tag)
			if news and index >= here - 1 then
				local stamp = make("UIScale", { Scale = 0, Parent = tag }) :: UIScale
				task.delay(if current then 1.1 else 0.5, function()
					stamp.Scale = 2.4
					TweenService:Create(stamp, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 1 }):Play()
				end)
			end
		end
		if index < #RoadConfig.Stops then
			local arrow = UIFancy.words(box, "Arrow" .. index, UDim2.fromOffset(x + CARD.X - 4, CARD_Y + 50), UDim2.fromOffset(GAP + 8, 64), 54, 4, if passed then DONE else C.yellow)
			arrow.Text, arrow.ZIndex = ">", 9
		end
	end

	local nextStep = UIFancy.words(box, "Next", UDim2.fromOffset(28, BOX.Y - 104), UDim2.fromOffset(BOX.X - 56 - 400, 88), 26, 0, nil, UIFancy.BodyFont)
	nextStep.Text, nextStep.ZIndex, nextStep.TextXAlignment = road.next(), 3, Enum.TextXAlignment.Left
	local asking = false
	local go = UIFancy.button(box, "Go", road.button, UDim2.fromOffset(BOX.X - 28 - 380, BOX.Y - 96), UDim2.fromOffset(380, 72), GREEN_TOP, GREEN_BOTTOM, 31, function()
		if asking then
			return
		end
		asking = true
		local problem = road.go()
		asking = false
		if problem == nil then
			RoadCard.close()
		elseif gui == screen then
			nextStep.Text = problem
			nextStep:SetAttribute("Problem", true)
		end
	end)
	go.ZIndex = 4
	local x = UIStyle.cornerX(box, RoadCard.close, UDim2.new(1, -42, 0, 42))
	Gamepad.onBack(x, RoadCard.close)

	MenuKeys.setScene(SCENE, true, SCENE)
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	scale.Scale = whole() * 0.8
	TweenService:Create(scale, TweenInfo.new(0.3, Enum.EasingStyle.Back), { Scale = whole() }):Play()
	screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
		scale.Scale = whole()
	end)
	local sound = make("Sound", { Name = "Open", SoundId = if news then GearStatsConfig.Sounds.Big else GearStatsConfig.Sounds.Tick, Volume = 0.5, Parent = screen })
	sound:Play()
	task.spawn(function()
		while gui == screen do
			task.wait(1)
			if gui == screen and nextStep:GetAttribute("Problem") ~= true then
				nextStep.Text = road.next()
			end
		end
	end)
end

return RoadCard
