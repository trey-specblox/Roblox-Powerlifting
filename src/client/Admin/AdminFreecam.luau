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
	FOR VIDEOS (user 2026-12-29, the CINEMATIC page):
		K             drops a camera point where you are; P plays a smooth move through them all (FilmPath), P again stops it
		L             locks on to whoever is nearest the middle of the picture (it keeps them there while you fly round); L lets go
		F             follows them too: the camera travels with them
		G             the same take again (the page's last move); R plays it and the camera move together
		M             opens the CINEMATIC page (the mouse free), and M again flies on
		H             the screens off or on

	IT ALWAYS WINS (user 2026-12-29: "i cant freecam without my screen forcing my self to watch the walk out cutscene that takes
	control of my cam"): the picture is set again as the very last thing in a frame (`hold`), after every scene's own camera.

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
local ProximityPromptService = game:GetService("ProximityPromptService")

local FilmPath = require(script.Parent:WaitForChild("FilmPath"))
local UIStyle = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("UIStyle"))
local C = UIStyle.Colours

local AdminFreecam = {}

local RENDER_NAME = "AdminFreecam"
local HOLD_NAME = "AdminFreecamHold"
-- After every camera of the game's (the last of them, World/SceneCamera, goes at Last + 4).
local HOLD_PRIORITY = Enum.RenderPriority.Last.Value + 50
local LOCK_DEGREES = 25 -- how far from the middle of the picture L looks for somebody
local LOCK_EASE = 5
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
	Enum.KeyCode.Minus, Enum.KeyCode.Equals, Enum.KeyCode.Z, Enum.KeyCode.K, Enum.KeyCode.P, Enum.KeyCode.L, Enum.KeyCode.F,
	Enum.KeyCode.G, Enum.KeyCode.H, Enum.KeyCode.R, Enum.KeyCode.M }
-- Screens HIDE UI leaves alone (this module's own hint is the only one).
local HINT_NAME = "AdminFreecamHint"
local FRAME_NAME = "AdminFreecamFrame"

local on = false
local speed = 1
local hideUi = false
-- Z: the mouse free to click (no looking or moving, screens shown).
local pointerFree = false
local onChanged: { (boolean) -> () } = {}

-- What the camera was before, to put back.
local saved: { cameraType: Enum.CameraType, subject: Instance?, fov: number, mouseIcon: boolean, look: CFrame }? = nil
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
local promptsWere: boolean? = nil
-- The picture this frame, set again last of all (hold).
local shown: CFrame? = nil
-- A camera move under way, and how long one takes.
local playing: number? = nil
local pathSeconds = 8
-- Who the camera is locked on (their body), the smoothed point it looks at, and whether it travels with them.
local locked: Model? = nil
local lockAt: Vector3? = nil
local follow = false
-- HIDE ME: the player's own body out of their picture; its pieces.
local hideMe = false
local mine: { Instance } = {}
local mineAt = 0
local tallFrame = false
local frameGui: ScreenGui? = nil
local onTake: (() -> ())? = nil
local onPanel: ((boolean) -> ())? = nil
local note: string? = nil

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
		label.Size = UDim2.new(1, -24, 0, 26)
		label.TextTruncate = Enum.TextTruncate.AtEnd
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
		label.Text = if pointerFree then "FREECAM PAUSED  ·  MOUSE FREE  ·  Z OR M TO MOVE AGAIN  ·  SHIFT+F TO EXIT"
			elseif note then note
			else string.format("SPEED %.2gx  ·  WASD E Q  ·  K POINT (%d)  P PLAY  ·  L LOCK  F FOLLOW  ·  H HIDE UI  ·  M MENU  ·  SHIFT+F EXITS", speed,
				FilmPath.count())
	end
end

-- Every other screen off (and kept off: called each frame while HIDE UI is on), Roblox's own UI off.
local function holdUiHidden()
	local playerGui = Players.LocalPlayer:FindFirstChild("PlayerGui")
	if playerGui then
		for _, child in ipairs(playerGui:GetChildren()) do
			if child:IsA("ScreenGui") and child.Name ~= HINT_NAME and child.Name ~= FRAME_NAME and child.Enabled then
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
	-- (no "E Talk" tile in the picture)
	if promptsWere == nil then
		promptsWere = ProximityPromptService.Enabled
	end
	ProximityPromptService.Enabled = false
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
	if promptsWere ~= nil then
		ProximityPromptService.Enabled = promptsWere
		promptsWere = nil
	end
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

-- A line on the hint for a moment (nothing while the screens are hidden).
local function say(text: string)
	note = text
	showHint(on and (not hideUi or pointerFree))
	task.delay(2, function()
		if note == text then
			note = nil
			showHint(on and (not hideUi or pointerFree))
		end
	end)
end

-- The two dark sides that a tall 9:16 video (TikTok, Reels, Shorts) cuts away.
local function showFrame(show: boolean)
	if show and frameGui == nil then
		local gui = Instance.new("ScreenGui")
		gui.Name = FRAME_NAME
		gui.ResetOnSpawn = false
		gui.IgnoreGuiInset = true
		-- (under the admin panel, 20: the page stays bright)
		gui.DisplayOrder = 19
		for _, side in ipairs({ 0, 1 }) do
			local dark = Instance.new("Frame")
			dark.Name = if side == 0 then "Left" else "Right"
			dark.AnchorPoint = Vector2.new(side, 0)
			dark.Position = UDim2.fromScale(side, 0)
			dark.BackgroundColor3 = Color3.new(0, 0, 0)
			dark.BackgroundTransparency = 0.35
			dark.BorderSizePixel = 0
			dark.Parent = gui
		end
		gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		frameGui = gui
	elseif not show and frameGui then
		frameGui:Destroy()
		frameGui = nil
	end
	local camera = Workspace.CurrentCamera
	if frameGui and camera then
		local size = camera.ViewportSize
		local side = math.max(0, (size.X - size.Y * 9 / 16) / 2)
		for _, dark in ipairs(frameGui:GetChildren()) do
			(dark :: Frame).Size = UDim2.new(0, side, 1, 0)
		end
	end
end

-- The player's own body out of their own picture (only theirs), or back in it.
local function showMe(show: boolean)
	local now = os.clock()
	if not show and now - mineAt > 1 then
		mineAt = now
		local character = Players.LocalPlayer.Character
		table.clear(mine)
		for _, d in ipairs(if character then character:GetDescendants() else {}) do
			if d:IsA("BasePart") or d:IsA("Decal") or d:IsA("Beam") or d:IsA("ParticleEmitter") or d:IsA("Trail") then
				table.insert(mine, d)
			end
		end
	end
	for _, d in ipairs(mine) do
		pcall(function()
			(d :: any).LocalTransparencyModifier = if show then 0 else 1
		end)
	end
	if show then
		table.clear(mine)
		mineAt = 0
	end
end

local function chestOf(model: Model): Vector3?
	local part = model:FindFirstChild("UpperTorso") or model:FindFirstChild("HumanoidRootPart")
	return if part and part:IsA("BasePart") then part.Position else nil
end

local function lockOn()
	if locked then
		locked, lockAt, follow = nil, nil, false
		say("LET GO")
		return
	end
	local frame = shown
	if frame == nil then
		return
	end
	local best: Model?, least = nil, math.cos(math.rad(LOCK_DEGREES))
	local inSight = RaycastParams.new()
	inSight.FilterType = Enum.RaycastFilterType.Exclude
	inSight.RespectCanCollide = true
	for _, humanoid in ipairs(Workspace:QueryDescendants("Humanoid")) do
		local model = humanoid.Parent
		local chest = if model and model:IsA("Model") and not (hideMe and model == Players.LocalPlayer.Character) then chestOf(model) else nil
		if chest and (chest - frame.Position).Magnitude < 150 then
			local near = (chest - frame.Position).Unit:Dot(frame.LookVector)
			-- (only somebody in sight, never through a wall)
			if near > least then
				inSight.FilterDescendantsInstances = { model :: Instance }
				if Workspace:Raycast(frame.Position, (chest - frame.Position) * 0.97, inSight) == nil then
					best, least = model :: Model, near
				end
			end
		end
	end
	locked = best
	lockAt = if best then chestOf(best) else nil
	say(if best then "LOCKED ON " .. string.upper(best.Name) else "NOBODY THERE TO LOCK ON TO")
end

local function play()
	if playing then
		playing = nil
		say("STOPPED")
	elseif FilmPath.ready() then
		playing = 0
	else
		say("DROP TWO POINTS WITH K FIRST")
	end
end

-- The last word on the picture, after every scene's camera.
local function hold()
	local camera = Workspace.CurrentCamera
	if camera and shown then
		-- (LocalMeetAwards starts no glide of its own while this is on)
		camera:SetAttribute("FreeCamera", true)
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = fov
		camera.CFrame = shown
		camera.Focus = shown * CFrame.new(0, 0, -10)
	end
	if hideMe then
		showMe(false)
	end
	-- (a screen a scene switched on after `step` this frame: never seen, not even for one picture)
	if hideUi and not pointerFree then
		holdUiHidden()
	end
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

	-- LOCKED ON: where they are, smoothed, so a step or a jump of theirs never jolts the picture
	local target = if locked and locked.Parent then chestOf(locked) else nil
	if locked and target == nil then
		locked, lockAt, follow = nil, nil, false
	end
	if target then
		local from = lockAt or target
		local to = from + (target - from) * (1 - math.exp(-LOCK_EASE * dt))
		-- (put somewhere else at once, a walk back for the next take: there with them)
		if (target - from).Magnitude > 15 then
			to = target
		end
		if follow and (to - from).Magnitude < 15 then
			position += to - from
		end
		lockAt = to
	end
	local frame = CFrame.new(position) * rotation
	if playing then
		playing += dt
		frame, fov = FilmPath.at(playing / pathSeconds)
		position = frame.Position
		if playing >= pathSeconds then
			playing = nil
			velocity = Vector3.zero
		end
	end
	if lockAt and (lockAt - position).Magnitude > 0.5 then
		frame = CFrame.lookAt(position, lockAt)
	end
	if playing or lockAt then
		-- (the mouse carries on from here afterwards)
		pitch, yaw = frame:ToEulerAnglesYXZ()
		targetPitch, targetYaw = pitch, yaw
	end
	shown = frame
	showFrame(tallFrame)
	camera.CameraType = Enum.CameraType.Scriptable
	-- (the cutscenes' smoothing, World/CinemaSmoother, leaves the free camera alone)
	camera:SetAttribute("CinemaSmoothOff", true)
	camera.FieldOfView = fov
	camera.CFrame = frame
	-- Lighting, sound and streaming follow the focus (a scripted camera must set it).
	camera.Focus = frame * CFrame.new(0, 0, -10)
end

local function sink(_name: string, _state: Enum.UserInputState, input: InputObject): Enum.ContextActionResult
	-- (Shift+F is AdminPanel's: off again)
	if input.KeyCode == Enum.KeyCode.F and (keyDown(Enum.KeyCode.LeftShift) or keyDown(Enum.KeyCode.RightShift)) then
		return Enum.ContextActionResult.Pass
	end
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
			mouseIcon = UserInputService.MouseIconEnabled, look = camera.CFrame.Rotation }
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
		RunService:BindToRenderStep(HOLD_NAME, HOLD_PRIORITY, hold)
		showHint(not hideUi)
	else
		on = false
		pointerFree = false
		RunService:UnbindFromRenderStep(RENDER_NAME)
		RunService:UnbindFromRenderStep(HOLD_NAME)
		shown, playing, locked, lockAt, follow = nil, nil, nil, nil, false
		showFrame(false)
		showMe(true)
		ContextActionService:UnbindAction(SINK_ACTION)
		showHint(false)
		restoreUi()
		local was = saved
		saved = nil
		if camera then
			camera:SetAttribute("CinemaSmoothOff", nil)
			camera:SetAttribute("FreeCamera", nil)
		end
		if camera and was then
			camera.FieldOfView = was.fov
			-- Facing the way they were: the game's own camera goes on from the way this one looks.
			camera.CFrame = was.look + camera.CFrame.Position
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

-- FOR VIDEOS (the CINEMATIC page).
function AdminFreecam.getHideMe(): boolean
	return hideMe
end

function AdminFreecam.setHideMe(want: boolean)
	hideMe = want
	if not want then
		showMe(true)
	end
end

function AdminFreecam.getTallFrame(): boolean
	return tallFrame
end

function AdminFreecam.setTallFrame(want: boolean)
	tallFrame = want
	if not want then
		showFrame(false)
	end
end

function AdminFreecam.getPathSeconds(): number
	return pathSeconds
end

function AdminFreecam.setPathSeconds(value: number)
	pathSeconds = math.clamp(value, 1, 120)
end

function AdminFreecam.pointCount(): number
	return FilmPath.count()
end

function AdminFreecam.clearPoints()
	playing = nil
	FilmPath.clear()
	showHint(on and (not hideUi or pointerFree))
end

function AdminFreecam.isMouseFree(): boolean
	return on and pointerFree
end

-- Back to flying after the panel (as Z does).
function AdminFreecam.takeMouse()
	if on and pointerFree then
		pointerFree = false
		showHint(not hideUi)
	end
end

-- `callback`: what G does (the page's last move again).
function AdminFreecam.setTake(callback: () -> ())
	onTake = callback
end

-- `callback(show)`: M opens and closes the page.
function AdminFreecam.setPanel(callback: (boolean) -> ())
	onPanel = callback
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
	elseif on and input.KeyCode == Enum.KeyCode.M and onPanel and UserInputService:GetFocusedTextBox() == nil then
		pointerFree = not pointerFree
		if pointerFree then
			restoreUi()
		end
		-- (the page says what the keys do itself)
		showHint(not pointerFree and not hideUi)
		onPanel(pointerFree)
	elseif on and not pointerFree and UserInputService:GetFocusedTextBox() == nil then
		local key = input.KeyCode
		if key == Enum.KeyCode.K and shown then
			FilmPath.add(shown, fov)
			say(string.format("POINT %d", FilmPath.count()))
		elseif key == Enum.KeyCode.P then
			play()
		elseif key == Enum.KeyCode.L then
			lockOn()
		elseif key == Enum.KeyCode.F and not (keyDown(Enum.KeyCode.LeftShift) or keyDown(Enum.KeyCode.RightShift)) then
			if locked == nil then
				lockOn()
			end
			follow = locked ~= nil and not follow
			if locked then
				say(if follow then "FOLLOWING " .. string.upper(locked.Name) else "NOT FOLLOWING ANY MORE")
			end
		elseif key == Enum.KeyCode.G and onTake then
			onTake()
		elseif key == Enum.KeyCode.R then
			if onTake then
				onTake()
			end
			playing = nil
			play()
		elseif key == Enum.KeyCode.H then
			AdminFreecam.setHideUi(not hideUi)
		end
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
