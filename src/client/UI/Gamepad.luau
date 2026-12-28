--!strict
--[[
	Gamepad
	Client / UI

	What the screens need to know about a controller (user 2026-12-28: "we have to optimize Console players"): whether the
	player is holding one now, the pictures of its buttons (Roblox gives the right ones for an Xbox, a PlayStation or any
	other controller), and what B does on a screen. GAME_DESIGN "Playing with a controller".

		Gamepad.active()          a controller is what the player uses right now (a computer player who picks one up too)
		Gamepad.word("ButtonA")   its name on this controller: "A", or "CROSS" on a PlayStation
		Gamepad.say(text)         a line written for a keyboard, said for a controller ("HOLD E" -> "HOLD X")
		Gamepad.sign(parent)      a square that can show any button or a stick's direction (the deadlift's row, key caps)
		Gamepad.onBack(button, press)   what B does while that BACK or X button is on the screen (UI/GamepadMenus)

	Looks only: nothing here, and nothing the server gets, says which device someone plays on.
]]

local UserInputService = game:GetService("UserInputService")

local Gamepad = {}

-- What the deadlift asks for (Lifting/ButtonPad): the four face buttons and the four ways of a stick or the D-pad.
export type SignName = "A" | "B" | "X" | "Y" | "Up" | "Down" | "Left" | "Right"

local FACE: { [string]: Enum.KeyCode } = {
	A = Enum.KeyCode.ButtonA, B = Enum.KeyCode.ButtonB, X = Enum.KeyCode.ButtonX, Y = Enum.KeyCode.ButtonY,
}
local TURN: { [string]: number } = { Up = 0, Right = 90, Down = 180, Left = 270 }

local WHITE = Color3.new(1, 1, 1)
local BOX = Color3.fromRGB(28, 36, 72) -- (the deadlift row's waiting boxes)
-- Each button in the colour it has on the controller in the player's hands.
local XBOX = { A = Color3.fromRGB(106, 226, 122), B = Color3.fromRGB(255, 104, 104), X = Color3.fromRGB(104, 172, 255),
	Y = Color3.fromRGB(255, 214, 74) }
local PLAYSTATION = { A = Color3.fromRGB(122, 172, 255), B = Color3.fromRGB(255, 116, 116), X = Color3.fromRGB(246, 150, 214),
	Y = Color3.fromRGB(94, 222, 176) }

function Gamepad.active(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
end

-- Calls `callback` now and every time the player picks up or puts down a controller.
function Gamepad.follow(callback: (active: boolean) -> ())
	callback(Gamepad.active())
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		callback(Gamepad.active())
	end)
end

function Gamepad.picture(key: Enum.KeyCode): string
	return UserInputService:GetImageForKeyCode(key)
end

function Gamepad.word(name: string): string
	local key = (Enum.KeyCode :: any)[name] :: Enum.KeyCode
	local said = UserInputService:GetStringForKeyCode(key)
	return string.upper((string.gsub(if said == "" then name else said, "^Button", "")))
end

-- The words a computer's lines use, and the controller's button for each. In this order: the longer ones first.
local SAYINGS: { { from: string, key: string, to: string } } = {
	{ from = "{A}", key = "ButtonA", to = "%s" },
	{ from = "CLICK ANYWHERE", key = "ButtonA", to = "PRESS %s" },
	{ from = "HOLD %[?E%]?%f[%W]", key = "ButtonX", to = "HOLD %s" },
	{ from = "hold %[?E%]?%f[%W]", key = "ButtonX", to = "hold %s" },
	{ from = "Hold %[?E%]?%f[%W]", key = "ButtonX", to = "Hold %s" },
	{ from = "PRESS E%f[%W]", key = "ButtonX", to = "PRESS %s" },
	{ from = "press E%f[%W]", key = "ButtonX", to = "press %s" },
}
function Gamepad.say(text: string): string
	if not Gamepad.active() then
		return text
	end
	for _, saying in ipairs(SAYINGS) do
		text = string.gsub(text, saying.from, (string.format(saying.to, Gamepad.word(saying.key))))
	end
	return text
end

-- ---------------------------------------------------------------- a button's picture

export type Sign = {
	frame: Frame,
	-- Shows a button or a direction (nil: nothing).
	set: (name: string?) -> (),
	-- In `colour` instead of its own, faded by `fade` (0 to 1) into the dark box it lies on.
	paint: (colour: Color3?, fade: number) -> (),
}

-- An arrow drawn from three rounded bars, pointing up; turned for the other three ways. (The D-pad's own picture marks its
-- way with a tiny dark triangle: unreadable from a sofa.)
local function arrow(parent: Frame): (Frame, { Frame })
	local holder = Instance.new("Frame")
	holder.Name = "Arrow"
	holder.BackgroundTransparency = 1
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromScale(1, 1)
	holder.Parent = parent
	local bars: { Frame } = {}
	for index, one in ipairs({ { 0.5, 0.53, 0.17, 0.66, 0 }, { 0.36, 0.35, 0.17, 0.5, 45 }, { 0.64, 0.35, 0.17, 0.5, -45 } }) do
		local bar = Instance.new("Frame")
		bar.Name = "Bar" .. index
		bar.BorderSizePixel = 0
		bar.AnchorPoint = Vector2.new(0.5, 0.5)
		bar.Position = UDim2.fromScale(one[1], one[2])
		bar.Size = UDim2.fromScale(one[3], one[4])
		bar.Rotation = one[5]
		bar.Parent = holder
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0.5, 0)
		corner.Parent = bar
		bars[index] = bar
	end
	return holder, bars
end

-- A square filling `share` of `parent`, empty until `set`.
function Gamepad.sign(parent: GuiObject, share: number?): Sign
	local frame = Instance.new("Frame")
	frame.Name = "Sign"
	frame.BackgroundTransparency = 1
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.Size = UDim2.fromScale(share or 0.78, share or 0.78)
	frame.ZIndex = parent.ZIndex + 1
	frame.Visible = false
	local square = Instance.new("UIAspectRatioConstraint")
	square.Parent = frame
	local picture = Instance.new("ImageLabel")
	picture.Name = "Picture"
	picture.BackgroundTransparency = 1
	picture.Size = UDim2.fromScale(1, 1)
	picture.ScaleType = Enum.ScaleType.Fit
	picture.ZIndex = frame.ZIndex
	picture.Parent = frame
	local way, bars = arrow(frame)
	way.ZIndex = frame.ZIndex
	for _, bar in ipairs(bars) do
		bar.ZIndex = frame.ZIndex
	end
	frame.Parent = parent

	local own = WHITE
	-- (mixed with the box's colour, not made see-through: an arrow's three bars shone where they cross)
	local function paint(colour: Color3?, fade: number)
		local mixed = (colour or own):Lerp(BOX, fade)
		picture.ImageColor3 = mixed
		for _, bar in ipairs(bars) do
			bar.BackgroundColor3 = mixed
		end
	end
	local function set(name: string?)
		frame.Visible = name ~= nil
		if name == nil then
			return
		end
		local key = FACE[name]
		picture.Visible = key ~= nil
		way.Visible = key == nil
		if key then
			picture.Image = Gamepad.picture(key)
			own = (if Gamepad.word("ButtonA") == "CROSS" then PLAYSTATION else XBOX)[name]
		else
			way.Rotation = TURN[name]
			own = WHITE
		end
		paint(nil, 0)
	end
	return { frame = frame, set = set, paint = paint }
end

-- ---------------------------------------------------------------- what B does

-- (kept until the button is destroyed: a weak table forgets an Instance that is still in the game)
local backs: { [GuiButton]: () -> () } = {}

function Gamepad.onBack(button: GuiButton, press: () -> ())
	backs[button] = press
	button.Destroying:Connect(function()
		backs[button] = nil
	end)
end

function Gamepad.backOf(button: GuiButton): (() -> ())?
	return backs[button]
end

-- The button the tutorial's arrow points at (World/TutorialGuide): the highlight goes to it, and Y starts on it in the bar.
local aimed: GuiObject? = nil

function Gamepad.aim(button: GuiObject?)
	aimed = button
end

function Gamepad.aimed(): GuiObject?
	return aimed
end

-- LEAVE and EXIT of a meet: the View button (a PlayStation's touch pad) highlights them, A presses.
local leaves: { [GuiButton]: boolean } = {}

function Gamepad.onLeave(button: GuiButton)
	leaves[button] = true
	button.Destroying:Connect(function()
		leaves[button] = nil
	end)
end

-- A scene's SKIP: B presses it, and B's picture stands beside it. Not in its first moments: the B that ended a lift (the
-- deadlift asks for it) must not skip the celebration that follows.
local SKIP_AFTER = 1.5
local skips: { [GuiButton]: { press: () -> (), since: number? } } = {}

local function onScreen(object: Instance): boolean
	local at: Instance? = object
	while at do
		if at:IsA("GuiObject") and not at.Visible then
			return false
		elseif at:IsA("ScreenGui") then
			return at.Enabled
		end
		at = at.Parent
	end
	return false
end

-- The LEAVE or EXIT on the screen now.
function Gamepad.leaveShown(): GuiButton?
	for button in pairs(leaves) do
		if onScreen(button) then
			return button
		end
	end
	return nil
end

function Gamepad.onSkip(button: GuiButton, press: () -> ())
	skips[button] = { press = press }
	button.Destroying:Connect(function()
		skips[button] = nil
	end)
	local picture = Instance.new("ImageLabel")
	picture.Name = "Pad"
	picture.BackgroundTransparency = 1
	picture.AnchorPoint = Vector2.new(1, 0.5)
	picture.Position = UDim2.new(0, -8, 0.5, 0)
	picture.Size = UDim2.fromScale(1, 1)
	picture.SizeConstraint = Enum.SizeConstraint.RelativeYY
	picture.ScaleType = Enum.ScaleType.Fit
	picture.ZIndex = button.ZIndex + 1
	picture.Parent = button
	-- (a scene's button is often made for that scene: its connection goes with it)
	local function show()
		picture.Visible = Gamepad.active()
		picture.Image = Gamepad.picture(Enum.KeyCode.ButtonB)
	end
	show()
	local changed = UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(show)
	button.Destroying:Connect(function()
		changed:Disconnect()
	end)
end

-- Called often (GamepadMenus): notes since when each SKIP is on the screen and no lift is going on.
function Gamepad.watchSkips(lifting: boolean)
	for button, skip in pairs(skips) do
		skip.since = if not lifting and onScreen(button) then skip.since or os.clock() else nil
	end
end

-- B, with no menu open. True when a SKIP is on the screen: B is used up, pressed or still too early.
function Gamepad.pressSkip(): boolean
	for button, skip in pairs(skips) do
		if onScreen(button) then
			if skip.since and os.clock() - skip.since >= SKIP_AFTER then
				skip.press()
			end
			return true
		end
	end
	return false
end

return Gamepad
