--!nonstrict
-- TradeService: secure pet trading between two players in the same server.
-- Flow: Request -> Accept -> both edit offers -> both Ready -> 4s countdown -> atomic swap.
-- Any offer change cancels readiness. Ownership is re-validated at the moment of the swap
-- and both profiles are saved right after.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Net = require(Shared.Net)

local TradeService = {}
local S
local fxRemote

local MAX_OFFER = 8
local COUNTDOWN = 4
local invites = {} -- [targetPlayer] = { From = player, At = os.clock() }
local trades = {} -- [player] = trade
local lastRequest = {}

local function other(trade, player)
	return trade.A == player and trade.B or trade.A
end

local function snapshot(trade, forPlayer)
	local function offerList(p)
		local data = S.PlayerData.Get(p)
		local list = {}
		for _, uid in ipairs(trade.Offers[p]) do
			local inst = data and data.Pets.Inventory[uid]
			if inst then
				table.insert(list, { Uid = uid, Id = inst.Id, Tier = inst.Tier, Level = inst.Level })
			end
		end
		return list
	end
	local them = other(trade, forPlayer)
	return {
		Type = "TradeUpdate",
		With = them.UserId, WithName = them.DisplayName,
		Mine = offerList(forPlayer), Theirs = offerList(them),
		MyReady = trade.Ready[forPlayer] == true, TheirReady = trade.Ready[them] == true,
		Countdown = trade.CountdownEnd and math.max(0, trade.CountdownEnd - os.clock()) or nil,
	}
end

local function broadcast(trade)
	for _, p in ipairs({ trade.A, trade.B }) do
		if p.Parent then
			fxRemote:FireClient(p, snapshot(trade, p))
		end
	end
end

local function close(trade, reason)
	for _, p in ipairs({ trade.A, trade.B }) do
		trades[p] = nil
		if p.Parent then
			fxRemote:FireClient(p, { Type = "TradeClosed", Reason = reason })
		end
	end
end

function TradeService.IsPetInTrade(player: Player, uid: string): boolean
	local t = trades[player]
	return t ~= nil and table.find(t.Offers[player], uid) ~= nil
end

local function execute(trade)
	local a, b = trade.A, trade.B
	local da, db = S.PlayerData.Get(a), S.PlayerData.Get(b)
	if not da or not db then
		return close(trade, "Trade failed: a player left")
	end
	-- validate ownership + locks
	for _, side in ipairs({ { a, da }, { b, db } }) do
		for _, uid in ipairs(trade.Offers[side[1]]) do
			local inst = side[2].Pets.Inventory[uid]
			if not inst or inst.Locked then
				return close(trade, "Trade failed: an offered pet is no longer available")
			end
		end
	end
	-- storage
	local sa, sb = S.Stats.Get(a), S.Stats.Get(b)
	local ca = S.Pet.InventoryCount(da) - #trade.Offers[a] + #trade.Offers[b]
	local cb = S.Pet.InventoryCount(db) - #trade.Offers[b] + #trade.Offers[a]
	if ca > sa.PetStorage or cb > sb.PetStorage then
		return close(trade, "Trade failed: not enough pet storage")
	end
	-- swap
	local function move(fromPlayer, fromData, toData)
		for _, uid in ipairs(trade.Offers[fromPlayer]) do
			local inst = fromData.Pets.Inventory[uid]
			fromData.Pets.Inventory[uid] = nil
			local idx = table.find(fromData.Pets.Equipped, uid)
			if idx then
				table.remove(fromData.Pets.Equipped, idx)
			end
			local newUid = tostring(toData.Pets.NextId)
			toData.Pets.NextId += 1
			toData.Pets.Inventory[newUid] = { Id = inst.Id, Tier = inst.Tier, Level = inst.Level, XP = 0 }
		end
	end
	move(a, da, db)
	move(b, db, da)
	for _, p in ipairs({ a, b }) do
		S.PlayerData.MarkDirty(p, "Pets")
		S.Stats.Invalidate(p)
		S.Pet.Publish(p, S.PlayerData.Get(p))
		task.spawn(S.PlayerData.Save, p, false)
	end
	close(trade, "Trade completed! ✅")
	return nil
end

------------------------------------------------------------------------------------------
local function findPlayer(userId)
	for _, p in ipairs(Players:GetPlayers()) do
		if p.UserId == userId then
			return p
		end
	end
	return nil
end

local function request(player, payload)
	local target = findPlayer(S.AntiExploit.Integer(payload.UserId, 1, 1e12))
	if not target or target == player then
		return { Ok = false, Error = "Player not found" }
	end
	if trades[player] or trades[target] then
		return { Ok = false, Error = "Already in a trade" }
	end
	if lastRequest[player] and os.clock() - lastRequest[player] < 8 then
		return { Ok = false, Error = "Wait a moment before sending another request" }
	end
	if not S.PlayerData.Get(target) then
		return { Ok = false, Error = "That player is still loading" }
	end
	lastRequest[player] = os.clock()
	invites[target] = { From = player, At = os.clock() }
	fxRemote:FireClient(target, { Type = "TradeInvite", From = player.UserId, FromName = player.DisplayName })
	return { Ok = true }
end

local function respond(player, payload)
	local inv = invites[player]
	invites[player] = nil
	if not inv or not inv.From.Parent or os.clock() - inv.At > 30 then
		return { Ok = false, Error = "The request expired" }
	end
	if payload.Accept ~= true then
		S.Notify.Toast(inv.From, player.DisplayName .. " declined your trade.", "Info", "🤝")
		return { Ok = true }
	end
	if trades[player] or trades[inv.From] then
		return { Ok = false, Error = "Already in a trade" }
	end
	local trade = { A = inv.From, B = player, Offers = { [inv.From] = {}, [player] = {} }, Ready = {} }
	trades[inv.From] = trade
	trades[player] = trade
	broadcast(trade)
	return { Ok = true }
end

local function setOffer(player, payload)
	local trade = trades[player]
	if not trade then
		return { Ok = false, Error = "Not trading" }
	end
	local data = S.PlayerData.Get(player)
	local list = {}
	if type(payload.Uids) == "table" then
		for i = 1, math.min(#payload.Uids, MAX_OFFER) do
			local uid = S.AntiExploit.String(payload.Uids[i], 12)
			local inst = uid and data.Pets.Inventory[uid]
			if inst and not inst.Locked and not table.find(list, uid) then
				table.insert(list, uid)
			end
		end
	end
	trade.Offers[player] = list
	trade.Ready = {}
	trade.CountdownEnd = nil
	trade.Version = (trade.Version or 0) + 1
	broadcast(trade)
	return { Ok = true }
end

local function setReady(player, payload)
	local trade = trades[player]
	if not trade then
		return { Ok = false, Error = "Not trading" }
	end
	trade.Ready[player] = payload.Ready == true or nil
	if trade.Ready[trade.A] and trade.Ready[trade.B] then
		local version = trade.Version
		trade.CountdownEnd = os.clock() + COUNTDOWN
		task.delay(COUNTDOWN, function()
			if trades[trade.A] == trade and trade.Version == version and trade.Ready[trade.A] and trade.Ready[trade.B] then
				execute(trade)
			end
		end)
	else
		trade.CountdownEnd = nil
	end
	broadcast(trade)
	return { Ok = true }
end

local function cancel(player)
	local trade = trades[player]
	if trade then
		close(trade, player.DisplayName .. " cancelled the trade.")
	end
	return { Ok = true }
end

function TradeService.Init(registry)
	S = registry
	S.Action.Register("TradeRequest", request, { Rate = 0.5, Burst = 2 })
	S.Action.Register("TradeRespond", respond, { Rate = 1, Burst = 3 })
	S.Action.Register("TradeSetOffer", setOffer, { Rate = 4, Burst = 8 })
	S.Action.Register("TradeReady", setReady, { Rate = 3, Burst = 6 })
	S.Action.Register("TradeCancel", cancel, { Rate = 2, Burst = 4 })
end

function TradeService.Start()
	fxRemote = Net.Get("Fx")
	Players.PlayerRemoving:Connect(function(player)
		invites[player] = nil
		lastRequest[player] = nil
		local trade = trades[player]
		if trade then
			close(trade, "Trade cancelled: player left")
		end
	end)
end

TradeService.Content = Content
return TradeService
