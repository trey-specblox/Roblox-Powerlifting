--!strict
--[[
	GymJobs
	Client / UI

	THE GYM PEOPLE'S JOBS on this screen (GymQuestConfig, user 2026-12-23): the latest numbers from the server, for the
	talk (GymPeopleTalk) and the quest list (QuestTracker), and the small mark over a person's head:

		"!" yellow  they have a job for you
		"?" green   you are done: come and get paid (over the one a delivery is for)

	Display only: the server keeps, counts and pays the jobs (GymQuestService).

	PERFORMANCE: at most twelve small billboards, drawn only within MARK_STUDS.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local DailyRewardConfig = require(Shared:WaitForChild("Config"):WaitForChild("DailyRewardConfig"))
local GearStatsConfig = require(Shared:WaitForChild("Config"):WaitForChild("GearStatsConfig"))
local GymQuestConfig = require(Shared:WaitForChild("Config"):WaitForChild("GymQuestConfig"))
local GymQuestRemotes = require(Shared:WaitForChild("Progression"):WaitForChild("GymQuestRemotes"))

local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local C = UIStyle.Colours

local GymJobs = {}

local MARK_STUDS = 45
local MARK_SIZE = 1.1 -- studs
local JOB = Color3.fromRGB(255, 205, 40)
local DONE = Color3.fromRGB(96, 214, 92)

local started = false
local remotes: GymQuestRemotes.RemoteSet? = nil
local view: GymQuestRemotes.View? = nil
local listeners: { (GymQuestRemotes.View) -> () } = {}
local marks: { [string]: BillboardGui } = {}
local paidSound: Sound, takenSound: Sound

-- The latest numbers, or nil before the server has answered once.
function GymJobs.view(): GymQuestRemotes.View?
	return view
end

-- Calls `listener` now (when there are numbers) and whenever they change.
function GymJobs.onChange(listener: (GymQuestRemotes.View) -> ())
	table.insert(listeners, listener)
	if view then
		listener(view)
	end
end

-- The delivery that is on its way to `personId` (its sender's id and job), or nil.
function GymJobs.deliveryFor(personId: string): (string?, GymQuestConfig.Job?)
	local now = view
	if now then
		for from, entry in pairs(now.jobs) do
			local job = GymQuestConfig.job(from, entry.job)
			if job and job.to == personId and entry.state == "Ready" then
				return from, job
			end
		end
	end
	return nil, nil
end

-- Whether a person can still hand out a job today: "Yes", "TooMany" (finish one first) or "DoneToday".
function GymJobs.room(): string
	local now = view
	if now == nil or now.paid + now.active >= GymQuestConfig.MaxPaidPerDay then
		return "DoneToday"
	end
	return if now.active >= GymQuestConfig.MaxActive then "TooMany" else "Yes"
end

local function markOver(personId: string): BillboardGui?
	local mark = marks[personId]
	if mark and mark.Adornee and mark.Adornee:IsDescendantOf(Workspace) then
		return mark
	end
	local gym = Workspace:FindFirstChild("StarterGym")
	local people = gym and gym:FindFirstChild("GymPeople")
	local figure = people and people:FindFirstChild(personId)
	local head = figure and figure:FindFirstChild("Head")
	if head == nil or not head:IsA("BasePart") then
		return nil
	end
	if mark == nil then
		mark = Instance.new("BillboardGui")
		mark.Name = "JobMark_" .. personId
		mark.Size = UDim2.fromScale(MARK_SIZE, MARK_SIZE)
		mark.StudsOffsetWorldSpace = Vector3.new(0, 1.9, 0)
		mark.MaxDistance = MARK_STUDS
		mark.LightInfluence = 0
		mark.ResetOnSpawn = false
		local disc = Instance.new("Frame")
		disc.Name = "Disc"
		disc.AnchorPoint = Vector2.new(0.5, 0.5)
		disc.Position = UDim2.fromScale(0.5, 0.5)
		disc.Size = UDim2.fromScale(0.86, 0.86)
		disc.Parent = mark
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(1, 0)
		round.Parent = disc
		local rim = UIStyle.stroke(disc, C.ink, 2)
		rim.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		local sign = Instance.new("TextLabel")
		sign.Name = "Sign"
		sign.BackgroundTransparency = 1
		sign.Position = UDim2.fromScale(0.1, 0.08)
		sign.Size = UDim2.fromScale(0.8, 0.84)
		sign.TextScaled = true
		sign.FontFace = UIStyle.heading()
		sign.TextColor3 = C.ink
		sign.Parent = disc
		mark.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
		marks[personId] = mark
	end
	mark.Adornee = head
	return mark
end

local function drawMarks()
	local now = view
	if now == nil then
		return
	end
	local signs: { [string]: string } = {}
	local open = GymJobs.room() == "Yes"
	for id, entry in pairs(now.jobs) do
		if entry.state == "Offer" and (open or GymQuestConfig.Lines[id] ~= nil) and signs[id] == nil then
			signs[id] = "!"
		elseif entry.state == "Ready" then
			local job = GymQuestConfig.job(id, entry.job)
			signs[(job and job.to) or id] = "?"
		end
	end
	for id in pairs(now.jobs) do
		local text = signs[id]
		local mark = if text then markOver(id) else marks[id]
		if mark then
			mark.Enabled = text ~= nil
			local disc = mark:FindFirstChild("Disc") :: Frame
			local sign = disc:FindFirstChild("Sign") :: TextLabel
			sign.Text = text or ""
			disc.BackgroundColor3 = if text == "?" then DONE else JOB
		end
	end
end

local function take(fresh: any)
	if typeof(fresh) ~= "table" or typeof(fresh.jobs) ~= "table" then
		return
	end
	view = fresh
	drawMarks()
	for _, listener in ipairs(listeners) do
		listener(fresh)
	end
end

-- Asks `personId` for today's job, or to be paid for it. Returns the server's outcome, and what a daily job gave.
local function ask(remote: RemoteFunction, personId: string, good: string, sound: Sound): (string, GymQuestConfig.Gain?)
	local ok, answer = pcall(function()
		return remote:InvokeServer(personId)
	end)
	if not ok or typeof(answer) ~= "table" then
		return "Rejected"
	end
	take(answer.view)
	if answer.outcome == good then
		sound:Play()
	end
	return tostring(answer.outcome), answer.gain
end

function GymJobs.take(personId: string): string
	return if remotes then (ask(remotes.take, personId, "Taken", takenSound)) else "Rejected"
end

function GymJobs.finish(personId: string): (string, GymQuestConfig.Gain?)
	if remotes == nil then
		return "Rejected", nil
	end
	return ask(remotes.finish, personId, "Paid", paidSound)
end

-- Asks the server for the list again (after RESET DAILY QUESTS). Yields.
function GymJobs.refresh()
	local set = remotes
	local ok, fresh = pcall(function()
		return if set then set.get:InvokeServer() else nil
	end)
	if ok then
		take(fresh)
	end
end

function GymJobs.start()
	if started then
		return
	end
	started = true
	local function sound(name: string, id: string, volume: number): Sound
		local made = Instance.new("Sound")
		made.Name = name
		made.SoundId = id
		made.Volume = volume
		made.Parent = SoundService
		return made
	end
	paidSound = sound("GymJobPaid", DailyRewardConfig.ClaimSound.id, DailyRewardConfig.ClaimSound.volume)
	takenSound = sound("GymJobTaken", GearStatsConfig.Sounds.Tick, 0.5)

	local set = GymQuestRemotes.waitForClient(ReplicatedStorage)
	remotes = set
	set.news.OnClientEvent:Connect(take)
	while view == nil do
		local ok, fresh = pcall(function()
			return set.get:InvokeServer()
		end)
		if ok then
			take(fresh)
		end
		task.wait(2)
	end
	-- The people come in one after another; their marks follow. After that, a slow look for a new day.
	while true do
		drawMarks()
		task.wait(5)
		local now = view :: GymQuestRemotes.View
		now.resetIn -= 5
		if now.resetIn < -2 then
			local ok, fresh = pcall(function()
				return set.get:InvokeServer()
			end)
			if ok then
				take(fresh)
			end
		end
	end
end

return GymJobs
