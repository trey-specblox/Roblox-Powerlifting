--!strict
--[[
	ChampionsWalk
	Server / World

	The Champions Walk on the plaza (campus stage 4a, 2026-12-03, GAME_DESIGN 44.6; user: "We need a leaderboard for
	every weight class, and a top 3 podium of the users characters, for each weightclass ... the path has the
	leaderboards and statues"). StarterGymBuilder calls build() after the Community Center. In
	Workspace.ChampionsWalk, from CampusConfig.ChampionsWalk and the CampusWalk_01 model:

	  - the MOST ROBUX SPENT station in the middle of the entrance (one podium, one person, its board behind it),
	    facing the people arriving (no bronze sculptures: user "remove the bronze statues")
	  - 8 stations, one per weight class (WeightClassConfig), 4 a side, light to heavy from the ring to the door: a
	    stepped top-3 podium beside the walk, facing it, and the class's board behind it (one screen, the Community
	    Center's own style: the class as its header)
	  - over every board (all 9) a loaded barbell floating, slowly turning and bobbing (client PodiumFloatSpin, the
	    PodiumFloat tag), with gold sparkles along the bar, rising embers and a warm glow (user 2026-12-03: "Make the
	    barbell float, and give it vfx"); over the MOST ROBUX SPENT board it is a big golden Robux symbol that
	    shoots little Robux instead (user 2026-12-08; floatRobux, RobuxSymbolEffect)
	  - on each podium's three tops a champion's trophy (gold, silver, bronze) while nobody holds the place; the saved
	    class leaderboards (ChampionsWalkBoards, 2026-12-22) fill the boards (setBoard) and put the class's top 3
	    there as their own characters (setPodium: the 1st dancing, the 2nd and 3rd standing)
	  - hidden collision for all of it.
	Visual only: no game state. Returns a summary for the Output.

	PERFORMANCE: per barbell 5 parts with no collision, touch, query or shadow, two emitters (about 14 + 5 particles a
	second) and one light (no shadows): 9 lights, about 220 particles at once; each screen moves them only within
	CampusConfig.ChampionsWalk.barbell.range.
]]

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local CampusConfig = require(ConfigFolder:WaitForChild("CampusConfig"))
local WeightClassConfig = require(ConfigFolder:WaitForChild("WeightClassConfig"))
local RoomProps = require(script.Parent:WaitForChild("RoomProps"))
local StyledScreen = require(script.Parent:WaitForChild("StyledScreen")) -- (faceToward)
local LeaderboardScreen = require(script.Parent:WaitForChild("LeaderboardScreen"))
local MeetBannerArt = require(script.Parent:WaitForChild("MeetBannerArt"))
local PicturePanel = require(script.Parent:WaitForChild("PicturePanel"))
local RobuxSymbolEffect = require(script.Parent:WaitForChild("RobuxSymbolEffect"))
local ChampionStatue = require(script.Parent:WaitForChild("ChampionStatue"))
local Trophies = require(script.Parent.Parent:WaitForChild("Meet"):WaitForChild("Trophies"))

local ChampionsWalk = {}

local FLOAT_TAG = "PodiumFloat" -- (PodiumFloat.Tag: the client's PodiumFloatSpin bobs and turns what has it)
local SPARKLES = "rbxasset://textures/particles/sparkles_main.dds"
local EMBERS = "rbxasset://textures/particles/fire_sparks_main.dds"

local blocks = 0
-- Each board's number 1 spot, by the board's header ("MOST ROBUX SPENT", "59 KG", ...): setChampion().
local champions: { [string]: ChampionStatue.Spot } = {}
-- Each class board's 2nd and 3rd spots (setPodium), its drawn screen (setBoard), and the last of both asked for, so
-- the saved leaderboards (ChampionsWalkBoards) may send them before or after the walk is built.
local runnersUp: { [string]: { ChampionStatue.Spot } } = {}
local boardViews: { [string]: LeaderboardScreen.Handle } = {}
local wanted: { [string]: { rows: { LeaderboardScreen.Row }?, footer: string?, warn: boolean?, podium: { number }? } } = {}

local function block(parent: Instance, name: string, cf: CFrame, size: Vector3, round: boolean?)
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.Transparency = 1
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	if round then
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(size.Y, size.X, size.X)
		part.CFrame = cf * CFrame.Angles(0, 0, math.pi / 2)
	else
		part.Size = size
		part.CFrame = cf
	end
	part.Parent = parent
	blocks += 1
end

-- A copy of `item` with its pivot (its bounds' bottom middle) at `at`, its front facing `face` (flat).
local function placeItem(parent: Instance, item: string, at: Vector3, face: Vector3): (Model?, CFrame)
	local cf = CFrame.lookAt(at, at + face)
	local copy = RoomProps.propCopy(item, 1)
	if copy then
		copy:PivotTo(cf)
		copy.Parent = parent
	end
	return copy, cf
end

-- A champion's trophy standing on `top` (a point), facing `face`.
local function trophyOn(parent: Instance, kind: number, top: Vector3, face: Vector3, fit: number): Model?
	local model = Trophies.copy(kind)
	if model == nil then
		return nil
	end
	model.Name = "PodiumTrophy"
	for _, part in ipairs(model:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part.Massless = true
		end
	end
	local _, size = model:GetBoundingBox()
	local biggest = math.max(size.X, size.Y, size.Z)
	if biggest > 0 then
		model:ScaleTo(model:GetScale() * fit / biggest)
	end
	local box, fitted = model:GetBoundingBox()
	model.WorldPivot = CFrame.new(box.Position)
	local at = top + Vector3.new(0, fitted.Y / 2 + 0.02, 0)
	model:PivotTo(CFrame.lookAt(at, at + face)) -- (like every prop, a trophy's front is its -Z: it faces the walk)
	model.Parent = parent
	return model
end

--[[
	A board's number 1 spot on its podium's first place (ChampionStatue): the player's own character, dancing, in
	place of the gold trophy, which comes back whenever nobody is shown.
]]
local function championSpot(parent: Instance, key: string, feet: CFrame, dance: number, trophy: Model?)
	champions[key] = ChampionStatue.spot(parent, "Champion", feet, {
		dance = dance,
		maxHeight = CampusConfig.ChampionsWalk.championHeight,
		onShown = function(shown: boolean)
			if trophy then
				trophy.Parent = if shown then nil else parent
			end
		end,
	})
end

-- The loaded barbell floating over the board at `boardCf` (its foot), along the board, with its shine. `phase` puts the
-- boards' bobbing out of step.
local function floatBarbell(parent: Instance, boardCf: CFrame, phase: number): Model?
	local cfg = CampusConfig.ChampionsWalk.barbell
	local barbell = RoomProps.propCopy("FloatBarbell", 1)
	if barbell == nil then
		return nil
	end
	barbell.Name = "FloatingBarbell"
	-- (ONE WHOLE, user 2026-12-07 "Barbells are scattered, fix that": the map streams parts in a few at a time, and each
	-- screen turns the barbell itself (PodiumFloatSpin). A piece that arrived after the turning had begun kept the
	-- angle it arrived at, so the plates and collars hung off the bar by up to a stud. Atomic sends the five pieces
	-- together, so they are always turned as one)
	barbell.ModelStreamingMode = Enum.ModelStreamingMode.Atomic
	barbell:PivotTo(boardCf * CFrame.new(0, cfg.lift, 0))
	local bar: BasePart? = nil
	for _, part in ipairs(barbell:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CastShadow = false
			part.Massless = true
			if part.Name == "FloatBarbell_Bar" then
				bar = part
			end
		end
	end
	-- It turns round its middle.
	local box = barbell:GetBoundingBox()
	barbell.WorldPivot = box
	if bar then
		-- Gold sparkles all along the bar (a box the bar's size: the emitter is on the bar itself).
		local sparkles = Instance.new("ParticleEmitter")
		sparkles.Name = "Sparkles"
		sparkles.Texture = SPARKLES
		sparkles.Color = ColorSequence.new(Color3.fromRGB(255, 240, 170), Color3.fromRGB(255, 190, 60))
		sparkles.LightEmission = 1
		sparkles.LightInfluence = 0
		sparkles.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.1), NumberSequenceKeypoint.new(1, 0) })
		sparkles.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
		sparkles.Lifetime = NumberRange.new(0.8, 1.4)
		sparkles.Rate = 14 -- (Studio 2026-12-03: 10 at 0.7 hardly showed from the walk)
		sparkles.Speed = NumberRange.new(0.3, 1.0)
		sparkles.SpreadAngle = Vector2.new(180, 180)
		sparkles.Rotation = NumberRange.new(0, 360)
		sparkles.RotSpeed = NumberRange.new(-90, 90)
		sparkles.Shape = Enum.ParticleEmitterShape.Box
		sparkles.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		sparkles.Parent = bar
		-- Warm embers drifting up from under it.
		local embers = Instance.new("ParticleEmitter")
		embers.Name = "Embers"
		embers.Texture = EMBERS
		embers.Color = ColorSequence.new(Color3.fromRGB(255, 214, 120), Color3.fromRGB(255, 140, 40))
		embers.LightEmission = 1
		embers.LightInfluence = 0
		embers.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 0) })
		embers.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1) })
		embers.Lifetime = NumberRange.new(1.4, 2.2)
		embers.Rate = 5
		embers.Speed = NumberRange.new(0.6, 1.2)
		embers.EmissionDirection = Enum.NormalId.Top
		embers.SpreadAngle = Vector2.new(25, 25)
		embers.Acceleration = Vector3.new(0, 0.6, 0)
		embers.Shape = Enum.ParticleEmitterShape.Box
		embers.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
		embers.Parent = bar
		local glow = Instance.new("PointLight")
		glow.Name = "Glow"
		glow.Color = Color3.fromRGB(255, 210, 130)
		glow.Brightness = 1.2
		glow.Range = 10
		glow.Shadows = false
		glow.Parent = bar
	end
	barbell:SetAttribute("BaseCFrame", box)
	barbell:SetAttribute("FloatTurn", cfg.turn)
	barbell:SetAttribute("FloatBob", cfg.bob)
	barbell:SetAttribute("FloatRange", cfg.range)
	barbell:SetAttribute("FloatPhase", phase)
	CollectionService:AddTag(barbell, FLOAT_TAG)
	barbell.Parent = parent
	return barbell
end

-- The big golden Robux symbol floating over the MOST ROBUX SPENT board in the barbell's place, shooting little Robux
-- (RobuxSymbolEffect). Nil when its model has not loaded: the caller floats the barbell there instead.
local function floatRobux(parent: Instance, boardCf: CFrame): Model?
	local cfg = CampusConfig.ChampionsWalk.robux
	local symbol = RoomProps.propCopy("RobuxSymbol", 1)
	if symbol == nil then
		return nil
	end
	symbol.Name = "FloatingRobux"
	symbol.ModelStreamingMode = Enum.ModelStreamingMode.Atomic -- (one whole, like the barbells)
	symbol:PivotTo(boardCf * CFrame.new(0, cfg.lift, 0))
	RobuxSymbolEffect.dress(symbol, cfg)
	-- It turns round its middle, like a coin on its edge.
	local box = symbol:GetBoundingBox()
	symbol.WorldPivot = box
	symbol:SetAttribute("BaseCFrame", box)
	symbol:SetAttribute("FloatTurn", cfg.turn)
	symbol:SetAttribute("FloatBob", cfg.bob)
	symbol:SetAttribute("FloatRange", cfg.range)
	symbol:SetAttribute("FloatPhase", 0)
	CollectionService:AddTag(symbol, FLOAT_TAG)
	symbol.Parent = parent
	return symbol
end

-- The backs of the boards face the ring (and most of the island) and were bare black panels (overnight play test
-- 2026-12-29): each carries one of the meets' badges, Local to Nationals in turn.
local BACK_LEVELS: { MeetBannerArt.MeetKey } = { "Local", "Regional", "State", "Nationals" }
local function boardBack(parent: Instance, boardCf: CFrame, index: number)
	local art = MeetBannerArt.art(BACK_LEVELS[index % #BACK_LEVELS + 1])
	PicturePanel.hang(parent, {
		name = "BoardBackPicture", at = boardCf * CFrame.new(0, 8.15, 0.42) * CFrame.Angles(0, math.pi, 0),
		width = 8.2, height = 10.8, image = art.badge, back = art.bg, fit = true, far = 260,
	})
end

--[[
	A board's screen until the saved-leaderboards job fills it: the game's one leaderboard look (LeaderboardScreen; user
	2026-12-07 on the Hercules Hold board: "Yes, looks good, Do the same thing for every Leaderboard") with its heading,
	what it will list (`lines[1]`) and "coming soon" (`lines[2]`), every place an open spot. These boards wore the
	Community Centre's own cream sign style until then.
]]
local function boardScreen(screen: BasePart, face: Enum.NormalId, header: string, lines: { string })
	local what = string.gsub(lines[1] or "", ":%s*$", "")
	boardViews[header] = LeaderboardScreen.build(screen, face, {
		title = header,
		subtitle = string.upper(what),
		footer = string.upper(lines[2] or ""),
		rows = 10,
		mark = "star",
	})
end

function ChampionsWalk.build(): string
	local cfg = CampusConfig.ChampionsWalk
	local existing = Workspace:FindFirstChild("ChampionsWalk")
	if existing then
		existing:Destroy()
	end
	blocks = 0
	local folder = Instance.new("Folder")
	folder.Name = "ChampionsWalk"
	local solid = Instance.new("Folder")
	solid.Name = "HiddenBlocks"
	solid.Parent = folder
	local placed, missing = 0, {}
	local function note(model: Model?, item: string)
		if model then
			placed += 1
		else
			table.insert(missing, item)
		end
	end

	-- The middle of the entrance: the MOST ROBUX SPENT station facing the people arriving from the ring (north, +Z):
	-- one podium (one person) and its board behind it.
	local north = Vector3.new(0, 0, 1)
	local c = cfg.centre
	local single, scf0 = placeItem(folder, "SinglePodium", c.podium, north)
	note(single, "SinglePodium")
	block(solid, "SinglePodiumBase", scf0 * CFrame.new(0, 0.15, 0), Vector3.new(4.8, 0.3, 4.8))
	block(solid, "SinglePodiumStep", scf0 * CFrame.new(0, c.top / 2, 0), Vector3.new(3.4, c.top, 3.4))
	local ctrophy = trophyOn(folder, 1, (scf0 * CFrame.new(0, c.top, 0)).Position, north, cfg.trophyFit)
	championSpot(folder, c.header, scf0 * CFrame.new(0, c.top, 0), 1, ctrophy)
	local cboard, ccf = placeItem(folder, "ClassBoard", c.board, north)
	note(cboard, "ClassBoard")
	block(solid, "BoardPostA", ccf * CFrame.new(4.7, 7, 0), Vector3.new(1, 14, 1))
	block(solid, "BoardPostB", ccf * CFrame.new(-4.7, 7, 0), Vector3.new(1, 14, 1))
	block(solid, "BoardPanel", ccf * CFrame.new(0, 8.15, 0), Vector3.new(8.4, 11.3, 0.6))
	local boards = 0
	local cscreen = cboard and cboard:FindFirstChild("ClassBoard_Screen", true)
	if cboard then
		LeaderboardScreen.dressBoard(cboard)
	end
	if cscreen and cscreen:IsA("BasePart") then
		boardScreen(cscreen, StyledScreen.faceToward(cscreen, north), c.header, c.lines)
		boards += 1
	end
	boardBack(folder, ccf, 3)
	note(floatRobux(folder, ccf) or floatBarbell(folder, ccf, 0), "FloatBarbell")

	-- The stations: the classes light to heavy, the left side (x < 0) first, from the ring to the door.
	local classes = WeightClassConfig.Classes
	local screens = boards
	for index, class in ipairs(classes) do
		local side = if index <= #cfg.stationZ then -1 else 1
		local z = cfg.stationZ[(index - 1) % #cfg.stationZ + 1]
		if z == nil then
			break
		end
		local toWalk = Vector3.new(-side, 0, 0)
		local podium, pcf = placeItem(folder, "ChampPodium", Vector3.new(side * cfg.podiumX, cfg.ground, z), toWalk)
		note(podium, "ChampPodium")
		block(solid, "PodiumBase", pcf * CFrame.new(0, 0.125, 0), Vector3.new(10.6, 0.25, 3.8))
		for place, top in ipairs(cfg.tops) do
			-- (Blender's +x is the model's -X once imported: the 2nd place, at Blender x -3.4, is at local X +3.4)
			local local_ = Vector3.new(-top.x, 0, 0)
			block(solid, "PodiumStep", pcf * CFrame.new(local_ + Vector3.new(0, top.h / 2, 0)), Vector3.new(3, top.h, 3))
			if place == 1 then
				local topCf = pcf * CFrame.new(local_ + Vector3.new(0, top.h, 0))
				local trophy = trophyOn(folder, place, topCf.Position, toWalk, cfg.trophyFit)
				-- (a little toward the walk: clear of the 2nd and 3rd, set back on their steps: CampusConfig runnerUp)
				championSpot(folder, string.upper(class.label), topCf * CFrame.new(0, 0, -cfg.championForward),
					index % 3 + 1, trophy)
			else
				-- (ROOM FOR THE DANCER, user 2026-12-08: "they might need space in between the podium": the 2nd and 3rd
				-- trophies are smaller and stand at the outer end of their steps, so the dancing number 1's arms, which
				-- reach 3.3 studs sideways from hip height up, pass over them with room to spare: ChampionStatue)
				local out = -math.sign(top.x) * cfg.sideTrophy.out
				local trophy = trophyOn(folder, place, (pcf * CFrame.new(local_ + Vector3.new(out, top.h, 0))).Position,
					toWalk, cfg.sideTrophy.fit)
				-- The 2nd and 3rd lifters' own characters, standing (user 2026-12-22: "Top 3 characters"), at the outer
				-- end of their steps and a little smaller, clear of the dancing number 1's arms; the trophy while nobody
				-- holds the place.
				local key = string.upper(class.label)
				local list = runnersUp[key] or {}
				runnersUp[key] = list
				local standOut = -math.sign(top.x) * cfg.runnerUp.out
				list[place - 1] = ChampionStatue.spot(folder, if place == 2 then "Second" else "Third",
					pcf * CFrame.new(local_ + Vector3.new(standOut, top.h, cfg.runnerUp.back)), {
						still = true,
						maxHeight = cfg.runnerUp.height,
						onShown = function(shown: boolean)
							if trophy then
								trophy.Parent = if shown then nil else folder
							end
						end,
					})
			end
		end
		local board, bcf = placeItem(folder, "ClassBoard", Vector3.new(side * cfg.boardX, cfg.ground, z), toWalk)
		note(board, "ClassBoard")
		block(solid, "BoardPostA", bcf * CFrame.new(4.7, 7, 0), Vector3.new(1, 14, 1))
		block(solid, "BoardPostB", bcf * CFrame.new(-4.7, 7, 0), Vector3.new(1, 14, 1))
		block(solid, "BoardPanel", bcf * CFrame.new(0, 8.15, 0), Vector3.new(8.4, 11.3, 0.6))
		local screen = board and board:FindFirstChild("ClassBoard_Screen", true)
		if board then
			LeaderboardScreen.dressBoard(board)
		end
		if screen and screen:IsA("BasePart") then
			boardScreen(screen, StyledScreen.faceToward(screen, toWalk), string.upper(class.label), cfg.comingSoon)
			screens += 1
		end
		boardBack(folder, bcf, index)
		note(floatBarbell(folder, bcf, index * 0.7), "FloatBarbell")
	end

	folder.Parent = Workspace

	-- What the saved leaderboards already sent (ChampionsWalkBoards may be first).
	for header, want in pairs(wanted) do
		local view = boardViews[header]
		if view and want.rows then
			view.setRows(want.rows)
		end
		if view and want.footer then
			view.setFooter(want.footer, want.warn)
		end
		if want.podium then
			ChampionsWalk.setPodium(header, want.podium)
		end
	end

	-- STUDIO TEST SWITCH (never in the live game): Workspace attribute ChampionPreviewUserId = a player's id puts that
	-- player on every podium, so the walk can be looked at before the class rankings are saved; 0 takes them off.
	if RunService:IsStudio() then
		local function preview()
			local id = Workspace:GetAttribute("ChampionPreviewUserId")
			for _, spot in pairs(champions) do
				spot.set(if typeof(id) == "number" then id else nil)
			end
		end
		Workspace:GetAttributeChangedSignal("ChampionPreviewUserId"):Connect(preview)
		preview()
	end
	return string.format("%d pieces placed%s, %d boards, %d hidden blocks", placed,
		if #missing > 0 then " (NOT LOADED: " .. table.concat(missing, ", ") .. ")" else "", screens, blocks)
end

--[[
	Shows `userId` (a real player's id; nil or 0 for nobody) as the dancing number 1 of the board whose header is
	`board` ("MOST ROBUX SPENT", "59 KG", ...). For the saved-leaderboards job: call it with the first entry each time
	a class's ranking changes. Returns false when there is no such board.
]]
function ChampionsWalk.setChampion(board: string, userId: number?): boolean
	local spot = champions[board]
	if spot == nil then
		return false
	end
	spot.set(userId)
	return true
end

--[[
	THE SAVED CLASS LEADERBOARDS (ChampionsWalkBoards, user 2026-12-22): the board whose header is `board` ("59 KG", ...)
	lists `rows` (top 10, best first), with `footer` under it (`warn`: in red, Studio's test note). Kept and applied
	again whenever the walk is (re)built.
]]
function ChampionsWalk.setBoard(board: string, rows: { LeaderboardScreen.Row }, footer: string?, warn: boolean?)
	local want = wanted[board] or {}
	wanted[board] = want
	want.rows = rows
	want.footer = footer or want.footer
	want.warn = if footer then warn else want.warn
	local view = boardViews[board]
	if view then
		view.setRows(rows)
		if footer then
			view.setFooter(footer, warn)
		end
	end
end

-- Puts the class's top three (`userIds`, best first; fewer when fewer have lifted) on its podium: the 1st dancing, the
-- 2nd and 3rd standing. A place nobody holds shows its trophy.
function ChampionsWalk.setPodium(board: string, userIds: { number })
	local want = wanted[board] or {}
	wanted[board] = want
	want.podium = userIds
	local first = champions[board]
	if first then
		first.set(userIds[1])
	end
	for index, spot in ipairs(runnersUp[board] or {}) do
		spot.set(userIds[index + 1])
	end
end

return ChampionsWalk
