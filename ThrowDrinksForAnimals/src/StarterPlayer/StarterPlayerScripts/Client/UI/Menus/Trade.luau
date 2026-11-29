--!nonstrict
-- Trade menu: send trade requests to players in the server, accept invites, build your
-- offer from your pets, ready up, countdown and confirmation (all validated server-side).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local ModelFactory = require(Shared.Visual.ModelFactory)

local Pet = Content.Pet
local Rarity = Content.Rarity

return function(UI)
	local Lib, C = UI.Lib, UI.C
	local Kit = require(script.Parent.Parent.MenuKit)
	local Col = Lib.Theme.Colors
	local root, content = UI.Window({ Name = "TradeMenu", Title = "Trading", Icon = "🤝", Color = Col.Green })
	local M: any = { Root = root, Keys = { Pets = true } }
	local state = nil -- last TradeUpdate
	local myOffer = {}
	local body = Lib.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = content })

	local function petCard(parent, order, p, onClick, badge)
		local def = Pet.Get(p.Id)
		if not def then
			return
		end
		Lib.Card({ LayoutOrder = order, Size = UDim2.fromOffset(92, 112), Title = def.Name, Sub = "Lv." .. (p.Level or 1), RarityColor = Rarity.Color(def.Rarity), Badge = badge,
			Builder = function()
				return ModelFactory.BuildPet(def, p.Tier or 0, { NoFx = true }).Model
			end, OnClick = onClick, Parent = parent })
	end

	local function buildLobby()
		Lib.Clear(body)
		Lib.DarkText({ Size = UDim2.new(1, 0, 0, 32), Text = "Choose a player to trade pets with:", MaxText = 22, Parent = body })
		local list = Kit.List(body, 40)
		local n = 0
		for _, p in ipairs(Players:GetPlayers()) do
			if p ~= Players.LocalPlayer then
				n += 1
				local r = Lib.Panel({ Size = UDim2.new(1, -10, 0, 60), LayoutOrder = n, BackgroundColor3 = Col.PanelAlt, Parent = list })
				Lib.DarkText({ Size = UDim2.new(1, -220, 1, -10), Position = UDim2.fromOffset(14, 5), Text = "👤 " .. p.DisplayName .. "  (@" .. p.Name .. ")", MaxText = 20, TextXAlignment = Enum.TextXAlignment.Left, Parent = r })
				Lib.Button({ AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -10, 0.5, 0), Size = UDim2.fromOffset(170, 44), Text = "Send request", Color = "Green", TextSize = 18, OnClick = function()
					if C.Data.Request("TradeRequest", { UserId = p.UserId }).Ok then
						UI.Toast("Trade request sent to " .. p.DisplayName, "Success", "🤝")
					end
				end, Parent = r })
			end
		end
		if n == 0 then
			Kit.Empty(list, "Nobody else is in this server yet.")
		end
	end

	local function buildTrade()
		Lib.Clear(body)
		local data = C.Data.Get()
		Lib.DarkText({ Size = UDim2.new(0.5, -6, 0, 28), Text = "🫵 Your offer " .. (state.MyReady and "✅ READY" or ""), MaxText = 20, Parent = body })
		Lib.DarkText({ Position = UDim2.new(0.5, 6, 0, 0), Size = UDim2.new(0.5, -6, 0, 28), Text = "👤 " .. state.WithName .. (state.TheirReady and " ✅ READY" or ""), MaxText = 20, Parent = body })
		local mine = Lib.Scroll({ Position = UDim2.fromOffset(0, 32), Size = UDim2.new(0.5, -6, 0, 140), Grid = { Cell = UDim2.fromOffset(92, 112) }, BackgroundTransparency = 0, BackgroundColor3 = Col.PanelAlt, Parent = body })
		local theirs = Lib.Scroll({ Position = UDim2.new(0.5, 6, 0, 32), Size = UDim2.new(0.5, -6, 0, 140), Grid = { Cell = UDim2.fromOffset(92, 112) }, BackgroundTransparency = 0, BackgroundColor3 = Col.PanelAlt, Parent = body })
		for i, p in ipairs(state.Mine) do
			petCard(mine, i, p, function()
				local idx = table.find(myOffer, p.Uid)
				if idx then
					table.remove(myOffer, idx)
					C.Data.Request("TradeSetOffer", { Uids = myOffer })
				end
			end, "❌")
		end
		for i, p in ipairs(state.Theirs) do
			petCard(theirs, i, p)
		end
		Lib.DarkText({ Position = UDim2.fromOffset(0, 178), Size = UDim2.new(1, 0, 0, 24), Text = "Tap your pets below to add them (max 8). Locked pets cannot be traded.", MaxText = 15, TextColor3 = Col.SubText, Parent = body })
		local inv = Lib.Scroll({ Position = UDim2.fromOffset(0, 204), Size = UDim2.new(1, 0, 1, -264), Grid = { Cell = UDim2.fromOffset(92, 112) }, Parent = body })
		local order = 0
		for uid, inst in pairs(data.Pets.Inventory) do
			if not table.find(myOffer, uid) and not inst.Locked then
				order += 1
				petCard(inv, order, { Id = inst.Id, Tier = inst.Tier, Level = inst.Level }, function()
					if #myOffer < 8 then
						table.insert(myOffer, uid)
						C.Data.Request("TradeSetOffer", { Uids = myOffer })
					end
				end)
			end
		end
		local countdown = state.Countdown and (" (" .. math.ceil(state.Countdown) .. "s)") or ""
		Lib.Button({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0, 0, 1, 0), Size = UDim2.new(0.5, -6, 0, 50), Text = state.MyReady and ("Unready" .. countdown) or "✅ Ready", Color = state.MyReady and "Yellow" or "Green", OnClick = function()
			C.Data.Request("TradeReady", { Ready = not state.MyReady })
		end, Parent = body })
		Lib.Button({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, 0, 1, 0), Size = UDim2.new(0.5, -6, 0, 50), Text = "Cancel trade", Color = "Red", OnClick = function()
			C.Data.Request("TradeCancel", {})
		end, Parent = body })
	end

	function M.OnMessage(msg)
		if msg.Type == "TradeInvite" then
			UI.Toast(msg.FromName .. " wants to trade! Open 🤝 Trade to accept.", "Info", "🤝")
			M.PendingInvite = msg
			if UI.CurrentMenu() == "Trade" then
				M.Refresh()
			end
		elseif msg.Type == "TradeUpdate" then
			state = msg
			myOffer = {}
			for _, p in ipairs(msg.Mine) do
				table.insert(myOffer, p.Uid)
			end
			if UI.CurrentMenu() ~= "Trade" then
				UI.Open("Trade")
			else
				M.Refresh()
			end
		elseif msg.Type == "TradeClosed" then
			state = nil
			myOffer = {}
			UI.Toast(msg.Reason or "Trade closed", "Info", "🤝")
			if UI.CurrentMenu() == "Trade" then
				M.Refresh()
			end
		end
	end

	function M.Refresh()
		if state then
			buildTrade()
		elseif M.PendingInvite then
			Lib.Clear(body)
			local inv = M.PendingInvite
			Lib.DarkText({ Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 60), Text = "🤝 " .. inv.FromName .. " wants to trade pets with you!", MaxText = 26, Parent = body })
			Lib.Button({ AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(0.5, -10, 0, 140), Size = UDim2.fromOffset(200, 54), Text = "Accept", Color = "Green", OnClick = function()
				M.PendingInvite = nil
				C.Data.Request("TradeRespond", { Accept = true })
			end, Parent = body })
			Lib.Button({ Position = UDim2.new(0.5, 10, 0, 140), Size = UDim2.fromOffset(200, 54), Text = "Decline", Color = "Red", OnClick = function()
				M.PendingInvite = nil
				C.Data.Request("TradeRespond", { Accept = false })
				M.Refresh()
			end, Parent = body })
		else
			buildLobby()
		end
	end

	function M.Open()
		M.Refresh()
	end

	return M
end
