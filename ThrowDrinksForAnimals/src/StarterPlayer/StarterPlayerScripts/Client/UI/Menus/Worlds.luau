--!nonstrict
-- Worlds menu: all 10 worlds with status, requirements progress, travel / unlock, plus
-- the active event location.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Formulas = require(Shared.Util.Formulas)
local Format = require(Shared.Util.Format)

local World = Content.World

return function(UI)
	local Lib, C = UI.Lib, UI.C
	local Kit = require(script.Parent.Parent.MenuKit)
	local Col = Lib.Theme.Colors
	local root, content = UI.Window({ Name = "WorldsMenu", Title = "Worlds", Icon = "🌍", Color = Col.Teal })
	local M: any = { Root = root, Keys = { Worlds = true, Cash = true, ThrowPower = true, Index = true } }
	local list = Kit.List(content, 0)

	function M.Refresh()
		local data = C.Data.Get()
		if not data then
			return
		end
		Lib.Clear(list)
		local evId = ReplicatedStorage:GetAttribute("ActiveEvent")
		local ev = evId and Content.Event.Get(evId)
		if ev then
			local r = Lib.Panel({ Size = UDim2.new(1, -10, 0, 70), LayoutOrder = 0, Gradient = { ev.Palette.Accent:Lerp(Col.White, 0.5), ev.Palette.Accent, 0 }, Parent = list })
			Lib.Text({ Size = UDim2.new(1, -220, 0, 34), Position = UDim2.fromOffset(14, 6), Text = "🎉 " .. ev.Name, MaxText = 24, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
			Lib.Text({ Size = UDim2.new(1, -220, 0, 22), Position = UDim2.fromOffset(14, 40), Text = "Limited time! Exclusive animals, drinks & pets", MaxText = 16, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
			Lib.Button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(170, 46), Text = "Travel", Color = "Purple", OnClick = function()
				if C.Data.Request("Travel", { World = "Event" }).Ok then
					UI.Close()
				end
			end, Parent = r })
		end
		for _, w in ipairs(World.Worlds) do
			local unlocked = data.Worlds.Unlocked[tostring(w.Id)] == true
			local isNext = not unlocked and (w.Id == 1 or data.Worlds.Unlocked[tostring(w.Id - 1)])
			local r = Lib.Panel({ Size = UDim2.new(1, -10, 0, isNext and 120 or 78), LayoutOrder = w.Id, Gradient = { w.Palette.Ground:Lerp(Col.White, unlocked and 0.35 or 0.75), w.Palette.Accent:Lerp(Col.White, unlocked and 0.25 or 0.75), 0 }, Parent = list })
			Lib.Text({ Size = UDim2.new(1, -230, 0, 34), Position = UDim2.fromOffset(14, 6), Text = (unlocked and "" or "🔒 ") .. "World " .. w.Id .. " · " .. w.Name, MaxText = 24, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
			Lib.Text({ Size = UDim2.new(1, -230, 0, 30), Position = UDim2.fromOffset(14, 40), Text = w.Description, MaxText = 14, TextWrapped = true, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
			if unlocked then
				local here = data.Worlds.Current == w.Id and Players.LocalPlayer:GetAttribute("Location") == "World:" .. w.Id
				Lib.Button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(170, 46), Text = here and "📍 You are here" or "Travel", Color = here and "Gray" or "Green", OnClick = function()
					if not here and C.Data.Request("Travel", { World = w.Id }).Ok then
						UI.Close()
					end
				end, Parent = r })
			elseif isNext then
				local req = w.Requirements
				local species = Formulas.DiscoveredCount(data, w.Id - 1)
				local bars = {
					{ data.ThrowPower / req.Power, "💪 " .. Format.Number(math.min(data.ThrowPower, req.Power)) .. "/" .. Format.Number(req.Power) },
					{ data.Cash / math.max(req.Cash, 1), "💵 " .. Format.Number(math.min(data.Cash, req.Cash)) .. "/" .. Format.Number(req.Cash) },
					{ species / math.max(req.Species, 1), "🐾 " .. math.min(species, req.Species) .. "/" .. req.Species .. " species" },
				}
				for i, b in ipairs(bars) do
					local _, set = Lib.Progress({ Size = UDim2.new(0.22, 0, 0, 26), Position = UDim2.new((i - 1) * 0.235, 14, 0, 82), Color = b[1] >= 1 and Col.Green or Col.Orange, Parent = r })
					set(b[1], b[2])
				end
				local ok = Formulas.CanUnlockWorld(data, w.Id)
				Lib.Button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(170, 46), Text = ok and "🔓 Unlock" or "Details", Color = ok and "Yellow" or "Blue", OnClick = function()
					UI.Open("Gate", { World = w.Id })
				end, Parent = r })
			else
				Lib.Text({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(170, 30), Text = "💪 " .. Format.Number(w.Requirements.Power), MaxText = 18, Parent = r })
			end
		end
	end

	function M.Open()
		M.Refresh()
	end

	return M
end
