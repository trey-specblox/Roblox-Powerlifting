--!strict
--[[
	QuestsMenu
	Client / UI

	EVERY QUEST IN ONE PLACE (user 2026-12-24: "I want to add a quest button to the left to store all of the quest for
	players"): the QUESTS button on the left edge under REWARDS, and the clipboard it opens.

		MY QUESTS   what you have taken: how far along it is and who to go back to
		TODAY       the coaches' quests and everyone's job today, with what each one gives
		GEAR SETS   a card per character (GymQuestConfig.Lines): the three moves to win at Hype Man, then their quests, one
		            after the other, and the gear each one gives

	A quest is still taken from, and paid by, the person: this screen says who and where. The small list on the right
	(QuestTracker) stays as it is. The button's number is how many quests are ready to be paid.

	Display only: the numbers are the server's (GymJobs, QuestTracker).

	PERFORMANCE: a page is built when it is opened or a quest changes state; while a quest counts along only its bar moves.
	Faces are small still pictures (one ViewportFrame each, drawn once, kept).
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

local Config = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local BattlePassConfig = require(Config:WaitForChild("BattlePassConfig"))
local CelebrationConfig = require(Config:WaitForChild("CelebrationConfig"))
local ClothesConfig = require(Config:WaitForChild("ClothesConfig"))
local DailyRewardConfig = require(Config:WaitForChild("DailyRewardConfig"))
local GearStatsConfig = require(Config:WaitForChild("GearStatsConfig"))
local GymPeopleConfig = require(Config:WaitForChild("GymPeopleConfig"))
local GymQuestConfig = require(Config:WaitForChild("GymQuestConfig"))
local ItemIconConfig = require(Config:WaitForChild("ItemIconConfig"))
local LoadoutConfig = require(Config:WaitForChild("LoadoutConfig"))
local QuestConfig = require(Config:WaitForChild("QuestConfig"))
local RareStrongmanConfig = require(Config:WaitForChild("RareStrongmanConfig"))
local StarterGymConfig = require(Config:WaitForChild("StarterGymConfig"))
local CoinConfig = require(Config:WaitForChild("CoinConfig"))

local GymJobs = require(script.Parent:WaitForChild("GymJobs"))
local QuestTracker = require(script.Parent:WaitForChild("QuestTracker"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local UIFancy = require(script.Parent:WaitForChild("UIFancy"))
local UIMotion = require(script.Parent:WaitForChild("UIMotion"))
local UIPhone = require(script.Parent:WaitForChild("UIPhone"))
local UIScreen = require(script.Parent:WaitForChild("UIScreen"))
local C = UIStyle.Colours
local make = UIFancy.make

local QuestsMenu = {}

local PHONE = UIStyle.isTouchOnly()
local PANEL_W = if PHONE then UIPhone.PANEL.X else 1060
local PANEL_H = if PHONE then UIPhone.PANEL.Y else 690
-- The cards are laid out for the computer; a phone draws them this much bigger.
local SCALE = if PHONE then 1.47 else 1
local SIDE = 28
local CARD_W, CARD_H, GAP = 494, 146, 16
local SET_W = CARD_W * 2 + GAP
-- A set card's quests: the one they are on is big, with its clue; the others are small.
local STEPS_Y, STEP_BIG, STEP_SMALL, STEP_GAP = 56, 112, 54, 4
local PAGE_Y = if PHONE then 98 else 92
local LIFTS = { "Squat", "Bench", "Deadlift" }

local PAPER, PAPER_LOW = Color3.fromRGB(255, 251, 238), Color3.fromRGB(238, 228, 202)
local INK = Color3.fromRGB(30, 26, 22)
local SOFT_INK = Color3.fromRGB(104, 92, 76)
local PIN = Color3.fromRGB(222, 48, 56)
local BLUE_TOP, BLUE_BOTTOM = Color3.fromRGB(74, 176, 255), Color3.fromRGB(22, 92, 206)
local GREEN = Color3.fromRGB(38, 164, 82)
local GREY = Color3.fromRGB(150, 142, 128)
local PROGRESS_BLUE = Color3.fromRGB(40, 116, 226)
local MARK_YELLOW = Color3.fromRGB(255, 205, 40)

-- `secret`: a set quest's reward before it is earned: only its shape, in the dark.
type Pay = { icon: string?, text: string, secret: boolean? }
-- One quest as a card shows it. `state`: "Ready", "Active", "Offer", "Shut" (no room for more today) or "Paid".
type Card = {
	key: string, -- the person's id, or "Coach_<lift>"
	name: string,
	place: string,
	task: string,
	need: number,
	progress: number,
	unit: string, -- "min" counts seconds as minutes
	state: string,
	says: string,
	pays: { Pay },
}
type Bar = { fill: Frame, label: TextLabel }

local started = false

local function corner(target: GuiObject, radius: number)
	UIFancy.corner(target, UDim.new(0, radius))
end

local function gradient(target: GuiObject, top: Color3, bottom: Color3)
	make("UIGradient", { Rotation = 90, Color = ColorSequence.new(top, bottom), Parent = target })
end

-- Dark words on paper.
local function words(parent: Instance, name: string, text: string, x: number, y: number, w: number, h: number, size: number,
	colour: Color3?, heading: boolean?): TextLabel
	return make("TextLabel", {
		Name = name, BackgroundTransparency = 1, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), Text = text,
		TextSize = size, TextColor3 = colour or INK, FontFace = if heading then UIStyle.heading() else UIStyle.font(Enum.FontWeight.Bold),
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Center, TextWrapped = true, Parent = parent,
	})
end

-- The size at which `text` stays on one line of `width`: `most`, or smaller for long words.
local function fit(text: string, width: number, most: number): number
	return math.min(most, math.floor(width / (math.max(1, #text) * 0.68)))
end

local function firstName(name: string): string
	local first = string.match(name, "^(%S+)") or name
	return if first == "Coach" or first == "Big" then string.match(name, "(%S+)$") or name else first
end

-- "Ryo: train squat for 10 minutes" -> "Train squat for 10 minutes" (the card has the name already).
local function taskWords(text: string): string
	local short = string.gsub(text, "^%w+: ", "")
	return string.upper(string.sub(short, 1, 1)) .. string.sub(short, 2)
end

local function clockText(seconds: number): string
	local s = math.max(0, math.floor(seconds))
	if s >= 3600 then
		return string.format("%dh %02dm", s // 3600, (s % 3600) // 60)
	end
	return string.format("%dm %02ds", s // 60, s % 60)
end

-- "3 / 10 MIN", "2 / 3".
local function countText(progress: number, need: number, unit: string): string
	if unit == "min" then
		return string.format("%d / %d MIN", progress // 60, need // 60)
	end
	return string.format("%d / %d", math.floor(progress), need)
end

local function unitOf(job: GymQuestConfig.Job): string
	return if (job.kind == "Train" or job.kind == "Cardio" or job.kind == "Room") and job.need >= 60 then "min" else ""
end

local function personOf(id: string): any
	for _, person in ipairs(GymPeopleConfig.People) do
		if person.id == id then
			return person
		end
	end
	return nil
end

-- What a job gives, each with its picture.
local function paysOf(job: GymQuestConfig.Job, earned: boolean?): { Pay }
	local out: { Pay } = {}
	local secret = job.title ~= nil and not earned
	for _, grant in ipairs(job.pays) do
		if grant.kind == "Coins" then
			table.insert(out, { icon = BattlePassConfig.Icons.Coins, text = CoinConfig.format(grant.amount or 0) .. " COINS" })
		elseif grant.kind == "Spins" then
			table.insert(out, { icon = DailyRewardConfig.Icons.LuckWheel,
				text = if grant.count == 1 then "1 LUCK SPIN" else string.format("%d LUCK SPINS", grant.count or 0) })
		elseif grant.kind == "Booster" then
			local spec = RareStrongmanConfig.booster(grant.size or "")
			table.insert(out, { icon = spec and spec.icon, text = string.format("%d%% MORE STATS FOR %d MIN", if spec then spec.percent else 0, grant.minutes or 0) })
		elseif grant.kind == "CookSkip" then
			table.insert(out, { icon = BattlePassConfig.Icons.CookSkip, text = "COOK SKIP" })
		elseif grant.kind == "CoinBoost" then
			table.insert(out, { icon = BattlePassConfig.Icons.Coins, text = string.format("x%s COINS NEXT MEET", tostring(grant.factor)) })
		end
	end
	for _, piece in ipairs(job.pieces or {}) do
		table.insert(out, { icon = ItemIconConfig.icon(piece.look), text = if secret then (if #(job.pieces or {}) == 1 then "SOMETHING LEGENDARY" else "???")
			else string.upper(piece.name), secret = secret })
	end
	return out
end

-- ------------------------------------------------------------------------------------------------------------- faces

local faces: { [string]: ViewportFrame } = {}
local noFace: { [string]: boolean } = {} -- (on the page now with only their initial: drawn again once they are dressed)

-- Where a person stands in the world, or nil when they are too far away to be loaded here.
local function figureOf(key: string): Instance?
	local gym = Workspace:FindFirstChild("StarterGym")
	local lift = string.match(key, "^Coach_(%w+)$")
	local group = if lift then Workspace:FindFirstChild("QuestCoaches") else gym and gym:FindFirstChild("GymPeople")
	return group and group:FindFirstChild(if lift then "QuestCoach_" .. lift else key)
end

-- Where every piece of a figure is when it stands straight, not doing anything: the clothes are made round that pose, and
-- a still picture doesn't bend them.
local function standing(figure: Instance): { [BasePart]: CFrame }
	local rest: { [BasePart]: CFrame } = {}
	local root = figure:FindFirstChild("HumanoidRootPart")
	if root == nil or not root:IsA("BasePart") then
		return rest
	end
	rest[root] = CFrame.identity
	-- { one piece, the other, the second's place from the first (nil: as they are now, a stiff joint) }
	local links: { { any } } = {}
	for _, joint in ipairs(figure:GetDescendants()) do
		if joint:IsA("Motor6D") then
			table.insert(links, { joint.Part0, joint.Part1, joint.C0 * joint.C1:Inverse() })
		elseif joint:IsA("AnimationConstraint") or joint:IsA("RigidConstraint") then
			-- (bodies' joints; hair and hats)
			local from, to = joint.Attachment0, joint.Attachment1
			if from and to then
				table.insert(links, { from.Parent, to.Parent, from.CFrame * to.CFrame:Inverse() })
			end
		elseif joint:IsA("WeldConstraint") or joint:IsA("Weld") then
			table.insert(links, { joint.Part0, joint.Part1 })
		end
	end
	for _ = 1, 12 do
		local moved = false
		for _, link in ipairs(links) do
			local one, other = link[1], link[2]
			if one and other and (rest[one] == nil) ~= (rest[other] == nil) then
				local step = link[3] or one.CFrame:ToObjectSpace(other.CFrame)
				if rest[one] then
					rest[other] = rest[one] * step
				else
					rest[one] = rest[other] * step:Inverse()
				end
				moved = true
			end
		end
		if not moved then
			break
		end
	end
	-- A one-piece outfit's own box stands well above where the body bends it to: its collar goes to the top of the chest.
	local chest, head = figure:FindFirstChild("UpperTorso"), figure:FindFirstChild("Head")
	if chest and head and chest:IsA("BasePart") and head:IsA("BasePart") and rest[chest] and rest[head] then
		local collar = rest[chest].Position.Y + chest.Size.Y * 0.43
		for part, at in pairs(rest) do
			if part.Name ~= "Handle" and part.Size.Y > 4 and at.Position.Y + part.Size.Y / 2 > rest[head].Position.Y + head.Size.Y then
				rest[part] = at + Vector3.new(0, collar - part.Size.Y / 2 - at.Position.Y, 0)
			end
		end
	end
	return rest
end

-- A still of the person's head and shoulders; nil when they aren't loaded.
local function faceOf(key: string): ViewportFrame?
	local known = faces[key]
	if known then
		return known
	end
	local figure = figureOf(key)
	local head = figure and figure:FindFirstChild("Head")
	-- (only once they are dressed)
	if figure == nil or head == nil or not head:IsA("BasePart") or figure:FindFirstChild("Outfit") == nil
		or figure:FindFirstChild("OutfitOld") then
		return nil
	end
	local view = Instance.new("ViewportFrame")
	view.Name = "Face"
	view.BackgroundTransparency = 1
	view.Size = UDim2.fromScale(1, 1)
	view.Ambient = Color3.fromRGB(190, 190, 196)
	view.LightColor = Color3.fromRGB(255, 250, 240)
	view.LightDirection = Vector3.new(-0.4, -0.7, -0.6)
	local rest = standing(figure)
	local base = rest[head]
	if base == nil then
		view:Destroy()
		return nil
	end
	-- (dressed on the server, but still kept out of sight on this screen until the clothes have loaded: MuscleWearGate. A
	-- picture made now would be an empty one, and kept)
	for part in pairs(rest) do
		if part:GetAttribute(ClothesConfig.HiddenWasAttribute) ~= nil then
			view:Destroy()
			return nil
		end
	end
	for part, at in pairs(rest) do
		-- (what is near the head: hair, hat, glasses, the shoulders and the top)
		local near = base:PointToObjectSpace(at.Position)
		local half = part.Size / 2
		local reach = Vector3.new(math.max(0, math.abs(near.X) - half.X), math.max(0, math.abs(near.Y) - half.Y), math.max(0, math.abs(near.Z) - half.Z))
		if part.Transparency < 1 and part.Name ~= "HumanoidRootPart" and reach.Magnitude <= head.Size.Y * 1.2 then
			local archivable = part.Archivable -- (some pieces are kept out of copies)
			part.Archivable = true
			local copy = part:Clone()
			part.Archivable = archivable
			if copy then
				for _, inside in ipairs(copy:GetDescendants()) do
					if inside.Parent and not (inside:IsA("DataModelMesh") or inside:IsA("Decal") or inside:IsA("SurfaceAppearance")) then
						inside:Destroy()
					end
				end
				copy.Anchored = true
				copy.CFrame = base:ToObjectSpace(at)
				copy.Parent = view
			end
		end
	end
	local camera = Instance.new("Camera")
	camera.FieldOfView = 24
	local far = head.Size.Y * 4.7
	camera.CFrame = CFrame.lookAt(Vector3.new(-far * 0.28, head.Size.Y * 0.12, -far), Vector3.new(0, head.Size.Y * 0.02, 0))
	camera.Parent = view
	view.CurrentCamera = camera
	faces[key] = view
	return view
end

local FACE_COLOURS = { Color3.fromRGB(94, 160, 240), Color3.fromRGB(240, 150, 70), Color3.fromRGB(110, 190, 120), Color3.fromRGB(190, 130, 230),
	Color3.fromRGB(236, 110, 120), Color3.fromRGB(90, 190, 200) }

-- A person's picture in a rounded frame; their initial when they aren't loaded.
local function portrait(parent: Instance, key: string, name: string, x: number, y: number, size: number)
	local sum = 0
	for i = 1, #key do
		sum += string.byte(key, i)
	end
	local frame = make("Frame", { Name = "Portrait", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = UIFancy.White, BorderSizePixel = 0, ClipsDescendants = true, Parent = parent })
	corner(frame, 12)
	local colour = FACE_COLOURS[sum % #FACE_COLOURS + 1]
	gradient(frame, colour:Lerp(UIFancy.White, 0.35), colour:Lerp(Color3.new(0, 0, 0), 0.12))
	UIFancy.outline(frame, 2.5, INK)
	local face = faceOf(key)
	noFace[key] = if face then nil else true
	if face then
		local copy = face:Clone()
		copy.CurrentCamera = copy:FindFirstChildOfClass("Camera")
		UIFancy.corner(copy :: any, UDim.new(0, 12))
		copy.Parent = frame
	else
		local initial = UIFancy.words(frame, "Initial", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), size * 0.5, 3)
		initial.Text = string.upper(string.sub(firstName(name), 1, 1))
	end
end

-- ------------------------------------------------------------------------------------------------------------ the quests

local STATE_ORDER = { Ready = 1, Active = 2, Offer = 3, Shut = 4, Paid = 5 }

-- "SUPPLEMENT BAR": the room's label, or its name with its words apart.
local function roomWords(room: string): string
	local outside = GymPeopleConfig.Places[room]
	if outside then
		return outside.label
	end
	local label = StarterGymConfig.roomLabel(room)
	return if label == string.upper(room) then string.upper((string.gsub(room, "(%l)(%u)", "%1 %2"))) else label
end

local function roomOf(key: string, person: any?): string
	if person then
		return roomWords(person.room)
	end
	local figure = figureOf(key)
	local room = figure and figure:GetAttribute("Room")
	return if typeof(room) == "string" then roomWords(room) else "UPSTAIRS"
end

local function coachCards(): { Card }
	local out = {}
	local views = QuestTracker.views()
	for _, lift in ipairs(LIFTS) do
		local coach, view = QuestConfig.Coaches[lift], views[lift]
		if view then
			local key = "Coach_" .. lift
			local mine = view.taken or (view.goodLifts or 0) > 0
			table.insert(out, {
				key = key, name = coach.name, place = roomOf(key),
				task = string.format("Make %d good %s in meets today", view.needed, QuestConfig.Plural[lift]),
				need = view.needed, progress = view.goodLifts, unit = "",
				state = if view.done then "Paid" elseif mine then "Active" else "Offer",
				says = if view.done then "DONE TODAY" elseif mine then "IN PROGRESS" else "ASK " .. string.upper(firstName(coach.name)),
				pays = { { text = string.format("+%d DAY OF %s TRAINING", QuestConfig.RewardTrainingDays, string.upper(lift)) } },
			})
		end
	end
	return out
end

local function jobCard(id: string, entry: any): Card?
	local person, job = personOf(id), GymQuestConfig.job(id, entry.job)
	if person == nil or person.away or job == nil then
		return nil
	end
	local state, says = entry.state, ""
	local first = string.upper(firstName(person.name))
	if state == "Offer" then
		says = "ASK " .. first
		local room = if GymQuestConfig.Lines[id] then "Yes" else GymJobs.room()
		if room ~= "Yes" then
			state, says = "Shut", if room == "TooMany" then "FINISH ONE FIRST" else "TOMORROW"
		end
	elseif state == "Active" then
		says = "IN PROGRESS"
	elseif state == "Ready" then
		local to = job.to and personOf(job.to)
		says = if to then "TAKE IT TO " .. string.upper(firstName(to.name)) else "GO BACK TO " .. first
	else
		state, says = "Paid", if GymQuestConfig.Lines[id] then "ALL DONE" else "DONE TODAY"
	end
	return {
		key = id, name = person.name, place = roomOf(id, person), task = taskWords(job.task), need = job.need,
		progress = if state == "Paid" then job.need else entry.progress, unit = unitOf(job), state = state, says = says, pays = paysOf(job, state == "Paid"),
	}
end

-- Everyone's daily jobs in GymPeopleConfig's order, then by state.
local function sorted(list: { Card }): { Card }
	local place: { [Card]: number } = {}
	for index, card in ipairs(list) do
		place[card] = index
	end
	table.sort(list, function(a, b)
		local sa, sb = (STATE_ORDER :: any)[a.state] or 9, (STATE_ORDER :: any)[b.state] or 9
		if sa ~= sb then
			return sa < sb
		end
		return place[a] < place[b]
	end)
	return list
end

local function jobCards(sets: boolean): { Card }
	local out = {}
	local view = GymJobs.view()
	for _, person in ipairs(GymPeopleConfig.People) do
		local entry = view and view.jobs[person.id]
		if entry and entry.state ~= "Locked" and (GymQuestConfig.Lines[person.id] ~= nil) == sets then
			local card = jobCard(person.id, entry)
			if card then
				table.insert(out, card)
			end
		end
	end
	return out
end

local function myCards(): { Card }
	local out = {}
	for _, list in ipairs({ jobCards(true), coachCards(), jobCards(false) }) do
		for _, card in ipairs(list) do
			if card.state == "Active" or card.state == "Ready" then
				table.insert(out, card)
			end
		end
	end
	return sorted(out)
end

local function todayCards(): { Card }
	local out = coachCards()
	for _, card in ipairs(jobCards(false)) do
		table.insert(out, card)
	end
	return sorted(out)
end

-- How many quests are waiting to be paid.
local function readyCount(): number
	local n, view = 0, GymJobs.view()
	for id, entry in pairs(if view then view.jobs else {}) do
		local person = personOf(id)
		if entry.state == "Ready" and person and not person.away then
			n += 1
		end
	end
	return n
end

-- Everything that decides how the pages look, but not how far a quest has counted.
local function signature(): string
	local parts = {}
	for _, list in ipairs({ coachCards(), jobCards(true), jobCards(false) }) do
		for _, card in ipairs(list) do
			table.insert(parts, card.key .. card.task .. card.state .. card.says)
		end
	end
	local view = GymJobs.view()
	for _, person in ipairs(GymPeopleConfig.People) do
		local entry = view and view.jobs[person.id]
		for id, mine in pairs(entry and entry.has or {}) do
			if mine then
				table.insert(parts, id)
			end
		end
	end
	table.sort(parts)
	return table.concat(parts, "|")
end

-- ------------------------------------------------------------------------------------------------------------ the pieces

local function paper(parent: Instance, name: string, x: number, y: number, w: number, h: number, faded: boolean): Frame
	local sheet = make("Frame", { Name = name, Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, h), BackgroundColor3 = UIFancy.White,
		BorderSizePixel = 0, Parent = parent })
	corner(sheet, 8)
	gradient(sheet, if faded then Color3.fromRGB(214, 208, 194) else PAPER, if faded then Color3.fromRGB(190, 182, 164) else PAPER_LOW)
	UIFancy.outline(sheet, 2.5, INK)
	return sheet
end

local function pill(parent: Instance, text: string, x: number, y: number, w: number, colour: Color3, ink: Color3): Frame
	local made = make("Frame", { Name = "State", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 28), BackgroundColor3 = colour,
		BorderSizePixel = 0, Parent = parent })
	corner(made, 14)
	UIFancy.outline(made, 2, INK)
	local label = words(made, "Words", text, 4, 0, w - 8, 28, fit(text, w - 14, 17), ink, true)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextWrapped = false
	return made
end

local PILLS = {
	Ready = { GREEN, UIFancy.White }, Active = { PROGRESS_BLUE, UIFancy.White }, Offer = { MARK_YELLOW, INK },
	Shut = { GREY, UIFancy.White }, Paid = { GREY, UIFancy.White },
} :: { [string]: { Color3 } }

local function progressBar(parent: Instance, x: number, y: number, w: number, progress: number, need: number, unit: string, ready: boolean): Bar
	local track = make("Frame", { Name = "Track", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(w, 20), BackgroundColor3 = Color3.fromRGB(70, 60, 48),
		BorderSizePixel = 0, Parent = parent })
	corner(track, 10)
	UIFancy.outline(track, 2, INK)
	local share = math.clamp(progress / math.max(need, 1), 0, 1)
	local fill = make("Frame", { Name = "Fill", Size = UDim2.fromScale(share, 1), BackgroundColor3 = if ready then GREEN else PROGRESS_BLUE,
		BorderSizePixel = 0, Visible = share > 0.02, Parent = track })
	corner(fill, 10)
	local label = UIFancy.words(track, "Count", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 15, 2)
	label.Text = countText(progress, need, unit)
	label.ZIndex = 3
	return { fill = fill, label = label }
end

local function questCard(parent: Instance, card: Card, x: number, y: number, bars: { [string]: Bar }): Frame
	local done = card.state == "Paid"
	local sheet = paper(parent, card.key, x, y, CARD_W, CARD_H, done or card.state == "Shut")
	portrait(sheet, card.key, card.name, 12, 12, 92)
	-- (a quest you have is pinned up)
	if card.state == "Active" or card.state == "Ready" then
		local pin = make("Frame", { Name = "Pin", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(CARD_W - 18, 16),
			Size = UDim2.fromOffset(16, 16), BackgroundColor3 = if card.state == "Ready" then GREEN else PIN, BorderSizePixel = 0, Parent = sheet })
		corner(pin, 8)
		UIFancy.outline(pin, 2, INK)
	end
	words(sheet, "Name", string.upper(card.name), 116, 8, 240, 22, 18, INK, true)
	-- (the room beside the name, smaller when both are long: COACH SQUATAVIOUS in the WARM-UP & MOBILITY room)
	local beside = CARD_W - 36 - (116 + #card.name * 18 * 0.65 + 10)
	local place = words(sheet, "Place", card.place, 0, 8, CARD_W - 36, 22,
		math.clamp(math.floor(beside / (math.max(1, #card.place) * 0.62)), 11, 15), SOFT_INK)
	place.TextXAlignment = Enum.TextXAlignment.Right
	local task_ = words(sheet, "Task", card.task, 116, 31, CARD_W - 130, 42, 18)
	task_.TextYAlignment = Enum.TextYAlignment.Center
	-- the bar (a delivery only has to get there), then the state on the same line
	if card.need > 1 and card.state ~= "Offer" and card.state ~= "Shut" then
		bars[card.key] = progressBar(sheet, 116, 80, 176, card.progress, card.need, card.unit, card.state ~= "Active")
	end
	local look = PILLS[card.state]
	pill(sheet, card.says, 304, 76, CARD_W - 304 - 12, look[1], look[2])
	-- what it gives
	local at = 12
	for _, pay in ipairs(card.pays) do
		if at > CARD_W - 60 then
			break
		end
		if pay.icon and pay.icon ~= "" then
			make("ImageLabel", { Name = "Icon", BackgroundTransparency = 1, Position = UDim2.fromOffset(at, 110), Size = UDim2.fromOffset(32, 32),
				Image = pay.icon, ImageColor3 = if pay.secret then INK else UIFancy.White, ScaleType = Enum.ScaleType.Fit, Parent = sheet })
			if pay.secret then
				UIFancy.words(sheet, "Secret", UDim2.fromOffset(at, 110), UDim2.fromOffset(32, 32), 22, 2).Text = "?"
			end
			at += 36
		end
		local room = if #card.pays > 1 then (CARD_W - 24) // #card.pays - 42 else CARD_W - at - 12
		words(sheet, "Pay", pay.text, at, 110, room, 32, fit(pay.text, room, 17), if done then SOFT_INK else INK, true).TextWrapped = false
		at += room + 6
	end
	return sheet
end

local KIND_WORDS = { Entrance = "WALK-OUT", Celebration = "CELEBRATION", Fail = "FAIL" }

local function tick(parent: Instance, x: number, y: number, size: number)
	local disc = make("Frame", { Name = "Tick", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size), BackgroundColor3 = GREEN,
		BorderSizePixel = 0, ZIndex = 4, Parent = parent })
	corner(disc, size // 2)
	UIFancy.outline(disc, 2, INK)
	-- (drawn: a short and a long stroke)
	for _, spec in ipairs({ { 0.34, 0.58, 0.28, 45 }, { 0.57, 0.49, 0.48, -50 } }) do
		local line = make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(spec[1], spec[2]),
			Size = UDim2.new(spec[3], 0, 0, math.max(3, size // 8)), Rotation = spec[4], BackgroundColor3 = UIFancy.White, BorderSizePixel = 0, ZIndex = 5, Parent = disc })
		corner(line, 2)
	end
end

local function setHeight(line: GymQuestConfig.Line): number
	return STEPS_Y + STEP_BIG + (#line.steps - 1) * (STEP_SMALL + STEP_GAP) + 12
end

-- What a set quest gives: its picture once earned; before that only its shape in the dark, in the set's own colour.
local function giftTile(parent: Instance, pay: Pay, x: number, y: number, size: number, colour: Color3)
	local slot = make("Frame", { Name = "Gift", Position = UDim2.fromOffset(x, y), Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = UIFancy.White, BorderSizePixel = 0, Parent = parent })
	corner(slot, 8)
	if pay.secret then
		gradient(slot, colour, colour:Lerp(Color3.new(0, 0, 0), 0.78))
	end
	UIFancy.outline(slot, if pay.secret then 2 else 1.5, if pay.secret then INK else SOFT_INK)
	make("ImageLabel", { Name = "Picture", BackgroundTransparency = 1, Position = UDim2.fromOffset(2, 2), Size = UDim2.new(1, -4, 1, -4),
		Image = pay.icon or "", ImageColor3 = if pay.secret then Color3.new(0, 0, 0) else UIFancy.White, ScaleType = Enum.ScaleType.Fit, Parent = slot })
	if pay.secret then
		local mark = UIFancy.words(slot, "Secret", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), math.floor(size * 0.52), 2.5)
		mark.Text = "?"
		mark.ZIndex = 3
	end
end

local function setCard(parent: Instance, person: any, entry: any, y: number, bars: { [string]: Bar }): Frame
	local line = GymQuestConfig.Lines[person.id]
	local first = string.upper(firstName(person.name))
	local setName, setColour = line.set, GREY
	for _, set in ipairs(GearStatsConfig.Sets) do
		if set.id == line.set then
			setName, setColour = set.name, set.colour
		end
	end
	local tall = setHeight(line)
	local sheet = paper(parent, "Set_" .. person.id, 0, y, SET_W, tall, false)

	-- Left: who, and the three moves.
	portrait(sheet, person.id, person.name, 14, 14, 86)
	words(sheet, "Set", string.upper(setName), 112, 12, 284, 32, 25, INK, true)
	local who = string.format("%s  ·  %s", person.name, roomWords(person.room))
	words(sheet, "Who", who, 112, 44, 284, 22, fit(who, 284, 16), SOFT_INK)
	local owned = 0
	for _, move in ipairs(line.rolls) do
		owned += if entry.has and entry.has[move.id] then 1 else 0
	end
	local all = owned == #line.rolls
	local head = words(sheet, "MovesHead", string.format("1. WIN THE MOVES: %d OF %d", owned, #line.rolls), 112, 70, 284, 26, 18, if all then GREEN else INK, true)
	head.TextWrapped = false
	for index, move in ipairs(line.rolls) do
		local mine = entry.has ~= nil and entry.has[move.id] == true
		local x = 14 + (index - 1) * 128
		local tile = make("Frame", { Name = "Move" .. index, Position = UDim2.fromOffset(x, 112), Size = UDim2.fromOffset(120, 142),
			BackgroundColor3 = if mine then Color3.fromRGB(206, 238, 206) else Color3.fromRGB(222, 212, 188), BorderSizePixel = 0, Parent = sheet })
		corner(tile, 8)
		UIFancy.outline(tile, 2, if mine then GREEN else INK)
		local picture = make("ImageLabel", { Name = "Picture", Position = UDim2.fromOffset(4, 4), Size = UDim2.new(1, -8, 0, 74), BackgroundColor3 = INK,
			BorderSizePixel = 0, Image = LoadoutConfig.pictureOf(move.kind, move.id) or "", ScaleType = Enum.ScaleType.Crop, Parent = tile })
		corner(picture, 6)
		if mine then
			tick(tile, 88, 6, 26)
		else
			picture.ImageColor3 = Color3.fromRGB(205, 205, 210)
		end
		local kindLabel = words(tile, "Kind", KIND_WORDS[move.kind], 0, 80, 120, 20, 14, SOFT_INK, true)
		local nameLabel = words(tile, "Name", move.name, 4, 100, 112, 38, 14)
		kindLabel.TextXAlignment, nameLabel.TextXAlignment = Enum.TextXAlignment.Center, Enum.TextXAlignment.Center
	end
	-- (their moves won: what makes a meet count, while that is what they are on)
	local step = line.steps[entry.job]
	local rule = if all and step and entry.state ~= "Paid" and (step.kind == "CleanLift" or step.kind == "PerfectMeet") then line.rule else nil
	words(sheet, "How", if rule then rule elseif all then first .. "'S QUESTS ARE OPEN" else string.format("All three are Legendary. Spin at %s, ground floor: %s coins.",
		CelebrationConfig.Spin.npcName, CoinConfig.format(CelebrationConfig.Spin.price)), 14, 262, 376, 46, if all and not rule then 18 else 16, if rule then INK elseif all then GREEN else SOFT_INK, all and not rule)

	-- Right: their quests, in order.
	make("Frame", { Name = "Fold", Position = UDim2.fromOffset(406, 14), Size = UDim2.fromOffset(2, tall - 28), BackgroundColor3 = SOFT_INK,
		BackgroundTransparency = 0.6, BorderSizePixel = 0, Parent = sheet })
	words(sheet, "StepsHead", string.format("2. THEN DO %s'S QUESTS", first), 422, 8, 560, 26, 18, INK, true)
	words(sheet, "Promise", line.promise, 422, 32, 560, 20, 15, SOFT_INK)
	local rowW, y = SET_W - 434, STEPS_Y
	-- (the one they are on first, then what comes, then what is done: on a phone the last ones are below the edge)
	local order = {}
	local from = if entry.state == "Paid" then 1 else entry.job
	for index = from, #line.steps do
		table.insert(order, index)
	end
	for index = 1, from - 1 do
		table.insert(order, index)
	end
	for _, index in ipairs(order) do
		local one = line.steps[index]
		local state = if entry.state == "Paid" or index < entry.job then "Done" elseif index > entry.job then "Later" else entry.state
		local now = state == "Active" or state == "Ready" or state == "Offer"
		local big = state ~= "Done" and state ~= "Later" -- (the one they are on, or the first while the line is shut)
		local rowH = if big then STEP_BIG else STEP_SMALL
		local row = make("Frame", { Name = "Step" .. index, Position = UDim2.fromOffset(420, y), Size = UDim2.fromOffset(rowW, rowH),
			BackgroundColor3 = if now then Color3.fromRGB(255, 236, 160) elseif state == "Done" then Color3.fromRGB(206, 238, 206) else Color3.fromRGB(226, 217, 196),
			BorderSizePixel = 0, Parent = sheet })
		y += rowH + STEP_GAP
		corner(row, 8)
		UIFancy.outline(row, 2, if now or state == "Done" then INK else SOFT_INK)
		if state == "Done" then
			tick(row, 10, 11, 32)
		else
			local disc = make("Frame", { Name = "Number", Position = UDim2.fromOffset(10, 11), Size = UDim2.fromOffset(32, 32),
				BackgroundColor3 = if now then MARK_YELLOW else GREY, BorderSizePixel = 0, Parent = row })
			corner(disc, 16)
			UIFancy.outline(disc, 2, INK)
			local number = words(disc, "Words", tostring(index), 0, 0, 32, 32, 18, if now then INK else UIFancy.White, true)
			number.TextXAlignment = Enum.TextXAlignment.Center
		end
		-- What it gives, at the right: one thing big, more of them side by side.
		local pays = paysOf(one, state == "Done")
		local size = if not big then STEP_SMALL - 12 elseif #pays == 1 then STEP_BIG - 16 else 58
		local giftsX = rowW - 8 - #pays * (size + 4) + 4
		for spot, pay in ipairs(pays) do
			giftTile(row, pay, giftsX + (spot - 1) * (size + 4), (rowH - size) // 2, size, setColour)
		end
		local textW = giftsX - 60
		local ink = if now or state == "Done" then INK else SOFT_INK
		words(row, "Title", one.title or "", 52, if big then 6 else 5, textW, 22, if big then 20 else 17, ink, true)
		if state == "Done" then
			-- (earned: now it may be called by its name)
			local got = {}
			for _, piece in ipairs(one.pieces or {}) do
				table.insert(got, (string.gsub(piece.name, "^the ", "")))
			end
			local names = table.concat(got, ", ")
			words(row, "Got", names, 52, 27, textW, 22, math.max(12, fit(names, textW, 16)), GREEN).TextWrapped = false
		else
			words(row, "Task", taskWords(one.task), 52, if big then 28 else 27, textW, 22, 16, ink)
		end
		if big then
			local clue = words(row, "Clue", one.clue or "", 52, 50, textW, 36, 15, SOFT_INK)
			clue.TextYAlignment = Enum.TextYAlignment.Top
		end
		if state == "Active" then
			bars[person.id] = progressBar(row, 52, 87, math.min(textW, 220), entry.progress, one.need, unitOf(one), false)
		elseif state == "Ready" then
			words(row, "Go", "DONE! GO BACK TO " .. first, 52, 86, textW, 22, 16, GREEN, true)
		elseif state == "Offer" then
			words(row, "Go", "ASK " .. first .. " TO START", 52, 86, textW, 22, 16, Color3.fromRGB(176, 104, 0), true)
		elseif state == "Locked" then
			words(row, "Go", "WIN THE THREE MOVES FIRST", 52, 86, textW, 22, 16, SOFT_INK, true)
		end
	end
	return sheet
end

-- ------------------------------------------------------------------------------------------------------------ the screen

function QuestsMenu.start()
	if started then
		return
	end
	started = true
	local player = Players.LocalPlayer

	local gui = Instance.new("ScreenGui")
	gui.Name = "Quests"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.DisplayOrder = 6
	UIStyle.fitToScreen(gui)

	-- THE BUTTON: under REWARDS, the same size and make, in blue, with the "!" that is over the quest people's heads.
	local tab = make("TextButton", { Name = "Tab", Position = UDim2.fromOffset(12, 152), Size = UDim2.fromOffset(150, 52), BackgroundTransparency = 1,
		Text = "", AutoButtonColor = false, Parent = gui })
	local face = make("Frame", { Name = "Face", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = UIFancy.White, BorderSizePixel = 0, Parent = tab })
	corner(face, 12)
	gradient(face, BLUE_TOP, BLUE_BOTTOM)
	UIFancy.outline(face, 3)
	local faceScale = make("UIScale", { Parent = face })
	local mark = make("Frame", { Name = "Mark", Position = UDim2.fromOffset(8, 8), Size = UDim2.fromOffset(36, 36), BackgroundColor3 = MARK_YELLOW,
		BorderSizePixel = 0, Parent = face })
	corner(mark, 18)
	UIFancy.outline(mark, 2.5)
	local sign = words(mark, "Sign", "!", 0, 0, 36, 36, 28, C.ink, true)
	sign.TextXAlignment = Enum.TextXAlignment.Center
	local tabWords = UIFancy.words(face, "Words", UDim2.fromOffset(48, 0), UDim2.new(1, -52, 1, 0), 22, 2.5)
	tabWords.Text = "QUESTS"
	local dot = make("Frame", { Name = "Dot", AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(1, -6, 0, 4), Size = UDim2.fromOffset(28, 28),
		BackgroundColor3 = GREEN, BorderSizePixel = 0, Visible = false, ZIndex = 3, Parent = face })
	corner(dot, 14)
	UIFancy.outline(dot, 2)
	local dotWords = UIFancy.words(dot, "Count", UDim2.fromScale(0, 0), UDim2.fromScale(1, 1), 18, 2)
	dotWords.ZIndex = 4
	local hovered = false
	local function swell(size: number)
		TweenService:Create(faceScale, TweenInfo.new(0.12), { Scale = size }):Play()
	end
	tab.MouseEnter:Connect(function()
		hovered = true
		swell(1.05)
	end)
	tab.MouseLeave:Connect(function()
		hovered = false
		swell(1)
	end)

	-- THE CLIPBOARD.
	local holder, body = UIStyle.panel(gui, "Panel", UDim2.fromScale(0.5, 0.5), UDim2.fromOffset(PANEL_W, PANEL_H))
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Visible = false
	UIStyle.titleTag(holder, "Tag", "QUESTS", UDim2.fromOffset(-18, -30), UDim2.fromOffset(220, 52), nil, "star")
	UIStyle.exitButton(holder, "Back", "BACK", UDim2.new(1, -150, 1, 20), function()
		holder.Visible = false
	end)
	if PHONE then
		UIPhone.sides(gui, holder)
	end

	local page = "Mine"
	local drawn = ""
	local bars: { [string]: Bar } = {}
	local popList: { GuiObject } = {}
	local resetAt = os.clock()

	local list = make("ScrollingFrame", { Name = "List", BackgroundTransparency = 1, BorderSizePixel = 0, Position = UDim2.fromOffset(SIDE - 6, PAGE_Y),
		Size = UDim2.new(1, -SIDE * 2 + 22, 1, -PAGE_Y - 14), ScrollBarThickness = if PHONE then 12 else 8, ScrollBarImageColor3 = C.yellow,
		ScrollingDirection = Enum.ScrollingDirection.Y, CanvasSize = UDim2.new(), Parent = body })
	local sheetHolder = make("Frame", { Name = "Cards", BackgroundTransparency = 1, Position = UDim2.fromOffset(6, 6), Size = UDim2.fromOffset(SET_W, 100), Parent = list })
	make("UIScale", { Scale = SCALE, Parent = sheetHolder })
	local side = UIFancy.words(body, "Side", UDim2.new(1, if PHONE then -560 else -420, 0, if PHONE then 22 else 28), UDim2.fromOffset(if PHONE then 530 else 392, if PHONE then 60 else 48),
		if PHONE then 26 else 18, 2)
	side.TextXAlignment = Enum.TextXAlignment.Right

	local redraw: () -> ()
	local buttons, markTab = UIPhone.tabs(body, SIDE, if PHONE then 20 else 26, if PHONE then Vector2.new(250, 64) else Vector2.new(180, 50),
		{ { id = "Mine", text = "MY QUESTS" }, { id = "Today", text = "TODAY" }, { id = "Sets", text = "GEAR SETS" } }, function(id: string)
			if id ~= page then
				page = id
				list.CanvasPosition = Vector2.zero
				redraw()
				UIMotion.stagger(popList, 0.03)
			end
		end)
	if not PHONE then
		for _, button in pairs(buttons) do
			button.TextSize = 21
		end
	end

	local function sideText()
		local view = GymJobs.view()
		if view == nil then
			side.Text = ""
		elseif page == "Sets" then
			side.Text = "KEPT FOR GOOD, NO DAILY LIMIT"
		else
			side.Text = string.format("GYM JOBS DONE TODAY: %d OF %d\nNEW ONES IN %s", view.paid, GymQuestConfig.MaxPaidPerDay, clockText(resetAt - os.clock()))
		end
	end

	redraw = function()
		drawn = signature()
		sheetHolder:ClearAllChildren()
		make("UIScale", { Scale = SCALE, Parent = sheetHolder })
		table.clear(bars)
		table.clear(noFace)
		table.clear(popList)
		markTab(page)
		sideText()
		local tall = 0
		if page == "Sets" then
			local view = GymJobs.view()
			for _, person in ipairs(GymPeopleConfig.People) do
				local entry = view and view.jobs[person.id]
				if entry and GymQuestConfig.Lines[person.id] and not person.away then
					table.insert(popList, setCard(sheetHolder, person, entry, tall, bars))
					tall += setHeight(GymQuestConfig.Lines[person.id]) + GAP
				end
			end
		else
			local cards = if page == "Mine" then myCards() else todayCards()
			for index, card in ipairs(cards) do
				local column, row = (index - 1) % 2, (index - 1) // 2
				table.insert(popList, questCard(sheetHolder, card, column * (CARD_W + GAP), row * (CARD_H + GAP), bars))
				tall = (row + 1) * (CARD_H + GAP)
			end
			if #cards == 0 then
				local empty = paper(sheetHolder, "Empty", (SET_W - 560) // 2, 60, 560, 150, false)
				local head = words(empty, "Head", if GymJobs.view() == nil then "LOADING..." else "NO QUESTS RIGHT NOW", 20, 20, 520, 40, 28, INK, true)
				local text = words(empty, "Text", "Look for the yellow \"!\" over people's heads, or see TODAY for who has work for you.", 30, 64, 500, 64, 18, SOFT_INK)
				head.TextXAlignment, text.TextXAlignment = Enum.TextXAlignment.Center, Enum.TextXAlignment.Center
				tall = 230
			end
		end
		sheetHolder.Size = UDim2.fromOffset(SET_W, tall)
		list.CanvasSize = UDim2.fromOffset(0, tall * SCALE + 8)
	end

	-- New numbers: the pages again when a quest changed state, else only the bars.
	local function refresh()
		local waiting = readyCount()
		dot.Visible = waiting > 0
		dotWords.Text = tostring(waiting)
		if not holder.Visible then
			return
		elseif signature() ~= drawn then
			redraw()
			return
		end
		for _, cards in ipairs({ coachCards(), jobCards(true), jobCards(false) }) do
			for _, card in ipairs(cards) do
				local bar = bars[card.key]
				if bar then
					local share = math.clamp(card.progress / math.max(card.need, 1), 0, 1)
					bar.fill.Visible = share > 0.02
					bar.fill.Size = UDim2.fromScale(share, 1)
					bar.label.Text = countText(card.progress, card.need, card.unit)
				end
			end
		end
		sideText()
	end
	GymJobs.onChange(function(view)
		resetAt = os.clock() + view.resetIn
		refresh()
	end)
	QuestTracker.onChange(refresh)

	UIScreen.adopt(gui, holder, { title = "QUESTS", accent = BLUE_TOP, personality = "clipboard", sound = "Clap", picture = false,
		onOpen = function()
			UIMotion.stagger(popList, 0.03)
		end })

	-- The number breathes while something is ready; the countdown moves while the board is open.
	task.spawn(function()
		while true do
			task.wait(1)
			if holder.Visible then
				sideText()
				for key in pairs(noFace) do
					if faceOf(key) then
						redraw()
						break
					end
				end
			elseif dot.Visible and not hovered then
				TweenService:Create(faceScale, TweenInfo.new(0.35, Enum.EasingStyle.Sine), { Scale = 1.06 }):Play()
				task.wait(0.4)
				TweenService:Create(faceScale, TweenInfo.new(0.35, Enum.EasingStyle.Sine), { Scale = 1 }):Play()
				task.wait(1)
			end
		end
	end)
	-- A meet starting closes it, as it does REWARDS.
	player:GetAttributeChangedSignal("LocalMeetHall"):Connect(function()
		if player:GetAttribute("LocalMeetHall") ~= nil then
			holder.Visible = false
		end
	end)
	tab.Activated:Connect(function()
		if holder.Visible then
			holder.Visible = false
			return
		end
		page = if #myCards() > 0 then "Mine" else "Today"
		list.CanvasPosition = Vector2.zero
		redraw()
		holder.Visible = true
	end)

	gui.Parent = player:WaitForChild("PlayerGui")
end

return QuestsMenu
