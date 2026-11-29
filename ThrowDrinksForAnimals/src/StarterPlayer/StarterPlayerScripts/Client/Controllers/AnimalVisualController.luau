--!nonstrict
-- AnimalVisualController: everything animals do in the world (client-side, zero server cost)
--   * attracted animals: run to the landed drink, drink, celebrate, then fly to the player
--   * ambient animals wandering in each zone of the current world (react to drinks too)
--   * the Secret Boss model with its health bar

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Debris = game:GetService("Debris")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local ModelFactory = require(Shared.Visual.ModelFactory)
local Animator = require(Shared.Visual.Animator)
local Fx = require(Shared.Visual.Fx)
local Format = require(Shared.Util.Format)

local Animal = Content.Animal
local Rarity = Content.Rarity
local World = Content.World

local Animals = {}
local C
local player = Players.LocalPlayer
local active = {} -- attracted animals
local ambient = {}
local boss = nil
local folder
local MAX_ACTIVE = 14

local function build(def, tier, scale)
	local low = C.Effects.LowGraphics()
	local rig = ModelFactory.BuildAnimal(def, tier, { NoFx = low, RarityColor = Rarity.Color(def.Rarity), Scale = scale })
	rig.Model.Parent = folder
	return rig
end

------------------------------------------------------------------------------------------
-- Attracted animals
------------------------------------------------------------------------------------------
-- results: { {Id, Tier, New, Result}, ... } ; landing: Vector3
function Animals.Spawn(results, landing: Vector3, onCollected)
	local n = #results
	for i, r in ipairs(results) do
		local def = Animal.Get(r.Id)
		if def then
			if #active >= MAX_ACTIVE then
				if onCollected then
					task.delay(1.5, onCollected, r, def)
				end
			else
				local rig = build(def, r.Tier)
				local angle = (i / math.max(n, 1)) * math.pi * 2 + math.random() * 0.6
				local dist = 26 + math.random() * 10
				local start = landing + Vector3.new(math.cos(angle) * dist, 0, math.sin(angle) * dist)
				local stop = landing + Vector3.new(math.cos(angle) * 4, 0, math.sin(angle) * 4)
				table.insert(active, {
					Rig = rig, Def = def, Result = r, Start = start, Stop = stop, Landing = landing,
					Born = os.clock() + (i - 1) * 0.12, Phase = "Run", OnCollected = onCollected,
				})
			end
		end
	end
end

local RUN, DRINK, CHEER, COLLECT = 1.25, 1.0, 0.6, 0.55

local function updateActive(now)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	for i = #active, 1, -1 do
		local a = active[i]
		local t = now - a.Born
		local rig = a.Rig
		if t < 0 then
			Animator.Pose(rig, CFrame.lookAt(a.Start, a.Landing), "Idle", now)
		elseif t < RUN then
			local p = a.Start:Lerp(a.Stop, t / RUN)
			Animator.Pose(rig, CFrame.lookAt(p, Vector3.new(a.Landing.X, p.Y, a.Landing.Z)), "Run", now)
		elseif t < RUN + DRINK then
			Animator.Pose(rig, CFrame.lookAt(a.Stop, Vector3.new(a.Landing.X, a.Stop.Y, a.Landing.Z)), "Drink", now)
		elseif t < RUN + DRINK + CHEER then
			if not a.Cheered then
				a.Cheered = true
				Fx.Burst(a.Stop + Vector3.new(0, 3, 0), "Hearts", nil, 8, 1.4, folder)
				local r = Rarity.Get(a.Def.Rarity)
				if r.Cinematic >= 1 then
					C.UI.Cinematic(a.Def, a.Result.Tier, a.Result.New)
				end
			end
			Animator.Pose(rig, CFrame.lookAt(a.Stop, Vector3.new(a.Landing.X, a.Stop.Y, a.Landing.Z)), "Celebrate", now)
		elseif t < RUN + DRINK + CHEER + COLLECT then
			local k = (t - RUN - DRINK - CHEER) / COLLECT
			local target = hrp and hrp.Position or a.Stop + Vector3.new(0, 60, 0)
			local p = a.Stop:Lerp(target, k ^ 2) + Vector3.new(0, math.sin(k * math.pi) * 20, 0)
			Animator.Pose(rig, CFrame.new(p) * CFrame.Angles(0, k * 12, 0), "Celebrate", now)
			if not a.Shrunk then
				a.Shrunk = true
				for _, part in ipairs(rig.AllParts) do
					if part ~= rig.Root then
						TweenService:Create(part, TweenInfo.new(COLLECT), { Transparency = 1 }):Play()
					end
				end
			end
		else
			table.remove(active, i)
			Fx.Burst(hrp and hrp.Position or a.Stop, "Sparkle", Rarity.Color(a.Def.Rarity), 10, 1, folder)
			rig.Model:Destroy()
			if a.OnCollected then
				task.spawn(a.OnCollected, a.Result, a.Def)
			end
		end
	end
end

------------------------------------------------------------------------------------------
-- Ambient animals
------------------------------------------------------------------------------------------
local function clearAmbient()
	for _, a in ipairs(ambient) do
		a.Rig.Model:Destroy()
	end
	table.clear(ambient)
end

local function zoneRect(world, zone)
	local z0 = world.HubHalf + World.FieldStart + (zone - 1) * World.ZoneLength
	return world.Origin + Vector3.new(0, 0, z0 + World.ZoneLength / 2)
end

function Animals.SetWorld(worldId)
	clearAmbient()
	local world = worldId and World.Get(worldId)
	if not world then
		return
	end
	-- a lively field: more animals close to the throw pad (only those within 520 studs animate)
	local low = C.Effects.LowGraphics()
	local rng = Random.new()
	for zone = 1, 6 do
		local perZone = (low and 2 or 4) + ((zone == 1 and not low) and 2 or 0)
		local pool = {}
		for _, def in ipairs(Animal.ByWorld[worldId] or {}) do
			local r = Rarity.Index(def.Rarity)
			if def.Zone <= zone and r <= 4 then
				table.insert(pool, def)
			end
		end
		for _ = 1, perZone do
			if #pool > 0 then
				local def = pool[rng:NextInteger(1, #pool)]
				local rig = build(def, 0)
				local centre = zoneRect(world, zone)
				local pos = centre + Vector3.new(rng:NextNumber(-90, 90), 0, rng:NextNumber(-110, 110))
				table.insert(ambient, {
					Rig = rig, Def = def, Pos = pos, Target = pos, Centre = centre, Wait = rng:NextNumber(0, 3),
					Facing = rng:NextNumber(0, math.pi * 2), State = "Idle", Rng = rng,
				})
			end
		end
	end
end

-- a drink landed: nearby ambient animals run over for a sip
function Animals.Lure(position: Vector3)
	for _, a in ipairs(ambient) do
		if (a.Pos - position).Magnitude < 55 then
			local dir = (a.Pos - position) * Vector3.new(1, 0, 1)
			dir = dir.Magnitude > 0.1 and dir.Unit or Vector3.new(1, 0, 0)
			a.Target = position + dir * 6
			a.Lured = os.clock() + 4
			a.Wait = 0
		end
	end
end

local function updateAmbient(now, dt)
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position or Vector3.zero
	for _, a in ipairs(ambient) do
		if (a.Pos - camPos).Magnitude < 520 then
			local toTarget = (a.Target - a.Pos) * Vector3.new(1, 0, 1)
			local state = "Idle"
			if a.Lured and now < a.Lured and toTarget.Magnitude < 2 then
				state = "Drink"
			elseif toTarget.Magnitude > 1 then
				local speed = (a.Lured and now < a.Lured) and 22 or 7
				local stepLen = math.min(speed * dt, toTarget.Magnitude)
				a.Pos += toTarget.Unit * stepLen
				a.Facing = math.atan2(-toTarget.X, -toTarget.Z)
				state = speed > 10 and "Run" or "Walk"
			else
				a.Wait -= dt
				if a.Wait <= 0 then
					a.Lured = nil
					a.Target = a.Centre + Vector3.new(a.Rng:NextNumber(-90, 90), 0, a.Rng:NextNumber(-110, 110))
					a.Wait = a.Rng:NextNumber(2, 6)
				end
			end
			Animator.Pose(a.Rig, CFrame.new(a.Pos) * CFrame.Angles(0, a.Facing, 0), state, now)
		end
	end
end

------------------------------------------------------------------------------------------
-- Secret boss
------------------------------------------------------------------------------------------
local function clearBoss()
	if boss then
		Fx.Burst(boss.Anchor and boss.Anchor.Position or Vector3.zero, "Smoke", nil, 40, 6, folder)
		boss.Rig.Model:Destroy()
		if boss.Gui then
			boss.Gui:Destroy()
		end
		boss = nil
	end
end

local function attachBoss(anchor: BasePart)
	clearBoss()
	local def = Animal.Get(anchor:GetAttribute("AnimalId"))
	if not def then
		return
	end
	local rig = build(def, 0, 5)
	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromOffset(360, 70)
	gui.StudsOffset = Vector3.new(0, Animator.Height(rig) + 6, 0)
	gui.AlwaysOnTop = true
	gui.MaxDistance = 2500
	gui.Adornee = anchor
	gui.Parent = folder
	local title = Instance.new("TextLabel")
	title.Size = UDim2.new(1, 0, 0.5, 0)
	title.BackgroundTransparency = 1
	title.Font = Enum.Font.FredokaOne
	title.TextScaled = true
	title.TextColor3 = Color3.fromRGB(255, 90, 90)
	title.TextStrokeTransparency = 0
	title.Text = "👹 SECRET BOSS: " .. string.upper(def.Name)
	title.Parent = gui
	local bar = Instance.new("Frame")
	bar.Size = UDim2.new(1, 0, 0.4, 0)
	bar.Position = UDim2.fromScale(0, 0.55)
	bar.BackgroundColor3 = Color3.fromRGB(40, 20, 30)
	bar.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = bar
	local fill = Instance.new("Frame")
	fill.Size = UDim2.fromScale(1, 1)
	fill.BackgroundColor3 = Color3.fromRGB(255, 70, 90)
	fill.Parent = bar
	corner:Clone().Parent = fill
	local hpText = Instance.new("TextLabel")
	hpText.Size = UDim2.fromScale(1, 1)
	hpText.BackgroundTransparency = 1
	hpText.Font = Enum.Font.FredokaOne
	hpText.TextScaled = true
	hpText.TextColor3 = Color3.new(1, 1, 1)
	hpText.TextStrokeTransparency = 0
	hpText.ZIndex = 2
	hpText.Parent = bar
	boss = { Rig = rig, Anchor = anchor, Gui = gui, Fill = fill, Text = hpText, LastHP = anchor:GetAttribute("HP") }
	local function refresh()
		local hp, max = anchor:GetAttribute("HP") or 0, anchor:GetAttribute("MaxHP") or 1
		fill.Size = UDim2.fromScale(math.clamp(hp / max, 0, 1), 1)
		hpText.Text = Format.Commas(hp) .. " / " .. Format.Commas(max)
		if boss and boss.LastHP and hp < boss.LastHP then
			C.Effects.FloatText(anchor.Position + Vector3.new(math.random(-8, 8), Animator.Height(rig), math.random(-8, 8)), "-" .. (boss.LastHP - hp), Color3.fromRGB(255, 220, 80), 160, 1)
			boss.HitAt = os.clock()
		end
		if boss then
			boss.LastHP = hp
		end
	end
	anchor:GetAttributeChangedSignal("HP"):Connect(refresh)
	refresh()
	anchor.AncestryChanged:Connect(function()
		if not anchor.Parent and boss and boss.Anchor == anchor then
			clearBoss()
		end
	end)
end

local function updateBoss(now)
	if not boss then
		return
	end
	local anchor = boss.Anchor
	local myWorld = player:GetAttribute("World")
	local visible = anchor.Parent ~= nil and anchor:GetAttribute("World") == myWorld
	boss.Gui.Enabled = visible
	if not visible then
		boss.Rig.Model.Parent = nil
		return
	end
	boss.Rig.Model.Parent = folder
	local hit = boss.HitAt and now - boss.HitAt < 0.2
	local cam = workspace.CurrentCamera
	local look = cam and Vector3.new(cam.CFrame.Position.X, anchor.Position.Y, cam.CFrame.Position.Z) or anchor.Position + Vector3.new(0, 0, -1)
	local pos = Vector3.new(anchor.Position.X, anchor.Position.Y - 2, anchor.Position.Z)
	Animator.Pose(boss.Rig, CFrame.lookAt(pos, look) * (hit and CFrame.new(0, 0, 1.5) or CFrame.new()), hit and "Celebrate" or "Idle", now)
end

------------------------------------------------------------------------------------------
function Animals.Init(registry)
	C = registry
	folder = workspace:FindFirstChild("ClientAnimals") or Instance.new("Folder")
	folder.Name = "ClientAnimals"
	folder.Parent = workspace
end

function Animals.Start()
	local last = os.clock()
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		local dt = math.min(now - last, 0.1)
		last = now
		updateActive(now)
		updateAmbient(now, dt)
		updateBoss(now)
	end)
	local bosses = workspace:WaitForChild("Bosses", 30)
	if bosses then
		bosses.ChildAdded:Connect(function(child)
			task.wait(0.1)
			if child:IsA("BasePart") then
				attachBoss(child)
			end
		end)
		for _, child in ipairs(bosses:GetChildren()) do
			if child:IsA("BasePart") then
				attachBoss(child)
			end
		end
	end
end

Animals.Debris = Debris
return Animals
