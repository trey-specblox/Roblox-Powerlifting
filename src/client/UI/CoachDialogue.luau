--!strict
--[[
	CoachDialogue
	Client / UI

	Talking to a coach in the gym (GAME_DESIGN §40.5, §40.6, user 2026-11-19): pressing a coach's "Talk" prompt
	(QuestService tags it, with the coach's lift) opens the same dialogue look as the coach handing over a rare suit
	(SuitCutscene, §35.12): the panel with a big portrait of the coach in the lower left, their name on a black bar,
	their words typed out, and the answers as speech bubbles beside the portrait.

		"Can you coach me?"           coaching (§40.5): the price, paying, trial 1 (the Mock Meet room), what trial 2 asks, or
		                              "Be my coach" once hired (CoachingRemotes; the server checks everything)
		"Got a squat quest for me?"   takes today's quest (QuestRemotes.TAKE, it goes on the QuestTracker): what to do and
		                              how far you are, or done
		"Bye."                        closes it

	A tap, a click, E, Space, Enter or a controller's A finishes the line being typed, or goes on to its next part (user
	2026-12-28: "there is a akward long pause make sure players and speed fast it by tapping"). After what somebody has told
	them the talk is over: it stays to be read for a moment, or until a tap, and closes; it never starts again by itself.

	Walking away from the coach, or nothing pressed for a while, closes it too. Display only: the server keeps the
	quests (QuestService, ProfileOperations).

	PERFORMANCE: one copy of the coach figure in the portrait while open; destroyed on close.
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GearStatsConfig = require(Shared:WaitForChild("Config"):WaitForChild("GearStatsConfig"))
local QuestConfig = require(Shared:WaitForChild("Config"):WaitForChild("QuestConfig"))
local QuestRemotes = require(Shared:WaitForChild("Progression"):WaitForChild("QuestRemotes"))
local CoachingConfig = require(Shared:WaitForChild("Config"):WaitForChild("CoachingConfig"))
local CoinConfig = require(Shared:WaitForChild("Config"):WaitForChild("CoinConfig"))
local CoachRoomsConfig = require(Shared:WaitForChild("Config"):WaitForChild("CoachRoomsConfig"))
local CoachingRemotes = require(Shared:WaitForChild("Progression"):WaitForChild("CoachingRemotes"))

local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local Gamepad = require(script.Parent:WaitForChild("Gamepad"))
local QuestTracker = require(script.Parent:WaitForChild("QuestTracker"))
local PromptController = require(script.Parent:WaitForChild("PromptController"))
local MenuKeys = require(script.Parent:WaitForChild("MenuKeys"))
local CoachVoice = require(script.Parent.Parent:WaitForChild("Meet"):WaitForChild("CoachVoice"))
local C = UIStyle.Colours

local CoachDialogue = {}

-- Set by start: open a dialogue on any NPC (see converse below), and close it.
CoachDialogue.converse = nil :: ((Model, string, (say: (string, boolean?) -> (), ask: ({ { text: string, value: string } }) -> string?) -> ...any) -> boolean)?
CoachDialogue.close = nil :: (() -> ())?

-- QuestService.PromptTag (server-side constant, repeated here).
local PROMPT_TAG = "QuestCoachPrompt"
local PORTRAIT_WATCH_SECONDS = 20
local LETTERS_PER_SECOND = 60
local LAST_LINE_SECONDS = 2.4 -- (the last line stays this long to be read, or until a tap)
local STAND_ANIMATION = "rbxassetid://507766388"
-- Farther than this from the coach (studs) closes the dialogue.
local WALK_AWAY = 14
-- Seconds with no answer before it closes by itself.
local IDLE_SECONDS = 45
-- Pixels kept free between the coach's head and the top of the screen (the Roblox buttons sit above it).
local TOP_ROOM = 10
-- Where the name bar's top sits above the screen's bottom (design pixels): the coach's feet stand just above it.
local NAME_BAR_TOP = 172

local started = false
-- While a coach says the line out loud (CoachVoice), the typing ticks stay quiet.
local quietTicks = false

function CoachDialogue.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local remotes = QuestRemotes.waitForClient(ReplicatedStorage)
	local coachingRemotes = CoachingRemotes.waitForClient(ReplicatedStorage)
	local playerGui = player:WaitForChild("PlayerGui")

	local tickSound = Instance.new("Sound")
	tickSound.SoundId = GearStatsConfig.Sounds.Tick
	tickSound.Volume = 0.25
	tickSound.Parent = playerGui

	local gui = Instance.new("ScreenGui")
	gui.Name = "CoachDialogue"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 30
	gui.Enabled = false
	UIStyle.fitToScreen(gui)

	-- Who is talking: the panel and, on it, a portrait, in the lower left corner (the suit scene's layout).
	local SPEAKER_SIZE = 980
	local speakerAt = UDim2.new(0, SPEAKER_SIZE / 2, 1, -SPEAKER_SIZE / 2)
	local speaker = Instance.new("Frame")
	speaker.Name = "Speaker"
	speaker.AnchorPoint = Vector2.new(0.5, 0.5)
	speaker.Position = speakerAt
	speaker.Size = UDim2.fromOffset(SPEAKER_SIZE, SPEAKER_SIZE)
	speaker.BackgroundTransparency = 1
	speaker.Parent = gui
	-- (the panel art lives on its own full-screen layer, behind this one: see fillNotch)
	local panel = Instance.new("ImageLabel")
	panel.Name = "Panel"
	panel.BackgroundTransparency = 1
	panel.Image = GearStatsConfig.CutsceneArt.Panel
	panel.AnchorPoint = Vector2.new(0, 1)
	panel.Visible = false
	-- (the portrait sits on the panel's full-screen layer too, so a figure can stand in the panel's striped area at the
	-- screen's left: see placePortrait)
	local portrait = Instance.new("ViewportFrame")
	portrait.Name = "Portrait"
	portrait.Size = UDim2.fromScale(1, 1)
	portrait.BackgroundTransparency = 1
	portrait.Ambient = Color3.fromRGB(170, 170, 170)
	portrait.LightColor = Color3.fromRGB(255, 250, 240)
	portrait.LightDirection = Vector3.new(-0.6, -1, 0.5)
	portrait.ZIndex = 2
	portrait.Visible = false
	local portraitWorld = Instance.new("WorldModel")
	portraitWorld.Parent = portrait
	local portraitCamera = Instance.new("Camera")
	portraitCamera.FieldOfView = 30
	portraitCamera.Parent = portrait
	portrait.CurrentCamera = portraitCamera

	local nameBar = UIStyle.frame(gui, "NameBar", UDim2.new(0, 0, 1, -172), UDim2.fromOffset(560, 52), C.ink)
	nameBar.BackgroundTransparency = 0.1
	nameBar.ZIndex = 2
	UIStyle.frame(nameBar, "Mark", UDim2.fromOffset(26, 8), UDim2.fromOffset(12, 36), C.yellow, 12)
	local who = UIStyle.text(nameBar, "Who", UDim2.fromOffset(60, 0), UDim2.new(1, -70, 1, 0), 34, C.white, UIStyle.heading())
	who.TextYAlignment = Enum.TextYAlignment.Center
	-- (a long name shrinks to stay on its bar)
	who.TextWrapped, who.TextScaled = false, true
	local whoSize = Instance.new("UITextSizeConstraint")
	whoSize.MaxTextSize = 34
	whoSize.Parent = who
	local words = UIStyle.text(gui, "Words", UDim2.new(0, 60, 1, -112), UDim2.fromOffset(1180, 100), 42, C.white, UIStyle.heading())
	words.TextStrokeColor3 = Color3.new(0, 0, 0)
	words.TextStrokeTransparency = 0
	words.TextYAlignment = Enum.TextYAlignment.Top
	words.TextWrapped = true
	-- (a long line is said in parts that each fit: say, below)
	words.ZIndex = 3

	-- Up to four answers: speech tabs beside the portrait, tails toward it. Four stand closer and are a little lower each.
	local picked: string? = nil
	local tabs: { ImageButton } = {}
	local SLOTS = { { y = -260, turn = -3 }, { y = -80, turn = 2 }, { y = 100, turn = -2 }, { y = 138, turn = 2 } }
	local FOUR = { -282, -142, -2, 138 }
	for index, slot in ipairs(SLOTS) do
		local tab = Instance.new("ImageButton")
		tab.Name = "Answer" .. index
		tab.AnchorPoint = Vector2.new(0.5, 0.5)
		tab.Position = UDim2.new(0, 760, 0.5, slot.y)
		tab.Size = UDim2.fromOffset(470, 184)
		tab.Rotation = slot.turn
		tab.BackgroundTransparency = 1
		tab.Image = GearStatsConfig.CutsceneArt.Bubble
		tab.Visible = false
		tab.ZIndex = 4
		tab.Parent = gui
		local label = UIStyle.text(tab, "Text", UDim2.new(0.2, 0, 0.14, 0), UDim2.new(0.68, 0, 0.58, 0), 34, C.white, UIStyle.heading())
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.TextYAlignment = Enum.TextYAlignment.Center
		label.TextWrapped = true
		tab.Activated:Connect(function()
			picked = tab:GetAttribute("Value") :: string?
		end)
		tabs[index] = tab
	end
	gui.Parent = playerGui

	--[[
		The panel stays full size (user 2026-11-19: "return the background"), even where it runs off the top of a short
		screen. Only the camera changes: on a phone, or whenever the close-up's head would be off the top, it backs off
		until the whole coach, head to feet, stands in the part of the panel that is on screen, above the name bar
		(user 2026-11-19: "make sure the coach is fully in frame").
	]]
	-- How much of the panel's square is off the top of the screen, and where the name bar starts (shares of its height).
	local function onScreenPart(): (number, number)
		local room = gui.AbsoluteSize.Y
		local square = SPEAKER_SIZE * UIStyle.screenScale()
		local top = if room > 0 then math.max(0, square - room) / square else 0
		return top, 1 - NAME_BAR_TOP / SPEAKER_SIZE
	end

	--[[
		The top and height of the BODY (the rig's own parts, the figure's direct children), not of everything it wears: a
		hat sticks up above the frame's head line instead of shrinking the figure (user 2026-11-24, a phone: the chef
		"is too small, it's not lined up with the background box"; his tall hat made him 7.2 studs against a coach's 5.9).
		A figure with no body parts of its own (the cow's model) uses its whole box.
	]]
	local function bodyTopAndHeight(copy: Model): (number, number)
		local top, bottom = -math.huge, math.huge
		for _, child in ipairs(copy:GetChildren()) do
			if child:IsA("BasePart") and child.Name ~= "HumanoidRootPart" and string.sub(child.Name, 1, 9) ~= "Clipboard" then
				local half = child.Size.Y / 2
				top = math.max(top, child.Position.Y + half)
				bottom = math.min(bottom, child.Position.Y - half)
			end
		end
		if top > bottom then
			return top, top - bottom
		end
		local box, size = copy:GetBoundingBox()
		return box.Position.Y + size.Y / 2, size.Y
	end

	--[[
		WHERE THE FIGURE STANDS (user 2026-11-24, a phone, marking the panel's striped area at the screen's left, left of the
		white and yellow stripes: "that's where all characters should be if they have this talking to them with choices
		ui"): the figure's middle at PORTRAIT_X_SHARE of the panel's width from the screen's left edge, the head just under
		the top of the safe area (below the Roblox buttons), the feet at the name bar. The portrait is the whole panel's
		rectangle (in true screen space), so the figure can stand left of where the safe area starts.
	]]
	local PORTRAIT_X_SHARE = 0.24
	local function wholeBody(copy: Model)
		local top, height = bodyTopAndHeight(copy)
		local rectTop, w, h = portrait.AbsolutePosition.Y, portrait.AbsoluteSize.X, portrait.AbsoluteSize.Y
		if w <= 0 or h <= 0 then
			return
		end
		-- The same height on screen as before (the speaker square's head and feet lines: the size the user saw and kept);
		-- only the side changes.
		local topShare, bottomShare = onScreenPart()
		local squareTop, square = speaker.AbsolutePosition.Y, speaker.AbsoluteSize.Y
		local headY = squareTop + topShare * square + TOP_ROOM
		local feetY = squareTop + math.min(bottomShare + 0.02, 0.98) * square
		local headShare = (headY - rectTop) / h
		local feetShare = math.min((feetY - rectTop) / h, 0.99)
		local view = height / math.max(feetShare - headShare, 0.2)
		local distance = view / (2 * math.tan(math.rad(portraitCamera.FieldOfView / 2)))
		local centreY = top + headShare * view - view / 2
		-- (the camera looking along +Z: a camera at x = side puts the figure `side * h / view` pixels right of the middle)
		local side = (PORTRAIT_X_SHARE * w - w / 2) * view / h
		portraitCamera.CFrame = CFrame.lookAt(Vector3.new(side, centreY, -distance), Vector3.new(side, centreY, 0))
	end

	--[[
		A phone keeps menus out of its notch, so the gui starts a strip in from the screen's left edge and the gym showed
		through beside the camera cutout (user's phone, 2026-11-19). The panel art alone grows left and up into that strip
		(bottom right corner fixed, so it stays square); the coach, name and words stay in the safe area.
	]]
	-- An empty gui that ignores the safe area: it starts at the true screen edge, so its position (relative to the safe
	-- area) is minus the notch strip. (A normal gui always reports 0; Studio 2026-11-19: the top bar showed as -58 here.)
	local edge = Instance.new("ScreenGui")
	edge.Name = "CoachDialogueScreenEdge"
	edge.ResetOnSpawn = false
	edge.ScreenInsets = Enum.ScreenInsets.None
	edge.Parent = playerGui
	--[[
		THE PANEL ART ON ITS OWN LAYER (user 2026-11-24, phone screenshots): drawn in true screen space (the edge gui, which
		ignores the phone's safe area), from the screen's bottom-left corner up to the top and across to the right of where
		the speaker frame sits. So it reaches the very left and bottom edges of the screen ("it fills Maby 65% ... the
		bottom area is not being covered"), while the coach, the name and the words stay in the safe-area gui as they were
		(drawing that gui outside the safe area made the coach too big, under the phone's buttons). The edge layer sits just
		behind the dialogue (DisplayOrder 29).
	]]
	edge.DisplayOrder = gui.DisplayOrder - 1
	edge.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	panel.Parent = edge
	local function fillNotch()
		local width = speaker.AbsolutePosition.X + speaker.AbsoluteSize.X - edge.AbsolutePosition.X
		local height = edge.AbsolutePosition.Y + edge.AbsoluteSize.Y - (speaker.AbsolutePosition.Y)
		if width <= 0 or height <= 0 then
			return
		end
		panel.Position = UDim2.new(0, 0, 1, 0)
		panel.Size = UDim2.fromOffset(width, height)
	end
	fillNotch()
	edge:GetPropertyChangedSignal("AbsolutePosition"):Connect(fillNotch)
	edge:GetPropertyChangedSignal("AbsoluteSize"):Connect(fillNotch)
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(fillNotch)
	speaker:GetPropertyChangedSignal("AbsolutePosition"):Connect(fillNotch)
	speaker:GetPropertyChangedSignal("AbsoluteSize"):Connect(fillNotch)
	portrait.Parent = edge
	gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		panel.Visible = gui.Enabled
		portrait.Visible = gui.Enabled
		fillNotch()
	end)

	--[[
		THE CLOSE-UP (a computer with room for it): head to knees, as big as the body allows, with whatever is on the head just
		under the panel's top. Until 2026-12-23 one fixed camera, set up for the first, shorter coaches, in a square a little
		in from the screen's edges: on a 1080p screen Coach Benchamin's cap was cut off, and a forearm and both shins ended in
		a straight line (Studio).
	]]
	local CLOSE_X_SHARE, CLOSE_VIEW, CLOSE_ROOM = 0.36, 0.92, 0.12 -- (of the panel's width; of the height, hair and hat included; studs)
	local function closeUp(copy: Model)
		local bodyTop, height = bodyTopAndHeight(copy)
		local top = bodyTop
		local w, h = portrait.AbsoluteSize.X, portrait.AbsoluteSize.Y
		if w <= 0 or h <= 0 then
			return
		end
		for _, child in ipairs(copy:GetDescendants()) do
			if child:IsA("BasePart") and child.Transparency < 1 and child.Name ~= "HumanoidRootPart" then
				local size, cf = child.Size, child.CFrame
				local up = (math.abs(cf.RightVector.Y) * size.X + math.abs(cf.UpVector.Y) * size.Y + math.abs(cf.LookVector.Y) * size.Z) / 2
				top = math.max(top, cf.Position.Y + up)
			end
		end
		local view = (height + top - bodyTop) * CLOSE_VIEW -- (a tall head of hair gets its own room)
		local distance = view / (2 * math.tan(math.rad(portraitCamera.FieldOfView / 2)))
		local centreY = top + CLOSE_ROOM - view / 2
		local side = (CLOSE_X_SHARE * w - w / 2) * view / h
		portraitCamera.CFrame = CFrame.lookAt(Vector3.new(side, centreY, -distance), Vector3.new(side, centreY, 0))
	end

	-- The portrait is the whole panel's rectangle: it reaches the screen's own left and bottom edges. A phone or a short
	-- screen shows the whole figure in the striped area (wholeBody), a bigger one the close-up.
	local framed: Model? = nil
	local function frameCoach(copy: Model?)
		framed = copy
		if copy == nil then
			return
		end
		portrait.AnchorPoint = panel.AnchorPoint
		portrait.Position = panel.Position
		portrait.Size = panel.Size
		if UIStyle.isTouchOnly() or onScreenPart() > 0 then
			wholeBody(copy)
		else
			closeUp(copy)
		end
	end
	-- (a window made bigger or smaller, or a turned phone, while the coach talks)
	panel:GetPropertyChangedSignal("Size"):Connect(function()
		local copy = framed
		if gui.Enabled and copy and copy.Parent then
			task.defer(frameCoach, copy)
		end
	end)

	local open = false
	local session = 0

	--[[
		A long line is said in parts, one after another, each one fitting the words box (two lines on a phone), with a
		pause to read it (user 2026-11-24, a phone: "when the coach is typing out directions, it gets cut off, and the
		coach text stops continuing"). Parts break after a sentence, else after a comma, else between words.
	]]
	local PART_LETTERS = 95
	local PART_PAUSE_SECONDS = 1.6
	-- A tap anywhere while he speaks (on a sheet of its own under the answers: on a phone the thumbstick would take it).
	local hurry = false
	local saidAt = -math.huge -- (when the last line was whole, with nothing asked since)
	local tapGui = Instance.new("ScreenGui")
	tapGui.Name = "DialogueTap"
	tapGui.ResetOnSpawn = false
	tapGui.ScreenInsets = Enum.ScreenInsets.None
	tapGui.DisplayOrder = gui.DisplayOrder - 1
	tapGui.Enabled = false
	local sheet = Instance.new("TextButton")
	sheet.Name = "Sheet"
	sheet.Size = UDim2.fromScale(1, 1)
	sheet.BackgroundTransparency = 1
	sheet.Text = ""
	sheet.AutoButtonColor = false
	sheet.Selectable = false
	sheet.Parent = tapGui
	tapGui.Parent = playerGui
	sheet.Activated:Connect(function()
		hurry = true
	end)
	local HURRY_KEYS = { [Enum.KeyCode.E] = true, [Enum.KeyCode.Space] = true, [Enum.KeyCode.Return] = true, [Enum.KeyCode.ButtonA] = true }
	UserInputService.InputBegan:Connect(function(input)
		if tapGui.Enabled and HURRY_KEYS[input.KeyCode] then
			hurry = true
		end
	end)
	local hint = UIStyle.text(gui, "Hint", UDim2.new(0, 580, 1, -158), UDim2.fromOffset(420, 30), 22, C.yellow, UIStyle.heading())
	hint.TextStrokeColor3 = Color3.new(0, 0, 0)
	hint.TextStrokeTransparency = 0
	hint.ZIndex = 3
	hint.Visible = false
	local function speaking(on: boolean)
		tapGui.Enabled, hint.Visible = on, on
		hint.Text = if UIStyle.isTouchOnly() then "TAP TO SPEED UP" elseif Gamepad.active() then "PRESS " .. Gamepad.word("ButtonA") .. " TO SPEED UP" else "CLICK TO SPEED UP"
	end
	-- So long, or until a tap.
	local function pause(seconds: number, mine: number)
		hurry = false
		local until_ = os.clock() + seconds
		while session == mine and not hurry and os.clock() < until_ do
			task.wait()
		end
		hurry = false
	end
	local function partsOf(text: string): { string }
		local parts: { string } = {}
		local rest = text
		while #rest > PART_LETTERS do
			local cut: number? = nil
			for _, mark in ipairs({ "%. ", "%? ", "! ", ": ", ", ", " " }) do
				local at = 0
				while true do
					local found = string.find(rest, mark, at + 1)
					if found == nil or found > PART_LETTERS then
						break
					end
					at = found
				end
				if at > PART_LETTERS * 0.4 then
					cut = at
					break
				end
			end
			cut = cut or PART_LETTERS
			table.insert(parts, (string.gsub(string.sub(rest, 1, cut), "%s+$", "")))
			rest = (string.gsub(string.sub(rest, cut + 1), "^%s+", ""))
		end
		if #rest > 0 then
			table.insert(parts, rest)
		end
		return parts
	end

	local function say(text: string, mine: number)
		local parts = partsOf(text)
		speaking(true)
		for index, part in ipairs(parts) do
			words.Text = part
			words.MaxVisibleGraphemes = 0
			hurry = false
			local began, ticked = os.clock(), 0
			local shown = 0
			while shown < #part and not hurry do
				task.wait()
				if session ~= mine then
					return
				end
				shown = math.floor((os.clock() - began) * LETTERS_PER_SECOND)
				words.MaxVisibleGraphemes = shown
				if shown - ticked >= 6 and not quietTicks then
					ticked = shown
					tickSound:Play()
				end
			end
			words.MaxVisibleGraphemes = -1
			if index < #parts then
				pause(PART_PAUSE_SECONDS, mine)
				if session ~= mine then
					return
				end
			end
		end
		speaking(false)
		saidAt = os.clock()
	end

	-- Shows these answers (text, value) and waits for one; nil when the dialogue closed instead.
	local function ask(choices: { { text: string, value: string } }, mine: number): string?
		picked = nil
		saidAt = -math.huge
		local shownAt = os.clock()
		local four = #choices > 3
		for index, tab in ipairs(tabs) do
			local choice = choices[index]
			tab.Visible = false
			if choice then
				tab.Position = UDim2.new(0, 760, 0.5, if four then FOUR[index] else SLOTS[index].y)
				tab.Size = UDim2.fromOffset(470, if four then 142 else 184);
				(tab:FindFirstChild("Text") :: TextLabel).TextSize = if four then 27 else 34;
				-- (four: a longer answer must wrap before it reaches the bubble's slanted edge)
				(tab:FindFirstChild("Text") :: TextLabel).Size = UDim2.fromScale(if four then 0.6 else 0.68, 0.58);
				(tab:FindFirstChild("Text") :: TextLabel).Text = choice.text
				tab:SetAttribute("Value", choice.value)
				-- Just appears, like the panel (no bounce).
				tab.Visible = true
			end
		end
		local deadline = os.clock() + IDLE_SECONDS
		while session == mine and picked == nil and os.clock() < deadline do
			task.wait()
			-- (a second tap meant for the words never picks the answer that has just come up under it)
			if os.clock() - shownAt < 0.2 then
				picked = nil
			end
		end
		for _, tab in ipairs(tabs) do
			tab.Visible = false
		end
		return if session == mine then picked else nil
	end

	local function close()
		session += 1
		open = false
		CoachVoice.stop()
		quietTicks = false
		gui.Enabled = false
		speaking(false)
		portraitWorld:ClearAllChildren()
		PromptController.hide("Dialogue", false)
		MenuKeys.setTalking(false)
	end

	-- A copy of the coach for the portrait, without its name tag, bubble, clipboard or prompt.
	local function portraitOf(coach: Model): Model?
		coach.Archivable = true
		local ok, copy = pcall(function()
			return coach:Clone()
		end)
		if not ok or copy == nil then
			return nil
		end
		for _, child in ipairs(copy:GetDescendants()) do
			if child:IsA("BillboardGui") or child:IsA("ProximityPrompt") or string.sub(child.Name, 1, 9) == "Clipboard" then
				child:Destroy()
			elseif child:IsA("Motor6D") or child:IsA("AnimationConstraint") then
				-- (the copy stands: the coach may be sitting or squatting in its room, CoachActivities)
				child.Transform = CFrame.identity
			elseif child:IsA("Attachment") then
				local standing = child:GetAttribute(CoachRoomsConfig.StandingAttribute)
				if typeof(standing) == "CFrame" then
					child.CFrame = standing
				end
			end
		end
		copy:PivotTo(CFrame.Angles(0, math.rad(24), 0))
		-- A figure that isn't a coach's size, or doesn't pivot at its middle, says how its portrait copy is scaled and
		-- lowered so its head sits where a coach's does (the mafia boss cow: KitchenBackRoom).
		local scale, drop = coach:GetAttribute("PortraitScale"), coach:GetAttribute("PortraitDrop")
		if typeof(scale) == "number" and scale > 0.05 and scale < 20 then
			copy:ScaleTo(scale)
		end
		if typeof(drop) == "number" then
			copy:PivotTo(copy:GetPivot() - Vector3.new(0, drop, 0))
		end
		copy.Parent = portraitWorld
		local humanoid = copy:FindFirstChildOfClass("Humanoid")
		if humanoid then
			local animator = humanoid:FindFirstChildOfClass("Animator") or Instance.new("Animator", humanoid)
			local animation = Instance.new("Animation")
			animation.AnimationId = STAND_ANIMATION
			local loaded, track = pcall(function()
				return (animator :: Animator):LoadAnimation(animation)
			end)
			if loaded and track then
				track.Looped = true
				track:Play(0)
			end
		end
		return copy
	end

	-- How many of a figure's pieces are showing (a body that is still arriving, or still being dressed, shows few or none).
	local function piecesShowing(figure: Model): number
		local count = 0
		for _, child in ipairs(figure:GetDescendants()) do
			if child:IsA("BasePart") and child.Transparency < 0.5 and string.sub(child.Name, 1, 9) ~= "Clipboard" then
				count += 1
			end
		end
		return count
	end

	--[[
		Opens the dialogue on `figure` (its portrait), titled `title`, and runs `conversation(say, ask)` in it: say(text)
		types a line (say(text, true): without the typing ticks, for a line that is spoken), ask(choices) shows the answer bubbles and returns the picked value (nil once the dialogue closed).
		Closes when the conversation returns (its last line stays to be read first, unless it returns true: something else opens
		now), when the player walks away, or after IDLE_SECONDS with no answer. Returns
		false when a dialogue is already open. The coaches use it, and the Kitchen's chef (KitchenMenu).
	]]
	local function converse(figure: Model, title: string,
		conversation: (say: (string, boolean?) -> (), ask: ({ { text: string, value: string } }) -> string?) -> ...any): boolean
		if open then
			return false
		end
		open = true
		session += 1
		local mine = session
		portraitWorld:ClearAllChildren()
		local showing = piecesShowing(figure)
		local copy = portraitOf(figure)
		who.Text = string.upper(title)
		words.Text = ""
		-- Just appears: no slide, no bounce (user 2026-11-19: the bounce "looks weird").
		speaker.Position = speakerAt
		gui.Enabled = true
		-- Framed once the screen has laid itself out (the name bar's and panel's places on screen are read).
		fillNotch()
		frameCoach(copy)
		task.defer(function()
			if session == mine then
				fillNotch()
				frameCoach(copy)
			end
		end)
		-- A coach talked to before his body had arrived left the portrait empty for the whole talk (Studio 2026-12-23): copied
		-- again as more of him shows, for the first PORTRAIT_WATCH_SECONDS.
		task.spawn(function()
			local stopAt = os.clock() + PORTRAIT_WATCH_SECONDS
			while os.clock() < stopAt do
				task.wait(0.25)
				if session ~= mine or not gui.Enabled then
					return
				end
				local now = piecesShowing(figure)
				if now > showing then
					showing = now
					local old = framed
					local fresh = portraitOf(figure)
					if fresh then
						frameCoach(fresh)
						if old then
							old:Destroy()
						end
					end
				end
			end
		end)
		PromptController.hide("Dialogue", true) -- (no "E Talk" tiles over the conversation)
		-- Nor the side menus and chips (the standing rule: UIs never overlap; on a phone they poked out past the panel).
		MenuKeys.setTalking(true)

		-- Walking away closes it.
		task.spawn(function()
			while session == mine do
				local character = player.Character
				local root = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
				local where = figure:GetPivot().Position
				if root == nil or (root.Position - where).Magnitude > WALK_AWAY then
					close()
					return
				end
				task.wait(0.25)
			end
		end)

		task.wait(0.1)
		local onward = (conversation :: any)(function(text: string, spoken: boolean?)
			quietTicks = spoken == true
			say(text, mine)
			quietTicks = false
		end, function(choices)
			return ask(choices, mine)
		end)
		if session == mine and onward ~= true and os.clock() - saidAt < 0.3 then
			speaking(true)
			hint.Visible = false
			pause(LAST_LINE_SECONDS, mine)
		end
		if session == mine then
			close()
		end
		return true
	end
	CoachDialogue.converse = converse
	CoachDialogue.close = close

	local function talk(prompt: ProximityPrompt)
		local lift = prompt:GetAttribute("Lift")
		local coach = if typeof(lift) == "string" then QuestConfig.Coaches[lift] else nil
		local figure = prompt:FindFirstAncestorOfClass("Model")
		if coach == nil or figure == nil then
			return
		end
		local liftName = lift :: string
		CoachVoice.preload(liftName)
		converse(figure, coach.name, function(plainSay, ask)
			-- The coach says it out loud in his own voice (CoachVoice: the takes for `keys`, one after another) while
			-- the words type out; a line with no keys, or no take, is text only.
			local function say(text: string, keys: { string }?)
				if keys then
					CoachVoice.say(liftName, keys)
					quietTicks = true
				end
				plainSay(text)
				quietTicks = false
			end
			-- THE BOND (GAME_DESIGN §40.5 "COACH BONDS IN DEPTH", 2026-11-28): "Bond" = the level, the points to the next
			-- one, what it gave and what comes next; "Stance" = Coach Sumo's sumo deadlift (from bond level
			-- CoachingConfig.Sumo.Level). Text only (no takes for these yet). Returns false when the dialogue closed.
			local function bondTalk(choice: string): boolean
				-- THE BOND (GAME_DESIGN §40.5 "COACH BONDS IN DEPTH"): the level, the points to the next one, what it
				-- gave and what comes next; text only (no takes for these yet).
				local ok, view = pcall(function()
					return coachingRemotes.get:InvokeServer()
				end)
				local bonds = if ok and typeof(view) == "table" and typeof(view.bonds) == "table" then view.bonds else nil
				local mine = bonds and bonds[liftName]
				local record = if ok and typeof(view) == "table" and typeof(view.coaches) == "table" then view.coaches[liftName] else nil
				local bond = CoachingConfig.Bond
				if typeof(mine) ~= "table" or typeof(record) ~= "table" then
					say("Give me a second... ask me again.")
				elseif choice == "Bond" then
					local level = mine.level
					local into = mine.points - level * bond.PointsPerLevel
					local gains = string.format("%.1f", level * bond.GainsPerLevel * 100)
					local technique = string.format("%.1f", level * bond.TechniquePerLevel * 100)
					local liftWord = string.lower(liftName)
					if record.stage ~= "hired" and mine.points <= 0 then
						say("We don't have a bond yet. Hire me, then go 3 for 3 on " .. liftWord .. " at meets with me in your corner.")
					elseif level >= bond.MaxLevel then
						say(string.format("Bond level %d. That's as far as it goes, kid. You gain %s%% more %s Competition Number, and your %s is %s%% easier at meets when I'm in your corner.",
							level, gains, liftWord, liftWord, technique))
					else
						-- The next thing that isn't just more gains.
						local nextThing = "an even bigger bonus"
						for check = level + 1, bond.MaxLevel do
							if bond.TitleLevels[check] then
								nextThing = string.format("a new title at level %d", check)
								break
							elseif liftName == CoachingConfig.Sumo.Coach and check == CoachingConfig.Sumo.Level then
								nextThing = string.format("the SUMO deadlift at level %d", check)
								break
							elseif check == bond.SingletLevel then
								nextThing = string.format("my singlet at level %d", check)
								break
							end
						end
						say(string.format("Bond level %d, %d of %d to the next. Right now you gain %s%% more %s Competition Number, and your %s is %s%% easier at meets when I'm your coach. Next big one: %s. Every meet you go 3 for 3 on %s with me is a level, and my daily job is half of one.",
							level, into, bond.PointsPerLevel, gains, liftWord, liftWord, technique, nextThing, liftWord))
					end
				else
					-- The deadlift stance (sumo needs Coach Sumo's bond level CoachingConfig.Sumo.Level).
					local style = if typeof(view) == "table" and view.deadliftStyle == "Sumo" then "Sumo" else "Conventional"
					if mine.level < CoachingConfig.Sumo.Level then
						say(string.format("Sumo? Get our bond to level %d first. You're at %d.", CoachingConfig.Sumo.Level, mine.level))
					else
						say(string.format("You pull %s right now. Sumo makes the pull easier and the lockout harder. Your call.",
							if style == "Sumo" then "sumo" else "conventional"))
						local pick = ask({
							{ text = if style == "Sumo" then "Go back to conventional" else "Pull sumo", value = "Switch" },
							{ text = "Keep it.", value = "Keep" },
						})
						if pick == nil then
							return false
						elseif pick == "Switch" then
							local want = if style == "Sumo" then "Conventional" else "Sumo"
							local done, set = pcall(function()
								return coachingRemotes.deadliftStyle:InvokeServer(want)
							end)
							if done and set then
								say(if want == "Sumo" then "Wide stance, knees out, chest up. Let's go." else "Back to conventional. Your call.")
							else
								say("Give me a second... ask me again.")
							end
						end
					end
				end
				return true
			end
			say("What do you need?", { "D1" })
			do
				local choice = ask({
					{ text = "Can you coach me?", value = "Coach" },
					{ text = "Got a " .. string.lower(liftName) .. " quest for me?", value = "Quest" },
					{ text = "Bye.", value = "Bye" },
				})
				if choice == nil or choice == "Bye" then
					return
				elseif choice == "Coach" then
					-- Getting coached (§40.5): where the player stands with this coach decides what he says.
					local ok, view = pcall(function()
						return coachingRemotes.get:InvokeServer()
					end)
					local record = if ok and typeof(view) == "table" and typeof(view.coaches) == "table" then view.coaches[liftName] else nil
					local liftWord = string.lower(liftName)
					local plural = QuestConfig.Plural[liftName] or liftName
					local cnPercent = math.floor(CoachingConfig.Trial1.PercentOfCn * 100 + 0.5)
					local thirdPercent = math.floor(CoachingConfig.Trial2.ThirdAtLeast * 100 + 0.5)
					local trial1Line = string.format("%d good %s in a row at %d%% of your Competition Number, in your Mock Meet room. One miss and you pay again.",
						CoachingConfig.Trial1.Lifts, plural, cnPercent)
					-- The takes say the numbers as words: a line is only said out loud while the config still matches
					-- them (change a price or a trial and remake those lines: art/sounds/coach_voices.json).
					local priceSpoken = CoachingConfig.Price == 28000 -- (the takes say "twenty-eight thousand": silent since 2026-12-24)
					local trial1Spoken = CoachingConfig.Trial1.Lifts == 10 and cnPercent == 100
					local trial2Spoken = thirdPercent == 105 and CoachingConfig.Trial2.TopPlacesWithPlayers == 3
					local function goToTrial(): boolean
						local went, problem = false, "Try again in a moment."
						pcall(function()
							went, problem = coachingRemotes.trial:InvokeServer(liftName)
						end)
						if went then
							return true
						end
						say(if typeof(problem) == "string" then problem else "Try again in a moment.")
						return false
					end
					if typeof(record) ~= "table" then
						say("Give me a second... ask me again.")
					elseif record.stage == "none" then
						say(string.format("It's gonna cost you... %s coins. Then you prove yourself to me.",
							CoinConfig.format(CoachingConfig.Price)), if priceSpoken then { "D2" } else nil)
						local pay = ask({
							{ text = string.format("Pay %s coins", CoinConfig.format(CoachingConfig.Price)), value = "Pay" },
							{ text = "Not now.", value = "No" },
						})
						if pay == nil then
							return
						elseif pay == "Pay" then
							local paid, outcome = pcall(function()
								return coachingRemotes.hire:InvokeServer(liftName)
							end)
							if paid and outcome == "Paid" then
								say("I don't want you to waste your money or your time. Show me what you got: " .. trial1Line,
									if trial1Spoken then { "C1", "D3" } else { "C1" })
								local go = ask({ { text = "Let's go.", value = "Go" }, { text = "Later.", value = "Later" } })
								if go == nil then
									return
								elseif go == "Go" and goToTrial() then
									return
								end
							elseif paid and outcome == "NotEnough" then
								say("Come back when you've got the coins. Meets pay well.", { "D4" })
							else
								say("Give me a second... ask me again.")
							end
						end
					elseif record.stage == "trial1" then
						say("You paid. Now show me: " .. trial1Line, if trial1Spoken then { "D5", "D3" } else { "D5" })
						local go = ask({ { text = "Let's go.", value = "Go" }, { text = "Later.", value = "Later" } })
						if go == nil then
							return
						elseif go == "Go" and goToTrial() then
							return
						end
					elseif record.stage == "trial2" then
						say(string.format("Now prove it where it counts, at a real meet: go 3 for 3 on %s, your third at %d%% of your Competition Number or more, and place top %d. If it's only computer lifters, beat them all.",
							liftWord, thirdPercent, CoachingConfig.Trial2.TopPlacesWithPlayers), if trial2Spoken then { "D6" } else nil)
					elseif record.stage == "hired" and typeof(view) == "table" and view.active == liftName then
						say("I'm your coach. Let's go win some meets.", { "D7" })
						local options = { { text = "How's our bond?", value = "Bond" } }
						if liftName == CoachingConfig.Sumo.Coach then
							table.insert(options, { text = "Deadlift stance", value = "Stance" })
						end
						table.insert(options, { text = "Back.", value = "Back" })
						local more = ask(options)
						if more == nil then
							return
						elseif (more == "Bond" or more == "Stance") and not bondTalk(more) then
							return
						end
					elseif record.stage == "hired" then
						say("Want me back in your corner?", { "D8" })
						local back = ask({ { text = "Be my coach.", value = "Active" }, { text = "How's our bond?", value = "Bond" },
							{ text = "Not now.", value = "No" } })
						if back == nil then
							return
						elseif back == "Bond" then
							if not bondTalk("Bond") then
								return
							end
						elseif back == "Active" then
							local done, newView = pcall(function()
								return coachingRemotes.setActive:InvokeServer(liftName)
							end)
							if done and typeof(newView) == "table" and newView.active == liftName then
								say("Good. Let's get to work.", { "D9" })
							else
								say("Give me a second... ask me again.")
							end
						end
					end
				elseif choice == "Quest" then
					-- Asking for it takes it: the quest goes on the tracker (QuestService checks the lift).
					local ok, quests = pcall(function()
						return remotes.take:InvokeServer(liftName)
					end)
					if ok and typeof(quests) == "table" then
						QuestTracker.show(quests)
					end
					local mineToday = if ok and typeof(quests) == "table" then quests[liftName] else nil
					local plural = QuestConfig.Plural[liftName] or liftName
					if typeof(mineToday) ~= "table" then
						say("Give me a second... ask me again.")
					elseif mineToday.done then
						say("You did my work for today. Rest up and come back tomorrow.", { "D10" })
					else
						-- (the take says "two": only while the quest asks for QuestConfig.GoodLiftsNeeded = 2)
						say(string.format("Make %d good %s in a meet today and I'll make it worth your while. So far: %d of %d.",
							mineToday.needed, plural, mineToday.goodLifts, mineToday.needed),
							if mineToday.needed == 2 then { "D11" } else nil)
					end
				end
			end
		end)
	end

	ProximityPromptService.PromptTriggered:Connect(function(prompt, triggeredBy)
		if triggeredBy == player and prompt:HasTag(PROMPT_TAG) then
			task.spawn(talk, prompt)
		end
	end)

	-- After a meet: each quest it moved, as a line at the top of the screen.
	local Announcer = require(script.Parent.Parent:WaitForChild("Meet"):WaitForChild("GymRecordAnnouncer"))
	-- Coaching news (a trial 2 passed), the same way.
	coachingRemotes.news.OnClientEvent:Connect(function(lines: any)
		if typeof(lines) ~= "table" then
			return
		end
		for _, line in ipairs(lines) do
			if typeof(line) == "string" then
				Announcer.note(line)
			end
		end
	end)
	remotes.news.OnClientEvent:Connect(function(lines: any)
		if typeof(lines) ~= "table" then
			return
		end
		for _, line in ipairs(lines) do
			if typeof(line) == "string" then
				Announcer.note(line)
			end
		end
	end)
end

return CoachDialogue
