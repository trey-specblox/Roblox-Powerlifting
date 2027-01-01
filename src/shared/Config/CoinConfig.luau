--!strict
--[[
	CoinConfig
	Shared / Config

	The money system's settings (GAME_DESIGN.md 30.6, "The money system — first
	build", user 2026-10-30). One currency, COINS, earned at official meets and
	spent on cosmetic gear in the Shop. What a Local meet pays is LocalMeet
	below (step 3); the Shop's prices come with the Shop (step 4).
]]

local LiftAttemptConfig = require(script.Parent:WaitForChild("LiftAttemptConfig"))

local CoinConfig = {}

-- What the money is called on screens (user's pick).
CoinConfig.Name = "COINS"

--[[
	EVERY COIN NUMBER IS TEN TIMES WHAT IT WAS BEFORE 2026-12-24 (user: "I just wanted the numbers to look more important but
	keep the progress map the same"): every payout, every price and the coins already saved (PlayerProfileSchema, version 46),
	so everything takes exactly as long to earn. A payout worked out from something else (a cheered lift's GL points) is
	multiplied by this. Never change a payout without its prices, or the other way round.
]]
CoinConfig.Scale = 10

-- The first time a player has this many coins the Gym Owner sends them to the Shop, once ever (user 2027-01-01: "do it when a
-- player first has like maybe 20k"; client UI/GearHint). `Attribute`: set on the player by ShopService when it is time.
-- `Seconds`: no other once-ever note comes up this long after it.
CoinConfig.GearHint = { Coins = 20000, Attribute = "GearHint", Seconds = 12 }

--[[
	Safety limits (not balance): the most one add or spend may move, and the
	most a wallet may hold. A legitimate payout or price is far below both; a
	bigger number can only be a bug, so ProfileOperations refuses it instead
	of saving it.
]]
CoinConfig.MaxSingleChange = 10000000
CoinConfig.MaxBalance = 10000000000

--[[
	What a real meet pays at the LOCAL level (GAME_DESIGN §41.4, APPROVED by the user 2026-11-23: "Yea that works let's
	do 28000"). Every amount is multiplied by the meet's level (MeetLevelConfig potMultiplier: Local 1, Regional 2,
	State 3, Nationals 5). The user's rule: finishing a meet with a total (win or lose) pays enough for a crate,
	and all the bonuses together are worth one more crate. It replaced the old prize pot (100 + 50 a lifter, shared by
	place). Any real meet counts, computer-lifter meets included; never the Mock Meet; a bomb-out gets nothing.

		FinishBonus     every lifter who ends with a total
		PerfectBonus    9 good lifts of 9
		PlaceBonus      1st / 2nd / 3rd in the WHOLE field, computer lifters counted (at Nationals: in the class)
		GymRecordBonus  setting gym records at the meet, once a meet however many: someone else's record or your own;
		                an empty spot pays nothing (and a meet with only computer lifters sets no records, §37.2)
	5,000 + 2,000 + 2,000 + 1,000 = 10,000 at most, two crates.
]]
CoinConfig.LocalMeet = {
	FinishBonus = 5000,
	PerfectBonus = 2000,
	PlaceBonus = { 2000, 1300, 700 } :: { number },
	GymRecordBonus = 1000,
	-- A good lift over the normal limit (LiftAttemptConfig.MeetCeilingPercent): this, plus OverLimitStepBonus for every
	-- full OverLimitStepPercent of CN past the limit. Each such lift pays, on top of everything else.
	OverLimitBonus = 500,
	OverLimitStepBonus = 250,
	OverLimitStepPercent = 0.05,
}

-- What a good meet lift at `percentOfCn` (1.3 = 130% of CN) pays for going over the normal limit; 0 at or under it.
function CoinConfig.overLimitCoins(percentOfCn: number): number
	local past = percentOfCn - LiftAttemptConfig.MaximumAttemptPercent
	if past <= 1e-6 then
		return 0
	end
	local settings = CoinConfig.LocalMeet
	return settings.OverLimitBonus
		+ settings.OverLimitStepBonus * math.floor(past / settings.OverLimitStepPercent + 1e-6)
end

-- The player attribute the server keeps at the player's balance, for screens (CoinDisplayService).
CoinConfig.BalanceAttribute = "Coins"

-- "1250" -> "1,250".
function CoinConfig.format(coins: number): string
	local text = tostring(math.floor(coins))
	local sign, digits = string.match(text, "^(%-?)(%d+)$")
	if digits == nil then
		return text
	end
	local grouped = string.reverse((string.gsub(string.reverse(digits), "(%d%d%d)", "%1,")))
	if string.sub(grouped, 1, 1) == "," then
		grouped = string.sub(grouped, 2)
	end
	return (sign or "") .. grouped
end

-- For the small corner of a picture: 2500 -> "2.5K", 750 -> "750". Anywhere with room writes the full number (format).
function CoinConfig.short(coins: number): string
	if coins < 1000 then
		return CoinConfig.format(coins)
	end
	return (string.gsub(string.format("%.1f", math.floor(coins / 100) / 10), "%.0$", "")) .. "K"
end

return CoinConfig
