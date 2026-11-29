--!nonstrict
-- Events menu: the active event (timer, currency, travel), its shop, egg and quests.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Format = require(Shared.Util.Format)
local ModelFactory = require(Shared.Visual.ModelFactory)

return function(UI)
	local Lib, C = UI.Lib, UI.C
	local Kit = require(script.Parent.Parent.MenuKit)
	local Col = Lib.Theme.Colors
	local root, content = UI.Window({ Name = "EventsMenu", Title = "Events", Icon = "🎉", Color = Col.Purple })
	local M: any = { Root = root, Keys = { EventTokens = true, Drinks = true, Cosmetics = true, Quests = true } }

	local headerPanel = Lib.Panel({ Size = UDim2.new(1, 0, 0, 96), Parent = content })
	local title = Lib.Text({ Size = UDim2.new(1, -260, 0, 40), Position = UDim2.fromOffset(14, 6), Text = "", MaxText = 30, TextXAlignment = Enum.TextXAlignment.Left, Parent = headerPanel })
	local sub = Lib.Text({ Size = UDim2.new(1, -260, 0, 26), Position = UDim2.fromOffset(14, 50), Text = "", MaxText = 18, TextXAlignment = Enum.TextXAlignment.Left, Parent = headerPanel })
	Lib.Button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, -24), Size = UDim2.fromOffset(200, 40), Text = "✈️ Travel to event", Color = "Green", TextSize = 18, OnClick = function()
		if C.Data.Request("Travel", { World = "Event" }).Ok then
			UI.Close()
		end
	end, Parent = headerPanel })
	Lib.Button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -14, 0.5, 24), Size = UDim2.fromOffset(200, 40), Text = "📜 Event quests", Color = "Yellow", TextSize = 18, OnClick = function()
		UI.Open("Quests", { Tab = "Event" })
	end, Parent = headerPanel })
	local list = Kit.List(content, 104)

	function M.Refresh()
		local data = C.Data.Get()
		local evId = ReplicatedStorage:GetAttribute("ActiveEvent")
		local ev = evId and Content.Event.Get(evId)
		Lib.Clear(list)
		if not data or not ev then
			title.Text = "No active event"
			return
		end
		local ends = ReplicatedStorage:GetAttribute("EventEndsAt") or 0
		headerPanel.BackgroundColor3 = ev.Palette.Accent
		title.Text = "🎉 " .. ev.Name
		sub.Text = ("%s %s %s  ·  ends in %s"):format(ev.CurrencyIcon, Format.Number(data.EventTokens[ev.Id] or 0), ev.Currency, Format.Time(ends - C.Data.ServerNow()))
		local cur = "Event:" .. ev.Id
		for i, item in ipairs(ev.Shop) do
			local r = Lib.Panel({ Size = UDim2.new(1, -10, 0, 74), LayoutOrder = i, BackgroundColor3 = Col.PanelAlt, Parent = list })
			local name, desc, cost, owned = "", "", item.Cost or 0, false
			if item.Type == "Drink" then
				local d = Content.Drink.Get(item.Id)
				name, desc, cost = d.Name, d.Rarity .. " drink · scales with your best world", d.Cost
				owned = data.Drinks.Owned[item.Id] ~= nil
				Lib.Viewport({ Size = UDim2.fromOffset(64, 64), Position = UDim2.fromOffset(6, 5), Parent = r }, function()
					return ModelFactory.BuildDrink(d, { NoFx = true })
				end)
			else
				local icon = item.Type == "Boost" and Content.Monetization.Boosts[item.Boost].Icon or (item.Type == "Gems" and "💎" or "🏷️")
				Lib.New("TextLabel", { Size = UDim2.fromOffset(56, 56), Position = UDim2.fromOffset(10, 9), Text = icon, Parent = r })
				if item.Type == "Boost" then
					name, desc = Content.Monetization.Boosts[item.Boost].Name .. " (" .. item.Minutes .. "m)", "Timed boost"
				elseif item.Type == "Gems" then
					name, desc = item.Amount .. " Gems", "Convert event currency into gems"
				else
					name, desc = "Title: " .. item.Title, "Exclusive event title"
					owned = data.Cosmetics.Titles[item.Title] == true
				end
			end
			Lib.DarkText({ Size = UDim2.new(1, -280, 0, 30), Position = UDim2.fromOffset(80, 6), Text = name, MaxText = 21, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
			Lib.DarkText({ Size = UDim2.new(1, -280, 0, 24), Position = UDim2.fromOffset(80, 38), Text = desc, MaxText = 15, TextColor3 = Col.SubText, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
			local balance = data.EventTokens[ev.Id] or 0
			Lib.Button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(170, 46), Text = owned and "✅ Owned" or Kit.Money(cost, cur), TextSize = 18, Color = owned and "Gray" or (balance >= cost and "Green" or "Gray"), OnClick = function()
				if not owned and C.Data.Request("BuyEventItem", { Index = i }).Ok then
					C.Audio.Play("Purchase")
				end
			end, Parent = r })
		end
		local egg = Content.Pet.GetEgg(ev.Egg.Id)
		local r = Lib.Panel({ Size = UDim2.new(1, -10, 0, 74), LayoutOrder = 100, BackgroundColor3 = Col.Yellow:Lerp(Col.White, 0.6), Parent = list })
		Lib.Viewport({ Size = UDim2.fromOffset(64, 64), Position = UDim2.fromOffset(6, 5), Parent = r }, function()
			return ModelFactory.BuildEgg(egg, { Scale = 1 })
		end)
		Lib.DarkText({ Size = UDim2.new(1, -280, 0, 30), Position = UDim2.fromOffset(80, 6), Text = "🥚 " .. egg.Name, MaxText = 21, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
		Lib.DarkText({ Size = UDim2.new(1, -280, 0, 24), Position = UDim2.fromOffset(80, 38), Text = "Exclusive event pets!", MaxText = 15, TextColor3 = Col.SubText, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
		Lib.Button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(170, 46), Text = "Open Egg", Color = "Yellow", OnClick = function()
			UI.Open("Eggs", { Egg = egg.Id })
		end, Parent = r })
	end

	function M.Open()
		M.Refresh()
	end

	return M
end
