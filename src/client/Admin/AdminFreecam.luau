--!strict
--[[
	AdminFreecam
	Client / Admin

	The admin's free camera for trailers (user 2026-12-14: "free roam with their camera and go through walls"). Only
	AdminPanel turns it on, and AdminPanel is only built for admins (the server says who is one). It moves nothing but
	this player's own view, so it needs no server check: the character stays where it was, its controls switched off.

		WASD          move (along where the camera looks)
		E / Q         up / down
		mouse         look (the pointer is locked to the middle while it is on)
		mouse wheel   slower / faster (also the panel's speed buttons)
		Shift / Ctrl  hold for 3x faster / 3x slower
		- / =         zoom out / in (field of view)
		Z             frees the mouse (the camera holds still and the screens come back, to click the admin panel:
		              SPAWN puts things where this camera looks); Z again to fly on
		Shift+F       on / off (AdminPanel binds it)

	Movement and turning are eased (smoothed), so slow moves look like a camera on a slider. HIDE UI switches off every
	screen on this player's display, Roblox's own (chat, player list) and the floating labels in the world (building
	names, name tags: BillboardGuis), and keeps them off while the camera is on; turning the camera off (or Z) puts back
	exactly what was showing. Signs painted on surfaces (SurfaceGuis) stay: they are part of the world.

	PERFORMANCE: one function a frame, only while it is on. A camera far from the character may show areas that haven't
	streamed in (if streaming is on): the parts nearest the character load first.
]]

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local StarterGui = game:GetService("StarterGui")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local UIStyle = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIStyle"))
local C = UIStyle.Colours

local AdminFreecam = {}

local RENDER_NAME = "AdminFreecam"
local SINK_ACTION = "AdminFreecamSink"
-- Studs a second at speed 1; the speed is a multiplier (panel buttons and the wheel).
local BASE_SPEED = 32
local MIN_SPEED, MAX_SPEED = 0.05, 20
local LOOK_SENSITIVITY = math.rad(0.22) -- per pixel of mouse movement
local MOVE_EASE = 6 -- higher = snappier
local TURN_EASE = 14
local MIN_FOV, MAX_FOV = 10, 100
local FOV_RATE = 30 -- degrees a second while - or = is held
-- The keys the camera uses: sunk while it is on, so the character and the hot keys don't get them.
local SINK_KEYS = { Enum.KeyCode.W, Enum.KeyCode.A, Enum.KeyCode.S, Enum.KeyCode.D, Enum.KeyCode.E, Enum.KeyCode.Q,
	Enum.KeyCode.Minus, Enum.KeyCode.Equals, Enum.KeyCode.Z }
-- Screens HIDE UI leaves alone (this module's own hint is the only one).
local HINT_NAME = "AdminFreecamHint"

local on = false
local speed = 1
local hideUi = false
-- Z: the mouse free to click (no looking or moving, screens shown).
local pointerFree = false
local onChanged: { (boolean) -> () } = {}

-- What the camera was before, to put back.
local saved: { cameraType: Enum.CameraType, subject: Instance?, fov: number, mouseIcon: boolean }? = nil
local yaw, pitch = 0, 0
local targetYaw, targetPitch = 0, 0
local position = Vector3.zero
local velocity = Vector3.zero
local fov = 70
-- HIDE UI: the screens switched off (to switch back on) and Roblox's own UI as it was.
local hiddenScreens: { [ScreenGui]: boolean } = {}
local coreSaved: { [Enum.CoreGuiType]: boolean }? = nil
-- Floating labels switched off, and the watchers that switch off new ones while hidden.
local hiddenLabels: { [BillboardGui]: boolean } = {}
local labelWatchers: { RBXScriptConnection } = {}
local hint: ScreenGui? = nil

local function controls(): any?
	local scripts = Players.LocalPlayer:FindFirstChild("PlayerScripts")
	local module = scripts and scripts:FindFirstChild("PlayerModule")
	if module and module:IsA("ModuleScript") then
		local ok, playerModule = pcall(require, module)
		if ok and playerModule then
			return (playerModule :: any):GetControls()
		end
	end
	return nil
end

local function showHint(show: boolean)
	if show and hint == nil then
		local gui = Instance.new("ScreenGui")
		gui.Name = HINT_NAME
		gui.ResetOnSpawn = false
		gui.DisplayOrder = 50
		local label = Instance.new("TextLabel")
		label.AnchorPoint = Vector2.new(0.5, 0)
		label.Position = UDim2.new(0.5, 0, 0, 8)
		label.Size = UDim2.fromOffset(680, 26)
		label.BackgroundColor3 = C.navyDeep
		label.BackgroundTransparency = 0.35
		label.BorderSizePixel = 0
		label.TextColor3 = C.white
		label.FontFace = UIStyle.font(Enum.FontWeight.Bold)
		label.TextSize = 14
		label.Name = "Text"
		label.Parent = gui
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 6)
		corner.Parent = label
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		hint = gui
	elseif not show and hint then
		hint:Destroy()
		hint = nil
	end
	if hint then
		local label = hint:FindFirstChild("Text") :: TextLabel
		label.Text = if pointerFree then "FREECAM PAUSED  ·  MOUSE FREE  ·  Z TO MOVE AGAIN  ·  SHIFT+F TO EXIT"
			else string.format("FREECAM  ·  SPEED %.2gx  ·  WASD / E Q / MOUSE / WHEEL  ·  Z FREES THE MOUSE  ·  SHIFT+F EXITS", speed)
	end
end

-- Every other screen off (and kept off: called each frame while HIDE UI is on), Roblox's own UI off.
local function holdUiHidden()
	local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	if playerGui then
		for _, child in ipairs(playerGui:GetChildren()) do
			if child:IsA("ScreenGui") and child.Name ~= HINT_NAME and child.Enabled then
				hiddenScreens[child] = true
				child.Enabled = false
			end
		end
	end
	if #labelWatchers == 0 then
		local function hideLabel(d: Instance)
			if d:IsA("BillboardGui") and d.Enabled then
				hiddenLabels[d] = true
				d.Enabled = false
			end
		end
		for _, root in ipairs({ Workspace :: Instance, playerGui }) do
			if root then
				for _, d in ipairs(root:GetDescendants()) do
					hideLabel(d)
				end
				table.insert(labelWatchers, root.DescendantAdded:Connect(hideLabel))
			end
		end
	end
	if coreSaved == nil then
		local was: { [Enum.CoreGuiType]: boolean } = {}
		for _, kind in ipairs(Enum.CoreGuiType:GetEnumItems()) do
			if kind ~= Enum.CoreGuiType.All then
				was[kind] = StarterGui:GetCoreGuiEnabled(kind)
			end
		end
		coreSaved = was
		pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
		end)
	end
end

local function restoreUi()
	for gui in pairs(hiddenScreens) do
		if gui.Parent then
			gui.Enabled = true
		end
	end
	table.clear(hiddenScreens)
	for _, watcher in ipairs(labelWatchers) do
		watcher:Disconnect()
	end
	table.clear(labelWatchers)
	for label in pairs(hiddenLabels) do
		if label.Parent then
			label.Enabled = true
		end
	end
	table.clear(hiddenLabels)
	local was = coreSaved
	if was then
		coreSaved = nil
		for kind, enabled in pairs(was) do
			pcall(function()
				StarterGui:SetCoreGuiEnabled(kind, enabled)
			end)
		end
	end
end

local function keyDown(key: Enum.KeyCode): boolean
	return UserInputService:IsKeyDown(key)
end

local function step(dt: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	-- Keep the pointer locked (the camera scripts or a closing menu may let it go), unless it was freed with Z.
	UserInputService.MouseBehavior = if pointerFree then Enum.MouseBehavior.Default else Enum.MouseBehavior.LockCenter
	UserInputService.MouseIconEnabled = pointerFree
	if hideUi and not pointerFree then
		holdUiHidden()
	end

	local typing = pointerFree or UserInputService:GetFocusedTextBox() ~= nil
	local delta = if pointerFree then Vector2.zero else UserInputService:GetMouseDelta()
	targetYaw -= delta.X * LOOK_SENSITIVITY * (fov / 70)
	targetPitch = math.clamp(targetPitch - delta.Y * LOOK_SENSITIVITY * (fov / 70), math.rad(-89), math.rad(89))
	local turn = 1 - math.exp(-TURN_EASE * dt)
	yaw += (targetYaw - yaw) * turn
	pitch += (targetPitch - pitch) * turn
	local rotation = CFrame.fromEulerAnglesYXZ(pitch, yaw, 0)

	local move = Vector3.zero
	if not typing then
		if keyDown(Enum.KeyCode.W) then move += Vector3.new(0, 0, -1) end
		if keyDown(Enum.KeyCode.S) then move += Vector3.new(0, 0, 1) end
		if keyDown(Enum.KeyCode.A) then move += Vector3.new(-1, 0, 0) end
		if keyDown(Enum.KeyCode.D) then move += Vector3.new(1, 0, 0) end
		if keyDown(Enum.KeyCode.E) then move += Vector3.new(0, 1, 0) end
		if keyDown(Enum.KeyCode.Q) then move += Vector3.new(0, -1, 0) end
		if keyDown(Enum.KeyCode.Minus) then fov = math.min(MAX_FOV, fov + FOV_RATE * dt) end
		if keyDown(Enum.KeyCode.Equals) then fov = math.max(MIN_FOV, fov - FOV_RATE * dt) end
	end
	local boost = 1
	if keyDown(Enum.KeyCode.LeftShift) or keyDown(Enum.KeyCode.RightShift) then boost *= 3 end
	if keyDown(Enum.KeyCode.LeftControl) or keyDown(Enum.KeyCode.RightControl) then boost /= 3 end
	-- Forward/sideways follow the look; up/down are straight up and down.
	local planar = Vector3.new(move.X, 0, move.Z)
	local world = rotation:VectorToWorldSpace(if planar.Magnitude > 0 then planar.Unit else Vector3.zero)
		+ Vector3.new(0, move.Y, 0)
	local wanted = (if world.Magnitude > 0 then world.Unit else Vector3.zero) * BASE_SPEED * speed * boost
	velocity += (wanted - velocity) * (1 - math.exp(-MOVE_EASE * dt))
	position += velocity * dt

	local frame = CFrame.new(position) * rotation
	camera.CameraType = Enum.CameraType.Scriptable
	-- (the cutscenes' smoothing, World/CinemaSmoother, leaves the free camera alone)
	camera:SetAttribute("CinemaSmoothOff", true)
	camera.FieldOfView = fov
	camera.CFrame = frame
	-- Lighting, sound and streaming follow the focus (a scripted camera must set it).
	camera.Focus = frame * CFrame.new(0, 0, -10)
end

local function sink(_name: string, _state: Enum.UserInputState, _input: InputObject): Enum.ContextActionResult
	return Enum.ContextActionResult.Sink
end

local function setOn(want: boolean)
	if want == on then
		return
	end
	local camera = Workspace.CurrentCamera
	if want then
		if camera == nil then
			return
		end
		on = true
		saved = { cameraType = camera.CameraType, subject = camera.CameraSubject, fov = camera.FieldOfView,
			mouseIcon = UserInputService.MouseIconEnabled }
		local start = camera.CFrame
		position = start.Position
		local x, y = start:ToEulerAnglesYXZ()
		pitch, yaw = x, y
		targetPitch, targetYaw = x, y
		velocity = Vector3.zero
		pointerFree = false
		fov = camera.FieldOfView
		local c = controls()
		if c then
			c:Disable()
		end
		ContextActionService:BindActionAtPriority(SINK_ACTION, sink, false, Enum.ContextActionPriority.High.Value + 50,
			table.unpack(SINK_KEYS))
		RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 1, step)
		showHint(not hideUi)
	else
		on = false
		pointerFree = false
		RunService:UnbindFromRenderStep(RENDER_NAME)
		ContextActionService:UnbindAction(SINK_ACTION)
		showHint(false)
		restoreUi()
		local was = saved
		saved = nil
		if camera then
			camera:SetAttribute("CinemaSmoothOff", nil)
		end
		if camera and was then
			camera.FieldOfView = was.fov
			camera.CameraType = if was.cameraType == Enum.CameraType.Scriptable then Enum.CameraType.Custom else was.cameraType
			local character = Players.LocalPlayer.Character
			local humanoid = character and character:FindFirstChildOfClass("Humanoid")
			camera.CameraSubject = if was.subject and was.subject.Parent then was.subject else humanoid
		end
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
		UserInputService.MouseIconEnabled = if was then was.mouseIcon else true
		local c = controls()
		if c then
			c:Enable()
		end
	end
	for _, callback in ipairs(onChanged) do
		task.spawn(callback, on)
	end
end

function AdminFreecam.isOn(): boolean
	return on
end

function AdminFreecam.setOn(want: boolean)
	setOn(want)
end

function AdminFreecam.toggle()
	setOn(not on)
end

function AdminFreecam.getSpeed(): number
	return speed
end

function AdminFreecam.setSpeed(value: number)
	speed = math.clamp(value, MIN_SPEED, MAX_SPEED)
	showHint(on and not hideUi)
end

function AdminFreecam.getHideUi(): boolean
	return hideUi
end

-- HIDE UI on or off; while the camera is on it takes effect at once.
function AdminFreecam.setHideUi(want: boolean)
	hideUi = want
	if on then
		if not want then
			restoreUi()
		end
		showHint(not want or pointerFree)
	end
end

-- `callback(isOn)` whenever the camera turns on or off (the panel's button follows it).
function AdminFreecam.onChanged(callback: (boolean) -> ())
	table.insert(onChanged, callback)
end

-- Z frees the mouse or takes it back (the key is sunk while the camera is on, so it reads the key itself).
UserInputService.InputBegan:Connect(function(input)
	if on and input.KeyCode == Enum.KeyCode.Z and UserInputService:GetFocusedTextBox() == nil then
		pointerFree = not pointerFree
		if pointerFree then
			restoreUi()
		end
		showHint(pointerFree or not hideUi)
	end
end)

-- The mouse wheel changes the speed while it is on (not while the mouse is free: it scrolls the panel then).
UserInputService.InputChanged:Connect(function(input)
	if on and not pointerFree and input.UserInputType == Enum.UserInputType.MouseWheel then
		AdminFreecam.setSpeed(speed * (if input.Position.Z > 0 then 1.25 else 0.8))
	end
end)

-- A respawn while it is on: the new character's controls start switched on, so switch them off again.
Players.LocalPlayer.CharacterAdded:Connect(function()
	if on then
		task.defer(function()
			local c = controls()
			if c and on then
				c:Disable()
			end
		end)
	end
end)

return AdminFreecam
