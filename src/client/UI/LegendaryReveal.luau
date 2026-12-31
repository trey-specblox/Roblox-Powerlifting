--!strict
--[[
	LegendaryReveal
	Client / UI

	What happens when a crate holds a LEGENDARY (GAME_DESIGN §40.3; user 2026-11-19 and 2026-12-23), in place of the reel:

		THE SCENE   its set's own cutscene (SCENES: World/LavaForge, and World/SantaFactory for a season crate's own things,
		            its plates and bars too: `Prize`). While it plays the piece is put on for real, on the server.
		THROWN OUT  back in the gym your crate bursts and throws your lifter out, wearing it (UI/CrateBurst).
		THE MOMENT  a MYTHIC only (user 2026-12-30: "give players emotion on unlocking insane stuff like mythics"): they flex
		            and the word slams in, with how rare it was (UI/BigMoment).
		THE UNLOCK  the camera swings slowly round your lifter wearing it, and a card at the side says what
		            it is, what it gives and how much of its set you have.

	The first Legendary is never skippable (one you already have is skipped with SKIP SPIN: CrateOpening). replay() plays the scene
	again for a piece you own, from the INVENTORY. The caller (CrateOpening) has the player standing still and the menus and
	prompts away; this turns every other screen off too, and back on. The camera and screens always come back.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ConfigFolder = Shared:WaitForChild("Config")
local GearStatsConfig = require(ConfigFolder:WaitForChild("GearStatsConfig"))
local GearSkinConfig = require(ConfigFolder:WaitForChild("GearSkinConfig"))
local ShopConfig = require(ConfigFolder:WaitForChild("ShopConfig"))
local WornGearConfig = require(ConfigFolder:WaitForChild("WornGearConfig"))
local EconomyFolder = Shared:WaitForChild("Economy")
local GearStats = require(EconomyFolder:WaitForChild("GearStats"))
local GearRemotes = require(EconomyFolder:WaitForChild("GearRemotes"))
local ClothesRemotes = require(EconomyFolder:WaitForChild("ClothesRemotes"))
local SceneFigure = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("SceneFigure"))
local LavaForge = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("LavaForge"))
local SantaFactory = require(script.Parent.Parent:WaitForChild("World"):WaitForChild("SantaFactory"))
local PlateDesignConfig = require(ConfigFolder:WaitForChild("PlateDesignConfig"))
local InventoryRemotes = require(EconomyFolder:WaitForChild("InventoryRemotes"))
local CrateBurst = require(script.Parent:WaitForChild("CrateBurst"))
local LifterSwing = require(script.Parent:WaitForChild("LifterSwing"))
local BigMoment = require(script.Parent:WaitForChild("BigMoment"))
local UIStyle = require(script.Parent:WaitForChild("UIStyle"))
local UIMotion = require(script.Parent:WaitForChild("UIMotion"))
local C = UIStyle.Colours
local SIZES = UIStyle.TextSizes

local LegendaryReveal = {}

-- The card's design size, and the space it keeps from the screen's edge.
local CARD_W, CARD_H, EDGE = 330, 364, 24
local PICTURE_H = 150
local DESIGN_H = 262 + PICTURE_H -- (plates, a bar, gear outside a set: a picture, a name, a rarity and one line)

local READY_SECONDS = 3

local player = Players.LocalPlayer

-- What was won: a piece of gear, a season crate's own thing (`design`), or both.
export type Prize = { pieceId: string?, piece: GearStats.Piece?, design: PlateDesignConfig.Design?,
	-- the season crate it came out of, for how rare it was
	from: PlateDesignConfig.Crate? }

-- The scenes, by the name a set gives (GearStatsConfig.Sets `scene`).
type Scene = {
	ready: () -> boolean,
	fetch: () -> (),
	-- (yields; returns what fades its last light away)
	play: (character: Model, prize: Prize, dressed: () -> Model?, started: () -> (), from: Color3?) -> () -> (),
	wears: (character: Model, prize: Prize) -> boolean,
}
local SCENES: { [string]: Scene } = {
	LavaForge = {
		ready = LavaForge.ready,
		fetch = LavaForge.fetch,
		play = function(character, prize, dressed, started, from)
			return LavaForge.play(character, (prize.piece :: GearStats.Piece).slot, dressed, started, from)
		end,
		wears = function(character, prize)
			return LavaForge.wears(character, (prize.piece :: GearStats.Piece).slot)
		end,
	},
	SantaFactory = SantaFactory :: any,
}

local function setOf(prize: Prize): GearStatsConfig.Set?
	return if prize.piece and prize.piece.rarity == "Legendary" then GearStats.setOf(prize.piece.look) else nil
end

local function sceneOf(prize: Prize): Scene?
	local set = setOf(prize)
	local own = prize.design or (if prize.piece then PlateDesignConfig.ofGear(prize.piece.look) else nil)
	return SCENES[if set and set.scene then set.scene elseif own then "SantaFactory" else ""]
end

-- Whether this piece gets the unlock instead of the reel.
function LegendaryReveal.isFor(piece: GearStats.Piece): boolean
	return piece.rarity == "Legendary" and sceneOf({ piece = piece }) ~= nil
end

-- The colour of its light and its card.
function LegendaryReveal.colourOf(prize: Prize): Color3
	local set = setOf(prize)
	return if set then set.colour elseif prize.design then prize.design.colour else C.yellow
end

-- Its scene's own sounds for the crate, before and after it (UI/CrateBurst), or nil for the usual ones.
function LegendaryReveal.crateTracks(prize: Prize): { In: string, Out: string }?
	return if sceneOf(prize) == SCENES.SantaFactory then SantaFactory.crateTracks() else nil
end

-- Every other screen off; returns what puts them back.
local function screensAway(keep: { [string]: boolean }): () -> ()
	local hidden: { ScreenGui } = {}
	for _, gui in ipairs(player:WaitForChild("PlayerGui"):GetChildren()) do
		if gui:IsA("ScreenGui") and gui.Enabled and not keep[gui.Name] then
			gui.Enabled = false
			table.insert(hidden, gui)
		end
	end
	return function()
		for _, gui in ipairs(hidden) do
			gui.Enabled = true
		end
	end
end

-- The scene for `prize`; returns what fades its last light away, or nil when it can't play here.
local function scene(prize: Prize, started: () -> (), from: Color3?): (() -> ())?
	local character = player.Character
	local own = sceneOf(prize)
	-- (just joined, its figures may still be on their way: a moment, never a long black screen. 14 s of it, Studio 2026-12-28)
	local readyBy = os.clock() + READY_SECONDS
	while own ~= nil and not own.ready() and os.clock() < readyBy do
		task.wait(0.1)
	end
	if character == nil or own == nil or not own.ready() then
		started()
		return nil
	end
	local ok, fade = pcall(own.play, character, prize, function(): Model?
		local now = player.Character
		return if now and own.wears(now, prize) then now else nil
	end, started, from)
	if not ok then
		warn("[LegendaryReveal] " .. tostring(fade))
		return nil
	end
	return fade
end

local function slotLabel(id: string): string
	for _, slot in ipairs(WornGearConfig.Slots) do
		if slot.id == id then
			return string.upper(slot.label)
		end
	end
	return string.upper(id)
end

-- The card. `view` = the player's gear as the server answered; `problem` = why it isn't on, or nil. Yields until CONTINUE.
-- Plates, a bar or gear outside a set: only what it is, its rarity and one line about it (user 2026-12-30: "we dont need this
-- whole description, just show what it is and the rarity, and a description"), on a smaller card.
local function card(prize: Prize, view: GearRemotes.GearView?, problem: string?)
	local piece, set, design = prize.piece, setOf(prize), prize.design
	local colour = LegendaryReveal.colourOf(prize)
	local gui = Instance.new("ScreenGui")
	gui.Name, gui.ResetOnSpawn, gui.IgnoreGuiInset, gui.DisplayOrder = "LegendaryReveal", false, true, 58
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = player:WaitForChild("PlayerGui")
	local panel = Instance.new("Frame")
	panel.Name = "Card"
	panel.AnchorPoint = Vector2.new(1, 0.5)
	panel.Position = UDim2.new(1, -EDGE, 0.5, 0)
	-- (a phone's words are bigger next to the card: its three lines of stats need more room, and the rest moves down)
	local view2 = if Workspace.CurrentCamera then Workspace.CurrentCamera.ViewportSize else Vector2.new(1280, 720)
	local more = if view2.Y < 520 then 44 else 0
	local tall = (if design then DESIGN_H else CARD_H) + more
	panel.Size = UDim2.fromOffset(CARD_W, tall)
	panel.BackgroundColor3 = C.navyDeep
	panel.BackgroundTransparency = 0.12
	panel.BorderSizePixel = 0
	panel.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 14)
	corner.Parent = panel
	UIStyle.stroke(panel, colour, 3, 0)
	local size = Instance.new("UIScale")
	-- (never past a third of the screen: the lifter is in the middle)
	size.Scale = math.clamp(math.min((view2.Y - 40) / tall, (view2.X * 0.36 - EDGE) / CARD_W), 0.5, 1.35)
	size.Parent = panel

	local function line(name: string, y: number, height: number, text: string, colour: Color3, textSize: number, heading: boolean): TextLabel
		local label = UIStyle.text(panel, name, UDim2.fromOffset(18, y), UDim2.new(1, -36, 0, height), textSize, colour,
			if heading then UIStyle.heading() else nil)
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.TextWrapped = true
		label.Text = text
		return label
	end
	local look = if piece then ShopConfig.find(piece.look) else nil
	line("Unlocked", 16, 24, "YOU UNLOCKED", C.white, SIZES.small, true)
	-- (user 2026-12-30: "the fresh baked plates put a visual": what they got, big, over its name)
	local down = 0
	if design then
		down = PICTURE_H
		local picture = Instance.new("ImageLabel")
		picture.Name, picture.BackgroundTransparency, picture.ScaleType = "Picture", 1, Enum.ScaleType.Fit
		picture.Image = PlateDesignConfig.pictureOf(design) or ""
		picture.AnchorPoint, picture.Position, picture.Size = Vector2.new(0.5, 0), UDim2.new(0.5, 0, 0, 44), UDim2.fromOffset(230, PICTURE_H - 8)
		picture.Parent = panel
	end
	line("Name", 40 + down, 44, if design then PlateDesignConfig.fullName(design) elseif look then string.upper(look.name) else "", colour, SIZES.heading, true)
	local rarity = GearStats.rarity("Legendary")
	local section = if design then PlateDesignConfig.sectionOf(design.id) else nil
	line("Rarity", 84 + down, 26, if section then section.name else "LEGENDARY",
		if section then section.colour elseif rarity then rarity.colour else C.yellow, SIZES.body, true)
	if design then
		line("Blurb", 122 + down, 48 + more, design.blurb, C.white, SIZES.small, false)
	elseif piece then
		line("Stats", 116, 44 + more, table.concat({ GearStats.pieceText(piece) }, "\n"), C.yellow, SIZES.small, false)
	end

	-- Its set: one box a piece, lit when you have it.
	local owned: { [string]: boolean } = if piece then { [piece.slot] = true } else {}
	local worn: { [string]: string } = {}
	if view then
		for id, one in pairs(view.pieces) do
			local item = ShopConfig.find(one.look)
			if set and item and item.set == set.id then
				owned[one.slot] = true
			end
			if view.wearingPieces[one.slot] == id then
				worn[one.slot] = one.look
			end
		end
	end
	local count = 0
	local gap = 8
	local slots = if set then set.slots else {}
	local width = (CARD_W - 36 - gap * (#slots - 1)) / math.max(#slots, 1)
	for i, slot in ipairs(slots) do
		local have = owned[slot] == true
		count += if have then 1 else 0
		local box = UIStyle.frame(panel, "Piece_" .. slot, UDim2.fromOffset(18 + (i - 1) * (width + gap), 200 + more), UDim2.fromOffset(width, 34),
			if have then colour else C.empty)
		local round = Instance.new("UICorner")
		round.CornerRadius = UDim.new(0, 6)
		round.Parent = box
		local label = UIStyle.text(box, "Label", UDim2.fromOffset(2, 0), UDim2.new(1, -4, 1, 0), SIZES.small, if have then C.ink else C.muted,
			UIStyle.heading())
		label.TextXAlignment = Enum.TextXAlignment.Center
		label.TextWrapped = true
		label.TextScaled = true
		local limit = Instance.new("UITextSizeConstraint")
		limit.MaxTextSize = 13
		limit.Parent = label
		label.Text = slotLabel(slot)
	end
	if set then
		line("Set", 172 + more, 24, string.format("%s  %d / %d", set.name, count, #slots), C.white, SIZES.small, true)
		local full = GearStats.fullSet(worn) == set
		line("Bonus", 240 + more, 40, if full then string.format("FULL SET ON: +%s technique on every lift!", GearStats.shown(set.technique))
			else string.format("Wear all %d: +%s technique on every lift.", #slots, GearStats.shown(set.technique)), if full then C.yellow else C.muted, SIZES.small, false)
	end
	if problem then
		line("Note", (if design then 172 + down else 280) + more, 20, problem, C.yellow, SIZES.small, false)
	end
	local done = false
	local button = UIStyle.button(panel, "Continue", "CONTINUE", UDim2.fromOffset(65, tall - 62), UDim2.fromOffset(CARD_W - 130, 46), "primary",
		function()
			done = true
		end)
	UIMotion.hover(button)
	UIMotion.pop(panel, 0.1, 0.7)
	local sound = Instance.new("Sound")
	sound.SoundId, sound.Volume, sound.Parent = GearStatsConfig.Sounds.Big, 0.8, gui
	sound:Play()
	UIMotion.sparkle(panel, UDim2.new(0.5, 0, 0, 60), 5, colour)
	while not done and gui.Parent do
		task.wait(0.05)
	end
	gui:Destroy()
end

-- A MYTHIC's moment, on the camera that is already going round them. Yields until it is over.
local function mythicMoment(prize: Prize)
	local design = prize.design or (if prize.piece then PlateDesignConfig.ofGear(prize.piece.look) else nil)
	local section = if design then PlateDesignConfig.sectionOf(design.id) else nil
	if design == nil or section == nil then
		return
	end
	local name = PlateDesignConfig.fullName(design)
	local from = prize.from
	if from then
		for _, entry in ipairs(from.designs) do
			if entry.id == design.id then
				name ..= ".  1 IN " .. math.round(1 / entry.odds)
			end
		end
	end
	BigMoment.play({ style = "Mythic", word = section.name, colour = section.colour, name = name, ownCamera = true })
end

--[[
	The whole unlock of `prize` (already saved by the server). `cover` = the light filling the screen now, taken
	away once something is behind it. `crate` = the crate that pulled them in, still theirs to be thrown out of. Yields until
	CONTINUE.
]]
function LegendaryReveal.play(prize: Prize, cover: () -> (), crate: CrateBurst.Crate?)
	local own = sceneOf(prize)
	if own == nil then
		return
	end
	local set = setOf(prize)
	local back = screensAway({ CrateOpening = true, LavaForge = true, SantaFactory = true })
	local release: (() -> ())? = nil
	local ok, problem = pcall(function()
		-- Put on for real while the scene plays, with the gear toggle on so it shows.
		local answered = false
		local note: string? = nil
		local view: GearRemotes.GearView? = nil
		local function wear()
			task.spawn(function()
				local worked, done, message, now = pcall(function(): (boolean, string, GearRemotes.GearView?)
					local pieceId = prize.pieceId
					if pieceId == nil then
						-- (plates or a bar: on the player's own bar from now on)
						local onBar = prize.design ~= nil and InventoryRemotes.waitForClient(ReplicatedStorage).wearPlates:InvokeServer(prize.design.id)
						return onBar and true or false, "", nil
					end
					local clothes = ClothesRemotes.waitForClient(ReplicatedStorage)
					local wearing = clothes.get:InvokeServer()
					if wearing and wearing.gearOn == false then
						clothes.gear:InvokeServer(true)
						task.wait(0.6)
					end
					local gear = GearRemotes.waitForClient(ReplicatedStorage)
					local isOn, said, after = gear.setPiece:InvokeServer(pieceId)
					if not isOn then -- (too soon after another request: once more)
						task.wait(1.2)
						isOn, said, after = gear.setPiece:InvokeServer(pieceId)
					end
					return isOn, said, after
				end)
				view = if worked then now else nil
				note = if worked and done then nil elseif worked and typeof(message) == "string" then message
					else "Put it on from your INVENTORY."
				answered = true
			end)
		end
		local fade = scene(prize, function()
			wear()
			if own.ready() then
				cover() -- (the scene's own dark is over the crate's light now)
			end
		end, LegendaryReveal.colourOf(prize))
		-- (its picture is behind the light: the piece must be on before the gym is seen)
		local from = os.clock()
		while os.clock() - from < 10 do
			local character = player.Character
			if answered and (note ~= nil or prize.piece == nil or (set ~= nil and GearSkinConfig.find(set.id) == nil)
				or (character and own.wears(character, prize))) then
				break
			end
			task.wait(0.1)
		end
		if crate == nil and player.Character then
			SceneFigure.show(player.Character)
		end
		release = LifterSwing.start(crate)
		task.wait(0.05)
		cover()
		if fade then
			fade()
		end
		task.wait(if crate then 2.5 else 0.9)
		mythicMoment(prize)
		card(prize, view, note)
	end)
	if release then
		(release :: () -> ())()
	end
	cover()
	back()
	if not ok then
		warn("[LegendaryReveal] " .. tostring(problem))
	end
end

-- The scene again, for a piece they own.
function LegendaryReveal.replay(piece: GearStats.Piece)
	local back = screensAway({ LavaForge = true, SantaFactory = true })
	local fade = scene({ piece = piece, design = PlateDesignConfig.ofGear(piece.look) }, function() end)
	Workspace.CurrentCamera.CameraType = Enum.CameraType.Custom
	task.wait(0.15)
	back()
	if fade then
		fade()
	end
end

-- Fetches the scene's sounds and models while the crate is still being opened. Never yields.
function LegendaryReveal.fetch(prize: Prize)
	local own = sceneOf(prize)
	if own then
		own.fetch()
	end
end

-- Whether the scene can be watched here now.
function LegendaryReveal.canReplay(piece: GearStats.Piece): boolean
	local own = sceneOf({ piece = piece })
	return LegendaryReveal.isFor(piece) and own ~= nil and own.ready()
end

return LegendaryReveal
