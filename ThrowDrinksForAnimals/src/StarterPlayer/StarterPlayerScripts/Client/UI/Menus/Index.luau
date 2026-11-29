--!nonstrict
-- Index (Bestiary / Animal Encyclopedia): every species per world, events and
-- exclusives. Undiscovered species show as silhouettes. Completion % with claimable
-- collection rewards, and an encyclopedia entry with chances per zone.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Formulas = require(Shared.Util.Formulas)
local Format = require(Shared.Util.Format)
local ModelFactory = require(Shared.Visual.ModelFactory)

local Animal = Content.Animal
local Rarity = Content.Rarity
local World = Content.World
local Reward = Content.Reward

return function(UI)
	local Lib, C = UI.Lib, UI.C
	local Kit = require(script.Parent.Parent.MenuKit)
	local Col = Lib.Theme.Colors
	local root, content = UI.Window({ Name = "IndexMenu", Title = "Index", Icon = "📖", Color = Col.Blue })
	local M: any = { Root = root, RefreshDelay = 1, Keys = { Index = true, Collection = true } }

	local left, right = Kit.Split(content, 0.6)
	local detail = Kit.Detail(right)
	local tabs = {}
	for w = 1, World.Count do
		table.insert(tabs, { Id = tostring(w), Text = "W" .. w, Width = 56 })
	end
	table.insert(tabs, { Id = "Event", Text = "🎉 Events" })
	table.insert(tabs, { Id = "Exclusive", Text = "⭐ Exclusive" })
	local currentTab = "1"
	local progressFrame = Lib.New("Frame", { Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, Parent = left })
	local _, setProgress = Lib.Progress({ Size = UDim2.new(0.5, 0, 0, 30), Position = UDim2.fromOffset(0, 5), Color = Col.Blue, Parent = progressFrame })
	local rewardRow = Lib.New("Frame", { Position = UDim2.new(0.52, 0, 0, 2), Size = UDim2.new(0.48, 0, 0, 36), BackgroundTransparency = 1, List = { Dir = Enum.FillDirection.Horizontal, Padding = 4 }, Parent = progressFrame })
	local grid = Kit.Grid(left, 90, UDim2.fromOffset(96, 118))

	local function speciesFor(tab)
		if tab == "Event" then
			local out = {}
			for _, ev in ipairs(Content.Event.Events) do
				for _, def in ipairs(Content.SpeciesByWorld[ev.WorldId] or {}) do
					table.insert(out, def)
				end
			end
			return out
		elseif tab == "Exclusive" then
			return Content.SpeciesByWorld[0] or {}
		end
		return Content.SpeciesByWorld[tonumber(tab)] or {}
	end

	local function showDetail(def)
		detail.Clear()
		if not def then
			return
		end
		local data = C.Data.Get()
		local entry = data.Index[def.Id]
		local found = entry ~= nil
		Lib.Viewport({ Size = UDim2.fromScale(1, 1), Silhouette = not found, Parent = detail.Icon }, function()
			return ModelFactory.BuildAnimal(def, found and (entry.T or 0) or 0, { NoFx = true }).Model
		end)
		detail.Title.Text = found and def.Name or "???"
		detail.Rarity(def.Rarity)
		detail.Desc.Text = found and def.Description or "Not discovered yet. Keep throwing!"
		local stats = C.Data.Stats()
		local income = Animal.GetIncome(def, 0, data.Worlds.HighestEver) * stats.CashMult
		local trait = Animal.Traits[def.Trait]
		detail.Stat("💵 Income", found and ("$" .. Format.Number(income) .. "/s") or "???", 1)
		detail.Stat("✨ " .. trait.Name, string.format(trait.Desc, Format.Percent(Animal.GetTraitValue(def))), 2)
		if def.World >= 1 and def.World <= World.Count then
			local w = World.Get(def.World)
			detail.Stat("📍 Habitat", w.Name .. " · Zone " .. def.Zone .. "+", 3)
			local chances = Formulas.ZoneChances(def.World, math.min(def.Zone + 1, 6), stats.Luck)
			for _, ch in ipairs(chances) do
				if ch.Animal.Id == def.Id then
					detail.Stat("🎲 Chance (zone " .. math.min(def.Zone + 1, 6) .. ")", Format.Chance(ch.Chance), 4)
				end
			end
		elseif def.Event then
			detail.Stat("🎉 Event", Content.Event.Get(def.Event).Name, 3)
		else
			detail.Stat("⭐ Source", def.Source or "Exclusive", 3)
		end
		if found then
			detail.Stat("🐾 Caught", Format.Commas(entry.C or 0), 5)
			detail.Stat("🏅 Best tier", Animal.GetTier(entry.T or 0).Name, 6)
		end
	end

	local function rebuild()
		local data = C.Data.Get()
		if not data then
			return
		end
		Lib.Clear(grid)
		Lib.Clear(rewardRow)
		local list = speciesFor(currentTab)
		local found = 0
		for i, def in ipairs(list) do
			local entry = data.Index[def.Id]
			if entry then
				found += 1
			end
			Lib.Card({
				LayoutOrder = i, Size = UDim2.fromOffset(96, 118), Title = entry and def.Name or "???", Sub = def.Rarity,
				SubColor = Rarity.Color(def.Rarity), RarityColor = entry and Rarity.Color(def.Rarity) or Col.Gray, Silhouette = entry == nil,
				Builder = function()
					return ModelFactory.BuildAnimal(def, 0, { NoFx = true }).Model
				end,
				OnClick = function()
					showDetail(def)
				end,
				Parent = grid,
			})
		end
		local pct = #list > 0 and found / #list or 0
		setProgress(pct, ("📖 %d / %d  (%d%%)"):format(found, #list, math.floor(pct * 100)))
		local worldId = tonumber(currentTab)
		if worldId then
			local claimed = data.Collection[tostring(worldId)] or {}
			for _, step in ipairs(Reward.Collection) do
				local done = claimed[tostring(step.Percent)]
				local reached = pct * 100 >= step.Percent
				Lib.Button({ Size = UDim2.fromOffset(84, 34), Text = done and ("✅" .. step.Percent .. "%") or (step.Percent .. "%"), TextSize = 16, Color = done and "Gray" or (reached and "Yellow" or "Blue"), OnClick = function()
					if not done and reached then
						C.Data.Request("ClaimCollection", { World = worldId, Percent = step.Percent })
					elseif not done then
						UI.Toast(("Reward at %d%%: %s +%d%% cash forever"):format(step.Percent, UI.RewardText(step.Rewards), math.floor(step.CashBonus * 100)), "Info", "📖")
					end
				end, Parent = rewardRow })
			end
		end
	end

	local _, selectTab = Lib.Tabs({ Tabs = tabs, Parent = left, OnSelect = function(id)
		currentTab = id
		rebuild()
	end })

	function M.Refresh()
		rebuild()
	end

	function M.Open(params)
		local data = C.Data.Get()
		selectTab(params.Tab or tostring(data and data.Worlds.Current or 1))
		-- preselect the first discovered species so the detail panel is never empty
		local list = speciesFor(currentTab)
		local first = nil
		for _, def in ipairs(list) do
			if data and data.Index[def.Id] then
				first = def
				break
			end
		end
		showDetail(first or list[1])
	end

	return M
end
