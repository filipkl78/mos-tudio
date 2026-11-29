--!nonstrict
-- Generates docs/ECONOMY.md (the full progression table) from the real configs.
--   lune run tests/gen_economy_doc.luau

local fs = require("@lune/fs")
local Harness = require("./harness")
local Shared = Harness.Shared()
local Content = Harness.require(Shared.Content)
local Format = Harness.require(Shared.Util.Format)
local Formulas = Harness.require(Shared.Util.Formulas)

local World, Drink, Animal, Training, Pet, Rebirth, Upgrade = Content.World, Content.Drink, Content.Animal, Content.Training, Content.Pet, Content.Rebirth, Content.Upgrade
local N = Format.Number
local out = {}
local function w(line)
	table.insert(out, line or "")
end

w("# Ekonomia i progresja — THROW DRINKS FOR ANIMALS")
w()
w("> Plik generowany automatycznie przez `lune run tests/gen_economy_doc.luau` z aktualnych configów.")
w("> Każda liczba poniżej pochodzi bezpośrednio z kodu gry.")
w()
w("## Formuły")
w()
w("* **Dystans rzutu** = ThrowPower × PowerMult(napój) × ThrowMult(ulepszenia) × DistanceMult(napój × świat) × DistanceMult(ulepszenia, pety, cechy) × ładowanie(55–100%) × PERFECT(×" .. Content.Economy.PerfectMult .. ") × CRIT(×" .. Content.Economy.CritMult .. ") × combo(+" .. math.floor(Content.Economy.ComboStep * 100) .. "%/stack, max " .. Content.Economy.ComboMax .. ")")
w("* **Strefa**: każdy świat ma 6 stref; strefa k zaczyna się od `DistanceBase × {0, 1, 2.4, 4.5, 8, 13}`.")
w("* **Zwierzęta z rzutu** = 1 + ⌊(promień − 12)/10⌋ + ulepszenie Attraction (max " .. Content.Economy.MaxAttract .. ").")
w("* **Szansa na rzadkość**: waga(rzadkość) × współczynnik strefy × Luck^LuckPower(rzadkość).")
w("* **Dochód zwierzęcia/s** = IncomeScale(świat) × mnożnik rzadkości × mnożnik gatunku × mnożnik tieru fuzji, potem × CashMult gracza.")
w("* **Trening/rep** = Gain(stanowisko) × (1 + 25% × poziom stanowiska) × TrainingMult.")
w()
w("## Rzadkości")
w()
w("| Rzadkość | Waga spawnu | LuckPower | Dochód ×IncomeScale | Gemy za złapanie | Ogłoszenie |")
w("|---|---|---|---|---|---|")
for _, r in ipairs(Content.Rarity.Order) do
	local d = Content.Rarity.Get(r)
	w(("| %s | %s | %.2f | ×%s | %d | %s |"):format(r, tostring(d.Weight), d.LuckPower, N(Animal.RarityIncome[r]), d.GemsOnCatch, d.Announce))
end
w()
w("Tiery fuzji (5 identycznych → 1 wyższego): " .. (function()
	local parts = {}
	for _, t in ipairs(Animal.Tiers) do
		table.insert(parts, t.Name .. " ×" .. t.Mult)
	end
	return table.concat(parts, " → ")
end)())
w()
w("## Światy — wymagania wejścia i strefy")
w()
w("| # | Świat | Throw Power | Koszt (Cash) | Gatunki z poprz. świata | IncomeScale | Strefy (start, m) |")
w("|---|---|---|---|---|---|---|")
for _, world in ipairs(World.Worlds) do
	local zones = {}
	for _, z in ipairs(world.Zones) do
		table.insert(zones, N(z.Start))
	end
	local r = world.Requirements
	w(("| %d | %s | %s | %s | %d | %s | %s |"):format(world.Id, world.Name, N(r.Power), N(r.Cash), r.Species, N(world.IncomeScale), table.concat(zones, " / ")))
end
w()
for _, world in ipairs(World.Worlds) do
	w("### " .. world.Id .. ". " .. world.Name)
	w()
	w("_" .. world.Description .. "_")
	w()
	w("**Napoje (sklep świata)**")
	w()
	w("| Napój | Rzadkość | Cena | PowerMult | DistanceMult | Promień | Luck | Rarity Bonus | Cash/rzut |")
	w("|---|---|---|---|---|---|---|---|---|")
	for _, d in ipairs(Drink.GetByWorld(world.Id)) do
		local s = Drink.GetStats(d, 0)
		w(("| %s | %s | %s | ×%.2f | ×%s | %d | ×%.2f | %d%% | %s |"):format(d.Name, d.Rarity, N(Drink.GetPrice(d)), s.PowerMult, N(s.DistanceMult), s.Radius, s.Luck, math.floor(s.RarityBonus * 100), N(s.Value)))
	end
	w()
	w("**Zwierzęta**")
	w()
	w("| Zwierzę | Rzadkość | Strefa | Dochód/s | Cecha | Szansa w strefie 6 (Luck 1) |")
	w("|---|---|---|---|---|---|")
	local chances = {}
	for _, ch in ipairs(Formulas.ZoneChances(world.Id, 6, 1)) do
		chances[ch.Animal.Id] = ch.Chance
	end
	for _, a in ipairs(Animal.ByWorld[world.Id] or {}) do
		local trait = Animal.Traits[a.Trait]
		w(("| %s | %s | %d | %s | %s %s | %s |"):format(a.Name, a.Rarity, a.Zone, N(Animal.GetIncome(a, 0, world.Id)), trait.Name, Format.Percent(Animal.GetTraitValue(a), true), chances[a.Id] and Format.Chance(chances[a.Id]) or "—"))
	end
	w()
	w("**Stanowiska treningowe**")
	w()
	w("| Stanowisko | Typ | +Power/rep | Wymaga | Ulepszenie (lv1) |")
	w("|---|---|---|---|---|")
	for _, st in ipairs(Training.Stations[world.Id]) do
		w(("| %s | %s | %s | %s | %s |"):format(st.Name, st.Type, N(st.Gain), N(st.RequiredPower), N(Training.GetUpgradeCost(st, 0))))
	end
	w()
end
w("## Jajka i pety")
w()
w("| Jajko | Waluta | Koszt | Pety (szansa) |")
w("|---|---|---|---|")
for _, id in ipairs(Pet.EggOrder) do
	local egg = Pet.GetEgg(id)
	local pets = {}
	for _, p in ipairs(egg.Pets) do
		table.insert(pets, Pet.Get(p.Id).Name .. " " .. p.Chance .. "%")
	end
	w(("| %s | %s | %s | %s |"):format(egg.Name, egg.Currency, N(Pet.GetEggCost(egg)), table.concat(pets, ", ")))
end
w()
w("## Ulepszenia")
w()
w("| Ulepszenie | Waluta | Efekt/poziom | Max | Koszt lv1 | Koszt lv10 | Koszt lv50 | Reset przy rebirth |")
w("|---|---|---|---|---|---|---|---|")
for _, list in ipairs({ Upgrade.Cash, Upgrade.Gems }) do
	for _, u in ipairs(list) do
		local c50 = u.MaxLevel >= 50 and N(Upgrade.GetCost(u, 49)) or "—"
		local c10 = u.MaxLevel >= 10 and N(Upgrade.GetCost(u, 9)) or "—"
		w(("| %s | %s | %s | %d | %s | %s | %s | %s |"):format(u.Name, u.Currency, tostring(u.PerLevel), u.MaxLevel, N(Upgrade.GetCost(u, 0)), c10, c50, u.Reset and "tak" or "nie"))
	end
end
w()
w("## Rebirth")
w()
w(("Każdy rebirth: +%d%% cash, +%d%% treningu (na stałe). Zwierzęta, pety, gemy, kosmetyki, Index i wyjątkowe napoje zostają."):format(Rebirth.CashMultPerRebirth * 100, Rebirth.PowerMultPerRebirth * 100))
w()
w("| Rebirth # | Wymagany świat | Koszt (Cash) | Tokeny (przy najw. świecie = wymagany) |")
w("|---|---|---|---|")
for n = 0, 19 do
	local req = Rebirth.RequiredWorld(n)
	w(("| %d | %d (%s) | %s | %d |"):format(n + 1, req, World.Get(req).Name, N(Rebirth.GetCost(n)), Rebirth.GetTokens(n, req)))
end
w()
w("**Rebirth Shop:** " .. (function()
	local parts = {}
	for _, item in ipairs(Rebirth.Shop) do
		table.insert(parts, ("%s (%d lv, od %d tok.)"):format(item.Name, item.MaxLevel, Rebirth.GetShopCost(item, 0)))
	end
	return table.concat(parts, ", ")
end)())
w()
w("**Kamienie milowe:** " .. (function()
	local parts = {}
	for _, m in ipairs(Rebirth.Milestones) do
		table.insert(parts, ("R%d — %s"):format(m.Rebirths, m.Desc))
	end
	return table.concat(parts, "; ")
end)())
w()
w("## Symulacja tempa gry")
w()
w("Wynik `lune run tests/balance_sim.luau 40` — zachłanny, w pełni aktywny gracz (bez Robux, bez fuzji).")
w("Realny gracz potrzebuje zwykle 1.5–2× więcej czasu, plus endgame (kolekcja, Cosmic/Infinity, kolejne rebirthy).")
w()
w("```")
local ok, sim = pcall(fs.readFile, "docs/balance_sim_output.txt")
w(ok and sim or "(uruchom balance_sim, aby wygenerować)")
w("```")
fs.writeFile("docs/ECONOMY.md", table.concat(out, "\n") .. "\n")
print("docs/ECONOMY.md written (" .. #out .. " lines)")
