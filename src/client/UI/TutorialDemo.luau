--!strict
--[[
	TutorialDemo
	Client / UI

	The little moving pictures that SHOW how each lift's game is played, before the first lift of a new player's first day
	(TutorialConfig.How): the same pieces as the real games (ControlUI, PowerUI, TypingUI, SkillCheckUI) with a hand
	pressing at the right moments, round and round. Drawn with frames; nothing here is a game.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local TutorialConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("TutorialConfig"))
local Gamepad = require(script.Parent:WaitForChild("Gamepad"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))

local TutorialDemo = {}

local make = UIFancy.make
local C = UIStyle.Colours
local WHITE = UIFancy.White

TutorialDemo.Width, TutorialDemo.Height = 210, 150
-- The lift's own game, then the one press at the end that every lift has.
local GAME_SECONDS, END_SECONDS = 3.4, 1.7
-- In the end: when the ring lands on the band and the hand presses.
local PRESS_AT = 1.05

local function circle(parent: Instance, name: string, x: number, y: number, size: number, colour: Color3?, line: number, lineColour: Color3?)
	local ring = make("Frame", { Name = name, AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(x, y),
		Size = UDim2.fromOffset(size, size), BackgroundColor3 = colour or WHITE, BackgroundTransparency = if colour then 0 else 1,
		BorderSizePixel = 0, Parent = parent })
	UIFancy.corner(ring, UDim.new(1, 0))
	if line > 0 then
		UIFancy.outline(ring, line, lineColour or WHITE)
	end
	return ring
end

local function bar(parent: Instance, name: string, x: number, y: number, w: number, h: number, colour: Color3, round: number)
	local made = make("Frame", { Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h),
		BackgroundColor3 = colour, BorderSizePixel = 0, Parent = parent })
	UIFancy.corner(made, UDim.new(0, round))
	return made
end

type Part = { frame: Frame, step: (t: number, dt: number) -> boolean }

-- SQUAT: the white bar sinks, every press lifts it, and it is kept round the yellow marker while the meter fills.
local function squat(parent: Instance): Part
	local frame = make("Frame", { Name = "Squat", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = parent })
	local top, tall = 12, 126
	bar(frame, "Track", 34, top, 46, tall, C.navyDeep, 6)
	local white = bar(frame, "WhiteBar", 37, top, 40, 44, WHITE, 5)
	local marker = bar(frame, "Marker", 28, top, 58, 7, C.yellow, 3)
	UIFancy.outline(marker, 2)
	bar(frame, "MeterBack", 96, top, 14, tall, C.navyDeep, 5)
	local fill = bar(frame, "Meter", 96, top + tall, 14, 0, UIStyle.LiftColours.Squat or C.yellow, 5)
	local y, speed, pressed = 70, 0, -1
	return { frame = frame, step = function(t: number, dt: number): boolean
		if t < 0.05 then
			y, speed = 70, 0
		end
		local target = 62 + math.sin(t * 2.1) * 30
		speed += 190 * dt
		if y > target + 7 and t - pressed > 0.2 or pressed > t then
			speed, pressed = -78, t
		end
		y = math.clamp(y + speed * dt, 22, tall - 22)
		white.Position = UDim2.fromOffset(37, top + y - 22)
		marker.Position = UDim2.fromOffset(28, top + target - 3)
		local share = math.clamp(t / (GAME_SECONDS - 0.3), 0, 1)
		fill.Position, fill.Size = UDim2.fromOffset(96, top + tall * (1 - share)), UDim2.fromOffset(14, tall * share)
		return t - pressed < 0.1 and pressed <= t
	end }
end

-- BENCH: fast presses fill the circle, then HOLD.
local function bench(parent: Instance): Part
	local frame = make("Frame", { Name = "Bench", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = parent })
	local x, y = 74, 78
	circle(frame, "Back", x, y, 112, C.navyDeep, 3, WHITE)
	local power = circle(frame, "Power", x, y, 20, UIStyle.LiftColours.Bench or C.yellow, 0)
	local word = UIFancy.words(frame, "Word", UDim2.fromOffset(x - 60, y - 17), UDim2.fromOffset(120, 34), 26, 3)
	return { frame = frame, step = function(t: number): boolean
		local holding = t > 1.9
		word.Text = if holding then "HOLD!" else "MASH!"
		word.TextColor3 = if holding then C.yellow else WHITE
		local size = if holding then 76 + 30 * math.clamp((t - 1.9) / 1.3, 0, 1) else 20 + 56 * (t / 1.9)
		power.Size = UDim2.fromOffset(size, size)
		return holding or t % 0.17 < 0.085
	end }
end

-- DEADLIFT: the letters of a word go in one after the other and the bar comes up.
local LETTERS = { "P", "U", "L", "L" }
local PHONE_LETTERS = { "L", "P", "S", "U" }
local PAD_SIGNS: { Gamepad.SignName } = { "A", "A", "Up", "X" }
local function deadlift(parent: Instance): Part
	local frame = make("Frame", { Name = "Deadlift", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = parent })
	-- (on a phone: the four big letters, LetterPad: the word's in mixed places)
	-- (on a controller: its buttons, ButtonPad)
	local touch, pad = UIStyle.isTouchOnly(), Gamepad.active()
	local keys = {}
	for i, letter in ipairs(if touch then PHONE_LETTERS else LETTERS) do
		local key = if touch then bar(frame, "Key" .. i, 5 + (i - 1) * 36, 14, 33, 44, C.navyDeep, 8)
			else bar(frame, "Key" .. i, 6 + (i - 1) * 36, 18, 32, 36, C.navyDeep, 7)
		UIFancy.outline(key, 2, WHITE)
		local label = UIFancy.words(key, "Letter", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 24, 0)
		label.Text = if pad then "" else letter
		local sign = if pad then Gamepad.sign(key, 0.8) else nil
		if sign then
			sign.set(PAD_SIGNS[i])
		end
		keys[i] = { key = key, label = label, sign = sign }
	end
	bar(frame, "Floor", 12, 136, 126, 4, C.muted, 2)
	local lifted = make("Frame", { Name = "Bar", BackgroundTransparency = 1, Position = UDim2.fromOffset(10, 104), Size = UDim2.fromOffset(130, 32), Parent = frame })
	bar(lifted, "Steel", 0, 13, 130, 6, WHITE, 3)
	for _, x in ipairs({ 14, 24, 98, 108 }) do
		bar(lifted, "Plate", x, 0, 8, 32, C.red, 3)
	end
	return { frame = frame, step = function(t: number): boolean
		local beat = 0.62
		local done = math.floor(t / beat)
		for i, key in ipairs(keys) do
			local on = if touch then PHONE_LETTERS[i] == LETTERS[done + 1] else i <= done
			key.key.BackgroundColor3 = if not on then C.navyDeep elseif touch then UIStyle.LiftColours.Deadlift else C.yellow
			key.label.TextColor3 = if on and not touch then C.ink else WHITE
			if key.sign then
				key.sign.paint(if on then C.ink else nil, if on or i == done + 1 then 0 else 0.4)
			end
		end
		local share = math.clamp(t / beat / #LETTERS, 0, 1)
		lifted.Position = UDim2.fromOffset(10, 104 - (if touch then 36 else 40) * share)
		return done >= 1 and done <= #LETTERS and t % beat < 0.16
	end }
end

-- THE END of every lift: the ring closes in, and one press as it lands.
-- (as the real one, SkillCheckUI: the band white, the ring in the lift's colour)
local function ending(parent: Instance, colour: Color3): Part
	local frame = make("Frame", { Name = "End", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Parent = parent })
	local x, y = 74, 78
	circle(frame, "Band", x, y, 58, nil, 9, WHITE)
	local ring = circle(frame, "Ring", x, y, 130, nil, 4, colour)
	local word = UIFancy.words(frame, "Word", UDim2.fromOffset(x - 60, y - 15), UDim2.fromOffset(120, 30), 22, 3)
	return { frame = frame, step = function(t: number): boolean
		local size = 130 - (130 - 58) * math.min(t / PRESS_AT, 1)
		ring.Size = UDim2.fromOffset(size, size)
		local now = t >= PRESS_AT - 0.06
		word.Text = if now then "NOW!" else ""
		return now and t < PRESS_AT + 0.3
	end }
end

local GAMES: { [string]: (Instance) -> Part } = { Squat = squat, Bench = bench, Deadlift = deadlift }

-- The picture for `lift` in `parent`, playing until the returned function is called.
function TutorialDemo.play(parent: Instance, lift: string): () -> ()
	local area = make("Frame", { Name = "Demo", BackgroundTransparency = 1,
		Size = UDim2.fromOffset(TutorialDemo.Width, TutorialDemo.Height), Parent = parent })
	local game_, last = GAMES[lift](area), ending(area, UIStyle.LiftColours[lift] or C.yellow)
	-- (what presses: a hand, or a controller's A)
	local pad = Gamepad.active()
	local hand = make("ImageLabel", { Name = "Hand", BackgroundTransparency = 1,
		Image = if pad then Gamepad.picture(Enum.KeyCode.ButtonA) else TutorialConfig.Images.Hand,
		AnchorPoint = if pad then Vector2.new(0.3, 0.3) else Vector2.new(0.3, 0.1), Position = UDim2.fromOffset(150, 78), Size = UDim2.fromOffset(54, 54), ZIndex = 5, Parent = area })
	local ripple = circle(area, "Ripple", 150, 82, 20, nil, 3, C.yellow)
	local began = os.clock()
	local was = false
	local pressedAt = -1
	local running = RunService.RenderStepped:Connect(function(dt: number)
		local t = (os.clock() - began) % (GAME_SECONDS + END_SECONDS)
		local inGame = t < GAME_SECONDS
		game_.frame.Visible, last.frame.Visible = inGame, not inGame
		local down = if inGame then game_.step(t, dt) else last.step(t - GAME_SECONDS, dt)
		if down and not was then
			pressedAt = os.clock()
		end
		was = down
		local size = if down then 45 else 54
		hand.Size = UDim2.fromOffset(size, size)
		-- (the deadlift's buttons light up themselves)
		hand.Visible = not (pad and inGame and lift == "Deadlift")
		local since = (os.clock() - pressedAt) / 0.3
		ripple.Visible = since < 1
		ripple.Size = UDim2.fromOffset(16 + 34 * since, 16 + 34 * since)
	end)
	return function()
		running:Disconnect()
		area:Destroy()
	end
end

return TutorialDemo
