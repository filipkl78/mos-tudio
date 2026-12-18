--[[
	Effects
	Emitery cząsteczek używające wyłącznie tekstur wbudowanych w klienta Roblox
	(rbxasset://textures/particles/...), więc działają bez uploadu.
]]

local R = require("./R")

local Instance, Vector2, Color3, Enum = R.Instance, R.Vector2, R.Color3, R.Enum
local NumberSequence, NumberSequenceKeypoint, NumberRange, ColorSequence =
	R.NumberSequence, R.NumberSequenceKeypoint, R.NumberRange, R.ColorSequence

local SPARKLES = "rbxasset://textures/particles/sparkles_main.dds"
local FIRE = "rbxasset://textures/particles/fire_main.dds"
local SMOKE = "rbxasset://textures/particles/smoke_main.dds"

local Effects = {}

local function sequence(points: { { number } }): any
	local keypoints = {}
	for _, point in points do
		table.insert(keypoints, NumberSequenceKeypoint.new(point[1], point[2]))
	end
	return NumberSequence.new(keypoints)
end
Effects.Sequence = sequence

local function asColorSequence(color: any): any
	if typeof(color) == "Color3" then
		return ColorSequence.new(color)
	end
	return color
end

export type SparkleOptions = {
	Rate: number?,
	Size: number?,
	Lifetime: number?,
	Speed: number?,
	Name: string?,
	Surface: boolean?,
}

-- Gwiazdki wokół obiektu (monety, rzadkie pety, jajka).
function Effects.Sparkles(parent: any, color: any, options: SparkleOptions?): any
	local o = options or {}
	local size = o.Size or 0.45
	local lifetime = o.Lifetime or 0.9
	local speed = o.Speed or 1
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = o.Name or "Sparkles"
	emitter.Texture = SPARKLES
	emitter.Color = asColorSequence(color)
	emitter.LightEmission = 1
	emitter.LightInfluence = 0
	emitter.Size = sequence({ { 0, 0 }, { 0.25, size }, { 1, 0 } })
	emitter.Transparency = sequence({ { 0, 0.1 }, { 0.8, 0.3 }, { 1, 1 } })
	emitter.Lifetime = NumberRange.new(lifetime * 0.6, lifetime)
	emitter.Rate = o.Rate or 4
	emitter.Speed = NumberRange.new(speed * 0.4, speed)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-120, 120)
	emitter.ZOffset = 0.6
	if o.Surface then
		emitter.Shape = Enum.ParticleEmitterShape.Sphere
		emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	end
	emitter.Parent = parent
	return emitter
end

-- Ogień (Phoenix, Blaze Fox).
function Effects.Fire(parent: any, color: any, rate: number?): any
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Fire"
	emitter.Texture = FIRE
	emitter.Color = asColorSequence(color)
	emitter.LightEmission = 0.9
	emitter.LightInfluence = 0
	emitter.Size = sequence({ { 0, 0.9 }, { 1, 0.1 } })
	emitter.Transparency = sequence({ { 0, 0.35 }, { 1, 1 } })
	emitter.Lifetime = NumberRange.new(0.35, 0.6)
	emitter.Rate = rate or 18
	emitter.Speed = NumberRange.new(1.5, 3)
	emitter.SpreadAngle = Vector2.new(25, 25)
	emitter.Acceleration = R.Vector3.new(0, 4, 0)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-60, 60)
	emitter.Parent = parent
	return emitter
end

-- Delikatna mgiełka/aura (Secret).
function Effects.Aura(parent: any, color: any): any
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = "Aura"
	emitter.Texture = SMOKE
	emitter.Color = asColorSequence(color)
	emitter.LightEmission = 0.4
	emitter.LightInfluence = 0
	emitter.Size = sequence({ { 0, 1.2 }, { 1, 2.6 } })
	emitter.Transparency = sequence({ { 0, 1 }, { 0.3, 0.65 }, { 1, 1 } })
	emitter.Lifetime = NumberRange.new(0.9, 1.4)
	emitter.Rate = 6
	emitter.Speed = NumberRange.new(0.3, 0.8)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-30, 30)
	emitter.ZOffset = -0.5
	emitter.Parent = parent
	return emitter
end

-- Szablon wybuchu przy zebraniu monety: ReplicatedStorage > Assets > Effects > CoinBurst.
-- Atrybut "Amount" = liczba cząsteczek emitowanych jednorazowo (Emit).
function Effects.CoinBurst(): any
	local folder = Instance.new("Folder")
	folder.Name = "CoinBurst"

	local sparkle = Instance.new("ParticleEmitter")
	sparkle.Name = "Sparkle"
	sparkle.Texture = SPARKLES
	sparkle.Color = ColorSequence.new(Color3.fromRGB(255, 240, 150))
	sparkle.LightEmission = 1
	sparkle.LightInfluence = 0
	sparkle.Size = sequence({ { 0, 0.7 }, { 1, 0 } })
	sparkle.Transparency = sequence({ { 0, 0 }, { 1, 0.6 } })
	sparkle.Lifetime = NumberRange.new(0.35, 0.6)
	sparkle.Rate = 0
	sparkle.Enabled = false
	sparkle.Speed = NumberRange.new(9, 16)
	sparkle.Drag = 5
	sparkle.SpreadAngle = Vector2.new(180, 180)
	sparkle.Rotation = NumberRange.new(0, 360)
	sparkle.RotSpeed = NumberRange.new(-200, 200)
	sparkle:SetAttribute("Amount", 14)
	sparkle.Parent = folder

	local glint = Instance.new("ParticleEmitter")
	glint.Name = "Glint"
	glint.Texture = SPARKLES
	glint.Color = ColorSequence.new(Color3.fromRGB(255, 255, 255))
	glint.LightEmission = 1
	glint.LightInfluence = 0
	glint.Size = sequence({ { 0, 1 }, { 0.3, 3.2 }, { 1, 0 } })
	glint.Transparency = sequence({ { 0, 0 }, { 1, 1 } })
	glint.Lifetime = NumberRange.new(0.28, 0.28)
	glint.Rate = 0
	glint.Enabled = false
	glint.Speed = NumberRange.new(0, 0)
	glint.Rotation = NumberRange.new(0, 90)
	glint.RotSpeed = NumberRange.new(90, 180)
	glint:SetAttribute("Amount", 1)
	glint.Parent = folder

	return folder
end

return Effects
