--!strict
--[[
	Tutorial
	Client / UI

	A brand-new player's start, after their dream (World/DreamScene), on their own screen (TutorialConfig, GAME_DESIGN §52; the
	server's World/TutorialService owns the steps, the tips and the gifts). First straight to their first meet; from then on the
	rest comes up while they play (user 2027-01-01: "mixed into the gameplay instead of seeming like just a tutorial"):

	  - the CARD at the top: the Gym Owner's face and a few words. On the way to the first meet: what to do, what he gives for it,
	    SKIP (which asks first, UI/SkipWarning). Later an OFFER ("HUNGRY? MEET THE CHEF AT W CHEWS"): SHOW ME brings the arrows, the X
	    leaves it, and it goes by itself after TutorialConfig.OfferSeconds;
	  - what it is ALL FOR: his short lessons (UI/CoachLesson, TutorialConfig.Lessons) the first time a rack's panel or the stats
	    are opened, before and after the crate, in the meet room, in the first meet (Meet/FirstMeetLesson), with the chef
	    (World/ChefIntro: whenever they first come up to him) and about the people who need a hand;
	  - his voice, his words under the card, and his GIFT in big letters, saying what it is good for;
	  - the way (World/TutorialGuide): a golden path on the floor to wherever it is, himself by the rack for the training, and a
	    gold arrow at a button or at the free crate or meet meals inside the inventory.

	NOTHING OF IT IS EVER LOST (user 2026-12-28: "make sure the tutorial does not ever just disappear"): an explanation or a gift
	still to be shown waits, one that was broken off is told again, whoever leaves and comes back hears their step from its
	beginning, a tip left alone comes up once more, and a press on his face tells it once more.

	Everything steps aside during lifts, meets, talks and scenes (MenuKeys' list) and while a full menu is open; what it had to
	say waits until then. It asks the server only to skip, to answer an offer, and tells it that the stats were read.
]]

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = Shared:WaitForChild("Config")
local BattlePassConfig = require(Config:WaitForChild("BattlePassConfig"))
local GymQuestConfig = require(Config:WaitForChild("GymQuestConfig"))
local KitchenConfig = require(Config:WaitForChild("KitchenConfig"))
local LocalRoomConfig = require(Config:WaitForChild("LocalRoomConfig"))
local MeetSoundConfig = require(Config:WaitForChild("MeetSoundConfig"))
local TrainingStationConfig = require(Config:WaitForChild("TrainingStationConfig"))
local TutorialConfig = require(Config:WaitForChild("TutorialConfig"))
local TrainingRemotes = require(Shared:WaitForChild("Training"):WaitForChild("TrainingRemotes"))

local CoachLesson = require(script.Parent:WaitForChild("CoachLesson"))
local HudBar = require(script.Parent:WaitForChild("HudBar"))
local MenuKeys = require(script.Parent:WaitForChild("MenuKeys"))
local RankMoment = require(script.Parent:WaitForChild("RankMoment"))
local RoadCard = require(script.Parent:WaitForChild("RoadCard"))
local PurchaseCard = require(script.Parent:WaitForChild("PurchaseCard"))
local SkipWarning = require(script.Parent:WaitForChild("SkipWarning"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local Gamepad = require(script.Parent:WaitForChild("Gamepad"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local WhatsNext = require(script.Parent:WaitForChild("WhatsNext"))
local WorldFolder = script.Parent.Parent:WaitForChild("World")
local FirstMeetLesson = require(script.Parent.Parent:WaitForChild("Meet"):WaitForChild("FirstMeetLesson"))
local MeetResultsCard = require(script.Parent.Parent:WaitForChild("Meet"):WaitForChild("MeetResultsCard"))
local GymJobs = require(script.Parent:WaitForChild("GymJobs"))
local ChefIntro = require(WorldFolder:WaitForChild("ChefIntro"))
local KitchenScene = require(WorldFolder:WaitForChild("KitchenScene"))
local TutorialGuide = require(WorldFolder:WaitForChild("TutorialGuide"))

local Tutorial = {}

local make = UIFancy.make
local C = UIStyle.Colours
local WHITE = UIFancy.White
local W = TutorialConfig.Words
local DONE = Color3.fromRGB(92, 214, 104)

local CARD = Vector2.new(600, 88)
local FACE = 92
local OWNER_TALK = 14.5 -- (studs: "press E" only where his button is there; it reaches 15)
local AT_RACK = 13 -- (studs from the lifter's spot: "step up", then "hold E", instead of "follow the path")
local GIFT_SECONDS = 4
local IDLE_LOOK = 0.2 -- (seconds between two looks while nothing of it is on the screen)
local CHEF_READY_STUDS = 140 -- (from here on the Gym Owner stands at W Chews' counter)
-- The Gym Owner stays in front of the gym until they are this far in (Z), then he is at the rack.

function Tutorial.start()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	-- (someone who knows the game never builds any of this; the admin's REPLAY can still bring it)
	while player:GetAttribute(TutorialConfig.StepAttribute) == nil and player:GetAttribute(TutorialConfig.TipsAttribute) == nil do
		task.wait(0.5)
	end

	local request = ReplicatedStorage:WaitForChild(TutorialConfig.RemoteName) :: RemoteEvent
	local trainingRemotes = TrainingRemotes.waitForClient(ReplicatedStorage)
	local touch = UIStyle.isTouchOnly()

	-- ------------------------------------------------------------------------------------------------------------ the card
	local gui = make("ScreenGui", { Name = "Tutorial", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 6 })
	local arrowGui = make("ScreenGui", { Name = "TutorialArrow", ResetOnSpawn = false, ScreenInsets = Enum.ScreenInsets.None,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 200 }) -- (over an open full menu, UIScreen)

	local card = make("Frame", { Name = "Card", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 8),
		Size = UDim2.fromOffset(CARD.X, CARD.Y), BackgroundColor3 = C.navy, BorderSizePixel = 0, Visible = false, Parent = gui })
	UIFancy.corner(card, UDim.new(0, 20))
	UIFancy.outline(card, 3)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(255, 255, 255), Color3.fromRGB(170, 176, 210)), Parent = card })
	local cardScale = make("UIScale", { Parent = card })

	-- his face, in a gold ring over the card's left end
	local arrow = TutorialGuide.arrow(arrowGui)
	local face = make("Frame", { Name = "Face", Position = UDim2.fromOffset(-12, -2), Size = UDim2.fromOffset(FACE, FACE), BackgroundColor3 = Color3.fromRGB(70, 110, 190),
		BorderSizePixel = 0, ZIndex = 3, Parent = card })
	UIFancy.corner(face, UDim.new(0.5, 0))
	UIFancy.outline(face, 4, C.yellow)
	local view = make("ViewportFrame", { Name = "View", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Ambient = Color3.fromRGB(170, 170, 170),
		LightColor = Color3.fromRGB(255, 250, 240), LightDirection = Vector3.new(-0.6, -1, 0.5), ZIndex = 4, Parent = face })
	UIFancy.corner(view, UDim.new(0.5, 0))
	-- (a big "!" till his figure has come: straight after joining it is still being dressed)
	local mark = UIFancy.words(face, "Mark", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 52, 3, C.yellow)
	mark.Text, mark.ZIndex = "!", 4

	local TEXT_X = FACE + 2
	local words = UIFancy.words(card, "Words", UDim2.fromOffset(TEXT_X, 8), UDim2.fromOffset(CARD.X - TEXT_X - 112, 34), 24, 2.5)
	words.TextXAlignment, words.TextWrapped, words.TextScaled = Enum.TextXAlignment.Left, false, true
	make("UITextSizeConstraint", { MaxTextSize = 26, MinTextSize = 12, Parent = words })
	-- what he gives for it
	local giftIcon = make("ImageLabel", { Name = "GiftIcon", BackgroundTransparency = 1, Position = UDim2.fromOffset(TEXT_X, 43), Size = UDim2.fromOffset(28, 28),
		ScaleType = Enum.ScaleType.Fit, Parent = card })
	local pays = UIFancy.words(card, "Pays", UDim2.fromOffset(TEXT_X + 34, 44), UDim2.fromOffset(280, 26), 20, 2, C.yellow)
	pays.TextXAlignment = Enum.TextXAlignment.Left
	-- (the first gain at a rack is ten seconds away: this bar fills meanwhile)
	local waitBar = make("Frame", { Name = "Wait", Position = UDim2.fromOffset(TEXT_X, 74), Size = UDim2.fromOffset(300, 7), BackgroundColor3 = C.empty,
		BorderSizePixel = 0, Visible = false, Parent = card })
	UIFancy.corner(waitBar, UDim.new(1, 0))
	local waitFill = make("Frame", { Name = "Fill", BackgroundColor3 = DONE, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), Parent = waitBar })
	UIFancy.corner(waitFill, UDim.new(1, 0))

	local skippedAt = -math.huge
	local skipButton = UIFancy.button(card, "Skip", W.Skip, UDim2.fromOffset(CARD.X - 102, 22), UDim2.fromOffset(88, 42), Color3.fromRGB(120, 130, 170),
		Color3.fromRGB(74, 82, 122), 20, function()
			SkipWarning.open("Day", player:GetAttribute(TutorialConfig.StepAttribute) :: string?, function()
				skippedAt = os.clock()
				request:FireServer(TutorialConfig.Requests.Skip)
			end)
		end)
	-- an offer: the way there, or not now (the X also ends the arrows of one they had said yes to)
	local showMe = UIFancy.button(card, "ShowMe", W.ShowMe, UDim2.fromOffset(CARD.X - 170, 44), UDim2.fromOffset(156, 38), Color3.fromRGB(126, 226, 92),
		Color3.fromRGB(54, 158, 52), 22, function()
			request:FireServer(TutorialConfig.Requests.ShowMe)
		end)
	local leave = UIFancy.button(card, "Later", "X", UDim2.fromOffset(CARD.X - 46, 5), UDim2.fromOffset(36, 34), Color3.fromRGB(255, 96, 84),
		Color3.fromRGB(188, 32, 36), 20, function()
			CoachLesson.close()
			request:FireServer(TutorialConfig.Requests.Later)
		end)

	-- his words, under the card
	local bubble = make("TextLabel", { Name = "Bubble", AnchorPoint = Vector2.new(0, 0), Position = UDim2.fromOffset(24, CARD.Y + 12), AutomaticSize = Enum.AutomaticSize.XY,
		BackgroundColor3 = WHITE, TextColor3 = UIFancy.Ink, FontFace = UIFancy.BodyFont, TextSize = 21, Text = "", Visible = false, Parent = card })
	make("UIPadding", { PaddingLeft = UDim.new(0, 14), PaddingRight = UDim.new(0, 14), PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7), Parent = bubble })
	UIFancy.corner(bubble, UDim.new(0, 14))
	UIFancy.outline(bubble, 2.5).ApplyStrokeMode = Enum.ApplyStrokeMode.Border

	-- his gift, big in the middle, on a dimmed screen (a rack's panel may stand behind it)
	local dim = make("Frame", { Name = "GiftDim", BackgroundColor3 = C.navyDeep, BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(-200, -200),
		Size = UDim2.new(1, 400, 1, 400), Visible = false, Parent = gui })
	local gift = make("Frame", { Name = "Gift", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(460, 270), Visible = false, Parent = gui })
	local giftScale = make("UIScale", { Parent = gift })
	local rays = UIFancy.rays(gift, UDim2.fromScale(0.5, 0.42), 330, 12, C.yellow)
	local giftPicture = make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(150, 150), ScaleType = Enum.ScaleType.Fit, ZIndex = 3, Parent = gift })
	local giftView = make("ViewportFrame", { Name = "Steak", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42),
		Size = UDim2.fromOffset(190, 170), Ambient = Color3.fromRGB(190, 190, 190), LightColor = WHITE, LightDirection = Vector3.new(-0.5, -1, -0.4), ZIndex = 3, Visible = false,
		Parent = gift })
	-- (the meet meals and the steaks come together, side by side)
	local giftView2 = giftView:Clone()
	giftView.Position, giftView2.Position, giftView2.Parent = UDim2.fromScale(0.28, 0.42), UDim2.fromScale(0.72, 0.42), gift
	local giftHead = UIFancy.words(gift, "Head", UDim2.fromScale(0, 0), UDim2.new(1, 0, 0, 32), 24, 2.5)
	local giftWords = UIFancy.words(gift, "Words", UDim2.new(0, 0, 1, -62), UDim2.new(1, 0, 0, 56), 44, 4, C.yellow)
	-- what it is good for (user 2026-12-26: "you just randomaly gave the user this free stuff you didnt explain")
	local giftWhy = UIFancy.words(gift, "Why", UDim2.new(0.5, -320, 1, 0), UDim2.fromOffset(640, 28), 22, 2.5)
	giftWhy.ZIndex = 4
	giftHead.ZIndex, giftWords.ZIndex, giftHead.Text = 4, 4, W.GiftHead
	giftWords.TextScaled = true

	-- A phone gets them bigger for its screen, so the words stay readable; never wider than the screen.
	local wholeScale = 1
	local function fit()
		local size = gui.AbsoluteSize
		if size.X < 1 then
			return
		end
		local scale = if size.Y < 520 then 0.64 else math.clamp(size.Y / 900, 0.8, 1.15)
		wholeScale = math.min(scale, (size.X - 40) / (CARD.X + 14))
		cardScale.Scale = wholeScale
	end
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
	gui.Parent = playerGui
	arrowGui.Parent = playerGui
	fit()

	local chime = make("Sound", { Name = "StepDone", SoundId = MeetSoundConfig.Cues.LightsGood.id, Volume = 0.45, Parent = gui })

	-- his face, once he is dressed
	CoachLesson.faceIn(view, function()
		mark.Visible = false
	end)

	-- ------------------------------------------------------------------------------------------------------ what is going on
	local menu: TrainingRemotes.MenuState? = nil
	local trainingSince: number? = nil
	trainingRemotes.menuState.OnClientEvent:Connect(function(state: TrainingRemotes.MenuState)
		menu = state
		if state.sessionState == "Training" then
			trainingSince = trainingSince or os.clock()
		else
			trainingSince = nil
		end
	end)

	local function iconOf(step: TutorialConfig.Step): string
		local given = step.gift
		return if given and given.crate then BattlePassConfig.Icons.GearCrate elseif given and given.coins then BattlePassConfig.Icons.Coins else ""
	end

	-- A gift given: big, for a moment.
	local showing = 0
	local function showGift(step: TutorialConfig.Step)
		showing += 1
		local mine = showing
		local given = step.gift
		local food = given ~= nil and given.meal ~= nil
		giftPicture.Image, giftPicture.Visible, giftView.Visible, giftView2.Visible = iconOf(step), not food, food, food
		if food and giftView:FindFirstChildWhichIsA("Model") == nil then
			CoachLesson.steakIn(giftView, nil, "MeetMeal")
			CoachLesson.steakIn(giftView2)
		end
		giftWords.Text = (if step.giftAt == "Done" then "+" else "") .. (step.giftText or "")
		giftWhy.Text = step.giftWhy or ""
		gift.Visible, giftScale.Scale, dim.Visible = true, 0.4, true
		TweenService:Create(dim, TweenInfo.new(0.25), { BackgroundTransparency = 0.25 }):Play()
		local whole = if gui.AbsoluteSize.Y < 520 then 0.8 else 1.1
		TweenService:Create(giftScale, TweenInfo.new(0.4, Enum.EasingStyle.Back), { Scale = whole }):Play()
		SoundService:PlayLocalSound(chime)
		task.delay(GIFT_SECONDS, function()
			if mine == showing then
				TweenService:Create(giftScale, TweenInfo.new(0.2), { Scale = 0.01 }):Play()
				TweenService:Create(dim, TweenInfo.new(0.2), { BackgroundTransparency = 1 }):Play()
				task.wait(0.2)
				if mine == showing then
					gift.Visible, dim.Visible = false, false
				end
			end
		end)
	end
	local speaking = 0
	local talking = false
	-- A long sentence in two even lines, about as wide as the card. (The label grows by itself, but never downwards for wrapped words.)
	local function twoLines(text: string): string
		if #text <= 62 then
			return text
		end
		local best = 0
		for at in string.gmatch(text, "() ") do
			local place = at :: any
			if math.abs(place - #text / 2) < math.abs(best - #text / 2) then
				best = place
			end
		end
		return if best > 0 then string.sub(text, 1, best - 1) .. "\n" .. string.sub(text, best + 1) else text
	end
	local function say(key: string): number
		-- (not over his head as well: the same words stood twice, and that bubble slid under this card)
		local line, seconds = TutorialGuide.say(key, true)
		speaking += 1
		local mine = speaking
		bubble.Text, talking = twoLines(line), true
		task.delay(seconds + 1.2, function()
			if mine == speaking then
				talking = false
			end
		end)
		return seconds
	end

	-- What is still to be told (it waits until the screen is theirs again).
	-- (each says how long it needs before the next)
	type Told = { kind: "Say" | "Gift" | "Lesson", tell: () -> number? }
	local pending: { Told } = {}
	local function later(kind: "Say" | "Gift" | "Lesson", tell: () -> number?)
		table.insert(pending, { kind = kind, tell = tell })
	end
	local function laterLesson(pages: { TutorialConfig.Page }, first: boolean?)
		local one: Told = { kind = "Lesson", tell = function(): number? return nil end }
		one.tell = function(): number?
			CoachLesson.play(pages, nil, nil, nil, function()
				table.insert(pending, 1, one)
			end)
			return 0.3
		end
		table.insert(pending, one)
	end
	-- (the gifts they have had are not promised again)
	local function had(step: TutorialConfig.Step): boolean
		local index = TutorialConfig.indexOf(step.id)
		if index then
			return TutorialConfig.isPaid(index, player:GetAttribute(TutorialConfig.AgainAttribute) :: number?)
		end
		return TutorialConfig.lists(player:GetAttribute(TutorialConfig.PaidAttribute), step.id)
	end
	local function toCome(id: string): boolean
		return TutorialConfig.lists(player:GetAttribute(TutorialConfig.TipsAttribute), id)
	end
	local function laterSay(lines: { string }?)
		for _, line in ipairs(lines or {}) do
			later("Say", function(): number?
				return say(line) + 0.4
			end)
		end
	end
	-- His words with an offer ("Missed a lift?" only to somebody who did: the training is offered after two clean meets as well).
	local function callsOf(offer: any): { string }?
		return if offer.callsMissed and player:GetAttribute(TutorialConfig.MissedAttribute) ~= true then nil else offer.calls
	end
	-- A step's explanation: his pages, then his words.
	local function laterStep(step: TutorialConfig.Step)
		if step.lesson then
			laterLesson(TutorialConfig.Lessons[step.lesson])
		end
		laterSay(step.says)
	end
	local function laterGift(step: TutorialConfig.Step)
		later("Gift", function(): number?
			showGift(step)
			return GIFT_SECONDS + 0.4
		end)
	end
	-- What a client alone knows (a lesson read), said until the server has taken it: said once and missed, it left them stuck.
	local function answer(what: string, tip: string)
		task.spawn(function()
			while toCome(tip) and player.Parent do
				request:FireServer(what)
				task.wait(1)
			end
		end)
	end
	local leftMeet = false -- (they walked out of their first meet)
	player:GetAttributeChangedSignal("LocalMeetHall"):Connect(function()
		if player:GetAttribute("LocalMeetHall") == nil and player:GetAttribute(TutorialConfig.StepAttribute) == "Meet" then
			leftMeet = true
		end
	end)
	local meetIdle = 0
	local pendingAt = 0
	local lastStep: string? = nil
	local told: { [string]: boolean } = {} -- (this step's lessons)
	local taught: { [string]: boolean } = {} -- (what is said where it happens, once each)
	local offerSeen = 0 -- (seconds the offer has been on the screen)

	local function draw(step: TutorialConfig.Step, headline: string)
		words.Text = headline
		local paid = had(step)
		pays.Text = if paid then "" else step.giftText or ""
		giftIcon.Image = if paid then "" else iconOf(step)
		giftIcon.Visible = giftIcon.Image ~= ""
		pays.Position = UDim2.fromOffset(TEXT_X + (if giftIcon.Visible then 34 else 0), 44)
	end

	-- The whole road to Nationals in one picture, once their first meet is behind them: what they work for from now on (user
	-- 2027-01-01: "there is a deadspace when players are finished the tutorial").
	local function lastWords()
		later("Say", function(): number?
			local seconds = say(TutorialConfig.LastSays)
			WhatsNext.openRoad((string.gsub(bubble.Text, "\n", " ")))
			return seconds + 0.4
		end)
	end

	-- A new step, or a tip they said SHOW ME to: his words, then what to do.
	local function changed()
		local id = (player:GetAttribute(TutorialConfig.StepAttribute) or player:GetAttribute(TutorialConfig.TipAttribute)) :: string?
		if id == lastStep then
			return
		end
		local joined = lastStep == nil and TutorialConfig.indexOf(id) ~= nil
		lastStep = id
		SkipWarning.close() -- (the step was finished under it: what it counts up is no longer right)
		if id == nil and os.clock() - skippedAt < 10 then
			CoachLesson.close()
			table.clear(pending)
		end
		-- (his short lines for the step before are over; what he explains and gives is still to come)
		for i = #pending, 1, -1 do
			if pending[i].kind == "Say" then
				table.remove(pending, i)
			end
		end
		local step = TutorialConfig.find(id)
		if step then
			table.clear(told)
			draw(step, step.words)
			if step.id == "Back" and joined then
				-- (they left in the middle and are back)
				later("Lesson", function(): number?
					FirstMeetLesson.tellEnd()
					return 0.3
				end)
			end
			laterStep(step)
		else
			arrow.hide()
			TutorialGuide.hidePath()
			TutorialGuide.hideCoach()
		end
	end
	-- What the server says was done or given: shown once the screen is theirs.
	request.OnClientEvent:Connect(function(news: any)
		if typeof(news) ~= "table" then
			return
		end
		local given = TutorialConfig.find(news.given)
		if given then
			laterGift(given)
			return
		end
		local step = TutorialConfig.find(news.done)
		if step == nil then
			return
		elseif step.id == "Meet" then
			later("Lesson", function(): number?
				FirstMeetLesson.tellEnd() -- (nothing, where the meet's own end has told it)
				return 0.3
			end)
		elseif step.id == "Back" then
			lastWords()
		end
		if news.gift and step.id ~= "Dream" then
			laterGift(step)
		end
		if step.after then
			local pages = table.clone(TutorialConfig.Lessons[step.after])
			-- (only to somebody who has seen the gold ??? card: a first crate that IS a legendary has no reel)
			if step.after == "Gear" and player:GetAttribute(TutorialConfig.SawMysteryAttribute) then
				table.move(TutorialConfig.Lessons.Mystery, 1, #TutorialConfig.Lessons.Mystery, #pages + 1, pages)
			end
			laterLesson(pages)
		end
	end)
	-- He brings something up.
	local lastOffer: string? = nil
	local function offered()
		local id = player:GetAttribute(TutorialConfig.OfferAttribute) :: string?
		if id ~= lastOffer then
			lastOffer, offerSeen = id, 0
			local tip = TutorialConfig.find(id)
			if tip and tip.offer then
				draw(tip, tip.offer)
				CoachLesson.prepare()
			end
		end
	end
	player:GetAttributeChangedSignal(TutorialConfig.OfferAttribute):Connect(offered)
	player:GetAttributeChangedSignal(TutorialConfig.TipAttribute):Connect(changed)
	player:GetAttributeChangedSignal(TutorialConfig.StepAttribute):Connect(changed)
	changed()
	offered()
	TutorialGuide.preload()
	CoachLesson.prepare()
	-- His face: what he said, once more.
	local again = make("TextButton", { Name = "Again", BackgroundTransparency = 1, Text = "", AutoButtonColor = false, Selectable = false,
		Size = UDim2.fromScale(1, 1), ZIndex = 6, Parent = face })
	local againTag = make("Frame", { Name = "AgainTag", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 8), Size = UDim2.fromOffset(96, 24),
		BackgroundColor3 = C.yellow, BorderSizePixel = 0, ZIndex = 7, Parent = face })
	UIFancy.corner(againTag, UDim.new(0.5, 0))
	UIFancy.outline(againTag, 2.5)
	local againWords = UIFancy.words(againTag, "Words", UDim2.fromOffset(4, 0), UDim2.new(1, -8, 1, 0), 16, 0, UIFancy.Ink)
	againWords.Text, againWords.ZIndex = W.Again_, 8
	again.Activated:Connect(function()
		if #pending > 0 or talking or CoachLesson.isOpen() then
			return
		end
		local step = TutorialConfig.find(lastStep)
		local offer = TutorialConfig.find(lastOffer)
		if step then
			laterStep(step)
		elseif offer then
			laterSay(callsOf(offer))
		end
	end)

	-- ---------------------------------------------------------------------------------------------------------- every frame
	local function partOf(screen: string, name: string): GuiObject?
		local found = playerGui:FindFirstChild(screen)
		local part = found and found:FindFirstChild(name, true)
		return if part and part:IsA("GuiObject") then part else nil
	end
	local function screenOn(name: string): boolean
		local screen = playerGui:FindFirstChild(name)
		return screen ~= nil and screen:IsA("ScreenGui") and screen.Enabled
	end
	local function seen(object: GuiObject?): boolean
		local at: Instance? = object
		while at and at:IsA("GuiObject") do
			if not at.Visible then
				return false
			end
			at = at.Parent
		end
		return object ~= nil and at ~= nil and (not at:IsA("ScreenGui") or at.Enabled)
	end
	-- Inside the inventory: the thing itself, then the button that opens or eats it.
	local function inInventory(category: string, food: string?): GuiObject?
		local grid = partOf("Gear", "ItemGrid")
		local primary = partOf("Gear", "Primary")
		if grid == nil or not seen(grid) then
			return nil
		end
		for _, tile in ipairs(grid:GetChildren()) do
			if tile:IsA("GuiObject") and tile:GetAttribute("Category") == category and (food == nil or tile:GetAttribute("Food") == food) then
				local edge = tile:FindFirstChildOfClass("UIStroke")
				return if edge and edge.Thickness > 3 and primary and seen(primary) then primary else tile
			end
		end
		if grid:GetAttribute("Page") ~= "ALL" then
			return partOf("Gear", "Cat_ALL") -- (another page is open: their thing isn't on it)
		end
		return nil
	end

	-- What the job step says now: find somebody, the job they took, or its pay waiting.
	local function jobWords(step: TutorialConfig.Step): string
		local view = GymJobs.view()
		local text = step.words
		for id, entry in pairs(if view then view.jobs else {}) do
			local job = if GymQuestConfig.Lines[id] == nil and (entry.state == "Ready" or entry.state == "Active") then GymQuestConfig.job(id, entry.job) else nil
			if job and entry.state == "Ready" then
				return if job.to then string.upper(job.task) else W.JobReady
			elseif job then
				text = string.upper(job.task) .. (if job.need > 1 then string.format("  %d%%", math.floor(entry.progress / job.need * 100)) else "")
			end
		end
		return text
	end

	-- (a gift and a "TITLE UNLOCKED" card never at once: each waits for the other)
	local telling = false
	RankMoment.addBlocker(function()
		return telling or card.Visible and lastStep == nil and offerSeen < 6 or gift.Visible or CoachLesson.isOpen() or SkipWarning.isOpen() or RoadCard.isOpen()
	end)

	local statsOpened, statsTaughtAt, statsWasOpen = 0, 0, false
	local idleFor = 0
	RunService.RenderStepped:Connect(function(dt)
		telling = false
		local step = TutorialConfig.find(lastStep)
		local offer = if step == nil then TutorialConfig.find(lastOffer) else nil
		if step == nil and offer == nil and #pending == 0 and not talking and not gift.Visible then
			if card.Visible then
				card.Visible = false
				arrow.hide()
			end
			-- (nothing of it is on the screen: only now and then a look whether something is opened for the first time)
			idleFor += dt
			if player:GetAttribute(TutorialConfig.TipsAttribute) == nil or idleFor < IDLE_LOOK then
				return
			end
		end
		dt = math.max(dt, idleFor)
		idleFor = 0
		local dreaming = lastStep == "Dream" or player:GetAttribute(TutorialConfig.DreamAttribute) ~= nil or player.PlayerGui:FindFirstChild("Dream") ~= nil
		-- A lift, a meet, a talk, a film or a full menu has the screen.
		local open = MenuKeys.menuOpen()
		-- (their first meet is done and they still stand in its hall: the card comes back and says how to leave)
		-- (told by the hall's MEETS list being back; Studio 2026-12-28: on a phone, which has no EXIT button (user 2026-11-18), a
		-- new player stood there with nothing on the screen)
		local hall = player:GetAttribute("LocalMeetHall")
		local hallList = if hall ~= nil then partOf("LocalMeetVenue", "Card") else nil
		-- (on the first day the list itself stays away, Meet/LocalMeetLobbyUI: it says when it would be there)
		local listScreen = hallList and hallList:FindFirstAncestorWhichIsA("ScreenGui")
		local hallFree = hallList ~= nil and hallList:GetAttribute("Due") == true and listScreen ~= nil and listScreen.Enabled
		-- (or they gave up in the middle of it and stand there still)
		meetIdle = if lastStep == "Meet" and hallFree and player:GetAttribute("LocalMeetPlatform") == nil then meetIdle + dt else 0
		local leaving = step ~= nil and (step.id == "Back" or meetIdle > 10) and hallFree and not RankMoment.waiting()
		local inARoom = player:GetAttribute(LocalRoomConfig.InRoomAttribute) ~= nil
		local away = dreaming or not gui.Enabled or player:GetAttribute("LoadingScreen") == true or MeetResultsCard.isOpen()
			or (hall ~= nil and not leaving)
			-- (a tip is for the gym: whoever is in the meet room is where they want to be)
			or (inARoom and (step == nil or TutorialConfig.indexOf(step.id) == nil))
			or screenOn("CrateOpening") or screenOn("CrateBurst") or RankMoment.showing() or ChefIntro.isPlaying()
		telling = #pending > 0 and not away and not open
		TutorialGuide.film(screenOn("CrateOpening"))
		-- (a phone's training panel starts right under the card: there his words are only heard)
		bubble.Visible = talking and not (touch and menu ~= nil and menu.open)
		if gift.Visible then
			rays.Rotation += 30 * dt
		end
		-- (he is explaining something, or SKIP asks if they are sure: the rest waits)
		if CoachLesson.isOpen() or SkipWarning.isOpen() then
			card.Visible = false
			arrow.hide()
			TutorialGuide.hidePath()
			return
		end
		if #pending > 0 and not away and not open and os.clock() > pendingAt then
			local one = table.remove(pending, 1) :: Told
			pendingAt = os.clock() + (one.tell() or 2.2)
		elseif #pending > 0 and not away and open and not PurchaseCard.isOpen() then
			-- (a menu opened before he has explained: the explanation comes first, over it. Behind it, the step was done unheard)
			for i, one in ipairs(pending) do
				if one.kind == "Lesson" then
					table.remove(pending, i)
					one.tell()
					return
				end
			end
		end
		-- A lesson of this step, told once.
		local function lesson(name: string, done: (() -> ())?, clear: boolean?)
			if not told[name] then
				told[name] = true
				CoachLesson.play(TutorialConfig.Lessons[name], done, clear, nil, function()
					told[name] = nil
				end)
			end
		end
		-- Said where it happens, the first time.
		local function teach(name: string, done: (() -> ())?)
			if not taught[name] then
				taught[name] = true
				CoachLesson.play(TutorialConfig.Lessons[name], done, nil, nil, function()
					taught[name] = nil
				end)
			end
		end
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local rack = player:GetAttribute(TutorialConfig.RackAttribute)
		local menuShown = menu ~= nil and menu.open
		local occupying = menu ~= nil and menu.occupying
		local training = trainingSince ~= nil

		-- the stats, the first time they are opened, and the weight the next time
		local statsPanel = partOf("Stats", "Panel")
		local statsOpen = statsPanel ~= nil and seen(statsPanel)
		if statsOpen and not statsWasOpen then
			statsOpened += 1
		end
		statsWasOpen = statsOpen
		if statsOpen and not dreaming and hall == nil then
			if toCome("Stats") then
				if not taught.Stats then
					statsTaughtAt = statsOpened
				end
				teach("Stats", function()
					answer(TutorialConfig.Requests.OpenedStats, "Stats")
				end)
			elseif toCome("Weight") and statsOpened ~= statsTaughtAt then
				teach("Weight", function()
					answer(TutorialConfig.Requests.ReadWeight, "Weight")
				end)
			end
		end
		-- a rack's panel, the first time it is opened
		if toCome("Train") and menuShown and not training and not away and not open then
			local start = partOf("TrainingMenu", "Start")
			if start and seen(start) then
				teach("Train")
			end
		end
		-- the chef, whenever they first come up to him (begun, it is told; broken off, it is tried again)
		if toCome("Chef") and not away and not open and root and root:IsA("BasePart") then
			local far = (root.Position - (KitchenConfig.HallOrigin * KitchenConfig.ChefSpot).Position).Magnitude
			if far < CHEF_READY_STUDS then
				ChefIntro.ready()
			end
			if far < TutorialConfig.ChefStuds and not taught.Chef and #pending == 0 and not KitchenScene.isPlaying() then
				taught.Chef = true
				-- (his last page is the food: what to do with it before a first meet, or after one; none for who has had it)
				local pages = table.clone(TutorialConfig.Lessons.Chef)
				if had(TutorialConfig.find("Chef") :: TutorialConfig.Step) then
					table.remove(pages)
				elseif player:GetAttribute(TutorialConfig.StepAttribute) == nil then
					pages[#pages] = TutorialConfig.Lessons.ChefLater[1]
				end
				if not ChefIntro.play(pages, function()
					answer(TutorialConfig.Requests.MetChef, "Chef")
				end, function()
					taught.Chef = nil
				end) then
					taught.Chef = nil
				end
				return
			end
		end

		-- where the card's words end, and its buttons
		skipButton.Visible = step ~= nil and step.id == "Meet"
		leave.Visible = step == nil or TutorialConfig.indexOf(step.id) == nil
		showMe.Visible = offer ~= nil
		words.Size = UDim2.fromOffset(CARD.X - TEXT_X - (if skipButton.Visible then 112 elseif leave.Visible then 56 else 20), 34)
		waitBar.Visible = step ~= nil and step.id == "Train" and trainingSince ~= nil
		if step == nil then
			arrow.hide()
			TutorialGuide.hidePath()
			local there = offer ~= nil and not away and not open and not gift.Visible and not menuShown and #pending == 0 and not PurchaseCard.noteShown()
			card.Position = UDim2.new(0.5, 0, 0, 8)
			if there and offer and not card.Visible then
				if offerSeen == 0 then
					laterSay(callsOf(offer))
				end
				cardScale.Scale = wholeScale * 0.7
				TweenService:Create(cardScale, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Scale = wholeScale }):Play()
				SoundService:PlayLocalSound(chime)
			end
			-- (his words come right after the card: it does not blink away for them)
			card.Visible = there or (card.Visible and offer ~= nil and not away and not open and not gift.Visible and not menuShown and not PurchaseCard.noteShown())
			if card.Visible then
				offerSeen += dt
				if offerSeen > TutorialConfig.OfferSeconds then
					offerSeen = -math.huge -- (said once)
					request:FireServer(TutorialConfig.Requests.Later)
				end
			end
			return
		end

		-- the way
		arrow.hide()
		-- (from inside W Chews every other place is through its door first: its hall is a place of its own)
		local chewsDoor = (KitchenConfig.HallOrigin * KitchenConfig.ExitSpot).Position
		local inChews = root ~= nil and root:IsA("BasePart") and (root.Position - chewsDoor).Magnitude < 600
		-- (they said SHOW ME: one look the way the arrows go, which may start behind them)
		local function look(place: Vector3)
			if not told.Look and TutorialConfig.indexOf(step.id) == nil and not away and not open and not gift.Visible and #pending == 0 then
				told.Look = true
				TutorialGuide.face(place)
			end
		end
		-- (a path to a place, for this frame; none asked for: it goes)
		local goal: Vector3? = nil
		local function feetOf(body: BasePart): Vector3
			local humanoid = (character :: Model):FindFirstChildOfClass("Humanoid")
			return body.Position - Vector3.new(0, body.Size.Y / 2 + (if humanoid then humanoid.HipHeight else 2), 0)
		end
		if step.id == "Train" and not dreaming and typeof(rack) == "CFrame" and root and root:IsA("BasePart") then
			TutorialGuide.showCoach(rack) -- (from the front of the gym he runs in ahead of them)
			if not occupying and not away and not open then
				local spot = rack * TutorialConfig.LiftSpot
				local flat = Vector3.new(root.Position.X - spot.X, 0, root.Position.Z - spot.Z)
				local near = flat.Magnitude < AT_RACK and math.abs(root.Position.Y - spot.Y) < 8
				-- (only where the key works: the prompt hangs 3 studs over the rack's middle, TrainingStationService)
				local reach = (root.Position - rack * Vector3.new(0, 3, 0)).Magnitude < TrainingStationConfig.PromptMaxDistanceStuds - 0.1
				-- (the arrows stay until the key works: they went a few steps too early, and a new player stopped with neither
				-- arrows nor a button to press, play test 2026-12-29)
				if reach then
					TutorialGuide.hidePath()
				else
					TutorialGuide.showPath(feetOf(root), if inChews then chewsDoor else spot)
					look(if inChews then chewsDoor else spot)
				end
				words.Text = if not near then step.words elseif not reach then W.StepUp elseif touch then W.HoldTouch else Gamepad.say(W.HoldKey)
			else
				TutorialGuide.hidePath()
				local start = if menuShown and gui.Enabled and not open then partOf("TrainingMenu", "Start") else nil
				if start and seen(start) and not training and not away then
					arrow.under(start)
				end
				words.Text = if training then W.Training else W.Start
			end
			waitFill.Size = UDim2.fromScale(if trainingSince then math.clamp((os.clock() - trainingSince) / TrainingStationConfig.TickSeconds, 0, 1) else 0, 1)
		else
			local target: GuiObject? = nil
			local walking = step.id == "Chef" or step.id == "Quest" or step.id == "Office"
			if step.id == "Crate" or step.id == "Meal" then
				target = if step.id == "Crate" then inInventory("CRATES") else inInventory("FOOD", "Meal")
			elseif step.id == "Meet" then
				-- (the picker's first card, then START in the zone's own panel)
				local first = partOf("MeetPicker", "LocalRegional")
				local enter = first and first:FindFirstChild("Action", true)
				local start = partOf("LocalRoomZone", "Start")
				if enter and enter:IsA("GuiObject") and seen(enter) then
					target = enter
				elseif start and seen(start) and not away and not open then
					target = start
				end
			end
			-- (done in the inventory: how to close it)
			if target == nil and step.id ~= "Crate" and step.id ~= "Meal" and not screenOn("CrateOpening") then
				local bag = partOf("Gear", "Panel")
				for _, back in ipairs(if bag and seen(bag) then bag:GetChildren() else {}) do
					-- (the panel's backdrop is called "Back" too: the button is the one meant)
					if back.Name == "Back" and back:IsA("TextButton") then
						target = back
					end
				end
			end
			local inRoom = step.id == "Meet" and player:GetAttribute(LocalRoomConfig.InRoomAttribute) ~= nil
			if inRoom and not away and not open then
				lesson("MeetRoom", nil, true)
			end
			local inZone = inRoom and player:GetAttribute(LocalRoomConfig.ZoneAttribute) ~= nil
			-- Out by this EXIT sign: the arrows lead to it, and once they are turned to see them.
			local function leaveBy(door: Vector3, turn: string)
				goal = door
				words.Text = W.LeaveHallWalk
				if not told[turn] then
					told[turn] = true
					-- (a moment after arriving: the room turns the view its own way as they come in, over this one)
					task.delay(1, TutorialGuide.face, door)
				end
			end
			words.Text = if inZone then W.ZoneStart elseif inRoom then W.Zone elseif step.id == "Meet" and leftMeet then W.MeetAgain else step.words
			if target then
				if target:GetAttribute("Category") ~= nil then
					arrow.under(target)
				else
					arrow.over(target)
				end
			elseif player:GetAttribute("LocalMeetHall") ~= nil then
				-- (their first meet is over and they still stand in its hall: the way out, once its scenes and cards are done)
				if leaving and not open and not dreaming then
					local exit = partOf("LocalMeetVenue", "Exit")
					local venue = Workspace:FindFirstChild("LocalMeetVenue")
					local room = venue and venue:FindFirstChild("Hall_" .. tostring(hall))
					local door = room and room:FindFirstChild("ExitPoint")
					if exit and seen(exit) then
						arrow.under(exit)
						words.Text = if step.id == "Back" then W.BackKey else W.LeaveHall
					elseif door and door:IsA("BasePart") then
						leaveBy(door.Position, "FaceHallExit")
						if step.id == "Back" then
							words.Text = if touch then W.BackTouch else W.BackKey
						end
					end
				end
			elseif menuShown and not away and not open then
				-- (still at a rack, its panel over the button bar: STOP TRAINING frees them and closes it in one press)
				local stop = partOf("TrainingMenu", "Stop")
				local exit = partOf("TrainingMenu", "Exit")
				if stop and seen(stop) then
					arrow.under(stop)
					words.Text = W.StopFirst
				elseif exit and seen(exit) then
					arrow.under(exit)
				end
			elseif occupying and walking and not away and not open then
				-- (its panel closed, but they are held at the rack: they cannot walk off)
				words.Text = if touch then W.StopTouch else Gamepad.say(W.StopKey)
			elseif inRoom then
				if not inZone and not away and not open then
					goal = LocalRoomConfig.Origin + TutorialConfig.ZoneSpot
				end
			elseif not away and not open and step.id ~= "Meet" and player:GetAttribute(LocalRoomConfig.InRoomAttribute) ~= nil then
				-- (still in the meet room, a place of its own with no way over the floor to the gym: its EXIT first)
				local room = Workspace:FindFirstChild("LocalMeetRoom")
				local door = room and room:FindFirstChild("ExitPoint")
				if door and door:IsA("BasePart") then
					leaveBy(door.Position, "FaceRoomExit")
				end
			elseif not away and not open then
				local id = if step.id == "Back" then nil elseif step.id == "Meet" then "Meets" elseif walking then nil else "Inventory"
				local button = if id then HudBar.button(id) else nil
				if button and seen(button) then
					arrow.over(button)
				elseif step.id == "Chef" then
					-- (his hall lies behind W Chews' door: the door first)
					local inside = (KitchenConfig.HallOrigin * KitchenConfig.ChefSpot).Position
					local far = if root and root:IsA("BasePart") then (root.Position - inside).Magnitude else math.huge
					goal = if far < 400 then (KitchenConfig.HallOrigin * KitchenConfig.ChefSpot * CFrame.new(TutorialConfig.ChefFront)).Position
						else TutorialConfig.ChewsDoor
				elseif step.id == "Quest" and root and root:IsA("BasePart") then
					-- (out of W Chews first; then the front desk: Riley has a job for everybody)
					goal = if inChews then chewsDoor else (player:GetAttribute(TutorialConfig.JobAttribute) :: Vector3?)
					words.Text = jobWords(step)
				elseif step.id == "Office" and root and root:IsA("BasePart") then
					-- (the man himself, once he is near enough to be drawn; till then his door)
					TutorialGuide.hideCoach()
					local coaches = Workspace:FindFirstChild("QuestCoaches")
					local owner = coaches and coaches:FindFirstChild("GymOwner")
					local ownerRoot = owner and owner:FindFirstChild("HumanoidRootPart")
					local apart = if ownerRoot and ownerRoot:IsA("BasePart") then (ownerRoot.Position - root.Position).Magnitude else math.huge
					-- (on his own floor: the spa is right above his office, and up there it said PRESS E already, Studio 2026-12-28)
					local near = apart < 34 and math.abs((ownerRoot :: BasePart).Position.Y - root.Position.Y) < 8
					goal = if inChews then chewsDoor elseif near then (ownerRoot :: BasePart).CFrame:PointToWorldSpace(TutorialConfig.OwnerFront) else TutorialConfig.OfficeDoorAt
					words.Text = if near and apart < OWNER_TALK then (if touch then W.TalkTouch else Gamepad.say(W.TalkKey)) else step.words
				end
			end
		end

		if goal and root and root:IsA("BasePart") then
			TutorialGuide.showPath(feetOf(root), goal)
			look(goal)
		elseif step.id ~= "Train" or dreaming then
			TutorialGuide.hidePath()
		end

		-- (not over the gift's words)
		if gift.Visible then
			arrow.hide()
		end

		-- the card
		local status = partOf("TrainingMenu", "TrainingStatusBar")
		card.Position = UDim2.new(0.5, 0, 0, if status and seen(status) then 96 else 8)
		local panel = if menuShown then partOf("TrainingMenu", "Panel") else nil
		local free = panel == nil or panel.AbsolutePosition.Y > card.AbsolutePosition.Y + card.AbsoluteSize.Y + 4
		card.Visible = not away and not open and free and not gift.Visible and not PurchaseCard.noteShown()
	end)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(fit)
	require(script.Parent:WaitForChild("FirstDayButtons")).start()
end

return Tutorial
