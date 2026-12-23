--!strict
--[[
	UpstairsRooms
	Server / World

	The furniture of the Starter Gym's upstairs Classroom, Media Room, Lounge, Trophy Room and Warm-up Room (user
	2026-12-23: they stood empty; the coaches are now spread over them, CoachRoomsConfig). In a file of its own because
	RoomProps is close to Luau's 200-locals limit: RoomProps hands over its helpers and calls add() once.

	Only models the game already uses (each object is one shared mesh, so a second copy costs next to nothing), decor
	without collision, and hidden solid blocks for the big pieces. Coordinates are RoomProps' Kit: `a` across the room
	seen from its door, `d` from the door's wall to the far wall, `y` up.
	Each room has one CoachSpot point: feet there, looking along "Facing".
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local StarterGymConfig = require(ConfigFolder:WaitForChild("StarterGymConfig"))
local QuestConfig = require(ConfigFolder:WaitForChild("QuestConfig"))
local BuildParts = require(script.Parent:WaitForChild("BuildParts"))
local StyledScreen = require(script.Parent:WaitForChild("StyledScreen"))

local looks = StarterGymConfig.Looks
local CHALK = Color3.fromRGB(240, 236, 220)

local UpstairsRooms = {}

-- `H`: RoomProps' helpers (propsFor, propItem, clad, hidden, writing, plant, neonSign, desk, monitor, shelving, books).
function UpstairsRooms.add(FURNISH: { [string]: (any) -> () }, H: any)
	-- A prop at (a, d, y), or nothing when its model did not load.
	local function put(kit: any, name: string, item: string, colourway: number, a: number, d: number, y: number, facing: string,
		stretch: Vector3?): Model?
		local props = H.propsFor({ item })
		return if props then H.propItem(kit, props, name, item, colourway, a, d, y, facing, stretch) else nil
	end
	local function solid(kit: any, name: string, a0: number, a1: number, d0: number, d1: number, y1: number)
		H.hidden(kit.block(name .. "_Solid", a0, a1, d0, d1, 0.06, y1, looks.Glass))
	end
	local function shell(kit: any, floor: any, walls: any, backWall: any?)
		local hw = kit.W / 2
		kit.item("Floor", -hw, hw, 0, kit.D, 0, 0.06, floor)
		for _, which in ipairs({ "back", "front", "left", "right" }) do
			H.clad(kit, which, "Wall_" .. which, if which == "back" and backWall then backWall else walls)
		end
	end
	-- Where this room's coach stands (or sits: `seatTop`).
	local function coachSpot(kit: any, room: string, a: number, d: number, facing: string, seatTop: number?): BasePart
		local point = kit.item("CoachSpot", a - 1, a + 1, d - 1, d + 1, 0.06, 0.16, looks.Glass)
		point.Transparency = 1
		point:SetAttribute("Room", room)
		point:SetAttribute("Facing", kit.toward(facing))
		point:SetAttribute("SeatTop", seatTop)
		point:AddTag(QuestConfig.CoachSpotTag)
		return point
	end

	-- The tutorial room: a chalkboard with the meet's commands, rows of desks, the coach beside the board.
	FURNISH.Classroom = function(kit)
		local hw, D = kit.W / 2, kit.D
		local back, right = kit.wall("back"), kit.wall("right")
		shell(kit, looks.LobbyWood, looks.LockersWall)
		local oak = looks.LockersSlats
		back.item("Board_Frame", -9.9, 5.9, 0.08, 0.2, 3.1, 10.1, oak)
		local board = back.item("Board", -9.6, 5.6, 0.2, 0.26, 3.4, 9.8, looks.ClassroomBoard)
		H.writing(board, back.out, "THE COMMANDS", { "SQUAT   wait for \"squat\", then \"rack\"",
			"BENCH   \"start\", \"press\", \"rack\"", "DEADLIFT   hold it until \"down\"" }, Color3.fromRGB(46, 72, 66), CHALK)
		back.item("Board_Tray", -9.6, 5.6, 0.26, 0.6, 3.1, 3.25, oak)
		local da, dd = back.at(-6, 0.45)
		put(kit, "Duster", "Duster", 1, da, dd, 3.25, "-d")
		put(kit, "Clock", "WallClock", 1, -11.6, D - 0.2, 9, "-d")
		for row = 1, 2 do
			for column, a in ipairs({ -8, 0, 8 }) do
				local d = 9.5 + (row - 1) * 6
				local name = string.format("Desk_%d_%d", row, column)
				put(kit, name, "Desk", 1, a, d, 0.06, "-d", Vector3.new(4.6, 2.9, 2))
				solid(kit, name, a - 2.3, a + 2.3, d - 1, d + 1, 2.9)
				put(kit, name .. "_Chair", "CafeChair", (row + column) % 3 + 1, a, d - 1.9, 0.06, "+d")
			end
		end
		H.shelving(kit, right, "Books", 8, 18, 1.4, 6, 3, looks.LockersSlats, H.books(kit, right, "Books"))
		H.plant(kit, "Plant_1", -hw + 1.8, D - 1.8)
		H.plant(kit, "Plant_2", hw - 1.8, 1.8)
		coachSpot(kit, "Classroom", 8.4, D - 4, "-d")
	end

	-- The studio: a CENTRAL press wall under two lamps, a camera on it, an editing desk, foam on the walls.
	FURNISH.MediaRoom = function(kit)
		local hw, D = kit.W / 2, kit.D
		local left, right = kit.wall("left"), kit.wall("right")
		shell(kit, looks.FrontCharcoal, looks.MediaFelt)
		put(kit, "PressWall", "PhotoWall", 1, 0, D - 3.4, 0.06, "-d")
		-- The camera stands to one side, turned to the coach, who turns to it: nobody at the door sees his back or a tripod
		-- in front of his face.
		local camera = put(kit, "Camera", "CameraTripod", 1, -5.5, D - 15.5, 0.06, "+d")
		solid(kit, "Camera", -6.9, -4.1, D - 17, D - 14, 5)
		put(kit, "Desk", "Desk", 1, hw - 2, 13, 0.06, "-a", Vector3.new(9, 3, 2.5))
		solid(kit, "Desk", hw - 3.2, hw - 0.6, 8.6, 17.4, 3)
		put(kit, "Desk_Screen_1", "Workstation", 1, hw - 1.6, 11, 3.06, "-a")
		put(kit, "Desk_Screen_2", "Workstation", 1, hw - 1.6, 15, 3.06, "-a")
		put(kit, "Desk_Chair", "OfficeChair", 2, hw - 5, 13, 0.06, "+a")
		put(kit, "Mic", "StudioMic", 3, -hw + 2.2, 14, 3.06, "+a")
		put(kit, "MicTable", "Desk", 1, -hw + 2, 14, 0.06, "+a", Vector3.new(6, 3, 2.2))
		solid(kit, "MicTable", -hw + 0.9, -hw + 3.1, 11, 17, 3)
		put(kit, "MicChair", "OfficeChair", 3, -hw + 5, 14, 0.06, "-a")
		local foam = H.propsFor({ "FoamTile" })
		if foam then
			local colours = { looks.FoamRed, looks.FoamBlue, looks.FoamYellow, looks.FoamGreen, looks.FoamPurple, looks.FoamGrey }
			for side, wall in ipairs({ left, right }) do
				for column = 0, 4 do
					for row = 0, 1 do
						local a, d = wall.at(8.8 + column * 2.15, 0.24)
						H.paintLooks(H.propItem(kit, foam, string.format("Foam_%d_%d_%d", side, column, row), "FoamTile", 1, a, d,
							6 + row * 2.15, if side == 1 then "+a" else "-a"), "FoamTile", { Foam = colours[(column + row * 2 + side) % 6 + 1] })
					end
				end
			end
		end
		H.plant(kit, "Plant_1", -hw + 1.8, 1.8)
		-- The studio lights: soft panels on the ceiling over the set and the desks (the felt walls swallow the room's own).
		for index, spot in ipairs({ { 0, D - 12, 2.2 }, { hw - 6, 13, 1.1 }, { 6 - hw, 14, 1.1 } }) do
			local lamp = kit.item("StudioLight_" .. index, spot[1] - 1.6, spot[1] + 1.6, spot[2] - 1.6, spot[2] + 1.6, kit.H - 0.2,
				kit.H - 0.05, looks.GlowWarm)
			BuildParts.surfaceLight(lamp, Enum.NormalId.Bottom, 22, spot[3], 120, Color3.fromRGB(255, 238, 214))
		end
		local spot = coachSpot(kit, "MediaRoom", 0, D - 9, "-d")
		if camera then
			local lens = camera:GetPivot().Position
			local toCoach = Vector3.new(spot.Position.X - lens.X, 0, spot.Position.Z - lens.Z).Unit
			camera:PivotTo(CFrame.lookAlong(lens, toCoach))
			spot:SetAttribute("Facing", -toCoach)
		end
	end

	-- Two sofas and a big TV, a fridge, a games table: the coach is on the sofa.
	FURNISH.Lounge = function(kit)
		local hw, D = kit.W / 2, kit.D
		local back = kit.wall("back")
		shell(kit, looks.CafeFloor, looks.CafeWall, looks.StaffAccent)
		local tv = put(kit, "TV", "CardioTV", 1, 0, D - 0.5, 3.6, "-d", Vector3.new(11, 6.6, 0.75))
		local screen = tv and tv:FindFirstChild("CardioTV_Screen", true)
		if screen and screen:IsA("BasePart") then
			StyledScreen.build(screen, StyledScreen.faceToward(screen, back.out), "MEET REPLAY", { "Best lifts of the week",
				"Next: the deadlifts", "Volume down, please" }, "corner")
		end
		put(kit, "Sofa_1", "LoungeSofa", 1, 0, D - 13, 0.06, "+d")
		solid(kit, "Sofa_1", -4, 4, D - 14.5, D - 11.5, 1.9)
		put(kit, "Sofa_2", "LoungeSofa", 2, -9.5, D - 8, 0.06, "+a")
		solid(kit, "Sofa_2", -11, -8, D - 12, D - 4, 1.9)
		put(kit, "Table", "CoffeeTable", 1, 0, D - 7, 0.06, "-d")
		solid(kit, "Table", -2.1, 2.1, D - 8.3, D - 5.7, 1.7)
		put(kit, "Mug_1", "Mug", 1, -0.9, D - 7, 1.76, "-d")
		put(kit, "Mug_2", "Mug", 3, 1, D - 6.7, 1.76, "+a")
		put(kit, "Games", "WcShuffleTable", 1, -8, 8, 0.06, "-d")
		solid(kit, "Games", -12.5, -3.5, 5.5, 10.5, 3.3)
		put(kit, "Fridge", "DrinksFridge", 1, hw - 1.4, D - 9, 0.06, "-a")
		solid(kit, "Fridge", hw - 2.6, hw - 0.1, D - 11.3, D - 6.7, 7.5)
		H.plant(kit, "Plant_1", -hw + 1.8, D - 1.8)
		H.plant(kit, "Plant_2", hw - 1.8, D - 1.8)
		coachSpot(kit, "Lounge", 1.6, D - 12.55, "+d", 2.0)
	end

	-- The gym's silverware: lit cases, a podium, medals on the wall.
	FURNISH.TrophyRoom = function(kit)
		local hw, D = kit.W / 2, kit.D
		local back, left, right = kit.wall("back"), kit.wall("left"), kit.wall("right")
		shell(kit, looks.LobbyWood, looks.CoachesNavy, looks.OfficeWalnut)
		put(kit, "Awards", "AwardsTable", 1, 0, D - 1.9, 0.06, "-d")
		H.neonSign(back, "Sign", "TROPHY ROOM", -7, 7, 8.6, 10.8, Color3.fromRGB(255, 220, 120), Color3.fromRGB(120, 80, 10),
			looks.GlowGold)
		for side, wall in ipairs({ left, right }) do
			local facing = if side == 1 then "+a" else "-a"
			for index, s in ipairs({ 13, 19 }) do
				local name = string.format("Case_%d_%d", side, index)
				local a, d = wall.at(s, 1.8)
				put(kit, name, "Showcase", 1, a, d, 0.06, facing)
				H.hidden(wall.block(name .. "_Solid", s - 1.4, s + 1.4, 0.4, 3.2, 0.06, 6.3, looks.Glass))
				-- What the case holds: a crate-size prize on its plinth.
				put(kit, name .. "_Prize", "Medal", (side - 1) * 2 + index, a, d, 3.0, facing)
			end
			for index = 0, 3 do
				local a, d = wall.at(22.6 + index * 1.3, 0.22)
				put(kit, string.format("Medal_%d_%d", side, index), "Medal", index % 3 + 1, a, d, 6, facing)
			end
		end
		put(kit, "Podium", "SinglePodium", 1, -7, D - 5.5, 0.06, "-d")
		solid(kit, "Podium", -9.4, -4.6, D - 7.9, D - 3.1, 2.9)
		put(kit, "Podium_Plates", "PlateTree", 1, -7, D - 5.5, 2.96, "-d")
		H.plant(kit, "Plant_1", hw - 1.8, D - 1.8)
		coachSpot(kit, "TrophyRoom", 4.5, D - 7.5, "-d")
	end

	-- Mats, rollers, bands and light dumbbells: the coach squats on the middle mat.
	FURNISH.WarmUp = function(kit)
		local hw, D = kit.W / 2, kit.D
		local back, left, right = kit.wall("back"), kit.wall("left"), kit.wall("right")
		shell(kit, looks.RecoveryFloor, looks.RecoveryWall)
		back.item("Mirror", -14, 14, 0.08, 0.16, 1.4, 8.4, looks.Mirror)
		H.neonSign(back, "Sign", "WARM UP", -5, 5, 9, 11, Color3.fromRGB(225, 255, 240), Color3.fromRGB(20, 120, 90), looks.GlowIce)
		local mats = { looks.MatTeal, looks.MatCoral, looks.MatLavender, looks.MatTeal, looks.MatCoral }
		for index, a in ipairs({ -18, -9, 0, 9, 18 }) do
			local mat = put(kit, "Mat_" .. index, "FloorMat", 1, a, D - 8, 0.06, "-d", if index == 3 then Vector3.new(6, 0.08, 8) else nil)
			if mat then
				H.paintLooks(mat, "FloorMat", { Mat = mats[index] })
			end
			if index ~= 3 then
				put(kit, "Roller_" .. index, "FoamRoller", index, a, D - 5.6, 0.14, "-d")
				put(kit, "Towel_" .. index, "Towel", index, a, D - 10.4, 0.14, "-d")
			end
		end
		for index, s in ipairs({ 18.5, 25.5 }) do -- (clear of the door into the Lounge)
			for side, wall in ipairs({ left, right }) do
				local a, d = wall.at(s, 1.1)
				local name = string.format("Dumbbells_%d_%d", side, index)
				put(kit, name, "DumbbellRack", index, a, d, 0.06, if side == 1 then "+a" else "-a")
				H.hidden(wall.block(name .. "_Solid", s - 3, s + 3, 0.1, 2.1, 0.06, 2.7, looks.Glass))
			end
		end
		for index = 0, 5 do
			put(kit, "Band_" .. index, "ResistanceBand", index % 4 + 1, 20 + index * 1.3, D - 0.25, 5, "-d")
		end
		put(kit, "Rollers", "RollerRack", 1, -23, D - 0.8, 0.06, "-d")
		H.plant(kit, "Plant_1", -hw + 1.8, D - 1.8)
		H.plant(kit, "Plant_2", hw - 1.8, D - 1.8)
		coachSpot(kit, "WarmUp", 0, D - 8, "-d")
	end
end

return UpstairsRooms
