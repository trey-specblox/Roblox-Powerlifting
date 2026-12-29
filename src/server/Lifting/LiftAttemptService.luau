--!strict
--[[
	LiftAttemptService
	Server / Lifting

	Owns a complete lift attempt: its identity, its locked numbers, the order its
	phases run in, and the final verdict.

	The phase services below it each run one phase and report back. Neither knows
	about the other, and neither knows an attempt exists. This file is the only
	place that decides what happens next.

		RequestLiftAttempt
			-> validate, derive weight, LOCK everything
			-> phase 1  ... FAIL -> NO LIFT
			           ... PASS -> transition -> phase 2 ... FAIL -> NO LIFT
			                                              ... PASS -> GOOD LIFT

	WHAT MAKES A GOOD LIFT HARD TO FORGE

	A good lift is awarded in exactly one place, and only after the loop has walked
	past the end of the phase list with every phase recorded as passed. It asserts
	that before announcing, so a missing phase result cannot produce one.

	The client cannot name a phase, because no message accepts a phase name. It
	cannot skip one, because the sequence is read from config here. It cannot replay
	one, because each phase reports once and every inbound message carries an
	attemptId that must match the live attempt.

	WHAT IS LOCKED, AND WHY

	Forecasted max, percentage, weight, the technique snapshot and the modifier
	snapshot are all captured once, at creation, and never re-read. Today nothing
	can change mid-attempt. Once training, equipment and coaches exist, re-reading
	between phases would let a player improve their stats or swap gear halfway
	through a lift. Locking now means that class of exploit never opens.

	NOTHING IS PERSISTED

	A verdict is announced and logged. No PR, no progression, no technique gain, no
	currency, no record. That is deliberate for this development slice, and it is
	why several known validation gaps are safe to defer.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local LiftingFolder = Shared:WaitForChild("Lifting")
local DifficultyFolder = Shared:WaitForChild("Difficulty")
local ModifiersFolder = Shared:WaitForChild("Modifiers")

local LiftAttemptConfig = require(ConfigFolder:WaitForChild("LiftAttemptConfig"))
local CoachingConfig = require(ConfigFolder:WaitForChild("CoachingConfig"))
local LiftAttempt = require(LiftingFolder:WaitForChild("LiftAttempt"))
local LiftingRemotes = require(LiftingFolder:WaitForChild("LiftingRemotes"))
local ControlChallenge = require(LiftingFolder:WaitForChild("ControlChallenge"))
local PowerChallenge = require(LiftingFolder:WaitForChild("PowerChallenge"))
local TypingChallenge = require(LiftingFolder:WaitForChild("TypingChallenge"))
local SkillCheckChallenge = require(LiftingFolder:WaitForChild("SkillCheckChallenge"))
local DifficultyResolver = require(DifficultyFolder:WaitForChild("DifficultyResolver"))
local ModifierRegistry = require(ModifiersFolder:WaitForChild("ModifierRegistry"))
local ModifierSet = require(ModifiersFolder:WaitForChild("ModifierSet"))
local ModifierChannel = require(ModifiersFolder:WaitForChild("ModifierChannel"))
local WeightClass = require(Shared:WaitForChild("Progression"):WaitForChild("WeightClass"))
local HeavyBar = require(Shared:WaitForChild("Progression"):WaitForChild("HeavyBar"))
local NewLifterHelp = require(Shared:WaitForChild("Progression"):WaitForChild("NewLifterHelp"))
local ScaleChallenge = require(Shared:WaitForChild("Progression"):WaitForChild("ScaleChallenge"))
local GearStats = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Economy"):WaitForChild("GearStats"))

local PlayerDataService = require(script.Parent.Parent.PlayerData.PlayerDataService)
local ControlPhaseService = require(script.Parent.ControlPhaseService)
local PowerPhaseService = require(script.Parent.PowerPhaseService)
local TypingPhaseService = require(script.Parent.TypingPhaseService)
local SkillCheckPhaseService = require(script.Parent.SkillCheckPhaseService)

local LiftAttemptService = {}

--[[
	Which lifts this build will start. The sequence itself lives in config; this is
	the switch for what is actually playable.
]]
local ENABLED_LIFTS: { [string]: boolean } = {
	Squat = true,
	Bench = true,
	Deadlift = true,
}

type PhaseSpec = {
	kind: string,
	phaseName: string,
	--[[
		Optional override for the pause AFTER this phase passes. Absent means the
		shared LiftAttemptConfig.InterPhaseTransitionSeconds applies, which is what
		every squat phase uses.
	]]
	transitionSeconds: number?,
}

type Attempt = {
	attemptId: number,
	player: Player,
	liftName: string,
	lift: string,
	displayName: string,

	-- LOCKED at creation. Never re-read from the profile.
	forecastedMaxKg: number,
	attemptPercent: number,
	attemptWeightKg: number,
	techniqueSnapshot: { [string]: number },
	modifierSnapshot: any,
	-- The Competition Scale challenge's extra difficulty points (meet attempts only; 0 otherwise), for the HUD.
	scaleChallengeBonus: number,
	-- LOCKED at creation (COACH BONDS, GAME_DESIGN §40.5, 2026-11-28): the active coach's technique boost on this lift
	-- (meet attempts only: every phase's difficulty x (1 - it)), and whether it is a SUMO deadlift (the typing pull
	-- easier, the lockout harder: CoachingConfig.Sumo).
	coachTechnique: number,
	sumo: boolean,

	phases: { PhaseSpec },
	phaseIndex: number,
	phaseResults: { [string]: LiftAttempt.PhaseResult },
	passedCount: number,

	finalVerdict: LiftAttempt.AttemptVerdict?,
	failedPhase: string?,

	startedAtClock: number,
	-- Set while a result is being held on screen, so input is ignored.
	finished: boolean,
	-- Told the verdict when the attempt ends, for an attempt another server system started (the Mock Meet).
	onFinished: ((LiftAttempt.AttemptVerdict) -> ())?,
	-- Told when each phase starts (its index and how long it can run) and ends (passed or not), for the meet's lift
	-- animation (startServerAttempt's onPhase). Look only: it never changes the attempt.
	onPhase: PhaseObserver?,
}

-- `event` is "start" (with `seconds`, the phase's kind and its challenge) or "end" (with `passed`).
export type PhaseObserver = (event: string, phaseIndex: number, phaseCount: number, seconds: number?,
	passed: boolean?, kind: string?, challenge: any) -> ()

-- How long a phase can run, from its challenge (each phase kind names its own field).
local function phaseSeconds(challenge: any): number?
	if typeof(challenge) ~= "table" then
		return nil
	end
	local seconds = challenge.holdDurationSeconds or challenge.durationSeconds or challenge.timeoutSeconds
	return if typeof(seconds) == "number" and seconds > 0 then seconds else nil
end

local attempts: { [Player]: Attempt } = {}
-- Players whose own attempt requests are ignored (a Mock Meet starts their lifts instead).
local freeAttemptsBlocked: { [Player]: boolean? } = {}
local nextAttemptId = 0
local remotes: LiftingRemotes.RemoteSet? = nil
local started = false
--[[
	A boost that can change DURING a lift (the crowd's cheering, MeetCheering): asked as each
	phase starts, with the player, their gear's technique on the lift and which phase it is
	(1 = the first), it returns extra effective technique (0 for none). Everything else about
	a lift stays locked at its start.
]]
local phaseBoost: ((player: Player, gearTechnique: number, phaseIndex: number) -> number)? = nil
local phaseBoostSource = ""

local function log(message: string, ...: any)
	print("[LiftAttemptService] " .. string.format(message, ...))
end

--[[
	Tears down whatever the player had running, without announcing anything.
]]
local function clearAttempt(player: Player)
	ControlPhaseService.abandon(player)
	PowerPhaseService.abandon(player)
	TypingPhaseService.abandon(player)
	SkillCheckPhaseService.abandon(player)
	attempts[player] = nil
end

--[[
	Resolves the difficulty for one phase from the attempt's LOCKED values.

	Base difficulty is identical across every phase of an attempt, because it comes
	from the weight on the bar. Only the effective technique differs, because each
	phase reads a different technique stat.
]]
--[[
	The on-screen label for a phase, from that phase system's own config.
]]
local function phaseDisplayName(spec: PhaseSpec): string
	if spec.kind == LiftAttempt.PhaseKind.Control then
		return ControlChallenge.displayNameFor(spec.phaseName)
	elseif spec.kind == LiftAttempt.PhaseKind.Power then
		return PowerChallenge.displayNameFor(spec.phaseName)
	elseif spec.kind == LiftAttempt.PhaseKind.Typing then
		return TypingChallenge.displayNameFor(spec.phaseName)
	end
	return SkillCheckChallenge.displayNameFor(spec.phaseName)
end

local function resolvePhaseDifficulty(attempt: Attempt, spec: PhaseSpec): any
	-- nil for a phase that reads no stat (the deadlift's typing pull, GAME_DESIGN 34.9).
	local techniqueStatName: string?
	if spec.kind == LiftAttempt.PhaseKind.Control then
		techniqueStatName = ControlChallenge.techniqueStatFor(spec.phaseName)
	elseif spec.kind == LiftAttempt.PhaseKind.Power then
		techniqueStatName = PowerChallenge.techniqueStatFor(spec.phaseName)
	elseif spec.kind == LiftAttempt.PhaseKind.Typing then
		techniqueStatName = TypingChallenge.techniqueStatFor(spec.phaseName)
	else
		techniqueStatName = SkillCheckChallenge.techniqueStatFor(spec.phaseName)
	end

	local techniqueStat = if techniqueStatName then attempt.techniqueSnapshot[techniqueStatName] or 0 else 0

	-- A live boost on top of the locked modifiers, for this phase only (the snapshot itself never changes).
	local modifiers = attempt.modifierSnapshot
	local boost = phaseBoost
	if boost and modifiers then
		local gear = 0
		for _, modifier in ipairs(ModifierSet.relevantTo(modifiers, ModifierChannel.EffectiveTechnique)) do
			if modifier.source == GearStats.SourceName and modifier.operation == "Add" then
				gear += modifier.value
			end
		end
		local ok, extra = pcall(boost, attempt.player, gear, attempt.phaseIndex)
		if ok and typeof(extra) == "number" and extra > 0 and extra == extra then
			local boosted = ModifierSet.create()
			ModifierSet.merge(boosted, modifiers)
			ModifierSet.add(boosted, { channel = ModifierChannel.EffectiveTechnique, operation = "Add", value = extra,
				source = phaseBoostSource })
			modifiers = boosted
			log("%s's %s gets +%.2f technique (%s)", attempt.player.Name, spec.phaseName, extra, phaseBoostSource)
		end
	end

	-- COACH BONDS (GAME_DESIGN §40.5, 2026-11-28): the active coach's technique boost makes each phase of their lift
	-- easier at meets, and the sumo deadlift trades an easier typing pull for a harder lockout (CoachingConfig.Sumo).
	local scale = 1 - (attempt.coachTechnique or 0)
	if attempt.sumo then
		if spec.kind == LiftAttempt.PhaseKind.Typing then
			scale *= 1 - CoachingConfig.Sumo.TypingEasier
		elseif spec.kind == LiftAttempt.PhaseKind.SkillCheck then
			scale *= 1 + CoachingConfig.Sumo.LockoutHarder
		end
	end
	if math.abs(scale - 1) > 1e-6 and scale > 0 then
		local scaled = ModifierSet.create()
		if modifiers then
			ModifierSet.merge(scaled, modifiers)
		end
		ModifierSet.add(scaled, { channel = ModifierChannel.BaseDifficulty, operation = "Multiply", value = scale,
			source = "CoachBond" })
		modifiers = scaled
		log("%s's %s difficulty x%.2f (coach %.3f, sumo %s)", attempt.player.Name, spec.phaseName, scale,
			attempt.coachTechnique or 0, tostring(attempt.sumo))
	end

	return DifficultyResolver.resolve({
		attemptWeight = attempt.attemptWeightKg,
		forecastedMax = attempt.forecastedMaxKg,
		techniqueStat = techniqueStat,
		modifiers = modifiers,
	})
end

--[[
	Ends the attempt, announces the verdict, and holds it briefly before the player
	may start another.
]]
local function finishAttempt(attempt: Attempt, verdict: LiftAttempt.AttemptVerdict)
	local set = remotes
	if set == nil then
		return
	end

	local player = attempt.player
	attempt.finalVerdict = verdict
	attempt.finished = true

	local verdictText = if verdict == LiftAttempt.Verdict.GoodLift
		then LiftAttemptConfig.Verdicts.goodLift
		else LiftAttemptConfig.Verdicts.noLift

	log(
		"%s %s %.1f kg (%.1f%%) -> %s%s",
		player.Name,
		attempt.displayName,
		attempt.attemptWeightKg,
		attempt.attemptPercent * 100,
		verdictText,
		if attempt.failedPhase then " (failed " .. attempt.failedPhase .. ")" else ""
	)

	local payload: LiftAttempt.AttemptResultPayload = {
		attemptId = attempt.attemptId,
		liftName = attempt.liftName,
		verdict = verdict,
		verdictText = verdictText,
		attemptWeightKg = attempt.attemptWeightKg,
		forecastedMaxKg = attempt.forecastedMaxKg,
		attemptPercent = attempt.attemptPercent,
		failedPhase = attempt.failedPhase,
		resultHoldSeconds = LiftAttemptConfig.ResultHoldSeconds,
	}

	set.announceAttemptResult:FireClient(player, payload)
	if attempt.onFinished then
		task.spawn(attempt.onFinished, verdict)
	end

	--[[
		NOTHING IS WRITTEN HERE ON PURPOSE. When a good lift eventually sets a PR or
		grants progression, this is the single place it happens, and the deferred
		validation work in the phase services has to be done first.
	]]

	local attemptId = attempt.attemptId
	task.delay(LiftAttemptConfig.ResultHoldSeconds, function()
		local current = attempts[player]
		if current ~= nil and current.attemptId == attemptId then
			attempts[player] = nil
		end
	end)
end

local beginPhaseAtIndex: (attempt: Attempt) -> ()

--[[
	Records a phase's result and decides what happens next.

	Every guard here exists for a reason: a stale attempt must not advance a newer
	one, a finished attempt must not accept more results, and a phase must not be
	recorded twice.
]]
local function onPhaseComplete(attempt: Attempt, spec: PhaseSpec, result: LiftAttempt.PhaseResult)
	local set = remotes
	if set == nil then
		return
	end

	local player = attempt.player

	-- The attempt this result belongs to must still be the live one.
	local current = attempts[player]
	if current == nil or current.attemptId ~= attempt.attemptId then
		return
	end

	if attempt.finished then
		return
	end

	-- A phase reports once; a second result for the same phase is a bug upstream.
	if attempt.phaseResults[spec.phaseName] ~= nil then
		warn(string.format(
			"[LiftAttemptService] %s reported %s twice; ignoring the repeat",
			player.Name,
			spec.phaseName
		))
		return
	end

	-- STUDIO TEST ONLY: the workspace attribute "StudioForcePhaseResult" ("Pass" or "Fail") decides every phase, so a
	-- play test can watch good lifts, celebrations and misses without playing the minigames. Never in the live game.
	local forced = if RunService:IsStudio() then Workspace:GetAttribute("StudioForcePhaseResult") else nil
	if forced == "Pass" or forced == "Fail" then
		local copy = table.clone(result)
		copy.passed = forced == "Pass"
		copy.outcome = if copy.passed then "StudioPass" else "StudioFail"
		result = copy
	end

	attempt.phaseResults[spec.phaseName] = result
	if result.passed then
		attempt.passedCount += 1
	end

	local hasNextPhase = result.passed and attempt.phaseIndex < #attempt.phases

	--[[
		The next phase's label travels with this result, so the transition banner can
		name what is coming. Read from that phase's own config rather than guessed,
		which is why a bench says PRESS where a squat says DEPTH.
	]]
	local nextPhaseDisplayName: string? = nil
	if hasNextPhase then
		local nextSpec = attempt.phases[attempt.phaseIndex + 1]
		if nextSpec ~= nil then
			nextPhaseDisplayName = phaseDisplayName(nextSpec)
		end
	end

	local phasePayload: LiftAttempt.PhaseResultPayload = {
		attemptId = attempt.attemptId,
		kind = result.kind,
		phaseName = result.phaseName,
		passed = result.passed,
		verdict = result.verdict,
		detail = result.detail,
		hasNextPhase = hasNextPhase,
		nextPhaseDisplayName = nextPhaseDisplayName,
	}
	set.announcePhaseResult:FireClient(player, phasePayload)
	local observer = attempt.onPhase
	if observer then
		task.spawn(observer, "end", attempt.phaseIndex, #attempt.phases, nil, result.passed)
	end

	-- A failed phase ends the lift immediately. The next phase never begins.
	if not result.passed then
		attempt.failedPhase = result.phaseName
		finishAttempt(attempt, LiftAttempt.Verdict.NoLift)
		return
	end

	attempt.phaseIndex += 1

	if attempt.phaseIndex > #attempt.phases then
		--[[
			Every phase passed. The count check is belt and braces: a good lift must
			be impossible unless there is a passing result recorded for each phase.
		]]
		if attempt.passedCount ~= #attempt.phases then
			warn(string.format(
				"[LiftAttemptService] %s reached the end of %s with %d of %d phases passed; "
					.. "refusing to award a good lift",
				player.Name,
				attempt.liftName,
				attempt.passedCount,
				#attempt.phases
			))
			finishAttempt(attempt, LiftAttempt.Verdict.NoLift)
			return
		end

		finishAttempt(attempt, LiftAttempt.Verdict.GoodLift)
		return
	end

	--[[
		A beat between phases, so a lift does not snap from one minigame to the next.

		The phase that just FINISHED chooses the length, falling back to the shared
		default. That lets the bench take a longer pause after its power phase without
		altering the squat, which keeps its 0.75s.
	]]
	local attemptId = attempt.attemptId
	-- phaseIndex was advanced above, so the phase that just finished is the one before it.
	local finishedPhase = attempt.phases[attempt.phaseIndex - 1]
	local transitionSeconds = LiftAttemptConfig.InterPhaseTransitionSeconds
	if finishedPhase ~= nil and finishedPhase.transitionSeconds ~= nil then
		transitionSeconds = finishedPhase.transitionSeconds
	end

	task.delay(transitionSeconds, function()
		local stillCurrent = attempts[player]
		if stillCurrent ~= nil and stillCurrent.attemptId == attemptId and not stillCurrent.finished then
			beginPhaseAtIndex(stillCurrent)
		end
	end)
end

--[[
	Starts the phase at the attempt's current index.
]]
function beginPhaseAtIndex(attempt: Attempt)
	local set = remotes
	if set == nil then
		return
	end

	local player = attempt.player
	local spec = attempt.phases[attempt.phaseIndex]
	if spec == nil then
		return
	end

	local difficulty = resolvePhaseDifficulty(attempt, spec)

	local context: LiftAttempt.PhaseContext = {
		attemptId = attempt.attemptId,
		phaseName = spec.phaseName,
		kind = spec.kind :: LiftAttempt.PhaseKind,
		attemptWeightKg = attempt.attemptWeightKg,
		forecastedMaxKg = attempt.forecastedMaxKg,
	}

	local phaseIndex = attempt.phaseIndex

	local callbacks = {
		present = function(challenge: any)
			local payload: LiftAttempt.PresentPhasePayload = {
				attemptId = attempt.attemptId,
				kind = spec.kind :: LiftAttempt.PhaseKind,
				phaseName = spec.phaseName,
				phaseIndex = phaseIndex,
				phaseCount = #attempt.phases,
				challenge = challenge,
				scaleChallengeBonus = if attempt.scaleChallengeBonus > 0 then attempt.scaleChallengeBonus else nil,
			}
			set.presentPhase:FireClient(player, payload)
			local observer = attempt.onPhase
			if observer then
				task.spawn(observer, "start", phaseIndex, #attempt.phases, phaseSeconds(challenge), nil, spec.kind, challenge)
			end
		end,
		complete = function(result: LiftAttempt.PhaseResult)
			onPhaseComplete(attempt, spec, result)
		end,
	}

	local ok: boolean
	if spec.kind == LiftAttempt.PhaseKind.Control then
		ok = ControlPhaseService.beginPhase(player, context, difficulty, callbacks)
	elseif spec.kind == LiftAttempt.PhaseKind.Power then
		ok = PowerPhaseService.beginPhase(player, context, difficulty, callbacks)
	elseif spec.kind == LiftAttempt.PhaseKind.Typing then
		ok = TypingPhaseService.beginPhase(player, context, difficulty, callbacks)
	else
		ok = SkillCheckPhaseService.beginPhase(player, context, difficulty, callbacks)
	end

	if not ok then
		warn(string.format(
			"[LiftAttemptService] could not start %s for %s; abandoning the attempt",
			spec.phaseName,
			player.Name
		))
		attempt.failedPhase = spec.phaseName
		finishAttempt(attempt, LiftAttempt.Verdict.NoLift)
	end
end

local createAttempt: (player: Player, liftName: string, requestedPercent: number?, weightKg: number?,
	onFinished: ((LiftAttempt.AttemptVerdict) -> ())?, isCompetition: boolean, onPhase: PhaseObserver?) -> (boolean, string?)

local function onRequestLiftAttempt(player: Player, requestedLift: unknown, requestedPercent: unknown)
	local set = remotes
	if set == nil then
		return
	end

	-- Never trust the shape of anything arriving from a client.
	if typeof(requestedLift) ~= "string" then
		return
	end

	local liftName = requestedLift :: string
	local sequence = LiftAttemptConfig.Sequences[liftName]
	if sequence == nil or not ENABLED_LIFTS[liftName] then
		return
	end

	if typeof(requestedPercent) ~= "number" then
		return
	end

	local percent = requestedPercent :: number
	if percent ~= percent or percent == math.huge or percent == -math.huge then
		return
	end

	percent = math.clamp(
		percent,
		LiftAttemptConfig.MinimumAttemptPercent,
		LiftAttemptConfig.MaximumAttemptPercent
	)

	-- A player in a Mock Meet lifts only when the meet says so.
	if freeAttemptsBlocked[player] then
		return
	end

	createAttempt(player, liftName, percent, nil, nil, false)
end

--[[
	Creates and starts one attempt. Exactly one of `percent` (of the player's
	Competition Number) and `weightKg` (an exact bar weight, which must lie
	within the same percentage bounds) is given. `isCompetition` marks a meet
	attempt, the only kind that carries the Competition Scale challenge
	(GAME_DESIGN 33.4). Returns false and the reason when no attempt was started.
]]
function createAttempt(player: Player, liftName: string, requestedPercent: number?, weightKg: number?,
	onFinished: ((LiftAttempt.AttemptVerdict) -> ())?, isCompetition: boolean, onPhase: PhaseObserver?,
	help: ModifierSet.ModifierSet?): (boolean, string?)
	local sequence = LiftAttemptConfig.Sequences[liftName]
	if sequence == nil or not ENABLED_LIFTS[liftName] then
		return false, "unknown lift " .. tostring(liftName)
	end

	-- Exactly one attempt per player. A second request while one is live is ignored.
	if attempts[player] ~= nil then
		return false, "an attempt is already running"
	end

	local data = PlayerDataService.getData(player)
	if data == nil then
		return false, "no player data"
	end

	-- The current class's build (schema v6); the in-memory name stays forecastedMax for now.
	local forecastedMax = PlayerDataService.getCompetitionNumber(player, sequence.lift)
	if typeof(forecastedMax) ~= "number" or forecastedMax <= 0 then
		warn(string.format("[LiftAttemptService] %s has no usable forecasted %s", player.Name, sequence.lift))
		return false, "no usable Competition Number"
	end

	local percent: number
	local attemptWeightKg: number
	if weightKg ~= nil then
		percent = weightKg / forecastedMax
		local e = 1e-6
		-- A meet has checked the weight itself, with the lifter's own attempts so far (AttemptChoice.check): it may go past the
		-- normal limit, and one step past the meet's ceiling for each heaviest lift already made (meetTop).
		local ceiling = if isCompetition then math.huge else LiftAttemptConfig.MaximumAttemptPercent
		if percent < LiftAttemptConfig.MinimumAttemptPercent - e or percent > ceiling + e then
			return false, string.format("%.1f kg is outside the allowed range of the Competition Number", weightKg)
		end
		attemptWeightKg = weightKg
	else
		percent = requestedPercent :: number
		attemptWeightKg = forecastedMax * percent
	end

	--[[
		SNAPSHOT EVERYTHING THE ATTEMPT WILL USE.

		Technique stats are copied rather than referenced, so a later write to the
		profile cannot change a lift already in progress.
	]]
	local techniqueSnapshot: { [string]: number } = {}
	for statName, value in pairs(data.technique) do
		if typeof(value) == "number" then
			techniqueSnapshot[statName] = value
		end
	end

	-- A meet attempt above the lifter's proven weight carries the Scale challenge (ScaleChallenge source).
	local competitionScale = if isCompetition then PlayerDataService.getCompetitionScale(player, sequence.lift) else nil
	local modifierSnapshot = ModifierRegistry.gather({
		liftName = sequence.lift,
		phase = nil,
		profile = data,
		isTraining = false,
		isCompetition = isCompetition,
		attemptWeightKg = attemptWeightKg,
		competitionScaleKg = competitionScale,
		competitionNumberKg = forecastedMax,
		classLabel = if data.bodyweight and typeof(data.bodyweight.currentKg) == "number" and data.bodyweight.currentKg > 0
			then WeightClass.resolve(data.bodyweight.currentKg).label else nil,
	})
	if help then
		ModifierSet.merge(modifierSnapshot, help)
	end
	local scaleChallengeBonus = if isCompetition then ScaleChallenge.bonusFor(attemptWeightKg, competitionScale) else 0

	nextAttemptId += 1

	local attempt: Attempt = {
		attemptId = nextAttemptId,
		player = player,
		liftName = liftName,
		lift = sequence.lift,
		displayName = sequence.displayName,

		forecastedMaxKg = forecastedMax,
		attemptPercent = percent,
		attemptWeightKg = attemptWeightKg,
		techniqueSnapshot = techniqueSnapshot,
		modifierSnapshot = modifierSnapshot,
		scaleChallengeBonus = scaleChallengeBonus,
		coachTechnique = if isCompetition then PlayerDataService.coachTechnique(player, sequence.lift) else 0,
		sumo = sequence.lift == "Deadlift" and PlayerDataService.getDeadliftStyle(player) == "Sumo",

		phases = sequence.phases,
		phaseIndex = 1,
		phaseResults = {},
		passedCount = 0,

		finalVerdict = nil,
		failedPhase = nil,

		startedAtClock = os.clock(),
		finished = false,
		onFinished = onFinished,
		onPhase = onPhase,
	}

	attempts[player] = attempt

	log(
		"%s started %s at %.1f kg (%.1f%% of %.1f kg), %d phases%s",
		player.Name,
		attempt.displayName,
		attempt.attemptWeightKg,
		percent * 100,
		forecastedMax,
		#attempt.phases,
		if isCompetition
			then string.format(", meet attempt, Scale %.1f kg -> +%.1f difficulty", competitionScale or 0, scaleChallengeBonus)
			else ""
	)

	--[[
		Safety net for the whole attempt. The phases have their own tighter
		timeouts, so this only fires if something has genuinely gone wrong, and it
		frees the player rather than leaving them locked out.
	]]
	local attemptId = attempt.attemptId
	task.delay(LiftAttemptConfig.MaxAttemptSeconds, function()
		local current = attempts[player]
		if current ~= nil and current.attemptId == attemptId and not current.finished then
			warn(string.format("[LiftAttemptService] %s's attempt exceeded its safety bound; abandoning", player.Name))
			clearAttempt(player)
			-- An abandoned attempt is not a good lift.
			if current.onFinished then
				task.spawn(current.onFinished, LiftAttempt.Verdict.NoLift)
			end
		end
	end)

	beginPhaseAtIndex(attempt)
	return true, nil
end

--[[
	Starts an attempt that another SERVER system chose (the Mock Meet), at an exact
	bar weight, and tells `onFinished` the verdict when it ends. The weight must lie
	within the usual percentage bounds of the player's Competition Number. Returns
	false and the reason when no attempt was started. Nothing is written here
	either: what a verdict means is the caller's business. `onPhase` (optional)
	hears each phase start, with how long it can run, and end, with whether it
	passed (GAME_DESIGN §37.5: the meet's lift animation follows the minigame);
	it only watches. `help` (optional): modifiers for this attempt alone, on top of
	everything registered (the tutorial's dream).
]]
function LiftAttemptService.startServerAttempt(player: Player, liftName: string, weightKg: number,
	onFinished: (LiftAttempt.AttemptVerdict) -> (), onPhase: PhaseObserver?, help: ModifierSet.ModifierSet?): (boolean, string?)
	if typeof(weightKg) ~= "number" or weightKg ~= weightKg or weightKg <= 0 or weightKg == math.huge then
		return false, "invalid weight"
	end
	-- Every server-started attempt is a meet attempt (the Mock Meet is the only caller).
	return createAttempt(player, liftName, nil, weightKg, onFinished, true, onPhase, help)
end

-- Whether the player's own attempt requests (the test keys) are ignored. The Mock Meet blocks them during a meet.
function LiftAttemptService.setFreeAttemptsBlocked(player: Player, blocked: boolean)
	freeAttemptsBlocked[player] = if blocked then true else nil
end

--[[
	Stops the player's attempt without a verdict (the Mock Meet calls this when the
	lifter walks out mid-lift). The client is told the lift STOPPED, so its
	minigame closes instead of staying on screen.
]]
function LiftAttemptService.abandon(player: Player)
	local attempt = attempts[player]
	local set = remotes
	if attempt and not attempt.finished and set and player.Parent then
		local payload: LiftAttempt.AttemptResultPayload = {
			attemptId = attempt.attemptId,
			liftName = attempt.liftName,
			verdict = LiftAttempt.Verdict.NoLift,
			verdictText = "STOPPED",
			attemptWeightKg = attempt.attemptWeightKg,
			forecastedMaxKg = attempt.forecastedMaxKg,
			attemptPercent = attempt.attemptPercent,
			failedPhase = nil,
			resultHoldSeconds = 0.5,
		}
		set.announceAttemptResult:FireClient(player, payload)
		log("%s's %s attempt was stopped", player.Name, attempt.displayName)
	end
	clearAttempt(player)
end

-- Sets the live boost asked at each phase's start (see phaseBoost), named `source` in the lift's modifiers. One at a time.
function LiftAttemptService.setPhaseBoost(source: string,
	boost: (player: Player, gearTechnique: number, phaseIndex: number) -> number)
	phaseBoost, phaseBoostSource = boost, source
end

-- Whether an attempt (or its result hold) is live for the player.
function LiftAttemptService.isAttemptActive(player: Player): boolean
	return attempts[player] ~= nil
end

--[[
	Routes a player's phase input to whichever phase is actually running.

	THIS IS THE SINGLE CHECK POINT for input belonging to the right phase. The kind
	in the message must match the phase the server is running, so control clicks
	cannot be fed to a timing check or the reverse.
]]
local function onReportPhaseInput(player: Player, attemptId: unknown, kind: unknown, payload: unknown)
	local attempt = attempts[player]
	if attempt == nil or attempt.finished then
		return
	end

	if typeof(attemptId) ~= "number" or attemptId ~= attempt.attemptId then
		return
	end

	if typeof(kind) ~= "string" then
		return
	end

	local spec = attempt.phases[attempt.phaseIndex]
	if spec == nil then
		return
	end

	if kind ~= spec.kind then
		warn(string.format(
			"[LiftAttemptService] %s sent %s input during a %s phase; ignored",
			player.Name,
			tostring(kind),
			spec.kind
		))
		return
	end

	if spec.kind == LiftAttempt.PhaseKind.Control then
		ControlPhaseService.submitInput(player, attempt.attemptId, payload)
	elseif spec.kind == LiftAttempt.PhaseKind.Power then
		PowerPhaseService.submitInput(player, attempt.attemptId, payload)
	elseif spec.kind == LiftAttempt.PhaseKind.Typing then
		TypingPhaseService.submitInput(player, attempt.attemptId, payload)
	else
		SkillCheckPhaseService.submitInput(player, attempt.attemptId, payload)
	end
end

function LiftAttemptService.start()
	assert(not started, "[LiftAttemptService] start() must only be called once")
	started = true

	local set = LiftingRemotes.createOnServer(ReplicatedStorage)
	remotes = set

	-- The Competition Scale challenge (GAME_DESIGN 33.4): meet attempts above proven weight feel a little harder.
	ModifierRegistry.register(ScaleChallenge.SourceName, ScaleChallenge.producer)
	-- Worn gear makes every lift a little easier to perform (GAME_DESIGN §35.12).
	ModifierRegistry.register(GearStats.SourceName, GearStats.producer)
	-- A new lifter's lifts are easier (user 2026-12-27).
	ModifierRegistry.register(NewLifterHelp.SourceName, NewLifterHelp.producer)
	-- (and the heavier their numbers, the harder: user 2026-12-28)
	ModifierRegistry.register(HeavyBar.SourceName, HeavyBar.producer)

	set.requestLiftAttempt.OnServerEvent:Connect(onRequestLiftAttempt)
	set.reportPhaseInput.OnServerEvent:Connect(onReportPhaseInput)

	Players.PlayerRemoving:Connect(function(player)
		clearAttempt(player)
		freeAttemptsBlocked[player] = nil
	end)

	for liftName in pairs(ENABLED_LIFTS) do
		local sequence = LiftAttemptConfig.Sequences[liftName]
		local names: { string } = {}
		for _, phase in ipairs(sequence.phases) do
			table.insert(names, phase.phaseName)
		end
		log("enabled %s: %s", liftName, table.concat(names, " -> "))
	end
end

return LiftAttemptService
