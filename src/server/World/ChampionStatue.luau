--!strict
--[[
	ChampionStatue
	Server / World

	The number 1 of a leaderboard, shown beside the board as their own Roblox character doing a basic dance (user
	2026-12-08: "I want all the leaderboards to have the number 1 persons Roblox character to be shown, and I want
	them to have a basic dance"). A board makes one spot (where the feet go and which way the character faces) and
	tells it who is first each time the board changes; the spot loads that player's avatar, stands it there and loops
	a dance.

	LOOKS ONLY. The id comes from the board's own saved entries (server data); nothing here reads a client or
	touches player data. The character is an R15 copy of the avatar (R15 so every avatar can do the same dances),
	anchored at its middle, with no scripts, no collision and no name tag.

	THE DANCES are Roblox's own three "/e dance" animations (they play in any game).

	SIZE AND ROOM (measured in Studio, 2026-12-08, default R15, 5.3 studs tall): while dancing, a character reaches
	up to 1.7 studs sideways below knee height, 3.1 at hip height and 3.3 at arm height, 2.4 forward (the kick of
	dance 1) and 1.4 back. A spot therefore needs 3.4 studs clear each side from 2 studs up, and whatever stands
	beside it lower than that must stay 1.8 away. Avatars taller than `maxHeight` are scaled down to it, so those
	numbers hold for every avatar.

	PERFORMANCE: one character (about 15 parts and its accessories, no shadows, no collision, no touch) and one
	looping animation per spot; an avatar is loaded only when the number 1 changes. 26 spots in the whole map (since
	2026-12-22 the Champions Walk's eight class podiums show their top 3: 24 there, its MOST ROBUX SPENT podium one, the
	Hercules Hold one). They stream: only the ones near a player are sent to that player's device.
]]

local Players = game:GetService("Players")

local ChampionStatue = {}

export type Options = {
	dance: number?, -- 1, 2 or 3 (neighbouring spots take different ones)
	-- Stands there instead, breathing (Roblox's own R15 idle): the Champions Walk's 2nd and 3rd places (user
	-- 2026-12-22 picked "Top 3 characters": the 1st dances in the middle, the 2nd and 3rd stand on their steps).
	still: boolean?,
	maxHeight: number?, -- default 6.0 studs
	onShown: ((shown: boolean) -> ())?, -- the character appeared (true) or left (false)
}

export type Spot = {
	set: (userId: number?) -> (),
	userId: () -> number?,
}

local DANCES = { 507771019, 507776043, 507777268 } -- /e dance, /e dance2, /e dance3 (R15)
local IDLE = 507766388 -- Roblox's own R15 idle (the Animate script's)
local DEFAULT_MAX_HEIGHT = 6.0
local LOAD_TRIES = 3

-- A player's avatar as an R15 model, or nil when Roblox could not give it.
local function loadAvatar(userId: number): Model?
	for try = 1, LOAD_TRIES do
		local ok, result = pcall(function()
			local description = Players:GetHumanoidDescriptionFromUserId(userId)
			return Players:CreateHumanoidModelFromDescription(description, Enum.HumanoidRigType.R15)
		end)
		if ok and typeof(result) == "Instance" and result:IsA("Model") then
			require(script.Parent.Parent:WaitForChild("Meet"):WaitForChild("FigureTrim")).trim(result)
			return result
		end
		if try < LOAD_TRIES then
			task.wait(2 ^ try)
		else
			warn(string.format("[ChampionStatue] avatar of %d not loaded: %s", userId, tostring(result)))
		end
	end
	return nil
end

-- Makes a loaded avatar a still, harmless figure. Returns its root and humanoid, or nil when it is not a character.
local function prepare(model: Model): (BasePart?, Humanoid?)
	local root = model:FindFirstChild("HumanoidRootPart")
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not (root and root:IsA("BasePart") and humanoid) then
		return nil, nil
	end
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("BaseScript") or d:IsA("ForceField") then
			d:Destroy()
		elseif d:IsA("BasePart") then
			d.Anchored = false
			d.CanCollide = false
			d.CanTouch = false
			d.CanQuery = false
			d.CastShadow = false
			d.Massless = true
		end
	end
	root.Anchored = true
	humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	humanoid.BreakJointsOnDeath = false
	humanoid.RequiresNeck = false
	humanoid.EvaluateStateMachine = false -- (it never walks, jumps or falls: only the animation runs)
	return root, humanoid
end

-- The character standing still, measured from its root's middle: how far down the soles are and how far up the top
-- of the head is. Only once it is in the world: before that its parts are not yet joined up.
local function standing(model: Model, root: BasePart): (number, number)
	local lowest, highest = math.huge, -math.huge
	for _, name in ipairs({ "LeftFoot", "RightFoot", "Head" }) do
		local part = model:FindFirstChild(name)
		if part and part:IsA("BasePart") then
			local y = root.CFrame:PointToObjectSpace(part.Position).Y
			lowest = math.min(lowest, y - part.Size.Y / 2)
			highest = math.max(highest, y + part.Size.Y / 2)
		end
	end
	if lowest == math.huge then
		return root.Size.Y / 2 + 2, root.Size.Y / 2 + 1.5
	end
	return -lowest, highest
end

-- Somewhere nobody sees (high over the map's middle): a new character is joined up and sized here before it steps
-- onto its spot.
local STAGING = CFrame.new(0, 2500, 0)

--[[
	A spot for a board's number 1. `feet` is where the soles go; the character faces the way `feet` looks. Nothing
	shows until set() is given a real player's id.
]]
function ChampionStatue.spot(parent: Instance, name: string, feet: CFrame, options: Options?): Spot
	local opts: Options = options or {}
	local maxHeight = opts.maxHeight or DEFAULT_MAX_HEIGHT
	local danceId = if opts.still then IDLE else DANCES[((opts.dance or 1) - 1) % #DANCES + 1]
	local current: number? = nil
	local figure: Model? = nil
	local token = 0

	local function clear()
		if figure then
			figure:Destroy()
			figure = nil
			if opts.onShown then
				opts.onShown(false)
			end
		end
	end

	local self = {} :: Spot

	function self.userId(): number?
		return current
	end

	function self.set(userId: number?)
		-- (Studio's test players have ids of 0 or less: they have no avatar to load.)
		local wanted = if userId and userId > 0 then userId else nil
		if wanted == current then
			return
		end
		current = wanted
		token += 1
		local mine = token
		if wanted == nil then
			clear()
			return
		end
		task.spawn(function()
			local model = loadAvatar(wanted)
			if mine ~= token or model == nil then
				if model then
					model:Destroy()
				end
				if mine == token then
					clear() -- (the old number 1 does not stay up under a new name)
				end
				return
			end
			local root, humanoid = prepare(model)
			if root == nil or humanoid == nil then
				model:Destroy()
				clear()
				return
			end
			model.Name = name
			model:SetAttribute("ChampionUserId", wanted)
			model.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
			-- (SIZED IN THE WORLD: Studio 2026-12-08, measured before it was parented the avatar's parts were still
			-- apart, the "height" came out several times too big and the character was shrunk to a doll)
			model:PivotTo(STAGING)
			model.Parent = parent
			task.wait(0.2)
			if mine ~= token then
				model:Destroy()
				return
			end
			local down, up = standing(model, root)
			if down + up > maxHeight then
				model:ScaleTo(model:GetScale() * maxHeight / (down + up))
				down, up = standing(model, root)
			end
			-- (the whole character moves, not just its root)
			local target = feet * CFrame.new(0, down, 0)
			clear()
			model:PivotTo(target * root.CFrame:Inverse() * model:GetPivot())
			figure = model
			if opts.onShown then
				opts.onShown(true)
			end
			local animator = humanoid:FindFirstChildOfClass("Animator")
			if animator == nil then
				local made = Instance.new("Animator")
				made.Parent = humanoid
				animator = made
			end
			local animation = Instance.new("Animation")
			animation.Name = "ChampionDance"
			animation.AnimationId = "rbxassetid://" .. danceId
			animation.Parent = model
			local ok, problem = pcall(function()
				local track = (animator :: Animator):LoadAnimation(animation)
				track.Looped = true
				track.Priority = Enum.AnimationPriority.Action
				track:Play(0.2)
			end)
			if not ok then
				warn("[ChampionStatue] " .. name .. ": the dance did not start: " .. tostring(problem))
			end
		end)
	end

	return self
end

return ChampionStatue
