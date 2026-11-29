--!nonstrict
-- Animals menu: your collection (stacks per species + fusion tier). Search, sort,
-- favourites, sell, sell-all, showcase, quick fuse and storage overview.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Formulas = require(Shared.Util.Formulas)
local Format = require(Shared.Util.Format)
local ModelFactory = require(Shared.Visual.ModelFactory)

local Animal = Content.Animal
local Rarity = Content.Rarity

return function(UI)
	local Lib, C = UI.Lib, UI.C
	local Kit = require(script.Parent.Parent.MenuKit)
	local Col = Lib.Theme.Colors
	local root, content = UI.Window({ Name = "AnimalsMenu", Title = "Animals", Icon = "🐾", Color = Col.Green })
	local M: any = { Root = root, RefreshDelay = 1, Keys = { Animals = true, Favorites = true, Showcase = true, Upgrades = true } }

	local left, right = Kit.Split(content)
	local detail = Kit.Detail(right)
	local search, sortMode = "", "Income"
	local selectedKey = nil

	local header = Lib.New("Frame", { Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, Parent = left })
	local _, setStorage = Lib.Progress({ Size = UDim2.new(0.55, 0, 0, 30), Position = UDim2.fromOffset(0, 5), Color = Col.Green, Parent = header })
	local incomeLabel = Lib.DarkText({ Size = UDim2.new(0.43, 0, 0, 30), Position = UDim2.new(0.57, 0, 0, 5), Text = "", MaxText = 20, TextXAlignment = Enum.TextXAlignment.Right, Parent = header })
	local grid
	Kit.Toolbar(left, 44, {
		Search = function(t)
			search = t
			M.Refresh()
		end,
		Sort = { "Income", "Rarity", "Count", "Name" },
		OnSort = function(v)
			sortMode = v
			M.Refresh()
		end,
		Buttons = {
			{ Text = "Sell ≤ Rare", Color = "Red", Width = 120, OnClick = function()
				local res = C.Data.Request("SellAllAnimals", { MaxRarity = "Rare" })
				if res.Ok then
					UI.Toast(("Sold %d animals for 💵 %s"):format(res.Count, Format.Number(res.Value)), "Success", "💵")
					C.Audio.Play("Coins")
				end
			end },
			{ Text = "🧪 Fusion", Color = "Purple", Width = 100, OnClick = function()
				UI.Open("Fusion")
			end },
		},
	})
	grid = Kit.Grid(left, 88, UDim2.fromOffset(104, 128))

	local function entries()
		local data = C.Data.Get()
		local highest = data.Worlds.HighestEver
		local list = {}
		for key, count in pairs(data.Animals) do
			local id, tier = Animal.ParseKey(key)
			local def = id and Animal.Get(id)
			if def and count > 0 and (search == "" or string.find(string.lower(def.Name), search, 1, true)) then
				table.insert(list, { Key = key, Def = def, Tier = tier, Count = count, Income = Animal.GetIncome(def, tier, highest) })
			end
		end
		table.sort(list, function(a, b)
			local fa, fb = data.Favorites[a.Key] and 1 or 0, data.Favorites[b.Key] and 1 or 0
			if fa ~= fb then
				return fa > fb
			end
			if sortMode == "Rarity" then
				local ra, rb = Rarity.Index(a.Def.Rarity), Rarity.Index(b.Def.Rarity)
				if ra ~= rb then
					return ra > rb
				end
				return a.Tier > b.Tier
			elseif sortMode == "Count" then
				return a.Count > b.Count
			elseif sortMode == "Name" then
				return a.Def.Name < b.Def.Name
			end
			return a.Income > b.Income
		end)
		return list
	end

	local function showDetail(key)
		selectedKey = key
		detail.Clear()
		local data = C.Data.Get()
		local count = key and data.Animals[key]
		if not count then
			detail.Title.Text = "Select an animal"
			return
		end
		local id, tier = Animal.ParseKey(key)
		local def = Animal.Get(id)
		local stats = C.Data.Stats()
		local income = Animal.GetIncome(def, tier, data.Worlds.HighestEver) * stats.CashMult
		Lib.Viewport({ Size = UDim2.fromScale(1, 1), Parent = detail.Icon }, function()
			return ModelFactory.BuildAnimal(def, tier, { NoFx = true }).Model
		end)
		local tierName = tier > 0 and (Animal.GetTier(tier).Name .. " ") or ""
		detail.Title.Text = (data.Favorites[key] and "⭐ " or "") .. tierName .. def.Name .. "  x" .. count
		detail.Rarity(def.Rarity)
		detail.Desc.Text = def.Description
		local trait = Animal.Traits[def.Trait]
		detail.Stat("💵 Income each", "$" .. Format.Number(income) .. "/s", 1)
		detail.Stat("💰 Total income", "$" .. Format.Number(income * count) .. "/s", 2)
		detail.Stat("✨ Trait: " .. trait.Name, string.format(trait.Desc, Format.Percent(Animal.GetTraitValue(def))), 3)
		detail.Stat("🏷️ Sell value", "$" .. Format.Number(Animal.GetSellValue(def, tier, data.Worlds.HighestEver) * stats.CashMult), 4)
		if tier < Animal.MaxTier then
			detail.Stat("🧪 Fusion", count .. " / " .. Animal.FuseAmount .. " → " .. Animal.GetTier(tier + 1).Name, 5)
		end
		detail.Button(data.Favorites[key] and "Unfavorite" or "⭐ Favorite", "Yellow", function()
			C.Data.Request("FavoriteAnimal", { Key = key })
		end, 1)
		detail.Button("Sell 1", "Red", function()
			if C.Data.Request("SellAnimal", { Key = key, Amount = 1 }).Ok then
				C.Audio.Play("Coins")
			end
		end, 2)
		local inShowcase = table.find(data.Showcase or {}, key) ~= nil
		detail.Button(inShowcase and "Remove Showcase" or "🏆 Showcase", "Blue", function()
			local list = table.clone(data.Showcase or {})
			local idx = table.find(list, key)
			if idx then
				table.remove(list, idx)
			else
				if #list >= 3 then
					table.remove(list, 1)
				end
				table.insert(list, key)
			end
			C.Data.Request("SetShowcase", { Keys = list })
		end, 3)
		if count >= Animal.FuseAmount and tier < Animal.MaxTier then
			detail.Button("🧪 Fuse", "Purple", function()
				C.Data.Request("FuseAnimal", { Key = key })
			end, 4)
		else
			detail.Button("Sell All x" .. count, "Red", function()
				if C.Data.Request("SellAnimal", { Key = key, Amount = count }).Ok then
					C.Audio.Play("Coins")
				end
			end, 4)
		end
	end

	function M.Refresh()
		local data = C.Data.Get()
		if not data then
			return
		end
		local stats = C.Data.Stats()
		local n = Formulas.AnimalCount(data)
		setStorage(n / stats.Capacity, "🏠 " .. Format.Commas(n) .. " / " .. Format.Commas(stats.Capacity), n >= stats.Capacity and Col.Red or Col.Green)
		incomeLabel.Text = "💵 " .. Format.Number(stats.Income) .. "/s"
		Lib.Clear(grid, true)
		local list = entries()
		if #list == 0 then
			Kit.Empty(grid, "Throw drinks to attract animals!")
		end
		for i, e in ipairs(list) do
			if i > 250 then
				break
			end
			local tierName = e.Tier > 0 and (Animal.GetTier(e.Tier).Name .. " ") or ""
			Lib.Card({
				LayoutOrder = i, Size = UDim2.fromOffset(104, 128), Title = tierName .. e.Def.Name, Sub = "$" .. Format.Number(e.Income * stats.CashMult) .. "/s",
				RarityColor = e.Tier > 0 and Animal.GetTier(e.Tier).Color or Rarity.Color(e.Def.Rarity),
				Badge = "x" .. e.Count, Corner2 = data.Favorites[e.Key] and "⭐" or nil,
				Builder = function()
					return ModelFactory.BuildAnimal(e.Def, e.Tier, { NoFx = true }).Model
				end,
				OnClick = function()
					showDetail(e.Key)
				end,
				Parent = grid,
			})
		end
		if selectedKey then
			showDetail(selectedKey)
		end
	end

	function M.Open()
		selectedKey = nil
		M.Refresh()
		local list = entries()
		if list[1] then
			showDetail(list[1].Key)
		end
	end

	return M
end
