--!nonstrict
-- RewardService: one place that grants any reward table used by quests, achievements,
-- daily/playtime rewards, codes, secrets, events, bosses and purchases.
--   { Gems, Cash, CashSeconds, WorldTokens, RebirthTokens, EventTokens, Boost = {Type, Minutes},
--     Drink, Animal, AnimalTier, Pet, Title, Trail, LandingEffect, ThrowStyle }

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Format = require(Shared.Util.Format)

local RewardService = {}
local S

local BOOST_EXPAND = { All = { "Cash", "Luck", "Training" } }

function RewardService.AddBoost(player: Player, boostType: string, minutes: number)
	local data = S.PlayerData.Get(player)
	if not data then
		return
	end
	local list = BOOST_EXPAND[boostType] or { boostType }
	local now = os.time()
	for _, t in ipairs(list) do
		if Content.Monetization.Boosts[t] then
			local current = data.Boosts[t] or 0
			data.Boosts[t] = math.max(current, now) + math.floor(minutes * 60)
		end
	end
	S.PlayerData.MarkDirty(player, "Boosts")
end

-- Grants gems applying the player's Gem multiplier (Gem Finder, pets, traits)
function RewardService.AddGems(player: Player, amount: number, raw)
	if amount <= 0 then
		return 0
	end
	local mult = raw and 1 or S.Stats.Get(player).GemMult
	local final = math.max(1, math.floor(amount * mult + 0.5))
	S.PlayerData.Add(player, "Gems", final, "Reward")
	return final
end

-- returns a list of human readable lines describing what was granted
function RewardService.Grant(player: Player, reward, source)
	local data = S.PlayerData.Get(player)
	if not data or type(reward) ~= "table" then
		return {}
	end
	local lines = {}
	if reward.Gems and reward.Gems > 0 then
		local g = RewardService.AddGems(player, reward.Gems, source == "Purchase")
		table.insert(lines, "💎 " .. Format.Number(g) .. " Gems")
	end
	local cash = reward.Cash or 0
	if reward.CashSeconds then
		-- scales with progress: seconds of current income (with a sensible minimum)
		local world = Content.World.Get(data.Worlds.Highest)
		cash += math.max(S.Stats.Income(player) * reward.CashSeconds, world.IncomeScale * reward.CashSeconds * 2)
	end
	if cash > 0 then
		S.PlayerData.Add(player, "Cash", cash, source or "Reward")
		table.insert(lines, "💵 " .. Format.Number(cash) .. " Cash")
	end
	if reward.WorldTokens and reward.WorldTokens > 0 then
		S.PlayerData.Add(player, "WorldTokens", reward.WorldTokens, source)
		table.insert(lines, "🌍 " .. reward.WorldTokens .. " World Tokens")
	end
	if reward.RebirthTokens and reward.RebirthTokens > 0 then
		S.PlayerData.Add(player, "RebirthTokens", reward.RebirthTokens, source)
		table.insert(lines, "♻️ " .. reward.RebirthTokens .. " Rebirth Tokens")
	end
	if reward.EventTokens and reward.EventTokens > 0 then
		local ev = reward.EventId and Content.Event.Get(reward.EventId) or S.Event.GetActive()
		if ev then
			S.PlayerData.Add(player, "Event:" .. ev.Id, reward.EventTokens, source)
			table.insert(lines, ev.CurrencyIcon .. " " .. reward.EventTokens .. " " .. ev.Currency)
		end
	end
	if reward.Boost then
		RewardService.AddBoost(player, reward.Boost.Type, reward.Boost.Minutes)
		local def = Content.Monetization.Boosts[reward.Boost.Type]
		table.insert(lines, (def and def.Icon or "🚀") .. " " .. (def and def.Name or "Mega Boost") .. " (" .. reward.Boost.Minutes .. "m)")
	end
	if reward.Drink then
		if S.Drink.GiveDrink(player, reward.Drink) then
			table.insert(lines, "🥤 " .. Content.Drink.Get(reward.Drink).Name)
		end
	end
	if reward.Animal then
		local def = Content.Animal.Get(reward.Animal)
		if def then
			S.Animal.Give(player, reward.Animal, reward.AnimalTier or 0, "Reward")
			table.insert(lines, "🐾 " .. def.Name)
		end
	end
	if reward.Pet then
		local def = Content.Pet.Get(reward.Pet)
		if def then
			S.Pet.GivePet(player, reward.Pet, 0)
			table.insert(lines, "🐶 " .. def.Name)
		end
	end
	if reward.Title then
		S.Cosmetic.Unlock(player, "Titles", reward.Title)
		table.insert(lines, "🏷️ Title: " .. reward.Title)
	end
	if reward.Trail then
		S.Cosmetic.Unlock(player, "Trails", reward.Trail)
		table.insert(lines, "✨ Trail: " .. reward.Trail)
	end
	if reward.LandingEffect then
		S.Cosmetic.Unlock(player, "LandingEffects", reward.LandingEffect)
		table.insert(lines, "💥 Landing effect: " .. reward.LandingEffect)
	end
	if reward.ThrowStyle then
		S.Cosmetic.Unlock(player, "ThrowStyles", reward.ThrowStyle)
		table.insert(lines, "🤾 Throw style: " .. reward.ThrowStyle)
	end
	return lines
end

-- reward description without granting (for UI previews on the server side)
function RewardService.Describe(reward)
	local parts = {}
	if reward.Gems then
		table.insert(parts, reward.Gems .. " Gems")
	end
	if reward.CashSeconds then
		table.insert(parts, "Cash")
	end
	if reward.Drink then
		table.insert(parts, Content.Drink.Get(reward.Drink).Name)
	end
	if reward.Animal then
		table.insert(parts, Content.Animal.Get(reward.Animal).Name)
	end
	return table.concat(parts, ", ")
end

function RewardService.Init(registry)
	S = registry
end

function RewardService.Start() end

return RewardService
