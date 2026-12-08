--!strict
--[[
	CardioRhythmLeaderboard
	Server / World

	The treadmill rhythm game's two saved leaderboards (GAME_DESIGN.md §27 "The
	treadmill rhythm game", user 2026-10-27): each player's BEST SINGLE RUN,
	all-time and this week, top 10 with avatar, username and survival time, on
	the Cardio room's side walls. No rewards.

	WHERE THE TIMES COME FROM
	Only CardioRhythmService calls submit(), with a time its own clock measured
	when a runner was out. Nothing here listens to a client.

	HOW THEY ARE SAVED (the data design the user approved, 2026-10-27)
	One OrderedDataStore per board, key = the player's UserId, value = their
	best time in tenths of a second. The player's own save (PlayerDataService)
	is not touched. A time is written only if it beats the stored one
	(UpdateAsync, so two servers can never lower a best). The weekly board is a
	new store each week, named after its Monday (00:00 UTC), so it "resets"
	without deleting anything.

	STUDIO
	Studio runs never reach the live boards. With Studio's API access on, the
	boards use stores named "Studio_..."; with it off (the usual case) they live
	in memory only, the boards say "TEST BOARD", and they vanish when Play stops.

	THE LOOK: LeaderboardScreen, the game's one leaderboard look (user 2026-12-07 on the remade Hercules Hold board:
	"Yes, looks good, Do the same thing for every Leaderboard"): the navy panel with its slanted black title tag, and
	one glossy bar per place with the placement chip, the round headshot, the username and the time in yellow, in two
	columns on these wide wall screens. Until then this module drew its own thinner rows. Studio's "TEST BOARD" line
	is red.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("CardioRhythmConfig"))
local TimedLeaderboard = require(script.Parent:WaitForChild("TimedLeaderboard"))
local LeaderboardScreen = require(script.Parent:WaitForChild("LeaderboardScreen"))
local Settings = Config.Leaderboard

local CardioRhythmLeaderboard = {}

local DAY = 86400
local WEEK = 7 * DAY

type View = LeaderboardScreen.Handle

-- The drawn boards, by board ("AllTime" / "Weekly"). The times themselves live in TimedLeaderboard (2026-12-07: the
-- saving moved there unchanged, so the Hercules Hold can share it).
local views: { [string]: { [SurfaceGui]: View } } = { AllTime = {}, Weekly = {} }
local render: (board: string) -> ()

local engine = TimedLeaderboard.new({
	name = "CardioRhythmLeaderboard",
	settings = Settings,
	maxSeconds = Config.MaxRoundSeconds,
	boards = { "AllTime", "Weekly" },
	onUpdate = function(board: string)
		render(board)
	end,
})

-- ---------------------------------------------------------------- weeks and store names

function CardioRhythmLeaderboard.weekStart(t: number): number
	return engine.weekStart(t)
end

function CardioRhythmLeaderboard.storeName(board: string, t: number): string
	return engine.storeName(board, t)
end

function CardioRhythmLeaderboard.formatTime(ticks: number): string
	return engine.formatTime(ticks)
end

-- ---------------------------------------------------------------- drawing the boards

local TITLES = { AllTime = "ALL-TIME RUNS", Weekly = "THIS WEEK'S RUNS" }

local function subtitleFor(board: string): string
	if board ~= "Weekly" then
		return "EACH PLAYER'S BEST SINGLE RUN"
	end
	local left = engine.weekStart(os.time()) + WEEK - os.time()
	local days, hours = left // DAY, (left % DAY) // 3600
	local remaining = if days > 0 then string.format("%dD %dH", days, hours)
		else string.format("%dH %dM", hours, (left % 3600) // 60)
	return "RESETS MONDAY 00:00 UTC (IN " .. remaining .. ")"
end

function render(board: string)
	local rows: { LeaderboardScreen.Row } = {}
	for _, entry in ipairs(engine.entries(board)) do
		table.insert(rows, {
			userId = entry.userId,
			name = engine.nameOf(entry.userId) or ("Player " .. entry.userId),
			value = engine.formatTime(entry.ticks),
		})
	end
	for _, view in pairs(views[board] or {}) do
		view.setSubtitle(subtitleFor(board))
		view.setRows(rows)
	end
end

local function attach(instance: Instance)
	if not instance:IsA("SurfaceGui") or engine.mode() == nil then
		return
	end
	local gui = instance :: SurfaceGui
	local board = gui:GetAttribute("Board")
	local list = if typeof(board) == "string" then views[board] else nil
	if list == nil or list[gui] then
		return
	end
	local view = LeaderboardScreen.fill(gui, {
		title = TITLES[board :: string] or string.upper(board :: string),
		subtitle = subtitleFor(board :: string),
		footer = "UPDATES EVERY MINUTE",
		rows = Settings.TopCount,
		mark = "slashes",
	})
	local mode = engine.mode()
	if mode == "memory" then
		view.setFooter("TEST BOARD (STUDIO, NOT SAVED)", true)
	elseif mode == "studio" then
		view.setFooter("TEST BOARD (STUDIO_ STORES)", true)
	end
	list[gui] = view
	gui.Destroying:Connect(function()
		list[gui] = nil
	end)
	render(board :: string)
end

-- ---------------------------------------------------------------- saving and showing

--[[
	A runner's run is over: `seconds` is the server's own measure of how long
	they survived. Saved on both boards if it is the player's best there.
]]
function CardioRhythmLeaderboard.submit(userId: number, username: string, seconds: number)
	engine.submit(userId, username, seconds)
end

local started = false
function CardioRhythmLeaderboard.start()
	if started then
		return
	end
	started = true
	engine.start()
	task.spawn(function()
		while engine.mode() == nil do
			task.wait(0.2)
		end
		for _, gui in ipairs(CollectionService:GetTagged(Settings.BoardTag)) do
			attach(gui)
		end
		CollectionService:GetInstanceAddedSignal(Settings.BoardTag):Connect(attach)
	end)
end

return CardioRhythmLeaderboard
