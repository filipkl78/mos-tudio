--!nonstrict
-- Achievements menu: tiered long-term goals with gem rewards, exclusive items and titles.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Format = require(Shared.Util.Format)

return function(UI)
	local Lib, C = UI.Lib, UI.C
	local Kit = require(script.Parent.Parent.MenuKit)
	local Col = Lib.Theme.Colors
	local root, content = UI.Window({ Name = "AchievementsMenu", Title = "Achievements", Icon = "🏆", Color = Col.Yellow })
	local M: any = { Root = root, Keys = { Achievements = true, Stats = true } }
	local list = Kit.List(content, 0)

	function M.Refresh()
		local data = C.Data.Get()
		if not data then
			return
		end
		local y = list.CanvasPosition
		Lib.Clear(list)
		for i, a in ipairs(Content.Achievement.List) do
			local claimed = data.Achievements[a.Id] or 0
			local nextTier = claimed + 1
			local value = UI.AchievementStat(data, a.Stat)
			local target = a.Tiers[math.min(nextTier, #a.Tiers)]
			local done = claimed >= #a.Tiers
			local ready = not done and value >= target
			local r = Lib.Panel({ Size = UDim2.new(1, -10, 0, 80), LayoutOrder = i, BackgroundColor3 = ready and Col.Yellow:Lerp(Col.White, 0.55) or Col.PanelAlt, Parent = list })
			Lib.New("TextLabel", { Size = UDim2.fromOffset(56, 56), Position = UDim2.fromOffset(8, 12), Text = a.Icon, Parent = r })
			Lib.DarkText({ Size = UDim2.new(1, -330, 0, 28), Position = UDim2.fromOffset(72, 4), Text = a.Name .. "  " .. string.rep("★", claimed) .. string.rep("☆", #a.Tiers - claimed), MaxText = 20, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
			Lib.DarkText({ Size = UDim2.new(1, -330, 0, 20), Position = UDim2.fromOffset(72, 32), Text = done and "Completed! Title: " .. a.Title or string.format(a.Desc, Format.Number(target)), MaxText = 15, TextColor3 = Col.SubText, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
			local _, set = Lib.Progress({ Size = UDim2.new(1, -340, 0, 18), Position = UDim2.fromOffset(72, 56), Color = Col.Yellow, Parent = r })
			set(done and 1 or value / target, done and "MAX" or (Format.Number(math.min(value, target)) .. " / " .. Format.Number(target)))
			local rewardText = done and "" or ("💎 " .. a.Gems[nextTier] .. (nextTier == 3 and (a.Drink or a.Animal) and " + exclusive!" or "") .. (nextTier == #a.Tiers and " + title" or ""))
			Lib.DarkText({ AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(240, 24), Position = UDim2.new(1, -10, 0, 6), Text = rewardText, MaxText = 15, TextXAlignment = Enum.TextXAlignment.Right, Parent = r })
			Lib.Button({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -8), Size = UDim2.fromOffset(140, 38), Text = done and "✅" or (ready and "Claim!" or "Locked"), TextSize = 17, Color = ready and "Green" or "Gray", OnClick = function()
				if ready then
					C.Data.Request("ClaimAchievement", { Id = a.Id })
				end
			end, Parent = r })
		end
		list.CanvasPosition = y
	end

	function M.Open()
		M.Refresh()
	end

	return M
end
