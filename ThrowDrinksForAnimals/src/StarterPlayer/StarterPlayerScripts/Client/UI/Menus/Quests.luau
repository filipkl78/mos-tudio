--!nonstrict
-- Quests menu: Daily, Weekly, quest chains (world / throw / collection / training /
-- rebirth / secret) and event quests, with progress bars, rewards and claim buttons.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Format = require(Shared.Util.Format)

local Quest = Content.Quest

return function(UI)
	local Lib, C = UI.Lib, UI.C
	local Kit = require(script.Parent.Parent.MenuKit)
	local Col = Lib.Theme.Colors
	local root, content = UI.Window({ Name = "QuestsMenu", Title = "Quests", Icon = "📜", Color = Col.Yellow })
	local M: any = { Root = root, Keys = { Quests = true } }
	local tab = "Daily"
	local list
	local timerLabel

	local function questRow(order, q, entry, onClaim)
		local done = entry.C == true
		local complete = entry.P >= entry.T and entry.T > 0
		local r = Lib.Panel({ Size = UDim2.new(1, -10, 0, 78), LayoutOrder = order, BackgroundColor3 = done and Col.PanelDark or (complete and Col.Yellow:Lerp(Col.White, 0.6) or Col.PanelAlt), Parent = list })
		Lib.DarkText({ Size = UDim2.new(1, -230, 0, 26), Position = UDim2.fromOffset(12, 4), Text = q.Name, MaxText = 20, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
		Lib.DarkText({ Size = UDim2.new(1, -230, 0, 20), Position = UDim2.fromOffset(12, 28), Text = string.format(q.Desc, Format.Number(entry.T)), MaxText = 15, TextColor3 = Col.SubText, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
		local _, set = Lib.Progress({ Size = UDim2.new(1, -240, 0, 20), Position = UDim2.fromOffset(12, 52), Color = complete and Col.Green or Col.Blue, Parent = r })
		set(entry.T > 0 and entry.P / entry.T or 0, Format.Number(entry.P) .. " / " .. Format.Number(entry.T))
		Lib.DarkText({ AnchorPoint = Vector2.new(1, 0), Size = UDim2.fromOffset(210, 26), Position = UDim2.new(1, -10, 0, 4), Text = UI.RewardText(q.Reward), MaxText = 14, TextXAlignment = Enum.TextXAlignment.Right, Parent = r })
		Lib.Button({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -10, 1, -6), Size = UDim2.fromOffset(130, 38), Text = done and "✅ Done" or (complete and "Claim!" or "In progress"), TextSize = 17, Color = done and "Gray" or (complete and "Green" or "Gray"), OnClick = function()
			if complete and not done then
				if C.Data.Request("ClaimQuest", onClaim()).Ok then
					C.Audio.Play("Reward")
				end
			end
		end, Parent = r })
	end

	local function build()
		local data = C.Data.Get()
		if not data then
			return
		end
		Lib.Clear(list)
		local qd = data.Quests
		local now = C.Data.ServerNow()
		if tab == "Daily" or tab == "Weekly" then
			local period = tab == "Daily" and 86400 or 604800
			local offset = tab == "Daily" and 0 or 345600
			local resetIn = period - ((now - offset) % period)
			timerLabel.Text = "⏳ Resets in " .. Format.Time(resetIn)
			for i, entry in ipairs(qd[tab].List) do
				local q = Quest.Get(entry.Id)
				if q then
					questRow(i, q, entry, function()
						return { Category = tab, Index = i }
					end)
				end
			end
		elseif tab == "Event" then
			local evId = ReplicatedStorage:GetAttribute("ActiveEvent")
			local ev = evId and Content.Event.Get(evId)
			timerLabel.Text = ev and ("🎉 " .. ev.Name) or "No active event"
			if ev and qd.Event[ev.Id] then
				for i, q in ipairs(ev.Quests) do
					local entry = qd.Event[ev.Id][tostring(i)]
					if entry then
						questRow(i, q, entry, function()
							return { Category = "Event", Index = i }
						end)
					end
				end
			end
		else
			timerLabel.Text = "Complete each step to unlock the next one"
			local order = 0
			for _, chainId in ipairs(Quest.ChainOrder) do
				local chain = Quest.Chains[chainId]
				local st = qd.Chains[chainId]
				local wanted = (tab == "World" and chain.Category == "World") or (tab == "Chains" and chain.Category ~= "World")
				local hiddenLocked = chain.Hidden and st and st.Step == 1 and (st.P or 0) == 0
				if wanted and st and not hiddenLocked then
					local isWorld = chain.Category == "World"
					local worldNum = isWorld and tonumber(string.match(chainId, "%d+"))
					if not isWorld or (worldNum and data.Worlds.Unlocked[tostring(worldNum)]) then
						order += 1
						local q = chain.Quests[st.Step]
						if q then
							local fake = { Name = chain.Name .. " " .. st.Step .. "/" .. #chain.Quests .. " · " .. q.Name, Desc = q.Desc, Reward = q.Reward }
							questRow(order, fake, { P = st.P or 0, T = st.T or 0, C = false }, function()
								return { Category = "Chain", Chain = chainId }
							end)
						else
							local r = Lib.Panel({ Size = UDim2.new(1, -10, 0, 44), LayoutOrder = order, BackgroundColor3 = Col.PanelDark, Parent = list })
							Lib.DarkText({ Size = UDim2.new(1, -20, 1, -8), Position = UDim2.fromOffset(10, 4), Text = "✅ " .. chain.Name .. " — completed!", MaxText = 19, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
						end
					end
				end
			end
			if tab == "Chains" then
				order += 1
				Lib.DarkText({ Size = UDim2.new(1, -10, 0, 28), LayoutOrder = order, Text = "🤫 Some quest lines are secret until you make progress...", MaxText = 15, TextColor3 = Col.SubText, Parent = list })
			end
		end
	end

	local _, selectTab = Lib.Tabs({ Tabs = {
		{ Id = "Daily", Text = "☀️ Daily" }, { Id = "Weekly", Text = "📅 Weekly" }, { Id = "World", Text = "🌍 World" },
		{ Id = "Chains", Text = "⛓️ Quest Lines" }, { Id = "Event", Text = "🎉 Event" },
	}, Parent = content, OnSelect = function(id)
		tab = id
		build()
	end })
	timerLabel = Lib.DarkText({ Position = UDim2.fromOffset(0, 46), Size = UDim2.new(1, 0, 0, 24), Text = "", MaxText = 17, TextColor3 = Col.SubText, TextXAlignment = Enum.TextXAlignment.Left, Parent = content })
	list = Kit.List(content, 74)

	function M.Refresh()
		build()
	end

	function M.Open(params)
		selectTab(params.Tab or "Daily")
	end

	return M
end
