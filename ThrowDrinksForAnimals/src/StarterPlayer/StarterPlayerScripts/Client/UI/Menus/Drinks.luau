--!nonstrict
-- Drinks menu: browse every drink by world (+ special drinks), see full stats, buy,
-- upgrade (levels 0-10) and equip. Shows the required world for locked drinks.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Formulas = require(Shared.Util.Formulas)
local Format = require(Shared.Util.Format)
local ModelFactory = require(Shared.Visual.ModelFactory)

local Drink = Content.Drink
local World = Content.World

return function(UI)
	local Lib, C = UI.Lib, UI.C
	local Kit = require(script.Parent.Parent.MenuKit)
	local Col = Lib.Theme.Colors
	local root, content = UI.Window({ Name = "DrinksMenu", Title = "Drinks", Icon = "🥤", Color = Col.Blue })
	local M: any = { Root = root, RefreshDelay = 1, Keys = { Drinks = true, Cash = true, Worlds = true } }

	local left, right = Kit.Split(content)
	local tabs = { { Id = "Special", Text = "⭐ Special" } }
	for w = 1, World.Count do
		table.insert(tabs, { Id = tostring(w), Text = "W" .. w, Width = 58 })
	end
	local currentTab = "1"
	local selected = nil
	local search = ""
	local grid
	local detail = Kit.Detail(right)

	local function listFor(tab)
		local out = {}
		for _, id in ipairs(Drink.Order) do
			local d = Drink.Get(id)
			if tab == "Special" then
				if d.Source ~= "Shop" then
					table.insert(out, d)
				end
			elseif d.Source == "Shop" and tostring(d.World) == tab then
				table.insert(out, d)
			end
		end
		return out
	end

	local function sourceText(d): string
		if d.Source == "Secret" then
			return "🗝️ Found in a secret cave of " .. World.Get(d.World).Name
		elseif d.Source == "Event" then
			return "🎉 " .. (Content.Event.Get(d.Event) and Content.Event.Get(d.Event).Name or "Event") .. " shop"
		elseif d.Source == "Quest" then
			return "📜 Quest reward"
		elseif d.Source == "Achievement" then
			return "🏆 Achievement reward"
		elseif d.Source == "Rebirth" then
			return "♻️ Rebirth milestone reward"
		elseif d.Source == "Code" then
			return "🎟️ Code reward"
		end
		return ""
	end

	local function showDetail(d)
		selected = d
		detail.Clear()
		if not d then
			return
		end
		local data = C.Data.Get()
		local owned = data.Drinks.Owned[d.Id]
		local level = owned and owned.Level or 0
		local s = Drink.GetStats(d, level, data.Worlds.HighestEver)
		local stats = C.Data.Stats()
		Lib.Viewport({ Size = UDim2.fromScale(1, 1), Parent = detail.Icon }, function()
			return ModelFactory.BuildDrink(d, { NoFx = true })
		end)
		detail.Title.Text = d.Name .. (owned and level > 0 and ("  Lv." .. level) or "")
		detail.Rarity(d.Rarity)
		detail.Desc.Text = d.Description ~= "" and d.Description or sourceText(d)
		detail.Stat("💪 Throw Power", Format.Multiplier(s.PowerMult), 1)
		detail.Stat("📏 Distance", Format.Multiplier(s.DistanceMult), 2)
		detail.Stat("🧲 Attraction", s.Radius .. " studs · " .. Formulas.AttractCount(s, stats) .. " animals", 3)
		detail.Stat("🍀 Luck", Format.Multiplier(s.Luck), 4)
		detail.Stat("✨ Rarity Bonus", Format.Percent(s.RarityBonus) .. " Silver", 5)
		detail.Stat("💵 Value", "$" .. Format.Number(s.Value) .. " / throw", 6)
		local preview = Formulas.ThrowDistance(data.ThrowPower, s, stats, 1, false, false, 0)
		detail.Stat("🎯 Your throw", "~" .. Format.Distance(preview), 7)
		if owned then
			local equipped = data.Drinks.Equipped == d.Id
			detail.Button(equipped and "✅ Equipped" or "Equip", equipped and "Gray" or "Green", function()
				if C.Data.Request("EquipDrink", { Id = d.Id }).Ok then
					C.Audio.Play("Equip")
				end
			end, 1)
			if level < Drink.MaxLevel then
				local cost = Drink.GetUpgradeCost(d, level)
				if d.Source ~= "Shop" then
					cost = math.max(cost, World.Get(data.Worlds.HighestEver).NextCash * 0.01 * (1.65 ^ level))
				end
				detail.Button("⬆ " .. Kit.Money(cost), data.Cash >= cost and "Purple" or "Gray", function()
					if C.Data.Request("UpgradeDrink", { Id = d.Id }).Ok then
						C.Audio.Play("Upgrade")
					end
				end, 2)
			else
				detail.Button("MAX LEVEL", "Gray", function() end, 2)
			end
		elseif d.Source == "Shop" then
			local price = Drink.GetPrice(d)
			local unlocked = data.Worlds.Unlocked[tostring(d.World)]
			if unlocked then
				detail.Button("Buy " .. Kit.Money(price), data.Cash >= price and "Green" or "Gray", function()
					if C.Data.Request("BuyDrink", { Id = d.Id }).Ok then
						C.Audio.Play("Purchase")
						UI.Banner("🥤 " .. d.Name .. " equipped!", Content.Rarity.Color(d.Rarity))
					end
				end, 1)
			else
				detail.Button("🔒 World " .. d.World, "Gray", function()
					UI.Open("Worlds")
				end, 1)
			end
		else
			detail.Button("🔒 " .. d.Source, "Gray", function() end, 1)
		end
		detail.Button("Equip Best", "Blue", function()
			C.Data.Request("EquipBestDrink", {})
		end, 3)
	end

	local function rebuild()
		Lib.Clear(grid, true)
		local data = C.Data.Get()
		if not data then
			return
		end
		for i, d in ipairs(listFor(currentTab)) do
			if search == "" or string.find(string.lower(d.Name), search, 1, true) then
				local owned = data.Drinks.Owned[d.Id]
				local sub
				if data.Drinks.Equipped == d.Id then
					sub = "✅ EQUIPPED"
				elseif owned then
					sub = "OWNED" .. (owned.Level > 0 and (" Lv." .. owned.Level) or "")
				elseif d.Source == "Shop" then
					sub = data.Worlds.Unlocked[tostring(d.World)] and Kit.Money(Drink.GetPrice(d)) or ("🔒 World " .. d.World)
				else
					sub = "🔒 " .. d.Source
				end
				Lib.Card({
					LayoutOrder = i, Title = d.Name, Sub = sub, RarityColor = Content.Rarity.Color(d.Rarity),
					Builder = function()
						return ModelFactory.BuildDrink(d, { NoFx = true })
					end,
					OnClick = function()
						showDetail(d)
					end,
					Parent = grid,
				})
			end
		end
	end

	local tabBar, selectTab = Lib.Tabs({ Tabs = tabs, Parent = left, OnSelect = function(id)
		currentTab = id
		rebuild()
	end })
	tabBar.Size = UDim2.new(1, 0, 0, 42)
	Kit.Toolbar(left, 46, { Search = function(text)
		search = text
		rebuild()
	end })
	grid = Kit.Grid(left, 90)

	function M.Open(params)
		local data = C.Data.Get()
		local tab = params.World and tostring(params.World) or tostring(data and data.Worlds.Current or 1)
		selectTab(tab)
		local eq = data and Drink.Get(data.Drinks.Equipped)
		showDetail(eq)
	end

	function M.Refresh()
		rebuild()
		if selected then
			showDetail(selected)
		end
	end

	return M
end
