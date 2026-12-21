--!strict
--[[
	CelebrationCheer
	Client / Meet

	The hall keeps cheering while the lifter celebrates (user 2026-12-20: "while the lifter is celebrating their should
	still be cheering"). The crowd's answer to the lights is one 7 s recording, and the celebration only starts once the
	bar is racked and the lifter has stepped back, about 8 s later: the cheer died just as they threw their arms up.

		lifted   this player's own good lift (LiftJuice): the crowd stays up from the end of that first cheer until the
		         celebration starts
		begin    a celebration started on a lifter near this player (CelebrationFx): full cheering until it ends, with
		         single voices over it for this player's own. The function it returns ends it, and the crowd settles.

	The sound is the hall's own cheer (MeetSoundConfig CrowdCheer), so it matches the first cheer and the hall's
	background: two voices take turns on its steady middle part, crossfaded, so there is no loop seam to hear.
	Another lifter's celebration is quieter, one at a time, and never over this player's own: eight platforms lift at once.
	Numbers: MeetSoundConfig.CelebrationCheer. Audio only: it decides nothing.

	PERFORMANCE: two Sounds, made once; the frame loop runs only while the crowd is up.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local LocalMeetConfig = require(ConfigFolder:WaitForChild("LocalMeetConfig"))
local MeetSoundConfig = require(ConfigFolder:WaitForChild("MeetSoundConfig"))
local MeetSoundController = require(script.Parent:WaitForChild("MeetSoundController"))

local CelebrationCheer = {}

local CHEER = MeetSoundConfig.CelebrationCheer

type Voice = { sound: Sound, startedAt: number }

local attachment: Attachment? = nil
local voices: { Voice } = {}
local current = 1
local connection: RBXScriptConnection? = nil

-- Who the crowd is cheering, how loud it is now and should be, and when it gives up by itself.
local figure: Model? = nil
local isOwn = false
local level = 0
local wanted = 0
local endsAt = 0
local nextShoutAt = math.huge
-- One per cheer, so an old one's ending never stops a newer one.
local token = 0
-- One per own good lift, so its held cheer never starts after the celebration did (others' celebrations don't touch it).
local liftToken = 0

-- Only in a meet venue: the same celebrations also play in the lobby (the admin's PLAY ON ME).
local function inVenue(): boolean
	return Players.LocalPlayer:GetAttribute(LocalMeetConfig.VenueAttribute) ~= nil
end

local function make()
	if attachment then
		return
	end
	local cue = MeetSoundConfig.Cues.CrowdCheer
	local at = Instance.new("Attachment")
	at.Name = "CelebrationCheer"
	at.Parent = Workspace.Terrain
	attachment = at
	local group = SoundService:FindFirstChild("MeetSounds")
	for index = 1, 2 do
		local sound = Instance.new("Sound")
		sound.Name = "CelebrationCheer" .. index
		sound.SoundId = cue.id
		sound.Volume = 0
		sound.RollOffMode = Enum.RollOffMode.InverseTapered
		sound.RollOffMinDistance = cue.near
		sound.RollOffMaxDistance = cue.far
		if group and group:IsA("SoundGroup") then
			sound.SoundGroup = group
		end
		sound.Parent = at
		table.insert(voices, { sound = sound, startedAt = -math.huge })
	end
end

local function startVoice(index: number, now: number)
	local voice = voices[index]
	voice.startedAt = now
	voice.sound.Volume = 0
	voice.sound:Play()
	voice.sound.TimePosition = CHEER.ClipFrom + math.random() * CHEER.ClipSpread
end

-- One voice's share at this moment: up over the crossfade, steady, down over the crossfade.
local function share(voice: Voice, now: number): number
	local age = now - voice.startedAt
	if age < 0 or age > CHEER.PieceSeconds then
		return 0
	end
	return math.sqrt(math.clamp(math.min(age, CHEER.PieceSeconds - age) / CHEER.CrossfadeSeconds, 0, 1))
end

local function silence()
	if connection then
		connection:Disconnect()
		connection = nil
	end
	for _, voice in ipairs(voices) do
		voice.sound:Stop()
	end
	figure, level, wanted, isOwn = nil, 0, 0, false
	nextShoutAt = math.huge
end

-- (Heartbeat, not a tween: a window that isn't drawing freezes tweens, and the crowd would never stop.)
local function step(delta: number)
	local now = os.clock()
	local who = figure
	if who == nil or who.Parent == nil or now >= endsAt or not inVenue() then
		wanted = 0
		nextShoutAt = math.huge
	end
	local seconds = if wanted > level then CHEER.RiseSeconds else CHEER.SettleSeconds
	local change = delta / seconds
	level += math.clamp(wanted - level, -change, change)
	if level <= 0.001 and wanted == 0 then
		silence()
		return
	end
	local at = attachment
	if at and who and who.Parent then
		at.WorldPosition = who:GetPivot().Position
	end
	if now - voices[current].startedAt >= CHEER.PieceSeconds - CHEER.CrossfadeSeconds then
		current = current % #voices + 1
		startVoice(current, now)
	end
	for _, voice in ipairs(voices) do
		voice.sound.Volume = level * share(voice, now)
	end
	if who and now >= nextShoutAt then
		nextShoutAt = now + CHEER.ShoutGap[1] + math.random() * (CHEER.ShoutGap[2] - CHEER.ShoutGap[1])
		local shouts = MeetSoundConfig.goodShouts()
		if #shouts > 0 then
			MeetSoundController.playAt(shouts[math.random(1, #shouts)], who:GetPivot().Position)
		end
	end
end

local function raise(who: Model, own: boolean, volume: number, longest: number): number
	make()
	token += 1
	figure, isOwn, wanted, endsAt = who, own, volume, os.clock() + longest
	if connection == nil then
		level = 0
		startVoice(current, os.clock())
		connection = RunService.Heartbeat:Connect(step)
	end
	return token
end

-- This player just made a lift: the crowd stays up from the end of its first cheer until they celebrate.
function CelebrationCheer.lifted()
	liftToken += 1
	local mine = liftToken
	task.delay(CHEER.BridgeAfterSeconds, function()
		local character = Players.LocalPlayer.Character
		if liftToken ~= mine or character == nil or not inVenue() then
			return
		end
		raise(character, true, CHEER.BridgeVolume, CHEER.BridgeLongestSeconds)
	end)
end

--[[
	A celebration started on `who`: the crowd is up until the returned function is called (or LongestSeconds, whatever
	happens to it). Nothing outside a meet, or for someone else's while the crowd is already busy.
]]
function CelebrationCheer.begin(who: Model): () -> ()
	local function nothing() end
	if not inVenue() then
		return nothing
	end
	local own = who == Players.LocalPlayer.Character
	if not own and connection ~= nil and (isOwn or wanted > 0) then
		return nothing
	end
	if own then
		liftToken += 1
	end
	local startedAt = os.clock()
	local mine = raise(who, own, if own then CHEER.OwnVolume else CHEER.OthersVolume, CHEER.LongestSeconds)
	nextShoutAt = if own then startedAt + CHEER.ShoutGap[1] else math.huge
	return function()
		-- (a short one still gets a proper cheer)
		task.delay(math.max(0, CHEER.ShortestSeconds - (os.clock() - startedAt)), function()
			if token == mine then
				wanted = 0
				endsAt = 0
				nextShoutAt = math.huge
			end
		end)
	end
end

return CelebrationCheer
