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

local SetTheme = {}

local MARK, SINCE = "SetTheme", "SetThemeSince"
-- Between one move and the next (the mark's own way here, a celebration and the way off after it).
local GAP_SECONDS = 0.9

type Playing = { keepUntil: number }
local playing: { [Model]: Playing } = {}

local function run(figure: Model, root: BasePart, mine: Playing, theme: SetThemeConfig.Theme, startedAt: number)
	local sound = Instance.new("Sound")
	sound.Name = "SetTheme"
	sound.SoundId = theme.id
	sound.Volume = 0
	sound.Looped = true
	sound.PlaybackRegionsEnabled = true
	sound.LoopRegion = NumberRange.new(theme.loopFrom, theme.loopTo)
	sound.RollOffMode = Enum.RollOffMode.InverseTapered
	sound.RollOffMinDistance = CelebrationConfig.SoundNear
	sound.RollOffMaxDistance = CelebrationConfig.SoundFar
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
	sound.TimePosition = SetThemeConfig.at(theme, Workspace:GetServerTimeNow() - startedAt)
	local loud = SetThemeConfig.Volume * (if figure == Players.LocalPlayer.Character then 1 else SetThemeConfig.OthersShare)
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
		TweenService:Create(sound, TweenInfo.new(SetThemeConfig.FadeOutSeconds), { Volume = 0 }):Play()
		-- (called up again while it fades: the new one takes over)
		playing[figure] = nil
		task.wait(SetThemeConfig.FadeOutSeconds)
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
	local now = playing[figure]
	if now then
		now.keepUntil = math.max(now.keepUntil, keepUntil)
		return
	end
	if theme == nil or root == nil or not root:IsA("BasePart") then
		return
	end
	local mine: Playing = { keepUntil = keepUntil }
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

-- Whether a set's theme is playing on anybody near.
function SetTheme.isPlaying(): boolean
	return next(playing) ~= nil
end

return SetTheme
