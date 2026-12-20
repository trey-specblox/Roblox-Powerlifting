--!strict
--[[
	FlickerFixer
	Server / World

	Moves the parts named in FlickerFixes a hair, so that no two surfaces are drawn through each other (see that
	file for why, and where its list comes from). Looks only: 0.03 studs, anchored decoration and building pieces.

	The world is built by code over the first seconds of a server, and parts of it are built again later (a meet's
	venue), so this does not run once: it nudges what is already there when it starts and then every matching part as
	it arrives, a moment after it arrives so that its builder has finished placing it. A part is nudged once (it is
	marked). A part its builder places AGAIN afterwards loses the nudge; none do that today.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local FlickerFixes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("FlickerFixes"))

local FlickerFixer = {}

local MARK = "FlickerNudged"
local SETTLE_SECONDS = 2 -- after a part arrives, before it is nudged

type Rule = { offset: Vector3, step: Vector3? }

-- [top-level name][part name, numbers folded to #] and [top-level name][part name without its number]
local exact: { [string]: { [string]: Rule } } = {}
local numbered: { [string]: { [string]: Rule } } = {}
for _, rule in ipairs(FlickerFixes.Rules) do
	exact[rule[1]] = exact[rule[1]] or {}
	exact[rule[1]][rule[2]] = { offset = rule[3] }
end
for _, rule in ipairs(FlickerFixes.Numbered) do
	numbered[rule[1]] = numbered[rule[1]] or {}
	numbered[rule[1]][rule[2]] = { offset = rule[3], step = rule[4] }
end

local started = false
local nudged = 0

local function ownerOf(part: Instance): string?
	local at = part
	while at.Parent ~= nil and at.Parent ~= Workspace do
		at = at.Parent
	end
	return if at.Parent == Workspace then at.Name else nil
end

-- The nudge for this part in its own axes, or nil. `as` = the owner's name, for parts kept outside the world.
local function nudgeFor(part: BasePart, as: string?): Vector3?
	local owner = as or ownerOf(part)
	if owner == nil then
		return nil
	end
	local name = part.Name
	local byName = exact[owner]
	if byName ~= nil then
		local rule = byName[name] or byName[(string.gsub(name, "%d+", "#"))]
		if rule ~= nil then
			return rule.offset
		end
	end
	local byStem = numbered[owner]
	if byStem ~= nil then
		local stem, number = string.match(name, "^(.-)(%d+)$")
		local rule = if stem ~= nil then byStem[stem] else nil
		if rule ~= nil and rule.step ~= nil then
			return rule.offset + rule.step * (tonumber(number) or 0)
		end
	end
	return nil
end

local function nudge(part: BasePart, as: string?)
	if part.Parent == nil or part:GetAttribute(MARK) == true or not part.Anchored then
		return
	end
	local offset = nudgeFor(part, as)
	if offset == nil then
		return
	end
	part:SetAttribute(MARK, true)
	part.CFrame = part.CFrame * CFrame.new(offset)
	nudged += 1
end

local function names(): { [string]: boolean }
	local set: { [string]: boolean } = {}
	for owner in pairs(exact) do
		set[owner] = true
	end
	for owner in pairs(numbered) do
		set[owner] = true
	end
	return set
end

--[[
	Starts the nudging. Call once from the server's entry point; later calls do nothing.
]]
function FlickerFixer.start()
	if started then
		return
	end
	started = true
	local owners = names()
	local function watch(model: Instance)
		if not owners[model.Name] then
			return
		end
		model.DescendantAdded:Connect(function(item)
			if item:IsA("BasePart") and nudgeFor(item) ~= nil then
				task.delay(SETTLE_SECONDS, nudge, item)
			end
		end)
		task.delay(SETTLE_SECONDS, function()
			for _, item in ipairs(model:GetDescendants()) do
				if item:IsA("BasePart") then
					nudge(item)
				end
			end
		end)
	end
	Workspace.ChildAdded:Connect(watch)
	for _, child in ipairs(Workspace:GetChildren()) do
		watch(child)
	end
	task.delay(60, function()
		print(string.format("[FlickerFixer] %d parts nudged apart in the first minute", nudged))
	end)
end

--[[
	Nudges, right now, the parts under `root` (built but kept OUTSIDE the world, e.g. ReplicatedStorage.NearOnlyDecor,
	where the watcher above never sees them) by the rules of the world owner named `as` ("StrongmanBeachProps").
]]
function FlickerFixer.nudgeUnder(root: Instance, as: string)
	for _, item in ipairs(root:GetDescendants()) do
		if item:IsA("BasePart") then
			nudge(item, as)
		end
	end
end

-- How many parts have been nudged so far (for the audit).
function FlickerFixer.count(): number
	return nudged
end

return FlickerFixer
