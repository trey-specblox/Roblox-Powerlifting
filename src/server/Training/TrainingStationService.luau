--!strict
--[[
	TrainingStationService
	Server / Training

	The universal gym training racks of checkpoints 5B.6 and 5B.7
	(GAME_DESIGN.md section 34.3, 34.5, 34.7 and 34.12). The ONLY caller of
	PlayerDataService.awardTrainingProgression and
	PlayerDataService.awardTechniqueTraining, and therefore the only place
	Competition Number (section 34.2) or rack technique is ever earned.

	=========================================================================
	HOW A PLAYER USES A RACK
	=========================================================================

	Every rack is identical: one ProximityPrompt (its name, and "Train / Practice"
	or "In use"; racks have no floating sign since 2026-10-21), held E for
	PromptHoldSeconds. The prompt fires on the SERVER with the Player who held
	it. The server checks the player is really standing there and the rack is
	free, RESERVES it for them, and tells their client to open the Training
	Selection menu. Holding E at your own rack reopens the menu.

	In the menu the player picks Competition Number (a lift) or Technique (a
	lift and a primary stat) and presses Start Training. That is a REQUEST over
	TrainingMenuRequest; this service re-validates everything (TrainingRemotes
	lists what the client may and may not send).

	Or they pick Practice Lifts: GymPractice takes over the rack and the lifter
	until they leave it. Nothing is earned or saved meanwhile.

	Racks are found through CollectionService (TrainingStationConfig.StationTag
	plus a "StationId" attribute), so adding a rack means placing a tagged
	model -- no new script, no progression code per rack.

	=========================================================================
	THE TICK
	=========================================================================

	ONE loop for the whole server, every TickSeconds. For each rack occupant:

		1. Check presence (in game, data loaded, alive, within range). Any
		   failure ends the occupancy with NO credit for the interval.
		2. Otherwise settle the interval through TrainingStationRules: measured
		   with os.clock() from this player's last tick, clamped to
		   MaxCreditSecondsPerTick, and credited to what is selected NOW --
		   CN (only while CN can still be earned today) or technique (always:
		   technique has no earning cap and runs across midnight).

	At the 4.00 EV cap a FREE player's CN training STOPS: no more CN, no
	technique, no change of mode or lift. The rack stays theirs and they are
	told "Daily CN Limit Reached -- Training Stopped". They may MANUALLY pick
	technique. Automatic switching to technique is a FUTURE Game Pass feature
	and is not implemented here.

	CN eligibility (the zero-second CN award, which refuses the 120+ class) is
	checked when CN is STARTED, not when the menu opens, so every lifter can
	use a rack for technique.

	The gateway never yields, so nothing interleaves: a tick, a switch and a
	Stop can never credit the same seconds twice.

	=========================================================================
	WHAT THE RACKS DELIBERATELY DO NOT DO
	=========================================================================

	- No technique cap, no technique allowance, no raw-rate slowdown.
	- No training buffs yet (TechniqueTraining.rawPointsFor is where an
	  approved one would go).
	- No Game Pass, no MarketplaceService, no automatic fallback.
	- No anti-idle measures. Roblox's idle kick disconnects the player, which
	  ends accrual like any other disconnect. No offline progression, ever.
	- The selection is remembered only while the player holds the rack.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local TrainingStationConfig = require(ConfigFolder:WaitForChild("TrainingStationConfig"))
local ProgressionConfig = require(ConfigFolder:WaitForChild("ProgressionConfig"))

local ProgressionFolder = Shared:WaitForChild("Progression")
local TrainingAllowance = require(ProgressionFolder:WaitForChild("TrainingAllowance"))
local TechniqueTraining = require(ProgressionFolder:WaitForChild("TechniqueTraining"))
local GearStats = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Economy"):WaitForChild("GearStats"))

local DifficultyFolder = Shared:WaitForChild("Difficulty")
local TechniqueCurve = require(DifficultyFolder:WaitForChild("TechniqueCurve"))

local TrainingFolder = Shared:WaitForChild("Training")
local TrainingStationRules = require(TrainingFolder:WaitForChild("TrainingStationRules"))
local TrainingRemotes = require(TrainingFolder:WaitForChild("TrainingRemotes"))

local PlayerDataService = require(script.Parent.Parent.PlayerData.PlayerDataService)
local StationVisuals = require(script.Parent.StationVisuals)
local StationPoses = require(script.Parent.StationPoses)
local GymPractice = require(script.Parent.GymPractice)

local TrainingStationService = {}

-- Prints a line per occupancy change, refusal and tick. Useful while testing in Studio.
local VERBOSE = true

type Station = {
	stationId: string,
	instance: Instance,
	prompt: ProximityPrompt,
}

--[[
	What the rack's prompt says. Racks have NO floating sign (removed
	2026-10-21, user decision: 30 signs cluttered the gym); the prompt only
	shows within PromptMaxDistanceStuds, so a rack's name and whether it is
	free appear only up close. The occupant's own status is in their menu.
]]
local PROMPT_FREE_TEXT = "Train / Practice"
local PROMPT_IN_USE_TEXT = "In use"

local stations: { [string]: Station } = {}
local registry = TrainingStationRules.newRegistry()
local limiter = TrainingStationRules.newRateLimiter()
local remotes: TrainingRemotes.RemoteSet? = nil

-- Death and respawn listeners for each occupant, disconnected when they leave the rack.
local occupantConnections: { [Player]: { RBXScriptConnection } } = {}

-- Whether we already logged that a player is being rate limited, so spam does not flood Output.
local rateLimitLogged: { [Player]: boolean } = {}

local started = false
local ticking = false

local function log(message: string, ...: any)
	if VERBOSE then
		print("[TrainingStationService] " .. string.format(message, ...))
	end
end

--------------------------------------------------------------------------------
-- READING THE PLAYER
--------------------------------------------------------------------------------

local function readCN(player: Player): TrainingStationRules.CNStatus
	local data = PlayerDataService.getData(player)
	if data == nil then
		return "Unavailable"
	end

	return TrainingStationRules.cnStatus(data.cnAllowance, os.time())
end

--[[
	The four gateway functions the rules need, bound to one player. These are
	the ONLY calls into the two award operations anywhere in the game.
]]
local function gatewayFor(player: Player): TrainingStationRules.Gateway
	return {
		readCN = function()
			return readCN(player)
		end,
		checkCN = function(lift: string)
			-- Zero seconds: earns nothing, writes at most a day rollover.
			return PlayerDataService.awardTrainingProgression(player, lift, 0)
		end,
		awardCN = function(lift: string, elapsedSeconds: number)
			return PlayerDataService.awardTrainingProgression(player, lift, elapsedSeconds)
		end,
		awardTechnique = function(lift: string, primary: string, elapsedSeconds: number)
			return PlayerDataService.awardTechniqueTraining(player, lift, primary, elapsedSeconds)
		end,
	}
end

local function aliveHumanoid(character: Model?): Humanoid?
	if character == nil then
		return nil
	end

	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid == nil or humanoid.Health <= 0 then
		return nil
	end

	return humanoid
end

--[[
	Where a player stands to use this rack: the top centre of a Part, or the
	pivot of a Model. Read live, so a moved rack is measured where it is now.
]]
local function standPosition(station: Station): Vector3?
	local instance = station.instance

	if instance:IsA("BasePart") then
		return instance.Position + Vector3.new(0, instance.Size.Y / 2, 0)
	end

	if instance:IsA("Model") then
		return instance:GetPivot().Position
	end

	return nil
end

--[[
	Gathers the facts about where the player really is, on the SERVER, and
	lets TrainingStationRules judge them. Nothing the client says is used.
]]
local function presenceFailure(player: Player, station: Station): TrainingStationRules.PresenceFailure?
	local character = player.Character
	local rootPart = if character then character:FindFirstChild("HumanoidRootPart") else nil
	local stand = standPosition(station)

	local distance: number? = nil
	if rootPart ~= nil and rootPart:IsA("BasePart") and stand ~= nil then
		distance = (rootPart.Position - stand).Magnitude
	end

	return TrainingStationRules.presenceFailure({
		inGame = player.Parent == Players,
		dataReady = PlayerDataService.isReady(player),
		hasCharacter = character ~= nil and rootPart ~= nil,
		alive = aliveHumanoid(character) ~= nil,
		distance = distance,
		radius = TrainingStationConfig.PresenceRadiusStuds,
	})
end

--------------------------------------------------------------------------------
-- DISPLAY
--------------------------------------------------------------------------------

local function stationTitle(station: Station): string
	return TrainingStationRules.rackTitle(station.stationId)
end

--[[
	Updates the rack's prompt text, its look (bench, J-cups, barbell) and its
	lifter's position to its current occupant and lift. Called on every
	occupancy or selection change. (The name is kept from when racks had a sign.)
]]
local function refreshSign(station: Station)
	local occupant = TrainingStationRules.occupantOf(registry, station.stationId)
	local session = if occupant ~= nil then TrainingStationRules.sessionOf(registry, occupant) else nil

	-- GymPractice has the rack and the lifter (a tick must not reset a lift), and no prompt is needed: LEAVE RACK ends it.
	local practising = session ~= nil and session.state == "Practising"
	station.prompt.Enabled = not practising
	if practising then
		return
	end

	local selection = if session ~= nil then session.selection else nil
	local lift = if selection ~= nil then selection.lift else nil
	-- (with the lifter: a muscle body's rack is set to its own height)
	StationVisuals.show(station.instance, lift, nil, if session ~= nil and occupant ~= nil then occupant.Character else nil)
	StationPoses.update(station.instance, if session ~= nil then occupant else nil, lift)
	-- Which thud their deadlift reps make (StationRepSounds). Sound only.
	local character = if session ~= nil and occupant ~= nil and lift ~= nil then occupant.Character else nil
	if character and lift then
		local barKg = PlayerDataService.getCompetitionNumber(occupant :: Player, lift)
		character:SetAttribute("StationBarKg", barKg)
		-- And the bar shows that weight.
		if typeof(barKg) == "number" then
			StationVisuals.loadBar(station.instance, barKg)
		end
	end

	station.prompt.ObjectText = stationTitle(station)
	station.prompt.ActionText = if occupant == nil or session == nil then PROMPT_FREE_TEXT else PROMPT_IN_USE_TEXT
	-- (whose rack it is: that player's own screen says "Stop or change" there, UI/PromptController)
	station.prompt:SetAttribute("OccupantUserId", if occupant ~= nil and session ~= nil then occupant.UserId else nil)
end

--[[
	Tells one player's client what to show. `notice` is a one-off message.
]]
-- `burntOut`: they just hit the day's limit for the first time ever, and the coach is to explain it (tellIfBurntOut).
local function sendState(player: Player, notice: string?, burntOut: boolean?)
	local set = remotes
	if set == nil or player.Parent ~= Players then
		return
	end

	local session = TrainingStationRules.sessionOf(registry, player)
	local selection = if session then session.selection else nil
	local data = PlayerDataService.getData(player)
	local now = os.time()

	local evToday: number? = nil
	local liftHours: { [string]: number }? = nil

	if data ~= nil then
		local evRead, spent = pcall(TrainingAllowance.spentToday, data.cnAllowance, now)
		evToday = if evRead then spent else nil

		local hours: { [string]: number } = {}
		for _, lift in ipairs(ProgressionConfig.Lifts) do
			local hoursRead, value = pcall(TrainingAllowance.hoursOnLift, data.trainingTimeToday, lift, now)
			if hoursRead then
				hours[lift] = value
			end
		end
		liftHours = hours
	end

	--[[
		Every trainable stat, raw and effective. Effective is computed HERE, on
		read, through the one curve -- the award never touches it. A stat that
		is not a usable number is simply left out of the display.
	]]
	local techniqueStats: { [string]: TrainingRemotes.TechniqueStatView } = {}
	local technique = if data ~= nil then (data :: any).technique else nil

	if typeof(technique) == "table" then
		for _, lift in ipairs(ProgressionConfig.Lifts) do
			for _, stat in ipairs(TechniqueTraining.statsFor(lift) or {}) do
				local raw = technique[stat]
				if typeof(raw) == "number" and raw == raw and raw >= 0 and raw < math.huge then
					local curveRead, effective = pcall(TechniqueCurve.toEffective, raw)
					techniqueStats[stat] = {
						raw = raw,
						effective = if curveRead then effective else nil,
					}
				end
			end
		end
	end

	local bodyweight = if data ~= nil then (data :: any).bodyweight else nil

	local state: TrainingRemotes.MenuState = {
		open = session ~= nil and session.menuOpen,
		occupying = session ~= nil,
		stationId = if session then session.stationId else nil,
		sessionState = if session then session.state else nil,
		mode = if selection then selection.mode else nil,
		lift = if selection then selection.lift else nil,
		primary = if selection then selection.primary else nil,
		statusLine = TrainingStationRules.statusLine(session),
		notice = notice,
		burntOut = burntOut,
		cnAvailable = readCN(player) == "Available",
		evToday = evToday,
		evCap = ProgressionConfig.DailyTraining.DailyCapEV,
		liftHoursToday = liftHours,
		-- With the gear they wear for this lift (§35.12).
		techniqueRawPerHour = TechniqueTraining.baseRawPerHour() * (1 + (if selection and selection.lift and data
			then GearStats.trainingSpeed(GearStats.wornRarities((data :: any).inventory), selection.lift,
				GearStats.wornLooks((data :: any).inventory)) else 0)),
		techniquePrimaryShare = ProgressionConfig.DailyTraining.TechniquePrimaryShare,
		techniqueStats = techniqueStats,
		bodyweightKg = if typeof(bodyweight) == "table" then bodyweight.currentKg else nil,
		bodyweightGoalKg = if typeof(bodyweight) == "table" then bodyweight.targetKg else nil,
		sessionGains = if session then table.clone(session.techniqueGains) else {},
	}

	set.menuState:FireClient(player, state)
end

local CAP_NOTICE = TrainingStationRules.CAP_REACHED_MESSAGE .. "\n" .. TrainingStationRules.CAP_REACHED_HINT

--[[
	THE DAY'S LIMIT (user 2026-12-27: "once a lifter first time hits the CN limit, lets have coach explain to the user that
	they are burnt out for the day"). The first time ever, the rack's panel opens by itself, so he can point at the technique
	training in it (TutorialConfig.Lessons.BurntOut, played by client Training/TrainingMenuController); after that only the
	short notice shows.
]]
local function sendBurntOut(player: Player)
	local first = PlayerDataService.tellBurntOut(player)
	local session = TrainingStationRules.sessionOf(registry, player)
	if first and session and not session.menuOpen then
		TrainingStationRules.openMenu(registry, player, session.stationId, nil, os.clock())
	end
	sendState(player, CAP_NOTICE, first)
end

local MENU_REFUSAL_TEXT: { [string]: string } = {
	InvalidStation = "That is not a training rack.",
	UnknownStation = "That is not a training rack.",
	AtAnotherStation = "You are already using another rack. Stop training there first.",
	StationOccupied = "Someone is already using this rack.",
	NotPresent = "Stand at the rack to use it.",
}

--------------------------------------------------------------------------------
-- OCCUPANCY
--------------------------------------------------------------------------------

local function disconnectOccupant(player: Player)
	local connections = occupantConnections[player]
	if connections then
		for _, connection in ipairs(connections) do
			connection:Disconnect()
		end
		occupantConnections[player] = nil
	end
end

local function afterRelease(player: Player, stationId: string?, reason: string, notice: string?)
	disconnectOccupant(player)
	-- However the rack was lost, a practice on it ends too.
	GymPractice.stop(player)

	if stationId == nil then
		return
	end

	local station = stations[stationId]
	if station then
		refreshSign(station)
	end

	sendState(player, notice)
	log("%s left %s (%s)", player.Name, stationId, reason)
end

--[[
	Takes the player off their rack WITHOUT crediting the unfinished interval.
	Safe to call when they hold no rack.
]]
local function endTraining(player: Player, reason: string, notice: string?)
	afterRelease(player, TrainingStationRules.release(registry, player), reason, notice)
end

--[[
	Ends the occupancy the moment the character dies or is removed (respawn,
	reset, leaving). The next tick would catch it too; this is just faster.
]]
local function watchCharacter(player: Player)
	disconnectOccupant(player)

	local connections: { RBXScriptConnection } = {}

	local character = player.Character
	local humanoid = if character then character:FindFirstChildOfClass("Humanoid") else nil

	if humanoid then
		table.insert(connections, humanoid.Died:Connect(function()
			endTraining(player, "died")
		end))
	end

	table.insert(connections, player.CharacterRemoving:Connect(function()
		endTraining(player, "character removed")
	end))

	occupantConnections[player] = connections
end

local function logCredit(player: Player, report: TrainingStationRules.CreditReport)
	local result = report.result
	if typeof(result) ~= "table" then
		log("%s tick: %.1f s measured, %s %s, %s, nothing credited",
			player.Name, report.measuredSeconds, tostring(report.mode), tostring(report.lift), report.status)
		return
	end

	if report.mode == "Technique" then
		local parts: { string } = {}
		local gains: { any } = result.gains or {}
		local after: { [string]: number } = result.after or {}
		for _, gain in ipairs(gains) do
			table.insert(parts, string.format("+%.5f %s -> %.4f", gain.raw, gain.stat, after[gain.stat] or 0))
		end
		log("%s %s technique tick: %.1f s credited, %s, %s", player.Name, tostring(report.lift),
			report.creditedSeconds, tostring(result.outcome), table.concat(parts, ", "))
		return
	end

	log(
		"%s %s tick: %.1f s credited, %s, +%.5f EV, CN %.3f -> %.3f%s",
		player.Name,
		tostring(report.lift),
		report.creditedSeconds,
		tostring(result.outcome),
		result.earnedEV or 0,
		result.competitionNumberBefore or 0,
		result.competitionNumberAfter or 0,
		if report.stoppedAtCap then " (DAILY CN CAP REACHED -- TRAINING STOPPED)" else ""
	)
end

-- STOP: what they trained so far counts, and the rack is free (they are known to be at it).
local function stopTraining(player: Player, reason: string)
	local stationId, credit = TrainingStationRules.stopTraining(registry, player, os.clock(), true,
		TrainingStationConfig.MaxCreditSecondsPerTick, gatewayFor(player))
	if credit then
		logCredit(player, credit)
	end
	afterRelease(player, stationId, reason)
end

--[[
	Handles a settlement: ends the occupancy on a fatal gateway result.
	Returns false if the player no longer holds a rack.
]]
local function handleCredit(player: Player, report: TrainingStationRules.CreditReport): boolean
	if report.status == "Credited" and TrainingStationRules.isFatalResult(report.result) then
		local reason = if typeof(report.result) == "table"
			then tostring(report.result.rejectionReason)
			else "no active data session"
		--[[
			A corrupt technique stat is REFUSED, never repaired: the award wrote
			nothing, and the session ends so it does not retry every tick.
		]]
		local notice = if report.mode == "Technique" and reason == "InvalidTechnique"
			then "Technique training stopped: your saved technique stats could not be read. Nothing was changed."
			else "Training is unavailable right now."
		endTraining(player, "training rejected: " .. reason, notice)
		return false
	end

	return true
end

--[[
	Rate limit shared by the prompt and the remote. Returns false to ignore.
]]
local function allowRequest(player: Player): boolean
	local allowed = TrainingStationRules.allowRequest(
		limiter,
		player,
		os.clock(),
		TrainingStationConfig.RequestLimit,
		TrainingStationConfig.RequestWindowSeconds
	)

	if allowed then
		rateLimitLogged[player] = nil
	elseif not rateLimitLogged[player] then
		rateLimitLogged[player] = true
		log("%s is sending too many training requests; ignoring them for a moment", player.Name)
	end

	return allowed
end

--------------------------------------------------------------------------------
-- THE PROMPT: AUTHORIZING THE MENU
--------------------------------------------------------------------------------

-- THE FIRST DAY (World/TutorialService) and the funnels (World/GameFunnels) hear of a training tick that paid.
local onGain: { (player: Player) -> () } = {}

local function onPromptTriggered(player: Player, station: Station)
	if not allowRequest(player) then
		return
	end

	-- The rack may have been unregistered while the prompt still existed.
	if stations[station.stationId] ~= station then
		return
	end

	local presence: TrainingStationRules.PresenceFailure? = presenceFailure(player, station)
	local refusal = TrainingStationRules.menuRefusal(registry, player, station.stationId, presence)
	if refusal ~= nil then
		log("%s refused at %s: %s%s", player.Name, station.stationId, refusal,
			if presence then " (" .. presence .. ")" else "")
		sendState(player, MENU_REFUSAL_TEXT[refusal] or "You cannot use this rack right now.")
		return
	end

	--[[
		No CN check here (moved in 5B.7): CN eligibility is checked when CN is
		STARTED, so a lifter the CN award refuses -- the 120+ class -- can still
		open the menu and train technique.
	]]
	local openRefusal, outcome = TrainingStationRules.openMenu(registry, player, station.stationId, presence, os.clock())
	if openRefusal ~= nil then
		sendState(player, MENU_REFUSAL_TEXT[openRefusal])
		return
	end

	if outcome == "Reserved" then
		watchCharacter(player)
		log("%s reserved %s", player.Name, station.stationId)
	end

	refreshSign(station)

	local session = TrainingStationRules.sessionOf(registry, player)
	if session and session.state == "StoppedAtCNCap" then
		sendBurntOut(player)
	else
		sendState(player)
	end
end

--------------------------------------------------------------------------------
-- THE REMOTE: MENU REQUESTS
--------------------------------------------------------------------------------

local SELECT_NOTICE: { [string]: string } = {
	Cooldown = "Please wait a moment before changing again.",
	CNCapReached = CAP_NOTICE,
	CNUnavailable = "Competition Number training is unavailable right now.",
	CNIneligible = TrainingStationRules.CN_INELIGIBLE_MESSAGE,
	Invalid = "That training choice is not valid.",
	NotAuthorized = "Hold E at a rack to open the menu.",
}

local function onStart(player: Player, session: TrainingStationRules.Session, selection: TrainingStationRules.Selection)
	local station = stations[session.stationId]

	local report = TrainingStationRules.selectTraining(
		registry,
		player,
		selection,
		os.clock(),
		TrainingStationConfig.SelectionCooldownSeconds,
		TrainingStationConfig.MaxCreditSecondsPerTick,
		gatewayFor(player)
	)

	local credit = report.credit
	if credit then
		logCredit(player, credit)
		if not handleCredit(player, credit) then
			return
		end
	end

	local notice: string? = SELECT_NOTICE[report.decision]

	if report.decision == "Started" then
		log("%s started %s %s%s on %s", player.Name, selection.mode, selection.lift,
			if selection.primary then " (" .. selection.primary .. ")" else "", session.stationId)
	elseif report.decision ~= "Unchanged" then
		log("%s selection refused: %s", player.Name, report.decision)
	end

	if station then
		refreshSign(station)
	end

	if report.decision == "CNCapReached" then
		sendBurntOut(player)
	else
		sendState(player, notice)
	end
end

--[[
	Practice Lifts: whatever was training is settled and stops, the lifter comes out
	of their training pose, and GymPractice takes over. Refused with nothing changed
	if they can't practice right now.
]]
local function onPractice(player: Player, station: Station)
	local refusal = GymPractice.refusal(player, station.instance)
	if refusal then
		sendState(player, refusal)
		return
	end

	local started, credit = TrainingStationRules.startPractice(
		registry,
		player,
		os.clock(),
		TrainingStationConfig.MaxCreditSecondsPerTick,
		gatewayFor(player)
	)
	if not started then
		sendState(player, SELECT_NOTICE.NotAuthorized)
		return
	end
	if credit then
		logCredit(player, credit)
		if not handleCredit(player, credit) then
			return
		end
	end

	StationPoses.update(station.instance, nil, nil)
	StationVisuals.show(station.instance, nil)
	if not GymPractice.enter(player, station.instance :: Model) then
		endTraining(player, "practice could not start", "You can't practice right now.")
		return
	end

	log("%s started practice on %s", player.Name, station.stationId)
	refreshSign(station)
	sendState(player)
end

local function onMenuRequest(player: Player, ...: any)
	if not allowRequest(player) then
		return
	end

	local argumentCount = select("#", ...)
	local action, payload = ...

	local request, refusal = TrainingStationRules.parseRequest(action, payload, argumentCount)
	if request == nil then
		log("%s sent an invalid training request: %s", player.Name, tostring(refusal))
		sendState(player, SELECT_NOTICE.Invalid)
		return
	end

	local session = TrainingStationRules.sessionOf(registry, player)

	if request.action == "Close" then
		local closed = TrainingStationRules.closeMenu(registry, player)
		if closed == "Released" then
			afterRelease(player, session and session.stationId, "closed the menu without training")
		else
			sendState(player)
		end
		return
	end

	if session == nil then
		log("%s sent %s without holding a rack", player.Name, request.action)
		sendState(player, SELECT_NOTICE.NotAuthorized)
		return
	end

	local station = stations[session.stationId]
	if station == nil then
		endTraining(player, "station missing")
		return
	end

	-- Every request re-checks presence on the server. Absent: leave, no credit.
	local presence: TrainingStationRules.PresenceFailure? = presenceFailure(player, station)
	if presence ~= nil then
		endTraining(player, presence, MENU_REFUSAL_TEXT.NotPresent)
		return
	end

	if request.action == "Stop" then
		stopTraining(player, "stopped")
		return
	end

	if request.action == "Practice" then
		onPractice(player, station)
		return
	end

	local selection = request.selection
	if selection then
		onStart(player, session, selection)
	end
end

--------------------------------------------------------------------------------
-- THE TICK
--------------------------------------------------------------------------------

local function tickOccupants()
	local now = os.clock()

	-- Snapshot first: endTraining removes entries while we go.
	local occupants: { Player } = {}
	for playerKey in pairs(registry.sessionByPlayer) do
		table.insert(occupants, playerKey :: Player)
	end

	for _, player in ipairs(occupants) do
		local session = TrainingStationRules.sessionOf(registry, player)
		local station = if session then stations[session.stationId] else nil

		if session == nil or station == nil then
			endTraining(player, "station missing")
			continue
		end

		local failure = presenceFailure(player, station)
		if failure ~= nil then
			endTraining(player, failure)
			continue
		end

		local report = TrainingStationRules.creditSession(
			registry,
			player,
			now,
			TrainingStationConfig.MaxCreditSecondsPerTick,
			gatewayFor(player)
		)

		if report.status == "Credited" or report.status == "CNCapReached" or report.status == "CNUnavailable" then
			logCredit(player, report)
		end

		if handleCredit(player, report) then
			refreshSign(station)
			if report.stoppedAtCap then
				sendBurntOut(player)
			else
				sendState(player)
			end
			if report.status == "Credited" then
				for _, heard in ipairs(onGain) do
					heard(player)
				end
			end
		end
	end
end

local function runTick()
	-- One loop and no yields inside, so this guard should never trip. It stays
	-- so a future yield cannot quietly create overlapping ticks.
	if ticking then
		warn("[TrainingStationService] tick skipped: the previous tick is still running")
		return
	end

	ticking = true
	local ok, err = pcall(function()
		tickOccupants()
	end)
	ticking = false

	if not ok then
		warn("[TrainingStationService] tick errored: " .. tostring(err))
	end
end

--------------------------------------------------------------------------------
-- RACK REGISTRATION
--------------------------------------------------------------------------------

--[[
	Makes a tagged Part or Model a rack. Every rack gets the same single prompt
	and the same rules; nothing here is specific to one rack.
]]
local function registerStation(instance: Instance)
	if not (instance:IsA("BasePart") or instance:IsA("Model")) then
		warn("[TrainingStationService] ignoring tagged " .. instance.ClassName .. " " .. instance:GetFullName()
			.. ": a rack must be a Part or a Model")
		return
	end

	local stationId = instance:GetAttribute("StationId")
	if typeof(stationId) ~= "string" or stationId == "" then
		warn("[TrainingStationService] ignoring " .. instance:GetFullName() .. ": it has no StationId attribute")
		return
	end

	if not TrainingStationRules.registerStation(registry, stationId) then
		warn("[TrainingStationService] ignoring " .. instance:GetFullName() .. ": duplicate StationId " .. stationId)
		return
	end

	local promptParent: Instance = instance
	if instance:IsA("Model") then
		promptParent = instance.PrimaryPart or instance:FindFirstChildWhichIsA("BasePart", true) or instance
	end

	local promptAnchor = Instance.new("Attachment")
	promptAnchor.Name = "TrainingPromptAnchor"
	promptAnchor.Position = Vector3.new(0, 3, 0)
	promptAnchor.Parent = promptParent

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "TrainingPrompt"
	prompt.ActionText = PROMPT_FREE_TEXT
	prompt.ObjectText = TrainingStationRules.rackTitle(stationId)
	prompt.KeyboardKeyCode = TrainingStationConfig.PromptKeyboardKey
	prompt.GamepadKeyCode = TrainingStationConfig.PromptGamepadKey
	prompt.HoldDuration = TrainingStationConfig.PromptHoldSeconds
	prompt.MaxActivationDistance = TrainingStationConfig.PromptMaxDistanceStuds
	prompt.RequiresLineOfSight = false
	prompt.Parent = promptAnchor

	local station: Station = {
		stationId = stationId,
		instance = instance,
		prompt = prompt,
	}
	stations[stationId] = station

	prompt.Triggered:Connect(function(player: Player)
		onPromptTriggered(player, station)
	end)

	refreshSign(station)
	log("registered rack %s", stationId)
end

--[[
	The tag was removed or the rack destroyed. Its occupant is released on the
	next tick ("station missing"), without credit.
]]
local function unregisterStation(instance: Instance)
	for stationId, station in pairs(stations) do
		if station.instance == instance then
			stations[stationId] = nil
			TrainingStationRules.unregisterStation(registry, stationId)
			local anchor = station.prompt.Parent
			if anchor then
				anchor:Destroy()
			end
			log("unregistered rack %s", stationId)
		end
	end
end

--------------------------------------------------------------------------------
-- START
--------------------------------------------------------------------------------

--[[
	Creates the remotes, registers every tagged rack (spawned earlier by
	RackSpawner) and starts the tick loop. Call once, from the server entry
	point, AFTER PlayerDataService.start().
]]
-- They pressed MEETS or TELEPORT while at a rack (TeleportService, user 2026-12-27: "people get confused when they are told to
-- start a meet, but they have to click stop training at the rack"): the same as STOP first, so what they trained counts.
function TrainingStationService.stepAway(player: Player)
	local session = TrainingStationRules.sessionOf(registry, player)
	local station = if session then stations[session.stationId] else nil
	if station == nil then
		return
	end
	if presenceFailure(player, station) == nil then
		stopTraining(player, "going somewhere else")
	else
		endTraining(player, "going somewhere else")
	end
end

-- Takes the player off any rack, training or practising: their meet is starting (LocalMeetService). Safe if they aren't on one.
function TrainingStationService.letGo(player: Player, notice: string?)
	GymPractice.stop(player)
	endTraining(player, "their meet is starting", notice)
end

-- The lift `player` is training right now (their session's own choice), or nil: standing at a rack without training, or
-- practising, is not training. For the gym people's jobs (GymQuestService).
function TrainingStationService.trainingLift(player: Player): string?
	local session = TrainingStationRules.sessionOf(registry, player)
	if session == nil or session.selection == nil or (session.state ~= "Training" and session.state ~= "StoppedAtCNCap") then
		return nil
	end
	return session.selection.lift
end

function TrainingStationService.setOnGain(heard: (player: Player) -> ())
	table.insert(onGain, heard)
end

-- The rack this player holds, or nil.
function TrainingStationService.rackOf(player: Player): PVInstance?
	local session = TrainingStationRules.sessionOf(registry, player)
	local station = if session then stations[session.stationId] else nil
	return if station then station.instance :: any else nil
end

-- The nearest rack to `position` nobody is on, or nil.
function TrainingStationService.freeRackNear(position: Vector3): PVInstance?
	local best: PVInstance?, bestAway = nil, math.huge
	for stationId, station in pairs(stations) do
		local rack = station.instance :: any
		local away = (rack:GetPivot().Position - position).Magnitude
		if registry.occupantByStation[stationId] == nil and away < bestAway then
			best, bestAway = rack, away
		end
	end
	return best
end

function TrainingStationService.start()
	assert(not started, "[TrainingStationService] start() must only be called once")
	started = true

	local set = TrainingRemotes.createOnServer(ReplicatedStorage)
	remotes = set
	set.menuRequest.OnServerEvent:Connect(onMenuRequest)

	GymPractice.start({
		notify = function(player: Player, message: string)
			sendState(player, message)
		end,
		onLeft = function(player: Player)
			endTraining(player, "left practice")
		end,
	})

	local tag = TrainingStationConfig.StationTag
	CollectionService:GetInstanceAddedSignal(tag):Connect(registerStation)
	CollectionService:GetInstanceRemovedSignal(tag):Connect(unregisterStation)
	for _, instance in ipairs(CollectionService:GetTagged(tag)) do
		registerStation(instance)
	end

	Players.PlayerRemoving:Connect(function(player: Player)
		endTraining(player, "left the game")
		TrainingStationRules.forgetRequester(limiter, player)
		GymPractice.forget(player)
		rateLimitLogged[player] = nil
	end)

	task.spawn(function()
		while true do
			task.wait(TrainingStationConfig.TickSeconds)
			runTick()
		end
	end)

	log("started, ticking every %d s", TrainingStationConfig.TickSeconds)
end

return TrainingStationService
