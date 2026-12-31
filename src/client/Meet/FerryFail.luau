--!strict
--[[
	FerryFail
	Client / Meet

	The Last Ferry set's miss, LAMP GOES OUT (References/Last Ferry Set Design.md). Acted over the usual fail animation for
	that lift and part (the server plays it, StationAnimationConfig.SetFails), so the bar, the spotters and the way the body
	gives in stay as they are; this adds the lantern on the floor, the mask, the face and one arm.

		0            the lantern stands on the floor by the lifter, lit; the lifter grits
		to `release` its flame gutters lower and lower as the lift slips
		release      it goes out: smoke, a breath of cold mist over the floor; the otter mask, if they wear it, slides down
		             off the hair over one eye. On the bench a forearm comes down over the face
		after        they push it back up (without it: wipe the brow) and laugh it off; the mist takes the lantern

	The server's attribute ActedFail says which lift, when the bar leaves the hands and how long the fail is.

	PERFORMANCE: one small model, one light, two emitters (about 40 soft puffs), for the players near.
]]

local CollectionService = game:GetService("CollectionService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local CelebrationConfig = require(Config:WaitForChild("CelebrationConfig"))
local StationAnimationConfig = require(Config:WaitForChild("StationAnimationConfig"))
local WorldFolder = script.Parent.Parent:WaitForChild("World")
local SceneFigure = require(WorldFolder:WaitForChild("SceneFigure"))
local Tools = require(WorldFolder:WaitForChild("SceneTools"))
local PlayerSettings = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("PlayerSettings"))

local V = Vector3.new
local rgb = Color3.fromRGB
local UP = Vector3.yAxis
local ease, mix, clamp01 = Tools.ease, Tools.mix, Tools.clamp01

local SMOKE = "rbxasset://textures/particles/smoke_main.dds"
local MIST = rgb(140, 162, 164)
local WARM, EMBER = rgb(255, 186, 84), rgb(255, 92, 34)
-- The flame's dips on its way out: seconds before the release, how deep, how long
-- (the sound track has a flutter at each).
local DIPS = { { 2.15, 0.45, 0.13 }, { 1.45, 0.65, 0.14 }, { 0.85, 0.80, 0.13 }, { 0.36, 0.92, 0.10 } }

local SOUNDS: { [string]: string } = StationAnimationConfig.SetFails.LampGoesOut.sounds or {}

local FerryFail = {}

local function flat(v: Vector3, otherwise: Vector3): Vector3
	local f = V(v.X, 0, v.Z)
	return if f.Magnitude > 0.2 then f.Unit else otherwise
end

local function LampFail(context: any): any
	local body, folder, figure = context.body, context.folder, context.figure
	local k: number = context.size
	local root = figure:FindFirstChild("HumanoidRootPart") :: BasePart
	local head = figure:FindFirstChild("Head") :: BasePart
	local face = { face = head and head:FindFirstChildOfClass("FaceControls") } :: any

	local lift, releaseText, lengthText = string.match(tostring(figure:GetAttribute("ActedFail")), "^(%a+),([%d%.]+),([%d%.]+)")
	local release: number = tonumber(releaseText) or 1.4
	local length: number = tonumber(lengthText) or 4.8
	local lying = lift == "Bench"

	-- Where the lantern stands: at the platform's front corner on the lifter's left. (Nearer the middle the mini-game's panel, the
	-- result card or the lifter's own knees covered it on the lifter's screen: a State meet in Studio, 2026-12-24.)
	local ahead = if lying then flat(-root.CFrame.UpVector, V(0, 0, -1)) else flat(root.CFrame.LookVector, V(0, 0, -1))
	local across = ahead:Cross(UP) -- (to the lifter's right, standing)
	local from = root.Position + (if lying then ahead * 1.0 - across * 4.4 else ahead * 3.2 - across * 4.8)
	local look = RaycastParams.new()
	look.FilterType = Enum.RaycastFilterType.Exclude
	look.FilterDescendantsInstances = { figure, folder }
	-- (the floor, not a foot of the rack nor a spotter)
	local rack = figure:FindFirstChild("MeetRack")
	if rack and rack:IsA("ObjectValue") and rack.Value then
		look:AddToFilter(rack.Value)
	end
	for _, spotter in ipairs(CollectionService:GetTagged("MeetSpotter")) do
		look:AddToFilter(spotter)
	end
	local under = Workspace:Raycast(from + UP * 0.5, V(0, -14, 0), look)
	local floor: Vector3 = if under then under.Position else V(from.X, body:floor().Position.Y, from.Z)

	local lantern: Model? = context.prop("Lantern", 1.35 * k)
	local lampPiece = lantern and lantern:FindFirstChild("Lantern_Light") :: BasePart?
	local lamp = lampPiece and lampPiece:FindFirstChildOfClass("PointLight")
	local warm = lampPiece and lampPiece.Color or WARM
	local flame = floor + UP * 0.6 * k
	if lantern then
		-- (its own zero is its ring: stood on its foot)
		local box, size = lantern:GetBoundingBox()
		local toFoot = lantern:GetPivot():PointToObjectSpace(box.Position).Y - size.Y / 2
		lantern:PivotTo(CFrame.lookAlong(floor - UP * toFoot, ahead) * CFrame.Angles(0, 0.4, 0))
		if lampPiece then
			flame = lampPiece.Position
		end
	end

	-- The mask, on its own weld: off the hair and down over the left eye.
	type Worn = { weld: Weld, up: CFrame, down: CFrame }
	local worn: { Worn } = {}
	local cordUp: BasePart?, cordDown: BasePart? = nil, nil
	local shell = figure:FindFirstChild("OtterMask_Shell", true)
	local shellWeld = shell and shell:FindFirstChildOfClass("Weld")
	if head and shell and shell:IsA("BasePart") and shellWeld then
		local s = head.Size
		-- (the mask looks along its own +Z: up and out on the hair, straight ahead over the face, hanging a little askew)
		local downAt = CFrame.new(-0.13 * s.X, 0.05 * s.Y, -0.5 * s.Z - 0.03 * k) * CFrame.Angles(0, math.pi, 0) * CFrame.Angles(0, 0, math.rad(13))
		local middle = shellWeld.C0
		for _, piece in ipairs((shell.Parent :: Instance):GetChildren()) do
			local weld = if string.sub(piece.Name, 1, 10) == "OtterMask_" and not string.find(piece.Name, "Cord", 1, true) then piece:FindFirstChildOfClass("Weld") else nil
			if weld then
				table.insert(worn, { weld = weld, up = weld.C0, down = downAt * middle:ToObjectSpace(weld.C0) })
			end
		end
		-- (its cord has two shapes, server Economy/WornProps: round the head as it sits on the hair, and as it hangs now)
		cordUp = (shell.Parent :: Instance):FindFirstChild("OtterMask_Cord") :: BasePart?
		cordDown = (shell.Parent :: Instance):FindFirstChild("OtterMask_CordDown") :: BasePart?
	end
	-- `down` 0 on the hair, 1 over the eye. Out and round the brow, never through it.
	local function mask(down: number)
		for _, piece in ipairs(worn) do
			local at = piece.up:Lerp(piece.down, down)
			local out = 0.16 * k * math.sin(math.pi * clamp01(down))
			piece.weld.C0 = at + V(0, 0.5, -0.86) * out
		end
		if cordUp and cordDown then
			cordUp.Transparency, cordDown.Transparency = if down > 0.6 then 1 else 0, if down > 0.6 then 0 else 1
		end
	end

	local function puffs(name: string, size: Vector3, props: { [string]: any }): (Part, ParticleEmitter)
		local at = Tools.spot(folder, name, size)
		local all: { [string]: any } = {
			Texture = SMOKE, Color = ColorSequence.new(MIST), LightEmission = 0, LightInfluence = 1, Brightness = 0.8,
			RotSpeed = NumberRange.new(-14, 14), Rotation = NumberRange.new(0, 360), Shape = Enum.ParticleEmitterShape.Box,
			ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward, ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume,
		}
		for key, value in pairs(props) do
			all[key] = value
		end
		return at, Tools.emitter(at, all)
	end
	local mistAt, mist = puffs("LampMist", V(1.4, 0.3, 1.4) * k, {
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.9 * k), NumberSequenceKeypoint.new(1, 2.6 * k) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.25, 0.55), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(0.9, 1.5), Speed = NumberRange.new(0.3, 1.2), Acceleration = V(0, 0.3, 0),
	})
	mistAt.CFrame = CFrame.new(floor + UP * 0.5 * k)
	local smokeAt, smoke = puffs("LampSmoke", V(0.1, 0.1, 0.1), {
		Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.18 * k), NumberSequenceKeypoint.new(1, 1.0 * k) }),
		Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) }),
		Lifetime = NumberRange.new(1.0, 1.6), Speed = NumberRange.new(1.0, 1.7), SpreadAngle = Vector2.new(9, 9), Color = ColorSequence.new(rgb(196, 196, 200)),
	})
	smokeAt.CFrame = CFrame.new(flame + UP * 0.35 * k)

	-- When the hand comes up to push it back, and when it has let go again.
	local push = math.max(release + 0.45, length - 2.1)
	local cameUp, wentOut, leftNow = false, false, false
	local played: { [string]: boolean } = {}
	local function sound(which: string)
		local id = SOUNDS[which]
		if id == nil or played[which] then
			return
		end
		played[which] = true
		local made = Instance.new("Sound")
		PlayerSettings.put(made, "Celebrations")
		made.SoundId = id
		made.Volume = CelebrationConfig.SoundtrackVolume * 0.9
		made.RollOffMode = Enum.RollOffMode.InverseTapered
		made.RollOffMinDistance, made.RollOffMaxDistance = CelebrationConfig.SoundNear, CelebrationConfig.SoundFar
		made.Parent = head or root
		made:Play()
		Debris:AddItem(made, 4)
	end
	local wisps = 0

	local function step(t: number, dt: number, _: number)
		-- The lantern ---------------------------------------------------------------------------
		local u = clamp01(t / release)
		local lit = 1 - 0.45 * u
		for _, dip in ipairs(DIPS) do
			lit *= 1 - dip[2] * math.exp(-((release - t - dip[1]) / dip[3]) ^ 2)
		end
		lit *= 1 - ease(release - 0.10, release + 0.06, t)
		local shown = ease(0, 0.28, t) * (1 - ease(length - 0.42, length - 0.12, t))
		if lantern then
			Tools.see(lantern, shown)
		end
		if lamp and lampPiece then
			lamp.Range, lamp.Brightness = 16 * k, 3.4 * lit * shown * (1 + 0.12 * math.sin(t * 27) * u)
			lamp.Color = WARM:Lerp(EMBER, u * u)
			lampPiece.Color = warm:Lerp(rgb(70, 46, 34), 1 - lit)
			lampPiece.Material = if lit > 0.06 then Enum.Material.Neon else Enum.Material.Glass
		end
		if not cameUp then
			cameUp = true
			mist:Emit(9)
		end
		if t > release and not wentOut then
			wentOut = true
			mist:Emit(12)
		end
		if t > release and t < release + 0.9 then
			wisps += dt * 15
			if wisps >= 1 then
				smoke:Emit(1)
				wisps -= 1
			end
		end
		if t > length - 0.55 and not leftNow then
			leftNow = true
			mist:Emit(12)
		end

		-- The mask: jolted loose as the bar goes, down with a little bounce; back up under the hand ----------
		local a = t - release
		local slid = 0
		if a > 0 then
			if #worn > 0 then
				sound("mask")
			end
			slid = clamp01(a / 0.26) ^ 2
			if a > 0.26 then
				slid = 1 - 0.10 * math.exp(-(a - 0.26) * 9) * math.abs(math.sin((a - 0.26) * 19))
			end
		end
		local raised = ease(push + 0.42, push + 0.80, t)
		mask(slid * (1 - raised))

		-- The laugh: the shoulders shake twice as the head goes back -------------------------------------
		if t > push + 0.60 then
			sound("laugh")
		end
		local laugh = ease(push + 0.66, push + 0.90, t) * (1 - ease(length - 0.40, length - 0.05, t))
		local shake = laugh * math.sin((t - push) * 25)
		body:turn("Waist", 1.6 * shake, 0, 0)
		body:turn("Neck", 9 * laugh + 2.2 * shake - 10 * ease(release, release + 0.3, t) * (1 - ease(push + 0.4, push + 0.8, t)), 0, 0)
		if t < release then
			SceneFigure.face(face, "calm", "grit", ease(0, 0.35, t))
		elseif t < push + 0.45 then
			SceneFigure.face(face, "grit", "wince", ease(release, release + 0.25, t))
		else
			SceneFigure.face(face, "wince", "joy", ease(push + 0.45, push + 0.85, t) * 0.9)
		end

		-- The arm --------------------------------------------------------------------------------
		local h: CFrame = body:head()
		local chest: CFrame = body:chest()
		local s = head.Size
		local rise = ease(push + 0.38, push + 0.80, t)
		local mine = ease(push, push + 0.38, t) * (1 - ease(push + 0.95, push + 1.40, t))
		-- (the flat of the hand under the mask's edge, then up and over the brow with it; fingers up and across)
		local front = -0.5 * s.Z - 0.42 * k
		local spot = h * V(mix(0.05, 0.02, rise) * s.X, mix(-0.10, 0.52, rise) * s.Y, mix(front, front + 0.10 * k, rise))
		local fingers = h:VectorToWorldSpace(V(-0.75, 0.66, 0.05))
		local palm = h:VectorToWorldSpace(V(0, mix(0.15, -0.35, rise), 1))
		local elbow = chest:VectorToWorldSpace(V(0.9, -0.55, -0.25))
		if lying then
			-- (on the bench the forearm lies over the eyes first)
			local over = ease(release + 0.12, release + 0.55, t)
			local onto = h * V(-0.42 * s.X, 0.16 * s.Y, -0.5 * s.Z - 0.46 * k)
			local u2 = ease(push, push + 0.38, t)
			spot = onto:Lerp(spot, u2)
			fingers = h:VectorToWorldSpace(V(-1, 0.10, 0)):Lerp(fingers, u2)
			palm = h:VectorToWorldSpace(V(0, 0.1, 1)):Lerp(palm, u2)
			elbow = chest:VectorToWorldSpace(V(0.9, 0.1, -0.5)):Lerp(elbow, u2)
			mine = over * (1 - ease(push + 0.95, push + 1.40, t))
		end
		if mine > 0 then
			body:hand("Right", spot, elbow, fingers, palm, mine)
		end
	end

	-- (a miss has no camera of its own; this is only for a close look at the scene by itself)
	local function view(_: number): (Vector3, Vector3)
		return floor + ahead * 6.5 * k + UP * 3.2 * k, root.Position
	end

	local function clean()
		for _, piece in ipairs(worn) do
			piece.weld.C0 = piece.up
		end
		if cordUp and cordDown then
			cordUp.Transparency, cordDown.Transparency = 0, 1
		end
		SceneFigure.face(face, "calm", "calm", 0)
	end
	return { step = step, view = view, clean = clean, over = true, fadeOut = 0.35 }
end

FerryFail.LampFail = LampFail

return FerryFail
