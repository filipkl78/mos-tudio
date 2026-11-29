--!nonstrict
-- BossService: Secret Boss Events. Every 15-25 minutes a giant boss animal appears in the
-- most populated world. While it is alive every throw in that world flies at the boss and
-- deals damage. Contributors share the rewards; top damage dealers can get exclusive animals.
-- The server only keeps an anchor part with attributes; clients render the boss model.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Format = require(Shared.Util.Format)
local Net = require(Shared.Net)

local World = Content.World
local Animal = Content.Animal

local BossService = {}
local S
local boss = nil -- { WorldId, AnimalId, HP, MaxHP, Position, Anchor, Damage = {[player]=n}, EndsAt }
local rng = Random.new()
local folder

local function pickWorld()
	local counts = {}
	for _, p in ipairs(Players:GetPlayers()) do
		local w = S.World.CurrentWorldId(p)
		if w then
			counts[w] = (counts[w] or 0) + 1
		end
	end
	local best, bestCount = nil, 0
	for w, c in pairs(counts) do
		if c > bestCount then
			best, bestCount = w, c
		end
	end
	return best, bestCount
end

local function despawn(reason)
	if not boss then
		return
	end
	if boss.Anchor then
		boss.Anchor:Destroy()
	end
	local b = boss
	boss = nil
	ReplicatedStorage:SetAttribute("BossWorld", nil)
	Net.Get("Fx"):FireAllClients({ Type = "BossEnd", World = b.WorldId, Reason = reason })
end

function BossService.Spawn(worldId)
	if boss then
		despawn("Replaced")
	end
	local playersInWorld
	if not worldId then
		worldId, playersInWorld = pickWorld()
	end
	if not worldId then
		return false
	end
	playersInWorld = playersInWorld or 1
	local world = World.Get(worldId)
	local candidates = {}
	for _, def in ipairs(Animal.ByWorld[worldId] or {}) do
		if def.Rarity == "Legendary" or def.Rarity == "Mythical" then
			table.insert(candidates, def)
		end
	end
	local def = candidates[rng:NextInteger(1, #candidates)]
	local zoneLocal = World.ZoneLength * 2.5
	local position = world.Origin + Vector3.new(rng:NextNumber(-40, 40), 0, world.HubHalf + World.FieldStart + zoneLocal)
	local hp = math.floor(1500 * math.max(1, playersInWorld ^ 0.8))
	local anchor = Instance.new("Part")
	anchor.Name = "SecretBoss"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.CanTouch = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(4, 4, 4)
	anchor.CFrame = CFrame.new(position)
	anchor:SetAttribute("AnimalId", def.Id)
	anchor:SetAttribute("World", worldId)
	anchor:SetAttribute("HP", hp)
	anchor:SetAttribute("MaxHP", hp)
	anchor:SetAttribute("EndsAt", os.time() + Content.Game.BossDuration)
	anchor.Parent = folder
	boss = { WorldId = worldId, AnimalId = def.Id, HP = hp, MaxHP = hp, Position = position, Anchor = anchor, Damage = {}, EndsAt = os.clock() + Content.Game.BossDuration }
	ReplicatedStorage:SetAttribute("BossWorld", worldId)
	Net.Get("Fx"):FireAllClients({ Type = "BossSpawn", World = worldId, AnimalId = def.Id, Position = position })
	S.Notify.Announce(("👹 A SECRET BOSS %s appeared in %s! Throw drinks at it!"):format(def.Name:upper(), world.Name), Color3.fromRGB(255, 70, 70), "👹")
	return true
end

local function defeat()
	local b = boss
	local def = Animal.Get(b.AnimalId)
	local ranking = {}
	for player, dmg in pairs(b.Damage) do
		if player.Parent then
			table.insert(ranking, { player, dmg })
		end
	end
	table.sort(ranking, function(x, y)
		return x[2] > y[2]
	end)
	for rank, entry in ipairs(ranking) do
		local player, dmg = entry[1], entry[2]
		local data = S.PlayerData.Get(player)
		if data then
			local share = dmg / b.MaxHP
			local reward = { Gems = math.floor(40 + 160 * math.min(share, 1)), CashSeconds = math.floor(300 + 900 * math.min(share, 1)) }
			local roll = rng:NextNumber()
			if rank == 1 and roll < 0.25 then
				reward.Animal = "TitanRhino"
			elseif roll < (rank == 1 and 0.12 or 0.04) then
				reward.Animal = "BossBearKing"
			end
			data.Stats.BossesDefeated += 1
			S.PlayerData.MarkDirty(player, "Stats")
			S.Quest.Progress(player, "BossDefeat", 1)
			local lines = S.Reward.Grant(player, reward, "Boss")
			table.insert(lines, 1, ("Rank #%d — %s damage"):format(rank, Format.Number(dmg)))
			S.Notify.Popup(player, "👹 Boss defeated!", lines, "👹")
		end
	end
	S.Notify.Announce(("The Secret Boss %s was defeated!"):format(def.Name), Color3.fromRGB(120, 255, 140), "🏆")
	despawn("Defeated")
end

-- called by ThrowService for every throw in a world; returns hit info or nil
function BossService.OnThrow(player: Player, worldId: number, effPower: number, distance: number, drinkDef)
	if not boss or boss.WorldId ~= worldId then
		return nil
	end
	local world = World.Get(worldId)
	local rel = effPower / math.max(world.Requirements.Power, world.NextPower * 0.08)
	local dmg = math.clamp(10 * rel ^ 0.25, 3, 60)
	if drinkDef.Id == "BossSlayerBrew" then
		dmg *= 2
	end
	dmg = math.floor(dmg)
	boss.HP -= dmg
	boss.Damage[player] = (boss.Damage[player] or 0) + dmg
	boss.Anchor:SetAttribute("HP", math.max(0, boss.HP))
	local hit = {
		Position = boss.Position + Vector3.new(rng:NextNumber(-6, 6), 0, rng:NextNumber(-6, 6)),
		Damage = dmg,
		Killed = boss.HP <= 0,
	}
	if boss.HP <= 0 then
		task.defer(defeat)
	end
	return hit
end

function BossService.IsActive(): boolean
	return boss ~= nil
end

function BossService.Init(registry)
	S = registry
end

function BossService.Start()
	folder = Instance.new("Folder")
	folder.Name = "Bosses"
	folder.Parent = workspace
	task.spawn(function()
		while true do
			local wait = rng:NextNumber(Content.Game.BossIntervalMin, Content.Game.BossIntervalMax)
			local start = os.clock()
			while os.clock() - start < wait do
				task.wait(5)
				if boss and os.clock() > boss.EndsAt then
					S.Notify.Announce("The Secret Boss escaped...", Color3.fromRGB(200, 200, 200), "💨")
					despawn("Escaped")
				end
			end
			if not boss and #Players:GetPlayers() > 0 then
				BossService.Spawn()
			end
		end
	end)
end

return BossService
