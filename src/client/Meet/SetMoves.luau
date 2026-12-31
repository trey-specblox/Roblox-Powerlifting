--!strict
--[[
	SetMoves
	Client / Meet

	The scenes of the gear sets' own moves (Meet/ActedMoves plays them). One module per set in Meet/SetMoves... each scene is
	a function: given the lifter's body and an empty folder it returns
		step(t, dt)   poses the body and moves everything, `t` seconds in
		view(t)       where the lifter's own camera is and what it looks at: ONE long smooth move, the lifter in the middle
		clean()       puts back whatever it changed on the character (its folder is removed by the caller)
]]

local WorldFolder = script.Parent.Parent:WaitForChild("World")
local ActingBody = require(WorldFolder:WaitForChild("ActingBody"))

local SetMoves = {}

export type Context = {
	figure: Model,
	body: ActingBody.Body,
	base: CFrame, -- the floor under the lifter, facing the way they face
	size: number, -- 1 on a 93 kg lifter
	folder: Folder,
	prop: (string, number) -> Model?,
}
export type Scene = {
	step: (number, number, number) -> (),
	view: (number) -> (Vector3, Vector3, number?),
	clean: () -> (),
	over: boolean?, -- the character's own animation goes on underneath (a walk out); only what the scene poses changes
	share: number?, -- 0..1, how much of the pose is the scene's (1): a scene can hand the body back to its own animation before it ends
	fadeOut: number?, -- seconds it takes to end when it is called off (0.25)
	joins: boolean?, -- it takes over from the scene before it in the very pose that one ended in: no fading in
	stays: number?, -- so many seconds longer than told, without fading out: the next scene follows (`joins`)
}

SetMoves.Scenes = {} :: { [string]: (Context) -> Scene }

for _, name in ipairs({ "FerryMoves", "FerryWalk", "FerryFail", "DrumMoves", "DrumWalk", "DrumFail",
	"EclipseMoves", "EclipseWalk", "EclipseFail", "ShadowLeaves", "SenpuWalk", "SenpuMoves", "SenpuFail", "SenpuLeaves",
	"WukongWalk", "WukongMoves", "WukongFail", "WukongLeaves", "QueenWalk", "QueenMoves", "QueenLeaves", "QueenFail", "ShowMoves" }) do
	local scenes = require(script.Parent:WaitForChild(name)) :: any
	for move, make in pairs(scenes) do
		SetMoves.Scenes[move] = make
	end
end

return SetMoves
