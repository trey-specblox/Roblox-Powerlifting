--!strict
--[[
	PromptController
	Client / UI

	Draws EVERY ProximityPrompt in the game ("hold E to ...") in the game's one
	look (GAME_DESIGN "One UI style for the whole game", user 2026-10-28: the
	"E Interact" prompt in the same style). It only draws: the server still
	creates the prompts, sets their key, hold time and reach, and decides what
	a trigger does.

	Every prompt this client sees is switched to the Custom style (a local
	change only), so Roblox's default bubble never shows and this draws one
	instead: a navy tile with a white edge, a yellow key cap with the key (E,
	the gamepad button, or HOLD / TAP on touch), the action in heavy italic and the
	object above it, and a yellow bar along the bottom that fills while the
	key is held. On touch the tile itself is the button: pressing it holds the
	prompt, releasing lets go.
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Gamepad = require(script.Parent:WaitForChild("Gamepad"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local UIShapes = require(script.Parent:WaitForChild("UIShapes"))
local C = UIStyle.Colours
local SIZES = UIStyle.TextSizes

local PromptController = {}

local TILE_WIDTH, TILE_HEIGHT = 250, 64
-- A phone's tile: smaller (at full size it was over a third of the screen's width), still a finger's height.
local PHONE_TILE = 0.72
-- The rack you are training on (the server writes OccupantUserId on its prompt): the tile said "In use" to the very
-- player using it and covered their own lifter the whole time (overnight play test 2026-12-29). For them it is smaller,
-- stands below their feet and says what it does.
local OWN_RACK_SIZE = 0.8
local OWN_RACK_DROP = Vector3.new(0, -4.1, 0)
local started = false

-- The key shown on the cap.
local function keyText(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType): string
	if inputType == Enum.ProximityPromptInputType.Touch then
		-- (what the finger must do: "TAP" on a button that has to be held left new players tapping, 2026-12-27)
		return if prompt.HoldDuration > 0 then "HOLD" else "TAP"
	elseif inputType == Enum.ProximityPromptInputType.Gamepad then
		return (string.gsub(prompt.GamepadKeyCode.Name, "^Button", ""))
	end
	local name = prompt.KeyboardKeyCode.Name
	return if #name > 3 then string.upper(string.sub(name, 1, 3)) else name
end

-- The top edge of the menu bar at the bottom of the screen, while it shows (HudBar).
local function barTop(): number?
	local playerGui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local hud = playerGui and playerGui:FindFirstChild("HudBar")
	local bar = hud and hud:IsA("ScreenGui") and hud.Enabled and hud:FindFirstChild("Bar")
	return if bar and bar:IsA("GuiObject") and bar.Visible then bar.AbsolutePosition.Y else nil
end

-- One line that gets smaller when it is long ("THE WANDERING STR..." said less than half a name).
local function fitted(label: TextLabel, most: number)
	label.TextScaled = true
	local limit = Instance.new("UITextSizeConstraint")
	limit.MaxTextSize, limit.MinTextSize = most, 9
	limit.Parent = label
end

-- Draws one shown prompt; returns the cleanup for when it hides.
local function draw(prompt: ProximityPrompt, inputType: Enum.ProximityPromptInputType, screen: ScreenGui): () -> ()
	local connections: { RBXScriptConnection } = {}

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "Prompt"
	billboard.AlwaysOnTop = true
	billboard.Size = UDim2.fromOffset(TILE_WIDTH + 12, TILE_HEIGHT + 12)
	billboard.SizeOffset = Vector2.new(prompt.UIOffset.X / (TILE_WIDTH + 12), prompt.UIOffset.Y / (TILE_HEIGHT + 12))
	billboard.Active = true
	billboard.ResetOnSpawn = false
	billboard.Adornee = prompt.Parent :: Instance
	billboard.Parent = screen
	local size = if UIStyle.isTouchOnly() then PHONE_TILE elseif UIStyle.onTV() then UIStyle.screenScale() else 1
	if size ~= 1 then
		-- (its size and what is in it shrink, or on a TV grow, together)
		local scale = Instance.new("UIScale")
		scale.Name = "Fit"
		scale.Scale = size
		scale.Parent = billboard
		billboard.Size = UDim2.fromOffset((TILE_WIDTH + 12) * size, (TILE_HEIGHT + 12) * size)
		billboard.SizeOffset /= size
	end

	local ownScale = Instance.new("UIScale")
	local function isOwn(): boolean
		return prompt:GetAttribute("OccupantUserId") == Players.LocalPlayer.UserId
	end

	-- The tile: the panels' shape, gold frame and cut corners (a button, for touch and mouse clicks).
	local tile = Instance.new("TextButton")
	tile.Name = "Tile"
	tile.Text = ""
	tile.AutoButtonColor = false
	tile.BorderSizePixel = 0
	tile.BackgroundTransparency = 1
	tile.Position = UDim2.fromOffset(3, 3)
	tile.Size = UDim2.fromOffset(TILE_WIDTH, TILE_HEIGHT)
	tile.Parent = billboard
	ownScale.Name = "OwnRack"
	ownScale.Parent = tile
	UIShapes.cutFill(tile, 2, 12, UIShapes.Navy[1], UIShapes.Navy[2]).ZIndex = 0
	UIShapes.goldFrame(tile, 13, 3).ZIndex = 0

	local cap = UIStyle.frame(tile, "Key", UDim2.fromOffset(10, 10), UDim2.fromOffset(44, 44), C.yellow)
	UIStyle.stroke(cap, C.ink, 2)
	local capText = UIStyle.text(cap, "Text", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), SIZES.heading, C.ink,
		UIStyle.heading(), Enum.TextXAlignment.Center)
	capText.Text = keyText(prompt, inputType)
	if inputType == Enum.ProximityPromptInputType.Gamepad then
		-- (the controller's own picture of the button, not a letter in a yellow box)
		capText.Visible = false
		cap.BackgroundTransparency = 1
		for _, edge in ipairs(cap:GetChildren()) do
			if edge:IsA("UIStroke") then
				edge.Enabled = false
			end
		end
		local picture = Instance.new("ImageLabel")
		picture.Name = "Pad"
		picture.BackgroundTransparency = 1
		picture.Size = UDim2.fromScale(1, 1)
		picture.Image = Gamepad.picture(prompt.GamepadKeyCode)
		picture.ZIndex = cap.ZIndex + 1
		picture.Parent = cap
	end
	if #capText.Text > 1 then
		capText.TextSize = if #capText.Text > 3 then SIZES.small - 2 else SIZES.small
	end

	local object = UIStyle.text(tile, "Object", UDim2.fromOffset(64, 8), UDim2.new(1, -72, 0, 18), SIZES.small, C.muted)
	object.TextWrapped = false
	fitted(object, SIZES.small)
	local action = UIStyle.text(tile, "Action", UDim2.fromOffset(64, 26), UDim2.new(1, -72, 0, 28), SIZES.body, C.white,
		UIStyle.heading())
	action.TextWrapped = false
	fitted(action, SIZES.body)
	local function refreshText()
		local own = isOwn()
		ownScale.Scale = if own then OWN_RACK_SIZE else 1
		tile.Position = if own then UDim2.fromOffset(3 + TILE_WIDTH * (1 - OWN_RACK_SIZE) / 2, 3) else UDim2.fromOffset(3, 3)
		billboard.StudsOffset = if own then OWN_RACK_DROP else Vector3.zero
		object.Text = if own then "YOUR RACK" else string.upper(prompt.ObjectText)
		action.Text = if own then "Stop or change" else prompt.ActionText
		object.Visible = prompt.ObjectText ~= ""
		action.Position = if prompt.ObjectText ~= "" then UDim2.fromOffset(64, 26) else UDim2.fromOffset(64, 18)
	end
	refreshText()
	table.insert(connections, prompt:GetPropertyChangedSignal("ActionText"):Connect(refreshText))
	table.insert(connections, prompt:GetPropertyChangedSignal("ObjectText"):Connect(refreshText))
	table.insert(connections, prompt:GetAttributeChangedSignal("OccupantUserId"):Connect(refreshText))

	-- Never behind the menu bar (overnight play test 2026-12-29: at the Shop's low counter the tile hid under it): it slides
	-- up just enough to stand above it.
	local plain = billboard.SizeOffset
	table.insert(connections, RunService.RenderStepped:Connect(function()
		local anchor = billboard.Adornee
		local camera = Workspace.CurrentCamera
		local top = barTop()
		local raise = 0
		if top and camera and anchor and (anchor:IsA("BasePart") or anchor:IsA("Attachment")) then
			local at = if anchor:IsA("BasePart") then anchor.Position else (anchor :: Attachment).WorldPosition
			local point = camera:WorldToScreenPoint(at + camera.CFrame:VectorToWorldSpace(billboard.StudsOffset))
			local height = billboard.Size.Y.Offset
			local bottom = point.Y - plain.Y * height + height / 2
			raise = math.max(0, bottom - (top - 4)) / height
		end
		local want = Vector2.new(plain.X, plain.Y + raise)
		if (billboard.SizeOffset - want).Magnitude > 0.01 then
			billboard.SizeOffset = want
		end
	end))

	-- The hold bar along the bottom edge.
	local bar = UIStyle.frame(tile, "Hold", UDim2.new(0, 0, 1, -5), UDim2.new(0, 0, 0, 5), C.yellow)
	local tween: Tween? = nil
	local function resetBar()
		if tween then
			tween:Cancel()
			tween = nil
		end
		bar.Size = UDim2.new(0, 0, 0, 5)
	end
	table.insert(connections, prompt.PromptButtonHoldBegan:Connect(function()
		resetBar()
		if prompt.HoldDuration > 0 then
			local filling = TweenService:Create(bar, TweenInfo.new(prompt.HoldDuration, Enum.EasingStyle.Linear),
				{ Size = UDim2.new(1, 0, 0, 5) })
			tween = filling
			filling:Play()
		end
	end))
	table.insert(connections, prompt.PromptButtonHoldEnded:Connect(resetBar))
	table.insert(connections, prompt.Triggered:Connect(function()
		resetBar()
		cap.BackgroundColor3 = C.white
		task.delay(0.12, function()
			cap.BackgroundColor3 = C.yellow
		end)
	end))

	-- Touch and mouse: pressing the tile holds the prompt, letting go releases it.
	table.insert(connections, tile.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			prompt:InputHoldBegin()
		end
	end))
	table.insert(connections, tile.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.Touch or input.UserInputType == Enum.UserInputType.MouseButton1 then
			prompt:InputHoldEnd()
		end
	end))

	return function()
		for _, connection in ipairs(connections) do
			connection:Disconnect()
		end
		if tween then
			tween:Cancel()
		end
		billboard:Destroy()
	end
end

-- Switches a prompt to the Custom style, so this file draws it instead of Roblox.
local function adopt(instance: Instance)
	if instance:IsA("ProximityPrompt") then
		instance.Style = Enum.ProximityPromptStyle.Custom
	end
end

--[[
	Hides every prompt on this screen while any `reason` holds: an NPC conversation, a menu opened from one, a cut-scene
	(user 2026-11-21: "once your talking to one npc or any npcs, the Ui does not just stay on the screen"; the chef's
	"E Talk" tile sat over his own scene). Only this client's prompts; the server's prompts are untouched.
]]
local hideReasons: { [string]: boolean } = {}
function PromptController.hide(reason: string, hidden: boolean)
	hideReasons[reason] = if hidden then true else nil
	ProximityPromptService.Enabled = next(hideReasons) == nil
end

function PromptController.start()
	if started then
		return
	end
	started = true

	local player = Players.LocalPlayer
	local screen = Instance.new("ScreenGui")
	screen.Name = "Prompts"
	screen.ResetOnSpawn = false
	screen.Parent = player:WaitForChild("PlayerGui")

	for _, instance in ipairs(Workspace:GetDescendants()) do
		adopt(instance)
	end
	Workspace.DescendantAdded:Connect(adopt)

	local cleanups: { [ProximityPrompt]: () -> () } = {}
	ProximityPromptService.PromptShown:Connect(function(prompt, inputType)
		-- (a prompt with the attribute NoTile draws its own way: the meet's LEAVE sign fills a bar on the sign itself)
		if prompt.Style ~= Enum.ProximityPromptStyle.Custom or prompt:GetAttribute("NoTile") == true then
			return
		end
		local old = cleanups[prompt]
		if old then
			old()
		end
		cleanups[prompt] = draw(prompt, inputType, screen)
		local hidden: RBXScriptConnection
		hidden = prompt.PromptHidden:Connect(function()
			hidden:Disconnect()
			local cleanup = cleanups[prompt]
			if cleanup then
				cleanups[prompt] = nil
				cleanup()
			end
		end)
	end)
end

return PromptController
