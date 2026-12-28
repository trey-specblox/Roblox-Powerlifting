--!strict
--[[
	LetterPad
	Client / Lifting

	The deadlift's pull on a phone or tablet: FOUR BIG LETTERS, two under each thumb. The one to press lights up; press it, the bar
	comes up, and the next one lights. (User 2026-12-27: "the deadlift typing game might be a little too hard because a lot of my
	friends are just ass at typing too and they played on mobile"; two buttons were tried first, then: "for the mobile keyboard
	do four letters".) It took the place of a whole keyboard (2026-11-05). GAME_DESIGN "How the lift games are played".

	THE SAME LIFT, THE SAME RULES. A button produces the token its letter would when typed, right or wrong, through the same
	TypingUI.registerToken, and the server replays it exactly as it replays a keyboard's, so nothing here can change a result,
	and no setting depends on the player saying they are on a phone.

	THE LETTERS STAY PUT. The four are dealt at the start of every word, in mixed places: the word's own letters, and others
	to fill up. A longer word gets new ones only once its next letter is not among them. A button reacts the moment a finger
	lands (InputBegan), so two thumbs can overlap.
]]

local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local CardioRhythmConfig = require(Config:WaitForChild("CardioRhythmConfig"))
local UIStyle = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIStyle"))
local C = UIStyle.Colours

local LetterPad = {}

-- Of the screen, two in each bottom corner where the thumbs already are; the middle stays free to watch the lift through.
local PADS = 4
local PAD_WIDTH, PAD_HEIGHT = 0.17, 0.36
local PAD_MAX_SIZE = Vector2.new(210, 250)
local EDGE_GAP, PAIR_GAP = 12, 10
-- See-through while it is not the one to press; its letter stays readable.
local DARK_TRANSPARENCY, DARK_LETTER = 0.3, 0.25
local ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
-- (a pressed button is a little smaller for a moment)
local PRESSED_SCALE = 0.93

local FLASH_INFO = TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
local GLOW_PULSE = TweenInfo.new(0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
local TAP_VOLUME = 0.3
local MISS_VOLUME = 0.5

type Pad = { button: TextButton, stroke: UIStroke, scale: UIScale, tween: Tween?, pulse: Tween?, token: string? }

local pads: { Pad } = {}
local gui: ScreenGui? = nil
local onToken: ((token: string) -> ())? = nil
local tapSound: Sound? = nil
local missSound: Sound? = nil
-- The letter to press now (nil: none).
local wanted: string? = nil
local lastPressed: Pad? = nil

local function isLit(pad: Pad): boolean
	return wanted ~= nil and pad.token == wanted
end

local function restColour(pad: Pad): Color3
	return if isLit(pad) then UIStyle.LiftColours.Deadlift else C.navyDeep
end

local function paint(pad: Pad)
	local on = isLit(pad)
	if pad.tween then
		pad.tween:Cancel()
		pad.tween = nil
	end
	if pad.pulse then
		pad.pulse:Cancel()
		pad.pulse = nil
	end
	pad.button.BackgroundColor3 = restColour(pad)
	pad.button.BackgroundTransparency = if on then 0 else DARK_TRANSPARENCY
	pad.button.Text = if pad.token then string.upper(pad.token) else ""
	pad.button.TextTransparency = if on then 0 else DARK_LETTER
	pad.stroke.Thickness = if on then 6 else 2
	pad.stroke.Transparency = if on then 0 else 0.5
	if on then
		pad.pulse = TweenService:Create(pad.stroke, GLOW_PULSE, { Transparency = 0.7 })
		;(pad.pulse :: Tween):Play()
	end
end

local function flash(pad: Pad, colour: Color3)
	if pad.tween then
		pad.tween:Cancel()
	end
	pad.button.BackgroundColor3 = colour
	local tween = TweenService:Create(pad.button, FLASH_INFO, { BackgroundColor3 = restColour(pad) })
	pad.tween = tween
	tween:Play()
end

local function makePad(parent: Instance, index: number)
	-- (1 and 2 from the left edge, 3 and 4 up to the right one)
	local right = index > PADS / 2
	local steps = if right then PADS - index else index - 1 -- how many buttons lie between it and its edge
	local side = if right then -1 else 1
	local button = Instance.new("TextButton")
	button.Name = "Letter" .. index
	button.AnchorPoint = Vector2.new(if right then 1 else 0, 1)
	button.Position = UDim2.new((if right then 1 else 0) + side * steps * PAD_WIDTH, side * (EDGE_GAP + steps * PAIR_GAP), 1, -EDGE_GAP)
	button.Size = UDim2.fromScale(PAD_WIDTH, PAD_HEIGHT)
	button.BorderSizePixel = 0
	button.AutoButtonColor = false
	button.FontFace = UIStyle.heading()
	button.TextColor3 = C.white
	button.TextScaled = true
	button.Text = ""
	button.Parent = parent
	local padding = Instance.new("UIPadding")
	padding.PaddingTop, padding.PaddingBottom = UDim.new(0.2, 0), UDim.new(0.2, 0)
	padding.Parent = button
	local limit = Instance.new("UISizeConstraint")
	limit.MaxSize = PAD_MAX_SIZE
	limit.Parent = button
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 22)
	corner.Parent = button
	local stroke = UIStyle.stroke(button, C.white, 2)
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	local scale = Instance.new("UIScale")
	scale.Parent = button

	local pad: Pad = { button = button, stroke = stroke, scale = scale, tween = nil, pulse = nil, token = nil }
	pads[index] = pad
	paint(pad)
	button.InputBegan:Connect(function(input: InputObject)
		local kind = input.UserInputType
		if kind ~= Enum.UserInputType.Touch and kind ~= Enum.UserInputType.MouseButton1 then
			return
		end
		local send = onToken
		local token = pad.token
		if send == nil or wanted == nil or token == nil then
			return
		end
		lastPressed = pad
		scale.Scale = PRESSED_SCALE
		TweenService:Create(scale, FLASH_INFO, { Scale = 1 }):Play()
		send(token)
	end)
end

local function makeSound(name: string, volume: number): Sound?
	local id = CardioRhythmConfig.Sounds[name]
	if id == nil or id == "" then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.Name = "LetterPad" .. name
	sound.SoundId = id
	sound.Volume = volume
	-- In the player's ears, not placed in the world: these are their own taps.
	sound.Parent = SoundService
	return sound
end

local function playSound(sound: Sound?)
	if sound then
		sound.TimePosition = 0
		sound:Play()
	end
end

-- Four letters, in mixed places: those of `coming` first (the next one is its first), then others.
local function deal(coming: { string })
	local letters: { string } = {}
	local function add(letter: string)
		if #letters < PADS and table.find(letters, letter) == nil then
			table.insert(letters, letter)
		end
	end
	for _, letter in ipairs(coming) do
		add(letter)
	end
	while #letters < PADS do
		local pick = math.random(1, #ALPHABET)
		add(string.sub(ALPHABET, pick, pick))
	end
	for index = PADS, 2, -1 do
		local other = math.random(1, index)
		letters[index], letters[other] = letters[other], letters[index]
	end
	for index, pad in ipairs(pads) do
		pad.token = letters[index]
	end
end

--[[
	The next letter to press is the first of `coming`, which holds all that are left of this word (nil: nothing to press now).
	`newWord`: it is the word's first. Called by TypingUI (Hooks.onNext) for every new letter, the second L of PULL too.
]]
function LetterPad.next(coming: { string }?, newWord: boolean)
	local letter = if coming then coming[1] else nil
	wanted = letter
	if coming and letter then
		local there = false
		for _, pad in ipairs(pads) do
			there = there or pad.token == letter
		end
		if newWord or not there then
			deal(coming)
		end
	end
	for _, pad in ipairs(pads) do
		paint(pad)
	end
end

-- True on a phone or tablet with no keyboard attached.
function LetterPad.isWanted(): boolean
	return UIStyle.isTouchOnly()
end

function LetterPad.promptText(): string
	return "PRESS THE LETTER THAT LIGHTS UP!"
end

--[[
	Builds the four buttons, hidden. Call once.
]]
function LetterPad.mount(parent: Instance)
	if gui ~= nil then
		return
	end
	local screen = Instance.new("ScreenGui")
	screen.Name = "LetterPad"
	screen.ResetOnSpawn = false
	-- Inside a phone's notch and rounded corners.
	screen.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screen.DisplayOrder = 100
	screen.Enabled = false
	for index = 1, PADS do
		makePad(screen, index)
	end
	screen.Parent = parent
	gui = screen
	tapSound = makeSound("Hit", TAP_VOLUME)
	missSound = makeSound("Miss", MISS_VOLUME)
end

--[[
	Shows the buttons for one pull.
]]
function LetterPad.start(send: (token: string) -> ())
	local screen = gui
	if screen == nil then
		warn("[LetterPad] start() called before mount(); nothing can be pressed")
		return
	end
	onToken = send
	lastPressed = nil
	wanted = nil
	for _, pad in ipairs(pads) do
		pad.token = nil
	end
	screen.Enabled = true
end

-- The last press was the lit letter. Called by TypingUI.
function LetterPad.hit()
	playSound(tapSound)
end

-- The last press was another letter. Called by TypingUI.
function LetterPad.miss()
	if lastPressed then
		flash(lastPressed, C.red)
	end
	playSound(missSound)
end

--[[
	Hides the buttons. Safe to call when they are not showing, so every way out of a lift
	can call it.
]]
function LetterPad.stop()
	onToken = nil
	lastPressed = nil
	LetterPad.next(nil, false)
	if gui then
		gui.Enabled = false
	end
end

return LetterPad
