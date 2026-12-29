--!strict
--[[
	PicturePanel
	Server / World

	A flat picture on a wall or a board: one thin still part with one image on its front. No collision, no touch, no
	shadow, and the picture is only drawn from `far` studs or nearer. Used where a frame or the back of a board was left
	bare (overnight play test 2026-12-29): W Chews' dining room frames, the backs of the Champions' Walk boards.
]]

local PicturePanel = {}

export type Options = {
	name: string,
	-- The picture's middle; its front looks along the CFrame's LookVector.
	at: CFrame,
	width: number,
	height: number,
	image: string,
	-- The colour behind the picture (seen where the picture is see-through or doesn't reach).
	back: Color3?,
	-- true: the whole picture fits inside; false: it fills the panel and its edges are cut.
	fit: boolean?,
	far: number?,
}

function PicturePanel.hang(parent: Instance, options: Options): Part
	local panel = Instance.new("Part")
	panel.Name = options.name
	panel.Anchored = true
	panel.CanCollide = false
	panel.CanQuery = false
	panel.CanTouch = false
	panel.CastShadow = false
	panel.Color = options.back or Color3.fromRGB(20, 22, 34)
	panel.Material = Enum.Material.SmoothPlastic
	panel.Size = Vector3.new(options.width, options.height, 0.08)
	panel.CFrame = options.at
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.LightInfluence = 1
	gui.MaxDistance = options.far or 220
	local picture = Instance.new("ImageLabel")
	picture.AnchorPoint = Vector2.new(0.5, 0.5)
	picture.Position = UDim2.fromScale(0.5, 0.5)
	picture.Size = if options.fit then UDim2.fromScale(0.96, 0.96) else UDim2.fromScale(1, 1)
	picture.BackgroundTransparency = 1
	picture.ScaleType = if options.fit then Enum.ScaleType.Fit else Enum.ScaleType.Crop
	picture.Image = options.image
	picture.Parent = gui
	gui.Parent = panel
	panel.Parent = parent
	return panel
end

return PicturePanel
