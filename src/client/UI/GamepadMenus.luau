--!strict
--[[
	GamepadMenus
	Client / UI

	EVERY SCREEN WITH A CONTROLLER (user 2026-12-28: "we have to optimize Console players"). Until now nothing on any screen was
	ever highlighted, so a console player could not press one button in the game, and could not even close Daily Rewards,
	which opens by itself. GAME_DESIGN "Playing with a controller".

		A SCREEN OPENS     its main button is highlighted in yellow; the stick or the D-pad moves the highlight (Roblox does
		                   the moving, and it stays inside the screen), A presses.
		B                  goes back: presses the screen's own BACK, CLOSE or X (Gamepad.onBack). On a screen with none it only
		                   lets go of the highlight, so the player can walk; Y takes it up again.
		Y                  with no screen open: up to the bottom menu bar (MEET first), and from there to the other buttons
		                   round the screen. B lets go. The bar shows the Y (HudBar).
		VIEW               in a meet or its hall: LEAVE / EXIT, whose circle shows it (UIStyle.exitButton). Elsewhere the same as Y.

	Never during a lift: the lift has the controller then. The menus' own code is untouched: a highlighted button's Activated
	fires as for a mouse. Only while a controller is in the player's hands; looked at ten times a second (a few lookups).
]]

local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")

local LiftAttemptController = require(script.Parent.Parent:WaitForChild("Lifting"):WaitForChild("LiftAttemptController"))
local Gamepad = require(script.Parent:WaitForChild("Gamepad"))
local CoachDialogue = require(script.Parent:WaitForChild("CoachDialogue"))
local HudBar = require(script.Parent:WaitForChild("HudBar"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))

local GamepadMenus = {}

local BACK_ACTION, BAR_ACTION = "RpfPadBack", "RpfPadBar"
-- Over the walking controls, under a lift's own buttons (High).
local PRIORITY = Enum.ContextActionPriority.High.Value - 10
local EVERY = 0.1

--[[
	The screens that take the highlight as they open: ScreenGui name -> its panels' names (the screen has other pieces that are
	always there), or an empty list for the whole of it. Any other screen's buttons are reached with Y.
]]
local PANEL = { "Panel", "Screen" }
local SCREENS: { [string]: { string } } = {
	Shop = PANEL, Store = PANEL, Settings = PANEL, Ranks = PANEL, Pass = PANEL, Stats = PANEL, Gear = PANEL, Teleport = PANEL, Luck = {}, Kitchen = {},
	EmoteWheel = PANEL, MeetPicker = PANEL, Quests = PANEL, Index = PANEL, DailyRewards = PANEL, AdminPanel = PANEL,
	TrainingMenu = { "Panel" }, CoachDialogue = {}, CoachLesson = {}, SkipWarning = {}, CrateInside = {}, CrateOpening = {},
	CelebrationViewer = {}, DuffelShop = {}, PremiumOffer = {}, StoreOffer = {}, BigMoment = {}, MeetInvitePopup = {},
	RoadCard = {}, PurchaseCard = { "Panel" }, LocalMeetWarmUp = {}, LocalMeet = { "Action" }, MockMeet = { "Action" }, Dream = { "LiftPanel" },
}
-- In a meet the highlight may leave the panel, for LEAVE in the corner and the cheers.
local OPEN = { LocalMeet = true, MockMeet = true }
-- A button of these names is a way out, not what a screen is for.
local WAYS_OUT = { Back = true, Close = true, Skip = true, Exit = true, Leave = true, Collapse = true }

local selecting: GuiObject? = nil -- the panel that has the highlight
local letGo = false -- B was pressed on a panel with no way back: it keeps its hands off until it closes
local onBar = false
local lastSpot: Vector2? = nil
local lastLoose: GuiObject? = nil -- the button highlighted at the last look with no panel open (a meet hall's EXIT)
local lastAimed: GuiObject? = nil -- where the tutorial's arrow pointed at the last look

local function middle(object: GuiObject): Vector2
	return object.AbsolutePosition + object.AbsoluteSize / 2
end

-- Every button really on the screen under `root`.
local function buttonsIn(root: Instance, view: Vector2, found: { GuiButton }): { GuiButton }
	for _, child in ipairs(root:GetChildren()) do
		if child:IsA("GuiObject") then
			if not child.Visible then
				continue
			end
			if child:IsA("GuiButton") and child.Active and child.Selectable and child.Interactable then
				local at, size = middle(child), child.AbsoluteSize
				if size.X > 4 and size.Y > 4 and at.X > 0 and at.Y > -60 and at.X < view.X and at.Y < view.Y then
					table.insert(found, child)
				end
			end
		end
		local before = #found
		buttonsIn(child, view, found)
		if child:IsA("ScrollingFrame") then
			-- A list with buttons in it is not one itself; one with only words is, so the stick can scroll it.
			child.Selectable = #found == before and child.AbsoluteCanvasSize.Y > child.AbsoluteWindowSize.Y + 1
		end
	end
	return found
end

local function isWayOut(button: GuiButton): boolean
	return WAYS_OUT[button.Name] == true or Gamepad.backOf(button) ~= nil
end

-- The button to start on: the one the tutorial's arrow points at, the one marked (attribute PadFirst), else the biggest that isn't a way out; near `spot` if given.
local function pick(found: { GuiButton }, view: Vector2, spot: Vector2?): GuiButton?
	local best, bestScore = nil :: GuiButton?, -math.huge
	for _, button in ipairs(found) do
		local size = button.AbsoluteSize
		local score
		if button == Gamepad.aimed() then
			return button
		elseif button:GetAttribute("PadFirst") == true then
			score = math.huge
		elseif spot then
			-- (PadLast: never where the highlight lands by itself, like the Inventory's empty slots after the last meal is eaten)
			score = -(middle(button) - spot).Magnitude - (if button:GetAttribute("PadLast") == true then 1e5 else 0)
		else
			-- (a cover the size of the screen is "press anywhere to close", not a choice; of equals, the first on the screen)
			score = math.min(size.X, 400) * math.min(size.Y, 120) - button.AbsolutePosition.Y * 0.5 - button.AbsolutePosition.X * 0.1
			if isWayOut(button) or size.X * size.Y > view.X * view.Y * 0.4 then
				score -= 1e6
			end
		end
		if best == nil or score > bestScore then
			best, bestScore = button, score
		end
	end
	return best
end

-- The top open panel, and its buttons.
local function topPanel(playerGui: PlayerGui, view: Vector2): (GuiObject?, { GuiButton })
	local best, bestOrder, buttons = nil :: any, -math.huge, {} :: { GuiButton }
	for name, panels in pairs(SCREENS) do
		for _, gui in ipairs(playerGui:GetChildren()) do
			if gui.Name ~= name or not gui:IsA("ScreenGui") or not gui.Enabled or gui.DisplayOrder < bestOrder then
				continue
			end
			local roots: { Instance } = {}
			if #panels == 0 then
				table.insert(roots, gui)
			end
			for _, panelName in ipairs(panels) do
				local panel = gui:FindFirstChild(panelName, true)
				if panel and panel:IsA("GuiObject") and panel.Visible then
					table.insert(roots, panel)
				end
			end
			for _, root in ipairs(roots) do
				local found = buttonsIn(root, view, {})
				if #found > 0 then
					best, bestOrder, buttons = root, gui.DisplayOrder, found
				end
			end
		end
	end
	return best, buttons
end

local function shown(object: GuiObject): boolean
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

-- The highlight can't wander out of an open panel into the screens behind it.
local function keepInside(root: any)
	root.SelectionGroup = true
	root.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	root.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	root.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	root.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
end

local function isOpen(panel: GuiObject): boolean
	local gui = panel:FindFirstAncestorOfClass("ScreenGui")
	return gui ~= nil and OPEN[gui.Name] == true
end

local function clear()
	if selecting or onBar then
		selecting, onBar, letGo, lastSpot = nil, false, false, nil
		GuiService.SelectedObject = nil
	end
end

local function look()
	local player = Players.LocalPlayer
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local camera = workspace.CurrentCamera
	if playerGui == nil or camera == nil then
		return
	end
	Gamepad.watchSkips(LiftAttemptController.isAttemptActive())
	if not Gamepad.active() or LiftAttemptController.isAttemptActive() or player:GetAttribute("LoadingScreen") == true then
		clear()
		return
	end
	local view = camera.ViewportSize
	local panel, buttons = topPanel(playerGui, view)
	local now = GuiService.SelectedObject
	if panel == nil then
		if selecting then
			clear()
		elseif onBar then
			if now == nil or not shown(now) then
				clear()
			end
		end
		-- (its screen went away under the highlight: Roblox then moves it to whatever is near. After a hall's EXIT that was
		-- the tutorial's SKIP, one more A from "SKIP ANYWAY", Studio 2026-12-28)
		if lastLoose and (lastLoose.Parent == nil or not shown(lastLoose)) then
			onBar = false
			GuiService.SelectedObject = nil
		end
		lastLoose = GuiService.SelectedObject
		return
	end
	lastLoose = nil
	onBar = false
	if panel ~= selecting then
		selecting, letGo, lastSpot = panel, false, nil
		if not isOpen(panel) then
			keepInside(panel)
		end
		now = nil
	end
	if letGo then
		return
	end
	-- (the arrow points at something new here: the highlight goes along)
	local aimed = Gamepad.aimed()
	if aimed ~= lastAimed then
		lastAimed = aimed
		if aimed and aimed ~= now and table.find(buttons, aimed :: any) then
			GuiService.SelectedObject = aimed
			return
		end
	end
	if now and (now:IsDescendantOf(panel) or isOpen(panel)) and shown(now) then
		lastSpot = middle(now)
		return
	end
	-- (the page changed under the highlight: the nearest button to where it was)
	local best = pick(buttons, view, lastSpot)
	if best and isOpen(panel) and isWayOut(best) then
		return -- (a meet's card with nothing to press yet: its LOCK IN or LIFT is still coming)
	end
	GuiService.SelectedObject = best
end

local function onBack(_: string, state: Enum.UserInputState): Enum.ContextActionResult
	if Gamepad.active() and selecting == nil and not LiftAttemptController.isAttemptActive() and state == Enum.UserInputState.Begin
		and Gamepad.pressSkip()
	then
		return Enum.ContextActionResult.Sink
	end
	if not Gamepad.active() or (selecting == nil and not onBar) then
		return Enum.ContextActionResult.Pass
	end
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Sink
	end
	local panel, camera = selecting, workspace.CurrentCamera
	if panel == nil or camera == nil then
		clear()
		return Enum.ContextActionResult.Sink
	end
	-- (a talk: B says bye, like walking away)
	local talk = panel:IsA("ScreenGui") and panel or panel:FindFirstAncestorOfClass("ScreenGui")
	if talk and talk.Name == "CoachDialogue" and CoachDialogue.close then
		CoachDialogue.close()
		return Enum.ContextActionResult.Sink
	end
	-- The way out drawn on top (a card opened over a menu closes before the menu does).
	local out: GuiButton? = nil
	local outHeight = -math.huge
	for _, button in ipairs(buttonsIn(panel, camera.ViewportSize, {})) do
		if isWayOut(button) then
			local height, at = 0, button :: Instance?
			while at and at:IsA("GuiObject") do
				height += at.ZIndex
				at = at.Parent
			end
			if height >= outHeight then
				out, outHeight = button, height
			end
		end
	end
	local press = if out then Gamepad.backOf(out) else nil
	if press then
		press()
	elseif out and GuiService.SelectedObject ~= out then
		GuiService.SelectedObject = out
	elseif isOpen(panel) then -- (in a meet the player may walk about; any other card stays highlighted until it's answered)
		letGo = true
		GuiService.SelectedObject = nil
	end
	return Enum.ContextActionResult.Sink
end

local function onBarButton(_: string, state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	if not Gamepad.active() or LiftAttemptController.isAttemptActive() then
		return Enum.ContextActionResult.Pass
	end
	if state ~= Enum.UserInputState.Begin then
		return Enum.ContextActionResult.Sink
	end
	-- (View: a meet's LEAVE, or its hall's EXIT)
	local leave = if input.KeyCode == Enum.KeyCode.ButtonSelect then Gamepad.leaveShown() else nil
	if leave and (selecting == nil or isOpen(selecting)) then
		letGo = false
		onBar = selecting == nil
		GuiService.SelectedObject = leave
		return Enum.ContextActionResult.Sink
	end
	if selecting then
		letGo = false
		return Enum.ContextActionResult.Sink
	elseif onBar then
		clear()
		return Enum.ContextActionResult.Sink
	end
	local playerGui, camera = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui"), workspace.CurrentCamera
	if playerGui == nil or camera == nil then
		return Enum.ContextActionResult.Pass
	end
	local first: GuiButton? = HudBar.button("Meets")
	if first and not shown(first) then
		first = HudBar.button("Inventory") or first -- (no MEET button in a meet's own hall)
	end
	local aimed = Gamepad.aimed()
	if aimed and aimed:IsA("GuiButton") and shown(aimed) and first and aimed:FindFirstAncestorOfClass("ScreenGui") == first:FindFirstAncestorOfClass("ScreenGui") then
		first = aimed -- (the tutorial's arrow points at this one)
	end
	if first == nil or not shown(first) then
		-- (a meet's strip, a scene's SKIP, the tutorial's card: whatever has a button now)
		first = pick(buttonsIn(playerGui, camera.ViewportSize, {}), camera.ViewportSize)
	end
	if first then
		onBar = true
		GuiService.SelectedObject = first
	end
	return Enum.ContextActionResult.Sink
end

-- The highlight: a thick yellow frame just outside the button.
local function makeHighlight(): Frame
	local frame = Instance.new("Frame")
	frame.Name = "PadHighlight"
	frame.BackgroundTransparency = 1
	frame.Position = UDim2.fromOffset(-5, -5)
	frame.Size = UDim2.new(1, 10, 1, 10)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = frame
	UIStyle.stroke(frame, UIStyle.Colours.yellow, 6)
	-- (a dark line outside it, so it stands out on a yellow or white button too)
	local rim = Instance.new("Frame")
	rim.Name = "Rim"
	rim.BackgroundTransparency = 1
	rim.Position = UDim2.fromOffset(-6, -6)
	rim.Size = UDim2.new(1, 12, 1, 12)
	local round = corner:Clone()
	round.CornerRadius = UDim.new(0, 17)
	round.Parent = rim
	UIStyle.stroke(rim, UIStyle.Colours.ink, 3)
	rim.Parent = frame
	-- (as thick as on a TV for this screen's size: in a small window it covered the words around the button)
	local line, dark = frame:FindFirstChildOfClass("UIStroke") :: UIStroke, rim:FindFirstChildOfClass("UIStroke") :: UIStroke
	local function fit()
		local camera = workspace.CurrentCamera
		local share = if camera then math.clamp(camera.ViewportSize.Y / 1080, 0.4, 2) else 1
		line.Thickness, dark.Thickness = 6 * share, 3 * share
		corner.CornerRadius, round.CornerRadius = UDim.new(0, 12 * share), UDim.new(0, 17 * share)
		frame.Position, frame.Size = UDim2.fromOffset(-5 * share, -5 * share), UDim2.new(1, 10 * share, 1, 10 * share)
		rim.Position, rim.Size = UDim2.fromOffset(-6 * share, -6 * share), UDim2.new(1, 12 * share, 1, 12 * share)
	end
	fit()
	GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(fit)
	return frame
end

function GamepadMenus.start()
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui") :: PlayerGui
	playerGui.SelectionImageObject = makeHighlight()
	-- (Roblox's own Select button highlights whatever comes first, seen or not: here it does what Y does)
	GuiService.AutoSelectGuiEnabled = false
	ContextActionService:BindActionAtPriority(BACK_ACTION, onBack, false, PRIORITY, Enum.KeyCode.ButtonB)
	ContextActionService:BindActionAtPriority(BAR_ACTION, onBarButton, false, PRIORITY, Enum.KeyCode.ButtonY,
		Enum.KeyCode.ButtonSelect)
	-- (Roblox darkens some buttons while they're highlighted: a yellow START looked switched off)
	local plain: GuiButton? = nil
	GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		if plain then
			plain.AutoButtonColor = true
			plain = nil
		end
		local now = GuiService.SelectedObject
		if now and now:IsA("GuiButton") and now.AutoButtonColor then
			now.AutoButtonColor = false
			plain = now
		end
	end)
	while true do
		task.wait(EVERY)
		look()
	end
end

return GamepadMenus
