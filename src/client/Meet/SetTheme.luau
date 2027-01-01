--!strict
--[[
	SetTheme
	Client / Meet

	Keeps a gear set's theme (SetThemeConfig) playing on a lifter without a break, from the walk-out to the end of the way off.
	The server marks the lifter for the whole attempt (attributes SetTheme and SetThemeSince, server Meet/MeetEntrance.keepTheme);
	a move played on its own (the admin panel, a set celebration after another walk-out) keeps it going for its own length.
	Whatever comes next goes on with the music that is already playing: it never starts over.

	PERFORMANCE: one sound per lifter who has a theme, looked at ten times a second while it plays.
]]

local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local CelebrationConfig = require(Config:WaitForChild("CelebrationConfig"))
local SetThemeConfig = require(Config:WaitForChild("SetThemeConfig"))
local PlayerSettings = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("PlayerSettings"))
local SoundZones = require(script.Parent:WaitForChild("SoundZones"))

local SetTheme = {}

local MARK, SINCE = "SetTheme", "SetThemeSince"
-- Between one move and the next (the mark's own way here, a celebration and the way off after it).
local GAP_SECONDS = 0.9

-- (server MeetEntrance.gymTheme: a gym rack's theme is faint)
local IN_GYM = "SetThemeInGym"

-- (server PurchaseShow: the scene of something they just bought)
local BOUGHT = "ShowKind"

type Playing = { keepUntil: number, reach: number, root: BasePart, fade: number, ending: boolean?, sounding: boolean? }
local playing: { [Model]: Playing } = {}

local function run(figure: Model, root: BasePart, mine: Playing, theme: SetThemeConfig.Theme, startedAt: number)
	local sound = Instance.new("Sound")
	sound.Name = "SetTheme"
	PlayerSettings.put(sound, "SetSongs")
	sound.SoundId = theme.id
	sound.Volume = 0
	sound.Looped = true
	sound.PlaybackRegionsEnabled = true
	sound.LoopRegion = NumberRange.new(theme.loopFrom, theme.loopTo)
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	local inGym = figure:GetAttribute(IN_GYM) == true
	sound.RollOffMinDistance = if inGym then SetThemeConfig.InGymNear else CelebrationConfig.SoundNear
	sound.RollOffMaxDistance = mine.reach
	sound.Parent = root
	local function wanted(): boolean
		return figure.Parent ~= nil and root.Parent ~= nil and (figure:GetAttribute(MARK) ~= nil or os.clock() < mine.keepUntil)
	end
	if not sound.IsLoaded then
		local stopAt = os.clock() + 8
		repeat
			task.wait(0.05)
		until sound.IsLoaded or os.clock() > stopAt or not wanted()
	end
	if not wanted() then
		sound:Destroy()
		return
	end
	sound:Play()
	mine.sounding = true
	sound.TimePosition = SetThemeConfig.at(theme, Workspace:GetServerTimeNow() - startedAt)
	local own = figure == Players.LocalPlayer.Character
	local loud = SetThemeConfig.Volume * (if inGym then (if own then SetThemeConfig.InGymShare else SetThemeConfig.InGymOthersShare)
		elseif own then 1 else SetThemeConfig.OthersShare)
	-- Down a little once for the lift itself, and up again for whatever follows it.
	local goal, lifted, after = -1, false, false
	while wanted() do
		local acting = figure:GetAttribute("ActedMove") ~= nil or os.clock() < mine.keepUntil - GAP_SECONDS
		if not acting then
			lifted = true
		elseif lifted then
			after = true
		end
		local share = if lifted and not after then SetThemeConfig.LiftShare else 1
		if share ~= goal then
			TweenService:Create(sound, TweenInfo.new(if goal < 0 then 0.05 else SetThemeConfig.ChangeSeconds), { Volume = loud * share }):Play()
			goal = share
		end
		task.wait(0.1)
	end
	if sound.Parent then
		TweenService:Create(sound, TweenInfo.new(mine.fade, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), { Volume = 0 }):Play()
		-- (called up again while it fades: the new one takes over; the game's own music comes back once most of it is gone)
		mine.ending = true
		local slow = math.max(mine.fade - SetThemeConfig.FadeOutSeconds, 0) * 0.7
		task.wait(slow)
		if playing[figure] == mine then
			playing[figure] = nil
		end
		task.wait(mine.fade - slow)
	end
	sound:Destroy()
end

--[[
	A move of the set of `person` begins on `figure`, as of `startedAt` (Workspace:GetServerTimeNow()), and lasts `seconds`: the
	theme plays at least that long. `whole`: it is the walk-out, so the theme starts from its beginning; any other move that finds
	no music playing comes in where the tune is in full swing.
]]
function SetTheme.keep(figure: Model, person: string?, startedAt: number, seconds: number, whole: boolean?)
	local marked = figure:GetAttribute(MARK)
	local theme = SetThemeConfig.Themes[if typeof(marked) == "string" then marked else person or ""]
	local root = figure:FindFirstChild("HumanoidRootPart")
	local keepUntil = os.clock() + math.max(0, seconds - (Workspace:GetServerTimeNow() - startedAt)) + GAP_SECONDS
	local bought = figure:GetAttribute(BOUGHT) ~= nil
	if bought then
		keepUntil += SetThemeConfig.BoughtHoldSeconds
	end
	local now = playing[figure]
	if now and not now.ending then
		now.keepUntil = math.max(now.keepUntil, keepUntil)
		return
	end
	if theme == nil or root == nil or not root:IsA("BasePart") then
		return
	end
	local mine: Playing = { keepUntil = keepUntil, root = root, fade = if bought then SetThemeConfig.BoughtFadeSeconds else SetThemeConfig.FadeOutSeconds,
		reach = if figure:GetAttribute(IN_GYM) == true then SetThemeConfig.InGymFar else CelebrationConfig.SoundFar }
	playing[figure] = mine
	local since = figure:GetAttribute(SINCE)
	local from = if marked and typeof(since) == "number" then since elseif whole then startedAt else startedAt - theme.loopFrom
	task.spawn(function()
		run(figure, root, mine, theme, from)
		if playing[figure] == mine then
			playing[figure] = nil
		end
	end)
end

-- The themes are fetched in the background soon after joining: the first one played came in 1.3 seconds late without it.
function SetTheme.load()
	task.wait(5)
	for _, theme in pairs(SetThemeConfig.Themes) do
		local sound = Instance.new("Sound")
		sound.SoundId = theme.id
		pcall(function()
			ContentProvider:PreloadAsync({ sound })
		end)
		sound:Destroy()
	end
end

-- Whether a set's theme is playing that this player hears: the game's own music makes room for it. (Until 2026-12-28 anybody's
-- theme anywhere took everybody's music away. Until 2027-01-01 so did one at another platform, which their sound zone keeps
-- silent: nothing was left but the crowd. And one still loading.)
function SetTheme.isPlaying(): boolean
	if PlayerSettings.isOff("SetSongs") then
		return false -- (they turned these off: the game's own music plays on)
	end
	local camera = Workspace.CurrentCamera
	for figure, now in pairs(playing) do
		if now.sounding and SoundZones.hearsFigure(figure, now.root)
			and (camera == nil or (now.root.Position - camera.CFrame.Position).Magnitude < now.reach * 0.6) then
			return true
		end
	end
	return false
end

-- Whoever is marked without a move (a lifter at a gym rack): their theme starts with the mark.
function SetTheme.watch()
	local function character(figure: Model)
		local function look()
			local since = figure:GetAttribute(SINCE)
			if figure:GetAttribute(IN_GYM) == true and typeof(since) == "number" and typeof(figure:GetAttribute(MARK)) == "string" then
				SetTheme.keep(figure, nil, since, 0, true)
			end
		end
		figure:GetAttributeChangedSignal(MARK):Connect(look)
		look()
	end
	local function player(one: Player)
		one.CharacterAdded:Connect(character)
		if one.Character then
			character(one.Character)
		end
	end
	Players.PlayerAdded:Connect(player)
	for _, one in ipairs(Players:GetPlayers()) do
		player(one)
	end
end

return SetTheme
