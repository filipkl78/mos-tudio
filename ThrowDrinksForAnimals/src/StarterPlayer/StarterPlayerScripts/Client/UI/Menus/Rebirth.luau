--!nonstrict
-- Rebirth menu: requirements, what resets / what is kept, current vs next multipliers,
-- the Rebirth Shop and the milestone track.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Formulas = require(Shared.Util.Formulas)
local Format = require(Shared.Util.Format)

local Rebirth = Content.Rebirth
local World = Content.World

return function(UI)
	local Lib, C = UI.Lib, UI.C
	local Kit = require(script.Parent.Parent.MenuKit)
	local Col = Lib.Theme.Colors
	local root, content = UI.Window({ Name = "RebirthMenu", Title = "Rebirth", Icon = "♻️", Color = Col.Orange })
	local M: any = { Root = root, Keys = { Rebirths = true, Cash = true, RebirthTokens = true, RebirthShop = true, Worlds = true, Milestones = true } }
	local tab = "Rebirth"
	local body
	local confirmUntil = 0

	local function buildRebirth(data)
		local n = data.Rebirths
		local ok, cost, reqWorld = Formulas.CanRebirth(data)
		local tokens = Rebirth.GetTokens(n, data.Worlds.Highest)
		local left = Lib.Panel({ Size = UDim2.new(0.5, -6, 1, 0), BackgroundColor3 = Col.PanelAlt, Parent = body })
		Lib.DarkText({ Size = UDim2.new(1, -20, 0, 40), Position = UDim2.fromOffset(10, 8), Text = "♻️ Rebirth #" .. (n + 1), MaxText = 30, Parent = left })
		local y = 56
		local function line(text, color)
			Lib.DarkText({ Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, y), Text = text, MaxText = 18, TextColor3 = color or Col.Text, TextXAlignment = Enum.TextXAlignment.Left, Parent = left })
			y += 28
		end
		local worldOk = data.Worlds.Highest >= reqWorld
		line((worldOk and "✅ " or "❌ ") .. "Unlock " .. World.Get(reqWorld).Name, worldOk and Col.GreenDark or Col.RedDark)
		local _, setCash = Lib.Progress({ Size = UDim2.new(1, -20, 0, 28), Position = UDim2.fromOffset(10, y), Color = Col.Orange, Parent = left })
		setCash(data.Cash / cost, "💵 " .. Format.Number(math.min(data.Cash, cost)) .. " / " .. Format.Number(cost))
		y += 38
		line("Rewards:", Col.SubText)
		line("♻️ +" .. tokens .. " Rebirth Tokens")
		line(("💵 Cash x%.1f → x%.1f"):format(1 + n * Rebirth.CashMultPerRebirth, 1 + (n + 1) * Rebirth.CashMultPerRebirth))
		line(("💪 Training x%.2f → x%.2f"):format(1 + n * Rebirth.PowerMultPerRebirth, 1 + (n + 1) * Rebirth.PowerMultPerRebirth))
		local btn = Lib.Button({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -40, 0, 56), Text = ok and "♻️ REBIRTH!" or "Requirements not met", Color = ok and "Orange" or "Gray", TextSize = 26, Parent = left })
		btn.Activated:Connect(function()
			if not ok then
				return
			end
			if os.clock() > confirmUntil then
				confirmUntil = os.clock() + 4
				Lib.SetButtonText(btn, "Tap again to confirm!")
				Lib.SetButtonColor(btn, "Red")
				return
			end
			confirmUntil = 0
			local res = C.Data.Request("Rebirth", {})
			if res.Ok then
				UI.Close()
			end
		end)
		local right = Lib.Panel({ Position = UDim2.new(0.5, 6, 0, 0), Size = UDim2.new(0.5, -6, 1, 0), BackgroundColor3 = Col.PanelAlt, Parent = body })
		Lib.DarkText({ Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 8), Text = "🔄 Resets", MaxText = 22, TextColor3 = Col.RedDark, Parent = right })
		local resets = { "Cash", "Throw Power", "Shop drinks (unless Drink Vault)", "Unlocked worlds (unless World Memory)", "Cash upgrades & station levels" }
		for i, t in ipairs(resets) do
			Lib.DarkText({ Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(14, 38 + (i - 1) * 24), Text = "• " .. t, MaxText = 15, TextXAlignment = Enum.TextXAlignment.Left, Parent = right })
		end
		Lib.DarkText({ Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 170), Text = "💖 You keep", MaxText = 22, TextColor3 = Col.GreenDark, Parent = right })
		local keeps = { "ALL animals & pets", "Gems, tokens, cosmetics", "Secret, event & exclusive drinks", "Index, achievements, quests", "Storage & gem upgrades, game passes" }
		for i, t in ipairs(keeps) do
			Lib.DarkText({ Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(14, 200 + (i - 1) * 24), Text = "• " .. t, MaxText = 15, TextXAlignment = Enum.TextXAlignment.Left, Parent = right })
		end
	end

	local function buildShop(data)
		local list = Kit.List(body, 0)
		Lib.DarkText({ Size = UDim2.new(1, -10, 0, 30), LayoutOrder = 0, Text = "♻️ Rebirth Tokens: " .. Format.Number(data.RebirthTokens), MaxText = 22, TextXAlignment = Enum.TextXAlignment.Left, Parent = list })
		for i, item in ipairs(Rebirth.Shop) do
			local level = data.RebirthShop[item.Id] or 0
			local maxed = level >= item.MaxLevel
			local cost = Rebirth.GetShopCost(item, level)
			local r = Lib.Panel({ Size = UDim2.new(1, -10, 0, 66), LayoutOrder = i, BackgroundColor3 = Col.PanelAlt, Parent = list })
			Lib.New("TextLabel", { Size = UDim2.fromOffset(50, 50), Position = UDim2.fromOffset(8, 8), Text = item.Icon, Parent = r })
			Lib.DarkText({ Size = UDim2.new(1, -250, 0, 28), Position = UDim2.fromOffset(66, 5), Text = ("%s  Lv.%d/%d"):format(item.Name, level, item.MaxLevel), MaxText = 20, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
			Lib.DarkText({ Size = UDim2.new(1, -250, 0, 26), Position = UDim2.fromOffset(66, 34), Text = item.Desc, MaxText = 14, TextColor3 = Col.SubText, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Parent = r })
			Lib.Button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(160, 44), Text = maxed and "MAX" or ("♻️ " .. cost), Color = maxed and "Gray" or (data.RebirthTokens >= cost and "Orange" or "Gray"), OnClick = function()
				if not maxed and C.Data.Request("BuyRebirthItem", { Id = item.Id }).Ok then
					C.Audio.Play("Upgrade")
				end
			end, Parent = r })
		end
	end

	local function buildMilestones(data)
		local list = Kit.List(body, 0)
		for i, m in ipairs(Rebirth.Milestones) do
			local done = data.Rebirths >= m.Rebirths
			local r = Lib.Panel({ Size = UDim2.new(1, -10, 0, 56), LayoutOrder = i, BackgroundColor3 = done and Col.Green:Lerp(Col.White, 0.65) or Col.PanelAlt, Parent = list })
			Lib.DarkText({ Size = UDim2.fromOffset(120, 46), Position = UDim2.fromOffset(10, 5), Text = "♻️ " .. m.Rebirths, MaxText = 24, Parent = r })
			Lib.DarkText({ Size = UDim2.new(1, -250, 1, -10), Position = UDim2.fromOffset(140, 5), Text = m.Desc, MaxText = 18, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
			Lib.DarkText({ AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(100, 46), Position = UDim2.new(1, -10, 0, 5), Text = done and "✅" or (data.Rebirths .. "/" .. m.Rebirths), MaxText = 22, Parent = r })
		end
	end

	local _, selectTab = Lib.Tabs({ Tabs = {
		{ Id = "Rebirth", Text = "♻️ Rebirth" }, { Id = "Shop", Text = "🛍️ Rebirth Shop" }, { Id = "Milestones", Text = "🏅 Milestones" },
	}, Parent = content, OnSelect = function(id)
		tab = id
		M.Refresh()
	end })
	body = Lib.New("Frame", { Position = UDim2.fromOffset(0, 48), Size = UDim2.new(1, 0, 1, -48), BackgroundTransparency = 1, Parent = content })

	function M.Refresh()
		local data = C.Data.Get()
		if not data then
			return
		end
		Lib.Clear(body)
		if tab == "Rebirth" then
			buildRebirth(data)
		elseif tab == "Shop" then
			buildShop(data)
		else
			buildMilestones(data)
		end
	end

	function M.Open(params)
		confirmUntil = 0
		selectTab(params.Tab or "Rebirth")
	end

	return M
end
