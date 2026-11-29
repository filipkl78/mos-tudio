--!nonstrict
-- EffectsController: the flying drink (parabola, spin, trail, particles), landing
-- effects (shockwave, splash puddle, cosmetic landing effect), floating world text,
-- camera follow / shake and screen-level flashes.

local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local ModelFactory = require(Shared.Visual.ModelFactory)
local Fx = require(Shared.Visual.Fx)

local Cosmetic = Content.Cosmetic

local Effects = {}
local C
local flights = {}
local camera = workspace.CurrentCamera
local shake = { Until = 0, Power = 0 }
local follow = nil
local fxFolder

local function lowGraphics(): boolean
	local data = C.Data.Get()
	return data and data.Settings and data.Settings.LowGraphics == true
end
Effects.LowGraphics = lowGraphics

local function anchorPart(pos: Vector3, size)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Transparency = 1
	p.Size = size or Vector3.new(0.2, 0.2, 0.2)
	p.CFrame = CFrame.new(pos)
	p.Parent = fxFolder
	return p
end

------------------------------------------------------------------------------------------
-- Flying drink
------------------------------------------------------------------------------------------
-- opts: { Trail = trailId, Scale = n, OnLand = fn(position), Local = bool }
function Effects.FlyDrink(drinkId: string, from: Vector3, to: Vector3, duration: number, opts)
	opts = opts or {}
	local def = Content.Drink.Get(drinkId) or Content.Drink.Get("WaterBottle")
	local low = lowGraphics()
	local model = ModelFactory.BuildDrink(def, { Scale = opts.Scale or 1.5, Fx = not low, FxRate = 22, NoFx = low })
	for _, p in ipairs(model:GetDescendants()) do
		if p:IsA("BasePart") then
			p.CanCollide = false
			p.CanQuery = false
		end
	end
	model.Parent = fxFolder
	-- trail (cosmetic trail colours or drink liquid colour)
	local root = model.PrimaryPart
	local a0 = Instance.new("Attachment")
	a0.Position = Vector3.new(0, 0.5, 0)
	a0.Parent = root
	local a1 = Instance.new("Attachment")
	a1.Position = Vector3.new(0, -0.5, 0)
	a1.Parent = root
	local trail = Instance.new("Trail")
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.45
	trail.LightEmission = 0.7
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Transparency = NumberSequence.new(0.1, 1)
	local cos = opts.Trail and Cosmetic.Trails[opts.Trail]
	if cos and cos.Colors then
		local kps = {}
		for i, col in ipairs(cos.Colors) do
			table.insert(kps, ColorSequenceKeypoint.new((i - 1) / math.max(1, #cos.Colors - 1), col))
		end
		if #kps == 1 then
			table.insert(kps, ColorSequenceKeypoint.new(1, cos.Colors[1]))
		end
		trail.Color = ColorSequence.new(kps)
	else
		trail.Color = ColorSequence.new(def.Liquid, def.Liquid:Lerp(Color3.new(1, 1, 1), 0.5))
	end
	trail.Parent = root
	local flat = (Vector3.new(to.X, 0, to.Z) - Vector3.new(from.X, 0, from.Z)).Magnitude
	local entry = {
		Model = model, From = from, To = to, Duration = math.max(duration, 0.2), Start = os.clock(),
		Height = math.clamp(flat * 0.22, 10, 160), Spin = math.random() * 6, SpinSpeed = 14 + math.random() * 6,
		OnLand = opts.OnLand, Def = def, Local = opts.Local,
	}
	table.insert(flights, entry)
	if opts.Local and opts.Follow then
		follow = { Entry = entry, Until = os.clock() + duration + 1.4, Back = camera.CFrame }
	end
	return entry
end

local function flightPos(f, t: number): Vector3
	local p = f.From:Lerp(f.To, t)
	return p + Vector3.new(0, f.Height * 4 * t * (1 - t), 0)
end

------------------------------------------------------------------------------------------
-- Landing
------------------------------------------------------------------------------------------
function Effects.Shockwave(pos: Vector3, color: Color3, radius)
	local ring = Instance.new("Part")
	ring.Shape = Enum.PartType.Cylinder
	ring.Anchored = true
	ring.CanCollide = false
	ring.CanQuery = false
	ring.CanTouch = false
	ring.Material = Enum.Material.Neon
	ring.Color = color
	ring.Transparency = 0.2
	ring.Size = Vector3.new(0.3, 2, 2)
	ring.CFrame = CFrame.new(pos + Vector3.new(0, 0.3, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	ring.Parent = fxFolder
	local r = radius or 24
	TweenService:Create(ring, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Size = Vector3.new(0.3, r * 2, r * 2), Transparency = 1 }):Play()
	Debris:AddItem(ring, 0.7)
end

function Effects.Puddle(pos: Vector3, color: Color3, size)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Cylinder
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Material = Enum.Material.Glass
	p.Color = color
	p.Transparency = 0.25
	p.Size = Vector3.new(0.12, 1, 1)
	p.CFrame = CFrame.new(pos + Vector3.new(0, 0.08, 0)) * CFrame.Angles(0, 0, math.pi / 2)
	p.Parent = fxFolder
	local s = size or 10
	TweenService:Create(p, TweenInfo.new(0.35, Enum.EasingStyle.Back), { Size = Vector3.new(0.12, s, s * 0.85) }):Play()
	task.delay(4, function()
		TweenService:Create(p, TweenInfo.new(1.5), { Transparency = 1 }):Play()
	end)
	Debris:AddItem(p, 6)
end

local LANDING_PRESET = {
	Splash = "Drops", Stars = "Stars", Hearts = "Hearts", Confetti = "Candy", Lightning = "Electric",
	Fireworks = "Rainbow", Supernova = "Holy",
}

function Effects.Landing(pos: Vector3, drinkDef, landingId, big)
	local low = lowGraphics()
	local color = drinkDef and drinkDef.Liquid or Color3.fromRGB(120, 200, 255)
	Effects.Shockwave(pos, color, big and 34 or 20)
	Effects.Puddle(pos, color, big and 14 or 9)
	if not low then
		Fx.Burst(pos + Vector3.new(0, 1, 0), drinkDef and drinkDef.Fx or "Drops", color, big and 40 or 22, 2.2, fxFolder)
		local preset = LANDING_PRESET[landingId or "Splash"] or "Drops"
		local cfg = Cosmetic.LandingEffects[landingId or "Splash"]
		Fx.Burst(pos + Vector3.new(0, 2, 0), preset, cfg and cfg.Colors and cfg.Colors[1] or color, big and 50 or 26, 3, fxFolder)
		if landingId == "Supernova" or landingId == "Fireworks" or landingId == "Lightning" then
			Effects.Shockwave(pos, cfg.Colors[#cfg.Colors], 50)
		end
	end
	local sound = drinkDef and drinkDef.Sound or "Plastic"
	C.Audio.Play("Land_" .. sound, { Position = pos })
end

------------------------------------------------------------------------------------------
-- Floating text in the world
------------------------------------------------------------------------------------------
function Effects.FloatText(pos: Vector3, text: string, color: Color3, size, duration)
	local holder = anchorPart(pos)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(size or 300, (size or 300) * 0.28)
	gui.StudsOffset = Vector3.new(0, 4, 0)
	gui.AlwaysOnTop = true
	gui.LightInfluence = 0
	gui.MaxDistance = 2000
	gui.Parent = holder
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.FredokaOne
	label.TextScaled = true
	label.Text = text
	label.TextColor3 = color or Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0
	label.TextStrokeColor3 = Color3.fromRGB(25, 20, 40)
	label.Parent = gui
	local d = duration or 1.6
	TweenService:Create(gui, TweenInfo.new(d, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { StudsOffset = Vector3.new(0, 12, 0) }):Play()
	task.delay(d * 0.6, function()
		TweenService:Create(label, TweenInfo.new(d * 0.4), { TextTransparency = 1, TextStrokeTransparency = 1 }):Play()
	end)
	Debris:AddItem(holder, d + 0.1)
	return label
end

function Effects.Shake(power: number, duration: number)
	shake.Power = math.max(shake.Power, power)
	shake.Until = math.max(shake.Until, os.clock() + duration)
end

function Effects.CancelFollow()
	if follow then
		follow = nil
		camera.CameraType = Enum.CameraType.Custom
	end
end

------------------------------------------------------------------------------------------
-- Frame loop
------------------------------------------------------------------------------------------
local function update()
	local now = os.clock()
	for i = #flights, 1, -1 do
		local f = flights[i]
		local t = (now - f.Start) / f.Duration
		if t >= 1 or not f.Model.Parent then
			table.remove(flights, i)
			if f.Model.Parent then
				f.Model:Destroy()
			end
			if f.OnLand then
				task.spawn(f.OnLand, f.To)
			end
		else
			local p = flightPos(f, t)
			local ahead = flightPos(f, math.min(t + 0.02, 1))
			local look = (ahead - p)
			local cf = look.Magnitude > 0.01 and CFrame.lookAt(p, ahead) or CFrame.new(p)
			f.Model:PivotTo(cf * CFrame.Angles(f.Spin + (now - f.Start) * f.SpinSpeed, 0, 0))
		end
	end
	-- camera follow of the local throw
	if follow then
		local f = follow.Entry
		if now > follow.Until then
			Effects.CancelFollow()
		else
			camera.CameraType = Enum.CameraType.Scriptable
			local t = math.clamp((now - f.Start) / f.Duration, 0, 1)
			local p = flightPos(f, t)
			local dir = (f.To - f.From) * Vector3.new(1, 0, 1)
			dir = dir.Magnitude > 0.1 and dir.Unit or Vector3.new(0, 0, 1)
			local target = CFrame.lookAt(p - dir * 38 + Vector3.new(0, 18, 0), p)
			camera.CFrame = camera.CFrame:Lerp(target, 0.18)
		end
	end
	-- screen shake
	if now < shake.Until then
		local k = (shake.Until - now)
		local p = shake.Power * math.min(k, 1)
		camera.CFrame = camera.CFrame * CFrame.new((math.random() - 0.5) * p, (math.random() - 0.5) * p, 0)
	else
		shake.Power = 0
	end
end

function Effects.Init(registry)
	C = registry
	fxFolder = workspace:FindFirstChild("ClientFx") or Instance.new("Folder")
	fxFolder.Name = "ClientFx"
	fxFolder.Parent = workspace
	Effects.Folder = fxFolder
end

function Effects.Start()
	RunService:BindToRenderStep("TDFA_Effects", Enum.RenderPriority.Camera.Value + 1, update)
end

return Effects
