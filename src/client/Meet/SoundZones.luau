--!strict
--[[
	SoundZones
	Client / Meet

	EACH PLATFORM IS A SOUND ZONE (user 2026-12-30: "if a player is watching at one zone to watch and spectate a specific lifter,
	they shouldn't be hearing the rack noises and sfx from another lifter from another platform, keep the voice chat screams, NOT the
	lifter built in screams"). With four racks lifting at once there were four theme songs, four crowds and four sets of plates.

	Which platform this player hears:
		1. the one they are lifting on;
		2. in the stands, the one whose watching zone (CheerConfig.ZoneTag, the cheering zones) they are in; in the lifters' area, the
		   one they are cheering for (MeetCheerBar says so with the attribute CheerRack);
		3. otherwise the nearest one.
	With the free camera it is where the camera is. Everything made at another platform is silent: bar, plates, the lifter's own
	yells, their theme, their celebration, the referees and the crowd's answer.
	NOT touched: people's own voice chat (it is no Sound), the hall's background, music, anything not at a platform.

	HOW: every sound at a platform goes through that platform's own volume knob, put inside the knob it already had (so a player's
	settings still count), and the knobs are turned up or down in FADE seconds as they walk from zone to zone. No script that makes a
	sound has to know of this.
	PERFORMANCE: only sounds that are playing are looked at, four times a second.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local CheerConfig = require(Config:WaitForChild("CheerConfig"))
local LocalMeetConfig = require(Config:WaitForChild("LocalMeetConfig"))

local SoundZones = {}

local STEP = 0.25
local FADE = 0.45
local AT_PLATFORM = 46 -- studs across from a rack: its platform, its walk-out and its way off (the warm-up racks are 52 away)
local LISTEN = 190 -- further than this from every platform nobody is watching one
local STAY = 4 -- studs another platform must be nearer before it takes over
local FREE_CAMERA = 40 -- the camera this far from the player's own lifter: they are looking from there

local mine: Instance? = nil
local knobs: { [SoundGroup]: { [Instance]: SoundGroup } } = {}
local baseOf: { [SoundGroup]: SoundGroup } = {}
local top: SoundGroup? = nil -- (for sounds that had no knob)
local playing: { [Sound]: boolean } = {}
local known: { [Sound]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local started = false

local function across(a: Vector3, b: Vector3): number
	return Vector2.new(a.X - b.X, a.Z - b.Z).Magnitude
end

local function placeOf(platform: Instance): Vector3
	return (platform :: Model):GetPivot().Position
end

local function nearest(at: Vector3, most: number): (Instance?, number)
	local best: Instance? = nil
	local bestD = most
	for _, platform in ipairs(CollectionService:GetTagged(CheerConfig.PlatformTag)) do
		if platform:IsA("Model") and platform:IsDescendantOf(Workspace) then
			local p = placeOf(platform)
			local d = across(p, at)
			if d < bestD and math.abs(p.Y - at.Y) < 90 then
				best, bestD = platform, d
			end
		end
	end
	return best, bestD
end

-- The platform a rack number stands for in the hall round `at`.
local function byNumber(number: number, at: Vector3): Instance?
	for _, zone in ipairs(CollectionService:GetTagged(CheerConfig.ZoneTag)) do
		if zone:IsA("BasePart") and zone:GetAttribute(CheerConfig.ZoneRackAttribute) == number and across(zone.Position, at) < 300 then
			local holder = zone.Parent
			for _, platform in ipairs(CollectionService:GetTagged(CheerConfig.PlatformTag)) do
				if holder and platform:IsDescendantOf(holder) then
					return platform
				end
			end
		end
	end
	return nil
end

local function choose(): Instance?
	local player = Players.LocalPlayer
	local character = player.Character
	local camera = Workspace.CurrentCamera
	local at: Vector3? = if character then character:GetPivot().Position else nil
	local free = camera and (at == nil or (camera.CFrame.Position - at).Magnitude > FREE_CAMERA)
	if character then
		local link = character:FindFirstChild("MeetRack")
		if link and link:IsA("ObjectValue") and link.Value and CollectionService:HasTag(link.Value, CheerConfig.PlatformTag) then
			return link.Value
		end
	end
	if free and camera then
		at = camera.CFrame.Position
	end
	if at == nil then
		return nil
	end
	if not free then
		for _, zone in ipairs(CollectionService:GetTagged(CheerConfig.ZoneTag)) do
			if zone:IsA("BasePart") then
				local p = zone.CFrame:PointToObjectSpace(at)
				if math.abs(p.X) <= zone.Size.X / 2 and math.abs(p.Y) <= zone.Size.Y / 2 and math.abs(p.Z) <= zone.Size.Z / 2 then
					local number = zone:GetAttribute(CheerConfig.ZoneRackAttribute)
					if zone:GetAttribute(CheerConfig.ZoneChoiceAttribute) == true then
						-- (one who lifts here and has picked nobody: the platform they lift on themselves)
						number = player:GetAttribute(CheerConfig.CheeringForAttribute) or player:GetAttribute(LocalMeetConfig.PlatformAttribute)
					end
					local platform = if typeof(number) == "number" then byNumber(number, at) else nil
					if platform then
						return platform
					end
				end
			end
		end
	end
	local best, bestD = nearest(at, LISTEN)
	if best and mine and best ~= mine and mine:IsDescendantOf(Workspace) and across(placeOf(mine), at) < bestD + STAY then
		return mine
	end
	return best
end

-- The platform a sound belongs to: its lifter's, else the one it is at.
local function platformOf(sound: Sound): Instance?
	local parent = sound.Parent
	local at: Vector3? = nil
	if parent and parent:IsA("BasePart") then
		at = parent.Position
	elseif parent and parent:IsA("Attachment") then
		at = parent.WorldPosition
	end
	if at == nil or parent == nil then
		return nil
	end
	local figure = parent:FindFirstAncestorOfClass("Model")
	local link = figure and figure:FindFirstChild("MeetRack")
	if link and link:IsA("ObjectValue") and link.Value and CollectionService:HasTag(link.Value, CheerConfig.PlatformTag) then
		return link.Value
	end
	local own = Players.LocalPlayer.Character
	if own and parent:IsDescendantOf(own) then
		return nil
	end
	return (nearest(at, AT_PLATFORM))
end

local function knobOf(base: SoundGroup?, platform: Instance): SoundGroup
	local under = base
	if under == nil then
		if top == nil then
			local made = Instance.new("SoundGroup")
			made.Name = "Platforms"
			made.Parent = SoundService
			top = made
		end
		under = top
	end
	local root = under :: SoundGroup
	local set = knobs[root]
	if set == nil then
		set = {}
		knobs[root] = set
	end
	local knob = set[platform]
	if knob == nil then
		local made = Instance.new("SoundGroup")
		made.Name = "Platform"
		made.Volume = if platform == mine then 1 else 0
		made.Parent = root
		baseOf[made] = root
		set[platform] = made
		knob = made
	end
	return knob
end

local function assign(sound: Sound)
	local now = sound.SoundGroup
	local base: SoundGroup? = now
	if now and baseOf[now] then
		base = baseOf[now]
	end
	if base == top then
		base = nil
	end
	local platform = platformOf(sound)
	local want = if platform then knobOf(base, platform) else base
	if want ~= now then
		sound.SoundGroup = want
	end
end

local function listen(sound: Sound)
	if known[sound] then
		return
	end
	known[sound] = true
	local function begin()
		playing[sound] = true
		assign(sound)
	end
	sound.Played:Connect(begin)
	sound.Resumed:Connect(begin)
	if sound.IsPlaying then
		begin()
	end
end

local function turn(to: Instance?)
	mine = to
	for _, set in pairs(knobs) do
		for platform, knob in pairs(set) do
			if not platform:IsDescendantOf(game) then
				continue
			end
			local volume = if platform == to then 1 else 0
			if knob.Volume ~= volume then
				TweenService:Create(knob, TweenInfo.new(FADE, Enum.EasingStyle.Sine), { Volume = volume }):Play()
			end
		end
	end
end

-- Whether something at `at` is heard: not at a platform at all, or at the one this player is watching.
function SoundZones.hears(at: Vector3): boolean
	local platform = nearest(at, AT_PLATFORM)
	return platform == nil or platform == mine
end

-- Whether this player hears what `figure` does: a lifter belongs to their own platform wherever they walk.
function SoundZones.hearsFigure(figure: Model, root: BasePart): boolean
	local link = figure:FindFirstChild("MeetRack")
	if link and link:IsA("ObjectValue") and link.Value and CollectionService:HasTag(link.Value, CheerConfig.PlatformTag) then
		return link.Value == mine
	end
	return figure == Players.LocalPlayer.Character or SoundZones.hears(root.Position)
end

-- The platform this player hears now, if they are at a meet.
function SoundZones.current(): Instance?
	return mine
end

function SoundZones.start()
	if started then
		return
	end
	started = true
	Workspace.DescendantAdded:Connect(function(d)
		if d:IsA("Sound") then
			listen(d)
		end
	end)
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("Sound") then
			listen(d)
		end
	end
	while true do
		task.wait(STEP)
		local to = choose()
		if to ~= mine then
			turn(to)
		end
		for sound in pairs(playing) do
			if sound.Parent == nil or not sound.IsPlaying then
				playing[sound] = nil
			else
				assign(sound)
			end
		end
	end
end

return SoundZones
