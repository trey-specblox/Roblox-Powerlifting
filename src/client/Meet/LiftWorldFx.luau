--!strict
--[[
	LiftWorldFx
	Client / Meet

	The meet lift's bursts in the world, drawn by each player's own game for everyone near (plan approved 2026-12-20,
	References/Game Feel Study, effect 3 and 4; numbers in LiftJuiceConfig):

		onCue        the server's bar sounds (MeetSoundController hands every cue on): a deadlift set down or dropped
		             (BarThud1-4) throws a dust ring and a puff off the platform, bigger the heavier the bar; a bar
		             racked (BarRack) shakes a little chalk off the J-cups
		chalkHands   a made lift's lockout: chalk and a white ring off both hands (LiftJuice, the lifter's own game)
		recordPulse  a gym record fell (GymRecordAnnouncer): the hall's light pulses warm gold for everyone near the lifter

	Built from Roblox's own particle textures, as CelebrationFx is. Display only: decides and saves nothing.
	PERFORMANCE: one pool of emitters made once at start (an emitter can't Emit the moment it is made); bursts use Emit,
	nothing is left emitting. Out of WorldCullStuds of the camera nothing is drawn. One ColorCorrectionEffect for the pulse.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local LiftJuiceConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("LiftJuiceConfig"))

local LiftWorldFx = {}

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local RING = "rbxasset://textures/particles/explosion01_shockwave_main.dds"
local WHITE = Color3.fromRGB(255, 252, 240)
local CHALK = Color3.fromRGB(246, 246, 240)
local DUST = Color3.fromRGB(160, 148, 128)

type Pool = {
	floor: Attachment,
	floorRing: ParticleEmitter,
	floorDust: ParticleEmitter,
	hands: { Attachment },
	handChalk: { ParticleEmitter },
	handRing: { ParticleEmitter },
}

local pool: Pool? = nil
local tint: ColorCorrectionEffect? = nil
local tintTween: Tween? = nil

local function fade(from: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, from), NumberSequenceKeypoint.new(1, 1) })
end

local function grow(from: number, to: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, from), NumberSequenceKeypoint.new(1, to) })
end

local function emitter(parent: Attachment, props: { [string]: any }): ParticleEmitter
	local made = Instance.new("ParticleEmitter")
	made.Enabled = false
	made.Rate = 0
	made.LightInfluence = 0.2
	for key, value in pairs(props) do
		(made :: any)[key] = value
	end
	made.Parent = parent
	return made
end

local function holder(name: string): Attachment
	local made = Instance.new("Attachment")
	made.Name = name
	made.Parent = Workspace.Terrain
	return made
end

local function build(): Pool
	local floor = holder("LiftFx_Floor")
	-- Flat on the floor: a particle moving straight up, faced across its motion, lies flat (CelebrationFx's ring).
	local floorRing = emitter(floor, {
		Texture = RING, Color = ColorSequence.new(DUST), Size = grow(1, 7), Transparency = fade(0.1),
		Lifetime = NumberRange.new(0.5, 0.5), Speed = NumberRange.new(0.05, 0.05), SpreadAngle = Vector2.new(0, 0),
		EmissionDirection = Enum.NormalId.Top, Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
	})
	local floorDust = emitter(floor, {
		Texture = SMOKE, Color = ColorSequence.new(DUST), Size = grow(0.7, 2.6), Transparency = fade(0.35),
		Lifetime = NumberRange.new(0.6, 1.1), Speed = NumberRange.new(3, 7), SpreadAngle = Vector2.new(85, 85),
		EmissionDirection = Enum.NormalId.Top, Acceleration = Vector3.new(0, -1.5, 0), Drag = 4,
		Rotation = NumberRange.new(0, 360), RotSpeed = NumberRange.new(-30, 30),
	})
	local made: Pool = { floor = floor, floorRing = floorRing, floorDust = floorDust, hands = {}, handChalk = {}, handRing = {} }
	for index = 1, 2 do
		local hand = holder("LiftFx_Hand" .. index)
		table.insert(made.hands, hand)
		table.insert(made.handChalk, emitter(hand, {
			Texture = SMOKE, Color = ColorSequence.new(CHALK), Size = grow(0.4, 1.5), Transparency = fade(0.2),
			Lifetime = NumberRange.new(0.5, 0.9), Speed = NumberRange.new(0.6, 2), SpreadAngle = Vector2.new(180, 180),
			Drag = 3, RotSpeed = NumberRange.new(-40, 40), Rotation = NumberRange.new(0, 360),
		}))
		table.insert(made.handRing, emitter(hand, {
			Texture = RING, Color = ColorSequence.new(WHITE), Size = grow(0.5, 3.6), Transparency = fade(0.2),
			Lifetime = NumberRange.new(0.3, 0.3), Speed = NumberRange.new(0, 0), LightEmission = 0.6,
			Orientation = Enum.ParticleOrientation.FacingCamera,
		}))
	end
	return made
end

local function nearCamera(at: Vector3): boolean
	local camera = Workspace.CurrentCamera
	return camera ~= nil and (camera.CFrame.Position - at).Magnitude <= LiftJuiceConfig.Hit.WorldCullStuds
end

-- The floor straight under `at` (the platform), or `at` itself if nothing is found within a few studs.
local function floorUnder(at: Vector3): Vector3
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	local ignore: { Instance } = {}
	for _, player in ipairs(Players:GetPlayers()) do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	local hit = Workspace:Raycast(at + Vector3.new(0, 2, 0), Vector3.new(0, -8, 0), params)
	return if hit then hit.Position + Vector3.new(0, 0.06, 0) else at
end

-- A burst of dust and a ring on the floor under `at`; `size` 1 for a light bar up to about 2 for a massive one.
local function floorBurst(at: Vector3, size: number)
	local made = pool
	if made == nil or not nearCamera(at) then
		return
	end
	made.floor.WorldPosition = floorUnder(at)
	made.floorRing.Size = grow(1 * size, 7 * size)
	made.floorDust.Size = grow(0.7 * size, 2.6 * size)
	made.floorRing:Emit(1)
	made.floorDust:Emit(math.floor(10 * size))
end

-- Set by LiftJuice: told when a bar comes down on THIS player's platform (a caught or dropped bar), with the cue's name.
LiftWorldFx.onOwnBarDown = nil :: ((cue: string) -> ())?

-- How close (studs) a bar cue must be to this player's character to be their own bar (MeetSoundController's measure).
local OWN_BAR_STUDS = 22

-- A server bar sound just played at `at` (MeetSoundController): the dust that goes with it.
function LiftWorldFx.onCue(name: string, at: Vector3)
	local own = LiftWorldFx.onOwnBarDown
	if own and (name == "BarCaught" or string.match(name, "^BarThud%d$")) then
		local character = Players.LocalPlayer.Character
		if character and (character:GetPivot().Position - at).Magnitude <= OWN_BAR_STUDS then
			own(name)
		end
	end
	local tier = string.match(name, "^BarThud(%d)$")
	if tier then
		floorBurst(at, 0.8 + (tonumber(tier) :: number) * 0.3)
	elseif name == "BarRack" then
		local made = pool
		if made and nearCamera(at) then
			made.hands[1].WorldPosition = at
			made.handChalk[1]:Emit(5)
		end
	end
end

-- A made lift's lockout on the lifter's own screen: chalk and a white ring off both hands.
function LiftWorldFx.chalkHands(character: Model)
	local made = pool
	if made == nil then
		return
	end
	for index, name in ipairs({ "LeftHand", "RightHand" }) do
		local hand = character:FindFirstChild(name)
		if hand and hand:IsA("BasePart") and nearCamera(hand.Position) then
			made.hands[index].WorldPosition = hand.Position
			made.handChalk[index]:Emit(9)
			made.handRing[index]:Emit(1)
		end
	end
end

-- A gym record fell: the hall's light pulses warm gold for a moment, for everyone near the record setter.
function LiftWorldFx.recordPulse(userId: number)
	local player = Players:GetPlayerByUserId(userId)
	local character = player and player.Character
	local camera = Workspace.CurrentCamera
	if character == nil or camera == nil then
		return
	end
	local ladder = LiftJuiceConfig.Ladder
	if (character:GetPivot().Position - camera.CFrame.Position).Magnitude > ladder.RecordPulseStuds then
		return
	end
	local effect = tint
	if effect == nil or effect.Parent == nil then
		effect = Instance.new("ColorCorrectionEffect")
		effect.Name = "LiftFx_RecordPulse"
		effect.Enabled = true
		effect.Parent = camera
		tint = effect
	end
	local running = tintTween
	if running then
		running:Cancel()
	end
	local pulse = effect :: ColorCorrectionEffect
	pulse.TintColor = ladder.RecordTint
	pulse.Brightness = 0.06
	local back = TweenService:Create(pulse, TweenInfo.new(ladder.RecordPulseSeconds, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
		{ TintColor = Color3.new(1, 1, 1), Brightness = 0 })
	tintTween = back
	back:Play()
	floorBurst(character:GetPivot().Position, 1.2)
end

function LiftWorldFx.start()
	if pool == nil then
		pool = build()
	end
end

return LiftWorldFx
