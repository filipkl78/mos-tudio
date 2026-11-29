--!nonstrict
-- Pets menu: inventory with equip / unequip / equip best / lock / delete / upgrade /
-- fuse (3 identical) and the boosts of every pet. Eggs are hatched in the Eggs menu.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Format = require(Shared.Util.Format)
local ModelFactory = require(Shared.Visual.ModelFactory)

local Pet = Content.Pet
local Rarity = Content.Rarity

return function(UI)
	local Lib, C = UI.Lib, UI.C
	local Kit = require(script.Parent.Parent.MenuKit)
	local Col = Lib.Theme.Colors
	local root, content = UI.Window({ Name = "PetsMenu", Title = "Pets", Icon = "🐶", Color = Col.Orange })
	local M: any = { Root = root, RefreshDelay = 1, Keys = { Pets = true, Gems = true, Settings = true } }

	local left, right = Kit.Split(content)
	local detail = Kit.Detail(right)
	local selectedUid = nil
	local search = ""
	local slotsLabel = Lib.DarkText({ Size = UDim2.new(1, 0, 0, 30), Text = "", MaxText = 20, TextXAlignment = Enum.TextXAlignment.Left, Parent = left })
	Kit.Toolbar(left, 34, {
		Search = function(t)
			search = t
			M.Refresh()
		end,
		Buttons = {
			{ Text = "Equip Best", Color = "Green", Width = 110, OnClick = function()
				C.Data.Request("EquipBestPets", {})
			end },
			{ Text = "Unequip All", Color = "Red", Width = 110, OnClick = function()
				C.Data.Request("UnequipAllPets", {})
			end },
			{ Text = "🥚 Eggs", Color = "Yellow", Width = 90, OnClick = function()
				UI.Open("Eggs")
			end },
		},
	})
	local grid = Kit.Grid(left, 78, UDim2.fromOffset(104, 128))

	local function boostLines(def, inst, highest)
		local out = {}
		for t, v in pairs(Pet.GetBoosts(def, inst.Tier, inst.Level, highest)) do
			table.insert(out, { Pet.BoostIcons[t] .. " " .. Pet.BoostNames[t], "+" .. Format.Percent(v) })
		end
		table.sort(out, function(a, b)
			return a[1] < b[1]
		end)
		return out
	end

	local function showDetail(uid)
		selectedUid = uid
		detail.Clear()
		local data = C.Data.Get()
		local inst = uid and data.Pets.Inventory[uid]
		if not inst then
			detail.Title.Text = "Select a pet"
			return
		end
		local def = Pet.Get(inst.Id)
		Lib.Viewport({ Size = UDim2.fromScale(1, 1), Parent = detail.Icon }, function()
			return ModelFactory.BuildPet(def, inst.Tier, { NoFx = true }).Model
		end)
		local tierName = inst.Tier > 0 and (Pet.Tiers[inst.Tier + 1].Name .. " ") or ""
		detail.Title.Text = (inst.Locked and "🔒 " or "") .. tierName .. def.Name .. "  Lv." .. inst.Level
		detail.Rarity(def.Rarity)
		local need = Pet.XPForLevel(inst.Level)
		detail.Desc.Text = inst.Level < Pet.MaxLevel and ("XP " .. math.floor(inst.XP or 0) .. " / " .. need .. " (throw & train to level up)") or "MAX LEVEL"
		for i, line in ipairs(boostLines(def, inst, data.Worlds.HighestEver)) do
			detail.Stat(line[1], line[2], i)
		end
		local equipped = table.find(data.Pets.Equipped, uid) ~= nil
		detail.Button(equipped and "Unequip" or "Equip", equipped and "Red" or "Green", function()
			C.Data.Request(equipped and "UnequipPet" or "EquipPet", { Uid = uid })
		end, 1)
		detail.Button(inst.Locked and "Unlock" or "🔒 Lock", "Gray", function()
			C.Data.Request("LockPet", { Uid = uid })
		end, 2)
		if inst.Level < Pet.MaxLevel then
			detail.Button("⬆ 💎" .. Pet.GemLevelCost(inst.Level), "Purple", function()
				if C.Data.Request("UpgradePet", { Uid = uid }).Ok then
					C.Audio.Play("Upgrade")
				end
			end, 3)
		end
		if inst.Tier < Pet.MaxTier then
			local same = 0
			for _, other in pairs(data.Pets.Inventory) do
				if other.Id == inst.Id and other.Tier == inst.Tier then
					same += 1
				end
			end
			detail.Button("✨ Fuse " .. same .. "/" .. Pet.FuseAmount, same >= Pet.FuseAmount and "Yellow" or "Gray", function()
				C.Data.Request("FusePets", { Uid = uid })
			end, 4)
		end
		if not inst.Locked then
			detail.Button("🗑 Delete", "Red", function()
				if C.Data.Request("DeletePets", { Uids = { uid } }).Ok then
					selectedUid = nil
				end
			end, 5)
		end
	end

	function M.Refresh()
		local data = C.Data.Get()
		if not data then
			return
		end
		local stats = C.Data.Stats()
		local n = 0
		for _ in pairs(data.Pets.Inventory) do
			n += 1
		end
		local boosts = {}
		for t, v in pairs(stats.PetBoosts or {}) do
			if v > 0 then
				table.insert(boosts, Pet.BoostIcons[t] .. "+" .. Format.Percent(v))
			end
		end
		slotsLabel.Text = ("🐾 Equipped %d/%d   🎒 %d/%d   %s"):format(#data.Pets.Equipped, stats.PetSlots, n, stats.PetStorage, table.concat(boosts, " "))
		Lib.Clear(grid, true)
		local list = {}
		for uid, inst in pairs(data.Pets.Inventory) do
			local def = Pet.Get(inst.Id)
			if def and (search == "" or string.find(string.lower(def.Name), search, 1, true)) then
				table.insert(list, { Uid = uid, Inst = inst, Def = def, Score = Pet.GetScore(def, inst.Tier, inst.Level, data.Worlds.HighestEver), Equipped = table.find(data.Pets.Equipped, uid) ~= nil })
			end
		end
		table.sort(list, function(a, b)
			if a.Equipped ~= b.Equipped then
				return a.Equipped
			end
			return a.Score > b.Score
		end)
		if #list == 0 then
			Kit.Empty(grid, "Hatch eggs to get pets!")
		end
		for i, e in ipairs(list) do
			local tierName = e.Inst.Tier > 0 and (Pet.Tiers[e.Inst.Tier + 1].Name .. " ") or ""
			Lib.Card({
				LayoutOrder = i, Size = UDim2.fromOffset(104, 128), Title = tierName .. e.Def.Name, Sub = "Lv." .. e.Inst.Level .. " · +" .. Format.Percent(e.Score),
				RarityColor = Rarity.Color(e.Def.Rarity), Badge = e.Equipped and "✅" or nil, Corner2 = e.Inst.Locked and "🔒" or nil,
				Builder = function()
					return ModelFactory.BuildPet(e.Def, e.Inst.Tier, { NoFx = true }).Model
				end,
				OnClick = function()
					showDetail(e.Uid)
				end,
				Parent = grid,
			})
		end
		if selectedUid then
			showDetail(selectedUid)
		end
	end

	function M.Open()
		selectedUid = nil
		M.Refresh()
		local data = C.Data.Get()
		if data and data.Pets.Equipped[1] then
			showDetail(data.Pets.Equipped[1])
		else
			showDetail(nil)
		end
	end

	return M
end
