--!nonstrict
-- Fx: particle presets built only from textures that ship with Roblox, so every effect
-- works without uploaded assets.

local Fx = {}

local TEX = {
	Sparkle = "rbxasset://textures/particles/sparkles_main.dds",
	Fire = "rbxasset://textures/particles/fire_main.dds",
	Smoke = "rbxasset://textures/particles/smoke_main.dds",
	Spark = "rbxasset://textures/particles/fire_sparks_main.dds",
}
Fx.Textures = TEX

local function seq(c1: Color3, c2): ColorSequence
	return ColorSequence.new(c1, c2 or c1)
end

local function rainbowSeq(): ColorSequence
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 70, 70)),
		ColorSequenceKeypoint.new(0.2, Color3.fromRGB(255, 200, 60)),
		ColorSequenceKeypoint.new(0.4, Color3.fromRGB(80, 255, 120)),
		ColorSequenceKeypoint.new(0.6, Color3.fromRGB(70, 170, 255)),
		ColorSequenceKeypoint.new(0.8, Color3.fromRGB(190, 90, 255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 90, 200)),
	})
end
Fx.RainbowSequence = rainbowSeq

local function size(a: number, b: number): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a), NumberSequenceKeypoint.new(1, b) })
end

local function fade(a, b): NumberSequence
	return NumberSequence.new({ NumberSequenceKeypoint.new(0, a or 0), NumberSequenceKeypoint.new(1, b or 1) })
end

-- preset table: Texture, Rate, Life, Speed, Size, Spread, Accel(Y), Colors(fn of base color), Light emission
local PRESETS = {
	Drops = { T = "Sparkle", Rate = 18, Life = { 0.4, 0.8 }, Speed = { 2, 5 }, Size = { 0.35, 0.05 }, Spread = 60, Accel = -25 },
	Bubbles = { T = "Sparkle", Rate = 16, Life = { 0.6, 1.2 }, Speed = { 1, 3 }, Size = { 0.25, 0.45 }, Spread = 40, Accel = 6, White = 0.5 },
	Sparkle = { T = "Sparkle", Rate = 14, Life = { 0.5, 1 }, Speed = { 0.5, 2 }, Size = { 0.4, 0 }, Spread = 180, Accel = 0, Light = 0.6, White = 0.4 },
	Frost = { T = "Smoke", Rate = 10, Life = { 0.6, 1.2 }, Speed = { 0.5, 1.5 }, Size = { 0.4, 1.2 }, Spread = 180, Accel = -2, Fade = 0.6, Color = Color3.fromRGB(210, 240, 255) },
	Leaves = { T = "Sparkle", Rate = 10, Life = { 0.8, 1.5 }, Speed = { 1, 3 }, Size = { 0.35, 0.2 }, Spread = 120, Accel = -6, Color = Color3.fromRGB(110, 210, 80), Rot = true },
	Electric = { T = "Spark", Rate = 22, Life = { 0.15, 0.35 }, Speed = { 4, 9 }, Size = { 0.3, 0 }, Spread = 180, Accel = 0, Light = 1 },
	Steam = { T = "Smoke", Rate = 8, Life = { 1, 1.8 }, Speed = { 1, 2 }, Size = { 0.3, 1.4 }, Spread = 20, Accel = 3, Fade = 0.7, Color = Color3.fromRGB(255, 255, 255) },
	Aurora = { T = "Sparkle", Rate = 16, Life = { 0.8, 1.4 }, Speed = { 0.5, 2 }, Size = { 0.5, 0 }, Spread = 180, Accel = 1, Light = 0.8, Seq = function() return seq(Color3.fromRGB(100, 255, 190), Color3.fromRGB(190, 110, 255)) end },
	Candy = { T = "Sparkle", Rate = 16, Life = { 0.5, 1 }, Speed = { 1, 4 }, Size = { 0.4, 0.1 }, Spread = 180, Accel = -10, Seq = function() return seq(Color3.fromRGB(255, 140, 210), Color3.fromRGB(120, 220, 255)) end },
	Rainbow = { T = "Sparkle", Rate = 20, Life = { 0.6, 1.1 }, Speed = { 1, 3 }, Size = { 0.45, 0 }, Spread = 180, Accel = 0, Light = 0.8, Seq = rainbowSeq },
	Gold = { T = "Sparkle", Rate = 18, Life = { 0.5, 1 }, Speed = { 1, 4 }, Size = { 0.4, 0.05 }, Spread = 180, Accel = -14, Light = 0.7, Color = Color3.fromRGB(255, 210, 60) },
	Sand = { T = "Smoke", Rate = 10, Life = { 0.6, 1.2 }, Speed = { 1, 3 }, Size = { 0.4, 1.3 }, Spread = 90, Accel = -1, Fade = 0.6, Color = Color3.fromRGB(235, 200, 140) },
	Holy = { T = "Sparkle", Rate = 18, Life = { 0.7, 1.4 }, Speed = { 0.5, 1.5 }, Size = { 0.55, 0 }, Spread = 180, Accel = 3, Light = 1, Color = Color3.fromRGB(255, 245, 200) },
	Fire = { T = "Fire", Rate = 24, Life = { 0.3, 0.6 }, Speed = { 1, 3 }, Size = { 0.7, 0.1 }, Spread = 30, Accel = 4, Light = 1, Seq = function() return seq(Color3.fromRGB(255, 220, 80), Color3.fromRGB(255, 60, 20)) end },
	Plasma = { T = "Spark", Rate = 20, Life = { 0.3, 0.6 }, Speed = { 2, 5 }, Size = { 0.5, 0 }, Spread = 180, Accel = 0, Light = 1, Seq = function() return seq(Color3.fromRGB(220, 120, 255), Color3.fromRGB(0, 230, 255)) end },
	Stars = { T = "Sparkle", Rate = 16, Life = { 0.7, 1.3 }, Speed = { 0.5, 2 }, Size = { 0.5, 0 }, Spread = 180, Accel = 0, Light = 1, Color = Color3.fromRGB(255, 240, 150) },
	Nebula = { T = "Smoke", Rate = 10, Life = { 1, 1.6 }, Speed = { 0.5, 1.5 }, Size = { 0.6, 1.6 }, Spread = 180, Accel = 0, Fade = 0.5, Light = 0.6, Seq = function() return seq(Color3.fromRGB(255, 100, 220), Color3.fromRGB(110, 90, 255)) end },
	Feathers = { T = "Sparkle", Rate = 8, Life = { 1.2, 2 }, Speed = { 0.5, 1.5 }, Size = { 0.45, 0.3 }, Spread = 180, Accel = -3, Color = Color3.fromRGB(255, 255, 255), Rot = true },
	Void = { T = "Smoke", Rate = 12, Life = { 0.8, 1.4 }, Speed = { 0.5, 2 }, Size = { 0.6, 1.4 }, Spread = 180, Accel = 0, Fade = 0.4, Seq = function() return seq(Color3.fromRGB(90, 30, 160), Color3.fromRGB(10, 0, 30)) end },
	Hearts = { T = "Sparkle", Rate = 10, Life = { 0.6, 1 }, Speed = { 2, 4 }, Size = { 0.6, 0 }, Spread = 50, Accel = 2, Light = 0.5, Color = Color3.fromRGB(255, 90, 150) },
	Smoke = { T = "Smoke", Rate = 10, Life = { 0.8, 1.4 }, Speed = { 1, 3 }, Size = { 0.8, 2 }, Spread = 60, Accel = 2, Fade = 0.6, Color = Color3.fromRGB(200, 200, 200) },
}
Fx.Presets = PRESETS

-- Creates (and returns) a ParticleEmitter for a preset on `parent` (Part or Attachment)
function Fx.Emitter(parent: Instance, presetName: string, baseColor, scale)
	local p = PRESETS[presetName] or PRESETS.Sparkle
	scale = scale or 1
	local e = Instance.new("ParticleEmitter")
	e.Name = "Fx_" .. presetName
	e.Texture = TEX[p.T] or TEX.Sparkle
	e.Rate = p.Rate
	e.Lifetime = NumberRange.new(p.Life[1], p.Life[2])
	e.Speed = NumberRange.new(p.Speed[1] * scale, p.Speed[2] * scale)
	e.Size = size(p.Size[1] * scale, p.Size[2] * scale)
	e.SpreadAngle = Vector2.new(p.Spread, p.Spread)
	e.Acceleration = Vector3.new(0, (p.Accel or 0) * scale, 0)
	e.Transparency = fade(p.Fade or 0, 1)
	e.LightEmission = p.Light or 0.2
	e.LightInfluence = p.Light and 0 or 0.6
	if p.Rot then
		e.RotSpeed = NumberRange.new(-120, 120)
		e.Rotation = NumberRange.new(0, 360)
	end
	if p.Seq then
		e.Color = p.Seq()
	else
		local c = p.Color or baseColor or Color3.new(1, 1, 1)
		if p.White and baseColor then
			c = baseColor:Lerp(Color3.new(1, 1, 1), p.White)
		end
		e.Color = seq(c)
	end
	e.Parent = parent
	return e
end

-- One-shot burst of particles at a world position (creates a temporary part)
function Fx.Burst(position: Vector3, presetName: string, color, count, scale, parent)
	local holder = Instance.new("Part")
	holder.Name = "FxBurst"
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.CanTouch = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.CFrame = CFrame.new(position)
	holder.Parent = parent or workspace
	local e = Fx.Emitter(holder, presetName, color, scale)
	e.Rate = 0
	e:Emit(count or 20)
	task.delay(3, function()
		holder:Destroy()
	end)
	return holder
end

return Fx
