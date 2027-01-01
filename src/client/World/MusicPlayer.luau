--!strict
--[[
	MusicPlayer
	Client / World

	THE GAME'S MUSIC (user 2026-12-26: "we definitely need more music"): one song for where the player is (MusicConfig.Places: the
	gym, the plaza, W Chews, the meets, State, Nationals), on their own speakers only. Walking from one place to another fades one into the other;
	everywhere the songs take turns, and a place goes on with its next one when they come back. It steps back while somebody talks to the player and on their turn at a meet, and goes quiet
	for cutscenes, a set's own theme, the treadmill's music game and the opening dream. Never a hard stop.

	The button beside the coins turns it off and on; the server keeps the choice with the save (MusicSettingService).

	PERFORMANCE: two sounds, looked at four times a second. A song loads when its place is first entered.
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local KitchenConfig = require(Config:WaitForChild("KitchenConfig"))
local LocalMeetConfig = require(Config:WaitForChild("LocalMeetConfig"))
local LocalRoomConfig = require(Config:WaitForChild("LocalRoomConfig"))
local MusicConfig = require(Config:WaitForChild("MusicConfig"))
local NationalsConfig = require(Config:WaitForChild("NationalsConfig"))
local StateArenaConfig = require(Config:WaitForChild("StateArenaConfig"))
local TutorialConfig = require(Config:WaitForChild("TutorialConfig"))

local ClientFolder = script.Parent.Parent
local MenuKeys = require(ClientFolder:WaitForChild("UI"):WaitForChild("MenuKeys"))
local UIFancy = require(ClientFolder:WaitForChild("UI"):WaitForChild("UIFancy"))
local UIStyle = require(ClientFolder:WaitForChild("UI"):WaitForChild("UIStyle"))
local CoachVoice = require(ClientFolder:WaitForChild("Meet"):WaitForChild("CoachVoice"))
local SetTheme = require(ClientFolder:WaitForChild("Meet"):WaitForChild("SetTheme"))

local MusicPlayer = {}

local LOOK_SECONDS = 0.25
local BUTTON = 44
local started = false

type Deck = { sound: Sound, song: string, level: number, goal: number, seconds: number }

-- Woken up from the tutorial's dream (client World/DreamScene), its last screen still on: the lobby's music is on already.
local function wokenUp(player: Player): boolean
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local dream = playerGui and playerGui:FindFirstChild("Dream")
	return dream ~= nil and dream:GetAttribute("WokenUp") == true
end

local function placeOf(player: Player, root: BasePart): string
	if wokenUp(player) then
		return "Plaza"
	end
	local at = root.Position
	if (at - StateArenaConfig.Origin).Magnitude < MusicConfig.BigHallStuds then
		return "State"
	elseif (at - NationalsConfig.HallOrigin).Magnitude < MusicConfig.BigHallStuds then
		return "Nationals"
	end
	if player:GetAttribute(LocalMeetConfig.HallAttribute) ~= nil or player:GetAttribute(LocalRoomConfig.InRoomAttribute)
		or player:GetAttribute(NationalsConfig.InHallAttribute) or player:GetAttribute(LocalMeetConfig.VenueAttribute) then
		return "Meet"
	end
	if (at - KitchenConfig.HallOrigin.Position).Magnitude < MusicConfig.WChewsStuds then
		return "WChews"
	end
	local low, high = MusicConfig.GymLow, MusicConfig.GymHigh
	if at.X > low.X and at.Y > low.Y and at.Z > low.Z and at.X < high.X and at.Y < high.Y and at.Z < high.Z then
		return "Gym"
	end
	-- (a meet's venue far from the campus that marks nobody yet: its music)
	return if at.Magnitude > 1500 then "Meet" else "Plaza"
end

-- How much of the music the moment leaves: 1, or a share of it (MusicConfig.Shares).
local function shareNow(player: Player): number
	local shares = MusicConfig.Shares
	local step = player:GetAttribute(TutorialConfig.StepAttribute)
	local playerGui = player:FindFirstChildOfClass("PlayerGui")
	local treadmill = playerGui and playerGui:FindFirstChild("CardioRhythm")
	if wokenUp(player) then
		return shares.Talk
	elseif step == "Dream" or player:GetAttribute("LoadingScreen") == true or (playerGui and playerGui:FindFirstChild("Dream"))
		or (treadmill and treadmill:IsA("ScreenGui") and treadmill.Enabled) or SetTheme.isPlaying() or MenuKeys.inScene("Suit")
		or player:GetAttribute(MusicConfig.OwnMusicAttribute) == true or player:GetAttribute(MusicConfig.DanceMusicAttribute) == true then
		return shares.Scene
	elseif CoachVoice.isTalking() or MenuKeys.inScene("Kitchen") or MenuKeys.inScene("Luck") then
		return shares.Talk
	elseif MenuKeys.isOnTurn() or MenuKeys.isLifting() then
		return shares.Turn
	end
	return 1
end

-- The button beside the coins; returns how it shows on or off.
local function button(player: Player, press: () -> ()): (boolean) -> ()
	local coins = player:WaitForChild("PlayerGui"):WaitForChild("Coins", 60)
	local badge = coins and coins:WaitForChild("Badge", 10)
	if badge == nil or not badge:IsA("GuiObject") then
		return function() end
	end
	local tile = UIFancy.make("TextButton", { Name = "Music", AutoButtonColor = false, Text = "", BackgroundColor3 = UIStyle.Colours.ink, BorderSizePixel = 0,
		Position = UDim2.new(1, 8, 0, 0), Size = UDim2.fromOffset(BUTTON, BUTTON), Parent = badge })
	local edge = UIFancy.outline(tile, 2, UIStyle.Colours.yellow)
	local icon = UIFancy.make("ImageLabel", { Name = "Icon", BackgroundTransparency = 1, AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(34, 34), Image = MusicConfig.Icon, Parent = tile })
	local slash = UIFancy.make("Frame", { Name = "Off", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Rotation = -45,
		Size = UDim2.fromOffset(46, 5), BackgroundColor3 = UIStyle.Colours.red, BorderSizePixel = 0, Visible = false, ZIndex = 3, Parent = tile })
	tile.Activated:Connect(press)
	return function(off: boolean)
		slash.Visible = off
		icon.ImageTransparency = if off then 0.55 else 0
		edge.Color = if off then UIStyle.Colours.muted else UIStyle.Colours.yellow
	end
end

function MusicPlayer.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer
	local remote = ReplicatedStorage:WaitForChild(MusicConfig.RemoteName) :: RemoteEvent
	local off = false
	local show: ((boolean) -> ())? = nil
	local function kept()
		off = player:GetAttribute(MusicConfig.OffAttribute) == true
		if show then
			show(off)
		end
	end
	player:GetAttributeChangedSignal(MusicConfig.OffAttribute):Connect(kept)
	task.spawn(function()
		show = button(player, function()
			off = not off
			if show then
				show(off)
			end
			remote:FireServer(off)
		end)
		kept()
	end)

	local decks: { Deck } = {}
	local fades = MusicConfig.FadeSeconds
	local place = ""
	local orders: { [string]: number } = {} -- (which song each place is on)
	local ready: { [string]: boolean } = {}
	-- Loaded before its turn, so one song runs into the other with no hole between them.
	local function load(song: string)
		if not ready[song] then
			ready[song] = true
			task.spawn(function()
				local sound = Instance.new("Sound")
				sound.SoundId = MusicConfig.Songs[song].id
				pcall(function()
					ContentProvider:PreloadAsync({ sound })
				end)
			end)
		end
	end
	local function following(at: string): number
		return (orders[at] or 0) % #MusicConfig.Places[at] + 1
	end
	-- Whether the song now playing is about to end.
	local function ending(song: string): boolean
		for _, deck in ipairs(decks) do
			if deck.song == song and deck.goal > 0 then
				local long = deck.sound.TimeLength
				return long > 2 * fades.cross and deck.sound.TimePosition > long - fades.cross
			end
		end
		return false
	end
	local function play(song: string)
		for _, deck in ipairs(decks) do
			if deck.song == song then
				deck.goal, deck.seconds = 1, fades.cross
			else
				deck.goal, deck.seconds = 0, fades.cross
			end
		end
		for _, deck in ipairs(decks) do
			if deck.song == song then
				return
			end
		end
		local sound = Instance.new("Sound")
		sound.Name = "Music_" .. song
		sound.SoundId = MusicConfig.Songs[song].id
		sound.Looped = true
		sound.Volume = 0
		sound.Parent = SoundService
		sound:Play()
		local deck: Deck = { sound = sound, song = song, level = 0, goal = 1, seconds = fades.cross }
		table.insert(decks, deck)
	end

	local since, share, shareGoal = LOOK_SECONDS, 0, 0
	RunService.Heartbeat:Connect(function(dt)
		since += dt
		if since >= LOOK_SECONDS then
			since = 0
			local root = player.Character and player.Character.PrimaryPart
			if root then
				local now = placeOf(player, root)
				local songs = MusicConfig.Places[now]
				shareGoal = if off then 0 else shareNow(player) * (if now == "Meet" or now == "State" or now == "Nationals" then MusicConfig.Shares.Meet else 1)
				if now ~= place then
					place = now
					-- (any song the first time, then the one after the last one heard here)
					orders[now] = if orders[now] then following(now) else math.random(#songs)
				elseif #songs > 1 and ending(songs[orders[now]]) then
					orders[now] = following(now)
				end
				if not off then
					play(songs[orders[now]])
					load(songs[following(now)])
				end
			end
		end
		-- everything glides: the moment's share, and one song into the other
		local step = dt / (if shareGoal > share then fades.up else fades.down)
		share = if shareGoal > share then math.min(share + step, shareGoal) else math.max(share - step, shareGoal)
		for i = #decks, 1, -1 do
			local deck = decks[i]
			local turn = dt / deck.seconds
			deck.level = if deck.goal > deck.level then math.min(deck.level + turn, 1) else math.max(deck.level - turn, 0)
			-- (an even cross-fade: as loud in the middle as at the ends)
			deck.sound.Volume = MusicConfig.Volume * (MusicConfig.Songs[deck.song].volume or 1) * share * math.sin(deck.level * math.pi / 2)
			if deck.goal == 0 and deck.level == 0 then
				deck.sound:Destroy()
				table.remove(decks, i)
			elseif share <= 0 and deck.sound.Playing and deck.goal > 0 then
				deck.sound:Pause() -- (it goes on from there afterwards)
			elseif share > 0 and not deck.sound.Playing then
				deck.sound:Resume()
			end
		end
	end)
end

return MusicPlayer
