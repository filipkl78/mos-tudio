--!nonstrict
-- Upgrades menu: cash upgrades (x1 / x10 / MAX), gem upgrades and training station levels.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Format = require(Shared.Util.Format)

local Upgrade = Content.Upgrade
local Training = Content.Training

return function(UI)
	local Lib, C = UI.Lib, UI.C
	local Kit = require(script.Parent.Parent.MenuKit)
	local Col = Lib.Theme.Colors
	local root, content = UI.Window({ Name = "UpgradesMenu", Title = "Upgrades", Icon = "⬆️", Color = Col.Purple })
	local M: any = { Root = root, Keys = { Upgrades = true, Cash = true, Gems = true, StationLevels = true, Worlds = true } }
	local tab = "Cash"
	local list

	local function effectText(u, level): string
		local v = level * u.PerLevel
		if u.Stat == "Capacity" or u.Stat == "PetStorage" then
			return "+" .. Format.Number(v) .. " slots"
		elseif u.Stat == "AttractBonus" then
			return "+" .. v .. " animals"
		elseif u.Stat == "AutoTrain" or u.Stat == "AutoCollect" then
			return level > 0 and "UNLOCKED" or "Locked"
		elseif u.Stat == "ComboWindow" then
			return "+" .. v .. "s window"
		end
		return "+" .. Format.Percent(v)
	end

	local function upgradeRow(u, order, data)
		local level = data.Upgrades[u.Id] or 0
		local maxed = level >= u.MaxLevel
		local balance = u.Currency == "Gems" and data.Gems or data.Cash
		local cost = maxed and 0 or Upgrade.GetCost(u, level)
		local r = Lib.Panel({ Size = UDim2.new(1, -10, 0, 74), LayoutOrder = order, BackgroundColor3 = Col.PanelAlt, Parent = list })
		Lib.New("TextLabel", { Size = UDim2.fromOffset(54, 54), Position = UDim2.fromOffset(8, 10), Text = u.Icon, Parent = r })
		Lib.DarkText({ Size = UDim2.new(1, -420, 0, 28), Position = UDim2.fromOffset(70, 6), Text = ("%s  Lv.%d/%d"):format(u.Name, level, u.MaxLevel), MaxText = 21, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
		Lib.DarkText({ Size = UDim2.new(1, -420, 0, 22), Position = UDim2.fromOffset(70, 34), Text = u.Desc, MaxText = 14, TextColor3 = Col.SubText, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Parent = r })
		Lib.DarkText({ Size = UDim2.new(1, -420, 0, 16), Position = UDim2.fromOffset(70, 55), Text = "Now: " .. effectText(u, level) .. (u.Reset and "  · resets on rebirth" or "  · permanent"), MaxText = 13, TextColor3 = Col.GreenDark, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
		if maxed then
			Lib.Button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(150, 46), Text = "MAX", Color = "Gray", Parent = r })
			return
		end
		local cur = u.Currency
		Lib.Button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -170, 0.5, 0), Size = UDim2.fromOffset(160, 46), Text = Kit.Money(cost, cur), TextSize = 18, Color = balance >= cost and "Green" or "Gray", OnClick = function()
			if C.Data.Request("BuyUpgrade", { Id = u.Id, Count = 1 }).Ok then
				C.Audio.Play("Upgrade")
			end
		end, Parent = r })
		if u.MaxLevel - level > 1 then
			Lib.Button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(150, 46), Text = "MAX ⬆", TextSize = 18, Color = balance >= cost and "Purple" or "Gray", OnClick = function()
				local res = C.Data.Request("BuyUpgrade", { Id = u.Id, Count = 100 })
				if res.Ok then
					C.Audio.Play("Upgrade")
					UI.Toast(("%s +%d levels"):format(u.Name, res.Bought or 1), "Success", u.Icon)
				end
			end, Parent = r })
		end
	end

	local function stationRows(data)
		local worldId = data.Worlds.Current
		local world = Content.World.Get(worldId)
		Lib.DarkText({ Size = UDim2.new(1, -10, 0, 30), LayoutOrder = 0, Text = "🏋️ Training stations in " .. world.Name .. " (+" .. math.floor(Training.LevelBonus * 100) .. "% gain per level)", MaxText = 18, TextXAlignment = Enum.TextXAlignment.Left, Parent = list })
		for s, st in ipairs(Training.Stations[worldId]) do
			local level = data.StationLevels[st.Id] or 0
			local maxed = level >= Training.MaxStationLevel
			local cost = maxed and 0 or Training.GetUpgradeCost(st, level)
			local r = Lib.Panel({ Size = UDim2.new(1, -10, 0, 70), LayoutOrder = s, BackgroundColor3 = Col.PanelAlt, Parent = list })
			Lib.New("TextLabel", { Size = UDim2.fromOffset(54, 54), Position = UDim2.fromOffset(8, 8), Text = "🏋️", Parent = r })
			Lib.DarkText({ Size = UDim2.new(1, -260, 0, 28), Position = UDim2.fromOffset(70, 6), Text = ("%s  Lv.%d/%d"):format(st.Name, level, Training.MaxStationLevel), MaxText = 20, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
			Lib.DarkText({ Size = UDim2.new(1, -260, 0, 24), Position = UDim2.fromOffset(70, 36), Text = ("Base +%s/rep · requires %s power"):format(Format.Number(st.Gain), Format.Number(st.RequiredPower)), MaxText = 15, TextColor3 = Col.SubText, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
			Lib.Button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(170, 46), Text = maxed and "MAX" or Kit.Money(cost), TextSize = 18, Color = maxed and "Gray" or (data.Cash >= cost and "Green" or "Gray"), OnClick = function()
				if not maxed and C.Data.Request("UpgradeStation", { Station = st.Id }).Ok then
					C.Audio.Play("Upgrade")
				end
			end, Parent = r })
		end
	end

	local _, selectTab = Lib.Tabs({ Tabs = {
		{ Id = "Cash", Text = "💵 Cash Upgrades" }, { Id = "Gems", Text = "💎 Gem Upgrades" }, { Id = "Stations", Text = "🏋️ Stations" },
	}, Parent = content, OnSelect = function(id)
		tab = id
		M.Refresh()
	end })
	list = Kit.List(content, 48)

	function M.Refresh()
		local data = C.Data.Get()
		if not data then
			return
		end
		local y = list.CanvasPosition
		Lib.Clear(list)
		if tab == "Cash" then
			for i, u in ipairs(Upgrade.Cash) do
				upgradeRow(u, i, data)
			end
		elseif tab == "Gems" then
			for i, u in ipairs(Upgrade.Gems) do
				upgradeRow(u, i, data)
			end
		else
			stationRows(data)
		end
		list.CanvasPosition = y
	end

	function M.Open(params)
		selectTab(params.Tab or "Cash")
	end

	return M
end
