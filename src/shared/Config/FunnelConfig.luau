--!strict
--[[
	FunnelConfig
	Shared / Config

	The funnels on Roblox's Creator Dashboard (user 2026-12-27: "Can you build my funnels for me as well?"): each shows, step
	by step, how many players got that far, so we can see where they quit. World/GameFunnels sends them; the new player's
	tutorial has Roblox's own onboarding funnel, sent by World/TutorialService.

	STEP NUMBERS ARE FOR GOOD: Roblox keeps its history by number. Add new steps at the END; never put one in the middle and
	never give an old number another meaning. Roblox shows at most ten funnels (the tutorial's is one of them).
]]

export type Funnel = {
	name: string,
	steps: { string },
	-- true: a step counts only when the one before it was reached (a crate from a gift is no shop sale).
	inOrder: boolean,
}

local FunnelConfig = {}

FunnelConfig.Funnels = {
	-- Once per player: from the door to coming back for more meets.
	FirstMeets = { name = "First meets", inOrder = false,
		steps = { "Joined the game", "First training gain", "Started first meet", "Finished first meet", "Started another meet", "Finished another meet" } },
	-- Every meet: where lifters leave.
	Meet = { name = "Meet", inOrder = false,
		steps = { "Meet started", "First attempt", "Squats done", "Bench done", "Meet finished" } },
	-- Every visit to the shop's counter.
	Shop = { name = "Crate shop", inOrder = true, steps = { "Opened the shop", "Bought a crate", "Opened the crate" } },
	-- Every look at the battle pass by somebody who could buy it.
	Pass = { name = "Battle pass", inOrder = true,
		steps = { "Opened the pass", "Looked at premium", "Pressed the price", "Bought premium" } },
} :: { [string]: Funnel }

-- What only the player's own screen knows (a RemoteEvent in ReplicatedStorage; the server checks every one).
FunnelConfig.RemoteName = "ScreenSteps"
FunnelConfig.ScreenSteps = { PassOpened = "PassOpened", PremiumLooked = "PremiumLooked", InvitePressed = "InvitePressed" }

return FunnelConfig
