--!nonstrict
-- Daily menu: 7-day login rewards with streak + free playtime gifts.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Format = require(Shared.Util.Format)

local Reward = Content.Reward

return function(UI)
	local Lib, C = UI.Lib, UI.C
	local Col = Lib.Theme.Colors
	local root, content = UI.Window({ Name = "DailyMenu", Title = "Rewards", Icon = "🎁", Color = Col.Pink })
	local M: any = { Root = root, Keys = { Daily = true, Playtime = true } }
	local tab = "Daily"
	local body = Lib.New("Frame", { Position = UDim2.fromOffset(0, 48), Size = UDim2.new(1, 0, 1, -48), BackgroundTransparency = 1, Parent = content })

	local function buildDaily(data)
		local today = math.floor(C.Data.ServerNow() / 86400)
		local last = data.Daily.LastDay or 0
		local claimable = last < today
		local streak = data.Daily.Streak or 0
		if claimable and last < today - 1 then
			streak = 0
		end
		local nextDay = (streak % #Reward.Daily) + 1
		Lib.DarkText({ Size = UDim2.new(1, 0, 0, 32), Text = ("🔥 Login streak: %d day(s)  ·  best %d"):format(data.Daily.Streak or 0, data.Daily.BestStreak or 0), MaxText = 22, Parent = body })
		local row = Lib.New("Frame", { Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 220), BackgroundTransparency = 1, List = { Dir = Enum.FillDirection.Horizontal, Padding = 8, HAlign = Enum.HorizontalAlignment.Center }, Parent = body })
		for i, d in ipairs(Reward.Daily) do
			local claimedToday = not claimable and i == ((streak - 1) % #Reward.Daily) + 1
			local isNext = claimable and i == nextDay
			local passed = (claimable and i < nextDay) or (not claimable and i <= ((streak - 1) % #Reward.Daily) + 1)
			local card = Lib.Panel({ Size = UDim2.fromOffset(108, 210), LayoutOrder = i, BackgroundColor3 = isNext and Col.Yellow or (passed and Col.Green:Lerp(Col.White, 0.5) or Col.PanelAlt), Parent = row })
			Lib.DarkText({ Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 6), Text = "Day " .. d.Day, MaxText = 22, Parent = card })
			Lib.New("TextLabel", { Size = UDim2.new(1, 0, 0, 60), Position = UDim2.fromOffset(0, 40), Text = d.Rewards.Animal and "🐶" or (d.Rewards.Boost and "🚀" or "💎"), Parent = card })
			Lib.DarkText({ Size = UDim2.new(1, -8, 0, 90), Position = UDim2.fromOffset(4, 104), Text = UI.RewardText(d.Rewards), TextWrapped = true, MaxText = 15, Parent = card })
			if claimedToday or (passed and not isNext) then
				Lib.Text({ Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 40), Text = "✅", Parent = card })
			end
		end
		Lib.Button({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 280), Size = UDim2.fromOffset(260, 56), Text = claimable and "🎁 Claim Day " .. nextDay or ("Next reward in " .. Format.Time((today + 1) * 86400 - C.Data.ServerNow())), Color = claimable and "Green" or "Gray", TextSize = 22, OnClick = function()
			if claimable then
				C.Data.Request("ClaimDaily", {})
			end
		end, Parent = body })
		Lib.DarkText({ Position = UDim2.fromOffset(0, 346), Size = UDim2.new(1, 0, 0, 26), Text = "Missing a day resets your streak. Day 7 gives an exclusive animal!", MaxText = 16, TextColor3 = Col.SubText, Parent = body })
	end

	local function buildPlaytime(data)
		local secs = data.Playtime.Seconds or 0
		Lib.DarkText({ Size = UDim2.new(1, 0, 0, 30), Text = "⏰ Played today: " .. Format.LongTime(secs) .. "  ·  gifts reset every day", MaxText = 20, Parent = body })
		local grid = Lib.New("Frame", { Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 1, -40), BackgroundTransparency = 1, Grid = { Cell = UDim2.fromOffset(190, 150), Padding = UDim2.fromOffset(10, 10) }, Parent = body })
		for i, g in ipairs(Reward.Playtime) do
			local claimed = data.Playtime.Claimed[tostring(i)]
			local ready = secs >= g.Minutes * 60
			local card = Lib.Panel({ LayoutOrder = i, BackgroundColor3 = claimed and Col.PanelDark or (ready and Col.Yellow or Col.PanelAlt), Parent = grid })
			Lib.DarkText({ Size = UDim2.new(1, 0, 0, 28), Position = UDim2.fromOffset(0, 6), Text = "🎁 " .. g.Minutes .. " min", MaxText = 20, Parent = card })
			Lib.DarkText({ Size = UDim2.new(1, -10, 0, 40), Position = UDim2.fromOffset(5, 36), Text = UI.RewardText(g.Rewards), TextWrapped = true, MaxText = 15, Parent = card })
			Lib.Button({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -8), Size = UDim2.new(1, -20, 0, 40), Text = claimed and "✅ Claimed" or (ready and "Claim!" or Format.Time(g.Minutes * 60 - secs)), TextSize = 17, Color = claimed and "Gray" or (ready and "Green" or "Gray"), OnClick = function()
				if ready and not claimed then
					C.Data.Request("ClaimPlaytime", { Index = i })
				end
			end, Parent = card })
		end
	end

	local _, selectTab = Lib.Tabs({ Tabs = { { Id = "Daily", Text = "📅 Daily Login" }, { Id = "Playtime", Text = "⏰ Playtime Gifts" } }, Parent = content, OnSelect = function(id)
		tab = id
		M.Refresh()
	end })

	function M.Refresh()
		local data = C.Data.Get()
		if not data then
			return
		end
		Lib.Clear(body)
		if tab == "Daily" then
			buildDaily(data)
		else
			buildPlaytime(data)
		end
	end

	function M.Open(params)
		selectTab(params.Tab or "Daily")
	end

	-- live countdowns while open
	task.spawn(function()
		while true do
			task.wait(1)
			if root.Visible and tab == "Playtime" then
				pcall(M.Refresh)
			end
		end
	end)

	return M
end
