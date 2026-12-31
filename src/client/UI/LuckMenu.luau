--!strict
--[[
	LuckMenu
	Client / UI

	Talking to the mafia boss cow in W Chews' back room (GAME_DESIGN §40.7, user 2026-11-21; LuckConfig). His "Talk"
	prompt (KitchenBackRoom) opens the NPC dialogue the coaches and the chef use (CoachDialogue.converse), then:

		SPIN THE WHEEL   the WHEEL OF LUCK card, drawn like the other menus (UIStyle.panel, slanted chips, no glow or rays;
		                 a glossy button): every band of results with its colour and its real chance, your luck now,
		                 and SPIN. A spin turns the real wheel in the room to the wedge the SERVER rolled, the camera on
		                 it, the pegs ticking past the pointer; then the band's results roll past in the pop and stop
		                 on the one the server drew.
		PLAY THE SHUFFLE "follow the steak": the cow shows a steak under one of three cloches on his table, swaps them
		                 faster and faster for 11 seconds, and you pick one before a 10 second countdown runs out. Win
		                 and you get a spin. Costs one of the day's tries, never anything else.

	Display only. The server rolls the wedge, decides where the steak starts and every swap, knows where it ended and
	gives the spin (LuckService); this screen only shows what it was told and sends the cloche that was picked.

	Everything that moves is on this screen only: the wheel's turn, the cloches, a copy of the cow at his table (the
	standing cow is hidden meanwhile: he can't be in two places).

	PERFORMANCE: one screen, built once; a per-frame step only while the wheel turns or the cloches move.
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local KitchenConfig = require(Shared:WaitForChild("Config"):WaitForChild("KitchenConfig"))
local GearStatsConfig = require(Shared:WaitForChild("Config"):WaitForChild("GearStatsConfig"))
local LuckConfig = require(Shared:WaitForChild("Config"):WaitForChild("LuckConfig"))
local WChewsLayout = require(Shared:WaitForChild("Config"):WaitForChild("WChewsLayout"))
local LuckRemotes = require(Shared:WaitForChild("Progression"):WaitForChild("LuckRemotes"))

local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local UIShapes = require(script.Parent:WaitForChild("UIShapes"))
local UIPhone = require(script.Parent:WaitForChild("UIPhone"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local BoostBar = require(script.Parent:WaitForChild("BoostBar"))
local CoachDialogue = require(script.Parent:WaitForChild("CoachDialogue"))
local PromptController = require(script.Parent:WaitForChild("PromptController"))
local BigMoment = require(script.Parent:WaitForChild("BigMoment"))
local ExtraBuy = require(script.Parent:WaitForChild("ExtraBuy"))
local PurchaseCard = require(script.Parent:WaitForChild("PurchaseCard"))
local MenuKeys = require(script.Parent:WaitForChild("MenuKeys"))
local SoftFollow = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("SoftFollow"))

-- How closely the camera follows its shots (SoftFollow: it eases in and out, never a jerk).
local CAMERA_FOLLOW = 5

local make, corner, outline, words = UIFancy.make, UIFancy.corner, UIFancy.outline, UIFancy.words
local WHITE = UIFancy.White
local C = UIStyle.Colours

local LuckMenu = {}

local CARD = Vector2.new(720, 560)
local GOLD_TOP, GOLD_BOTTOM = Color3.fromRGB(255, 226, 92), Color3.fromRGB(232, 160, 24)
local GREEN = Color3.fromRGB(110, 236, 96)
local RED = Color3.fromRGB(255, 110, 100)
local INSET = Color3.fromRGB(8, 26, 20)

local SPIN_SECONDS = 6
local SPIN_TURNS = 5
local CLOCHE_LIFT = 2.4

local started = false
local busy = false

local function hallOrigin(): CFrame
	return KitchenConfig.HallOrigin
end

local function planPoint(x: number, y: number, z: number): Vector3
	return (hallOrigin() * KitchenConfig.planSpot(x, y, z)).Position
end

local function playSound(id: string?, volume: number, speed: number?)
	if id == nil or id == "" then
		return
	end
	local made = Instance.new("Sound")
	made.SoundId = id
	made.Volume = volume
	made.PlaybackSpeed = speed or 1
	made.Parent = Workspace
	made:Play()
	made.Ended:Once(function()
		made:Destroy()
	end)
	task.delay(12, function()
		if made.Parent then
			made:Destroy()
		end
	end)
end

-- Runs `step(share)` every frame for `seconds` (share 0 -> 1, eased).
local function animate(seconds: number, step: (number) -> (), style: Enum.EasingStyle?, direction: Enum.EasingDirection?)
	local begun = os.clock()
	while true do
		local share = math.clamp((os.clock() - begun) / seconds, 0, 1)
		step(TweenService:GetValue(share, style or Enum.EasingStyle.Sine, direction or Enum.EasingDirection.InOut))
		if share >= 1 then
			return
		end
		RunService.RenderStepped:Wait()
	end
end

-- Holds the player still (walking and jumping to zero on this client's own character) and puts it back.
local held: { walk: number, jump: number, height: number }? = nil
local function controls(enabled: boolean)
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil then
		return
	end
	if not enabled then
		held = held or { walk = humanoid.WalkSpeed, jump = humanoid.JumpPower, height = humanoid.JumpHeight }
		humanoid.WalkSpeed = 0
		humanoid.JumpPower = 0
		humanoid.JumpHeight = 0
	elseif held then
		humanoid.WalkSpeed = held.walk
		humanoid.JumpPower = held.jump
		humanoid.JumpHeight = held.height
		held = nil
	end
end

local function hideParts(model: Instance?, hidden: boolean)
	if model == nil then
		return
	end
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") or part:IsA("Decal") then
			(part :: any).LocalTransparencyModifier = if hidden then 1 else 0
		elseif part:IsA("BillboardGui") then
			part.Enabled = not hidden -- (a hidden figure's name tag goes with it)
		end
	end
end

-- The camera held on a shot (gliding to it), until released.
local shotFrom, shotAt = Vector3.zero, Vector3.zero
local camFrom, camAt = Vector3.zero, Vector3.zero
local shooting = false
local function shoot(from: Vector3, at: Vector3)
	shotFrom, shotAt = from, at
	if shooting then
		return
	end
	shooting = true
	MenuKeys.setScene("Luck", true, "Luck")
	local camera = Workspace.CurrentCamera
	local from = SoftFollow.new(camera.CFrame.Position)
	local at = SoftFollow.new(camera.CFrame.Position + camera.CFrame.LookVector * 12)
	RunService:BindToRenderStep("LuckMenuCamera", Enum.RenderPriority.Camera.Value + 2, function()
		camFrom, camAt = from:step(shotFrom, CAMERA_FOLLOW), at:step(shotAt, CAMERA_FOLLOW)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.lookAt(camFrom, camAt)
		camera.Focus = CFrame.new(camAt)
	end)
end
local function releaseCamera()
	if shooting then
		shooting = false
		MenuKeys.setScene("Luck", false)
		RunService:UnbindFromRenderStep("LuckMenuCamera")
		Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	end
end

local function backRoom(): Instance?
	local hall = Workspace:FindFirstChild("KitchenHall")
	return hall and hall:FindFirstChild("BackRoom")
end

-- "23:10:05" / "5:02".
local function clockText(seconds: number): string
	return KitchenConfig.clockText(seconds)
end

function LuckMenu.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local remotes = LuckRemotes.waitForClient(ReplicatedStorage)

	local gui = Instance.new("ScreenGui")
	gui.Name = "Luck"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 32
	UIStyle.fitToScreen(gui)

	------------------------------------------------------------------ the wheel card
	-- Drawn like the other menus, flat and hard-edged: no glow, no rays (user 2026-12-30: "remake the mythical luck thing cs it looks
	-- too ai"). A row for each thing a spin can give: its colour and range, its real chance, and what it does to a Shop crate.
	local card, body = UIStyle.panel(gui, "WheelCard", UDim2.fromScale(0.5, 0.46), UDim2.fromOffset(CARD.X, CARD.Y))
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Visible = false
	card:SetAttribute("PhoneGrow", 1.5)
	if UIStyle.isTouchOnly() then
		UIPhone.sides(gui, card)
	end
	UIStyle.titleTag(card, "Tag", "WHEEL OF LUCK", UDim2.fromOffset(-18, -30), UDim2.fromOffset(330, 54))

	local function text(parent: Instance, name: string, x: number, y: number, w: number, h: number, size: number, colour: Color3, heavy: boolean?): TextLabel
		return make("TextLabel", { Name = name, BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), TextSize = size,
			TextColor3 = colour, FontFace = if heavy then UIStyle.heading() else UIStyle.font(Enum.FontWeight.Bold), TextXAlignment = Enum.TextXAlignment.Left,
			Text = "", ZIndex = 3, Parent = parent })
	end
	-- The chance of a Legendary in one of the Shop's crates with this much luck.
	local function legendaryAt(luck: number): string
		local odds = LuckConfig.rarityOdds(GearStatsConfig.Rarities, luck)
		return LuckConfig.percentText(odds[#odds])
	end
	local ROW_H, ROW_Y = 38, 60
	local BIG = if UIStyle.isTouchOnly() then 27 else 22 -- (a phone shows the card small: bigger words, a shorter note)
	local list = make("Frame", { Name = "Prizes", BackgroundTransparency = 1, Position = UDim2.fromOffset(22, 0), Size = UDim2.new(1, -44, 0, ROW_Y + 7 * ROW_H), Parent = body })
	text(list, "HeadLuck", 14, 32, 200, 24, 17, C.muted, true).Text = "YOUR LUCK"
	text(list, "HeadChance", 312, 32, 120, 24, 17, C.muted, true).Text = "CHANCE"
	text(list, "HeadLegendary", 432, 32, 244, 24, 17, C.muted, true).Text = "SHOP CRATE LEGENDARY"
	for index, prize in ipairs(LuckConfig.rows()) do
		local mythic = prize.id == "mythic"
		local row = make("Frame", { Name = prize.id, BackgroundColor3 = if mythic then prize.colour:Lerp(C.navyDeep, 0.72) else C.navyDeep,
			BackgroundTransparency = if mythic then 0 else (if index % 2 == 0 then 0.35 else 0.75), BorderSizePixel = 0,
			Position = UDim2.fromOffset(0, ROW_Y + (index - 1) * ROW_H), Size = UDim2.new(1, 0, 0, ROW_H - 2), Parent = list })
		UIShapes.slant(row, "Chip", UDim2.fromOffset(4, 3), 288, ROW_H - 8, prize.colour, 9)
		local range = text(row, "Amount", 24, 0, 264, ROW_H - 2, BIG, prize.ink, true)
		range.Text = (if mythic then "MYTHIC  " else "") .. prize.text
		text(row, "Chance", 312, 0, 116, ROW_H - 2, BIG, WHITE, true).Text = LuckConfig.percentText(prize.chance)
		text(row, "Legendary", 432, 0, 240, ROW_H - 2, BIG - 2, if mythic then C.yellow else WHITE).Text = legendaryAt(prize.low) .. " to " .. legendaryAt(prize.high)
	end

	local nowLine = text(body, "Now", 36, 336, CARD.X - 72, 30, BIG, WHITE, true)
	local noteLine = text(body, "Note", 36, 366, CARD.X - 72, 72, if BIG > 22 then 26 else 18, Color3.fromRGB(200, 206, 226))
	noteLine.TextWrapped, noteLine.TextYAlignment = true, Enum.TextYAlignment.Top
	noteLine.Text = string.format((if BIG > 22 then "" else "Luck also works on celebration spins and rare suit drops. ") .. "Without luck a Shop crate gives a Legendary %s of the time. " .. (if BIG > 22 then "" else "A new spin replaces your luck. ") .. "Good luck lasts %d hours, bad luck %d.",
		legendaryAt(1), LuckConfig.LuckHours, LuckConfig.BadLuckHours)
	local closeCard: () -> ()
	local spin: () -> ()
	UIStyle.exitButton(body, "Back", "BACK", UDim2.fromOffset(46, 466), function()
		closeCard()
	end)
	local buySpin: () -> ()
	local buying = false
	local spinButton = UIStyle.button(body, "Spin", "SPIN!", UDim2.new(1, -412, 0, 446), UDim2.fromOffset(376, 72), "primary", function()
		task.spawn(if buying then buySpin else spin)
	end)
	-- (under it while a spin can be bought: what it does to the luck they have, and the free way)
	local underLine = text(body, "Under", CARD.X - 36 - 500, 521, 500, 26, if BIG > 22 then 23 else 17, Color3.fromRGB(200, 206, 226))
	underLine.TextXAlignment = Enum.TextXAlignment.Right
	-- (a tall button: its arrows need more room than the usual, or they run over its edge)
	local room, arrows = spinButton:FindFirstChildOfClass("UIPadding"), spinButton:FindFirstChild("Slashes")
	if room and arrows and arrows:IsA("Frame") then
		room.PaddingRight = UDim.new(0, 64)
		arrows.Position = UDim2.new(1, 34, 0.5, 0)
	end

	------------------------------------------------------------------ the result strip and the game's words
	-- A black slanted strip across the lower part of the screen, under the wheel (never over it): the number on a slab of its
	-- colour, what it is and what it gives beside it. It slides in, the number lands, it slides out.
	local STRIP = Vector2.new(900, 168)
	local pop = make("Frame", { Name = "Pop", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.79), Size = UDim2.fromOffset(STRIP.X, STRIP.Y),
		BackgroundTransparency = 1, Visible = false, Parent = gui })
	pop:SetAttribute("PhoneGrow", 1.4)
	-- (its own box inside: the screen-fitting scale lives on `pop`, the slide on the box)
	local popBox = make("Frame", { Name = "Box", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = pop })
	UIShapes.slant(popBox, "Band", UDim2.fromOffset(70, 26), STRIP.X - 90, 118, C.ink, 28)
	local popEdge = UIShapes.slant(popBox, "Edge", UDim2.fromOffset(68, 144), STRIP.X - 116, 8, C.yellow, 2)
	local slab = UIShapes.slant(popBox, "Slab", UDim2.fromOffset(0, 0), 312, STRIP.Y, C.yellow, 40)
	slab.ZIndex = 2
	local popNumber = make("TextLabel", { Name = "Number", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, -84, 0, 120), FontFace = UIStyle.heading(), TextScaled = true, TextColor3 = C.ink, Text = "", ZIndex = 3, Parent = slab })
	make("UITextSizeConstraint", { MaxTextSize = 104, Parent = popNumber })
	local numberScale = make("UIScale", { Parent = popNumber })
	local popHead = text(popBox, "Headline", 332, 30, STRIP.X - 380, 48, 44, WHITE, true)
	local popSub = text(popBox, "Line", 322, 78, STRIP.X - 372, 62, 26, WHITE)
	popSub.RichText = true
	popSub.TextYAlignment = Enum.TextYAlignment.Top
	local popToken = 0
	-- `number` on the slab in `colour` (its words in `ink`), `headline` and `line` beside it, for `seconds`.
	local function showPop(number: string, headline: string, line: string, colour: Color3, ink: Color3, seconds: number)
		popToken += 1
		local mine = popToken
		popNumber.Text, popNumber.TextColor3 = number, ink
		popHead.Text, popSub.Text = headline, line
		popEdge.BackgroundColor3 = colour
		if pop.Visible then
			-- (already up: the colour hits, white first)
			slab.BackgroundColor3 = Color3.new(1, 1, 1)
			TweenService:Create(slab, TweenInfo.new(0.35), { BackgroundColor3 = colour }):Play()
		else
			slab.BackgroundColor3 = colour
			popBox.Position = UDim2.fromScale(-1.3, 0)
			pop.Visible = true
		end
		TweenService:Create(popBox, TweenInfo.new(0.32, Enum.EasingStyle.Quart, Enum.EasingDirection.Out), { Position = UDim2.fromScale(0, 0) }):Play()
		numberScale.Scale = 1.7
		TweenService:Create(numberScale, TweenInfo.new(0.24, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 1 }):Play()
		task.delay(seconds, function()
			if popToken == mine then
				TweenService:Create(popBox, TweenInfo.new(0.28, Enum.EasingStyle.Quart, Enum.EasingDirection.In), { Position = UDim2.fromScale(1.6, 0) }):Play()
				task.wait(0.3)
				if popToken == mine then
					pop.Visible = false
				end
			end
		end)
	end

	local caption = words(gui, "Caption", UDim2.new(0.5, -400, 0, 70), UDim2.fromOffset(800, 60), 44, 4)
	caption.Visible = false
	local picks = make("Frame", {
		Name = "Picks", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -70), Size = UDim2.fromOffset(660, 84),
		BackgroundTransparency = 1, Visible = false, Parent = gui,
	})
	-- The time left to pick, draining above the three buttons.
	local timerTrack = make("Frame", {
		Name = "Timer", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, -14), Size = UDim2.new(1, -30, 0, 14),
		BackgroundColor3 = INSET, BackgroundTransparency = 0.15, BorderSizePixel = 0, Parent = picks,
	})
	corner(timerTrack, UDim.new(1, 0))
	outline(timerTrack, 2.5)
	local timerFill = make("Frame", {
		Name = "Left", BackgroundColor3 = GOLD_TOP, BorderSizePixel = 0, Size = UDim2.fromScale(1, 1), Parent = timerTrack,
	})
	corner(timerFill, UDim.new(1, 0))
	local picked: number? = nil
	for index, name in ipairs({ "LEFT", "MIDDLE", "RIGHT" }) do
		UIFancy.button(picks, name, name, UDim2.fromOffset((index - 1) * 225, 0), UDim2.fromOffset(210, 84), GOLD_TOP, GOLD_BOTTOM,
			34, function()
				picked = index
			end)
	end

	gui.Parent = player:WaitForChild("PlayerGui")

	------------------------------------------------------------------ the luck view
	local view: any = nil
	local viewAt = os.clock()
	local function fetch(): any
		for _ = 1, 4 do
			local ok, fresh = pcall(function()
				return remotes.get:InvokeServer()
			end)
			if ok and typeof(fresh) == "table" then
				view, viewAt = fresh, os.clock()
				return fresh
			end
			task.wait(0.6)
		end
		return view
	end
	local function keep(fresh: any)
		if typeof(fresh) == "table" and typeof(fresh.multiplier) == "number" then
			view, viewAt = fresh, os.clock()
		end
	end

	-- One more spin for Robux (StoreConfig.Extras.LuckSpin): only with no spin left, and only where it may be sold. Its chances are the
	-- card's own rows, the same as any spin's.
	local spinPrice: string? = nil
	local asking = false
	local told, toldAt = "", 0
	local function canSpin(): boolean
		return view ~= nil and (view.freeSpin == true or view.spins >= 1)
	end
	local function drawCard()
		if view == nil then
			nowLine.Text = ""
			return
		end
		local left = math.max(0, view.secondsLeft - (os.clock() - viewAt))
		if view.multiplier ~= 1 and left > 0 then
			nowLine.Text = string.format("YOUR LUCK NOW: %s  (%s left)", LuckConfig.multiplierText(view.multiplier), clockText(left))
			nowLine.TextColor3 = if view.multiplier < 1 then RED else GREEN
		else
			nowLine.Text = "YOUR LUCK NOW: 1x  (none)"
			nowLine.TextColor3 = WHITE
		end
		if view.freeSpin then
			spinButton.Text, spinButton.BackgroundColor3 = "FREE SPIN!", C.yellow
		elseif view.spins >= 1 then
			spinButton.Text, spinButton.BackgroundColor3 = string.format("SPIN!  (%d LEFT)", view.spins), C.yellow
		elseif view.buy == "Open" and spinPrice then
			spinButton.Text, spinButton.BackgroundColor3 = if asking then "..." else "SPIN AGAIN  " .. spinPrice, C.yellow
		else
			spinButton.Text, spinButton.BackgroundColor3 = "BEAT THE BOSS FOR A SPIN", C.muted
		end
		buying = not canSpin() and view.buy == "Open" and spinPrice ~= nil
		underLine.Text = if os.clock() - toldAt < 6 and told ~= "" then told elseif not buying then ""
			elseif view.multiplier ~= 1 and left > 0 then "It replaces the luck you have now. Or beat the Boss to win one."
			else "Or beat the Boss to win one."
	end
	buySpin = function()
		if asking or busy then
			return
		end
		asking = true
		drawCard()
		local why = ExtraBuy.ask("LuckSpin", function(paid)
			asking = false
			told, toldAt = if paid then "Roblox is sending it. One moment." else "", os.clock()
			drawCard()
		end)
		if why then
			asking = false
			told, toldAt = why, os.clock()
			drawCard()
		end
	end

	local cardOpen = false
	closeCard = function()
		cardOpen = false
		card.Visible = false
		PromptController.hide("LuckCard", false)
	end
	local function openCard()
		drawCard()
		cardOpen = true
		card.Visible = true
		PromptController.hide("LuckCard", true)
		task.spawn(function()
			while cardOpen do
				task.wait(1)
				drawCard()
			end
		end)
	end
	MenuKeys.onCloseMenus(closeCard) -- (a meet needs the screen)
	task.spawn(ExtraBuy.price, "LuckSpin", function(price: string?)
		spinPrice = price
	end)
	task.spawn(ExtraBuy.onBought, "LuckSpin", function(): boolean
		asking = false
		fetch()
		if not cardOpen then
			return false
		end
		told, toldAt = "It's yours. Spin when you're ready.", os.clock()
		drawCard()
		playSound(PurchaseCard.Chime, 0.7)
		return true
	end)

	------------------------------------------------------------------ the spin: the real wheel turns to the server's wedge
	local function wheelAngle(wheel: Model, axis: CFrame): number
		local _, _, z = axis:ToObjectSpace(wheel:GetPivot()):ToEulerAnglesXYZ()
		return z
	end
	spin = function()
		if busy or not canSpin() then
			return
		end
		busy = true
		closeCard()
		-- (the luck chip keeps showing the old luck until the wheel has stopped: the server has already set the new one)
		BoostBar.holdLuck(true)
		local ok, answer = pcall(function()
			return remotes.spin:InvokeServer()
		end)
		if not ok or typeof(answer) ~= "table" then
			BoostBar.holdLuck(false)
			busy = false
			return
		end
		keep(answer.view)
		if answer.outcome ~= "Spun" or typeof(answer.wedge) ~= "number" then
			BoostBar.holdLuck(false)
			busy = false
			showPop("!", if answer.outcome == "TooFar" then "COME CLOSER" else "NO SPIN", if answer.outcome == "NoSpins"
				then "Beat the Boss to win one" else "Try again", WHITE, C.ink, 2)
			return
		end
		local prize = LuckConfig.wedgePrize(answer.wedge)
		local room = backRoom()
		local wheel = room and room:FindFirstChild("LuckWheel")
		local layout = WChewsLayout
		local axis = hallOrigin() * KitchenConfig.planSpot(layout.Wheel.X, layout.Wheel.Y, layout.WheelAxis)
		PromptController.hide("LuckSpin", true)
		controls(false)
		hideParts(player.Character, true)
		shoot(planPoint(layout.Wheel.X - 2.5, layout.Wheel.Y - 15.5, layout.WheelAxis + 0.6),
			planPoint(layout.Wheel.X, layout.Wheel.Y, layout.WheelAxis + 0.4))
		task.wait(0.7)
		if wheel and wheel:IsA("Model") and prize then
			local step = 2 * math.pi / LuckConfig.WedgeCount
			local from = wheelAngle(wheel, axis)
			-- Wedge i stands (i - 1) steps clockwise of the top: turning the wheel back by that brings it under the
			-- pointer. A little off the wedge's middle each time, so it doesn't always stop dead centre.
			local target = -(answer.wedge - 1) * step + (math.random() - 0.5) * step * 0.6
			local total = SPIN_TURNS * 2 * math.pi + ((target - from) % (2 * math.pi))
			local lastPeg = math.floor(from / step)
			local lastTick = 0
			animate(SPIN_SECONDS, function(share)
				local angle = from + total * share
				wheel:PivotTo(axis * CFrame.Angles(0, 0, angle))
				local peg = math.floor(angle / step)
				if peg ~= lastPeg and os.clock() - lastTick > 0.045 then
					lastPeg, lastTick = peg, os.clock()
					playSound(KitchenConfig.Sounds.WheelTick, 0.5, 0.95 + math.random() * 0.1)
				end
			end, Enum.EasingStyle.Quart, Enum.EasingDirection.Out)
		else
			task.wait(1)
		end
		local big = false
		local won: number? = if typeof(answer.multiplier) == "number" then answer.multiplier else nil
		if prize and won then
			-- The wheel stopped on a band: its results roll past in the pop, slower and slower, and stop on the one
			-- the server drew.
			local values = LuckConfig.bandValues(prize)
			showPop("?", "LUCK", LuckConfig.bandText(prize), prize.colour, prize.ink, 30)
			if #values > 1 then
				local shown = 0
				for index = 1, 18 do
					shown = (shown + math.random(1, #values - 1) - 1) % #values + 1 -- (never the same one twice running)
					popNumber.Text = LuckConfig.multiplierText(values[shown])
					playSound(KitchenConfig.Sounds.WheelTick, 0.45, 1.25)
					task.wait(0.045 + index * 0.011)
				end
			end
			BoostBar.holdLuck(false)
			local mythic = LuckConfig.isMythic(won)
			if won > 1 then
				playSound(KitchenConfig.Sounds.WheelWin, 0.7)
				if mythic then
					playSound(GearStatsConfig.Sounds.Big, 0.8)
				end
			elseif won < 1 then
				playSound(KitchenConfig.Sounds.WheelLow, 0.7)
			end
			-- (what it does, in numbers: the Shop's crates, where luck counts the most)
			local lasts = string.format("Lasts %d hours", LuckConfig.hoursFor(won))
			showPop(LuckConfig.multiplierText(won), if mythic then "MYTHIC LUCK" elseif won > 1 then "GOOD LUCK" elseif won < 1 then "BAD LUCK" else "NO LUCK",
				if won == 1 then "The same chances as always" else string.format('Shop crate Legendary: <font color="#%s">%s</font>, normally %s\n%s', C.yellow:ToHex(), legendaryAt(won), legendaryAt(1), lasts),
				if mythic then LuckConfig.Mythic.colour else prize.colour, if mythic then LuckConfig.Mythic.ink else prize.ink, if mythic then 1.5 else 3.4)
			big = mythic
		else
			BoostBar.holdLuck(false)
		end
		task.wait(if big then 1.6 else 3.6)
		releaseCamera()
		hideParts(player.Character, false)
		if big then
			-- (5x and up: the player's own moment, UI/BigMoment)
			local won: number = answer.multiplier
			BigMoment.play({ style = "Luck", word = LuckConfig.multiplierText(won), colour = LuckConfig.Mythic.colour,
				name = string.format("MYTHIC LUCK FOR %d HOURS. ONLY 1 SPIN IN %d GETS THIS", LuckConfig.hoursFor(won), math.round(1 / LuckConfig.mythicChance())) })
		end
		controls(true)
		PromptController.hide("LuckSpin", false)
		busy = false
	end

	------------------------------------------------------------------ the shuffle: follow the steak
	-- The cow's own copy at the table, his right arm lifted over it by `lift` (0..1): the ArmR pieces turn round his
	-- shoulder (rigid pieces, no skeleton: WChewsLayout.CowShoulder).
	local function cowAt(stand: CFrame): (Model?, (number) -> ())
		local folder = ReplicatedStorage:FindFirstChild("KitchenModels")
		local source = folder and folder:FindFirstChild("CowBoss")
		if source == nil or not source:IsA("Model") then
			return nil, function() end
		end
		local copy = source:Clone()
		for _, part in ipairs(copy:GetDescendants()) do
			if part:IsA("BasePart") then
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
				part.CastShadow = false
			elseif part:IsA("BillboardGui") or part:IsA("ProximityPrompt") then
				part:Destroy()
			end
		end
		local offset = WChewsLayout.PivotOffset.CowBoss
		copy:PivotTo(stand * CFrame.new(-offset.X, offset.Z, offset.Y))
		copy.Parent = Workspace
		local shoulder = WChewsLayout.CowShoulder
		local joint = stand * CFrame.new(-shoulder.X, shoulder.Z, shoulder.Y)
		local arm: { { part: BasePart, home: CFrame } } = {}
		for _, part in ipairs(copy:GetDescendants()) do
			if part:IsA("BasePart") and string.find(part.Name, "CowBoss_ArmR", 1, true) then
				table.insert(arm, { part = part, home = joint:ToObjectSpace(part.CFrame) })
			end
		end
		return copy, function(lift: number)
			-- (forward and up: his hoof out over the table)
			local turned = joint * CFrame.Angles(math.rad(78) * lift, 0, 0)
			for _, piece in ipairs(arm) do
				piece.part.CFrame = turned * piece.home
			end
		end
	end

	local function playShuffle()
		if busy then
			return
		end
		busy = true
		local ok, answer = pcall(function()
			return remotes.gameStart:InvokeServer("Shuffle")
		end)
		if not ok or typeof(answer) ~= "table" then
			busy = false
			return
		end
		keep(answer.view)
		if answer.outcome ~= "Started" or typeof(answer.start) ~= "number" or typeof(answer.swaps) ~= "table" then
			busy = false
			showPop("!", if answer.outcome == "NoTries" then "NO TRIES LEFT" elseif answer.outcome == "TooFar" then "COME CLOSER"
				else "NOT NOW", if answer.outcome == "NoTries" then "Come back tomorrow" else "Try again", WHITE, C.ink, 2.2)
			return
		end
		local layout = WChewsLayout
		local hall = Workspace:FindFirstChild("KitchenHall")
		local kit = hall and hall:FindFirstChild("WChewsKit")
		local room = backRoom()
		-- The three cloches on the table, left to right from the player's side (plan x rising).
		local cloches: { Model } = {}
		if kit then
			for _, child in ipairs(kit:GetChildren()) do
				if child.Name == "WcCloche" and child:IsA("Model") then
					table.insert(cloches, child)
				end
			end
		end
		local origin = hallOrigin()
		table.sort(cloches, function(a, b)
			return origin:PointToObjectSpace(a:GetPivot().Position).X > origin:PointToObjectSpace(b:GetPivot().Position).X
		end)
		if #cloches ~= 3 then
			busy = false
			return
		end
		local table0 = layout.ShuffleTable
		local homes: { CFrame } = {}
		for index, cloche in ipairs(cloches) do
			homes[index] = cloche:GetPivot()
		end
		-- slots[place] = the cloche standing at that place now.
		local slots = table.clone(cloches)
		PromptController.hide("LuckGame", true)
		controls(false)
		hideParts(player.Character, true)
		local standing = room and room:FindFirstChild("CowBoss")
		hideParts(standing, true)
		local cowStand = origin * KitchenConfig.planSpot(table0.X, table0.Y + 4.7, 0)
		local cow, liftArm = cowAt(cowStand)
		shoot(planPoint(table0.X, table0.Y - 10.5, 9.2), planPoint(table0.X, table0.Y + 0.6, layout.TableTop + 0.5))

		-- The steak: a small copy of the big steak, lying on the table under its cloche.
		local steak: Model? = nil
		local models = ReplicatedStorage:FindFirstChild("KitchenModels")
		local bigSteak = models and models:FindFirstChild("BigSteak")
		if bigSteak and bigSteak:IsA("Model") then
			local copy = bigSteak:Clone()
			for _, part in ipairs(copy:GetDescendants()) do
				if part:IsA("BasePart") then
					part.Anchored = true
					part.CanCollide = false
					part.CanQuery = false
					part.CanTouch = false
					part.CastShadow = false
				end
			end
			copy:ScaleTo(1.25 / math.max(copy:GetExtentsSize().X, 0.1))
			steak = copy
		end
		local steakAt = answer.start :: number
		local function placeSteak()
			if steak then
				local at = homes[steakAt]
				steak:PivotTo(CFrame.new(at.Position) * CFrame.Angles(0, math.rad(20), 0))
			end
		end
		local function raise(cloche: Model, home: CFrame, from: number, to: number, seconds: number)
			animate(seconds, function(share)
				cloche:PivotTo(home + Vector3.new(0, from + (to - from) * share, 0))
			end)
		end

		local okPlay, problem = pcall(function()
			task.wait(0.8)
			caption.Text = "WATCH THE STEAK"
			caption.Visible = true
			-- The show: the steak's cloche lifts, the steak is there, the cloche comes down.
			placeSteak()
			if steak then
				steak.Parent = Workspace
			end
			playSound(KitchenConfig.Sounds.ClocheLift, 0.6)
			raise(slots[steakAt], homes[steakAt], 0, CLOCHE_LIFT, 0.45)
			task.wait(0.85)
			raise(slots[steakAt], homes[steakAt], CLOCHE_LIFT, 0, 0.45)
			task.wait(0.3)
			-- The swaps: two cloches change places, one passing in front and one behind; the steak rides its cloche.
			animate(0.3, function(share)
				liftArm(share)
			end)
			for index, swap in ipairs(answer.swaps :: { any }) do
				local a, b = swap[1], swap[2]
				if typeof(a) ~= "number" or typeof(b) ~= "number" or slots[a] == nil or slots[b] == nil or a == b then
					continue
				end
				local first, second = slots[a], slots[b]
				local fromA, fromB = homes[a], homes[b]
				local bulge = (fromA.Position - fromB.Position).Magnitude * 0.28
				local sideways = (origin * KitchenConfig.planSpot(0, 1, 0)).Position - origin.Position -- plan +y in the world
				playSound(KitchenConfig.Sounds.ClocheSlide, 0.35, 0.9 + 0.3 * (index / #(answer.swaps :: { any })))
				animate(LuckConfig.swapSeconds(index), function(share)
					local arc = math.sin(share * math.pi) * bulge
					first:PivotTo(fromA:Lerp(fromB, share) + sideways * arc)
					second:PivotTo(fromB:Lerp(fromA, share) - sideways * arc)
					if steak and (steakAt == a or steakAt == b) then
						local rider = if steakAt == a then first else second
						steak:PivotTo(CFrame.new(rider:GetPivot().Position) * CFrame.Angles(0, math.rad(20), 0))
					end
				end)
				slots[a], slots[b] = second, first
				if steakAt == a then
					steakAt = b
				elseif steakAt == b then
					steakAt = a
				end
			end
			animate(0.3, function(share)
				liftArm(1 - share)
			end)
			-- The pick.
			-- The pick, against the clock (user 2026-11-22: a 10 second limit): the seconds count down in the caption
			-- and the bar above the buttons drains, red and ticking for the last three.
			picked = nil
			picks.Visible = true
			local answerSeconds = LuckConfig.Shuffle.AnswerSeconds
			local deadline = os.clock() + answerSeconds
			local lastSecond = -1
			while picked == nil and os.clock() < deadline do
				local left = deadline - os.clock()
				local second = math.ceil(left)
				if second ~= lastSecond then
					lastSecond = second
					caption.Text = string.format("WHERE IS THE STEAK?  %d", second)
					if second <= 3 then
						playSound(KitchenConfig.Sounds.WheelTick, 0.5, 0.8)
					end
				end
				timerFill.Size = UDim2.fromScale(math.clamp(left / answerSeconds, 0, 1), 1)
				timerFill.BackgroundColor3 = if left <= 3 then RED else GOLD_TOP
				task.wait(0.03)
			end
			picks.Visible = false
			local choice = picked
			if choice == nil then
				caption.Text = "TOO SLOW!"
				task.wait(1.6)
				fetch()
				return
			end
			local okFinish, result = pcall(function()
				return remotes.gameFinish:InvokeServer(choice)
			end)
			local final = if okFinish and typeof(result) == "table" and typeof(result.final) == "number" then result.final else steakAt
			if okFinish and typeof(result) == "table" then
				keep(result.view)
			end
			local won = okFinish and typeof(result) == "table" and result.outcome == "Won"
			-- The reveal: the picked cloche lifts; if the steak isn't there, so does the one it is under.
			caption.Visible = false
			playSound(KitchenConfig.Sounds.ClocheLift, 0.6)
			raise(slots[choice], homes[choice], 0, CLOCHE_LIFT, 0.4)
			if final ~= choice and slots[final] then
				task.wait(0.5)
				playSound(KitchenConfig.Sounds.ClocheLift, 0.6)
				raise(slots[final], homes[final], 0, CLOCHE_LIFT, 0.4)
			end
			local tries = if view then view.triesLeft else 0
			if won then
				playSound(KitchenConfig.Sounds.WheelWin, 0.7)
				showPop("+1", "YOU WIN!", "One more spin of the wheel", C.yellow, C.ink, 2.8)
			else
				playSound(KitchenConfig.Sounds.WheelLow, 0.7)
				showPop("X", "NOT THIS TIME", string.format("%d %s left today", tries, if tries == 1 then "try" else "tries"), C.red, WHITE, 2.8)
			end
			task.wait(3)
		end)
		if not okPlay then
			warn("[LuckMenu] " .. tostring(problem))
		end
		-- Everything back where the server has it.
		caption.Visible = false
		picks.Visible = false
		for index, cloche in ipairs(cloches) do
			cloche:PivotTo(homes[index])
		end
		if steak then
			steak:Destroy()
		end
		if cow then
			cow:Destroy()
		end
		hideParts(standing, false)
		releaseCamera()
		hideParts(player.Character, false)
		controls(true)
		PromptController.hide("LuckGame", false)
		busy = false
	end

	------------------------------------------------------------------ the cow's conversation
	local function talk()
		local converse = CoachDialogue.converse
		local room = backRoom()
		local figure = room and room:FindFirstChild("CowBoss")
		if converse == nil or figure == nil or not figure:IsA("Model") or busy or cardOpen then
			return
		end
		fetch()
		playSound(KitchenConfig.Sounds.BossMoo, 0.6)
		local wants: string? = nil
		converse(figure, "The Boss", function(say, ask)
			if view and view.freeSpin then
				say("Moo. You look lucky today, kid. First spin of the day is on the house.")
			elseif view and view.spins >= 1 then
				say("You've got a spin coming. The wheel's waiting.")
			else
				say(if view and view.buy == "Open" and spinPrice then "You want another spin? Beat me at my game, or buy one at the wheel." else "You want another spin? Beat me at my game first.")
			end
			do
				local choice = ask({
					{ text = "Spin the wheel", value = "Wheel" },
					{ text = "Play the shuffle", value = "Shuffle" },
					{ text = "Bye.", value = "Bye" },
				})
				if choice == nil or choice == "Bye" then
					return
				elseif choice == "Wheel" then
					wants = "Wheel"
					return
				elseif view and view.triesLeft < 1 then
					say("That's enough for one day. Come back tomorrow.")
				else
					say("Three cloches, one steak. Keep your eyes on it. Find it in ten seconds and you win a spin.")
					wants = "Shuffle"
					return true
				end
			end
		end)
		if wants == "Wheel" then
			openCard()
		elseif wants == "Shuffle" then
			playShuffle()
		end
	end

	ProximityPromptService.PromptTriggered:Connect(function(prompt, triggeredBy)
		if triggeredBy == player and prompt:HasTag(LuckRemotes.PromptTag) then
			task.spawn(talk)
		end
	end)
end

return LuckMenu
