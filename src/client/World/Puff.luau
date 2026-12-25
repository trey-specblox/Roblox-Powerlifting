--!strict
--[[
	Puff
	Client / World

	THE SMOKE PUFF of Haruki Senpu (Naruto)'s copies (user 2026-12-24: "pay attention to the shadow clones when they
	disappear they leave a poof vfx and poof sfx, use that with the clones"). A drawn puff in sixteen frames
	(art/scripts/make_senpu_texture_01.py): a star at once, a round lobed cloud, then strips that tear away, in 0.7 seconds,
	with one of three poof sounds. On this player's screen only.

	PERFORMANCE: nine flat pictures for under a second; nothing is kept.
]]

local ContentProvider = game:GetService("ContentProvider")
local Debris = game:GetService("Debris")
local Workspace = game:GetService("Workspace")

local Puff = {}

local PICTURE = "rbxassetid://133926878646404" -- (art/ui/senpu/senpu_puff.png, 4 x 4)
-- (ElevenLabs, art/scripts/make_senpu_sound.py; ids in art/ui/senpu/senpu_uploads.json)
Puff.Sounds = { "rbxassetid://110326670907239", "rbxassetid://75537694196789", "rbxassetid://107395274353086" }
local SECONDS = 0.7

local function cloud(at: Attachment, size: number, count: number, spread: number, life: number)
	local e = Instance.new("ParticleEmitter")
	e.Texture = PICTURE
	e.FlipbookLayout, e.FlipbookMode = Enum.ParticleFlipbookLayout.Grid4x4, Enum.ParticleFlipbookMode.OneShot
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, size * 0.7), NumberSequenceKeypoint.new(0.12, size), NumberSequenceKeypoint.new(1, size * 1.15) })
	e.Lifetime = NumberRange.new(life * 0.85, life)
	e.Rotation = NumberRange.new(-180, 180)
	e.Speed = NumberRange.new(spread * 0.6, spread)
	e.SpreadAngle = Vector2.new(180, 180)
	e.Drag = 5
	e.LightEmission, e.LightInfluence = 0.1, 0.35
	e.Rate = 0
	e.Parent = at
	e:Emit(count)
end

-- A puff at `at` (world), `size` studs across (a person: 7). `volume` 0 = no sound.
function Puff.burst(at: Vector3, size: number, volume: number?)
	local spot = Instance.new("Attachment")
	spot.Name = "Puff"
	spot.WorldPosition = at
	spot.Parent = Workspace.Terrain
	cloud(spot, size, 1, 0.01, SECONDS)
	cloud(spot, size * 0.55, 8, size * 1.5, SECONDS * 0.9)
	local loud = volume or 0.6
	local id = Puff.Sounds[math.random(#Puff.Sounds)]
	if loud > 0 and id ~= "" then
		local sound = Instance.new("Sound")
		sound.SoundId, sound.Volume, sound.PlaybackSpeed = id, loud, 0.94 + 0.14 * math.random()
		sound.RollOffMinDistance, sound.RollOffMaxDistance = 12, 90
		sound.Parent = spot
		sound:Play()
	end
	Debris:AddItem(spot, 3)
end

-- A figure out of sight on this screen (or back), all of it.
function Puff.hide(figure: Instance, hidden: boolean)
	for _, d in ipairs(figure:GetDescendants()) do
		if d:IsA("BasePart") then
			d.LocalTransparencyModifier = if hidden then 1 else 0
		elseif d:IsA("Decal") then
			(d :: any).LocalTransparencyModifier = if hidden then 1 else 0
		end
	end
end

-- (loaded a little after joining: the first puff of a session was a blurred white square, its drawing not here yet,
-- State meet 2026-12-25)
task.delay(5, function()
	local picture = Instance.new("ParticleEmitter")
	picture.Texture = PICTURE
	pcall(function()
		ContentProvider:PreloadAsync({ picture })
	end)
	picture:Destroy()
end)

return Puff
