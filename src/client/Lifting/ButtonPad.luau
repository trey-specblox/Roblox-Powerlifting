--!strict
--[[
	ButtonPad
	Client / Lifting

	The deadlift's pull on a controller: PRESS WHAT THE ROW SHOWS, one after another, like a rhythm game. A, A, B, stick up,
	stick up... (User 2026-12-28: "for the deadlift game we can do like a rythym thing where like if the screen puts a u press
	a press b press b joystick up joystick up".) Without it a console opened its on-screen keyboard over the lift.
	GAME_DESIGN "How the lift games are played".

	THE SAME LIFT, THE SAME RULES. The server's pull stays a row of letters. Here every letter's place gets a button: pressing
	it sends that letter, pressing another sends a wrong one, through the same TypingUI.registerToken as a keyboard or a
	phone, and the server replays them the same way. So nothing here can change a result, and no setting depends on the player
	saying they hold a controller.

	EASY TO READ. A group (a word) uses only two or three different buttons, and most come twice in a row.

	THE STICKS. Either stick or the D-pad gives the four ways. A stick counts once it is pushed well out, and again only after
	it has come back near the middle.
]]

local ContextActionService = game:GetService("ContextActionService")
local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local CardioRhythmConfig = require(Config:WaitForChild("CardioRhythmConfig"))
local Gamepad = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("Gamepad"))

local ButtonPad = {}

local ACTION = "RpfDeadliftButtons"
local SIGNS = { "A", "B", "X", "Y", "Up", "Down", "Left", "Right" }
local BUTTONS: { [Enum.KeyCode]: string } = {
	[Enum.KeyCode.ButtonA] = "A", [Enum.KeyCode.ButtonB] = "B", [Enum.KeyCode.ButtonX] = "X", [Enum.KeyCode.ButtonY] = "Y",
	[Enum.KeyCode.DPadUp] = "Up", [Enum.KeyCode.DPadDown] = "Down", [Enum.KeyCode.DPadLeft] = "Left",
	[Enum.KeyCode.DPadRight] = "Right",
}
local STICKS = { Enum.KeyCode.Thumbstick1, Enum.KeyCode.Thumbstick2 }
-- How far a stick is pushed to count (of 1), and how near the middle it must come back before it counts again.
local PUSHED, RESTED = 0.6, 0.35
-- A group this long or longer uses three different buttons, a shorter one two.
local THREE_FROM = 6
local HIT_VOLUME, MISS_VOLUME = 0.3, 0.5

local tokens: { string } = {}
local signs: { string } = {}
-- Which press is next. Moved on here as soon as the right one is pressed, not when the screen has caught up: two quick
-- presses can land inside one frame.
local place = 1
local onToken: ((token: string) -> ())? = nil
local resting: { [Enum.KeyCode]: boolean } = {}
local hitSound: Sound? = nil
local missSound: Sound? = nil

local function makeSound(name: string, volume: number): Sound?
	local id = CardioRhythmConfig.Sounds[name]
	if id == nil or id == "" then
		return nil
	end
	local sound = Instance.new("Sound")
	sound.Name = "ButtonPad" .. name
	sound.SoundId = id
	sound.Volume = volume
	sound.Parent = SoundService
	return sound
end

local function playSound(sound: Sound?)
	if sound then
		sound.TimePosition = 0
		sound:Play()
	end
end

-- One group's buttons: runs of one, two or (now and then) three of the same, from two or three different ones.
local function pattern(count: number): { string }
	local bag = table.clone(SIGNS)
	local used: { string } = {}
	for _ = 1, if count >= THREE_FROM then 3 else 2 do
		table.insert(used, table.remove(bag, math.random(1, #bag)) :: string)
	end
	local made: { string } = {}
	local at = 1
	while #made < count do
		local roll = math.random()
		local run = if roll < 0.35 then 1 elseif roll < 0.9 then 2 else 3
		for _ = 1, math.min(run, count - #made) do
			table.insert(made, used[at])
		end
		at = at % #used + 1
	end
	return made
end

-- A letter of this pull that isn't the one to press: what a wrong button sends. (The server only knows the pull's own letters.)
local function wrongToken(): string?
	for _, token in ipairs(tokens) do
		if token ~= tokens[place] then
			return token
		end
	end
	return nil
end

local function press(sign: string)
	local send = onToken
	local wanted = signs[place]
	if send == nil or wanted == nil then
		return
	end
	if sign == wanted then
		local token = tokens[place]
		place += 1
		send(token)
	else
		local token = wrongToken()
		if token then
			send(token)
		end
	end
end

local function onStick(stick: Enum.KeyCode, position: Vector3)
	local reach = math.max(math.abs(position.X), math.abs(position.Y))
	if reach < RESTED then
		resting[stick] = true
	elseif reach > PUSHED and resting[stick] ~= false then
		resting[stick] = false
		if math.abs(position.Y) >= math.abs(position.X) then
			press(if position.Y > 0 then "Up" else "Down")
		else
			press(if position.X > 0 then "Right" else "Left")
		end
	end
end

function ButtonPad.promptText(): string
	return "PRESS WHAT LIGHTS UP - AN ARROW IS THE STICK OR THE D-PAD"
end

--[[
	Takes the controller for one pull. `challenge` is the server's; returns the button for every letter's place, for the row to
	show (TypingUI Hooks.signs).
]]
function ButtonPad.start(send: (token: string) -> (), challenge: any): { string }
	tokens, signs, place = {}, {}, 1
	for _, cue in ipairs(challenge.cues) do
		table.move(cue.tokens, 1, #cue.tokens, #tokens + 1, tokens)
		local made = pattern(#cue.tokens)
		table.move(made, 1, #made, #signs + 1, signs)
	end
	onToken = send
	-- (a stick still pushed from walking up to the bar doesn't press anything until it has been let go)
	resting = {}
	for _, pad in ipairs(UserInputService:GetConnectedGamepads()) do
		for _, input in ipairs(UserInputService:GetGamepadState(pad)) do
			if table.find(STICKS, input.KeyCode) and math.max(math.abs(input.Position.X), math.abs(input.Position.Y)) > RESTED then
				resting[input.KeyCode] = false
			end
		end
	end
	hitSound = hitSound or makeSound("Hit", HIT_VOLUME)
	missSound = missSound or makeSound("Miss", MISS_VOLUME)

	local keys: { any } = {}
	for key in pairs(BUTTONS) do
		table.insert(keys, key)
	end
	table.move(STICKS, 1, #STICKS, #keys + 1, keys)
	ContextActionService:BindActionAtPriority(ACTION, function(_, state: Enum.UserInputState, input: InputObject)
		local key = input.KeyCode
		if table.find(STICKS, key) then
			onStick(key, if state == Enum.UserInputState.End then Vector3.zero else input.Position)
		elseif state == Enum.UserInputState.Begin then
			press(BUTTONS[key])
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, table.unpack(keys))
	return signs
end

-- The last press was right, or wrong. Called by TypingUI.
function ButtonPad.hit()
	playSound(hitSound)
end

function ButtonPad.miss()
	playSound(missSound)
end

-- The screen's own place in the pull: catches up when letters came from somewhere else (Studio's auto-player).
function ButtonPad.at(index: number)
	place = math.max(place, index)
end

-- Lets go of the controller. Safe to call at any time.
function ButtonPad.stop()
	onToken = nil
	ContextActionService:UnbindAction(ACTION)
end

-- True when the player has a controller in their hands.
function ButtonPad.isWanted(): boolean
	return Gamepad.active()
end

return ButtonPad
