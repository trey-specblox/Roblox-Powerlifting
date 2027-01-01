--!strict
--[[
	GymPeopleTalk
	Client / UI

	Talking to the people in the gym (GymPeopleConfig, user 2026-12-23): their "Talk" prompt opens the coaches' dialogue
	(CoachDialogue.converse) with a greeting and a few questions. The Gym Owner's prompt is about THE INDEX: "Can you tell
	me more?" opens it (IndexMenu), the others open it on their own page. Text only.

	THEIR JOBS (user 2026-12-23, GymQuestConfig): the first answer is about work whenever there is some: "Need a hand?" takes
	today's job, "Job's done!" (or "I brought you something." at the one a delivery is for) gets paid. Only the person's id
	goes to the server (GymJobs, GymQuestService).
]]

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local GymPeopleConfig = require(Shared:WaitForChild("Config"):WaitForChild("GymPeopleConfig"))
local GymQuestConfig = require(Shared:WaitForChild("Config"):WaitForChild("GymQuestConfig"))
local TutorialConfig = require(Shared:WaitForChild("Config"):WaitForChild("TutorialConfig"))
local CoachDialogue = require(script.Parent:WaitForChild("CoachDialogue"))
local GymJobs = require(script.Parent:WaitForChild("GymJobs"))
local IndexMenu = require(script.Parent:WaitForChild("IndexMenu"))
local WhatsNext = require(script.Parent:WaitForChild("WhatsNext"))

local GymPeopleTalk = {}

local started = false

-- What there is to say about work with `personId` now: a delivery for them, their job done, doing or on offer, or nil.
local WORK_WORDS = { Delivery = "I brought you something.", Ready = "Job's done!", Active = "About that job...",
	Offer = "Need a hand?", Locked = "Teach me." }
-- The same with someone who gives a whole set.
local SET_WORDS = { Ready = "It's done.", Active = "What was it again?", Offer = "What do I have to do?" }
local function workWith(personId: string): string?
	local view = GymJobs.view()
	if view == nil then
		return nil
	elseif GymJobs.deliveryFor(personId) then
		return "Delivery"
	end
	local entry = view.jobs[personId]
	local job = entry and GymQuestConfig.job(personId, entry.job)
	if entry == nil or job == nil or entry.state == "Paid" then
		return nil
	end
	-- (a delivery is paid by the one it is for)
	return if entry.state == "Ready" and job.to then "Active" else entry.state
end

local REFUSED = {
	TooMany = "You've got enough to do already. Finish something first.",
	DoneToday = "You've done plenty today. Ask me again tomorrow.",
	Full = "Your inventory is full. Make some room and come back, I'll keep it for you.",
}

local function talkWork(personId: string, work: string, say: (string, boolean?) -> (),
	ask: ({ { text: string, value: string } }) -> string?)
	local view = GymJobs.view()
	if view == nil then
		return
	end
	if work == "Delivery" then
		local from, job = GymJobs.deliveryFor(personId)
		if from and job then
			local outcome, gain = GymJobs.finish(from)
			say(if outcome == "Paid" then string.format("%s You got %s.", job.received or "Thank you!", GymQuestConfig.payOf(job, gain))
				else (REFUSED :: any)[outcome] or "Hold on, something went wrong. Ask me again.")
		end
		return
	end
	local entry = view.jobs[personId]
	local job = entry and GymQuestConfig.job(personId, entry.job)
	if job == nil then
		return
	end
	local line = GymQuestConfig.Lines[personId]
	if work == "Locked" and line then
		-- (their own moves come first: what they say, then which are still missing)
		say(line.locked)
		local missing = {}
		for _, move in ipairs(line.rolls) do
			if not (entry.has and entry.has[move.id]) then
				table.insert(missing, move.name)
			end
		end
		say(string.format("You have %d of %d. Still missing: %s.", #line.rolls - #missing, #line.rolls, table.concat(missing, ", ")))
		return
	end
	if work == "Ready" then
		local outcome, gain = GymJobs.finish(personId)
		-- (a set quest: this is the first time it is called by its name)
		say(if outcome == "Paid" then string.format(if job.pieces then "%s It's yours: %s." else "%s You got %s.", job.done, job.gives or GymQuestConfig.payOf(job, gain))
			else (REFUSED :: any)[outcome] or "Hold on, something went wrong. Ask me again.")
	elseif work == "Active" then
		local task_ = string.gsub(job.task, "^%w+: ", "") -- (a set quest's task starts with their name, for the list)
		task_ = string.upper(string.sub(task_, 1, 1)) .. string.sub(task_, 2)
		say(if (job.kind == "Train" or job.kind == "Room" or job.kind == "Cardio") and job.need >= 120 then string.format("%s. You're at %d of %d minutes.", task_,
				entry.progress // 60, job.need // 60)
			elseif job.need > 1 then string.format("%s. You're at %d of %d.", task_, math.floor(entry.progress), job.need)
			else task_ .. ".")
	else
		-- (a set quest's step waits for no day and takes no job's place)
		local open = if GymQuestConfig.Lines[personId] then "Yes" else GymJobs.room()
		if open ~= "Yes" then
			say((REFUSED :: any)[open])
			return
		end
		local set = GymQuestConfig.Lines[personId]
		local answer: string?
		if job.tease then
			-- (a set quest never says what it gives, only a clue)
			say(job.ask)
			answer = ask({ { text = "I'm on it!", value = "Yes" }, { text = "What will I get?", value = "What" }, { text = "Not now.", value = "No" } })
			if answer == "What" then
				say(job.tease)
				answer = ask({ { text = "I'm on it!", value = "Yes" }, { text = "Not now.", value = "No" } })
			end
		else
			say(job.ask) -- (the pay is a line of its own: together they ran over to a page with one word)
			say(string.format(if entry.gain then "It gives you %s." else "I'll give you %s.", job.gives or GymQuestConfig.payOf(job, entry.gain)))
			answer = ask({ { text = "I'm on it!", value = "Yes" }, { text = "Not now.", value = "No" } })
		end
		if answer ~= "Yes" then
			say(if set then set.no else "No problem. You know where I am.")
			return
		end
		local outcome = GymJobs.take(personId)
		say(if outcome == "Taken" then (if set then set.yes else "You're the best. It's on your quest list.")
			else (REFUSED :: any)[outcome] or "Hold on, something went wrong. Ask me again.")
	end
end

local function talkTo(prompt: ProximityPrompt)
	local id = prompt:GetAttribute(GymPeopleConfig.PersonAttribute) :: string
	local figure = prompt:FindFirstAncestorOfClass("Model")
	local converse = CoachDialogue.converse
	if figure == nil or converse == nil then
		return
	end
	for _, person in ipairs(GymPeopleConfig.People) do
		if person.id == id and person.hello then
			converse(figure, person.name, function(say, ask)
				local line = GymQuestConfig.Lines[id]
				local seen = GymJobs.view()
				local mine = seen and seen.jobs[id]
				say(if line and mine and mine.state == "Paid" then line.after else person.hello :: string)
				local asks = person.asks or {}
				-- (one answer or one piece of work, then the talk is over: it used to begin again, user 2026-12-28)
				do
					-- The first answer is about work, when there is some (GymQuestConfig); then their questions, as many as fit.
					local choices = {}
					local work = workWith(id)
					if work then
						table.insert(choices, { text = (if line then SET_WORDS[work] else nil) or WORK_WORDS[work], value = "Work" })
					end
					for i, one in ipairs(asks) do
						if #choices < 2 then
							table.insert(choices, { text = one.ask, value = tostring(i) })
						end
					end
					table.insert(choices, { text = "Bye.", value = "Bye" })
					local choice = ask(choices)
					if choice == "Work" and work then
						talkWork(id, work, say, ask)
					else
						local one = if choice then asks[tonumber(choice) or 0] else nil
						if one == nil then
							return
						end
						say(one.answer)
					end
				end
			end)
			return
		end
	end
end

local function talkToOwner(prompt: ProximityPrompt)
	local figure = prompt:FindFirstAncestorOfClass("Model")
	local converse = CoachDialogue.converse
	if figure == nil or converse == nil then
		return
	end
	local page: string? = nil
	local road = false
	converse(figure, "Gym Owner", function(say, ask)
		say("Welcome to my office. Anything you don't get about this game, ask me. What's up?")
		-- (three answers is all the talk has room for: the Index opens on START HERE, "what do I do next")
		local choice = ask({
			{ text = "Can you tell me more?", value = "Index" },
			{ text = "How do I get to Nationals?", value = "Nationals" },
			{ text = "Bye.", value = "Bye" },
		})
		if choice == "Index" then
			page = "" -- (the page it was last on)
		elseif choice == "Nationals" then
			road = true
		end
	end)
	-- (once the talk has closed: two screens never lie over each other)
	if page then
		IndexMenu.open(if page == "" then nil else page)
	elseif road and Players.LocalPlayer:GetAttribute(TutorialConfig.StepAttribute) == nil then
		-- (the whole way in one picture, user 2027-01-01; on the first day he shows it himself with his last words)
		WhatsNext.openRoad()
	end
	-- (the first day's last step, TutorialConfig: the server checks where they stand. Whatever they answered: after "Bye." it
	-- still said "press E to talk to him" and the first day never ended, play test 2026-12-29)
	if TutorialConfig.lists(Players.LocalPlayer:GetAttribute(TutorialConfig.TipsAttribute), "Office") then
		local request = ReplicatedStorage:FindFirstChild(TutorialConfig.RemoteName)
		if request and request:IsA("RemoteEvent") then
			request:FireServer(TutorialConfig.Requests.AskedOwner)
		end
	end
end

function GymPeopleTalk.start()
	if started then
		return
	end
	started = true
	IndexMenu.start()
	task.spawn(GymJobs.start)
	ProximityPromptService.PromptTriggered:Connect(function(prompt, triggeredBy)
		if triggeredBy ~= Players.LocalPlayer then
			return
		elseif prompt:HasTag(GymPeopleConfig.PromptTag) then
			task.spawn(talkTo, prompt)
		elseif prompt:HasTag(GymPeopleConfig.OwnerPromptTag) then
			task.spawn(talkToOwner, prompt)
		end
	end)
end

return GymPeopleTalk
