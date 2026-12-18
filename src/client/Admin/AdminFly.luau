--!strict
--[[
	AdminFly
	Client / Admin

	FLY for the admin's own character (user 2026-12-14). The server decides: it sets the player attribute AdminFly only
	for admins (AdminService SetFly), and this flies only while that attribute is on. Turning it off (or the server taking
	it away) lets go and the character falls and lands normally.

		WASD          move along where the camera looks (the gamepad / phone stick works too, level)
		E or Space    up          Q or Ctrl    down
		Shift         hold for 2.5x faster
		speed         the panel's speed buttons (studs a second)

	While flying the character holds still in the air (no walk animation): a LinearVelocity carries it and an
	AlignOrientation keeps it upright, facing the camera. While the free camera is on, it hovers where it is.

	PERFORMANCE: one function a frame, only while flying.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local AdminFreecam = require(script.Parent:WaitForChild("AdminFreecam"))

local AdminFly = {}

local ATTRIBUTE = "AdminFly"
local STEP_NAME = "AdminFly"
local MIN_SPEED, MAX_SPEED = 5, 600
local EASE = 10

local localPlayer = Players.LocalPlayer
local speed = 60
-- The pieces added to the character while flying, to take off again.
local rig: { attachment: Attachment, velocity: LinearVelocity, align: AlignOrientation, humanoid: Humanoid,
	autoRotate: boolean }? = nil
local current = Vector3.zero

local function keyDown(key: Enum.KeyCode): boolean
	return UserInputService:IsKeyDown(key)
end

local function stopFlying()
	local was = rig
	rig = nil
	RunService:UnbindFromRenderStep(STEP_NAME)
	if was == nil then
		return
	end
	was.velocity:Destroy()
	was.align:Destroy()
	was.attachment:Destroy()
	if was.humanoid.Parent then
		was.humanoid.PlatformStand = false
		was.humanoid.AutoRotate = was.autoRotate
		was.humanoid:ChangeState(Enum.HumanoidStateType.Freefall)
	end
end

local function step(dt: number)
	local state = rig
	local camera = Workspace.CurrentCamera
	if state == nil or camera == nil then
		return
	end
	local wanted = Vector3.zero
	if not AdminFreecam.isOn() and UserInputService:GetFocusedTextBox() == nil then
		local look = camera.CFrame
		local move = Vector3.zero
		if keyDown(Enum.KeyCode.W) then move += look.LookVector end
		if keyDown(Enum.KeyCode.S) then move -= look.LookVector end
		if keyDown(Enum.KeyCode.D) then move += look.RightVector end
		if keyDown(Enum.KeyCode.A) then move -= look.RightVector end
		if move.Magnitude < 1e-3 then
			-- A stick (gamepad, phone): the humanoid's move direction, level.
			move = state.humanoid.MoveDirection
		end
		local up = 0
		if keyDown(Enum.KeyCode.E) or keyDown(Enum.KeyCode.Space) then up += 1 end
		if keyDown(Enum.KeyCode.Q) or keyDown(Enum.KeyCode.LeftControl) then up -= 1 end
		local direction = move + Vector3.new(0, up, 0)
		if direction.Magnitude > 1e-3 then
			local boost = if keyDown(Enum.KeyCode.LeftShift) or keyDown(Enum.KeyCode.RightShift) then 2.5 else 1
			wanted = direction.Unit * speed * boost
		end
		-- Face where the camera looks, level.
		local flat = Vector3.new(look.LookVector.X, 0, look.LookVector.Z)
		if flat.Magnitude > 1e-3 then
			state.align.CFrame = CFrame.lookAt(Vector3.zero, flat.Unit)
		end
	end
	current += (wanted - current) * (1 - math.exp(-EASE * dt))
	state.velocity.VectorVelocity = current
end

local function startFlying()
	if rig then
		return
	end
	local character = localPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local root = character and character:FindFirstChild("HumanoidRootPart")
	if humanoid == nil or root == nil or not root:IsA("BasePart") or humanoid.Health <= 0 then
		return
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "AdminFlyAttachment"
	attachment.Parent = root
	local velocity = Instance.new("LinearVelocity")
	velocity.Name = "AdminFlyVelocity"
	velocity.Attachment0 = attachment
	velocity.RelativeTo = Enum.ActuatorRelativeTo.World
	velocity.VelocityConstraintMode = Enum.VelocityConstraintMode.Vector
	velocity.MaxForce = math.huge
	velocity.VectorVelocity = Vector3.zero
	velocity.Parent = root
	local align = Instance.new("AlignOrientation")
	align.Name = "AdminFlyAlign"
	align.Mode = Enum.OrientationAlignmentMode.OneAttachment
	align.Attachment0 = attachment
	align.MaxTorque = math.huge
	align.Responsiveness = 30
	local look = root.CFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	align.CFrame = if flat.Magnitude > 1e-3 then CFrame.lookAt(Vector3.zero, flat.Unit) else CFrame.identity
	align.Parent = root
	rig = { attachment = attachment, velocity = velocity, align = align, humanoid = humanoid, autoRotate = humanoid.AutoRotate }
	humanoid.AutoRotate = false
	humanoid.PlatformStand = true
	current = Vector3.zero
	RunService:BindToRenderStep(STEP_NAME, Enum.RenderPriority.Input.Value + 1, step)
end

-- Follows the server's word (the attribute) and the character.
local function sync()
	if localPlayer:GetAttribute(ATTRIBUTE) == true then
		startFlying()
	else
		stopFlying()
	end
end

function AdminFly.isFlying(): boolean
	return rig ~= nil
end

function AdminFly.getSpeed(): number
	return speed
end

function AdminFly.setSpeed(value: number)
	speed = math.clamp(value, MIN_SPEED, MAX_SPEED)
end

local started = false
-- AdminPanel calls this once it knows the player is an admin. (For anyone else the server never sets the attribute.)
function AdminFly.start()
	if started then
		return
	end
	started = true
	localPlayer:GetAttributeChangedSignal(ATTRIBUTE):Connect(sync)
	localPlayer.CharacterAdded:Connect(function(character)
		stopFlying()
		character:WaitForChild("HumanoidRootPart", 10)
		task.wait(0.2)
		sync()
	end)
	localPlayer.CharacterRemoving:Connect(stopFlying)
	sync()
end

return AdminFly
