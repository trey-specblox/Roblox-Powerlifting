--!strict
--[[
	HallCameraGuard
	Client / Meet

	In the Nationals hall the camera stays on the player's side of the platforms' backdrops and inside the building (user
	2026-11-18: after a lift "your camera is seen going behind the screen, so if your not zoomed in to the perfect angle,
	you wont see yourself. Make it where you cant see behind building by just simply zooming out").

	Roblox's own camera only stops at solid, visible parts, and the hall's walls and backdrops are hidden solid blocks
	behind decor meshes, so it went straight through them. The hidden blocks that should stop it carry
	NationalsConfig.CameraBlockTag (NationalsArenaVenue: each backdrop with its curtains, the hall's walls and roof; never
	the barricades' hidden walls). Every frame, after Roblox's camera has moved, if one lies between what the camera looks
	at and the camera, the camera is pulled in to just this side of it (same direction, nearer). The meet's own scripted
	shots use `clear` for the same.

	THE STATE ARENA TOO (Studio 2026-12-23): arriving from the MEET picker the player stands on the walkway in front of the
	upper stand, and the camera behind them was inside it: a wall of seats, themselves out of sight. The arena's stands,
	suites and outer wall carry the same tag (StateArenaVenue).

	THE MEET ROOM TOO: its open doorway (LocalRoomVenue "Doorway_CameraStop").

	OFF THE WALLS EVERYWHERE (play test 2026-12-29): with a wall behind the player Roblox's camera stops right at the solid
	wall, and a room's panelling hangs a hand's width in front of it (thin, not solid): the camera sat behind the panel and the
	whole screen was one brown colour, at the spa's desk of all places, where a new player's first job ends. So the camera
	keeps WALL_GAP from any solid, visible wall behind it (`offWalls`). And it never ends up INSIDE a piece of furniture: a
	shelf's real shape is a hidden solid block Roblox's camera ignores, so in the Gym Owner's office it sat between the
	shelf's boards and a plank covered a third of the screen.

	Display only. PERFORMANCE: one ray a frame with the normal camera, a second one inside the halls.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local NationalsConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("NationalsConfig"))

local LocalMeetConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("LocalMeetConfig"))

local LocalRoomConfig = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"):WaitForChild("LocalRoomConfig"))

local HallCameraGuard = {}

local RENDER_NAME = "HallCameraGuard"
-- How far in front of a blocking wall the camera stops.
local MARGIN = 0.6

-- How far the camera stays off any wall (the thickest panelling stands 0.3 studs off its wall), and how many see-through
-- pieces the ray may pass.
local WALL_GAP, MOST_SEE_THROUGH = 0.8, 4
local wallParams = RaycastParams.new()
wallParams.FilterType = Enum.RaycastFilterType.Exclude
wallParams.RespectCanCollide = true

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.RespectCanCollide = false
local blockers: { Instance } = {}

local function refresh()
	blockers = CollectionService:GetTagged(NationalsConfig.CameraBlockTag)
	params.FilterDescendantsInstances = blockers
end

-- Whether `part` stops the camera in the hall.
function HallCameraGuard.blocks(part: Instance): boolean
	return CollectionService:HasTag(part, NationalsConfig.CameraBlockTag)
end

-- As far along from `from` toward `to` as the camera may go without passing one of the hall's camera walls.
function HallCameraGuard.clear(from: Vector3, to: Vector3): Vector3
	if #blockers == 0 then
		return to
	end
	local offset = to - from
	if offset.Magnitude < 0.05 then
		return to
	end
	local hit = Workspace:Raycast(from, offset, params)
	if hit == nil then
		return to
	end
	return hit.Position - offset.Unit * MARGIN
end

-- Whether `point` is inside a hidden solid block (a shelf, a counter: the model's real shape).
local function inside(piece: Instance, point: Vector3): boolean
	if not piece:IsA("Part") or piece.Shape ~= Enum.PartType.Block then
		return false
	end
	local p, half = piece.CFrame:PointToObjectSpace(point), piece.Size / 2
	return math.abs(p.X) <= half.X and math.abs(p.Y) <= half.Y and math.abs(p.Z) <= half.Z
end

-- `at`, or nearer to `from` when a solid wall is less than WALL_GAP behind it. (With their back right against a wall it goes all the
-- way to `from`, their own eyes: a little further back it stood inside the wall's panelling and saw only black.)
local function offWalls(from: Vector3, at: Vector3): Vector3
	local offset = at - from
	local far = offset.Magnitude
	if far < 0.05 then
		return at
	end
	local way = offset.Unit
	local start, left = from, far + WALL_GAP
	for _ = 1, MOST_SEE_THROUGH do
		local hit = Workspace:Raycast(start, way * left, wallParams)
		if hit == nil then
			return at
		end
		-- (as Roblox's camera counts them: see-through pieces and people never stop it)
		local model = hit.Instance:FindFirstAncestorOfClass("Model")
		if (hit.Instance.Transparency < 0.25 or inside(hit.Instance, at)) and not (model and model:FindFirstChildOfClass("Humanoid")) then
			return from + way * math.max(0, math.min(far, (hit.Position - from).Magnitude - WALL_GAP))
		end
		start = hit.Position + way * 0.05
		left = far + WALL_GAP - (start - from).Magnitude
		if left <= 0 then
			return at
		end
	end
	return at
end

local ownCharacter: Model? = nil
local function step()
	local player = Players.LocalPlayer
	local own = Workspace.CurrentCamera
	if own.CameraType == Enum.CameraType.Custom then
		if player.Character ~= ownCharacter then
			ownCharacter = player.Character
			wallParams.FilterDescendantsInstances = if ownCharacter then { ownCharacter :: Instance } else {}
		end
		local at = own.CFrame
		local moved = offWalls(own.Focus.Position, at.Position)
		if moved ~= at.Position then
			own.CFrame = CFrame.new(moved) * at.Rotation
		end
	end
	if player:GetAttribute(NationalsConfig.InHallAttribute) == nil and player:GetAttribute(LocalMeetConfig.HallAttribute) == nil
		and player:GetAttribute(LocalRoomConfig.InRoomAttribute) == nil then
		return
	end
	local camera = Workspace.CurrentCamera
	if camera.CameraType ~= Enum.CameraType.Custom then
		return
	end
	local at = camera.CFrame
	local cleared = HallCameraGuard.clear(camera.Focus.Position, at.Position)
	if cleared ~= at.Position then
		camera.CFrame = CFrame.new(cleared) * at.Rotation
	end
end

function HallCameraGuard.start()
	refresh()
	CollectionService:GetInstanceAddedSignal(NationalsConfig.CameraBlockTag):Connect(refresh)
	CollectionService:GetInstanceRemovedSignal(NationalsConfig.CameraBlockTag):Connect(refresh)
	-- Right after Roblox's camera has moved for the frame.
	RunService:BindToRenderStep(RENDER_NAME, Enum.RenderPriority.Camera.Value + 2, step)
end

return HallCameraGuard
