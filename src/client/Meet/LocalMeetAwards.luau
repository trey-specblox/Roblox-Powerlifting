--!strict
--[[
	LocalMeetAwards
	Client / Meet

	The Local meet's awards ceremony on this player's screen (GAME_DESIGN.md
	§29.10 "Venue redesign and awards ceremony", user 2026-10-29: "when the user
	wins the meet they can have the camera pointing towards them on the podium",
	with theme songs and celebrations). When the server says it has started
	(LocalMeetRemotes.AWARDS), for everyone in the venue:
		- the camera shows the whole awards stage, glides in close on the winner,
		  then back out to the stage (LocalMeetConfig.Awards)
		- the crowd cheers and the winner's theme song plays
		- if THIS player won, their character does the winner's celebration
		- a new numbered State Champion badge (GAME_DESIGN §36.4) is revealed low on
		  the screen as the camera reaches the winner (ChampionBadge.reveal)
		- a top-3 State placing toward Nationals (GAME_DESIGN §36.4) shows on that lifter's
		  own screen only, after the badge (NationalsCard)
	The camera goes back to normal when the ceremony ends or the player leaves
	the venue. Display only: it decides and saves nothing.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local LocalMeetConfig = require(Shared:WaitForChild("Config"):WaitForChild("LocalMeetConfig"))
local LocalMeetRemotes = require(Shared:WaitForChild("Meet"):WaitForChild("LocalMeetRemotes"))
local ChampionBadge = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("ChampionBadge"))
local NationalsCard = require(script.Parent.Parent:WaitForChild("UI"):WaitForChild("NationalsCard"))

local MeetBottomPanel = require(script.Parent:WaitForChild("MeetBottomPanel"))
local MedalScene = require(script.Parent:WaitForChild("MedalScene"))

local LocalMeetAwards = {}

local SETTINGS = LocalMeetConfig.Awards
-- How high over the podium's top the shots look: about a standing winner's chest, and their face.
local CHEST_HEIGHT = 3
local FACE_HEIGHT = 4.4
-- The longest the Nationals card stays (seconds).
local NATIONALS_CARD_SECONDS = 5

-- Everything the running ceremony made, so stop() can undo it; `id` makes an older ceremony's timers do nothing.
local current: {
	id: number,
	sounds: { Sound },
	track: AnimationTrack?,
	tween: Tween?,
	leaving: RBXScriptConnection?,
	-- Ends the winning screen, if it is showing.
	endMedal: (() -> ())?,
	-- Ends the badge reveal, if one is showing.
	endReveal: (() -> ())?,
	-- Ends this player's Nationals card, if one is showing.
	endNationals: (() -> ())?,
}? = nil
local nextId = 0

-- A shot standing `distance` out from `target` along `facing` and `height` above it, looking at the target.
local function shot(target: Vector3, facing: Vector3, distance: number, height: number): CFrame
	local eye = target + facing * distance + Vector3.new(0, height, 0)
	return CFrame.lookAt(eye, target)
end

local function playSound(id: string, volume: number): Sound
	local sound = Instance.new("Sound")
	sound.Name = "AwardsSound"
	sound.SoundId = id
	sound.Volume = volume
	sound.Parent = SoundService
	sound:Play()
	return sound
end

--[[
	(Studio 2026-11-26: the State Champion card landed on top of the meet's bottom panel, MEET OVER and the total; UIs never
	overlap) the bottom panel makes way while the awards' cards are up, until the awards end. Returns how to put it back.
]]
local clearBottomPanel = MeetBottomPanel.clear

-- Whether the ceremony is on this screen now (RankMoment waits for it to end).
function LocalMeetAwards.isPlaying(): boolean
	return current ~= nil
end

-- Ends the ceremony on this screen: the camera back on the player, the music and celebration stopped.
function LocalMeetAwards.stop()
	local ceremony = current
	if ceremony == nil then
		return
	end
	current = nil
	if ceremony.tween then
		ceremony.tween:Cancel()
	end
	for _, sound in ipairs(ceremony.sounds) do
		sound:Destroy()
	end
	if ceremony.track then
		ceremony.track:Stop(0.3)
	end
	if ceremony.leaving then
		ceremony.leaving:Disconnect()
	end
	if ceremony.endMedal then
		ceremony.endMedal()
	end
	if ceremony.endReveal then
		ceremony.endReveal()
	end
	if ceremony.endNationals then
		ceremony.endNationals()
	end
	if ceremony.endClear then
		ceremony.endClear()
	end
	local camera = Workspace.CurrentCamera
	local character = Players.LocalPlayer.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		camera.CameraSubject = humanoid
	end
	camera.CameraType = Enum.CameraType.Custom
end

-- Starts the ceremony on this screen (the server's LocalMeetRemotes.AWARDS).
function LocalMeetAwards.play(moment: LocalMeetRemotes.AwardsMoment)
	LocalMeetAwards.stop()
	local player = Players.LocalPlayer
	if player:GetAttribute(LocalMeetConfig.VenueAttribute) == nil then
		return
	end
	nextId += 1
	local id = nextId
	local ceremony = { id = id, sounds = {} :: { Sound }, track = nil :: AnimationTrack?, tween = nil :: Tween?,
		leaving = nil :: RBXScriptConnection?, endReveal = nil :: (() -> ())?, endNationals = nil :: (() -> ())?,
		endClear = nil :: (() -> ())?, endMedal = nil :: (() -> ())? }
	local function clearForCard()
		if ceremony.endClear == nil then
			ceremony.endClear = clearBottomPanel()
		end
	end
	current = ceremony
	local function stillRunning(): boolean
		return current ~= nil and current.id == id
	end
	-- Leaving the venue (EXIT, dying) ends it at once.
	ceremony.leaving = player:GetAttributeChangedSignal(LocalMeetConfig.VenueAttribute):Connect(function()
		if player:GetAttribute(LocalMeetConfig.VenueAttribute) == nil and stillRunning() then
			LocalMeetAwards.stop()
		end
	end)

	local camera = Workspace.CurrentCamera
	local flat = Vector3.new(moment.stageFacing.X, 0, moment.stageFacing.Z)
	local facing = if flat.Magnitude > 0.01 then flat.Unit else Vector3.new(0, 0, -1)
	local stage = moment.stageCentre + Vector3.new(0, CHEST_HEIGHT, 0)
	local wide = shot(stage, facing, SETTINGS.WideShotDistance, 4)
	local function glide(to: CFrame, seconds: number)
		if not stillRunning() then
			return
		end
		if ceremony.tween then
			ceremony.tween:Cancel()
		end
		-- (the admin is filming with the free camera, AdminFreecam: this glide would be drawn over it)
		if camera:GetAttribute("FreeCamera") then
			return
		end
		local tween = TweenService:Create(camera, TweenInfo.new(seconds, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
			{ CFrame = to })
		ceremony.tween = tween
		tween:Play()
	end

	-- THE WINNING SCREEN FIRST (MedalScene, LocalMeetConfig.MedalMoment, off until the user says yes): a lifter on the podium sees
	-- themselves, everybody else the winner. Everything after it comes that much later, and the winner isn't shown close again.
	local medal: MedalScene.Medal? = nil
	local others: { MedalScene.Medal } = {}
	if moment.medals and LocalMeetConfig.medalMomentOn() and player:GetAttribute(LocalMeetConfig.VenueAttribute) ~= nil then
		for _, one in ipairs(moment.medals) do
			if one.figure and one.figure == player.Character then
				medal = one
			elseif one.place == 1 and medal == nil then
				medal = one
			end
		end
		for _, one in ipairs(moment.medals) do
			if one ~= medal then
				table.insert(others, one)
			end
		end
	end
	local function opening()
		if not stillRunning() then
			return
		end
		if camera:GetAttribute("FreeCamera") then
			return
		end
		camera.CFrame = shot(stage, facing, SETTINGS.WideShotDistance + 12, 9)
		glide(wide, SETTINGS.WideShotSeconds)
	end
	camera.CameraType = Enum.CameraType.Scriptable
	local lead = 0
	if medal then
		local times = LocalMeetConfig.MedalMoment.Times
		local showPanel = clearBottomPanel()
		local over = false
		local function after()
			if not over then
				over = true
				ceremony.endMedal = nil
				showPanel()
			end
		end
		local stopScene = MedalScene.play(medal, others, facing, function()
			after()
			-- (from where the winning screen ends, back to the whole podium and no further)
			glide(shot(stage, facing, SETTINGS.AfterMedalDistance, 3), 2.2)
		end)
		if stopScene then
			lead = times.Cover + times.Rise + times.Burst + times.Result
			ceremony.endMedal = function()
				after();
				(stopScene :: () -> ())()
			end
		else
			after()
		end
	end
	if lead == 0 then
		opening()
	end

	table.insert(ceremony.sounds, playSound(SETTINGS.CrowdCheerSoundId, SETTINGS.CheerVolume))
	local themeId = moment.themeSoundId
	if themeId then
		table.insert(ceremony.sounds, playSound(themeId, SETTINGS.ThemeVolume))
	end

	-- The winner's celebration, played by the winner's own client (so everyone sees it).
	local animationId = moment.celebrationAnimationId
	if animationId and moment.winnerUserId == player.UserId then
		local character = player.Character
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
		if animator then
			local animation = Instance.new("Animation")
			animation.AnimationId = animationId
			local ok, track = pcall(function()
				return animator:LoadAnimation(animation)
			end)
			if ok and track then
				track.Looped = true
				track.Priority = Enum.AnimationPriority.Action
				track:Play(0.2)
				ceremony.track = track
			end
		end
	end

	-- The close-up on the winner's face (their head if it is here, else above the gold top), then back out.
	local spot = moment.winnerSpot
	-- (whoever has just seen the winner in the winning screen doesn't get the same again, but for a new badge's card)
	if spot and not (lead > 0 and medal and medal.place == 1 and moment.championBadge == nil) then
		task.delay(lead + SETTINGS.WideShotSeconds, function()
			local face = spot.Position + Vector3.new(0, FACE_HEIGHT, 0)
			local winner = moment.winnerUserId and Players:GetPlayerByUserId(moment.winnerUserId)
			local head = winner and winner.Character and winner.Character:FindFirstChild("Head")
			if head and head:IsA("BasePart") then
				face = head.Position
			end
			-- (looking at a point below the face, from above it: face and medal both stand clear of the MEET OVER card, and
			-- the "#1" over their head is seen against the backdrop, not across the stage's sign, Studio 2026-12-23)
			glide(shot(face - Vector3.new(0, SETTINGS.CloseUpDrop, 0), facing, SETTINGS.CloseUpDistance, SETTINGS.CloseUpRise),
				SETTINGS.GlideSeconds)
		end)
		task.delay(lead + SETTINGS.WideShotSeconds + SETTINGS.CloseUpSeconds, function()
			glide(wide, SETTINGS.GlideSeconds * 1.5)
		end)
		-- A new State Champion badge: shown as the camera reaches the winner, through the close-up and the glide back.
		local badge = moment.championBadge
		if badge and typeof(badge.number) == "number" and typeof(badge.seasonLabel) == "string"
			and typeof(badge.name) == "string" then
			task.delay(lead + SETTINGS.WideShotSeconds + SETTINGS.GlideSeconds * 0.6, function()
				if stillRunning() then
					clearForCard()
					ceremony.endReveal = ChampionBadge.reveal(badge, moment.winnerName or "", SETTINGS.CloseUpSeconds + SETTINGS.GlideSeconds)
				end
			end)
		end
	end
	-- This player's own placing toward Nationals (GAME_DESIGN §36.4): after the badge's reveal, or in its place.
	local nationals = moment.nationals
	if nationals and typeof(nationals.placings) == "number" and typeof(nationals.target) == "number"
		and typeof(nationals.classLabel) == "string" then
		local hasReveal = spot ~= nil and moment.championBadge ~= nil
		local startAt = lead + SETTINGS.WideShotSeconds + SETTINGS.GlideSeconds * 0.6
			+ (if hasReveal then SETTINGS.CloseUpSeconds + SETTINGS.GlideSeconds + 0.5 else 0)
		local showFor = math.clamp(moment.seconds - startAt - 0.6, 2.5, NATIONALS_CARD_SECONDS)
		task.delay(startAt, function()
			if stillRunning() then
				clearForCard()
				ceremony.endNationals = NationalsCard.show(nationals, showFor)
			end
		end)
	end
	task.delay(moment.seconds, function()
		if stillRunning() then
			LocalMeetAwards.stop()
		end
	end)
end

return LocalMeetAwards
