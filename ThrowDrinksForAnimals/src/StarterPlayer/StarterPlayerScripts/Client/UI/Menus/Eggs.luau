--!nonstrict
-- Eggs menu: every egg (world eggs, gem eggs, the active event egg) with its drop table,
-- Hatch x1 / x3 and an animated hatch reveal.

local RunService = game:GetService("RunService")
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
	local root, content = UI.Window({ Name = "EggsMenu", Title = "Eggs", Icon = "🥚", Color = Col.Yellow })
	local M: any = { Root = root, RefreshDelay = 1, Keys = { Cash = true, Gems = true, EventTokens = true, Worlds = true } }

	local left, right = Kit.Split(content, 0.42)
	local list = Kit.List(left, 0)
	local selectedEgg = nil
	local hatching = false

	local function eggCurrency(egg)
		if egg.Currency == "EventTokens" then
			return "Event:" .. egg.Event
		end
		return egg.Currency
	end

	local function available(egg, data): (boolean, string?)
		if egg.Currency == "Cash" then
			return data.Worlds.Unlocked[tostring(egg.World)] == true, "Unlock " .. Content.World.Get(egg.World).Name
		elseif egg.Currency == "EventTokens" then
			return ReplicatedStorage:GetAttribute("ActiveEvent") == egg.Event, "Event not active"
		end
		return true
	end

	local function playHatch(results)
		hatching = true
		local overlay = Lib.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Col.Shade, BackgroundTransparency = 0.3, ZIndex = 70, Parent = UI.Overlay })
		local n = #results
		local holders = {}
		for i, r in ipairs(results) do
			local x = (i - (n + 1) / 2) * 0.24
			local eggVp = Lib.Viewport({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + x, 0.45), Size = UDim2.fromOffset(220, 220), ZIndex = 71, Parent = overlay }, function()
				return ModelFactory.BuildEgg(selectedEgg, { Scale = 1 })
			end)
			holders[i] = { Egg = eggVp, Result = r, X = x }
		end
		local start = os.clock()
		local conn = RunService.RenderStepped:Connect(function()
			local t = os.clock() - start
			for _, h in ipairs(holders) do
				if h.Egg.Parent then
					h.Egg.Rotation = math.sin(t * (10 + t * 18)) * math.min(t * 18, 22)
				end
			end
		end)
		C.Audio.Play("EggShake")
		task.wait(1.4)
		conn:Disconnect()
		C.Audio.Play("Hatch")
		local flash = Lib.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Col.White, BackgroundTransparency = 0, ZIndex = 72, Parent = overlay })
		Lib.Tween(flash, 0.6, { BackgroundTransparency = 1 })
		local best = 0
		for _, h in ipairs(holders) do
			h.Egg:Destroy()
			local def = Pet.Get(h.Result.Id)
			local r = Rarity.Get(def.Rarity)
			best = math.max(best, r.Index)
			Lib.Viewport({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5 + h.X, 0.43), Size = UDim2.fromOffset(240, 240), ZIndex = 73, Parent = overlay }, function()
				return ModelFactory.BuildPet(def, 0, { NoFx = true }).Model
			end)
			Lib.Text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5 + h.X, 0.62), Size = UDim2.fromOffset(240, 36), Text = def.Name, ZIndex = 73, Parent = overlay })
			Lib.Text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5 + h.X, 0.67), Size = UDim2.fromOffset(240, 28), Text = def.Rarity, TextColor3 = r.Color, ZIndex = 73, Parent = overlay })
		end
		if best >= 5 then
			C.Audio.Play("CatchLegendary")
			C.Effects.Shake(0.5, 0.4)
		end
		local ok = Lib.Button({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.78), Size = UDim2.fromOffset(200, 50), Text = "Awesome!", Color = "Green", ZIndex = 74, Parent = overlay })
		local closed = false
		local function close()
			if not closed then
				closed = true
				overlay:Destroy()
				hatching = false
			end
		end
		ok.Activated:Connect(close)
		task.delay(6, close)
	end

	local function hatch(count)
		if hatching or not selectedEgg then
			return
		end
		local res = C.Data.Request("HatchEgg", { Egg = selectedEgg.Id, Count = count })
		if res.Ok and res.Pets then
			task.spawn(playHatch, res.Pets)
		end
	end

	local function showEgg(egg)
		selectedEgg = egg
		Lib.Clear(right)
		local data = C.Data.Get()
		local stats = C.Data.Stats()
		Lib.Viewport({ Size = UDim2.new(0.45, 0, 0, 150), Position = UDim2.fromOffset(10, 8), Parent = right }, function()
			return ModelFactory.BuildEgg(egg, { Scale = 1 })
		end)
		Lib.DarkText({ Size = UDim2.new(0.5, -10, 0, 34), Position = UDim2.new(0.48, 0, 0, 20), Text = egg.Name, MaxText = 26, TextXAlignment = Enum.TextXAlignment.Left, Parent = right })
		local cost = Pet.GetEggCost(egg)
		local cur = eggCurrency(egg)
		Lib.DarkText({ Size = UDim2.new(0.5, -10, 0, 28), Position = UDim2.new(0.48, 0, 0, 58), Text = Kit.Money(cost, cur), MaxText = 22, TextXAlignment = Enum.TextXAlignment.Left, Parent = right })
		local ok, why = available(egg, data)
		Lib.DarkText({ Size = UDim2.new(0.5, -10, 0, 40), Position = UDim2.new(0.48, 0, 0, 90), Text = ok and (egg.Scaling and "Pets scale with your best world" or ("Pets from " .. Content.World.Get(egg.World).Name)) or ("🔒 " .. (why or "")), TextWrapped = true, MaxText = 15, TextColor3 = Col.SubText, TextXAlignment = Enum.TextXAlignment.Left, Parent = right })
		local chances = Lib.Scroll({ Position = UDim2.fromOffset(10, 166), Size = UDim2.new(1, -20, 1, -230), List = { Padding = 4 }, Parent = right })
		for i, p in ipairs(egg.Pets) do
			local def = Pet.Get(p.Id)
			local row = Lib.Panel({ Size = UDim2.new(1, -8, 0, 48), LayoutOrder = i, BackgroundColor3 = Rarity.Color(def.Rarity):Lerp(Col.White, 0.6), Stroke = 2, Parent = chances })
			Lib.Viewport({ Size = UDim2.fromOffset(44, 44), Position = UDim2.fromOffset(2, 2), Parent = row }, function()
				return ModelFactory.BuildPet(def, 0, { NoFx = true }).Model
			end)
			Lib.DarkText({ Size = UDim2.new(0.5, -50, 1, 0), Position = UDim2.fromOffset(50, 0), Text = def.Name, MaxText = 17, TextXAlignment = Enum.TextXAlignment.Left, Parent = row })
			local boosts = {}
			for t, v in pairs(Pet.GetBoosts(def, 0, 1, data.Worlds.HighestEver)) do
				table.insert(boosts, Pet.BoostIcons[t] .. Format.Percent(v))
			end
			Lib.DarkText({ Size = UDim2.new(0.32, 0, 1, 0), Position = UDim2.new(0.5, 0, 0, 0), Text = table.concat(boosts, " "), MaxText = 13, TextColor3 = Col.SubText, Parent = row })
			Lib.DarkText({ Size = UDim2.new(0.16, 0, 1, 0), Position = UDim2.new(0.83, 0, 0, 0), Text = (p.Chance >= 1 and tostring(p.Chance) or tostring(p.Chance)) .. "%", MaxText = 17, Parent = row })
		end
		local balance = cur == "Cash" and data.Cash or (cur == "Gems" and data.Gems or (data.EventTokens[egg.Event or ""] or 0))
		Lib.Button({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 10, 1, -10), Size = UDim2.new(0.5, -15, 0, 48), Text = "Hatch x1", Color = (ok and balance >= cost) and "Green" or "Gray", OnClick = function()
			hatch(1)
		end, Parent = right })
		Lib.Button({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -10), Size = UDim2.new(0.5, -15, 0, 48), Text = stats.TripleHatch and "Hatch x3" or "🔒 x3 (Rebirth Shop)", TextSize = 18, Color = (ok and stats.TripleHatch and balance >= cost * 3) and "Purple" or "Gray", OnClick = function()
			hatch(3)
		end, Parent = right })
	end

	local function eggList()
		local out = {}
		local ev = ReplicatedStorage:GetAttribute("ActiveEvent")
		for _, id in ipairs(Pet.EggOrder) do
			local egg = Pet.GetEgg(id)
			if egg.Currency ~= "EventTokens" or egg.Event == ev then
				table.insert(out, egg)
			end
		end
		return out
	end

	function M.Refresh()
		local data = C.Data.Get()
		if not data then
			return
		end
		Lib.Clear(list, true)
		for i, egg in ipairs(eggList()) do
			local ok = available(egg, data)
			local row = Lib.New("TextButton", { Size = UDim2.new(1, -8, 0, 64), LayoutOrder = i, BackgroundColor3 = Col.White, BackgroundTransparency = 0, Text = "", Corner = 12, Stroke = 3, Gradient = { egg.Colors[1]:Lerp(Col.White, ok and 0.4 or 0.8), egg.Colors[2]:Lerp(Col.White, ok and 0.5 or 0.85), 0 }, OnClick = function()
				showEgg(egg)
			end, Parent = list })
			Lib.Viewport({ Size = UDim2.fromOffset(58, 58), Position = UDim2.fromOffset(4, 3), Parent = row }, function()
				return ModelFactory.BuildEgg(egg, { Scale = 1 })
			end)
			Lib.Text({ Size = UDim2.new(1, -74, 0, 30), Position = UDim2.fromOffset(68, 4), Text = (ok and "" or "🔒 ") .. egg.Name, TextXAlignment = Enum.TextXAlignment.Left, MaxText = 20, Parent = row })
			Lib.Text({ Size = UDim2.new(1, -74, 0, 22), Position = UDim2.fromOffset(68, 36), Text = Kit.Money(Pet.GetEggCost(egg), eggCurrency(egg)), TextXAlignment = Enum.TextXAlignment.Left, MaxText = 16, Parent = row })
		end
		if selectedEgg then
			showEgg(selectedEgg)
		end
	end

	function M.Open(params)
		local data = C.Data.Get()
		selectedEgg = params.Egg and Pet.GetEgg(params.Egg) or nil
		if not selectedEgg then
			for _, egg in ipairs(eggList()) do
				if egg.Currency == "Cash" and egg.World == data.Worlds.Current then
					selectedEgg = egg
				end
			end
		end
		M.Refresh()
	end

	return M
end
