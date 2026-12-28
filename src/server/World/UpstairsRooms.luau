--!strict
--[[
	UpstairsRooms
	Server / World

	The furniture of the rooms the coaches are in (CoachRoomsConfig): the Starter Gym's upstairs Classroom, Media Room,
	Lounge, Trophy Room, Warm-up Room and Coaches' room (user 2026-12-23: they stood empty), and the Gym Owner's office on
	the ground floor (user 2026-12-26: "have gym owner sitting down behind a big desk with his legs kicked up"). In a file of its own because
	RoomProps is close to Luau's 200-locals limit: RoomProps hands over its helpers and calls add() once.

	Only models the game already uses (each object is one shared mesh, so a second copy costs next to nothing), decor
	without collision, and hidden solid blocks for the big pieces. Coordinates are RoomProps' Kit: `a` across the room
	seen from its door, `d` from the door's wall to the far wall, `y` up.
	Each room has one CoachSpot point: feet there, looking along "Facing"; "Work" is what the coach's hands or feet are on
	(client CoachRoomMoves).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigFolder = ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config")
local StarterGymConfig = require(ConfigFolder:WaitForChild("StarterGymConfig"))
local QuestConfig = require(ConfigFolder:WaitForChild("QuestConfig"))
local BuildParts = require(script.Parent:WaitForChild("BuildParts"))
local StyledScreen = require(script.Parent:WaitForChild("StyledScreen"))
local CoachRoomsConfig = require(ConfigFolder:WaitForChild("CoachRoomsConfig"))
local WornProps = require(script.Parent.Parent:WaitForChild("Economy"):WaitForChild("WornProps"))

local looks = StarterGymConfig.Looks
local CHALK = Color3.fromRGB(240, 236, 220)
local BOARD_SHOULDER = 5.0 -- a coach whose shoulders are lower than this gets a crate to stand on at the board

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
	-- What the coach there works on, in the world.
	local function work(kit: any, spot: BasePart, a: number, d: number, y: number)
		local mark = kit.item("Work", a - 0.05, a + 0.05, d - 0.05, d + 0.05, y - 0.05, y + 0.05, looks.Glass)
		spot:SetAttribute(CoachRoomsConfig.WorkAttribute, mark.Position)
		mark:Destroy()
	end
	-- One of the office's own models (art/scripts/build_owner_office_01.py), its zero at (a, d, y), its front toward `facing`.
	-- Its file can take a moment to come: the rest of the room does not wait for it.
	local function own(kit: any, name: string, item: string, a: number, d: number, y: number, facing: string, scale: number?)
		local mark = kit.item(name .. "_At", a - 0.05, a + 0.05, d - 0.05, d + 0.05, y, y + 0.1, looks.Glass)
		local at, parent = mark.Position - Vector3.new(0, 0.05, 0), mark.Parent
		mark:Destroy()
		task.spawn(function()
			local model = Instance.new("Model")
			model.Name = name
			WornProps.make(item, scale or 1, nil, CFrame.lookAlong(at, kit.toward(facing)), model)
			model.Parent = parent
		end)
	end

	-- THE GYM OWNER'S OFFICE, off the main hall: he sits back behind his big desk with his feet up on it and answers every
	-- question with his Index (user 2026-12-26). Seen from the door: the plate rug, the desk with the gold barbell on its
	-- front, him, the barbell on the wall; books and the guide to the right, his trophies to the left.
	FURNISH.Office = function(kit)
		local hw, D = kit.W / 2, kit.D
		local back, left, right = kit.wall("back"), kit.wall("left"), kit.wall("right")
		shell(kit, looks.LobbyWood, looks.CoachesNavy, looks.OfficeWalnut)
		own(kit, "Rug", "OwnerRug", 0, D - 18.6, 0.06, "-d")
		own(kit, "BossDesk", "OwnerDesk", 0, D - 10, 0.06, "-d")
		solid(kit, "BossDesk", -6.2, 6.2, D - 12.3, D - 7.7, 2.86)
		own(kit, "BossChair", "OwnerChair", 0, D - 5.9, 0.06, "-d")
		solid(kit, "BossChair", -2.6, 2.6, D - 7.6, D - 2.9, 5)
		own(kit, "WallBar", "OwnerWall", 0, D - 0.1, math.min(9.9, kit.H - 1.8), "-d")
		for side = -1, 1, 2 do
			own(kit, "Trophy_" .. side, "BigTrophy", side * 9.4, D - 2.4, 0.06, "-d", 1.35)
			solid(kit, "Trophy_" .. side, side * 9.4 - 1.2, side * 9.4 + 1.2, D - 3.6, D - 1.2, 4.6)
			put(kit, "Guest_" .. side, "OfficeChair", 1, side * 5.2, D - 15.2, 0.06, "+d")
			local lamp = kit.item("Lamp_" .. side, side * 6 - 1.3, side * 6 + 1.3, D - 13.3, D - 10.7, kit.H - 0.2, kit.H - 0.05, looks.GlowWarm)
			BuildParts.surfaceLight(lamp, Enum.NormalId.Bottom, 20, 1.5, 125, Color3.fromRGB(255, 226, 186))
		end
		H.shelving(kit, right, "Bookshelf", 8, 18, 1.4, 8, 4, looks.LockersSlats, H.books(kit, right, "Bookshelf"))
		-- The guide board: what the Index room used to explain (user, 2026-10-26: the Office took over its "learn the game" job).
		left.item("Guide_Frame", 6.7, 17.3, 0.08, 0.16, 3.7, 8.9, looks.LockersSlats)
		local guide = left.item("Guide", 7, 17, 0.16, 0.2, 4, 8.6, looks.Whiteboard)
		H.writing(guide, left.out, "LEARN THE GAME", { "COMPETITION NUMBER", "COMPETITION SCALE", "TECHNIQUE STATS",
			"WEIGHT CLASSES", "THE MEET LADDER" }, Color3.fromRGB(245, 245, 245), Color3.fromRGB(28, 32, 44))
		local ta, td = left.at(21.5, 1.9)
		put(kit, "Awards", "AwardsTable", 1, ta, td, 0.06, "+a")
		local pa, pd = right.at(21.5, 1.9)
		put(kit, "Plates", "PlateTree", 1, pa, pd, 0.06, "-a")
		H.plant(kit, "Plant_1", -hw + 1.8, 1.8)
		H.plant(kit, "Plant_2", hw - 1.8, 1.8)
		-- (his heels lie on his side of the desk's top)
		work(kit, coachSpot(kit, "Office", 0, D - 5.7, "-d", 2.25), 0, D - 8.3, 2.86)
	end

	-- THE COACHES' ROOM: a coach draws the plan on the whiteboard, chairs in front of it.
	FURNISH.Coach = function(kit)
		local hw, D = kit.W / 2, kit.D
		local back = kit.wall("back")
		shell(kit, looks.LobbyWood, looks.CoachesNavy, looks.LockersSlats)
		local frame = H.propsFor({ "WhiteboardFrame" })
		if frame then
			H.wallProp(kit, frame, back, "Whiteboard_Frame", "WhiteboardFrame", -9.15, 9.15, 0.08, 0.58, 3.3, 8.65)
		end
		local board = back.item("Whiteboard", -9, 2.4, 0.08, 0.23, 3.5, 8.5, looks.Whiteboard)
		H.writing(board, back.out, "TRAINING PLAN", { "Mon   Squat 5x5 @ 75%", "Wed   Bench 5x5 @ 75%",
			"Fri   Deadlift 3x5 @ 80%", "Next meet: 6 weeks" }, Color3.fromRGB(245, 245, 245), Color3.fromRGB(28, 32, 44))
		back.item("Whiteboard_Side", 2.4, 9, 0.08, 0.23, 3.5, 8.5, looks.Whiteboard)
		for index, a in ipairs({ -7, -3.5, 0, 3.5, 7 }) do
			put(kit, "Chair_" .. index, "CafeChair", index % 3 + 1, a, D - 12, 0.06, "+d")
		end
		put(kit, "Desk", "Desk", 1, hw - 2, 13, 0.06, "-a", Vector3.new(6, 3, 3))
		solid(kit, "Desk", hw - 3.5, hw - 0.5, 10, 16, 3)
		put(kit, "Laptop", "Laptop", 1, hw - 2, 13, 3.06, "-a")
		put(kit, "DeskChair", "OfficeChair", 1, hw - 5, 13, 0.06, "+a")
		put(kit, "Bar", "WallBarRack", 1, -hw + 0.3, 15, 4, "+a")
		own(kit, "Rug", "OwnerRug", 0, D - 12, 0.06, "-d", 1.25)
		-- (a corner to show a lift in: a bench and dumbbells; the plans of every lifter; the sofa for the talk)
		put(kit, "ShowBench", "FlatBench", 1, -hw + 6.5, D - 6.5, 0.06, "+a")
		solid(kit, "ShowBench", -hw + 3.6, -hw + 9.4, D - 7.6, D - 5.4, 1.6)
		put(kit, "Dumbbells", "DumbbellRack", 1, -hw + 1.8, 22, 0.06, "+a")
		put(kit, "Cabinet_1", "FilingCabinet", 1, hw - 1.4, 20, 0.06, "-a")
		put(kit, "Cabinet_2", "FilingCabinet", 2, hw - 1.4, 22.4, 0.06, "-a")
		put(kit, "Sofa", "LoungeSofa", 2, 16, 2.4, 0.06, "+d")
		solid(kit, "Sofa", 12.6, 19.4, 0.8, 4, 1.8)
		put(kit, "Plates", "PlateTree", 1, -hw + 2.6, 8, 0.06, "+a")
		for index, a in ipairs({ -6, 6 }) do
			local lamp = kit.item("Lamp_" .. index, a - 1.5, a + 1.5, D - 9.5, D - 6.5, kit.H - 0.2, kit.H - 0.05, looks.GlowWarm)
			BuildParts.surfaceLight(lamp, Enum.NormalId.Bottom, 22, 1.4, 125, Color3.fromRGB(255, 238, 214))
		end
		H.plant(kit, "Plant_1", -hw + 1.8, D - 1.8)
		H.plant(kit, "Plant_2", -hw + 1.8, 1.8)
		local spot = coachSpot(kit, "Coach", 6.6, D - 2.7, "-a")
		work(kit, spot, 6, D - 0.23, 6)
		spot:SetAttribute(CoachRoomsConfig.ShoulderAttribute, BOARD_SHOULDER)
	end

	-- The tutorial room: a chalkboard with the meet's commands, rows of desks, the coach beside the board.
	FURNISH.Classroom = function(kit)
		local hw, D = kit.W / 2, kit.D
		local back, right = kit.wall("back"), kit.wall("right")
		shell(kit, looks.LobbyWood, looks.LockersWall)
		local oak = looks.LockersSlats
		back.item("Board_Frame", -10.9, 9.9, 0.08, 0.2, 3.1, 10.1, oak)
		local board = back.item("Board", -10.6, 3.6, 0.2, 0.26, 3.4, 9.8, looks.ClassroomBoard)
		-- (its right end is where the coach draws)
		local side = back.item("Board_Side", 3.6, 9.6, 0.2, 0.26, 3.4, 9.8, looks.ClassroomBoard)
		side.Color = Color3.fromRGB(46, 72, 66)
		H.writing(board, back.out, "THE COMMANDS", { "SQUAT   wait for \"squat\", then \"rack\"",
			"BENCH   \"start\", \"press\", \"rack\"", "DEADLIFT   hold it until \"down\"" }, Color3.fromRGB(46, 72, 66), CHALK)
		back.item("Board_Tray", -10.6, 9.6, 0.26, 0.6, 3.1, 3.25, oak)
		local da, dd = back.at(-6, 0.45)
		put(kit, "Duster", "Duster", 1, da, dd, 3.25, "-d")
		put(kit, "Clock", "WallClock", 1, -12, D - 0.2, 9, "-d")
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
		local spot = coachSpot(kit, "Classroom", 7.4, D - 2.7, "-a")
		work(kit, spot, 7, D - 0.26, 6)
		spot:SetAttribute(CoachRoomsConfig.ShoulderAttribute, BOARD_SHOULDER)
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
			spot:SetAttribute(CoachRoomsConfig.WorkAttribute, camera:GetBoundingBox().Position + Vector3.new(0, camera:GetExtentsSize().Y * 0.36, 0))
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
			-- (each player's screen plays the week's best lifts on it: client MeetReplayTV)
			screen:SetAttribute("Face", StyledScreen.faceToward(screen, back.out).Name)
			screen:AddTag(CoachRoomsConfig.ReplayTag)
		end
		put(kit, "Sofa_1", "LoungeSofa", 1, 0, D - 13, 0.06, "+d")
		solid(kit, "Sofa_1", -4, 4, D - 14.5, D - 11.5, 1.9)
		put(kit, "Sofa_2", "LoungeSofa", 2, -9.5, D - 8, 0.06, "+a")
		solid(kit, "Sofa_2", -11, -8, D - 12, D - 4, 1.9)
		put(kit, "Table", "CoffeeTable", 1, 0, D - 8.2, 0.06, "-d")
		solid(kit, "Table", -2.1, 2.1, D - 9.5, D - 6.9, 1.7)
		put(kit, "Mug_1", "Mug", 1, -1.3, D - 8, 1.76, "-d")
		put(kit, "Mug_2", "Mug", 3, -0.4, D - 7.4, 1.76, "+a")
		put(kit, "Games", "WcShuffleTable", 1, -8, 8, 0.06, "-d")
		solid(kit, "Games", -12.5, -3.5, 5.5, 10.5, 3.3)
		put(kit, "Fridge", "DrinksFridge", 1, hw - 1.4, D - 9, 0.06, "-a")
		solid(kit, "Fridge", hw - 2.6, hw - 0.1, D - 11.3, D - 6.7, 7.5)
		H.plant(kit, "Plant_1", -hw + 1.8, D - 1.8)
		H.plant(kit, "Plant_2", hw - 1.8, D - 1.8)
		work(kit, coachSpot(kit, "Lounge", 1.2, D - 12.55, "+d", 2.0), 1.2, D - 8.9, 1.76)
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
		-- The big cup he keeps polishing, on its own stand in the middle of the room.
		local stand = kit.block("CupStand", 0.1, 2.3, D - 10.1, D - 7.9, 0.06, 1.9, looks.CoachesNavy)
		stand.CastShadow = true
		kit.item("CupStand_Top", 0, 2.4, D - 10.2, D - 7.8, 1.9, 2.05, looks.LockersSlats)
		own(kit, "Cup", "BigTrophy", 1.2, D - 9, 2.05, "-d", 0.8)
		work(kit, coachSpot(kit, "TrophyRoom", 3.7, D - 9, "-a"), 1.2, D - 9, 4.4)
	end

	-- THE DOJO (user 2026-12-26: "start filling in rooms with stuff that the npcs can be doing"; it stood bare, COMING SOON):
	-- Ryo Tachi cuts straw rolls on the red mat (GymPeopleConfig: his blade, the roll, the rack of wooden swords). Dark
	-- walnut, pale walls, mats along the sides, candles by the rack, crates of straw rolls to come.
	FURNISH.SpareRoom = function(kit)
		local hw, D = kit.W / 2, kit.D
		local back = kit.wall("back")
		shell(kit, looks.LobbyWood, looks.LockersWall, looks.LockersSlats)
		H.neonSign(back, "Sign", "THE DOJO", -5, 5, 7.4, 9.6, Color3.fromRGB(255, 214, 206), Color3.fromRGB(130, 24, 24), looks.GlowGold)
		local main = put(kit, "Mat_Main", "FloorMat", 1, -0.4, 14, 0.06, "+a", Vector3.new(11, 0.05, 16))
		if main then
			H.paintLooks(main, "FloorMat", { Mat = looks.MatCoral })
		end
		for side = -1, 1, 2 do
			for index, d in ipairs({ 8, 20 }) do
				local mat = put(kit, string.format("Mat_%d_%d", side, index), "FloorMat", 1, side * (hw - 8), d, 0.06, "-d")
				if mat then
					H.paintLooks(mat, "FloorMat", { Mat = if index == 1 then looks.MatTeal else looks.MatLavender })
				end
			end
			put(kit, "Bench_" .. side, "LockerBench", 1, side * (hw - 2), 14, 0.06, if side == -1 then "+a" else "-a")
			H.plant(kit, "Plant_" .. side, side * (hw - 1.8), D - 1.8)
			put(kit, "Candles_" .. side, "CandleSet", 1, side * 5.4, D - 1.4, 0.06, "-d")
		end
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
