--!strict
--[[
	ProgressionConfig
	Shared / Config

	The constants of the Competition Number progression system, from
	GAME_DESIGN.md section 29, plus the daily training economy of section 34.

	WHAT IS AND IS NOT USED YET

	The meet CN allowance (MeetCnAllowance) drives ResourceRegeneration for the
	Local meet's CN raises.

	BaseProgressRate and the Hill parameters are read by CompetitionNumberReward.
	Its training entry point is called by the 5B.5 training award on the data
	gateway, whose only caller is the gym training rack (TrainingStationService,
	5B.6). No attempt or daily reward awards Competition Number.

	THE `DailyTraining` BLOCK is read by TrainingEfficiency (5B.3) and
	TrainingAllowance (5B.4), which the 5B.5 award uses. The rack's accrual tick
	(5B.6) lives in TrainingStationConfig, not here.

	Keeping them in one file now is what stops them being re-derived, slightly
	differently, by each system that eventually needs them.

	STATUS MARKERS, per the legend in GAME_DESIGN.md section 29:

		[FINAL]        an approved mechanic or rule. Same force as [FROZEN].
		[PROVISIONAL]  an approved mechanic's unvalidated number. Same force as
		               [TUNABLE], and deliberately louder: it has never run in a
		               real game and it WILL move.

	A [FINAL] rule may carry [PROVISIONAL] numbers, and most of section 34 does.
	Each value below is marked individually; do not read a block heading as
	freezing the figures under it.
]]

local ProgressionConfig = {}

--[[
	=========================================================================
	THE CORE FORMULA (section 29.3) -- NOT YET CONSUMED BY ANY SYSTEM
	=========================================================================

		PP       = CN / ProgressionReference(lift, class)
		Hill(PP) = 1 / (1 + (PP / h)^m)
		dCN      = ProgressionReference x BaseProgressRate x EV x Hill(PP)
	(The section 29.3 BudgetMultiplier went with the Competition Budget, schema version 10.)
]]

--[[
	One unit-quality attempt grants this fraction of the lift's Progression
	Reference, before the soft cap. 0.4824%.

	Solved backward from the P4 pacing target: the reference engaged player
	reaches PP 60% in approximately 8 weeks.

	EXPECTED TO BE RECALIBRATED. It was derived from an ASSUMED
	success-probability curve, which is the single largest uncertainty in the
	progression model.
]]
ProgressionConfig.BaseProgressRate = 0.00482389

--[[
	THE SECTION 34.11 RECALIBRATION CANDIDATE. **[PROVISIONAL]. NOT LIVE.**

	Section 34 made training the only source of Competition Number, which removed
	the channel mix the live rate above was solved against. Re-solving against the
	single-channel model gives this number, under which the manual
	Squat-Bench-Deadlift rotation reaches 100% Record Potential Ratio in 64 to 96
	days across the seven classes.

	THE LIVE VALUE IS THE ONE ABOVE, AND IT IS DELIBERATELY UNCHANGED. Nothing
	reads this field. `CompetitionNumberReward` multiplies by
	`ProgressionConfig.BaseProgressRate`, so adopting the candidate is a
	one-character edit on the line above -- which is exactly the point of keeping
	BaseProgressRate a single constant.

	BOTH NUMBERS LIVE HERE TOGETHER ON PURPOSE. GAME_DESIGN.md states them in two
	places (sections 29.3 and 34.11) so neither can be read alone, and the same
	reasoning applies to the code: a reader who finds one of these should be
	unable to miss the other.

	Adopting it changes nothing structural. Not the formula, not the 21 frozen
	Progression References, not the Hill curve, not h or m. It is one multiplier,
	and every day count in section 34.11 scales with it.
]]
ProgressionConfig.ProposedBaseProgressRate = 0.01113418

--[[
	Hill soft-cap shape. Asymptotic: progression slows without limit and never
	reaches zero, so there is no hard strength cap at any Progression Proximity.

	m = 6 is the lever for a harsher elite grind. It only affects players past
	PP 110%, so the choice can wait for real telemetry.
]]
ProgressionConfig.Hill = {
	h = 0.75,
	m = 5,
}

--[[
	THERE IS DELIBERATELY NO FAILURE CREDIT.

	`FailureCredit = 0.20` was removed per GAME_DESIGN.md section 33.6: a failed
	attempt now yields zero progression EV, zero Competition Number and no
	Competition Scale increase. Do not re-add it.
]]

-- (THE COMPETITION BUDGET, section 29.9, was removed in schema version 10 by the user, 2026-10-29: the
-- per-build meet CN allowance below replaced it.)

--[[
	=========================================================================
	MEET CN ALLOWANCE (section 33.3b, user 2026-10-29) -- schema version 9
	=========================================================================

	How far meets against other players may raise Competition Number. Each
	weight-class BUILD has one allowance per lift, stored in DAYS saved up:
	it refills smoothly, one day every 24 hours (also offline), and holds at
	most MaxDays. Using it is worth, per day saved up,

		TrainingDaysPerDay x (what one full day of training gives the lift)
		= TrainingDaysPerDay x Reference x BaseProgressRate x (DailyCapEV / 3) x Hill(PP)

	with Hill the training's own slow-down near the class's Progression
	Reference (section 29.3), at the CN when it is used (GAME_DESIGN §37.1). A good lift above CN
	uses what its raise costs; a miss above CN uses what it would have cost.
	A new build copies the allowance of the build it copies its kilograms
	from (MeetCnAllowance, PlayerProfileSchema.ensureBuild).

	It replaced the account-wide Competition Budget (removed in schema version 10).
]]
ProgressionConfig.MeetCnAllowance = {
	--[[
		[PROVISIONAL] One day's allowance is worth this many full days of gym
		training for the lift (user 2026-11-01, GAME_DESIGN §37.1: meets give
		about 2/3 of strength). A day of training for one lift is its share of
		DailyTraining.DailyCapEV (a third), through the training formula
		(section 29.3), so this follows any retune of BaseProgressRate. It
		replaced the flat PercentPerDay (4% of CN).
	]]
	TrainingDaysPerDay = 2,
	--[[
		In a meet with only ONE real player (computer lifters fill the rest,
		§37.2) a raise uses this many times the allowance. 1 = full strength
		(user 2026-11-19: "for computer lifters we can do the fully meet gains",
		so players can grind Local meets; it was 2, half strength).
	]]
	SoloCostMultiplier = 1,
	-- [PROVISIONAL] Days that can be saved up (3 days).
	MaxDays = 3,
}

-- (TRAINING ENERGY, section 29.8, was retired in schema version 8 by the user, 2026-10-29.)

--[[
	=========================================================================
	DAILY TRAINING ECONOMY (section 34) -- NOT YET CONSUMED BY ANY SYSTEM
	=========================================================================

	The gym training station is the ONLY source of Competition Number (section
	34.2). Meets never granted it; daily quests, login rewards and purchases do
	not either.

	TWO SCOPES, AND THEY ARE DIFFERENT ON PURPOSE:

		the EV cap          per ACCOUNT, per day
		H(t) efficiency     per LIFT, per day

	That asymmetry is the whole of section 34.10. Because a lift's efficiency
	decays with the hours spent on THAT lift while the cap counts the whole
	account, spreading a day across two lifts reaches the cap in 4.00 hours where
	concentrating on one takes 5.4366. Concentrating costs time, not progression.

	WITHIN-DAY PACING IS H(t). A lift's efficiency decays with hours already
	spent on it today:

		H(t)  = 1 / (1 + max(0, t - FullRateHours) / K)
		EV(t) = BaseRate x t                                    for t <= FullRateHours
		EV(t) = BaseRate x (F + K x ln(1 + (t - F) / K))        for t >  FullRateHours

	The harmonic form is the same shape as the old Competition Budget overflow had,
	for the same reason: it never hard-zeroes, so a player at the keyboard is
	never told their time is worth literally nothing, while the marginal rate
	still falls fast enough that grinding one lift all day is poor value.

	THE MATHS DOES NOT LIVE HERE. These are the parameters only. Checkpoint 5B.3
	implements H(t) and the cumulative-EV integral as a pure, tested module, and
	it is the right place to assert single-lift reachability -- that the cap can
	actually be exhausted within 24 hours. Writing that integral here would
	duplicate it.
]]
ProgressionConfig.DailyTraining = {
	--[[
		**[FINAL]** -- section 34.1, decision 2.

		EV units, ACCOUNT-WIDE, per UTC day. The one number in section 34 that is
		final rather than provisional, because it was approved as a design
		decision rather than derived as a calibration.

		THERE IS DELIBERATELY NO PER-LIFT EV CAP. Section 34.1 decision 3 removed
		the proposed 4.20 per-lift ceiling, which could never have fired anyway:
		one lift per station and an account cap of 4.00 makes a 4.20 per-lift
		limit unreachable by construction. The assertion at the foot of this file
		enforces its absence. Do not re-add it.
	]]
	DailyCapEV = 4.00,

	--[[
		**[PROVISIONAL]** -- section 34.4. EV per hour at full efficiency.

		3.86x section 29.5's old AFK figure of 0.2591 EV/hour, and the two are not
		comparable: that rate was calibrated for a background trickle worth 15% of
		Competition Number, and this one carries 100% of it. The old figure is
		obsolete rather than retuned.

		AUTO-TRAIN RUNS AT FULL RATE. Section 34.1 decision 1: there is no AFK
		efficiency discount, not 55% and not any other figure. A discount below
		roughly 95% would make DailyCapEV UNREACHABLE, because efficiency
		multiplies this rate while the cap stays fixed -- at 55% a full day on one
		lift tops out near 2.3 EV. It would not slow the economy, it would halve
		it and turn the cap into decoration.
	]]
	BaseRate = 1.00,

	--[[
		**[PROVISIONAL]** -- section 34.4. Hours at full efficiency before H(t)
		begins to decay, per lift, per day.

		These first hours deliver HALF the daily cap, which is what makes a short
		session worth standing through and is why no hard training-hour limit is
		needed (section 34.3). Zero would be legal and would mean decay starts
		immediately.
	]]
	FullRateHours = 2.00,

	--[[
		**[PROVISIONAL]** -- section 34.4. Harmonic softness of the decay.

		Larger is gentler. At K = 2.00 the marginal rate is down to 36.8% of the
		opening rate by the time the cap is reached.
	]]
	K = 2.00,

	--[[
		**[PROVISIONAL]** -- section 34.7. Raw technique points per hour, TOTAL
		across the primary/secondary split rather than per stat.

		Earned while the player has MANUALLY selected technique training at a rack
		(section 34.5), at any time, whether or not CN allowance remains.
		Automatic CN-to-technique switching is a future Game Pass feature only.

		THERE IS NO TECHNIQUE EARNING CAP (checkpoint 5B.7): no daily, weekly,
		lifetime or per-lift limit, and the RAW rate never slows down. Diminishing
		returns happen only when a raw stat is READ, through TechniqueCurve's
		effective value. The old 6.00 raw/day allowance is obsolete.
	]]
	TechniqueRawPerHour = 3.50, -- (user 2026-12-28: more from the racks; it was 2)

	--[[
		[PROVISIONAL] What a rack's Competition Number gain is multiplied by (user 2026-12-28: "increase it to a point where players
		will need to keep buying steaks, to keep up in stat gains compared to a player doing meets, BUT if a player is doing meets
		with meet meals they will always have the upper edge"). Racks only: a day of meets (MeetCnAllowance.TrainingDaysPerDay = 2)
		and the quests are counted in days of training WITHOUT it, so they did not change. A full day then gives:
			racks 1.4   racks + 25 steaks 1.7   racks + 50 steaks 2.0   meets 2   meets + 25 meals 2.5   both at the top: 3.5 and 5
		For the same coins (a meal costs two steaks) meets with meals stay ahead at every size (the table is in GAME_DESIGN 37.1).
	]]
	RackGain = 1.4,

	--[[
		**[FINAL]** -- section 34.1, decision 4.

		The share of AFK technique progression going to the player's chosen primary
		stat. Squat and Bench each have two trainable stats; the Deadlift has only
		Lockout, so it takes 100% and this value does not apply to it.

		THE SECONDARY SHARE IS DERIVED, NOT STORED: 1 - this. Storing both would
		let them drift to 0.8 and 0.3 and silently stop summing to a whole
		award.

		THE SECONDARY DEVELOPING SLOWLY IS THE DECISION, NOT A SIDE EFFECT. At 20%
		of 2.00 raw/hour the secondary receives 0.40 raw points an hour, a small
		effective gain on the log-space technique curve. AFK technique is meant to
		express a clear specialisation; the secondary's job is to not be frozen at
		zero rather than to keep pace. Balanced technique comes from meets
		(section 34.8), not from the station.
	]]
	TechniquePrimaryShare = 0.80,

	--[[
		FRACTIONAL AWARDS ARE REQUIRED, NOT OPTIONAL. A 10 s rack tick is 0.0056
		raw points, split 0.00444 / 0.00111, and EV accrues continuously, so
		rounding either to an integer would discard every award. The schema stores
		both as plain numbers for this reason (section 34.12).
	]]
}

--[[
	TECHNIQUE FROM MEETS (section 34.8, built 2026-12-28; user: "i thought meets gave all stats? it should give technique stats as
	well"). Meets are the main place technique comes from. Every GOOD LIFT not over the normal limit pays RawPerGoodLift, shared
	evenly by the lift's stats (the Deadlift has one); a miss, or a meet without a total, pays nothing. DailyCapRaw bounds a day
	(UTC), account-wide: more than three perfect meets, and more than a whole day at a rack
	(24 x TechniqueRawPerHour). A meal, a flask, the coach's bond and worn gear add their percent on top, outside the cap.
	A meet takes about 15 minutes; a rack gives TechniqueRawPerHour an hour.
]]
ProgressionConfig.MeetTechnique = {
	RawPerGoodLift = 4, -- [PROVISIONAL]
	DailyCapRaw = 120, -- [PROVISIONAL]
}

--[[
	**[FINAL]** -- section 34.6. THE AUTHORITATIVE TECHNIQUE PAIRING TABLE: which
	raw technique stats each lift's rack training raises, in menu order.

		Squat     SquatControl, DepthAwareness   (the chosen primary gets
		Bench     StartControl, PressPower        TechniquePrimaryShare, the
		                                          other stat the rest)
		Deadlift  Lockout                        (100%)

	The Deadlift's typing phase has no trainable stat (PullStrength was removed
	in schema version 7, section 34.6). Every other module -- the award, the rack rules, the menu --
	reads this table rather than keeping its own copy.
]]
ProgressionConfig.TrainableTechnique = {
	Squat = { "SquatControl", "DepthAwareness" },
	Bench = { "StartControl", "PressPower" },
	Deadlift = { "Lockout" },
}

--[[
	The three competition lifts, in display order.

	Shared by the Competition Number and the meet CN allowance, so a new lift
	cannot be added to one and forgotten in the other.
]]
ProgressionConfig.Lifts = { "Squat", "Bench", "Deadlift" }

--[[
	True when `name` is one of the three competition lifts.

	Exists so every validation site rejects the same set of names, rather than
	each one writing its own comparison.
]]
function ProgressionConfig.isLift(name: any): boolean
	if typeof(name) ~= "string" then
		return false
	end

	for _, lift in ipairs(ProgressionConfig.Lifts) do
		if lift == name then
			return true
		end
	end

	return false
end

--[[
	=========================================================================
	CONFIGURATION INTEGRITY -- CHECKED AT STARTUP, NOT IN A PROBE
	=========================================================================

	These run on module load, in the real game, every time. That is deliberately
	stronger than a dev probe for this job: a probe that defaults to disabled
	cannot catch a bad constant, and the failure these guard against is a
	balancing edit, which is exactly the kind of change made in a hurry without
	turning a probe on.

	The same pattern is already used by ControlPhaseConfig and LiftAttemptConfig.
	Behavioural tests of H(t) itself belong to checkpoint 5B.3, not here.
]]

local function requirePositiveFinite(name: string, value: any)
	assert(
		typeof(value) == "number" and value == value and value > 0 and value < math.huge,
		string.format("[ProgressionConfig] %s must be a finite number above zero", name)
	)
end

requirePositiveFinite("BaseProgressRate", ProgressionConfig.BaseProgressRate)
requirePositiveFinite("ProposedBaseProgressRate", ProgressionConfig.ProposedBaseProgressRate)
requirePositiveFinite("MeetCnAllowance.TrainingDaysPerDay", ProgressionConfig.MeetCnAllowance.TrainingDaysPerDay)
requirePositiveFinite("MeetCnAllowance.SoloCostMultiplier", ProgressionConfig.MeetCnAllowance.SoloCostMultiplier)
requirePositiveFinite("MeetCnAllowance.MaxDays", ProgressionConfig.MeetCnAllowance.MaxDays)
requirePositiveFinite("MeetTechnique.RawPerGoodLift", ProgressionConfig.MeetTechnique.RawPerGoodLift)
requirePositiveFinite("MeetTechnique.DailyCapRaw", ProgressionConfig.MeetTechnique.DailyCapRaw)

local dailyTraining = ProgressionConfig.DailyTraining

requirePositiveFinite("DailyTraining.DailyCapEV", dailyTraining.DailyCapEV)
requirePositiveFinite("DailyTraining.RackGain", dailyTraining.RackGain)
assert(dailyTraining.RackGain < ProgressionConfig.MeetCnAllowance.TrainingDaysPerDay
	and 24 * dailyTraining.TechniqueRawPerHour < ProgressionConfig.MeetTechnique.DailyCapRaw,
	"[ProgressionConfig] a day of meets must give more than a day at the racks")
requirePositiveFinite("DailyTraining.BaseRate", dailyTraining.BaseRate)
requirePositiveFinite("DailyTraining.K", dailyTraining.K)
requirePositiveFinite("DailyTraining.TechniqueRawPerHour", dailyTraining.TechniqueRawPerHour)

--[[
	Zero is legal here, unlike the values above: it means H(t) starts decaying
	immediately rather than after a full-rate window.
]]
assert(
	typeof(dailyTraining.FullRateHours) == "number"
		and dailyTraining.FullRateHours == dailyTraining.FullRateHours
		and dailyTraining.FullRateHours >= 0
		and dailyTraining.FullRateHours < math.huge,
	"[ProgressionConfig] DailyTraining.FullRateHours must be a finite number of 0 or more"
)

--[[
	THE CAP MUST NOT BE REACHABLE BEFORE H(t) EVEN ENGAGES.

	This is the live footgun in this table. If DailyCapEV were set at or below
	BaseRate x FullRateHours, the whole allowance would be earned inside the
	full-rate window, H(t) would never decay, and the section 34.10 tradeoff --
	concentrating on one lift costing extra hours -- would SILENTLY vanish. The
	station would still work, every test would still pass, and the design would
	be gone.

	At the approved values: 4.00 > 1.00 x 2.00. Two hours earns half the cap.
]]
assert(
	dailyTraining.DailyCapEV > dailyTraining.BaseRate * dailyTraining.FullRateHours,
	string.format(
		"[ProgressionConfig] DailyCapEV (%.4f) must exceed BaseRate x FullRateHours (%.4f), "
			.. "or H(t) never engages and the per-lift efficiency decay does nothing",
		dailyTraining.DailyCapEV,
		dailyTraining.BaseRate * dailyTraining.FullRateHours
	)
)

--[[
	A PRIMARY THAT IS NOT A MAJORITY IS NOT A PRIMARY. Above 0.5 and at most 1.0.
	1.0 is legal and means the secondary receives nothing, which is already how
	the Deadlift behaves with its single trainable stat.
]]
assert(
	typeof(dailyTraining.TechniquePrimaryShare) == "number"
		and dailyTraining.TechniquePrimaryShare > 0.5
		and dailyTraining.TechniquePrimaryShare <= 1.0,
	string.format(
		"[ProgressionConfig] TechniquePrimaryShare must be above 0.5 and at most 1.0, got %s",
		tostring(dailyTraining.TechniquePrimaryShare)
	)
)

--[[
	SECTION 34.1 DECISION 3, ENFORCED RATHER THAN MERELY DOCUMENTED.

	The proposed per-lift EV cap was removed because the account-wide cap is
	authoritative and a per-lift ceiling above it could never fire. Turning that
	decision into an assertion costs nothing and makes re-adding it a loud
	failure instead of a quiet second source of truth.
]]
assert(
	(dailyTraining :: any).PerLiftCapEV == nil,
	"[ProgressionConfig] section 34.1 decision 3 removed the per-lift EV cap: the "
		.. "account-wide DailyCapEV is authoritative. Do not re-add it."
)

--[[
	CHECKPOINT 5B.7: TECHNIQUE TRAINING HAS NO EARNING CAP. Same idea as the
	per-lift EV cap above: the removed constant stays removed loudly.
]]
assert(
	(dailyTraining :: any).DailyCapTechniqueRaw == nil,
	"[ProgressionConfig] checkpoint 5B.7 removed the technique earning cap. Do not re-add it."
)

--[[
	THE PAIRING TABLE MUST NAME ONLY THE FIVE TRAINABLE STATS (section 34.6):
	one or two per lift, every lift covered, no stat listed twice, nothing
	else (the removed PullStrength included).
]]
do
	local trainable = {
		SquatControl = true,
		DepthAwareness = true,
		StartControl = true,
		PressPower = true,
		Lockout = true,
	}
	local seen: { [string]: boolean } = {}

	for _, lift in ipairs(ProgressionConfig.Lifts) do
		local stats: any = (ProgressionConfig.TrainableTechnique :: any)[lift]
		assert(
			typeof(stats) == "table" and #stats >= 1 and #stats <= 2,
			string.format("[ProgressionConfig] TrainableTechnique.%s must list one or two stats", lift)
		)

		for _, stat: string in ipairs(stats :: { string }) do
			assert(
				trainable[stat] == true,
				string.format("[ProgressionConfig] %s is not a trainable technique stat", tostring(stat))
			)
			assert(not seen[stat], string.format("[ProgressionConfig] %s is listed under two lifts", stat))
			seen[stat] = true
		end
	end
end

return ProgressionConfig
