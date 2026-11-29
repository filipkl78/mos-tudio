--!nonstrict
-- ThrowService: the core mechanic, fully server-authoritative.
--   ThrowCharge  -> server starts timing the power meter
--   ThrowRelease -> server re-computes the meter from its own clock (client value only
--                   accepted within a tolerance), validates position + cooldown, computes
--                   distance (perfect / critical / lucky / combo), the landing zone, the
--                   attracted animals and every reward, then replies with ThrowResult.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Formulas = require(Shared.Util.Formulas)
local Net = require(Shared.Net)

local Economy = Content.Economy
local Drink = Content.Drink

local ThrowService = {}
local S
local state = {} -- [player] = session state
local rng = Random.new()
local resultRemote, visualRemote

local function getState(player)
	local st = state[player]
	if not st then
		st = { ChargeStart = nil, LastThrow = 0, Combo = 0, LastComboTime = 0, PerfectStreak = 0, ThrowId = 0 }
		state[player] = st
	end
	return st
end

local function onCharge(player: Player)
	if not S.AntiExploit.Allow(player, "ThrowCharge", 4, 6) then
		return
	end
	local st = getState(player)
	st.ChargeStart = os.clock()
end

local function fail(player, msg)
	resultRemote:FireClient(player, { Ok = false, Error = msg })
end

local function onRelease(player: Player, payload)
	if not S.AntiExploit.Allow(player, "ThrowRelease", 3, 4) then
		S.AntiExploit.Flag(player, "throw spam", 1)
		return
	end
	local data = S.PlayerData.Get(player)
	if not data then
		return
	end
	payload = type(payload) == "table" and payload or {}
	local st = getState(player)
	local stats = S.Stats.Get(player)
	local now = os.clock()
	local auto = payload.Auto == true

	-- cooldown -------------------------------------------------------------------
	local cooldown = stats.Cooldown
	if auto then
		if not stats.AutoThrow then
			return fail(player, "Auto Throw is locked")
		end
		cooldown = math.max(cooldown, Economy.AutoThrowInterval)
	end
	if now - st.LastThrow < cooldown * 0.9 then
		return fail(player, "Cooldown")
	end

	-- position -------------------------------------------------------------------
	local ctx = S.World.GetThrowContext(player)
	if not ctx then
		return fail(player, "Stand on the THROW PAD to throw!")
	end

	-- meter (server authoritative timing) -------------------------------------------
	local meter
	if auto then
		meter = Economy.AutoThrowCharge
	else
		if not st.ChargeStart then
			return fail(player, "Hold to charge first")
		end
		local elapsed = now - st.ChargeStart
		if elapsed > Economy.MaxChargeHold + 2 then
			st.ChargeStart = nil
			return fail(player, "Charge expired")
		end
		-- compensate for the release message travelling to the server
		local ping = math.clamp(player:GetNetworkPing(), 0, 0.4)
		local serverMeter = Formulas.MeterValue(math.max(0, elapsed - ping * 0.5))
		local clientMeter = S.AntiExploit.Number(payload.Meter, 0, 1)
		if clientMeter and math.abs(clientMeter - serverMeter) <= Economy.ChargeTolerance then
			meter = clientMeter
		else
			meter = serverMeter
			if clientMeter then
				S.AntiExploit.Flag(player, "meter mismatch", 1)
			end
		end
	end
	st.ChargeStart = nil
	st.LastThrow = now

	local perfect = (not auto) and Formulas.IsPerfect(meter, stats)
	local crit = rng:NextNumber() < stats.CritChance
	local lucky = rng:NextNumber() < stats.LuckyChance

	-- combo ------------------------------------------------------------------------
	if not auto then
		if now - st.LastComboTime <= stats.ComboWindow + cooldown then
			st.Combo = math.min(st.Combo + 1, stats.ComboMax)
		else
			st.Combo = 1
		end
		st.LastComboTime = now
		st.PerfectStreak = perfect and st.PerfectStreak + 1 or 0
	end
	local combo = auto and 0 or st.Combo

	-- distance + zone ------------------------------------------------------------------
	local drinkDef, ds = Formulas.GetEquippedDrinkStats(data)
	local distance = Formulas.ThrowDistance(data.ThrowPower, ds, stats, meter, perfect, crit, combo) * rng:NextNumber(0.97, 1.03)
	local zone = ctx.ZoneForDistance(distance)
	local lateral = rng:NextNumber(-0.33, 0.33) * ctx.FieldWidth
	local landing = ctx.FieldPosition(distance, lateral)

	-- secret boss redirect -------------------------------------------------------------
	local bossHit = nil
	if ctx.Kind == "World" then
		bossHit = S.Boss.OnThrow(player, ctx.WorldId, Formulas.EffectivePower(data.ThrowPower, ds, stats), distance, drinkDef)
		if bossHit then
			landing = bossHit.Position
		end
	end

	-- animals --------------------------------------------------------------------------
	local catches = {}
	if not auto or stats.AutoCollect then
		local count = Formulas.AttractCount(ds, stats)
		local luck = stats.Luck * ds.Luck * (lucky and Economy.LuckyThrowLuck or 1)
		catches = Formulas.RollAnimals(ctx.WorldId, zone, count, luck, ds.RarityBonus + stats.RarityBonus, rng)
	end
	local results, gems = S.Animal.AddCatches(player, catches, { World = ctx.WorldId, Zone = zone, Event = ctx.EventId })

	-- rewards -----------------------------------------------------------------------------
	local cash = Formulas.ThrowCash(ds, stats, ctx.ZoneValueMult(zone))
	S.PlayerData.Add(player, "Cash", cash, "Throw")
	local tokens = 0
	if ctx.Kind == "Event" then
		tokens = S.Event.OnThrow(player, zone, stats)
	end

	-- stats & records ---------------------------------------------------------------------
	local stt = data.Stats
	stt.TotalThrows += 1
	if perfect then
		stt.PerfectThrows += 1
	end
	if crit then
		stt.CritThrows += 1
	end
	stt.BestCombo = math.max(stt.BestCombo or 0, combo)
	stt.PerfectStreak = math.max(stt.PerfectStreak or 0, st.PerfectStreak)
	if ctx.Kind == "World" then
		stt.BestZones = stt.BestZones or {}
		local wk = tostring(ctx.WorldId)
		stt.BestZones[wk] = math.max(stt.BestZones[wk] or 0, zone)
	end
	local newBest = distance > data.BestDistance
	if newBest then
		data.BestDistance = distance
		S.PlayerData.MarkDirty(player, "BestDistance")
	end
	S.PlayerData.MarkDirty(player, "Stats")

	-- quests ------------------------------------------------------------------------------
	local qctx = { World = ctx.WorldId, Zone = zone }
	S.Quest.Progress(player, "Throw", 1, qctx)
	if perfect then
		S.Quest.Progress(player, "Perfect", 1, qctx)
	end
	if crit then
		S.Quest.Progress(player, "Crit", 1, qctx)
	end
	S.Quest.Progress(player, "Combo", combo)
	S.Quest.Progress(player, "PerfectStreak", st.PerfectStreak)
	S.Quest.Progress(player, "Zone", zone, qctx)
	S.Quest.Progress(player, "Distance", distance)
	if ctx.Kind == "Event" then
		S.Quest.Progress(player, "EventThrow", 1)
	end
	S.Pet.AddXP(player, 1)

	-- reply ----------------------------------------------------------------------------------
	st.ThrowId += 1
	local origin = ctx.Origin
	local hrpPos = S.AntiExploit.RootPosition(player)
	if hrpPos then
		origin = hrpPos + Vector3.new(0, 2.5, 0)
	end
	local flatStuds = (Vector3.new(landing.X, 0, landing.Z) - Vector3.new(origin.X, 0, origin.Z)).Magnitude
	local flight = Formulas.FlightTime(flatStuds)
	resultRemote:FireClient(player, {
		Ok = true, Id = st.ThrowId, Auto = auto,
		Distance = distance, Zone = zone, ZoneName = ctx.ZoneName(zone),
		Origin = origin, Landing = landing, Flight = flight,
		Perfect = perfect, Crit = crit, Lucky = lucky, Combo = combo, Meter = meter,
		Cash = cash, Gems = gems, Tokens = tokens, NewBest = newBest,
		Animals = results, Drink = drinkDef.Id, Boss = bossHit and { Damage = bossHit.Damage, Killed = bossHit.Killed } or nil,
	})

	-- spectators: players in the same location see the drink fly
	local loc = S.World.GetLocation(player)
	local visual = {
		UserId = player.UserId, Drink = drinkDef.Id, From = origin, To = landing, Flight = flight,
		Trail = data.Cosmetics.Trail, Landing = data.Cosmetics.LandingEffect,
	}
	for _, other in ipairs(Players:GetPlayers()) do
		if other ~= player and S.World.GetLocation(other) == loc then
			visualRemote:FireClient(other, visual)
		end
	end
	return nil
end

function ThrowService.GetCombo(player: Player): number
	local st = state[player]
	return st and st.Combo or 0
end

function ThrowService.Init(registry)
	S = registry
end

function ThrowService.Start()
	resultRemote = Net.Get("ThrowResult")
	visualRemote = Net.Get("ThrowVisual")
	Net.Get("ThrowCharge").OnServerEvent:Connect(onCharge)
	Net.Get("ThrowRelease").OnServerEvent:Connect(function(player, payload)
		local ok, err = pcall(onRelease, player, payload)
		if not ok then
			warn("[Throw] error for " .. player.Name .. ": " .. tostring(err))
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		state[player] = nil
	end)
end

ThrowService.Drink = Drink
return ThrowService
