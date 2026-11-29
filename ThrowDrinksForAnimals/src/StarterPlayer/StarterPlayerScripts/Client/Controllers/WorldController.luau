--!nonstrict
-- WorldController: per-location atmosphere (lighting, fog, colour grading, music, ambient),
-- proximity prompt actions (shops, stations, gates, portals), the live gate displays
-- (preview + requirement progress) and the gate opening animation.

local Players = game:GetService("Players")
local Lighting = game:GetService("Lighting")
local TweenService = game:GetService("TweenService")
local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Formulas = require(Shared.Util.Formulas)
local Format = require(Shared.Util.Format)
local ModelFactory = require(Shared.Visual.ModelFactory)
local Net = require(Shared.Net)

local World = Content.World

local WorldController = {}
local C
local player = Players.LocalPlayer
local atmosphere, colorCorrection, bloom, sunRays, sky
local currentLocation = nil
local gates = {} -- [model] = { Gui, Rows... }

------------------------------------------------------------------------------------------
-- Lighting
------------------------------------------------------------------------------------------
local function ensureEffects()
	atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Parent = Lighting
	colorCorrection = Lighting:FindFirstChild("TDFA_CC") or Instance.new("ColorCorrectionEffect")
	colorCorrection.Name = "TDFA_CC"
	colorCorrection.Parent = Lighting
	bloom = Lighting:FindFirstChild("TDFA_Bloom") or Instance.new("BloomEffect")
	bloom.Name = "TDFA_Bloom"
	bloom.Intensity = 0.6
	bloom.Size = 30
	bloom.Threshold = 1.6
	bloom.Parent = Lighting
	sunRays = Lighting:FindFirstChild("TDFA_Rays") or Instance.new("SunRaysEffect")
	sunRays.Name = "TDFA_Rays"
	sunRays.Intensity = 0.06
	sunRays.Parent = Lighting
	sky = Lighting:FindFirstChildOfClass("Sky") or Instance.new("Sky")
	sky.Parent = Lighting
end

local function applyLighting(cfg)
	if not cfg then
		return
	end
	local info = TweenInfo.new(1.2, Enum.EasingStyle.Quad)
	TweenService:Create(Lighting, info, {
		ClockTime = cfg.ClockTime or 14,
		Brightness = cfg.Brightness or 2,
		Ambient = cfg.Ambient or Color3.fromRGB(120, 120, 130),
		OutdoorAmbient = cfg.OutdoorAmbient or Color3.fromRGB(150, 150, 160),
		FogColor = cfg.FogColor or Color3.new(1, 1, 1),
		FogEnd = cfg.FogEnd or 3000,
	}):Play()
	TweenService:Create(atmosphere, info, {
		Density = cfg.AtmosphereDensity or 0.3,
		Color = cfg.AtmosphereColor or Color3.fromRGB(200, 220, 255),
		Decay = cfg.AtmosphereDecay or Color3.fromRGB(120, 150, 200),
		Haze = cfg.Haze or 1,
		Glare = cfg.Glare or 0,
	}):Play()
	TweenService:Create(colorCorrection, info, {
		TintColor = cfg.Tint or Color3.new(1, 1, 1),
		Saturation = cfg.Saturation or 0,
		Contrast = cfg.Contrast or 0,
	}):Play()
	sky.StarCount = cfg.StarCount or 2000
	sky.CelestialBodiesShown = (cfg.ClockTime or 14) > 5 and (cfg.ClockTime or 14) < 20
end

function WorldController.ApplyLocation()
	local loc = player:GetAttribute("Location") or "World:1"
	if loc == currentLocation then
		return
	end
	currentLocation = loc
	if loc == "Event" then
		local evId = ReplicatedStorage:GetAttribute("ActiveEvent")
		local ev = evId and Content.Event.Get(evId)
		if ev then
			applyLighting(ev.Lighting)
			C.Audio.SetTheme("Event_" .. ev.Id, ev.Music, "Sparkle")
			C.UI.WorldTitle("🎉 " .. ev.Name, ev.Palette.Accent)
		end
		C.Animals.SetWorld(nil)
		return
	end
	local id = tonumber(string.match(loc, "^World:(%d+)$")) or 1
	local world = World.Get(id)
	applyLighting(world.Lighting)
	C.Audio.SetTheme(world.Key, world.Music, world.Ambient)
	C.Animals.SetWorld(id)
	C.UI.WorldTitle("WORLD " .. id .. " · " .. world.Name, world.Palette.Accent)
end

------------------------------------------------------------------------------------------
-- Prompts
------------------------------------------------------------------------------------------
local function onPrompt(prompt: ProximityPrompt)
	local action = prompt:GetAttribute("Action")
	if not action then
		return
	end
	if action == "OpenMenu" then
		C.UI.Open(prompt:GetAttribute("Menu"), { World = prompt:GetAttribute("World"), Egg = prompt:GetAttribute("Egg") })
	elseif action == "Train" then
		local res = C.Data.Request("StartTraining", { Station = prompt:GetAttribute("Station") })
		if res.Ok then
			C.Audio.Play("Equip")
		end
	elseif action == "Gate" then
		local w = prompt:GetAttribute("World")
		local data = C.Data.Get()
		if data and data.Worlds.Unlocked[tostring(w)] then
			C.Data.Request("Travel", { World = w })
		else
			C.UI.Open("Gate", { World = w })
		end
	elseif action == "Travel" then
		C.Data.Request("Travel", { World = prompt:GetAttribute("World") })
	end
end

------------------------------------------------------------------------------------------
-- Gate displays
------------------------------------------------------------------------------------------
local function signatureAnimal(worldId: number)
	local best, bestIdx = nil, 0
	for _, def in ipairs(Content.Animal.ByWorld[worldId] or {}) do
		local idx = Content.Rarity.Index(def.Rarity)
		if idx <= 7 and idx > bestIdx then
			best, bestIdx = def, idx
		end
	end
	return best
end

local function buildGateGui(gateModel: Model)
	local display = gateModel:WaitForChild("GateDisplay", 10)
	local worldId = gateModel:GetAttribute("GateWorld")
	local world = worldId and World.Get(worldId)
	if not display or not world then
		return
	end
	local Lib = C.UI.Lib
	local gui = Instance.new("SurfaceGui")
	gui.Name = "GateGui"
	gui.Face = Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 22
	gui.MaxDistance = 260
	gui.Adornee = display
	gui.Parent = player:WaitForChild("PlayerGui")
	local panel = Lib.Panel({ Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(25, 24, 40), BackgroundTransparency = 0.15, Parent = gui })
	Lib.Text({ Size = UDim2.new(1, -20, 0.16, 0), Position = UDim2.new(0, 10, 0.02, 0), Text = "WORLD " .. world.Id .. " · " .. string.upper(world.Name), TextColor3 = world.Palette.Accent, Parent = panel })
	local animal = signatureAnimal(world.Id)
	local drinks = Content.Drink.GetByWorld(world.Id)
	if animal then
		Lib.Viewport({ Size = UDim2.new(0.34, 0, 0.5, 0), Position = UDim2.new(0.02, 0, 0.2, 0), Parent = panel }, function()
			return ModelFactory.BuildAnimal(animal, 0, { NoFx = true }).Model
		end)
	end
	if drinks[#drinks] then
		Lib.Viewport({ Size = UDim2.new(0.16, 0, 0.36, 0), Position = UDim2.new(0.34, 0, 0.3, 0), Parent = panel }, function()
			return ModelFactory.BuildDrink(drinks[#drinks], { NoFx = true })
		end)
	end
	Lib.Text({ Size = UDim2.new(0.48, 0, 0.12, 0), Position = UDim2.new(0.02, 0, 0.72, 0), Text = world.Description, TextColor3 = Color3.fromRGB(220, 220, 240), TextWrapped = true, Parent = panel })
	local rows = {}
	local labels = { { "Power", "💪 Throw Power" }, { "Cash", "💵 Cash" }, { "Species", "🐾 Species" } }
	for i, l in ipairs(labels) do
		local _, set = Lib.Progress({ Size = UDim2.new(0.45, 0, 0.13, 0), Position = UDim2.new(0.52, 0, 0.18 + (i - 1) * 0.19, 0), Color = Color3.fromRGB(90, 220, 120), Parent = panel })
		Lib.Text({ Size = UDim2.new(0.45, 0, 0.06, 0), Position = UDim2.new(0.52, 0, 0.12 + (i - 1) * 0.19, 0), Text = l[2], TextXAlignment = Enum.TextXAlignment.Left, Parent = panel })
		rows[l[1]] = set
	end
	local status = Lib.Text({ Size = UDim2.new(0.45, 0, 0.14, 0), Position = UDim2.new(0.52, 0, 0.8, 0), Text = "", Parent = panel })
	gates[gateModel] = { Gui = gui, Rows = rows, Status = status, World = world }
end

local function refreshGates()
	local data = C.Data.Get()
	if not data then
		return
	end
	for gateModel, g in pairs(gates) do
		if not gateModel.Parent then
			g.Gui:Destroy()
			gates[gateModel] = nil
		else
			local w = g.World
			local req = w.Requirements
			local unlocked = data.Worlds.Unlocked[tostring(w.Id)] == true
			local species = Formulas.DiscoveredCount(data, w.Id - 1)
			g.Rows.Power(unlocked and 1 or data.ThrowPower / math.max(req.Power, 1), Format.Number(math.min(data.ThrowPower, req.Power)) .. " / " .. Format.Number(req.Power))
			g.Rows.Cash(unlocked and 1 or data.Cash / math.max(req.Cash, 1), Format.Number(math.min(data.Cash, req.Cash)) .. " / " .. Format.Number(req.Cash))
			g.Rows.Species(unlocked and 1 or species / math.max(req.Species, 1), math.min(species, req.Species) .. " / " .. req.Species)
			if unlocked then
				g.Status.Text = "✅ UNLOCKED — Enter!"
				g.Status.TextColor3 = Color3.fromRGB(120, 255, 140)
				if not g.Opened then
					g.Opened = true
					WorldController.OpenGateDoors(gateModel, true)
				end
			else
				local ok = Formulas.CanUnlockWorld(data, w.Id)
				g.Status.Text = ok and "✨ READY! Press E to unlock" or "🔒 Requirements not met"
				g.Status.TextColor3 = ok and Color3.fromRGB(255, 230, 100) or Color3.fromRGB(255, 140, 140)
			end
		end
	end
end

function WorldController.OpenGateDoors(gateModel: Model, instant)
	local l, r, glow = gateModel:FindFirstChild("DoorL"), gateModel:FindFirstChild("DoorR"), gateModel:FindFirstChild("Glow")
	if not l or not r then
		return
	end
	local t = instant and 0 or 1.6
	local info = TweenInfo.new(t, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	if not l:GetAttribute("Opened") then
		l:SetAttribute("Opened", true)
		TweenService:Create(l, info, { CFrame = l.CFrame * CFrame.new(-11, 0, 0), Transparency = 0.6 }):Play()
		TweenService:Create(r, info, { CFrame = r.CFrame * CFrame.new(11, 0, 0), Transparency = 0.6 }):Play()
		l.CanCollide = false
		r.CanCollide = false
	end
	if glow and not instant then
		TweenService:Create(glow, TweenInfo.new(0.4), { Transparency = 0 }):Play()
		task.delay(1.2, function()
			TweenService:Create(glow, TweenInfo.new(1), { Transparency = 0.6 }):Play()
		end)
	end
end

local function onFx(msg)
	if type(msg) ~= "table" then
		return
	end
	if msg.Type == "GateOpen" then
		for gateModel in pairs(gates) do
			if gateModel:GetAttribute("GateWorld") == msg.World then
				WorldController.OpenGateDoors(gateModel, false)
				local door = gateModel:FindFirstChild("DoorL")
				if door then
					C.Effects.Shockwave(door.Position - Vector3.new(0, 16, 0), World.Get(msg.World).Palette.Accent, 60)
				end
			end
		end
		C.Audio.Play("GateOpen")
		C.Effects.Shake(0.6, 1.2)
		C.UI.Banner("🌍 " .. World.Get(msg.World).Name .. " UNLOCKED!", World.Get(msg.World).Palette.Accent)
	elseif msg.Type == "Travel" then
		C.Audio.Play("Teleport")
		C.UI.Fade(0.35)
	elseif msg.Type == "Teleport" then
		C.Audio.Play("Teleport")
		C.UI.Fade(0.25)
	elseif msg.Type == "Secret" then
		C.Audio.Play("Secret")
		C.Effects.Shockwave(msg.Position, Color3.fromRGB(200, 120, 255), 30)
	elseif msg.Type == "BossSpawn" then
		C.Audio.Play("BossSpawn")
		if player:GetAttribute("World") == msg.World then
			C.Effects.Shake(1, 1.5)
		end
	elseif msg.Type == "Rebirth" then
		C.Audio.Play("Rebirth")
		C.UI.RebirthCinematic(msg.Rebirths, msg.Tokens)
	elseif msg.Type == "Fusion" then
		C.UI.FusionCinematic(msg.Id, msg.Tier, msg.Count)
	elseif msg.Type == "PetFusion" then
		C.Audio.Play("Fusion")
		local def = Content.Pet.Get(msg.Id)
		C.UI.Banner("✨ " .. Content.Pet.Tiers[msg.Tier + 1].Name .. " " .. (def and def.Name or "Pet") .. "!", Color3.fromRGB(255, 210, 80))
	elseif msg.Type == "TradeInvite" or msg.Type == "TradeUpdate" or msg.Type == "TradeClosed" then
		C.UI.OnTrade(msg)
	end
end

function WorldController.Init(registry)
	C = registry
end

function WorldController.Start()
	ensureEffects()
	ProximityPromptService.PromptTriggered:Connect(onPrompt)
	player:GetAttributeChangedSignal("Location"):Connect(WorldController.ApplyLocation)
	Net.Get("Fx").OnClientEvent:Connect(onFx)
	local function addGate(m)
		task.spawn(buildGateGui, m)
	end
	for _, g in ipairs(CollectionService:GetTagged("WorldGate")) do
		addGate(g)
	end
	CollectionService:GetInstanceAddedSignal("WorldGate"):Connect(addGate)
	task.spawn(function()
		while true do
			task.wait(0.6)
			refreshGates()
		end
	end)
	C.Data.Ready:Connect(function()
		WorldController.ApplyLocation()
	end)
end

return WorldController
