--!strict
--[[
	GymPeopleTalk
	Client / UI

	Talking to the people in the gym (GymPeopleConfig, user 2026-12-23): their "Talk" prompt opens the coaches' dialogue
	(CoachDialogue.converse) with a greeting and a few questions. The Gym Owner's prompt is about THE INDEX: "What is
	everything?" opens it (IndexMenu), "Where do I start?" opens it on its first page. Text only.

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
local CoachDialogue = require(script.Parent:WaitForChild("CoachDialogue"))
local GymJobs = require(script.Parent:WaitForChild("GymJobs"))
local IndexMenu = require(script.Parent:WaitForChild("IndexMenu"))

local GymPeopleTalk = {}

local started = false

-- What there is to say about work with `personId` now: a delivery for them, their job done, doing or on offer, or nil.
local WORK_WORDS = { Delivery = "I brought you something.", Ready = "Job's done!", Active = "About that job...",
	Offer = "Need a hand?" }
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
			local outcome = GymJobs.finish(from)
			say(if outcome == "Paid" then string.format("%s You got %s.", job.received or "Thank you!", GymQuestConfig.payText(job.pays))
				else (REFUSED :: any)[outcome] or "Hold on, something went wrong. Ask me again.")
		end
		return
	end
	local entry = view.jobs[personId]
	local job = entry and GymQuestConfig.job(personId, entry.job)
	if job == nil then
		return
	end
	if work == "Ready" then
		local outcome = GymJobs.finish(personId)
		say(if outcome == "Paid" then string.format("%s You got %s.", job.done, GymQuestConfig.payText(job.pays))
			else (REFUSED :: any)[outcome] or "Hold on, something went wrong. Ask me again.")
	elseif work == "Active" then
		say(if job.need > 1 then string.format("%s. You're at %d of %d.", job.task, math.floor(entry.progress), job.need)
			else job.task .. ".")
	else
		local open = GymJobs.room()
		if open ~= "Yes" then
			say((REFUSED :: any)[open])
			return
		end
		say(string.format("%s I'll give you %s.", job.ask, GymQuestConfig.payText(job.pays)))
		if ask({ { text = "I'm on it!", value = "Yes" }, { text = "Not now.", value = "No" } }) ~= "Yes" then
			say("No problem. You know where I am.")
			return
		end
		local outcome = GymJobs.take(personId)
		say(if outcome == "Taken" then "You're the best. It's on your quest list."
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
				say(person.hello :: string)
				local asks = person.asks or {}
				while true do
					-- The first answer is about work, when there is some (GymQuestConfig); then their questions, as many as fit.
					local choices = {}
					local work = workWith(id)
					if work then
						table.insert(choices, { text = WORK_WORDS[work], value = "Work" })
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
	converse(figure, "Gym Owner", function(say, ask)
		say("This is my gym. Everything in it is written down in my Index. What do you want to know?")
		local choice = ask({
			{ text = "Show me the Index.", value = "Index" },
			{ text = "Where do I start?", value = "Start" },
			{ text = "Bye.", value = "Bye" },
		})
		if choice == "Index" then
			page = "" -- (the page it was last on)
		elseif choice == "Start" then
			page = "Start"
		end
	end)
	-- (once the talk has closed: two screens never lie over each other)
	if page then
		IndexMenu.open(if page == "" then nil else page)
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
