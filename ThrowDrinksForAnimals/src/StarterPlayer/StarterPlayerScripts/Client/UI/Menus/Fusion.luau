--!nonstrict
-- Fusion Lab: fuse 5 identical animals into the next tier (Silver, Golden, Rainbow,
-- Cosmic). Shows every fusable stack with the result preview and cost, plus Fuse All.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Formulas = require(Shared.Util.Formulas)
local Format = require(Shared.Util.Format)
local ModelFactory = require(Shared.Visual.ModelFactory)

local Animal = Content.Animal

return function(UI)
	local Lib, C = UI.Lib, UI.C
	local Kit = require(script.Parent.Parent.MenuKit)
	local Col = Lib.Theme.Colors
	local root, content = UI.Window({ Name = "FusionMenu", Title = "Fusion Lab", Icon = "🧪", Color = Col.Purple })
	local M: any = { Root = root, RefreshDelay = 1, Keys = { Animals = true, Cash = true, Gems = true, Favorites = true } }
	local info = Lib.DarkText({ Size = UDim2.new(1, -200, 0, 40), Text = "5 identical animals → 1 of the next tier.  Normal → Silver x6 → Golden x40 → Rainbow x250 → Cosmic x1500", TextWrapped = true, MaxText = 15, TextXAlignment = Enum.TextXAlignment.Left, Parent = content })
	Lib.Button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, 0, 0, 0), Size = UDim2.fromOffset(180, 42), Text = "⚡ Fuse All", Color = "Purple", OnClick = function()
		local res = C.Data.Request("FuseAllAnimals", {})
		if res.Ok then
			UI.Toast(res.Count .. " fusions completed!", "Success", "🧪")
		end
	end, Parent = content })
	local list = Kit.List(content, 50)

	function M.Refresh()
		local data = C.Data.Get()
		if not data then
			return
		end
		Lib.Clear(list)
		local rows = {}
		for key, count in pairs(data.Animals) do
			local id, tier = Animal.ParseKey(key)
			local def = id and Animal.Get(id)
			if def and tier < Animal.MaxTier then
				table.insert(rows, { Key = key, Def = def, Tier = tier, Count = count })
			end
		end
		table.sort(rows, function(a, b)
			local fa, fb = a.Count >= Animal.FuseAmount, b.Count >= Animal.FuseAmount
			if fa ~= fb then
				return fa
			end
			return Animal.GetIncome(a.Def, a.Tier, 1) > Animal.GetIncome(b.Def, b.Tier, 1)
		end)
		if #rows == 0 then
			Kit.Empty(list, "Catch more animals to fuse them!")
		end
		for i, e in ipairs(rows) do
			if i > 80 then
				break
			end
			local can = e.Count >= Animal.FuseAmount and not data.Favorites[e.Key]
			local cost, currency = Formulas.FusionCost(e.Def, e.Tier + 1, data.Worlds.HighestEver)
			local r = Lib.Panel({ Size = UDim2.new(1, -10, 0, 76), LayoutOrder = i, BackgroundColor3 = can and Col.Purple:Lerp(Col.White, 0.75) or Col.PanelAlt, Parent = list })
			Lib.Viewport({ Size = UDim2.fromOffset(68, 68), Position = UDim2.fromOffset(4, 4), Parent = r }, function()
				return ModelFactory.BuildAnimal(e.Def, e.Tier, { NoFx = true }).Model
			end)
			Lib.Text({ Size = UDim2.fromOffset(40, 40), Position = UDim2.fromOffset(78, 18), Text = "➜", Parent = r })
			Lib.Viewport({ Size = UDim2.fromOffset(68, 68), Position = UDim2.fromOffset(118, 4), Parent = r }, function()
				return ModelFactory.BuildAnimal(e.Def, e.Tier + 1, { NoFx = true }).Model
			end)
			local cur = Animal.GetTier(e.Tier).Name
			local nxt = Animal.GetTier(e.Tier + 1)
			Lib.DarkText({ Size = UDim2.new(1, -420, 0, 28), Position = UDim2.fromOffset(196, 6), Text = (e.Tier > 0 and (cur .. " ") or "") .. e.Def.Name .. " → " .. nxt.Name, MaxText = 19, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
			Lib.DarkText({ Size = UDim2.new(1, -420, 0, 22), Position = UDim2.fromOffset(196, 38), Text = ("%d / %d owned%s"):format(e.Count, Animal.FuseAmount, data.Favorites[e.Key] and " · ⭐ favorite (protected)" or ""), MaxText = 15, TextColor3 = Col.SubText, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
			Lib.Button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(200, 48), Text = can and ("Fuse " .. Kit.Money(cost, currency)) or "Need " .. Animal.FuseAmount, TextSize = 17, Color = can and "Purple" or "Gray", OnClick = function()
				if can then
					C.Data.Request("FuseAnimal", { Key = e.Key })
				end
			end, Parent = r })
		end
		info.Text = info.Text
	end

	function M.Open()
		M.Refresh()
	end

	M.Format = Format
	return M
end
