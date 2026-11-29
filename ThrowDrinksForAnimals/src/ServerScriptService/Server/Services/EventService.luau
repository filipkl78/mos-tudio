--!nonstrict
-- EventService: the active time-limited event (schedule from EventConfig), its location,
-- throwing context (zones scale with the player's best world), event tokens and shop.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Net = require(Shared.Net)

local EventConfig = Content.Event
local World = Content.World

local EventService = {}
local S
local active, endsAt = nil, 0

function EventService.GetActive()
	return active, endsAt
end

local function refresh()
	local forced = ReplicatedStorage:GetAttribute("ForceEvent") or Content.Game.ForceEvent
	local ev, ends = EventConfig.GetActive(os.time(), forced)
	local changed = not active or active.Id ~= ev.Id
	active, endsAt = ev, ends
	ReplicatedStorage:SetAttribute("ActiveEvent", ev.Id)
	ReplicatedStorage:SetAttribute("EventEndsAt", ends)
	if changed then
		S.WorldBuilder.BuildEventArea(ev)
		for player in pairs(S.PlayerData.AllLoaded()) do
			S.Quest.Refresh(player)
		end
		S.Notify.Announce("🎉 " .. ev.Name .. " has started! Visit it from the Events menu.", Color3.fromRGB(255, 200, 80), "🎉")
	end
end

local function origin(): Vector3
	return World.EventOrigin
end

function EventService.Travel(player: Player)
	if not active then
		return { Ok = false, Error = "No active event" }
	end
	S.Training.StopSession(player)
	S.World.SetLocation(player, "Event")
	player:SetAttribute("World", 0)
	local p = origin() + EventConfig.SpawnLocal() + Vector3.new(0, 4, 0)
	S.World.Teleport(player, CFrame.lookAt(p, p + Vector3.new(0, 0, 1)))
	Net.Get("Fx"):FireClient(player, { Type = "Travel", Event = active.Id })
	return { Ok = true }
end

function EventService.GetThrowContext(player: Player)
	if not active then
		return nil
	end
	local pad = origin() + EventConfig.PadLocal()
	if not S.AntiExploit.IsNear(player, pad, World.ThrowPadRadius, true) then
		return nil
	end
	local data = S.PlayerData.Get(player)
	local base = World.Get(data.Worlds.HighestEver).DistanceBase
	local starts = EventConfig.ZoneStarts(base)
	local zoneNames = { "Event Gate", "Festival Fields", "Wild Party", "Legend Grounds" }
	return {
		Kind = "Event",
		EventId = active.Id,
		WorldId = active.WorldId,
		Origin = pad + Vector3.new(0, 4, 0),
		ZoneForDistance = function(d)
			local z = 1
			for i = 1, EventConfig.ZoneCount do
				if d >= starts[i] then
					z = i
				end
			end
			return z
		end,
		ZoneValueMult = function(z)
			return 1 + (z - 1) * 0.8
		end,
		ZoneName = function(z)
			return zoneNames[z] or "Event"
		end,
		FieldPosition = function(d, lateral)
			local z = EventConfig.HubHalf + 30 + EventConfig.FieldStuds(starts, d)
			return origin() + Vector3.new(lateral or 0, 0, z)
		end,
		FieldWidth = EventConfig.FieldWidth,
	}
end

-- tokens per event throw
function EventService.OnThrow(player: Player, zone: number, stats): number
	if not active then
		return 0
	end
	local tokens = math.floor((1 + zone) * stats.EventTokenMult)
	S.PlayerData.Add(player, "Event:" .. active.Id, tokens, "EventThrow")
	return tokens
end

local function buy(player, payload)
	if not active then
		return { Ok = false, Error = "No active event" }
	end
	local data = S.PlayerData.Get(player)
	local idx = S.AntiExploit.Integer(payload.Index, 1, 50)
	local item = idx and active.Shop[idx]
	if not item then
		return { Ok = false, Error = "Unknown item" }
	end
	local currency = "Event:" .. active.Id
	local cost = item.Cost
	if item.Type == "Drink" then
		cost = Content.Drink.Get(item.Id).Cost
		if data.Drinks.Owned[item.Id] then
			return { Ok = false, Error = "Already owned" }
		end
	elseif item.Type == "Title" and data.Cosmetics.Titles[item.Title] then
		return { Ok = false, Error = "Already owned" }
	end
	if not S.PlayerData.Spend(player, currency, cost) then
		return { Ok = false, Error = "Not enough " .. active.Currency }
	end
	local reward
	if item.Type == "Drink" then
		reward = { Drink = item.Id }
	elseif item.Type == "Boost" then
		reward = { Boost = { Type = item.Boost, Minutes = item.Minutes } }
	elseif item.Type == "Gems" then
		reward = { Gems = item.Amount }
	elseif item.Type == "Title" then
		reward = { Title = item.Title }
	end
	local lines = S.Reward.Grant(player, reward, "EventShop")
	S.Notify.Popup(player, active.Name .. " Shop", lines, active.CurrencyIcon)
	return { Ok = true }
end

function EventService.Init(registry)
	S = registry
	S.Action.Register("BuyEventItem", buy, { Rate = 3, Burst = 5 })
end

function EventService.Start()
	refresh()
	task.spawn(function()
		while true do
			task.wait(60)
			refresh()
		end
	end)
	ReplicatedStorage:GetAttributeChangedSignal("ForceEvent"):Connect(refresh)
end

return EventService
