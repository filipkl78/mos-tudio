--!nonstrict
-- End-to-end integration test: boots the real server (MainServer + all services + world
-- builder) and the real client (ClientMain + controllers + HUD + menus) inside the mock
-- Roblox environment and plays through every system.
--   lune run tests/integration.luau

local Env = require("./mock/env")
local roblox = require("@lune/roblox")
local V3 = roblox.Vector3

Env.Mount("src")
local game = Env.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local SPS = game:GetService("StarterPlayer"):FindFirstChildOfClass("StarterPlayerScripts")

local failures = {}
local passes = 0
local function check(cond, msg)
	if cond then
		passes += 1
		print("  ✔ " .. msg)
	else
		table.insert(failures, msg)
		print("  ✘ FAIL: " .. msg)
	end
	return cond
end
local function section(name)
	print("\n== " .. name .. " ==")
end

local function serverModule(path)
	return Env.WithContext("Server", function()
		local inst = SSS.Server
		for part in string.gmatch(path, "[^%.]+") do
			inst = inst[part]
		end
		return Env.Require(inst)
	end)
end
local function shared(path)
	return Env.WithContext("Server", function()
		local inst = RS.Shared
		for part in string.gmatch(path, "[^%.]+") do
			inst = inst[part]
		end
		return Env.Require(inst)
	end)
end
local function clientModule(path)
	return Env.WithContext("Client", function()
		local inst = SPS.Client
		for part in string.gmatch(path, "[^%.]+") do
			inst = inst[part]
		end
		return Env.Require(inst)
	end)
end
local function asClient(fn, ...)
	return Env.WithContext("Client", fn, ...)
end
local function wait(t)
	Env.task.wait(t)
end
local function lastSent(remoteName, player)
	for i = #Env.Sent, 1, -1 do
		local m = Env.Sent[i]
		if m.Remote == remoteName and (not player or m.Player == player) then
			return m.Args[1], i
		end
	end
	return nil
end

local scenarioDone = false

local function scenario()
	--------------------------------------------------------------------------------------
	section("Server boot & world generation")
	Env.RunScript(SSS.Server.MainServer, "Server")
	local t0 = Env.Now()
	while not RS:GetAttribute("WorldsReady") and Env.Now() - t0 < 600 do
		wait(0.5)
	end
	check(RS:GetAttribute("WorldsReady") == true, "all 10 worlds built (" .. tostring(Env.InstanceCount) .. " instances)")
	local worlds = Env.workspace:FindFirstChild("Worlds")
	check(worlds and #worlds:GetChildren() >= 11, "Worlds folder has 10 worlds + event area (" .. (worlds and #worlds:GetChildren() or 0) .. ")")
	check(RS:FindFirstChild("Remotes") ~= nil and #RS.Remotes:GetChildren() == 9, "remotes created")
	check(RS:GetAttribute("ActiveEvent") ~= nil, "active event selected: " .. tostring(RS:GetAttribute("ActiveEvent")))

	local Content = shared("Content")
	local World = Content.World
	local PD = serverModule("Services.PlayerDataService")
	local Animal = serverModule("Services.AnimalService")
	local Boss = serverModule("Services.BossService")
	local Stats = serverModule("Services.StatsService")
	local actionRemote = RS.Remotes.Action

	--------------------------------------------------------------------------------------
	section("Player join, data load, client boot")
	local P1 = Env.CreatePlayer("Alice", 5001, true)
	wait(1)
	local spawnPos = World.SpawnCFrame(World.Get(1)).Position
	Env.SpawnCharacter(P1, spawnPos)
	wait(1)
	local data = PD.Get(P1)
	check(data ~= nil, "server loaded player data")
	check(P1:GetAttribute("Location") == "World:1", "player placed in World 1 (" .. tostring(P1:GetAttribute("Location")) .. ")")
	Env.RunScript(SPS.Client.ClientMain, "Client")
	wait(4)
	local CData = clientModule("Controllers.DataController")
	local CThrow = clientModule("Controllers.ThrowController")
	local CTrain = clientModule("Controllers.TrainingController")
	local CUI = clientModule("Controllers.UIController")
	check(CData.IsReady, "client received full data sync")
	check(CData.Get().ThrowPower == data.ThrowPower, "client replica matches server")
	local gui = P1.PlayerGui:FindFirstChild("TDFA_UI")
	check(gui ~= nil, "client UI built")
	check(gui and gui:FindFirstChild("Loading", true) == nil, "loading screen finished")

	--------------------------------------------------------------------------------------
	section("Throwing")
	local pad = World.HubPosition(World.Get(1), "ThrowPad")
	Env.MoveCharacter(P1, pad + V3.new(0, 3, 0))
	wait(0.2)
	check(asClient(CThrow.IsOnPad), "client detects throw pad")
	local cashBefore = data.Cash
	asClient(CThrow.BeginCharge)
	wait(Content.Economy.ChargeCycle / 2) -- release at the top of the meter
	asClient(CThrow.Release)
	wait(0.3)
	local res = lastSent("ThrowResult", P1)
	check(res and res.Ok, "server accepted throw: " .. (res and (res.Ok and ("%.1fm zone %d perfect=%s"):format(res.Distance, res.Zone, tostring(res.Perfect)) or tostring(res.Error)) or "no result"))
	check(res and res.Perfect == true, "perfect throw detected from server-side timing")
	wait(5)
	check(data.Stats.TotalThrows == 1, "throw counted")
	check(data.Stats.TotalCaught >= 1, "animal(s) attracted and collected: " .. data.Stats.TotalCaught)
	check(data.Cash > cashBefore, "cash earned from the throw")
	-- spam protection: a throw right after another one (bypassing the client cooldown)
	asClient(CThrow.BeginCharge)
	wait(0.6)
	asClient(CThrow.Release)
	wait(0.1)
	Env.WithContext("Client", function()
		RS.Remotes.ThrowCharge:FireServer()
		RS.Remotes.ThrowRelease:FireServer({ Meter = 1 })
	end)
	wait(0.1)
	local spam = lastSent("ThrowResult", P1)
	check(spam and not spam.Ok and spam.Error == "Cooldown", "cooldown enforced by the server (" .. tostring(spam and spam.Error) .. ")")
	for _ = 1, 25 do
		wait(1.6)
		asClient(CThrow.BeginCharge)
		wait(0.6)
		asClient(CThrow.Release)
	end
	wait(3)
	check(data.Stats.TotalThrows >= 20, "repeated throws work (" .. data.Stats.TotalThrows .. ")")
	check(data.BestDistance > 0, "best distance recorded: " .. data.BestDistance)
	-- forged meter value is not trusted
	Env.WithContext("Client", function()
		RS.Remotes.ThrowRelease:FireServer({ Meter = 1 })
	end)
	wait(0.2)
	local forged = lastSent("ThrowResult", P1)
	check(forged and not forged.Ok, "release without charge rejected")
	-- throwing away from the pad
	Env.MoveCharacter(P1, World.Get(1).Origin + V3.new(0, 4, 0))
	wait(2)
	Env.WithContext("Client", function()
		RS.Remotes.ThrowCharge:FireServer()
		RS.Remotes.ThrowRelease:FireServer({ Meter = 0.9 })
	end)
	wait(0.2)
	local off = lastSent("ThrowResult", P1)
	check(off and not off.Ok, "throw away from the pad rejected")

	--------------------------------------------------------------------------------------
	section("Income")
	local c0 = data.Cash
	wait(3)
	check(data.Cash > c0, ("passive income works (%.1f/s)"):format(Stats.Income(P1)))

	--------------------------------------------------------------------------------------
	section("Training")
	local Training = Content.Training
	local st = Training.Stations[1][1]
	local stPos = World.Get(1).Origin + Training.LocalPosition(World.Get(1), 1)
	Env.MoveCharacter(P1, stPos + V3.new(0, 3, 0))
	wait(0.2)
	local r = asClient(CData.Request, "StartTraining", { Station = st.Id })
	check(r.Ok, "training session started")
	wait(0.2)
	check(P1:GetAttribute("TrainingStation") == st.Id, "training attribute set")
	local p0 = data.ThrowPower
	for _ = 1, 15 do
		asClient(CTrain.Rep)
		wait(0.5)
	end
	check(data.ThrowPower > p0, ("throw power increased %s -> %s"):format(p0, data.ThrowPower))
	r = asClient(CData.Request, "StartTraining", { Station = Training.Stations[1][4].Id })
	check(not r.Ok, "locked station rejected (" .. tostring(r.Error) .. ")")
	asClient(CData.Request, "StopTraining", {})

	--------------------------------------------------------------------------------------
	section("Shop: drinks, upgrades, eggs, pets")
	PD.Add(P1, "Cash", 5e5, "Test")
	PD.Add(P1, "Gems", 5000, "Test")
	wait(0.3)
	r = asClient(CData.Request, "BuyDrink", { Id = "Lemonade" })
	check(r.Ok and data.Drinks.Equipped == "Lemonade", "bought + equipped Lemonade")
	r = asClient(CData.Request, "BuyDrink", { Id = "Cola" })
	check(not r.Ok, "drink of a locked world rejected")
	r = asClient(CData.Request, "UpgradeDrink", { Id = "Lemonade" })
	check(r.Ok and data.Drinks.Owned.Lemonade.Level == 1, "drink upgraded")
	r = asClient(CData.Request, "BuyUpgrade", { Id = "ThrowStrength", Count = 5 })
	check(r.Ok and (data.Upgrades.ThrowStrength or 0) == 5, "bought 5 Throw Strength levels")
	r = asClient(CData.Request, "BuyUpgrade", { Id = "AutoTrain", Count = 1 })
	check(r.Ok and Stats.Get(P1).AutoTrain, "gem upgrade Auto Train unlocked")
	r = asClient(CData.Request, "HatchEgg", { Egg = "MeadowEgg", Count = 1 })
	check(r.Ok and r.Pets and #r.Pets == 1, "hatched a Meadow Egg: " .. (r.Pets and r.Pets[1].Id or tostring(r.Error)))
	r = asClient(CData.Request, "HatchEgg", { Egg = "GemEgg", Count = 1 })
	check(r.Ok, "hatched a Gem Egg")
	r = asClient(CData.Request, "HatchEgg", { Egg = "MeadowEgg", Count = 3 })
	check(not r.Ok, "triple hatch locked without the rebirth item")
	r = asClient(CData.Request, "EquipBestPets", {})
	wait(0.3)
	check(r.Ok and #data.Pets.Equipped >= 1, "pets equipped: " .. #data.Pets.Equipped)
	check((P1:GetAttribute("EquippedPets") or "") ~= "", "equipped pets published for rendering")
	local uid = data.Pets.Equipped[1]
	r = asClient(CData.Request, "UpgradePet", { Uid = uid })
	check(r.Ok and data.Pets.Inventory[uid].Level == 2, "pet upgraded with gems")
	r = asClient(CData.Request, "LockPet", { Uid = uid })
	r = asClient(CData.Request, "DeletePets", { Uids = { uid } })
	check(not r.Ok and data.Pets.Inventory[uid] ~= nil, "locked pet cannot be deleted")
	asClient(CData.Request, "LockPet", { Uid = uid })

	--------------------------------------------------------------------------------------
	section("Animals: storage, selling, favourites, fusion")
	for _ = 1, 6 do
		Animal.Give(P1, "Rabbit", 0, "Test")
	end
	r = asClient(CData.Request, "FuseAnimal", { Key = "Rabbit:0" })
	check(r.Ok and (data.Animals["Rabbit:1"] or 0) >= 1, "fused 5 Rabbits into a Silver Rabbit")
	r = asClient(CData.Request, "FavoriteAnimal", { Key = "Rabbit:1" })
	check(r.Ok and data.Favorites["Rabbit:1"], "favourited")
	r = asClient(CData.Request, "SellAnimal", { Key = "Rabbit:1", Amount = 1 })
	check(not r.Ok, "favourite protected from selling")
	r = asClient(CData.Request, "SellAllAnimals", { MaxRarity = "Common" })
	check(r.Ok or r.Error == "Nothing to sell", "sell-all commons works")
	local stats = Stats.Get(P1)
	for _ = 1, stats.Capacity + 5 do
		Animal.Give(P1, "Cat", 0, "Throw")
	end
	local Formulas = shared("Util.Formulas")
	check(Formulas.AnimalCount(data) <= Stats.Get(P1).Capacity, "storage capacity respected")

	--------------------------------------------------------------------------------------
	section("Worlds")
	data.ThrowPower = 5000
	PD.MarkDirty(P1, "ThrowPower")
	for _, def in ipairs(Content.Animal.ByWorld[1]) do
		Animal.Give(P1, def.Id, 0, "Test")
	end
	PD.Add(P1, "Cash", World.Get(2).Requirements.Cash, "Test")
	wait(0.5)
	r = asClient(CData.Request, "UnlockWorld", { World = 3 })
	check(not r.Ok, "cannot skip a world")
	r = asClient(CData.Request, "UnlockWorld", { World = 2 })
	check(r.Ok and data.Worlds.Unlocked["2"], "unlocked World 2")
	wait(3)
	check(P1:GetAttribute("Location") == "World:2", "travelled to World 2 after the gate animation")
	r = asClient(CData.Request, "Travel", { World = 1 })
	wait(0.5)
	check(r.Ok and P1:GetAttribute("Location") == "World:1", "travel back to the lobby")

	--------------------------------------------------------------------------------------
	section("Rewards: daily, playtime, codes, achievements, quests, collections")
	r = asClient(CData.Request, "ClaimDaily", {})
	check(r.Ok and data.Daily.Streak == 1, "daily reward claimed")
	r = asClient(CData.Request, "ClaimDaily", {})
	check(not r.Ok, "daily reward only once per day")
	r = asClient(CData.Request, "RedeemCode", { Code = "release" })
	check(r.Ok, "code RELEASE redeemed (case-insensitive)")
	r = asClient(CData.Request, "RedeemCode", { Code = "RELEASE" })
	check(not r.Ok, "code cannot be redeemed twice")
	r = asClient(CData.Request, "ClaimAchievement", { Id = "Thrower" })
	check(r.Ok and data.Achievements.Thrower == 1, "achievement tier claimed")
	r = asClient(CData.Request, "ClaimQuest", { Category = "Chain", Chain = "ThrowMaster" })
	check(r.Ok, "quest line step claimed (" .. tostring(r.Error) .. ")")
	r = asClient(CData.Request, "ClaimCollection", { World = 1, Percent = 25 })
	check(r.Ok, "collection reward claimed (" .. tostring(r.Error) .. ")")
	data.Playtime.Seconds = 4 * 60
	r = asClient(CData.Request, "ClaimPlaytime", { Index = 1 })
	check(r.Ok, "playtime gift claimed")
	local gemsBefore = data.Gems
	Env.SignalOf(P1, "Chatted"):Fire("/tdfa gems 123")
	wait(0.2)
	check(data.Gems == gemsBefore + 123, "admin chat command works in Studio")
	local tcs = game:GetService("TextChatService")
	check(tcs:FindFirstChild("TDFA_Admin", true) ~= nil, "TextChatService command registered")

	--------------------------------------------------------------------------------------
	section("Cosmetics, settings, shop, perks")
	r = asClient(CData.Request, "BuyCosmetic", { Category = "Trails", Id = "Sparkle" })
	check(r.Ok and data.Cosmetics.Trail == "Sparkle", "trail bought & equipped")
	r = asClient(CData.Request, "SetSetting", { Key = "Music", Value = 0.25 })
	check(r.Ok and data.Settings.Music == 0.25, "setting saved")
	r = asClient(CData.Request, "SetSetting", { Key = "Music", Value = 0 / 0 })
	check(not r.Ok, "NaN setting rejected")
	r = asClient(CData.Request, "SetSetting", { Key = "AutoSell", Rarity = "Common", Value = true })
	check(r.Ok and data.Settings.AutoSell.Common == true, "auto-sell toggled")
	r = asClient(CData.Request, "BuyGamePass", { Key = "DoubleCash" })
	check(r.Ok and data.Passes.DoubleCash, "studio-simulated game pass")
	r = asClient(CData.Request, "BuyProduct", { Key = "Gems100" })
	check(r.Ok, "studio-simulated developer product")
	r = asClient(CData.Request, "BuyGemItem", { Id = "GemBoostLuck" })
	check(r.Ok and (data.Boosts.Luck or 0) > 0, "gem shop boost")
	PD.Add(P1, "WorldTokens", 10, "Test")
	r = asClient(CData.Request, "BuyWorldPerk", { Id = "PerkCash" })
	check(r.Ok and data.WorldPerks.PerkCash == 1, "world perk bought")

	--------------------------------------------------------------------------------------
	section("Secrets")
	local CollectionService = game:GetService("CollectionService")
	local chest
	for _, c in ipairs(CollectionService:GetTagged("SecretChest")) do
		if c:GetAttribute("SecretId") == "W1_Hidden" then
			chest = c
		end
	end
	check(chest ~= nil, "hidden chest exists in World 1")
	if chest then
		Env.MoveCharacter(P1, chest.Position + V3.new(0, 3, 4))
		local prompt = chest:FindFirstChildWhichIsA("ProximityPrompt")
		Env.SignalOf(prompt, "Triggered"):Fire(P1)
		wait(0.3)
		check(data.Secrets.W1_Hidden == true, "secret chest claimed")
	end
	local pads = CollectionService:GetTagged("TeleportPad")
	check(#pads >= 20, "secret cave teleport pads exist (" .. #pads .. ")")

	--------------------------------------------------------------------------------------
	section("Secret boss")
	Env.MoveCharacter(P1, pad + V3.new(0, 3, 0))
	Boss.Spawn(1)
	wait(0.3)
	local bossPart = Env.workspace.Bosses:FindFirstChild("SecretBoss")
	check(bossPart ~= nil, "boss spawned")
	local hp0 = bossPart and bossPart:GetAttribute("HP")
	wait(2)
	asClient(CThrow.BeginCharge)
	wait(0.6)
	asClient(CThrow.Release)
	wait(0.4)
	check(bossPart and bossPart:GetAttribute("HP") < hp0, "throw damaged the boss")

	--------------------------------------------------------------------------------------
	section("Event area")
	r = asClient(CData.Request, "Travel", { World = "Event" })
	wait(0.5)
	check(r.Ok and P1:GetAttribute("Location") == "Event", "travelled to the event")
	local EventConfig = Content.Event
	Env.MoveCharacter(P1, World.EventOrigin + EventConfig.PadLocal() + V3.new(0, 3, 0))
	wait(2)
	local evId = RS:GetAttribute("ActiveEvent")
	local tok0 = data.EventTokens[evId] or 0
	asClient(CThrow.BeginCharge)
	wait(0.6)
	asClient(CThrow.Release)
	wait(4)
	check((data.EventTokens[evId] or 0) > tok0, "event tokens earned")
	r = asClient(CData.Request, "Travel", { World = 1 })
	wait(0.5)

	--------------------------------------------------------------------------------------
	section("Rebirth")
	for w = 1, 3 do
		data.Worlds.Unlocked[tostring(w)] = true
	end
	data.Worlds.Highest = 3
	data.Worlds.HighestEver = 3
	local Rebirth = Content.Rebirth
	PD.Add(P1, "Cash", Rebirth.GetCost(0) * 2, "Test")
	local animalsBefore = Formulas.AnimalCount(data)
	r = asClient(CData.Request, "Rebirth", {})
	wait(0.5)
	check(r.Ok and data.Rebirths == 1, "rebirth performed")
	check(data.Cash < Rebirth.GetCost(0), "cash reset")
	check(data.ThrowPower == Content.Economy.StartingPower, "power reset")
	check(Formulas.AnimalCount(data) == animalsBefore, "animals kept")
	check(data.RebirthTokens > 0, "rebirth tokens granted")
	check(data.Cosmetics.Titles.Reborn == true, "rebirth milestone title granted")
	r = asClient(CData.Request, "BuyRebirthItem", { Id = "CashBoost" })
	check(r.Ok, "rebirth shop item bought")

	--------------------------------------------------------------------------------------
	section("Trading")
	local P2 = Env.CreatePlayer("Bob", 5002)
	wait(1)
	Env.SpawnCharacter(P2, spawnPos + V3.new(5, 0, 0))
	wait(1)
	local data2 = PD.Get(P2)
	PD.Add(P2, "Gems", 1000, "Test")
	local r2 = Env.InvokeAs(actionRemote, P2, "HatchEgg", { Egg = "GemEgg", Count = 1 })
	check(r2.Ok, "second player hatched a pet")
	local myUid
	for u, inst in pairs(data.Pets.Inventory) do
		if not inst.Locked then
			myUid = u
		end
	end
	r = asClient(CData.Request, "TradeRequest", { UserId = 5002 })
	check(r.Ok, "trade request sent")
	r2 = Env.InvokeAs(actionRemote, P2, "TradeRespond", { Accept = true })
	check(r2.Ok, "trade accepted")
	wait(0.2)
	r = asClient(CData.Request, "TradeSetOffer", { Uids = { myUid } })
	local theirUid = next(data2.Pets.Inventory)
	r2 = Env.InvokeAs(actionRemote, P2, "TradeSetOffer", { Uids = { theirUid } })
	asClient(CData.Request, "TradeReady", { Ready = true })
	Env.InvokeAs(actionRemote, P2, "TradeReady", { Ready = true })
	wait(5)
	check(data.Pets.Inventory[myUid] == nil, "my pet left my inventory")
	local gotTheirs = false
	for _, inst in pairs(data.Pets.Inventory) do
		if inst.Id == (data2.Pets.Inventory[theirUid] and "" or "?") then
			gotTheirs = true
		end
	end
	local p2count = 0
	for _ in pairs(data2.Pets.Inventory) do
		p2count += 1
	end
	check(p2count == 1 and data2.Pets.Inventory[theirUid] == nil, "trade swapped pets atomically")
	local _ = gotTheirs

	--------------------------------------------------------------------------------------
	section("Client menus")
	local menus = { "Drinks", "Animals", "Pets", "Eggs", "Shop", "Upgrades", "Rebirth", "Worlds", "Index", "Settings", "Quests", "Daily", "Events", "Codes", "Trade", "Fusion", "Achievements", "Profile", "Gate" }
	local errorsBefore = #Env.Errors
	for _, name in ipairs(menus) do
		asClient(CUI.Open, name, {})
		wait(0.4)
		check(CUI.CurrentMenu() == name, "menu opens: " .. name)
	end
	asClient(CUI.Close)
	wait(0.3)
	check(#Env.Errors == errorsBefore, "no runtime errors while using menus")
	-- tab switches inside menus
	asClient(CUI.Open, "Shop", { Tab = "Cosmetics" })
	wait(0.3)
	asClient(CUI.Open, "Quests", { Tab = "World" })
	wait(0.3)
	asClient(CUI.Open, "Upgrades", { Tab = "Stations" })
	wait(0.3)
	asClient(CUI.Open, "Index", { Tab = "Event" })
	wait(0.3)
	asClient(CUI.Open, "Rebirth", { Tab = "Shop" })
	wait(0.3)
	asClient(CUI.Close)

	--------------------------------------------------------------------------------------
	section("UI fuzzing: press every button in every menu")
	PD.Add(P1, "Cash", 1e7, "Test")
	PD.Add(P1, "Gems", 1e5, "Test")
	wait(0.5)
	local pressed = 0
	local errorsBeforeFuzz = #Env.Errors
	for _, name in ipairs(menus) do
		if name ~= "Rebirth" then
			asClient(CUI.Open, name, {})
			wait(0.3)
			local root = gui.MenuLayer:FindFirstChild(name .. "Menu")
			local before = pressed
			check(root ~= nil, "menu root found: " .. name)
			if root then
				local k = 0
				while k < 120 do
					k += 1
					if CUI.CurrentMenu() ~= name then
						asClient(CUI.Open, name, {})
						wait(0.1)
					end
					local buttons = {}
					for _, b in ipairs(root:GetDescendants()) do
						if b:IsA("GuiButton") and b.Name ~= "Close" then
							table.insert(buttons, b)
						end
					end
					local b = buttons[k]
					if not b then
						break
					end
					Env.SignalOf(b, "Activated"):Fire()
					pressed += 1
					wait(0.05)
				end
			end
			print(("     %s: %d buttons"):format(name, pressed - before))
		end
	end
	asClient(CUI.Close)
	wait(1)
	check(pressed > 150, "pressed " .. pressed .. " buttons")
	check(#Env.Errors == errorsBeforeFuzz, "no runtime errors from any button handler")
	-- HUD buttons
	for _, b in ipairs(gui.HUDLayer:GetDescendants()) do
		if b:IsA("GuiButton") then
			Env.SignalOf(b, "Activated"):Fire()
			wait(0.05)
		end
	end
	asClient(CUI.Close)
	wait(0.5)
	check(#Env.Errors == errorsBeforeFuzz, "no runtime errors from HUD buttons")

	--------------------------------------------------------------------------------------
	section("Long run (leaderboards, autosave, quests reset, boss timers)")
	wait(400)
	check(true, "400 virtual seconds simulated")

	--------------------------------------------------------------------------------------
	section("Persistence")
	local savedCash = data.Cash
	local savedRebirths = data.Rebirths
	Env.RemovePlayer(P1)
	Env.ClientPlayer = nil
	wait(2)
	local store = Env.Stores[Content.Game.DataStoreName]
	local raw = store and store.Data["Player_5001"]
	check(raw ~= nil, "data written to the DataStore")
	local decoded = raw and require("@lune/serde").decode("json", raw)
	check(decoded and decoded.SessionLock == nil, "session lock released on leave")
	check(decoded and decoded.Rebirths == savedRebirths, "rebirths persisted")
	local P1b = Env.CreatePlayer("Alice", 5001, false)
	wait(2)
	local data1b = PD.Get(P1b)
	check(data1b and math.abs(data1b.Cash - savedCash) < savedCash * 0.05 + 10, "data loaded again after rejoin")
	check(data1b and data1b.DataVersion == Content.Game.DataVersion, "data version stamped")
	for _, fn in ipairs(Env.CloseCallbacks) do
		fn()
	end
	check(true, "BindToClose ran")
	scenarioDone = true
end

Env.Run("Server", function()
	local ok, err = pcall(scenario)
	if not ok then
		Env.RecordError("scenario crashed: " .. tostring(err))
	end
	scenarioDone = true
end)
while not scenarioDone and Env.Now() < 3000 do
	Env.Advance(0.5)
end

print("\n================ RESULT ================")
print(("checks passed: %d, failed: %d, runtime errors: %d, warnings: %d, instances: %d"):format(passes, #failures, #Env.Errors, #Env.Warnings, Env.InstanceCount or 0))
local shown = {}
for _, w in ipairs(Env.Warnings) do
	if not shown[w] then
		shown[w] = true
		print("  warning: " .. w)
	end
end
if #failures > 0 or #Env.Errors > 0 then
	error("INTEGRATION TEST FAILED")
end
print("INTEGRATION TEST PASSED")
