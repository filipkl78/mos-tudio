--!nonstrict
-- Shop menu: Game Passes, Gems & Boost products (Robux), Gem Shop boosts, Cosmetics
-- (titles, trails, throw styles, landing effects) and World Token perks.

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Format = require(Shared.Util.Format)

local Mon = Content.Monetization
local Cosmetic = Content.Cosmetic
local Reward = Content.Reward

return function(UI)
	local Lib, C = UI.Lib, UI.C
	local Kit = require(script.Parent.Parent.MenuKit)
	local Col = Lib.Theme.Colors
	local root, content = UI.Window({ Name = "ShopMenu", Title = "Shop", Icon = "🛒", Color = Col.Pink })
	local M: any = { Root = root, Keys = { Gems = true, Passes = true, Cosmetics = true, WorldTokens = true, WorldPerks = true } }
	local tab = "Passes"
	local list
	local studio = RunService:IsStudio()

	local function available(item): boolean
		return item.Id ~= 0 or (studio and Content.Game.StudioSimulatePurchases)
	end

	local function row(order, icon, title, desc, buttonText, buttonColor, onClick)
		local r = Lib.Panel({ Size = UDim2.new(1, -10, 0, 70), LayoutOrder = order, BackgroundColor3 = Col.PanelAlt, Parent = list })
		Lib.New("TextLabel", { Size = UDim2.fromOffset(56, 56), Position = UDim2.fromOffset(8, 7), Text = icon, Parent = r })
		Lib.DarkText({ Size = UDim2.new(1, -260, 0, 30), Position = UDim2.fromOffset(72, 6), Text = title, MaxText = 22, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
		Lib.DarkText({ Size = UDim2.new(1, -260, 0, 26), Position = UDim2.fromOffset(72, 38), Text = desc or "", MaxText = 15, TextColor3 = Col.SubText, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Parent = r })
		local b = Lib.Button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(170, 46), Text = buttonText, Color = buttonColor, TextSize = 18, OnClick = onClick, Parent = r })
		return r, b
	end

	local function buildPasses(data)
		local order = 0
		for _, key in ipairs(Mon.GamePassOrder) do
			local p = Mon.GamePasses[key]
			if available(p) then
				order += 1
				local owned = data.Passes[key]
				row(order, p.Icon, p.Name, p.Desc, owned and "✅ OWNED" or ("R$ " .. p.Price .. (p.Id == 0 and " (test)" or "")), owned and "Gray" or "Green", function()
					if not owned then
						local res = C.Data.Request("BuyGamePass", { Key = key })
						if res.Ok and res.Simulated then
							UI.Toast("Studio test purchase granted: " .. p.Name, "Success", "🛠️")
						end
					end
				end)
			end
		end
		if order == 0 then
			Kit.Empty(list, "Game passes are coming soon!")
		end
	end

	local function buildProducts()
		local order = 0
		for _, key in ipairs(Mon.ProductOrder) do
			local p = Mon.Products[key]
			if available(p) then
				order += 1
				row(order, p.Icon, p.Name, UI.RewardText(p.Grant), "R$ " .. p.Price .. (p.Id == 0 and " (test)" or ""), "Green", function()
					C.Data.Request("BuyProduct", { Key = key })
				end)
			end
		end
		for i, item in ipairs(Mon.GemShop) do
			row(100 + i, item.Icon, item.Name, "Bought with gems", "💎 " .. item.Cost, "Blue", function()
				if C.Data.Request("BuyGemItem", { Id = item.Id }).Ok then
					C.Audio.Play("Purchase")
				end
			end)
		end
	end

	local CATS = { { "Titles", "🏷️", "Title" }, { "Trails", "✨", "Trail" }, { "ThrowStyles", "🤾", "ThrowStyle" }, { "LandingEffects", "💥", "LandingEffect" } }
	local function buildCosmetics(data)
		local order = 0
		for _, cat in ipairs(CATS) do
			order += 1
			Lib.DarkText({ Size = UDim2.new(1, -10, 0, 30), LayoutOrder = order, Text = cat[2] .. " " .. cat[1]:gsub("(%l)(%u)", "%1 %2"), MaxText = 22, TextXAlignment = Enum.TextXAlignment.Left, Parent = list })
			local items = {}
			for id, cfg in pairs(Cosmetic[cat[1]]) do
				table.insert(items, { Id = id, Cfg = cfg })
			end
			table.sort(items, function(a, b)
				return (a.Cfg.Order or 50) < (b.Cfg.Order or 50) or ((a.Cfg.Order or 50) == (b.Cfg.Order or 50) and a.Id < b.Id)
			end)
			for _, it in ipairs(items) do
				local owned = data.Cosmetics[cat[1]][it.Id]
				local equipped = data.Cosmetics[cat[3]] == it.Id
				if owned or it.Cfg.Source == "Gems" then
					order += 1
					local text, color, fn
					if equipped then
						text, color, fn = "✅ Equipped", "Gray", function() end
					elseif owned then
						text, color, fn = "Equip", "Green", function()
							C.Data.Request("EquipCosmetic", { Category = cat[1], Id = it.Id })
						end
					else
						text, color, fn = "💎 " .. it.Cfg.Price, "Blue", function()
							if C.Data.Request("BuyCosmetic", { Category = cat[1], Id = it.Id }).Ok then
								C.Audio.Play("Purchase")
							end
						end
					end
					row(order, cat[2], it.Cfg.Name or it.Id, it.Cfg.Desc or ("Source: " .. (it.Cfg.Source or "")), text, color, fn)
				end
			end
		end
	end

	local function buildPerks(data)
		Lib.DarkText({ Size = UDim2.new(1, -10, 0, 30), LayoutOrder = 0, Text = "🌍 World Tokens: " .. Format.Number(data.WorldTokens) .. "  (earned from world quests, secrets and collections)", MaxText = 18, TextXAlignment = Enum.TextXAlignment.Left, Parent = list })
		for i, perk in ipairs(Reward.WorldPerks) do
			local level = data.WorldPerks[perk.Id] or 0
			local maxed = level >= perk.MaxLevel
			local cost = Reward.GetPerkCost(perk, level)
			row(i, perk.Icon, ("%s  Lv.%d/%d"):format(perk.Name, level, perk.MaxLevel), perk.Desc .. "  (now +" .. Format.Percent(level * perk.PerLevel) .. ")", maxed and "MAX" or ("🌍 " .. cost), maxed and "Gray" or (data.WorldTokens >= cost and "Green" or "Gray"), function()
				if not maxed and C.Data.Request("BuyWorldPerk", { Id = perk.Id }).Ok then
					C.Audio.Play("Upgrade")
				end
			end)
		end
	end

	local _, selectTab = Lib.Tabs({ Tabs = {
		{ Id = "Passes", Text = "🎫 Passes" }, { Id = "Gems", Text = "💎 Gems & Boosts" },
		{ Id = "Cosmetics", Text = "✨ Cosmetics" }, { Id = "Perks", Text = "🌍 World Perks" },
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
		Lib.Clear(list)
		if tab == "Passes" then
			buildPasses(data)
		elseif tab == "Gems" then
			buildProducts()
		elseif tab == "Cosmetics" then
			buildCosmetics(data)
		else
			buildPerks(data)
		end
	end

	function M.Open(params)
		selectTab(params.Tab or "Passes")
	end

	return M
end
