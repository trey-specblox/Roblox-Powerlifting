--!strict
--[[
	MeetPicker
	Client / Meet

	The MEET picker (GAME_DESIGN §46, user 2026-12-11): the big MEET button in the middle of the bottom bar opens this
	full screen. It copies the user's reference (References/Meet Joining UI/Picker_layout_reference.webp) and NOT the
	old boxy navy panels (user: "I dont want the basic boxy style that you keep reusing"):

		- a dark violet screen over the blurred game, the title and a one-line subtitle at the top, a red X to close;
		- a section per meet level: its title and subtitle and one big ART card (the user's own pictures in a glowing
		  rounded frame) with the level's one number as a chip on its bottom edge: the State ladder points, the next State
		  meet, the next Nationals (user 2026-12-12: no side cards, "just have ladder points on the screen");
		- Worlds and Sheffield as two locked half cards at the bottom ("AFTER RELEASE").

	What the cards do (the server checks every one of them again):
		Local & Regional  to the Local meet venue (TeleportRemotes "LocalMeet")
		State             to the State arena (TeleportRemotes "StateArena")
		Nationals         joins or leaves the Nationals queue (NationalsRemotes signUp: the server toggles it)

	While a player is in the Nationals queue a small banner stays at the top of the screen with the countdown and a
	LEAVE button (its own screen, "NationalsQueue": it hides on a lifter's turn and during lifts, MenuKeys).

	Display and asking only: LocalMeetController hands it the lobby and the Nationals view as they arrive.
]]

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local MeetPickerConfig = require(Shared:WaitForChild("Config"):WaitForChild("MeetPickerConfig"))
local MeetSoundConfig = require(Shared:WaitForChild("Config"):WaitForChild("MeetSoundConfig"))
local MeetLevelConfig = require(Shared:WaitForChild("Config"):WaitForChild("MeetLevelConfig"))
local LocalMeetRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("LocalMeetRemotes"))
local NationalsRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("NationalsRemotes"))
local TeleportRemotes = require(Shared:WaitForChild("World"):WaitForChild("TeleportRemotes"))
local ArrivalView = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("ArrivalView"))

local UIFolder = script.Parent.Parent:WaitForChild("UI")
local Gamepad = require(UIFolder:WaitForChild("Gamepad"))
local UIStyle = require(UIFolder:WaitForChild("UIStyle"))
local UIFancy = require(UIFolder:WaitForChild("UIFancy"))
local HudBar = require(UIFolder:WaitForChild("HudBar"))
local UIScreen = require(UIFolder:WaitForChild("UIScreen"))
local PromptController = require(UIFolder:WaitForChild("PromptController"))

local make = UIFancy.make

local MeetPicker = {}

-- The page is drawn at this size and scaled to the screen.
local DESIGN_W = 1100
local HEADER_H = 112
local CARDS_Y = 0
-- (one wide art card per level: the side progress cards came out, user 2026-12-12 "We dont need these parts"; the one
-- number that matters sits on the card as a chip)
-- Each card has the pictures' own shape (16:9) so a picture is never cut or zoomed (user 2026-12-12: the wide boxes
-- "stretching out kind of makes it look weird"), centred on the page; the after-release pair share one row.
local ART_W = 820
local CARD_H = math.floor((ART_W - 8) * 9 / 16 + 8)
local ART_X = (DESIGN_W - ART_W) // 2
local SECTION_GAP = 30
local HALF_W = (ART_W - 20) // 2
local HALF_H = math.floor((HALF_W - 8) * 9 / 16 + 8)

-- The reference's colours: deep violet screen, a pale lavender frame with a violet glow round the art.
local SCREEN_TOP = Color3.fromRGB(44, 30, 78)
local SCREEN_BOTTOM = Color3.fromRGB(16, 12, 32)
local FRAME = Color3.fromRGB(214, 206, 246)
local FRAME_GLOW = Color3.fromRGB(150, 108, 255)
local WHITE = Color3.fromRGB(250, 250, 252)
local MUTED = Color3.fromRGB(196, 190, 218)
local INK = Color3.fromRGB(10, 8, 18)
local GREEN = Color3.fromRGB(70, 200, 110)
local CHIP_DARK = Color3.fromRGB(24, 20, 40)
local GREEN_DARK = Color3.fromRGB(26, 124, 58)
local RED = Color3.fromRGB(226, 58, 58)
local RED_DARK = Color3.fromRGB(140, 22, 26)

local HEAVY = UIStyle.font(Enum.FontWeight.Heavy, false)
local BOLD = UIStyle.font(Enum.FontWeight.Bold, false)
local MEDIUM = UIStyle.font(Enum.FontWeight.Medium, false)

local BACKDROP_REST = 0.18

export type Picker = {
	open: (at: string?) -> (), -- `at`: "Nationals" opens it at that card
	close: () -> (),
	toggle: () -> (),
	isOpen: () -> boolean,
	setLobby: (lobby: LocalMeetRemotes.LobbyState?) -> (),
	setNationals: (view: NationalsRemotes.View?) -> (),
}

local function tween(target: Instance, seconds: number, goal: { [string]: any }, style: Enum.EasingStyle?, delay: number?)
	TweenService:Create(target, TweenInfo.new(seconds, style or Enum.EasingStyle.Quart, Enum.EasingDirection.Out, 0, false,
		delay or 0), goal):Play()
end

local function clock(seconds: number): string
	local whole = math.max(0, math.ceil(seconds))
	if whole >= 3600 then
		return string.format("%d:%02d:%02d", whole // 3600, (whole % 3600) // 60, whole % 60)
	end
	return string.format("%d:%02d", whole // 60, whole % 60)
end

-- (a phone draws the menu at two fifths: its small lines came out about 8 points high, Studio 2026-12-28)
local PHONE = UIStyle.isTouchOnly()
local function text(parent: Instance, name: string, position: UDim2, size: UDim2, textSize: number, colour: Color3, font: Font,
	stroke: number?): TextLabel
	textSize = if PHONE and textSize <= 24 then math.min(math.floor(textSize * 1.25), 28) else textSize
	local label = make("TextLabel", { Name = name, BackgroundTransparency = 1, Position = position, Size = size, FontFace = font,
		TextSize = textSize, TextColor3 = colour, Text = "", TextWrapped = true, Parent = parent })
	if stroke and stroke > 0 then
		UIFancy.outline(label, stroke, INK)
	end
	return label
end

-- A small rounded chip on an art card's bottom edge ("1-8 LIFTERS", "REGIONAL NOW").
local function chip(parent: Instance, name: string, position: UDim2, anchorX: number, words: string, fill: Color3,
	textColour: Color3): (Frame, TextLabel)
	local holder = make("Frame", { Name = name, AnchorPoint = Vector2.new(anchorX, 1), Position = position,
		Size = UDim2.fromOffset(0, 40), AutomaticSize = Enum.AutomaticSize.X, BackgroundColor3 = fill, BackgroundTransparency = 0.08,
		BorderSizePixel = 0, ZIndex = 4, Parent = parent })
	UIFancy.corner(holder, UDim.new(0, 12))
	UIFancy.outline(holder, 2, INK, 0.2)
	make("UIPadding", { PaddingLeft = UDim.new(0, 13), PaddingRight = UDim.new(0, 13), Parent = holder })
	local label = make("TextLabel", { Name = "Text", BackgroundTransparency = 1, Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X, FontFace = HEAVY, TextSize = if PHONE then 23 else 21, TextColor3 = textColour, Text = words, ZIndex = 5,
		Parent = holder })
	if textColour ~= INK then -- (dark words with a dark outline run together)
		UIFancy.outline(label, 1.5, INK, 0.3)
	end
	return holder, label
end

type ArtCard = {
	button: TextButton,
	frame: Frame,
	picture: ImageLabel,
	glow: UIShadow?,
	chips: Frame,
	action: Frame,
	actionText: TextLabel,
	scale: UIScale,
}

-- The big picture card: the user's art in a pale glowing rounded frame; the whole card is the button.
-- The pictures are 1280 x 720; a card shows the band at `focus` (0 = the top of the picture, 0.5 = its middle) so a
-- lifter's head is never cut off (Studio 2026-12-12: the Local card cut the top of his head).
local ART_SIZE = Vector2.new(1280, 720)
local function artCard(parent: Instance, name: string, position: UDim2, size: Vector2, image: string, locked: boolean,
	focus: number, onPress: () -> ()): ArtCard
	local button = make("TextButton", { Name = name, BackgroundTransparency = 1, Position = position,
		Size = UDim2.fromOffset(size.X, size.Y), Text = "", AutoButtonColor = false, Parent = parent })
	local scale = make("UIScale", { Parent = button })
	local frame = make("Frame", { Name = "Frame", BackgroundColor3 = Color3.fromRGB(34, 28, 60), BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1), Parent = button })
	UIFancy.corner(frame, UDim.new(0, 24))
	local edge = make("UIStroke", { Thickness = 5, Color = WHITE, Parent = frame })
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(FRAME, Color3.fromRGB(150, 140, 200)), Parent = edge })
	local glow = nil
	if not locked then
		glow = make("UIShadow", { Name = "Glow", Color = FRAME_GLOW, Offset = UDim2.fromOffset(0, 0), BlurRadius = UDim.new(0, 28),
			Transparency = 0.45, Parent = frame })
	end
	local aspect = (size.X - 8) / (size.Y - 8)
	local rectSize, rectOffset
	if aspect >= ART_SIZE.X / ART_SIZE.Y then
		rectSize = Vector2.new(ART_SIZE.X, ART_SIZE.X / aspect)
		rectOffset = Vector2.new(0, (ART_SIZE.Y - rectSize.Y) * focus)
	else
		rectSize = Vector2.new(ART_SIZE.Y * aspect, ART_SIZE.Y)
		rectOffset = Vector2.new((ART_SIZE.X - rectSize.X) * 0.5, 0)
	end
	local picture = make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Image = image,
		ScaleType = Enum.ScaleType.Stretch, ImageRectSize = rectSize, ImageRectOffset = rectOffset, Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 1, -8), ZIndex = 2,
		ImageColor3 = if locked then Color3.fromRGB(96, 92, 112) else WHITE, Parent = frame })
	UIFancy.corner(picture, UDim.new(0, 20))
	-- a soft shade along the bottom so the chips read on any picture
	local shade = make("Frame", { Name = "Shade", BackgroundColor3 = Color3.new(0, 0, 0), BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0.62), ZIndex = 3,
		Parent = picture })
	UIFancy.corner(shade, UDim.new(0, 20))
	make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(1, 0.15), Parent = shade })
	-- chips on the bottom left, the action on the bottom right
	local chips = make("Frame", { Name = "Chips", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.new(0, 18, 1, -16), Size = UDim2.new(1, -190, 0, 40), ZIndex = 4, Parent = frame })
	make("UIListLayout", { FillDirection = Enum.FillDirection.Horizontal, Padding = UDim.new(0, 10),
		VerticalAlignment = Enum.VerticalAlignment.Bottom, SortOrder = Enum.SortOrder.LayoutOrder, Parent = chips })
	local action, actionText = chip(frame, "Action", UDim2.new(1, -18, 1, -16), 1, if locked then "AFTER RELEASE" else "ENTER",
		if locked then Color3.fromRGB(60, 56, 80) else GREEN, WHITE)
	if not locked then
		make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(120, 236, 150), Color3.new(1, 1, 1)),
			Parent = action })
	end
	button.MouseEnter:Connect(function()
		if locked then
			return
		end
		tween(scale, 0.15, { Scale = 1.02 }, Enum.EasingStyle.Back)
		if glow then
			tween(glow, 0.15, { Transparency = 0.15 })
		end
	end)
	button.MouseLeave:Connect(function()
		tween(scale, 0.15, { Scale = 1 })
		if glow then
			tween(glow, 0.15, { Transparency = 0.45 })
		end
	end)
	button.Activated:Connect(function()
		if locked then
			return
		end
		scale.Scale = 0.97
		tween(scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
		onPress()
	end)
	return { button = button, frame = frame, picture = picture, glow = glow, chips = chips, action = action, actionText = actionText,
		scale = scale }
end

--[[
	The level's name and its one line, written INSIDE the picture's frame (user 2026-12-12: "instead of the text on top
	of the photo it is on the photo ... like inside the photo box"), on the bottom left over the dark shade, just above
	the chips: every lifter's face is in the top half of the art, so the words never cover one. Outlined so they read
	on any art; a long name shrinks to one line.
]]
local function headline(card: ArtCard, title: string, subtitle: string, small: boolean)
	local words = make("Frame", { Name = "Headline", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0, 1),
		Position = if small then UDim2.new(0, 20, 1, -14) else UDim2.new(0, 22, 1, -(16 + 40 + 10)),
		Size = UDim2.new(if small then 0.56 else 0.66, -22, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, ZIndex = 5,
		Parent = card.frame })
	make("UIListLayout", { FillDirection = Enum.FillDirection.Vertical, SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 2), Parent = words })
	local big = text(words, "Title", UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, if small then 34 else 46), if small then 32 else 44,
		WHITE, HEAVY, 3)
	big.TextXAlignment = Enum.TextXAlignment.Left
	big.Text = title
	big.ZIndex = 5
	big.LayoutOrder = 1
	big.TextWrapped = false
	big.TextScaled = true
	make("UITextSizeConstraint", { MaxTextSize = if small then 32 else 44, Parent = big })
	local line = text(words, "Subtitle", UDim2.fromOffset(0, 0), UDim2.new(1, 0, 0, 0), if small then 17 else 20,
		Color3.fromRGB(238, 234, 248), BOLD, 2)
	line.AutomaticSize = Enum.AutomaticSize.Y
	line.TextXAlignment = Enum.TextXAlignment.Left
	line.Text = subtitle
	line.ZIndex = 5
	line.LayoutOrder = 2
end

function MeetPicker.build(): Picker
	local player = Players.LocalPlayer
	local teleport = TeleportRemotes.waitForClient(ReplicatedStorage)
	local nationalsRemotes = NationalsRemotes.waitForClient(ReplicatedStorage)

	local lobby: LocalMeetRemotes.LobbyState? = nil
	local nationals: NationalsRemotes.View? = nil

	local gui = make("ScreenGui", { Name = "MeetPicker", ResetOnSpawn = false, IgnoreGuiInset = true,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 30, Enabled = true })
	local function sound(cueName: string, volume: number): Sound?
		local cue = MeetSoundConfig.Cues[cueName]
		return if cue then make("Sound", { Name = cueName, SoundId = cue.id, Volume = volume, Parent = gui }) else nil
	end
	local openSound = sound("ChalkClap", 0.5)
	local pickSound = sound("BarRack", 0.4)
	local function play(s: Sound?)
		if s then
			SoundService:PlayLocalSound(s)
		end
	end

	-- ---------------------------------------------------------------- the screen
	local screen = make("Frame", { Name = "Screen", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Visible = false,
		Parent = gui })
	local backdrop = make("TextButton", { Name = "Backdrop", Text = "", AutoButtonColor = false, Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = WHITE, BackgroundTransparency = 1, BorderSizePixel = 0, Parent = screen })
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(SCREEN_TOP, SCREEN_BOTTOM), Parent = backdrop })
	UIStyle.toTheGlass(backdrop)

	-- the header band: title, subtitle, the red X
	local header = make("Frame", { Name = "Header", BackgroundColor3 = Color3.fromRGB(14, 10, 26), BackgroundTransparency = 0.25,
		BorderSizePixel = 0, AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0),
		-- (past the edges, so on a phone the band reaches the glass like the backdrop, UIStyle.toTheGlass)
		Size = UDim2.new(1, 320, 0, HEADER_H), ZIndex = 5, Parent = screen })
	make("Frame", { Name = "Line", BackgroundColor3 = Color3.fromRGB(90, 76, 140), BackgroundTransparency = 0.4, BorderSizePixel = 0,
		AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.new(1, 0, 0, 2), ZIndex = 5, Parent = header })
	-- (its words and the X are laid out at design size in a centred frame that scales with the screen)
	local headerInner = make("Frame", { Name = "Inner", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(DESIGN_W + 80, HEADER_H), ZIndex = 5, Parent = header })
	local headerScale = make("UIScale", { Parent = headerInner })
	local titleText = text(headerInner, "Title", UDim2.new(0, 0, 0, 14), UDim2.new(1, 0, 0, 52), 46, WHITE, HEAVY, 0)
	titleText.Text = MeetPickerConfig.Title
	titleText.ZIndex = 6
	local subtitleText = text(headerInner, "Subtitle", UDim2.new(0, 0, 0, 66), UDim2.new(1, 0, 0, 30), 24, MUTED, BOLD, 0)
	subtitleText.Text = MeetPickerConfig.Subtitle
	subtitleText.ZIndex = 6
	local status = text(headerInner, "Status", UDim2.new(0, 0, 1, 8), UDim2.new(1, 0, 0, 30), 24, Color3.fromRGB(255, 214, 90), BOLD, 2)
	status.ZIndex = 6
	status.Visible = false

	local closeButton = make("TextButton", { Name = "Close", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, 0, 0, 56),
		Size = UDim2.fromOffset(92, 64), BackgroundColor3 = WHITE, BorderSizePixel = 0, Text = "", AutoButtonColor = false,
		ZIndex = 6, Parent = headerInner })
	UIFancy.corner(closeButton, UDim.new(0, 18))
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(RED, RED_DARK), Parent = closeButton })
	make("UIStroke", { Thickness = 3, Color = Color3.fromRGB(60, 8, 10), Parent = closeButton })
	local closeShine = make("Frame", { Name = "Shine", BackgroundColor3 = WHITE, BorderSizePixel = 0, Position = UDim2.fromOffset(5, 4),
		Size = UDim2.new(1, -10, 0.45, 0), ZIndex = 6, Parent = closeButton })
	UIFancy.corner(closeShine, UDim.new(0, 14))
	make("UIGradient", { Rotation = 90, Transparency = NumberSequence.new(0.55, 1), Parent = closeShine })
	local closeX = text(closeButton, "X", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 44, WHITE, HEAVY, 2)
	closeX.Text = "X"
	closeX.ZIndex = 7
	local closeScale = make("UIScale", { Parent = closeButton })

	-- the page: centred, scaled to the screen's width, scrolling
	local content = make("Frame", { Name = "Content", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, HEADER_H), Size = UDim2.fromOffset(DESIGN_W + 80, 600), Parent = screen })
	local contentScale = make("UIScale", { Parent = content })
	local scroller = make("ScrollingFrame", { Name = "Page", BackgroundTransparency = 1, BorderSizePixel = 0,
		Size = UDim2.fromScale(1, 1), ScrollingDirection = Enum.ScrollingDirection.Y, ScrollBarThickness = 6,
		ScrollBarImageColor3 = FRAME, ElasticBehavior = Enum.ElasticBehavior.Never, Parent = content })
	local page = make("Frame", { Name = "Inner", BackgroundTransparency = 1, Position = UDim2.fromOffset(40, 0),
		Size = UDim2.fromOffset(DESIGN_W, 10), Parent = scroller })

	-- ---------------------------------------------------------------- the sections
	local y = 40
	local sectionFrames: { Frame } = {}
	local function section(info: MeetPickerConfig.Section, height: number): Frame
		-- (just the card: its name and line are written on the picture, headline)
		local holder = make("Frame", { Name = info.id, BackgroundTransparency = 1, Position = UDim2.fromOffset(0, y),
			Size = UDim2.fromOffset(DESIGN_W, CARDS_Y + height), Parent = page })
		y += CARDS_Y + height + SECTION_GAP
		table.insert(sectionFrames, holder)
		return holder
	end
	local sectionInfo: { [string]: MeetPickerConfig.Section } = {}
	for _, info in ipairs(MeetPickerConfig.Sections) do
		sectionInfo[info.id] = info
	end

	-- a message under the header for a few seconds ("You are lifting in this meet. Press LEAVE first.")
	local statusToken = 0
	local function say(message: string?)
		statusToken += 1
		local mine = statusToken
		status.Text = message or ""
		status.Visible = message ~= nil and message ~= ""
		if status.Visible then
			task.delay(4, function()
				if statusToken == mine then
					status.Visible = false
				end
			end)
		end
	end

	local close: () -> ()
	local pressedAt = -math.huge
	local function goTo(destinationId: string)
		if os.clock() - pressedAt < MeetPickerConfig.PressCooldownSeconds then
			return
		end
		pressedAt = os.clock()
		play(pickSound)
		local ok, went, message = pcall(function()
			return ArrivalView.ask(teleport, destinationId)
		end)
		if ok and went == true then
			close()
		else
			say(if ok and typeof(message) == "string" then message else "Can't go there right now.")
		end
	end

	-- The entry requirement in the picture's bottom row, after its number (Studio 2026-12-12: on the top right it covered
	-- the Nationals lifter's face): green with "MET" once this player meets it.
	local function requirement(card: ArtCard, words: string, met: boolean): (Frame, TextLabel)
		local holder, label = chip(card.chips, "Requirement", UDim2.fromScale(0, 1), 0, words,
			if met then GREEN_DARK else CHIP_DARK, WHITE)
		holder.LayoutOrder = 3
		return holder, label
	end
	local function setRequirement(holder: Frame, label: TextLabel, words: string, met: boolean)
		label.Text = if met then words .. "  ·  MET" else words
		holder.BackgroundColor3 = if met then GREEN_DARK else CHIP_DARK
	end

	-- Local & Regional
	local localHolder = section(sectionInfo.LocalRegional, CARD_H)
	local localArt = artCard(localHolder, "Art", UDim2.fromOffset(ART_X, CARDS_Y), Vector2.new(ART_W, CARD_H),
		MeetPickerConfig.Art.LocalRegional, false, 0, function()
			goTo("LocalMeet")
		end)
	headline(localArt, sectionInfo.LocalRegional.title, sectionInfo.LocalRegional.subtitle, false)
	local _, ladderText = chip(localArt.chips, "Ladder", UDim2.fromScale(0, 1), 0, "STATE POINTS", CHIP_DARK, WHITE)
	-- Each level's entry requirement on its card's top edge (user 2026-12-12: "have the requirement noted"), green once met.
	requirement(localArt, "OPEN TO EVERYONE", true)
	local regionalChip = chip(localArt.chips, "Regional", UDim2.fromScale(0, 1), 0, "REGIONAL x2", Color3.fromRGB(250, 196, 40), INK)
	regionalChip.LayoutOrder = 2

	-- State
	local stateHolder = section(sectionInfo.State, CARD_H)
	local stateArt = artCard(stateHolder, "Art", UDim2.fromOffset(ART_X, CARDS_Y), Vector2.new(ART_W, CARD_H),
		MeetPickerConfig.Art.State, false, 0, function()
			goTo("StateArena")
		end)
	headline(stateArt, sectionInfo.State.title, sectionInfo.State.subtitle, false)
	local _, stateText = chip(stateArt.chips, "Next", UDim2.fromScale(0, 1), 0, "NEXT", CHIP_DARK, WHITE)
	local stateNeed, stateNeedText = requirement(stateArt, "REQUIRES STATE POINTS", false)

	-- Nationals
	local nationalsHolder = section(sectionInfo.Nationals, CARD_H)
	local nationalsArt: ArtCard
	nationalsArt = artCard(nationalsHolder, "Art", UDim2.fromOffset(ART_X, CARDS_Y), Vector2.new(ART_W, CARD_H),
		MeetPickerConfig.Art.Nationals, false, 0.1, function()
			if os.clock() - pressedAt < MeetPickerConfig.PressCooldownSeconds then
				return
			end
			pressedAt = os.clock()
			local view = nationals
			if view == nil then
				return
			end
			if view.signedUp then
				play(pickSound)
				nationalsRemotes.signUp:FireServer() -- (pressed again it takes the name off; "leave" leaves the hall)
			elseif not view.qualified then
				say(view.why or "Earn a Nationals spot at State first.")
			else
				play(pickSound)
				nationalsRemotes.signUp:FireServer()
			end
		end)
	headline(nationalsArt, sectionInfo.Nationals.title, sectionInfo.Nationals.subtitle, false)
	local _, nationalsText = chip(nationalsArt.chips, "Next", UDim2.fromScale(0, 1), 0, "NEXT", CHIP_DARK, WHITE)
	local nationalsNeed, nationalsNeedText = requirement(nationalsArt, string.format("REQUIRES %d STATE TOP-%d FINISHES",
		MeetLevelConfig.Nationals.PlacingsTarget, MeetLevelConfig.Nationals.TopPlaces), false)

	-- After release: two locked half cards
	local laterHolder = section(sectionInfo.Later, HALF_H)
	local worldsCard = artCard(laterHolder, "Worlds", UDim2.fromOffset(ART_X, CARDS_Y), Vector2.new(HALF_W, HALF_H),
		MeetPickerConfig.Art.Worlds, true, 0.3, function() end)
	local sheffieldCard = artCard(laterHolder, "Sheffield", UDim2.fromOffset(ART_X + HALF_W + 20, CARDS_Y), Vector2.new(HALF_W, HALF_H),
		MeetPickerConfig.Art.Sheffield, true, 0.3, function() end)
	headline(worldsCard, "Worlds", "The world stage.", true)
	headline(sheffieldCard, "Sheffield", "The biggest meet of all.", true)
	local pageHeight = y
	page.Size = UDim2.fromOffset(DESIGN_W, pageHeight)
	scroller.CanvasSize = UDim2.fromOffset(0, pageHeight)

	-- ---------------------------------------------------------------- filling in the numbers
	local function drawLocal()
		local state = lobby
		local ladder = state and state.ladder
		ladderText.Text = if ladder == nil then "STATE POINTS ..."
			elseif ladder.qualified then "STATE READY"
			else string.format("STATE POINTS %d / %d", ladder.points, ladder.target)
		-- (State's entry: this player's own target, 10 for a first State, else 25)
		setRequirement(stateNeed, stateNeedText, if ladder then string.format("REQUIRES %d STATE POINTS", ladder.target)
			else "REQUIRES STATE POINTS", ladder ~= nil and ladder.qualified)
		local regional = false
		if state and state.zones then
			-- (the Local meet room's join zones: one may be Regional this round, GAME_DESIGN §46)
			for _, zone in ipairs(state.zones) do
				if zone.potMultiplier > 1 then
					regional = true
				end
			end
		else
			for _, meet in ipairs(if state then state.meets else {}) do
				if not meet.state and meet.potMultiplier > 1 then
					regional = true
				end
			end
		end
		regionalChip.Visible = regional
	end

	local function drawState(t: number)
		local row: LocalMeetRemotes.MeetRow? = nil
		for _, meet in ipairs(if lobby then (lobby :: LocalMeetRemotes.LobbyState).meets else {}) do
			if meet.state then
				row = meet
			end
		end
		if row == nil then
			stateText.Text = "CLOSED"
			return
		end
		stateText.Text = if row.running then "LIFTING NOW" else "NEXT " .. clock(row.nextStartAt - t)
		stateArt.actionText.Text = if row.running then "WATCH" else "ENTER"
	end

	local function drawNationals(t: number)
		local view = nationals
		if view == nil or not view.shown then
			nationalsText.Text = "NEXT ..."
			nationalsArt.actionText.Text = "QUEUE"
			return
		end
		nationalsText.Text = if view.status then string.upper(view.status) else "NEXT " .. clock(view.nextStartAt - t)
		setRequirement(nationalsNeed, nationalsNeedText, string.format("REQUIRES %d STATE TOP-%d FINISHES",
			MeetLevelConfig.Nationals.PlacingsTarget, MeetLevelConfig.Nationals.TopPlaces), view.qualified)
		local action = nationalsArt.action
		if view.signedUp then
			nationalsArt.actionText.Text = "IN QUEUE  ·  LEAVE"
			action.BackgroundColor3 = RED
		elseif view.qualified then
			nationalsArt.actionText.Text = "QUEUE"
			action.BackgroundColor3 = GREEN
		else
			nationalsArt.actionText.Text = "QUALIFY FIRST"
			action.BackgroundColor3 = Color3.fromRGB(70, 66, 96)
		end
	end

	local function drawAll()
		local t = Workspace:GetServerTimeNow()
		drawLocal()
		drawState(t)
		drawNationals(t)
	end

	-- ---------------------------------------------------------------- fitting the screen
	local function fitScreen()
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		local view = camera.ViewportSize
		local scale = math.clamp(math.min(view.X / (DESIGN_W + 120), view.Y / 760), 0.3, 1.15)
		contentScale.Scale = scale
		headerScale.Scale = math.clamp(scale, 0.55, 1)
		header.Size = UDim2.new(1, 320, 0, HEADER_H * headerScale.Scale)
		content.Position = UDim2.new(0.5, 0, 0, HEADER_H * headerScale.Scale)
		content.Size = UDim2.fromOffset(DESIGN_W + 80, math.max(100, (view.Y - HEADER_H * headerScale.Scale) / scale))
	end
	local camera = Workspace.CurrentCamera
	if camera then
		camera:GetPropertyChangedSignal("ViewportSize"):Connect(fitScreen)
	end

	-- ---------------------------------------------------------------- open / close
	local blur: BlurEffect? = nil
	local hidden: { ScreenGui } = {}
	local function stepAside(hide: boolean)
		if hide then
			for _, name in ipairs({ "RecordNews", "Coins", "NationalsQueue", "LiftAttemptDebugHud" }) do
				local other = player.PlayerGui:FindFirstChild(name)
				if other and other:IsA("ScreenGui") and other.Enabled then
					other.Enabled = false
					table.insert(hidden, other)
				end
			end
		else
			for _, other in ipairs(hidden) do
				other.Enabled = true
			end
			table.clear(hidden)
		end
	end

	local function isOpen(): boolean
		return screen.Visible
	end

	local function open(at: string?)
		if screen.Visible then
			return
		end
		fitScreen()
		drawAll()
		say(nil)
		screen.Visible = true
		UIScreen.took(screen) -- (one full menu at a time: it opened on top of the others, Studio 2026-12-27)
		HudBar.setMenuOpen("MeetPicker", true)
		scroller.CanvasPosition = Vector2.zero
		if at == "Nationals" then
			scroller.CanvasPosition = Vector2.new(0, nationalsHolder.AbsolutePosition.Y - sectionFrames[1].AbsolutePosition.Y)
		end
		backdrop.BackgroundTransparency = 1
		tween(backdrop, 0.25, { BackgroundTransparency = BACKDROP_REST })
		stepAside(true)
		if blur == nil then
			local made = Instance.new("BlurEffect")
			made.Name = "MeetPickerBlur"
			made.Size = 0
			made.Parent = Lighting
			blur = made
		end
		tween(blur :: BlurEffect, 0.3, { Size = 20 })
		-- the sections rise into place one after another (short: References/UI Study.md, 0.1-0.4 s)
		for index, holder in ipairs(sectionFrames) do
			local rest = holder.Position
			holder.Position = rest + UDim2.fromOffset(0, 40)
			tween(holder, 0.3, { Position = rest }, Enum.EasingStyle.Quart, 0.04 * (index - 1))
		end
		play(openSound)
	end

	close = function()
		screen.Visible = false
	end
	-- (closed by its X, or by another full menu opening: UIScreen.took)
	screen:GetPropertyChangedSignal("Visible"):Connect(function()
		PromptController.hide("Menu Meets", screen.Visible)
		if screen.Visible then
			return
		end
		HudBar.setMenuOpen("MeetPicker", false)
		stepAside(false)
		if blur then
			blur:Destroy()
			blur = nil
		end
		-- (put every section back exactly where it belongs, in case a rise was cut short)
		local sy = 40
		for _, holder in ipairs(sectionFrames) do
			holder.Position = UDim2.fromOffset(0, sy)
			sy += holder.Size.Y.Offset + SECTION_GAP
		end
	end)

	closeButton.MouseEnter:Connect(function()
		tween(closeScale, 0.12, { Scale = 1.06 }, Enum.EasingStyle.Back)
	end)
	closeButton.MouseLeave:Connect(function()
		tween(closeScale, 0.12, { Scale = 1 })
	end)
	closeButton.Activated:Connect(function()
		close()
	end)
	Gamepad.onBack(closeButton, function()
		close()
	end)
	-- If something hides the screen (MenuKeys on a lifter's turn), the blur goes too.
	gui:GetPropertyChangedSignal("Enabled"):Connect(function()
		if not gui.Enabled then
			close()
		end
	end)

	-- ---------------------------------------------------------------- the Nationals queue banner
	-- (top centre, level with Roblox's own buttons, below them on a phone; the news lines move under it: GymRecordAnnouncer)
	local bannerGui = make("ScreenGui", { Name = "NationalsQueue", ResetOnSpawn = false, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		DisplayOrder = 6, IgnoreGuiInset = true })
	local banner = make("Frame", { Name = "Banner", AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, if UIStyle.isTouchOnly() then 62 else 8),
		Size = UDim2.fromOffset(470, 70), BackgroundColor3 = WHITE, BorderSizePixel = 0, Visible = false, Parent = bannerGui })
	UIFancy.corner(banner, UDim.new(0, 18))
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(Color3.fromRGB(52, 36, 92), Color3.fromRGB(22, 16, 42)), Parent = banner })
	local bannerEdge = make("UIStroke", { Thickness = 3, Color = FRAME, Parent = banner })
	make("UIShadow", { Name = "Glow", Color = FRAME_GLOW, Offset = UDim2.fromOffset(0, 0), BlurRadius = UDim.new(0, 18),
		Transparency = 0.45, Parent = banner })
	local bannerScale = make("UIScale", { Parent = banner })
	local beltIcon = HudBar.icon("Pass")
	if beltIcon then
		make("ImageLabel", { Name = "Icon", BackgroundTransparency = 1, Image = beltIcon, ScaleType = Enum.ScaleType.Fit,
			Position = UDim2.fromOffset(10, 7), Size = UDim2.fromOffset(56, 56), Parent = banner })
	end
	local bannerTitle = text(banner, "Title", UDim2.fromOffset(76, 8), UDim2.new(1, -196, 0, 28), 24, WHITE, HEAVY, 0)
	bannerTitle.TextXAlignment = Enum.TextXAlignment.Left
	bannerTitle.Text = "IN NATIONALS QUEUE"
	local bannerLine = text(banner, "Line", UDim2.fromOffset(76, 36), UDim2.new(1, -196, 0, 24), 19, MUTED, BOLD, 0)
	bannerLine.TextXAlignment = Enum.TextXAlignment.Left
	local leaveButton = UIFancy.button(banner, "Leave", "LEAVE", UDim2.new(1, -112, 0.5, -21), UDim2.fromOffset(100, 42), RED,
		RED_DARK, 22, function()
			if os.clock() - pressedAt < MeetPickerConfig.PressCooldownSeconds then
				return
			end
			pressedAt = os.clock()
			nationalsRemotes.signUp:FireServer() -- (pressed again it takes the name off; "leave" leaves the hall)
		end)
	leaveButton.ZIndex = 3
	local function drawBanner(t: number)
		local view = nationals
		-- In the queue, before the call (then the server takes over: the teleport and the hall's own screens).
		local queued = view ~= nil and view.signedUp and view.status == nil and not view.here
		banner.Visible = queued
		if queued and view then
			bannerLine.Text = string.format("Starts in %s  ·  %d queued", clock(view.nextStartAt - t), view.signedUpCount or 0)
		end
		bannerScale.Scale = UIStyle.screenScale()
	end
	bannerEdge.Transparency = 0

	-- ---------------------------------------------------------------- the clock
	local nextDraw = 0
	RunService.Heartbeat:Connect(function()
		if os.clock() < nextDraw then
			return
		end
		nextDraw = os.clock() + 0.25
		local t = Workspace:GetServerTimeNow()
		if screen.Visible then
			drawState(t)
			drawNationals(t)
		end
		drawBanner(t)
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
	bannerGui.Parent = player:WaitForChild("PlayerGui")
	fitScreen()

	return {
		open = open,
		close = function()
			close()
		end,
		toggle = function()
			if screen.Visible then
				close()
			else
				open()
			end
		end,
		isOpen = isOpen,
		setLobby = function(newLobby: LocalMeetRemotes.LobbyState?)
			lobby = newLobby
			if screen.Visible then
				drawLocal()
			end
		end,
		setNationals = function(view: NationalsRemotes.View?)
			nationals = view
			if screen.Visible then
				drawNationals(Workspace:GetServerTimeNow())
			end
			drawBanner(Workspace:GetServerTimeNow())
		end,
	}
end

return MeetPicker
