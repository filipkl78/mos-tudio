--!nonstrict
-- CosmeticService: titles, character trails, throw styles, landing effects, the overhead
-- name tag (title + rebirths), player settings and public profiles / animal showcase.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Formulas = require(Shared.Util.Formulas)
local Format = require(Shared.Util.Format)

local Cosmetic = Content.Cosmetic

local CosmeticService = {}
local S

local CATEGORY_KEYS = {
	Titles = "Title", Trails = "Trail", ThrowStyles = "ThrowStyle", LandingEffects = "LandingEffect",
}

function CosmeticService.Unlock(player: Player, category: string, id: string)
	local data = S.PlayerData.Get(player)
	if not data or not CATEGORY_KEYS[category] then
		return
	end
	if not Cosmetic[category][id] then
		return
	end
	if not data.Cosmetics[category][id] then
		data.Cosmetics[category][id] = true
		S.PlayerData.MarkDirty(player, "Cosmetics")
	end
end

------------------------------------------------------------------------------------------
-- Character visuals
------------------------------------------------------------------------------------------
local function applyNameTag(player: Player)
	local data = S.PlayerData.Get(player)
	local char = player.Character
	local head = char and char:FindFirstChild("Head")
	if not data or not head then
		return
	end
	local gui = head:FindFirstChild("TDFA_Tag")
	if not gui then
		gui = Instance.new("BillboardGui")
		gui.Name = "TDFA_Tag"
		gui.Size = UDim2.fromOffset(220, 56)
		gui.StudsOffset = Vector3.new(0, 2.8, 0)
		gui.MaxDistance = 90
		gui.AlwaysOnTop = false
		gui.Parent = head
		local title = Instance.new("TextLabel")
		title.Name = "Title"
		title.BackgroundTransparency = 1
		title.Size = UDim2.new(1, 0, 0.45, 0)
		title.Font = Enum.Font.FredokaOne
		title.TextScaled = true
		title.TextStrokeTransparency = 0.3
		title.Parent = gui
		local name = Instance.new("TextLabel")
		name.Name = "PlayerName"
		name.BackgroundTransparency = 1
		name.Position = UDim2.new(0, 0, 0.45, 0)
		name.Size = UDim2.new(1, 0, 0.55, 0)
		name.Font = Enum.Font.FredokaOne
		name.TextScaled = true
		name.TextColor3 = Color3.new(1, 1, 1)
		name.TextStrokeTransparency = 0.2
		name.Parent = gui
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum then
			hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	local t = Cosmetic.Titles[data.Cosmetics.Title] or Cosmetic.Titles.Rookie
	gui.Title.Text = "« " .. t.Name .. " »"
	gui.Title.TextColor3 = t.Color
	gui.PlayerName.Text = player.DisplayName .. (data.Rebirths > 0 and ("  ♻️" .. data.Rebirths) or "")
end

local function applyTrail(player: Player)
	local data = S.PlayerData.Get(player)
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not data or not hrp then
		return
	end
	local old = hrp:FindFirstChild("TDFA_Trail")
	if old then
		old:Destroy()
	end
	local cfg = Cosmetic.Trails[data.Cosmetics.Trail]
	if not cfg or not cfg.Colors then
		return
	end
	local a0 = hrp:FindFirstChild("TDFA_TrailA0") or Instance.new("Attachment")
	a0.Name = "TDFA_TrailA0"
	a0.Position = Vector3.new(0, 0.9, 0)
	a0.Parent = hrp
	local a1 = hrp:FindFirstChild("TDFA_TrailA1") or Instance.new("Attachment")
	a1.Name = "TDFA_TrailA1"
	a1.Position = Vector3.new(0, -0.9, 0)
	a1.Parent = hrp
	local trail = Instance.new("Trail")
	trail.Name = "TDFA_Trail"
	trail.Attachment0 = a0
	trail.Attachment1 = a1
	trail.Lifetime = 0.6
	trail.LightEmission = 0.6
	trail.Transparency = NumberSequence.new(0.2, 1)
	local kps = {}
	for i, col in ipairs(cfg.Colors) do
		table.insert(kps, ColorSequenceKeypoint.new((i - 1) / math.max(1, #cfg.Colors - 1), col))
	end
	if #kps == 1 then
		table.insert(kps, ColorSequenceKeypoint.new(1, cfg.Colors[1]))
	end
	trail.Color = ColorSequence.new(kps)
	trail.Parent = hrp
end

local function applyAll(player: Player)
	applyNameTag(player)
	applyTrail(player)
	local data = S.PlayerData.Get(player)
	if data then
		player:SetAttribute("ThrowStyle", data.Cosmetics.ThrowStyle)
		player:SetAttribute("LandingEffect", data.Cosmetics.LandingEffect)
		player:SetAttribute("Trail", data.Cosmetics.Trail)
	end
end

------------------------------------------------------------------------------------------
-- Actions
------------------------------------------------------------------------------------------
local function equip(player, payload)
	local data = S.PlayerData.Get(player)
	local category = S.AntiExploit.String(payload.Category, 20)
	local id = S.AntiExploit.String(payload.Id, 40)
	local key = category and CATEGORY_KEYS[category]
	if not key or not id or not data.Cosmetics[category][id] then
		return { Ok = false, Error = "Not unlocked" }
	end
	data.Cosmetics[key] = id
	S.PlayerData.MarkDirty(player, "Cosmetics")
	applyAll(player)
	return { Ok = true }
end

local function buy(player, payload)
	local data = S.PlayerData.Get(player)
	local category = S.AntiExploit.String(payload.Category, 20)
	local id = S.AntiExploit.String(payload.Id, 40)
	local cfg = category and CATEGORY_KEYS[category] and id and Cosmetic[category][id]
	if not cfg or cfg.Source ~= "Gems" then
		return { Ok = false, Error = "Not for sale" }
	end
	if data.Cosmetics[category][id] then
		return { Ok = false, Error = "Already owned" }
	end
	if not S.PlayerData.Spend(player, "Gems", cfg.Price) then
		return { Ok = false, Error = "Not enough gems" }
	end
	CosmeticService.Unlock(player, category, id)
	data.Cosmetics[CATEGORY_KEYS[category]] = id
	applyAll(player)
	return { Ok = true }
end

local SETTINGS = {
	Music = "Volume", SFX = "Volume", Ambient = "Volume",
	LowGraphics = "Bool", ShowOthersThrows = "Bool", FollowCamera = "Bool", AutoEquipPets = "Bool",
	AutoThrow = "Bool", AutoTrain = "Bool", ReplaceWorst = "Bool", ShowTitles = "Bool",
}

local function setSetting(player, payload)
	local data = S.PlayerData.Get(player)
	local key = S.AntiExploit.String(payload.Key, 24)
	if key == "AutoSell" then
		local rarity = S.AntiExploit.String(payload.Rarity, 20)
		if not rarity or not Content.Rarity.Rarities[rarity] or Content.Rarity.Index(rarity) > 6 then
			return { Ok = false, Error = "Invalid rarity" }
		end
		data.Settings.AutoSell[rarity] = payload.Value == true or nil
	else
		local kind = key and SETTINGS[key]
		if not kind then
			return { Ok = false, Error = "Unknown setting" }
		end
		if kind == "Volume" then
			local v = S.AntiExploit.Number(payload.Value, 0, 1)
			if not v then
				return { Ok = false, Error = "Invalid value" }
			end
			data.Settings[key] = v
		else
			data.Settings[key] = payload.Value == true
		end
	end
	S.PlayerData.MarkDirty(player, "Settings")
	return { Ok = true }
end

local function getProfile(_player, payload)
	local target = Players:GetPlayerByUserId(S.AntiExploit.Integer(payload.UserId, 1, 1e12) or 0)
	local data = target and S.PlayerData.Get(target)
	if not data then
		return { Ok = false, Error = "Player not found" }
	end
	local pets = {}
	for _, uid in ipairs(data.Pets.Equipped) do
		local p = data.Pets.Inventory[uid]
		if p then
			table.insert(pets, { Id = p.Id, Tier = p.Tier, Level = p.Level })
		end
	end
	return {
		Ok = true,
		Profile = {
			UserId = target.UserId, Name = target.DisplayName, Title = data.Cosmetics.Title,
			Rebirths = data.Rebirths, Power = data.ThrowPower, BestDistance = data.BestDistance,
			Species = Formulas.DiscoveredCount(data), Animals = Formulas.AnimalCount(data),
			World = data.Worlds.HighestEver, Showcase = data.Showcase, Pets = pets,
			PlayTime = data.Stats.PlayTime, Throws = data.Stats.TotalThrows,
		},
	}
end

local function tutorial(player, payload)
	local data = S.PlayerData.Get(player)
	data.TutorialStep = S.AntiExploit.Integer(payload.Step, 0, 99) or data.TutorialStep
	S.PlayerData.MarkDirty(player, "TutorialStep")
	return { Ok = true }
end

function CosmeticService.Init(registry)
	S = registry
	S.Action.Register("EquipCosmetic", equip, { Rate = 3, Burst = 6 })
	S.Action.Register("BuyCosmetic", buy, { Rate = 2, Burst = 4 })
	S.Action.Register("SetSetting", setSetting, { Rate = 8, Burst = 15 })
	S.Action.Register("GetProfile", getProfile, { Rate = 1, Burst = 3 })
	S.Action.Register("SetTutorialStep", tutorial, { Rate = 2, Burst = 4 })
end

function CosmeticService.Start()
	local function hook(player)
		player.CharacterAdded:Connect(function(char)
			char:WaitForChild("Head", 10)
			char:WaitForChild("HumanoidRootPart", 10)
			S.PlayerData.WaitFor(player, 30)
			applyAll(player)
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, p in ipairs(Players:GetPlayers()) do
		hook(p)
	end
	S.PlayerData.Loaded:Connect(function(player)
		applyAll(player)
	end)
	S.PlayerData.Changed:Connect(function(player, key)
		if key == "Rebirths" then
			applyNameTag(player)
		end
	end)
end

CosmeticService.Format = Format
return CosmeticService
