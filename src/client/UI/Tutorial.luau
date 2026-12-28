--!strict
--[[
	Tutorial
	Client / UI

	A brand-new player's first day, after their dream (World/DreamScene), on their own screen (TutorialConfig.Steps, GAME_DESIGN
	§52; the server's World/TutorialService owns the steps and the gifts). They simply play; one thing at a time pops up:

	  - the CARD at the top: the Gym Owner's face, what to do now in a few words, what he gives for it, which step it is, SKIP (which asks
	    first and shows what they would miss, UI/SkipWarning);
	  - what it is ALL FOR: his short lessons (UI/CoachLesson, TutorialConfig.Lessons) at the rack's panel, over the stats, before
	    and after the crate, in the meet room, in the first meet (Meet/FirstMeetLesson), with the chef (World/ChefIntro) and about
	    the people who need a hand; the player turns the pages;
	  - his voice as a step begins, his words under the card, and his GIFT in big letters, saying what it is good for;
	  - the way (World/TutorialGuide): a golden path on the floor to wherever it is, himself by the rack for the training, and a
	    gold arrow at a button or at the free crate or meet meals inside the inventory. Someone still at a rack when the next thing
	    is elsewhere is shown STOP TRAINING first.

	Everything steps aside during lifts, meets, talks and scenes (MenuKeys' list) and while a full menu is open; what it had to
	say waits until then. It asks the server for nothing but a skip, and tells it that the stats were opened.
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
local SkipWarning = require(script.Parent:WaitForChild("SkipWarning"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local Gamepad = require(script.Parent:WaitForChild("Gamepad"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local WorldFolder = script.Parent.Parent:WaitForChild("World")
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
local AT_RACK = 13 -- (studs from the lifter's spot: "step up", then "hold E", instead of "follow the path"; no more path)
local GIFT_SECONDS = 4
local CHEF_READY_STUDS = 140 -- (from here on the Gym Owner stands at W Chews' counter)
-- The Gym Owner stays in front of the gym until they are this far in (Z), then he is at the rack.
local INSIDE_Z = -30

function Tutorial.start()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	-- (someone who knows the game never builds any of this; the admin's REPLAY can still bring it)
	while player:GetAttribute(TutorialConfig.StepAttribute) == nil do
		player:GetAttributeChangedSignal(TutorialConfig.StepAttribute):Wait()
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
	-- the steps: a green bar for each one done, the one now in yellow (the dream is behind them)
	local dots: { Frame } = {}
	for index = 2, #TutorialConfig.Steps do
		local dot = make("Frame", { Name = "Step" .. index, Position = UDim2.fromOffset(TEXT_X + (index - 2) * 40, 74), Size = UDim2.fromOffset(34, 7),
			BackgroundColor3 = C.empty, BorderSizePixel = 0, Parent = card })
		UIFancy.corner(dot, UDim.new(1, 0))
		dots[index] = dot
	end
	-- the first gain is ten seconds away: the step's own bar fills meanwhile
	local waitFill = make("Frame", { Name = "Fill", BackgroundColor3 = DONE, BorderSizePixel = 0, Size = UDim2.fromScale(0, 1), Parent = dots[2] })
	UIFancy.corner(waitFill, UDim.new(1, 0))

	local skippedAt = -math.huge
	local skipButton = UIFancy.button(card, "Skip", W.Skip, UDim2.fromOffset(CARD.X - 102, 22), UDim2.fromOffset(88, 42), Color3.fromRGB(120, 130, 170),
		Color3.fromRGB(74, 82, 122), 20, function()
			SkipWarning.open("Day", player:GetAttribute(TutorialConfig.StepAttribute) :: string?, function()
				skippedAt = os.clock()
				request:FireServer(TutorialConfig.Requests.Skip)
			end)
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
	local function fit()
		local size = gui.AbsoluteSize
		if size.X < 1 then
			return
		end
		local scale = if size.Y < 520 then 0.64 else math.clamp(size.Y / 900, 0.8, 1.15)
		cardScale.Scale = math.min(scale, (size.X - 40) / (CARD.X + 14))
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
	local function say(key: string): number
		local line, seconds = TutorialGuide.say(key)
		speaking += 1
		local mine = speaking
		bubble.Text, talking = line, true
		task.delay(seconds + 1.2, function()
			if mine == speaking then
				talking = false
			end
		end)
		return seconds
	end

	-- What is still to be told (it waits until the screen is theirs again).
	-- (each says how long it needs before the next)
	local pending: { () -> number? } = {}
	local pendingAt = 0
	local lastStep: string? = nil
	local ending = false -- (the last words, after the last step)
	local told: { [string]: boolean } = {} -- (this step's lessons)

	local function draw(index: number)
		local step = TutorialConfig.Steps[index]
		for i, dot in pairs(dots) do
			dot.BackgroundColor3 = if i < index then DONE elseif i == index then C.yellow else C.empty
		end
		waitFill.Visible = index == 2
		words.Text = step.words
		pays.Text = step.giftText or ""
		giftIcon.Image = iconOf(step)
		giftIcon.Visible = giftIcon.Image ~= ""
		pays.Position = UDim2.fromOffset(TEXT_X + (if giftIcon.Visible then 34 else 0), 44)
	end

	-- A new step: its gift, his words, then what to do. A skip simply ends it.
	local function changed()
		local id = player:GetAttribute(TutorialConfig.StepAttribute) :: string?
		if id == lastStep then
			return
		end
		local before, index = TutorialConfig.indexOf(lastStep), TutorialConfig.indexOf(id)
		lastStep = id
		SkipWarning.close() -- (the step was finished under it: what it counts up is no longer right)
		local skipped = index == nil and os.clock() - skippedAt < 10
		table.clear(pending)
		local earned = if before and (index == before + 1 or (index == nil and before == #TutorialConfig.Steps)) then TutorialConfig.Steps[before] else nil
		if index then
			table.clear(told)
			ending = false
			draw(index)
		end
		if earned and not skipped then
			if earned.gift and earned.giftAt == "Done" and earned.id ~= "Dream" then
				table.insert(pending, function(): number?
					showGift(earned)
					return GIFT_SECONDS + 0.4
				end)
			end
			local step = if index then TutorialConfig.Steps[index] else nil
			local lesson = step and step.lesson
			if lesson then
				table.insert(pending, function(): number?
					local pages = table.clone(TutorialConfig.Lessons[lesson])
					-- (only to somebody who has seen the gold ??? card: a first crate that IS a legendary has no reel)
					if lesson == "Gear" and player:GetAttribute(TutorialConfig.SawMysteryAttribute) then
						table.move(TutorialConfig.Lessons.Mystery, 1, #TutorialConfig.Lessons.Mystery, #pages + 1, pages)
					end
					CoachLesson.play(pages)
					return 0.3
				end)
			end
			for _, line in ipairs(if step then step.says or {} else { TutorialConfig.LastSays }) do
				table.insert(pending, function(): number?
					return say(line) + 0.4
				end)
			end
			if step and step.gift and step.giftAt == "Start" then
				table.insert(pending, function(): number?
					showGift(step)
					return GIFT_SECONDS + 0.4
				end)
			end
		end
		if skipped then
			CoachLesson.close()
		end
		if index == nil then
			arrow.hide()
			TutorialGuide.hidePath()
			ending = #pending > 0
			if not ending then
				card.Visible = false
				TutorialGuide.clear()
				CoachLesson.clear()
			end
		end
	end
	player:GetAttributeChangedSignal(TutorialConfig.StepAttribute):Connect(changed)
	changed()
	TutorialGuide.preload()
	CoachLesson.prepare()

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

	-- (a gift and a "TITLE UNLOCKED" card never at once: each waits for the other)
	local telling = false
	RankMoment.addBlocker(function()
		return telling or gift.Visible or CoachLesson.isOpen() or SkipWarning.isOpen()
	end)

	RunService.RenderStepped:Connect(function(dt)
		telling = false
		local index = TutorialConfig.indexOf(lastStep)
		if index == nil and not ending then
			return
		end
		local dreaming = lastStep == "Dream" or player:GetAttribute(TutorialConfig.DreamAttribute) ~= nil or player.PlayerGui:FindFirstChild("Dream") ~= nil
		-- A lift, a meet, a talk, a film or a full menu has the screen.
		local open = MenuKeys.menuOpen()
		-- (their first meet is done and they still stand in its hall: the card comes back and says how to leave)
		-- (told by the hall's MEETS list being back; Studio 2026-12-28: on a phone, which has no EXIT button (user 2026-11-18), a
		-- new player stood there with nothing on the screen)
		local hall = player:GetAttribute("LocalMeetHall")
		local hallList = if hall ~= nil then partOf("LocalMeetVenue", "Card") else nil
		local leaving = index ~= nil and index > (TutorialConfig.indexOf("Meet") or 0) and hallList ~= nil and seen(hallList)
			and not RankMoment.waiting()
		local away = dreaming or not gui.Enabled or player:GetAttribute("LoadingScreen") == true
			or (player:GetAttribute("LocalMeetHall") ~= nil and not leaving)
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
			local tell = table.remove(pending, 1) :: () -> number?
			pendingAt = os.clock() + (tell() or 2.2)
		end
		-- A lesson of this step, told once.
		local function lesson(name: string, done: (() -> ())?, clear: boolean?)
			if not told[name] then
				told[name] = true
				CoachLesson.play(TutorialConfig.Lessons[name], done, clear)
			end
		end
		if index == nil then
			-- the last words, then nothing of it is left
			card.Visible = not away and not open
			words.Text, pays.Text, giftIcon.Visible, skipButton.Visible = "YOUR FIRST DAY IS DONE!", "", false, false
			for _, dot in pairs(dots) do
				dot.BackgroundColor3 = DONE
			end
			if #pending == 0 and not talking and not gift.Visible then
				ending = false
				card.Visible = false
				TutorialGuide.clear()
				CoachLesson.clear()
			end
			return
		end
		local step = TutorialConfig.Steps[index]
		skipButton.Visible = true -- (gone on the last card; an admin may play it again)
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local rack = player:GetAttribute(TutorialConfig.RackAttribute)
		local menuShown = menu ~= nil and menu.open
		local occupying = menu ~= nil and menu.occupying
		local training = trainingSince ~= nil

		-- the way
		arrow.hide()
		-- (a path to a place, for this frame; none asked for: it goes)
		local goal: Vector3? = nil
		local function feetOf(body: BasePart): Vector3
			local humanoid = (character :: Model):FindFirstChildOfClass("Humanoid")
			return body.Position - Vector3.new(0, body.Size.Y / 2 + (if humanoid then humanoid.HipHeight else 2), 0)
		end
		if step.id == "Train" and not dreaming and typeof(rack) == "CFrame" and root and root:IsA("BasePart") then
			if root.Position.Z > INSIDE_Z or TutorialGuide.coach() == nil then
				TutorialGuide.showCoach(rack)
			end
			if not occupying and not away and not open then
				local spot = rack * TutorialConfig.LiftSpot
				local flat = Vector3.new(root.Position.X - spot.X, 0, root.Position.Z - spot.Z)
				local near = flat.Magnitude < AT_RACK and math.abs(root.Position.Y - spot.Y) < 8
				if near then
					TutorialGuide.hidePath()
				else
					TutorialGuide.showPath(feetOf(root), spot)
				end
				-- (only where the key works: the prompt hangs 3 studs over the rack's middle, TrainingStationService)
				local reach = (root.Position - rack * Vector3.new(0, 3, 0)).Magnitude < TrainingStationConfig.PromptMaxDistanceStuds - 0.1
				words.Text = if not near then step.words elseif not reach then W.StepUp elseif touch then W.HoldTouch else Gamepad.say(W.HoldKey)
			else
				TutorialGuide.hidePath()
				local start = if menuShown and gui.Enabled and not open then partOf("TrainingMenu", "Start") else nil
				if start and seen(start) and not training and not away then
					lesson("Train")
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
			words.Text = if inZone then W.ZoneStart elseif inRoom then W.Zone else step.words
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
						words.Text = W.LeaveHall
					elseif door and door:IsA("BasePart") then
						leaveBy(door.Position, "FaceHallExit")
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
				local id = if step.id == "Stats" then "Stats" elseif step.id == "Meet" then "Meets" elseif walking then nil else "Inventory"
				local button = if id then HudBar.button(id) else nil
				if button and seen(button) then
					arrow.over(button)
				elseif step.id == "Chef" then
					-- (his hall lies behind W Chews' door: the door first)
					local inside = (KitchenConfig.HallOrigin * KitchenConfig.ChefSpot).Position
					local far = if root and root:IsA("BasePart") then (root.Position - inside).Magnitude else math.huge
					goal = if far < 400 then (KitchenConfig.HallOrigin * KitchenConfig.ChefSpot * CFrame.new(TutorialConfig.ChefFront)).Position
						else TutorialConfig.ChewsDoor
					if far < CHEF_READY_STUDS then
						ChefIntro.ready()
					end
					if far < TutorialConfig.ChefStuds and not told.Chef and #pending == 0 and not KitchenScene.isPlaying() then
						told.Chef = true
						ChefIntro.play(function()
							request:FireServer(TutorialConfig.Requests.MetChef)
						end)
					end
				elseif step.id == "Quest" and root and root:IsA("BasePart") then
					-- (out of W Chews first; then the front desk: Riley has a job for everybody)
					local out = (KitchenConfig.HallOrigin * KitchenConfig.ExitSpot).Position
					goal = if (root.Position - out).Magnitude < 600 then out else TutorialConfig.FrontDeskAt
				elseif step.id == "Office" and root and root:IsA("BasePart") then
					-- (the man himself, once he is near enough to be drawn; till then his door)
					TutorialGuide.hideCoach()
					local coaches = Workspace:FindFirstChild("QuestCoaches")
					local owner = coaches and coaches:FindFirstChild("GymOwner")
					local ownerRoot = owner and owner:FindFirstChild("HumanoidRootPart")
					local apart = if ownerRoot and ownerRoot:IsA("BasePart") then (ownerRoot.Position - root.Position).Magnitude else math.huge
					local near = apart < 34
					goal = if near then (ownerRoot :: BasePart).CFrame:PointToWorldSpace(TutorialConfig.OwnerFront) else TutorialConfig.OfficeDoorAt
					words.Text = if apart < 20 then (if touch then W.TalkTouch else Gamepad.say(W.TalkKey)) else step.words
				end
			end
		end

		if goal and root and root:IsA("BasePart") then
			TutorialGuide.showPath(feetOf(root), goal)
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
		card.Visible = not away and not open and free

		-- the stats are only looked at
		if step.id == "Stats" and not dreaming then
			local panel = partOf("Stats", "Panel")
			if panel and seen(panel) then
				lesson("Stats", function()
					request:FireServer(TutorialConfig.Requests.OpenedStats)
					-- (left open, it hid the next card: a new player had to guess BACK)
					panel.Visible = false
				end)
			end
		end
	end)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(fit)
end

return Tutorial
