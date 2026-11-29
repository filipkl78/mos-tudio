--!nonstrict
-- WorldBuilder: generates all 10 worlds (hub, 6-zone throwing field, scenery, stations,
-- shops, eggs, quest board, gate, secrets), the lobby extras and the event area.
-- Generation is deterministic (seeded) so every server builds identical maps.
-- A world that already exists in Workspace.Worlds with attribute Handcrafted = true is
-- left untouched, so you can replace any generated map with a hand-built one.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Format = require(Shared.Util.Format)
local ModelFactory = require(Shared.Visual.ModelFactory)
local Decor = require(script.Parent.Decor)

local World = Content.World
local Training = Content.Training
local EventConfig = Content.Event

local WorldBuilder = {}
local S
local worldsFolder
local leaderboardParts = {}

local SMOOTH = Enum.Material.SmoothPlastic
local NEON = Enum.Material.Neon
local VERT = CFrame.Angles(0, 0, math.pi / 2)
local FONT = Enum.Font.FredokaOne

local function P(parent, shape, size, cf, color, material, collide, extra)
	local p
	if shape == "Wedge" then
		p = Instance.new("WedgePart")
	else
		p = Instance.new("Part")
		-- Roblox balls/cylinders are always round: non-uniform decorative ones become meshes
		local ellipse = (shape == "Ball" and (math.abs(size.X - size.Y) > 0.01 or math.abs(size.X - size.Z) > 0.01))
			or (shape == "Cyl" and math.abs(size.Y - size.Z) > 0.01)
		if ellipse and collide ~= true then
			local m = Instance.new("SpecialMesh")
			m.MeshType = Enum.MeshType.Sphere
			m.Parent = p
		elseif shape == "Ball" then
			p.Shape = Enum.PartType.Ball
			local d = math.min(size.X, size.Y, size.Z)
			size = Vector3.new(d, d, d)
		elseif shape == "Cyl" then
			p.Shape = Enum.PartType.Cylinder
			local d = math.min(size.Y, size.Z)
			size = Vector3.new(size.X, d, d)
		end
	end
	p.Anchored = true
	p.CanCollide = collide == true
	p.CanQuery = collide == true
	p.CanTouch = false
	p.CastShadow = collide == true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or SMOOTH
	if extra then
		for k, v in pairs(extra) do
			p[k] = v
		end
	end
	p.Parent = parent
	return p
end

-- yaw (radians) that turns a builder's local front (-Z) toward `target`
local function facing(pos: Vector3, target: Vector3): number
	local d = target - pos
	return math.atan2(-d.X, -d.Z)
end

local function model(parent, name)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function surfaceText(part, face, text, color, bg, strokeColor)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face or Enum.NormalId.Front
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 20
	gui.Parent = part
	local t = Instance.new("TextLabel")
	t.Size = UDim2.fromScale(1, 1)
	t.BackgroundTransparency = bg and 0 or 1
	t.BackgroundColor3 = bg or Color3.new()
	t.Font = FONT
	t.TextScaled = true
	t.Text = text
	t.TextColor3 = color or Color3.new(1, 1, 1)
	t.TextStrokeTransparency = 0
	t.TextStrokeColor3 = strokeColor or Color3.fromRGB(20, 20, 30)
	t.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.05, 0)
	pad.PaddingRight = UDim.new(0.05, 0)
	pad.Parent = t
	return t, gui
end

local function billboard(part, lines, size, offset, maxDist)
	local gui = Instance.new("BillboardGui")
	gui.Size = size or UDim2.fromOffset(260, 90)
	gui.StudsOffset = offset or Vector3.new(0, 6, 0)
	gui.MaxDistance = maxDist or 80
	gui.LightInfluence = 0
	gui.Parent = part
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.Parent = gui
	for _, line in ipairs(lines) do
		local t = Instance.new("TextLabel")
		t.BackgroundTransparency = 1
		t.Size = UDim2.new(1, 0, line.H or 0.33, 0)
		t.Font = FONT
		t.TextScaled = true
		t.Text = line.Text
		t.TextColor3 = line.Color or Color3.new(1, 1, 1)
		t.TextStrokeTransparency = 0
		t.Parent = gui
	end
	return gui
end

local function prompt(part, actionText, objectText, attrs, holdDuration, distance)
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = actionText
	pp.ObjectText = objectText or ""
	pp.HoldDuration = holdDuration or 0
	pp.MaxActivationDistance = distance or 14
	pp.RequiresLineOfSight = false
	pp.KeyboardKeyCode = Enum.KeyCode.E
	pp.GamepadKeyCode = Enum.KeyCode.ButtonX
	pp.Style = Enum.ProximityPromptStyle.Default
	for k, v in pairs(attrs or {}) do
		pp:SetAttribute(k, v)
	end
	pp.Parent = part
	return pp
end

------------------------------------------------------------------------------------------
-- Hub features
------------------------------------------------------------------------------------------
local function buildThrowPad(parent, pos: Vector3, pal)
	local pad = model(parent, "ThrowPad")
	local base = P(pad, "Cyl", Vector3.new(1, 38, 38), CFrame.new(pos + Vector3.new(0, 0.55, 0)) * VERT, pal.HubTrim, SMOOTH, true)
	base.Name = "Pad"
	P(pad, "Cyl", Vector3.new(1.1, 32, 32), CFrame.new(pos + Vector3.new(0, 0.6, 0)) * VERT, pal.Accent, NEON, false, { Transparency = 0.35 })
	P(pad, "Cyl", Vector3.new(1.15, 26, 26), CFrame.new(pos + Vector3.new(0, 0.62, 0)) * VERT, pal.HubTrim, SMOOTH)
	for i = 0, 2 do
		P(pad, "Wedge", Vector3.new(6, 0.3, 4), CFrame.new(pos + Vector3.new(0, 1.2, 6 + i * 5)) * CFrame.Angles(0, math.pi, 0), Color3.new(1, 1, 1), NEON)
	end
	billboard(base, {
		{ Text = "🥤 THROW ZONE", Color = Color3.fromRGB(255, 235, 120), H = 0.6 },
		{ Text = "Hold & release to throw!", H = 0.4 },
	}, UDim2.fromOffset(320, 80), Vector3.new(0, 9, 0), 120)
	local e = Instance.new("ParticleEmitter")
	e.Rate = 6
	e.Lifetime = NumberRange.new(1.5, 2.5)
	e.Speed = NumberRange.new(2, 4)
	e.Size = NumberSequence.new(0.8, 0)
	e.LightEmission = 1
	e.Color = ColorSequence.new(pal.Accent)
	e.Shape = Enum.ParticleEmitterShape.Cylinder
	e.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	e.Parent = base
	pad:SetAttribute("ThrowPad", true)
	return pad
end

local function stationModel(parent, station, pos: Vector3, pal)
	local m = model(parent, station.Id)
	m:SetAttribute("StationId", station.Id)
	local metal = Color3.fromRGB(90, 95, 110)
	local accent = pal.HubTrim
	local base = P(m, "Block", Vector3.new(16, 0.6, 14), CFrame.new(pos + Vector3.new(0, 0.6, 0)), Color3.fromRGB(45, 45, 55), Enum.Material.Rubber, true)
	base.Name = "Mat"
	local t = station.Type
	if t == "PullUp" then
		for _, x in ipairs({ -5, 5 }) do
			P(m, "Block", Vector3.new(1.2, 12, 1.2), CFrame.new(pos + Vector3.new(x, 6.6, 0)), metal, Enum.Material.Metal, true)
		end
		P(m, "Cyl", Vector3.new(11, 0.8, 0.8), CFrame.new(pos + Vector3.new(0, 12.4, 0)), accent, Enum.Material.Metal)
	elseif t == "Dumbbell" then
		P(m, "Block", Vector3.new(10, 3, 3), CFrame.new(pos + Vector3.new(0, 2.4, 3)), metal, Enum.Material.Metal, true)
		for i = -1, 1 do
			local c = pos + Vector3.new(i * 3, 4.6, 3)
			P(m, "Cyl", Vector3.new(2, 0.4, 0.4), CFrame.new(c), Color3.fromRGB(200, 200, 210), Enum.Material.Metal)
			for _, dx in ipairs({ -1, 1 }) do
				P(m, "Cyl", Vector3.new(0.5, 1.4, 1.4), CFrame.new(c + Vector3.new(dx, 0, 0)), accent, SMOOTH)
			end
		end
		P(m, "Block", Vector3.new(3, 1.6, 7), CFrame.new(pos + Vector3.new(0, 1.7, -3)), Color3.fromRGB(40, 40, 50), Enum.Material.Fabric, true)
	elseif t == "Weights" then
		P(m, "Block", Vector3.new(1, 10, 1), CFrame.new(pos + Vector3.new(-3, 5.6, 2)), metal, Enum.Material.Metal, true)
		P(m, "Block", Vector3.new(1, 10, 1), CFrame.new(pos + Vector3.new(3, 5.6, 2)), metal, Enum.Material.Metal, true)
		P(m, "Block", Vector3.new(7, 1, 1), CFrame.new(pos + Vector3.new(0, 10.6, 2)), metal, Enum.Material.Metal)
		for i = 0, 5 do
			P(m, "Block", Vector3.new(4, 0.7, 2.5), CFrame.new(pos + Vector3.new(0, 1.4 + i * 0.8, 2)), i % 2 == 0 and accent or Color3.fromRGB(60, 60, 70), Enum.Material.Metal)
		end
		P(m, "Block", Vector3.new(3, 1, 5), CFrame.new(pos + Vector3.new(0, 2.2, -2.5)), Color3.fromRGB(40, 40, 50), Enum.Material.Fabric, true)
	elseif t == "Power" then
		P(m, "Block", Vector3.new(1.2, 14, 1.2), CFrame.new(pos + Vector3.new(0, 7.6, 4)), metal, Enum.Material.Metal, true)
		P(m, "Block", Vector3.new(1, 1, 6), CFrame.new(pos + Vector3.new(0, 14, 1.5)), metal, Enum.Material.Metal)
		P(m, "Cyl", Vector3.new(7, 3.4, 3.4), CFrame.new(pos + Vector3.new(0, 8.8, -1)) * VERT, accent, Enum.Material.Fabric)
	else -- Cosmic
		local orb = P(m, "Ball", Vector3.new(4, 4, 4), CFrame.new(pos + Vector3.new(0, 9, 0)), pal.Accent, NEON)
		for i = 0, 7 do
			local a = i / 8 * math.pi * 2
			P(m, "Block", Vector3.new(1, 1, 1), CFrame.new(pos + Vector3.new(math.cos(a) * 5, 9, math.sin(a) * 5)), accent, NEON)
		end
		P(m, "Cyl", Vector3.new(1, 12, 12), CFrame.new(pos + Vector3.new(0, 1.2, 0)) * VERT, accent, NEON, false, { Transparency = 0.3 })
		local l = Instance.new("PointLight")
		l.Color = pal.Accent
		l.Range = 18
		l.Parent = orb
	end
	billboard(base, {
		{ Text = station.Name, Color = Color3.fromRGB(255, 235, 140), H = 0.4 },
		{ Text = "+" .. Format.Number(station.Gain) .. " 💪 / rep", H = 0.3 },
		{ Text = station.RequiredPower > 0 and ("Requires " .. Format.Number(station.RequiredPower) .. " Power") or "No requirement", Color = Color3.fromRGB(200, 220, 255), H = 0.3 },
	}, UDim2.fromOffset(240, 84), Vector3.new(0, 15, 0), 70)
	prompt(base, "Train", station.Name, { Action = "Train", Station = station.Id }, 0, 14)
	CollectionService:AddTag(m, "TrainingStation")
	return m
end

local function stall(parent, name, pos: Vector3, title: string, colorA: Color3, colorB: Color3, attrs, actionText, rotY)
	local m = model(parent, name)
	local cf = CFrame.new(pos) * CFrame.Angles(0, rotY or 0, 0)
	local counter = P(m, "Block", Vector3.new(20, 4, 6), cf * CFrame.new(0, 2.6, 0), Color3.fromRGB(150, 100, 60), Enum.Material.Wood, true)
	counter.Name = "Counter"
	for _, x in ipairs({ -9.5, 9.5 }) do
		P(m, "Block", Vector3.new(1, 12, 1), cf * CFrame.new(x, 6.6, 2.5), Color3.fromRGB(240, 240, 240), SMOOTH, true)
	end
	for i = 0, 5 do
		P(m, "Wedge", Vector3.new(3.4, 2, 8), cf * CFrame.new(-8.5 + i * 3.4, 13.4, -0.5), i % 2 == 0 and colorA or colorB, SMOOTH)
	end
	local sign = P(m, "Block", Vector3.new(16, 3.4, 0.6), cf * CFrame.new(0, 16, 2.5), colorA, SMOOTH)
	surfaceText(sign, Enum.NormalId.Back, title, Color3.new(1, 1, 1))
	surfaceText(sign, Enum.NormalId.Front, title, Color3.new(1, 1, 1))
	prompt(counter, actionText or "Open", title, attrs, 0, 16)
	return m, counter, cf
end

local function buildDrinkShop(parent, world, pos: Vector3)
	local pal = world.Palette
	local m, counter, cf = stall(parent, "DrinkShop", pos, "🥤 DRINK SHOP", pal.Accent, Color3.new(1, 1, 1), { Action = "OpenMenu", Menu = "Drinks", World = world.Id }, "Shop", math.pi / 2)
	local drinks = Content.Drink.GetByWorld(world.Id)
	for i, d in ipairs(drinks) do
		local dm = ModelFactory.BuildDrink(d, { Scale = 1.6, NoFx = true })
		dm:PivotTo(cf * CFrame.new(-7.5 + (i - 1) * 3, 5.6, -1))
		for _, p in ipairs(dm:GetDescendants()) do
			if p:IsA("BasePart") then
				p.CanCollide = false
				p.CanQuery = false
			end
		end
		dm.Parent = m
	end
	counter:SetAttribute("ShopWorld", world.Id)
	return m
end

local function eggFor(worldId: number)
	for _, id in ipairs(Content.Pet.EggOrder) do
		local e = Content.Pet.GetEgg(id)
		if e.Currency == "Cash" and e.World == worldId then
			return e
		end
	end
	return nil
end

local function buildEggStation(parent, world, pos: Vector3, eggDef, label)
	if not eggDef then
		return
	end
	local m = model(parent, "EggStation")
	local pal = world.Palette or {}
	local base = P(m, "Cyl", Vector3.new(3, 14, 14), CFrame.new(pos + Vector3.new(0, 1.5, 0)) * VERT, pal.HubTrim or Color3.new(1, 1, 1), SMOOTH, true)
	P(m, "Cyl", Vector3.new(3.2, 10, 10), CFrame.new(pos + Vector3.new(0, 1.6, 0)) * VERT, pal.Accent or Color3.new(1, 1, 1), NEON, false, { Transparency = 0.4 })
	local egg = ModelFactory.BuildEgg(eggDef, { Scale = 3 })
	egg:PivotTo(CFrame.new(pos + Vector3.new(0, 6.2, 0)))
	egg.Parent = m
	local costText = eggDef.Currency == "Gems" and (Format.Number(eggDef.Cost) .. " 💎") or (eggDef.Currency == "EventTokens" and (eggDef.Cost .. " tokens") or ("$" .. Format.Number(Content.Pet.GetEggCost(eggDef))))
	billboard(base, {
		{ Text = "🥚 " .. (label or eggDef.Name), Color = Color3.fromRGB(255, 240, 160), H = 0.55 },
		{ Text = costText, H = 0.45 },
	}, UDim2.fromOffset(240, 70), Vector3.new(0, 14, 0), 80)
	prompt(base, "Hatch", eggDef.Name, { Action = "OpenMenu", Menu = "Eggs", Egg = eggDef.Id }, 0, 16)
	return m
end

local function buildQuestBoard(parent, world, pos: Vector3)
	local m = model(parent, "QuestBoard")
	for _, x in ipairs({ -6, 6 }) do
		P(m, "Block", Vector3.new(1, 10, 1), CFrame.new(pos + Vector3.new(x, 5, 0)), Color3.fromRGB(120, 80, 50), Enum.Material.Wood, true)
	end
	local board = P(m, "Block", Vector3.new(13, 7, 0.6), CFrame.new(pos + Vector3.new(0, 7, 0)), Color3.fromRGB(170, 120, 70), Enum.Material.Wood, true)
	surfaceText(board, Enum.NormalId.Back, "📜 QUESTS", Color3.fromRGB(255, 240, 180))
	surfaceText(board, Enum.NormalId.Front, "📜 QUESTS", Color3.fromRGB(255, 240, 180))
	prompt(board, "Quests", world.Name, { Action = "OpenMenu", Menu = "Quests" }, 0, 14)
	return m
end

local function buildGate(parent, world, pos: Vector3)
	local nextWorld = World.Get(world.Id + 1)
	if not nextWorld then
		return nil
	end
	local m = model(parent, "Gate")
	m:SetAttribute("GateWorld", nextWorld.Id)
	local np = nextWorld.Palette
	local stone = world.Palette.HubTrim
	for _, x in ipairs({ -15, 15 }) do
		P(m, "Block", Vector3.new(8, 40, 8), CFrame.new(pos + Vector3.new(x, 20, 0)), stone, Enum.Material.Slate, true)
		P(m, "Ball", Vector3.new(6, 6, 6), CFrame.new(pos + Vector3.new(x, 43, 0)), np.Accent, NEON)
	end
	P(m, "Block", Vector3.new(40, 8, 8), CFrame.new(pos + Vector3.new(0, 42, 0)), stone, Enum.Material.Slate, true)
	local doorL = P(m, "Block", Vector3.new(11, 36, 1.5), CFrame.new(pos + Vector3.new(-5.5, 18, 0)), np.Ground, Enum.Material.Glass, true, { Transparency = 0.15 })
	doorL.Name = "DoorL"
	local doorR = P(m, "Block", Vector3.new(11, 36, 1.5), CFrame.new(pos + Vector3.new(5.5, 18, 0)), np.Ground, Enum.Material.Glass, true, { Transparency = 0.15 })
	doorR.Name = "DoorR"
	local glow = P(m, "Block", Vector3.new(22, 36, 0.5), CFrame.new(pos + Vector3.new(0, 18, 1.2)), np.Accent, NEON, false, { Transparency = 0.6 })
	glow.Name = "Glow"
	local display = P(m, "Block", Vector3.new(30, 18, 1), CFrame.new(pos + Vector3.new(0, 20, 4)) * CFrame.Angles(0, math.pi, 0), Color3.fromRGB(20, 20, 30), SMOOTH, false, { Transparency = 1 })
	display.Name = "GateDisplay"
	local title = P(m, "Block", Vector3.new(36, 5, 1), CFrame.new(pos + Vector3.new(0, 42, 4.6)) * CFrame.Angles(0, math.pi, 0), stone, SMOOTH)
	surfaceText(title, Enum.NormalId.Front, "WORLD " .. nextWorld.Id .. " — " .. string.upper(nextWorld.Name), Color3.fromRGB(255, 240, 160))
	local req = nextWorld.Requirements
	billboard(doorL, {
		{ Text = "🔒 " .. nextWorld.Name, Color = np.Accent, H = 0.4 },
		{ Text = "💪 " .. Format.Number(req.Power) .. "   💵 " .. Format.Number(req.Cash), H = 0.3 },
		{ Text = "🐾 Discover " .. req.Species .. " species in " .. world.Name, H = 0.3 },
	}, UDim2.fromOffset(340, 100), Vector3.new(5.5, 26, 0), 140)
	prompt(doorL, "Unlock / Enter", nextWorld.Name, { Action = "Gate", World = nextWorld.Id }, 0, 24)
	CollectionService:AddTag(m, "WorldGate")
	return m
end

local function portal(parent, name, pos: Vector3, color: Color3, label: string, attrs, rotY)
	local m = model(parent, name)
	local cf = CFrame.new(pos) * CFrame.Angles(0, rotY or 0, 0)
	for i = 0, 15 do
		local a = i / 16 * math.pi * 2
		P(m, "Block", Vector3.new(2, 2, 2), cf * CFrame.new(math.cos(a) * 8, 9 + math.sin(a) * 8, 0) * CFrame.Angles(0, 0, a), color, NEON)
	end
	local center = P(m, "Cyl", Vector3.new(0.5, 15, 15), cf * CFrame.new(0, 9, 0) * CFrame.Angles(0, math.pi / 2, 0), color, NEON, false, { Transparency = 0.55 })
	center.Name = "PortalCore"
	P(m, "Cyl", Vector3.new(1, 18, 18), CFrame.new(pos + Vector3.new(0, 0.6, 0)) * VERT, Color3.fromRGB(60, 60, 70), SMOOTH, true)
	billboard(center, { { Text = label, Color = Color3.new(1, 1, 1), H = 1 } }, UDim2.fromOffset(220, 40), Vector3.new(0, 11, 0), 90)
	prompt(center, "Travel", label, attrs, 0, 16)
	local e = Instance.new("ParticleEmitter")
	e.Rate = 10
	e.Lifetime = NumberRange.new(1, 2)
	e.Speed = NumberRange.new(1, 3)
	e.Size = NumberSequence.new(1, 0)
	e.LightEmission = 1
	e.Color = ColorSequence.new(color)
	e.Parent = center
	return m
end

------------------------------------------------------------------------------------------
-- Lobby extras
------------------------------------------------------------------------------------------
local function buildLeaderboards(parent, world, centre: Vector3)
	local xs = { -135, -90, -45, 45, 90, 135 }
	for i, cfg in ipairs(Content.Game.Leaderboards) do
		local pos = centre + Vector3.new(xs[i], 0, 0)
		local m = model(parent, "LB_" .. cfg.Id)
		for _, x in ipairs({ -16, 16 }) do
			P(m, "Block", Vector3.new(1.5, 30, 1.5), CFrame.new(pos + Vector3.new(x, 15, 0)), Color3.fromRGB(60, 60, 75), Enum.Material.Metal, true)
		end
		local board = P(m, "Block", Vector3.new(32, 24, 1), CFrame.new(pos + Vector3.new(0, 18, 0)), Color3.fromRGB(25, 25, 40), SMOOTH, true)
		board.Name = "Board"
		local gui = Instance.new("SurfaceGui")
		gui.Face = Enum.NormalId.Back
		gui.LightInfluence = 0
		gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
		gui.PixelsPerStud = 18
		gui.Parent = board
		local frame = Instance.new("Frame")
		frame.Size = UDim2.fromScale(1, 1)
		frame.BackgroundColor3 = Color3.fromRGB(25, 25, 45)
		frame.Parent = gui
		local layout = Instance.new("UIListLayout")
		layout.Padding = UDim.new(0, 4)
		layout.Parent = frame
		local title = Instance.new("TextLabel")
		title.Name = "Title"
		title.Size = UDim2.new(1, 0, 0.14, 0)
		title.BackgroundColor3 = Color3.fromRGB(255, 190, 40)
		title.Font = FONT
		title.TextScaled = true
		title.Text = cfg.Icon .. " " .. cfg.Name
		title.TextColor3 = Color3.new(1, 1, 1)
		title.TextStrokeTransparency = 0
		title.Parent = frame
		local rows = {}
		for r = 1, 10 do
			local row = Instance.new("TextLabel")
			row.Name = "Row" .. r
			row.Size = UDim2.new(1, 0, 0.078, 0)
			row.BackgroundTransparency = r % 2 == 0 and 0.85 or 1
			row.BackgroundColor3 = Color3.new(1, 1, 1)
			row.Font = FONT
			row.TextScaled = true
			row.TextXAlignment = Enum.TextXAlignment.Left
			row.TextColor3 = r == 1 and Color3.fromRGB(255, 215, 60) or (r == 2 and Color3.fromRGB(220, 225, 235) or (r == 3 and Color3.fromRGB(230, 150, 90) or Color3.new(1, 1, 1)))
			row.Text = ("  #%d  ---"):format(r)
			row.Parent = frame
			rows[r] = row
		end
		leaderboardParts[cfg.Id] = rows
	end
end

function WorldBuilder.UpdateLeaderboard(cfg, list, fmt)
	local rows = leaderboardParts[cfg.Id]
	if not rows then
		return
	end
	fmt = fmt or Format
	for r = 1, 10 do
		local e = list[r]
		if e then
			local value = cfg.Id == "Distance" and fmt.Distance(e.Value) or fmt.Number(e.Value)
			rows[r].Text = ("  #%d  %s — %s"):format(r, e.Name, value)
		else
			rows[r].Text = ("  #%d  ---"):format(r)
		end
	end
end

local function buildLobbyExtras(parent, world, layout)
	local O = world.Origin
	local pal = world.Palette
	-- Fusion Lab
	-- a round lab with a glass dome, a glowing fusion core and two bubbling tanks; the
	-- entrance faces the hub centre
	local lab = model(parent, "FusionLab")
	local lp = O + layout.FusionLab
	local cf = CFrame.new(lp) * CFrame.Angles(0, facing(lp, O), 0)
	local white = Color3.fromRGB(236, 240, 250)
	local purple = Color3.fromRGB(130, 90, 255)
	local cyan = Color3.fromRGB(80, 220, 255)
	local metal = Color3.fromRGB(120, 126, 145)
	P(lab, "Cyl", Vector3.new(1.2, 44, 44), cf * CFrame.new(0, 0.6, 0) * VERT, Color3.fromRGB(58, 62, 80), SMOOTH, true)
	P(lab, "Cyl", Vector3.new(1.25, 40, 40), cf * CFrame.new(0, 0.62, 0) * VERT, purple, NEON, false, { Transparency = 0.55 })
	P(lab, "Cyl", Vector3.new(12, 26, 26), cf * CFrame.new(0, 7, 2) * VERT, white, SMOOTH, true)
	P(lab, "Cyl", Vector3.new(1.6, 26.6, 26.6), cf * CFrame.new(0, 9.5, 2) * VERT, purple, SMOOTH)
	P(lab, "Cyl", Vector3.new(0.7, 27.2, 27.2), cf * CFrame.new(0, 13.1, 2) * VERT, cyan, NEON)
	P(lab, "Ball", Vector3.new(24, 17, 24), cf * CFrame.new(0, 13, 2), Color3.fromRGB(160, 225, 255), Enum.Material.Glass, false, { Transparency = 0.45 })
	local labCore = P(lab, "Ball", Vector3.new(6, 6, 6), cf * CFrame.new(0, 17.5, 2), Color3.fromRGB(255, 120, 255), NEON)
	for k = 0, 1 do
		P(lab, "Cyl", Vector3.new(0.4, 10, 10), cf * CFrame.new(0, 17.5, 2) * CFrame.Angles(k * 1.1 + 0.4, k * 0.9, 0), cyan, NEON, false, { Transparency = 0.2 })
	end
	Decor.Sparkle(labCore, Color3.fromRGB(255, 180, 255), 6)
	-- entrance
	for _, x in ipairs({ -5.2, 5.2 }) do
		P(lab, "Block", Vector3.new(2, 11, 2.4), cf * CFrame.new(x, 6.7, -11.2), purple, SMOOTH, true)
	end
	P(lab, "Block", Vector3.new(12.4, 2, 2.4), cf * CFrame.new(0, 12.7, -11.2), purple, SMOOTH)
	local labDoor = P(lab, "Block", Vector3.new(8.4, 10, 0.6), cf * CFrame.new(0, 6.2, -11.6), Color3.fromRGB(80, 200, 255), NEON, false, { Transparency = 0.35 })
	local labSign = P(lab, "Block", Vector3.new(20, 3.6, 0.6), cf * CFrame.new(0, 15.6, -10.4), Color3.fromRGB(110, 70, 240), SMOOTH)
	surfaceText(labSign, Enum.NormalId.Front, "🧪 FUSION LAB", Color3.new(1, 1, 1))
	-- bubbling tanks connected by pipes
	for _, side in ipairs({ -1, 1 }) do
		local tc = cf * CFrame.new(side * 17.5, 0, 2)
		local liquid = side < 0 and Color3.fromRGB(120, 255, 140) or Color3.fromRGB(255, 110, 230)
		P(lab, "Cyl", Vector3.new(1.2, 8, 8), tc * CFrame.new(0, 1.8, 0) * VERT, metal, Enum.Material.Metal, true)
		P(lab, "Cyl", Vector3.new(13, 6.4, 6.4), tc * CFrame.new(0, 8.4, 0) * VERT, Color3.fromRGB(200, 235, 255), Enum.Material.Glass, false, { Transparency = 0.5 })
		local fluid = P(lab, "Cyl", Vector3.new(10, 5.4, 5.4), tc * CFrame.new(0, 7.4, 0) * VERT, liquid, NEON, false, { Transparency = 0.15 })
		P(lab, "Cyl", Vector3.new(1, 7, 7), tc * CFrame.new(0, 15.2, 0) * VERT, metal, Enum.Material.Metal)
		P(lab, "Cyl", Vector3.new(4.6, 1.4, 1.4), tc * CFrame.new(-side * 3.6, 12, 0), metal, Enum.Material.Metal)
		Decor.Sparkle(fluid, liquid, 3)
	end
	prompt(labDoor, "Fuse Animals", "Fusion Lab", { Action = "OpenMenu", Menu = "Fusion" }, 0, 16)

	-- Rebirth Altar
	local altar = model(parent, "RebirthAltar")
	local ap = O + layout.RebirthAltar
	P(altar, "Cyl", Vector3.new(2, 26, 26), CFrame.new(ap + Vector3.new(0, 1, 0)) * VERT, Color3.fromRGB(60, 40, 60), Enum.Material.Marble, true)
	P(altar, "Cyl", Vector3.new(2.2, 20, 20), CFrame.new(ap + Vector3.new(0, 1.1, 0)) * VERT, Color3.fromRGB(255, 120, 50), NEON, false, { Transparency = 0.3 })
	local core = P(altar, "Ball", Vector3.new(6, 6, 6), CFrame.new(ap + Vector3.new(0, 9, 0)), Color3.fromRGB(255, 140, 60), NEON)
	Decor.Fire(core, Color3.fromRGB(255, 220, 120))
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		P(altar, "Block", Vector3.new(2, 10, 2), CFrame.new(ap + Vector3.new(math.cos(a) * 11, 6, math.sin(a) * 11)), Color3.fromRGB(80, 50, 80), Enum.Material.Marble, true)
	end
	billboard(core, { { Text = "♻️ REBIRTH ALTAR", Color = Color3.fromRGB(255, 200, 120), H = 1 } }, UDim2.fromOffset(260, 44), Vector3.new(0, 6, 0), 90)
	prompt(core, "Rebirth", "Rebirth Altar", { Action = "OpenMenu", Menu = "Rebirth" }, 0, 18)

	-- Event portal + trading post + leaderboards
	portal(parent, "EventPortal", O + layout.EventPortal, Color3.fromRGB(255, 120, 220), "🎉 EVENT", { Action = "Travel", World = "Event" }, facing(O + layout.EventPortal, O))
	stall(parent, "TradingPost", O + layout.TradingPost, "🤝 TRADING", Color3.fromRGB(80, 200, 120), Color3.new(1, 1, 1), { Action = "OpenMenu", Menu = "Trade" }, "Trade", facing(O + layout.TradingPost, O))
	buildLeaderboards(parent, world, O + layout.Leaderboards)
	-- gem egg pedestals next to the egg station
	local gemEggs = { "GemEgg", "MegaGemEgg", "DivineGemEgg" }
	for i, id in ipairs(gemEggs) do
		buildEggStation(parent, world, O + layout.EggStation + Vector3.new(-28 * i, 0, 0), Content.Pet.GetEgg(id))
	end
	-- welcome sign
	local sign = P(parent, "Block", Vector3.new(60, 12, 1), CFrame.new(O + Vector3.new(0, 26, world.HubHalf - 70)) * CFrame.Angles(0, math.pi, 0), pal.HubTrim, SMOOTH)
	surfaceText(sign, Enum.NormalId.Front, "THROW DRINKS FOR ANIMALS", Color3.new(1, 1, 1))
end

------------------------------------------------------------------------------------------
-- Field
------------------------------------------------------------------------------------------
local function buildField(parent, world)
	local O = world.Origin
	local pal = world.Palette
	local field = model(parent, "Field")
	local zl = World.ZoneLength
	local z0 = world.HubHalf + World.FieldStart
	local fw = World.FieldWidth
	-- launch strip between hub and field
	P(field, "Block", Vector3.new(fw, 2, World.FieldStart + 4), CFrame.new(O + Vector3.new(0, -0.98, world.HubHalf + World.FieldStart / 2)), pal.Path, world.GroundMaterial, true)
	for z = 1, World.ZoneCount do
		local zoneStartZ = z0 + (z - 1) * zl
		local color = (z % 2 == 0 and pal.Ground2 or pal.Ground):Lerp(pal.Accent, (z - 1) * 0.035)
		P(field, "Block", Vector3.new(fw, 2, zl), CFrame.new(O + Vector3.new(0, -0.98, zoneStartZ + zl / 2)), color, world.GroundMaterial, true)
		-- zone arch
		local zone = world.Zones[z]
		for _, x in ipairs({ -fw / 2 + 4, fw / 2 - 4 }) do
			P(field, "Block", Vector3.new(4, 26, 4), CFrame.new(O + Vector3.new(x, 13, zoneStartZ)), pal.HubTrim, SMOOTH, true)
		end
		local beam = P(field, "Block", Vector3.new(fw - 4, 6, 2), CFrame.new(O + Vector3.new(0, 27, zoneStartZ)), pal.HubTrim, SMOOTH)
		surfaceText(beam, Enum.NormalId.Back, ("ZONE %d · %s · %s+"):format(z, string.upper(zone.Name), Format.Distance(zone.Start)), Color3.new(1, 1, 1))
		surfaceText(beam, Enum.NormalId.Front, ("ZONE %d · %s"):format(z, string.upper(zone.Name)), Color3.new(1, 1, 1))
		P(field, "Block", Vector3.new(fw - 4, 0.6, 1.2), CFrame.new(O + Vector3.new(0, 0.05, zoneStartZ)), pal.Accent, NEON, false, { Transparency = 0.2 })
		-- distance markers
		local nextStart = world.Zones[z + 1] and world.Zones[z + 1].Start or zone.Start * 1.6
		for q = 1, 3 do
			local d = zone.Start + (nextStart - zone.Start) * q / 4
			local post = P(field, "Block", Vector3.new(1, 5, 1), CFrame.new(O + Vector3.new(fw / 2 - 2, 2.5, zoneStartZ + zl * q / 4)), Color3.new(1, 1, 1), SMOOTH)
			local signPart = P(field, "Block", Vector3.new(7, 2.4, 0.4), CFrame.new(O + Vector3.new(fw / 2 - 2, 5.6, zoneStartZ + zl * q / 4)) * CFrame.Angles(0, math.pi, 0), pal.Accent, SMOOTH)
			surfaceText(signPart, Enum.NormalId.Front, Format.Distance(d), Color3.new(1, 1, 1))
			post.Name = "Marker"
		end
	end
	-- the end wall
	local endZ = z0 + zl * World.ZoneCount
	local wall = P(field, "Block", Vector3.new(fw + 40, 40, 6), CFrame.new(O + Vector3.new(0, 18, endZ + 6)), pal.HubTrim, Enum.Material.Slate, true)
	surfaceText(wall, Enum.NormalId.Front, "🏁 THE EDGE 🏁", Color3.fromRGB(255, 230, 120))
	field.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	return field
end

------------------------------------------------------------------------------------------
-- Secrets
------------------------------------------------------------------------------------------
local function darkerColor(c: Color3): Color3
	return c:Lerp(Color3.new(0, 0, 0), 0.3)
end

local function chestModel(parent, pos: Vector3, secretId: string, label: string, color: Color3)
	local m = model(parent, "SecretChest_" .. secretId)
	local base = P(m, "Block", Vector3.new(5, 3, 3.5), CFrame.new(pos + Vector3.new(0, 1.5, 0)), Color3.fromRGB(130, 80, 40), Enum.Material.Wood, true)
	P(m, "Block", Vector3.new(5.2, 1.4, 3.7), CFrame.new(pos + Vector3.new(0, 3.6, 0)), Color3.fromRGB(150, 95, 50), Enum.Material.Wood)
	P(m, "Block", Vector3.new(5.4, 0.4, 3.9), CFrame.new(pos + Vector3.new(0, 2.9, 0)), Color3.fromRGB(255, 200, 60), Enum.Material.Foil)
	P(m, "Block", Vector3.new(0.8, 1, 0.3), CFrame.new(pos + Vector3.new(0, 2.6, -1.9)), Color3.fromRGB(255, 200, 60), Enum.Material.Foil)
	Decor.Sparkle(base, color, 4)
	base:SetAttribute("SecretId", secretId)
	prompt(base, "Open", label, nil, 0.6, 10)
	CollectionService:AddTag(base, "SecretChest")
	return m
end

local function teleportPad(parent, pos: Vector3, target: Vector3, label: string, worldId, color)
	local pad = P(parent, "Cyl", Vector3.new(0.6, 8, 8), CFrame.new(pos + Vector3.new(0, 0.4, 0)) * VERT, color or Color3.fromRGB(150, 80, 255), NEON, false, { Transparency = 0.2 })
	pad:SetAttribute("TeleportTo", target)
	pad:SetAttribute("World", worldId)
	prompt(pad, "Enter", label, nil, 0.4, 10)
	CollectionService:AddTag(pad, "TeleportPad")
	return pad
end

local SECRET_STYLE = {
	TreeHollow = function(m, cf, pal)
		P(m, "Cyl", Vector3.new(40, 22, 22), cf * CFrame.new(0, 20, 0) * VERT, pal.Trunk, Enum.Material.Wood, true)
		P(m, "Ball", Vector3.new(50, 36, 50), cf * CFrame.new(0, 46, 0), pal.Leaves, Enum.Material.Grass)
		P(m, "Block", Vector3.new(7, 10, 1), cf * CFrame.new(0, 5, 11.2), Color3.fromRGB(15, 10, 10))
		return cf * CFrame.new(0, 0, 15)
	end,
}
local function genericEntrance(m, cf, pal, stoneColor, glowColor)
	P(m, "Block", Vector3.new(24, 20, 16), cf * CFrame.new(0, 10, 0), stoneColor, Enum.Material.Slate, true)
	P(m, "Block", Vector3.new(8, 11, 1), cf * CFrame.new(0, 5.5, 8.2), Color3.fromRGB(10, 8, 15))
	P(m, "Block", Vector3.new(9, 0.6, 1.2), cf * CFrame.new(0, 11.4, 8.4), glowColor, NEON)
	return cf * CFrame.new(0, 0, 12)
end

local function buildSecrets(parent, world)
	local O = world.Origin
	local pal = world.Palette
	local sec = world.Secret
	local fw = World.FieldWidth
	local zl = World.ZoneLength
	local z0 = world.HubHalf + World.FieldStart
	local secrets = model(parent, "Secrets")
	-- 1) secret cave entrance hidden in the scenery
	local ex = sec.Side * (fw / 2 + 85)
	local ez = z0 + (sec.Zone - 1) * zl + 140
	local entranceCF = CFrame.lookAt(O + Vector3.new(ex, 0, ez), O + Vector3.new(ex - sec.Side * 10, 0, ez + 30))
	local builder = SECRET_STYLE[sec.Style]
	local padCF
	if builder then
		padCF = builder(secrets, entranceCF, pal)
	else
		padCF = genericEntrance(secrets, entranceCF, pal, pal.Rock, pal.Accent)
	end
	-- 2) the cave room far below the world
	local caveO = World.SecretOrigin(world)
	local cave = model(secrets, "Cave")
	P(cave, "Block", Vector3.new(70, 2, 70), CFrame.new(caveO + Vector3.new(0, -1, 0)), pal.Rock, Enum.Material.Slate, true)
	P(cave, "Block", Vector3.new(70, 2, 70), CFrame.new(caveO + Vector3.new(0, 30, 0)), pal.Rock, Enum.Material.Slate, true)
	for _, w in ipairs({ { 0, 35, 70, 2 }, { 0, -35, 70, 2 }, { 35, 0, 2, 70 }, { -35, 0, 2, 70 } }) do
		P(cave, "Block", Vector3.new(w[3], 30, w[4]), CFrame.new(caveO + Vector3.new(w[1], 15, w[2])), darkerColor(pal.Rock), Enum.Material.Slate, true)
	end
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		local crystal = P(cave, "Block", Vector3.new(2, 7, 2), CFrame.new(caveO + Vector3.new(math.cos(a) * 26, 3, math.sin(a) * 26)) * CFrame.Angles(0.3, a, 0.2), pal.Accent, NEON, false, { Transparency = 0.2 })
		if i % 3 == 0 then
			local l = Instance.new("PointLight")
			l.Color = pal.Accent
			l.Range = 24
			l.Brightness = 2
			l.Parent = crystal
		end
	end
	local secretDrink = Content.Drink.Get(Content.Reward.Secrets["W" .. world.Id .. "_Cave"].Rewards.Drink)
	local pedestal = P(cave, "Cyl", Vector3.new(4, 6, 6), CFrame.new(caveO + Vector3.new(0, 2, -18)) * VERT, Color3.fromRGB(40, 36, 52), Enum.Material.Marble, true)
	local dm = ModelFactory.BuildDrink(secretDrink, { Scale = 3, Fx = true })
	dm:PivotTo(CFrame.new(caveO + Vector3.new(0, 7.5, -18)))
	dm.Parent = cave
	billboard(pedestal, { { Text = "🗝️ " .. sec.Name, Color = Color3.fromRGB(255, 200, 255), H = 1 } }, UDim2.fromOffset(260, 40), Vector3.new(0, 12, 0), 60)
	chestModel(cave, caveO + Vector3.new(0, 0, -26), "W" .. world.Id .. "_Cave", sec.Name, pal.Accent)
	local entranceWorldPos = padCF.Position
	teleportPad(secrets, entranceWorldPos, caveO + Vector3.new(0, 1, 20), "???", world.Id, pal.Accent)
	teleportPad(cave, caveO + Vector3.new(0, 0, 26), entranceWorldPos + (padCF.LookVector * 10), "Exit", world.Id, Color3.fromRGB(120, 255, 160))
	-- 3) the hidden mystery chest behind scenery
	local hidden = Content.Reward.Secrets["W" .. world.Id .. "_Hidden"]
	local hx = hidden.Side * (fw / 2 + 230)
	local hz = z0 + (hidden.Zone - 1) * zl + 60
	local hp = O + Vector3.new(hx, 0, hz)
	chestModel(secrets, hp, hidden.Id, hidden.Name, Color3.fromRGB(255, 230, 120))
	local rng = Random.new(world.Id * 31)
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		Decor.Build("Rock", secrets, CFrame.new(hp + Vector3.new(math.cos(a) * 9, 0, math.sin(a) * 9)), rng, pal, 1.4)
	end
end

------------------------------------------------------------------------------------------
-- Scenery
------------------------------------------------------------------------------------------
local function buildScenery(parent, world, decorList, pal, seed, area)
	local rng = Random.new(seed)
	local scenery = model(parent, "Scenery")
	local O = area.Origin
	local fw = area.FieldWidth
	local zMin, zMax = area.ZMin, area.ZMax
	local hub = area.HubHalf
	local fieldStart, fieldEnd = area.FieldStart, area.FieldEnd
	for _, spec in ipairs(decorList) do
		local kind = spec.Kind
		local count = spec.Count
		if Decor.Strips[kind] then
			if kind == "Ocean" then
				Decor.Build(kind, scenery, CFrame.new(O + Vector3.new(fw / 2 + 420, 0, (fieldStart + fieldEnd) / 2)), rng, pal, 1)
			elseif kind == "NeonGrid" then
				Decor.Build(kind, scenery, CFrame.new(O + Vector3.new(0, 0, (fieldStart + fieldEnd) / 2)), rng, pal, 1)
			else
				for i = 1, count do
					local side = i % 2 == 0 and 1 or -1
					Decor.Build(kind, scenery, CFrame.new(O + Vector3.new(side * (fw / 2 + 60 + i * 25), 0, (fieldStart + fieldEnd) / 2)), rng, pal, 1)
				end
			end
		else
			local clearance = Decor.Large[kind] or 12
			local placed, tries = 0, 0
			while placed < count and tries < count * 8 do
				tries += 1
				local side = rng:NextNumber() < 0.5 and -1 or 1
				local x, z
				if Decor.Sky[kind] then
					x = rng:NextNumber(-area.Width, area.Width)
					z = rng:NextNumber(zMin, zMax)
				else
					local minX = fw / 2 + clearance
					x = side * (minX + (rng:NextNumber() ^ 1.4) * (area.Width - minX))
					z = rng:NextNumber(zMin, zMax)
					-- keep the hub area clear
					if math.abs(x) < hub + clearance and math.abs(z) < hub + clearance then
						x = nil
					end
				end
				if x then
					local cf = CFrame.new(O + Vector3.new(x, 0, z)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
					Decor.Build(kind, scenery, cf, rng, pal, rng:NextNumber(0.85, 1.25))
					placed += 1
				end
			end
		end
		task.wait()
	end
	return scenery
end

local function buildGround(parent, area, pal, material)
	local O = area.Origin
	local len = area.ZMax - area.ZMin
	local half = len / 2
	for i = 0, 1 do
		local zc = area.ZMin + half / 2 + i * half
		P(parent, "Block", Vector3.new(area.Width * 2, 2, half), CFrame.new(O + Vector3.new(0, -1.05, zc)), pal.Ground, material, true)
	end
end

------------------------------------------------------------------------------------------
-- Hub dressing: tiled floor, centre fountain with a giant drink, planters, flags, gym floor
------------------------------------------------------------------------------------------
local WHITE = Color3.new(1, 1, 1)

local function planter(parent, pos: Vector3, pal, rng, kind)
	local m = model(parent, "Planter")
	local wood = pal.Trunk or Color3.fromRGB(120, 82, 50)
	P(m, "Block", Vector3.new(8, 2.4, 8), CFrame.new(pos + Vector3.new(0, 1.7, 0)), pal.HubTrim:Lerp(wood, 0.5), Enum.Material.WoodPlanks, true)
	P(m, "Block", Vector3.new(7, 0.4, 7), CFrame.new(pos + Vector3.new(0, 2.95, 0)), (pal.Ground or Color3.fromRGB(90, 160, 70)):Lerp(Color3.new(0, 0, 0), 0.35), Enum.Material.Ground)
	local leaves = pal.Leaves or Color3.fromRGB(70, 160, 70)
	if kind == 1 then
		-- round shrub
		P(m, "Ball", Vector3.new(6.5, 5, 6.5), CFrame.new(pos + Vector3.new(0, 5.2, 0)), leaves, Enum.Material.Grass)
		P(m, "Ball", Vector3.new(4, 3.4, 4), CFrame.new(pos + Vector3.new(1, 7, -0.6)), pal.Leaves2 or leaves, Enum.Material.Grass)
	else
		-- flowers
		local colors = { pal.Accent, Color3.fromRGB(255, 110, 150), WHITE, Color3.fromRGB(170, 120, 255) }
		for i = 1, 7 do
			local fp = pos + Vector3.new(rng:NextNumber(-2.6, 2.6), 0, rng:NextNumber(-2.6, 2.6))
			P(m, "Cyl", Vector3.new(1.6, 0.25, 0.25), CFrame.new(fp + Vector3.new(0, 3.9, 0)) * VERT, Color3.fromRGB(70, 150, 60), SMOOTH)
			P(m, "Ball", Vector3.new(1.3, 1.3, 1.3), CFrame.new(fp + Vector3.new(0, 4.8, 0)), colors[(i % #colors) + 1], SMOOTH)
		end
		P(m, "Ball", Vector3.new(6, 1.6, 6), CFrame.new(pos + Vector3.new(0, 3.3, 0)), leaves, Enum.Material.Grass)
	end
	return m
end

local function flagPole(parent, pos: Vector3, color: Color3, facing: number)
	local m = model(parent, "Flag")
	P(m, "Cyl", Vector3.new(18, 0.6, 0.6), CFrame.new(pos + Vector3.new(0, 9, 0)) * VERT, Color3.fromRGB(230, 230, 235), Enum.Material.Metal)
	P(m, "Ball", Vector3.new(1.2, 1.2, 1.2), CFrame.new(pos + Vector3.new(0, 18.4, 0)), Color3.fromRGB(255, 210, 80), Enum.Material.Foil)
	local cf = CFrame.new(pos) * CFrame.Angles(0, facing, 0)
	P(m, "Block", Vector3.new(0.2, 4.5, 6), cf * CFrame.new(0, 15.2, 3.2), color, Enum.Material.Fabric)
	P(m, "Block", Vector3.new(0.22, 1, 6), cf * CFrame.new(0, 13.3, 3.2), WHITE, Enum.Material.Fabric)
	return m
end

local function bench(parent, cf: CFrame, pal)
	local m = model(parent, "Bench")
	local wood = pal.Trunk or Color3.fromRGB(140, 95, 60)
	P(m, "Block", Vector3.new(7, 0.5, 2.2), cf * CFrame.new(0, 2, 0), wood, Enum.Material.WoodPlanks, true)
	P(m, "Block", Vector3.new(7, 1.6, 0.4), cf * CFrame.new(0, 3.4, 1.1) * CFrame.Angles(-0.15, 0, 0), wood, Enum.Material.WoodPlanks)
	for _, x in ipairs({ -3, 3 }) do
		P(m, "Block", Vector3.new(0.5, 2, 2), cf * CFrame.new(x, 0.9, 0), Color3.fromRGB(60, 60, 70), Enum.Material.Metal)
	end
	return m
end

local function signatureDrink(world)
	local list = Content.Drink.GetByWorld(world.Id)
	-- the rarest drink sold in this world is the statue
	return list[#list] or list[1]
end

local function fountain(parent, world, pos: Vector3)
	local pal = world.Palette
	local m = model(parent, "Fountain")
	local stone = pal.Hub:Lerp(Color3.fromRGB(150, 150, 160), 0.45)
	P(m, "Cyl", Vector3.new(2.6, 34, 34), CFrame.new(pos + Vector3.new(0, 1.3, 0)) * VERT, stone, Enum.Material.Marble, true)
	P(m, "Cyl", Vector3.new(0.6, 30, 30), CFrame.new(pos + Vector3.new(0, 2.4, 0)) * VERT, pal.Water or Color3.fromRGB(80, 170, 235), Enum.Material.Glass, false, { Transparency = 0.15 })
	P(m, "Cyl", Vector3.new(7, 9, 9), CFrame.new(pos + Vector3.new(0, 5, 0)) * VERT, stone, Enum.Material.Marble, true)
	P(m, "Cyl", Vector3.new(1, 11, 11), CFrame.new(pos + Vector3.new(0, 8.9, 0)) * VERT, pal.HubTrim, SMOOTH)
	-- water jets
	for i = 0, 5 do
		local a = i / 6 * math.pi * 2
		local jp = pos + Vector3.new(math.cos(a) * 11, 0, math.sin(a) * 11)
		P(m, "Cyl", Vector3.new(4, 0.9, 0.9), CFrame.new(jp + Vector3.new(0, 4, 0)) * VERT, (pal.Water or Color3.fromRGB(80, 170, 235)):Lerp(WHITE, 0.4), Enum.Material.Glass, false, { Transparency = 0.35 })
		P(m, "Ball", Vector3.new(1.6, 1.6, 1.6), CFrame.new(jp + Vector3.new(0, 6.2, 0)), WHITE, Enum.Material.Glass, false, { Transparency = 0.3 })
	end
	-- the giant signature drink of this world
	local def = signatureDrink(world)
	if def then
		local statue = ModelFactory.BuildDrink(def, { Scale = 9, NoFx = true })
		statue.Name = "GiantDrink"
		for _, d in ipairs(statue:GetDescendants()) do
			if d:IsA("BasePart") then
				d.CastShadow = true
			end
		end
		statue:PivotTo(CFrame.new(pos + Vector3.new(0, 9.4 + 0.65 * 9, 0)) * CFrame.Angles(0, math.rad(30), 0))
		statue.Parent = m
		local plate = P(m, "Block", Vector3.new(12, 2.4, 0.6), CFrame.new(pos + Vector3.new(0, 5.6, -4.7)) * CFrame.Angles(0, math.pi, 0), pal.HubTrim, SMOOTH)
		surfaceText(plate, Enum.NormalId.Back, string.upper(def.Name), WHITE)
	end
	return m
end

local function dressHub(root, world, layout)
	local O = world.Origin
	local pal = world.Palette
	local h = world.HubHalf
	local deco = model(root, "HubDecor")
	local rng = Random.new(world.Id * 131)
	-- tiled floor (thin plates over the concrete base, the gaps read as grout lines)
	local tile = 20
	local n = math.floor(h * 2 / tile)
	local off = -n * tile / 2 + tile / 2
	local c1, c2 = pal.Hub, pal.Hub:Lerp(pal.HubTrim, 0.16)
	for i = 0, n - 1 do
		for j = 0, n - 1 do
			P(deco, "Block", Vector3.new(tile - 0.5, 0.2, tile - 0.5), CFrame.new(O + Vector3.new(off + i * tile, 0.58, off + j * tile)), (i + j) % 2 == 0 and c1 or c2, SMOOTH)
		end
	end
	-- centre fountain with benches
	fountain(deco, world, O)
	for k = 0, 3 do
		local a = k / 4 * math.pi * 2 + math.pi / 4
		local bp = O + Vector3.new(math.cos(a) * 26, 0.5, math.sin(a) * 26)
		bench(deco, CFrame.lookAt(bp, O + Vector3.new(0, 0.5, 0)), pal) -- sitters face the fountain
	end
	-- planters and flags along the three walls (field side stays open)
	local k = 0
	for z = -h + 16, h - 12, 28 do
		for _, side in ipairs({ -1, 1 }) do
			k += 1
			local pos = O + Vector3.new(side * (h - 5), 0, z)
			if k % 3 == 0 then
				flagPole(deco, pos, k % 2 == 0 and pal.Accent or pal.HubTrim, side < 0 and 0 or math.pi)
			else
				planter(deco, pos, pal, rng, k % 2)
			end
		end
	end
	for x = -h + 16, h - 16, 28 do
		if math.abs(x) > 34 then -- keep the gate clear
			k += 1
			local pos = O + Vector3.new(x, 0, -h + 5)
			if k % 3 == 0 then
				flagPole(deco, pos, k % 2 == 0 and pal.Accent or pal.HubTrim, math.pi / 2)
			else
				planter(deco, pos, pal, rng, k % 2)
			end
		end
	end
	-- gym floor under the training stations
	local stations = Training.Stations[world.Id]
	if stations and #stations > 0 then
		local first = Training.LocalPosition(world, 1)
		local last = Training.LocalPosition(world, #stations)
		local zc = (first.Z + last.Z) / 2
		local len = math.abs(last.Z - first.Z) + 30
		P(deco, "Block", Vector3.new(30, 0.25, len), CFrame.new(O + Vector3.new(first.X, 0.72, zc)), Color3.fromRGB(55, 58, 70), Enum.Material.Rubber)
		P(deco, "Block", Vector3.new(30.8, 0.2, len + 0.8), CFrame.new(O + Vector3.new(first.X, 0.66, zc)), pal.HubTrim, SMOOTH)
		local sign = P(deco, "Block", Vector3.new(1, 5, 18), CFrame.new(O + Vector3.new(first.X - 17, 8, zc)), Color3.fromRGB(45, 45, 55), SMOOTH)
		for _, dz in ipairs({ -8, 8 }) do
			P(deco, "Block", Vector3.new(0.8, 10, 0.8), CFrame.new(O + Vector3.new(first.X - 17, 5, zc + dz)), Color3.fromRGB(90, 95, 110), Enum.Material.Metal)
		end
		surfaceText(sign, Enum.NormalId.Right, "💪 GYM", pal.HubTrim)
	end
	return deco
end

------------------------------------------------------------------------------------------
-- Field lane fences and the horizon (keeps the world from ending in a flat edge)
------------------------------------------------------------------------------------------
local function fieldFence(root, world)
	local O = world.Origin
	local pal = world.Palette
	local fence = model(root, "FieldFence")
	local z0 = world.HubHalf + World.FieldStart
	local z1 = z0 + World.FieldLength()
	local fw = World.FieldWidth
	local post = pal.HubTrim:Lerp(WHITE, 0.55)
	for _, side in ipairs({ -1, 1 }) do
		local x = side * (fw / 2 + 1.5)
		for z = z0, z1, 26 do
			P(fence, "Block", Vector3.new(1.2, 4.2, 1.2), CFrame.new(O + Vector3.new(x, 2.1, z)), post, SMOOTH, true)
			P(fence, "Block", Vector3.new(1.5, 0.5, 1.5), CFrame.new(O + Vector3.new(x, 4.4, z)), pal.HubTrim, SMOOTH)
		end
		for zone = 1, World.ZoneCount do
			local zs = z0 + (zone - 1) * World.ZoneLength
			local zc = zs + World.ZoneLength / 2
			for _, y in ipairs({ 1.6, 3.3 }) do
				P(fence, "Block", Vector3.new(0.5, 0.5, World.ZoneLength), CFrame.new(O + Vector3.new(x, y, zc)), post, SMOOTH)
			end
		end
	end
	return fence
end

local HORIZON = {
	Green = { "Hill", "Hill", "Mountain" }, Tropical = { "Hill", "Mountain" }, Jungle = { "Hill", "Mountain" },
	Frozen = { "Mountain", "Mountain" }, Candy = { "Hill" }, Desert = { "Dune", "Mountain" },
	Volcano = { "Mountain" }, Cyber = { "Tower" }, Galaxy = { "Asteroid" }, Divine = { "CloudBank" },
}

local function horizon(root, world, area)
	local O = world.Origin
	local pal = world.Palette
	local m = model(root, "Horizon")
	local rng = Random.new(world.Id * 7907)
	local kinds = HORIZON[world.Theme] or { "Hill" }
	local rock = pal.Rock or Color3.fromRGB(150, 150, 160)
	local function piece(pos: Vector3, size: number)
		local kind = kinds[rng:NextInteger(1, #kinds)]
		if kind == "Hill" then
			P(m, "Ball", Vector3.new(size * 1.6, size * 0.7, size * 1.3), CFrame.new(pos), (pal.Ground2 or pal.Ground):Lerp(pal.Leaves or pal.Ground, 0.3), world.GroundMaterial)
			P(m, "Ball", Vector3.new(size * 0.9, size * 0.95, size * 0.8), CFrame.new(pos + Vector3.new(size * 0.25, 0, 0)), pal.Ground:Lerp(pal.Leaves2 or pal.Ground, 0.4), world.GroundMaterial)
		elseif kind == "Mountain" then
			local snow = world.Theme == "Frozen" or world.Theme == "Green" or world.Theme == "Jungle"
			local lava = world.Theme == "Volcano"
			P(m, "Ball", Vector3.new(size * 1.5, size * 1.7, size * 1.3), CFrame.new(pos), rock, Enum.Material.Slate)
			P(m, "Ball", Vector3.new(size * 0.8, size * 1.25, size * 0.75), CFrame.new(pos + Vector3.new(size * 0.1, size * 0.45, 0)), rock:Lerp(Color3.new(0, 0, 0), 0.12), Enum.Material.Slate)
			if snow then
				P(m, "Ball", Vector3.new(size * 0.42, size * 0.4, size * 0.4), CFrame.new(pos + Vector3.new(size * 0.1, size * 1.02, 0)), Color3.fromRGB(250, 252, 255), Enum.Material.Snow)
			elseif lava then
				P(m, "Ball", Vector3.new(size * 0.3, size * 0.18, size * 0.3), CFrame.new(pos + Vector3.new(size * 0.1, size * 1.05, 0)), Color3.fromRGB(255, 120, 30), NEON)
			end
		elseif kind == "Dune" then
			P(m, "Ball", Vector3.new(size * 2, size * 0.55, size * 1.2), CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0), pal.Ground2 or pal.Ground, Enum.Material.Sand)
		elseif kind == "Tower" then
			for i = 0, 2 do
				local hgt = size * rng:NextNumber(1.2, 2.6)
				local bp = pos + Vector3.new(rng:NextNumber(-size, size) * 0.6, hgt / 2, rng:NextNumber(-size, size) * 0.4)
				P(m, "Block", Vector3.new(size * 0.35, hgt, size * 0.35), CFrame.new(bp), Color3.fromRGB(30, 32, 48), SMOOTH)
				P(m, "Block", Vector3.new(size * 0.36, 1.5, size * 0.36), CFrame.new(bp + Vector3.new(0, hgt * (0.2 + i * 0.12), 0)), pal.Accent, NEON)
			end
		elseif kind == "Asteroid" then
			P(m, "Ball", Vector3.new(size, size * 0.8, size * 0.9), CFrame.new(pos + Vector3.new(0, size * rng:NextNumber(0.4, 1.6), 0)) * CFrame.Angles(rng:NextNumber(0, 3), rng:NextNumber(0, 3), 0), rock, Enum.Material.Slate)
		elseif kind == "CloudBank" then
			for i = 0, 2 do
				P(m, "Ball", Vector3.new(size * 1.2, size * 0.5, size * 0.8), CFrame.new(pos + Vector3.new((i - 1) * size * 0.7, size * 0.15 + i % 2 * size * 0.12, 0)), Color3.fromRGB(255, 255, 255), Enum.Material.SmoothPlastic)
			end
		end
	end
	local w = area.Width
	for z = area.ZMin, area.ZMax, 150 do
		for _, side in ipairs({ -1, 1 }) do
			piece(O + Vector3.new(side * (w + rng:NextNumber(10, 70)), 0, z + rng:NextNumber(-40, 40)), rng:NextNumber(90, 160))
		end
	end
	for x = -w, w, 150 do
		piece(O + Vector3.new(x + rng:NextNumber(-30, 30), 0, area.ZMax + rng:NextNumber(20, 80)), rng:NextNumber(90, 160))
		piece(O + Vector3.new(x + rng:NextNumber(-30, 30), 0, area.ZMin - rng:NextNumber(20, 80)), rng:NextNumber(90, 160))
	end
	return m
end

------------------------------------------------------------------------------------------
-- World assembly
------------------------------------------------------------------------------------------
local function buildHub(parent, world, layout)
	local O = world.Origin
	local pal = world.Palette
	local h = world.HubHalf
	local hub = model(parent, "Hub")
	P(hub, "Block", Vector3.new(h * 2, 3, h * 2), CFrame.new(O + Vector3.new(0, -1, 0)), pal.Hub, Enum.Material.Concrete, true)
	P(hub, "Cyl", Vector3.new(0.4, h * 1.1, h * 1.1), CFrame.new(O + Vector3.new(0, 0.55, 0)) * VERT, pal.HubTrim:Lerp(pal.Hub, 0.6), SMOOTH)
	P(hub, "Block", Vector3.new(14, 0.3, h * 2 - 10), CFrame.new(O + Vector3.new(0, 0.62, 0)), pal.Path, SMOOTH)
	for _, e in ipairs({ { 0, -h, h * 2, 2 }, { -h, 0, 2, h * 2 }, { h, 0, 2, h * 2 } }) do
		P(hub, "Block", Vector3.new(e[3], 1.6, e[4]), CFrame.new(O + Vector3.new(e[1], 1.3, e[2])), pal.HubTrim, SMOOTH, true)
	end
	for _, x in ipairs({ -h, h }) do
		P(hub, "Block", Vector3.new(2, 1.6, 2), CFrame.new(O + Vector3.new(x, 1.3, h)), pal.HubTrim, SMOOTH, true)
	end
	-- lamps
	for i = 0, 7 do
		local a = i / 8 * math.pi * 2
		local lp = O + Vector3.new(math.cos(a) * (h - 12), 0, math.sin(a) * (h - 12))
		P(hub, "Cyl", Vector3.new(10, 0.8, 0.8), CFrame.new(lp + Vector3.new(0, 5.5, 0)) * VERT, Color3.fromRGB(60, 60, 70), Enum.Material.Metal)
		local bulb = P(hub, "Ball", Vector3.new(2, 2, 2), CFrame.new(lp + Vector3.new(0, 11, 0)), pal.Accent, NEON)
		local l = Instance.new("PointLight")
		l.Color = pal.Accent
		l.Range = 22
		l.Brightness = 1.2
		l.Parent = bulb
	end
	-- spawn
	local sp = O + layout.Spawn
	if world.IsLobby then
		local spawn = Instance.new("SpawnLocation")
		spawn.Name = "LobbySpawn"
		spawn.Anchored = true
		spawn.Neutral = true
		spawn.Duration = 0
		spawn.Size = Vector3.new(14, 1, 14)
		spawn.CFrame = CFrame.new(sp + Vector3.new(0, 0.6, 0))
		spawn.Color = pal.Accent
		spawn.Material = NEON
		spawn.Transparency = 0.5
		spawn.CanCollide = true
		spawn.Parent = hub
	else
		P(hub, "Cyl", Vector3.new(0.5, 12, 12), CFrame.new(sp + Vector3.new(0, 0.7, 0)) * VERT, pal.Accent, NEON, false, { Transparency = 0.5 })
	end
	-- world name banners on both side walls (kept out of the throwing view)
	for _, side in ipairs({ -1, 1 }) do
		local bp = O + Vector3.new(side * (h - 1), 0, h * 0.42)
		for _, dz in ipairs({ -19, 19 }) do
			P(hub, "Block", Vector3.new(1.6, 20, 1.6), CFrame.new(bp + Vector3.new(0, 10, dz)), pal.HubTrim, SMOOTH, true)
		end
		local banner = P(hub, "Block", Vector3.new(1, 8, 40), CFrame.new(bp + Vector3.new(0, 15.5, 0)), pal.HubTrim, SMOOTH)
		surfaceText(banner, side < 0 and Enum.NormalId.Right or Enum.NormalId.Left, "WORLD " .. world.Id .. " · " .. string.upper(world.Name), Color3.new(1, 1, 1))
	end
	return hub
end

function WorldBuilder.BuildWorld(world)
	local existing = worldsFolder:FindFirstChild("World" .. world.Id)
	if existing and existing:GetAttribute("Handcrafted") then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local root = model(worldsFolder, "World" .. world.Id)
	root:SetAttribute("WorldId", world.Id)
	root:SetAttribute("WorldName", world.Name)
	local layout = World.HubLayout(world)
	local O = world.Origin
	local pal = world.Palette

	local core = model(root, "Core")
	core.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	buildHub(core, world, layout)
	buildThrowPad(core, O + layout.ThrowPad, pal)
	buildField(root, world)
	local gate = buildGate(core, world, O + layout.Gate)
	if gate then
		gate.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	end
	task.wait()

	local features = model(root, "Features")
	for s, station in ipairs(Training.Stations[world.Id]) do
		stationModel(features, station, O + Training.LocalPosition(world, s), pal)
	end
	buildDrinkShop(features, world, O + layout.DrinkShop)
	buildEggStation(features, world, O + layout.EggStation, eggFor(world.Id))
	buildQuestBoard(features, world, O + layout.QuestBoard)
	if layout.LobbyPortal then
		portal(features, "LobbyPortal", O + layout.LobbyPortal, Color3.fromRGB(120, 220, 255), "🏠 LOBBY", { Action = "Travel", World = 1 })
	end
	if world.IsLobby then
		buildLobbyExtras(features, world, layout)
	end
	task.wait()

	local fieldEnd = world.HubHalf + World.FieldStart + World.FieldLength()
	local area = {
		Origin = O, FieldWidth = World.FieldWidth, HubHalf = world.HubHalf, Width = 640,
		ZMin = -world.HubHalf - 240, ZMax = fieldEnd + 240,
		FieldStart = world.HubHalf + World.FieldStart, FieldEnd = fieldEnd,
	}
	buildGround(root, area, pal, world.GroundMaterial)
	dressHub(root, world, layout)
	fieldFence(root, world)
	horizon(root, world, area)
	task.wait()
	buildScenery(root, world, world.Decor, pal, world.Id * 7919, area)
	buildSecrets(root, world)
	-- invisible boundary walls
	local walls = model(root, "Bounds")
	local len = area.ZMax - area.ZMin
	for _, side in ipairs({ -1, 1 }) do
		P(walls, "Block", Vector3.new(4, 200, len), CFrame.new(O + Vector3.new(side * area.Width, 100, area.ZMin + len / 2)), Color3.new(), SMOOTH, true, { Transparency = 1 })
	end
	for _, z in ipairs({ area.ZMin, area.ZMax }) do
		P(walls, "Block", Vector3.new(area.Width * 2, 200, 4), CFrame.new(O + Vector3.new(0, 100, z)), Color3.new(), SMOOTH, true, { Transparency = 1 })
	end
	return root
end

------------------------------------------------------------------------------------------
-- Event area
------------------------------------------------------------------------------------------
function WorldBuilder.BuildEventArea(ev)
	local old = worldsFolder:FindFirstChild("EventArea")
	if old then
		old:Destroy()
	end
	local root = model(worldsFolder, "EventArea")
	root:SetAttribute("EventId", ev.Id)
	local O = World.EventOrigin
	local pal = table.clone(ev.Palette)
	pal.Path = pal.Path or pal.Ground2
	pal.Rock = pal.Rock or pal.Ground2
	pal.Leaves2 = pal.Leaves2 or pal.Leaves
	local h = EventConfig.HubHalf
	local fakeWorld = { Id = 0, Origin = O, HubHalf = h, Palette = pal, Name = ev.Name }
	local core = model(root, "Core")
	core.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	P(core, "Block", Vector3.new(h * 2, 3, h * 2), CFrame.new(O + Vector3.new(0, -1, 0)), pal.Hub, Enum.Material.Concrete, true)
	for _, e in ipairs({ { 0, -h, h * 2, 2 }, { -h, 0, 2, h * 2 }, { h, 0, 2, h * 2 } }) do
		P(core, "Block", Vector3.new(e[3], 1.6, e[4]), CFrame.new(O + Vector3.new(e[1], 1.3, e[2])), pal.HubTrim, SMOOTH, true)
	end
	buildThrowPad(core, O + EventConfig.PadLocal(), pal)
	local banner = P(core, "Block", Vector3.new(50, 9, 1), CFrame.new(O + Vector3.new(0, 22, h - 6)) * CFrame.Angles(0, math.pi, 0), pal.HubTrim, SMOOTH)
	surfaceText(banner, Enum.NormalId.Front, "🎉 " .. string.upper(ev.Name) .. " 🎉", Color3.new(1, 1, 1))
	surfaceText(banner, Enum.NormalId.Back, "🎉 " .. string.upper(ev.Name) .. " 🎉", Color3.new(1, 1, 1))
	-- field
	local field = model(root, "Field")
	field.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	local zl = EventConfig.ZoneLength
	local fw = EventConfig.FieldWidth
	local z0 = h + 30
	P(field, "Block", Vector3.new(fw, 2, 34), CFrame.new(O + Vector3.new(0, -0.98, h + 15)), pal.Ground2, SMOOTH, true)
	local names = { "Event Gate", "Festival Fields", "Wild Party", "Legend Grounds" }
	for z = 1, EventConfig.ZoneCount do
		local zs = z0 + (z - 1) * zl
		P(field, "Block", Vector3.new(fw, 2, zl), CFrame.new(O + Vector3.new(0, -0.98, zs + zl / 2)), (z % 2 == 0 and pal.Ground2 or pal.Ground):Lerp(pal.Accent, z * 0.05), SMOOTH, true)
		for _, x in ipairs({ -fw / 2 + 4, fw / 2 - 4 }) do
			P(field, "Block", Vector3.new(4, 24, 4), CFrame.new(O + Vector3.new(x, 12, zs)), pal.HubTrim, SMOOTH, true)
		end
		local beam = P(field, "Block", Vector3.new(fw - 4, 6, 2), CFrame.new(O + Vector3.new(0, 25, zs)), pal.HubTrim, SMOOTH)
		surfaceText(beam, Enum.NormalId.Back, ("ZONE %d · %s"):format(z, string.upper(names[z])), Color3.new(1, 1, 1))
	end
	-- shop, egg, exit
	local feats = model(root, "Features")
	stall(feats, "EventShop", O + EventConfig.ShopLocal(), ev.CurrencyIcon .. " EVENT SHOP", pal.Accent, Color3.new(1, 1, 1), { Action = "OpenMenu", Menu = "Events" }, "Shop", math.pi / 2)
	buildEggStation(feats, fakeWorld, O + EventConfig.EggLocal(), Content.Pet.GetEgg(ev.Egg.Id))
	portal(feats, "ExitPortal", O + EventConfig.ExitLocal(), Color3.fromRGB(120, 220, 255), "🏠 LOBBY", { Action = "Travel", World = 1 })
	local area = {
		Origin = O, FieldWidth = fw, HubHalf = h, Width = 420,
		ZMin = -h - 160, ZMax = z0 + zl * EventConfig.ZoneCount + 160,
		FieldStart = z0, FieldEnd = z0 + zl * EventConfig.ZoneCount,
	}
	buildGround(root, area, pal, SMOOTH)
	buildScenery(root, fakeWorld, ev.Decor, pal, ev.Index * 104729, area)
	return root
end

------------------------------------------------------------------------------------------
function WorldBuilder.BuildAll()
	for _, world in ipairs(World.Worlds) do
		local ok, err = pcall(WorldBuilder.BuildWorld, world)
		if not ok then
			warn("[WorldBuilder] failed to build world " .. world.Id .. ": " .. tostring(err))
		end
		ReplicatedStorage:SetAttribute("WorldsBuilt", world.Id)
		task.wait()
	end
	ReplicatedStorage:SetAttribute("WorldsReady", true)
end

function WorldBuilder.Init(registry)
	S = registry
	worldsFolder = workspace:FindFirstChild("Worlds") or Instance.new("Folder")
	worldsFolder.Name = "Worlds"
	worldsFolder.Parent = workspace
	-- remove the default baseplate if present
	local bp = workspace:FindFirstChild("Baseplate")
	if bp then
		bp:Destroy()
	end
end

function WorldBuilder.Start() end

return WorldBuilder
