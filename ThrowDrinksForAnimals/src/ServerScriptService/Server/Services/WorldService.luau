--!nonstrict
-- WorldService: world unlocking (power + cash + species goal), travel between worlds,
-- spawning, and the player's current location.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Formulas = require(Shared.Util.Formulas)
local Format = require(Shared.Util.Format)
local Net = require(Shared.Net)

local World = Content.World

local WorldService = {}
local S
local fxRemote

function WorldService.IsUnlocked(data, worldId: number): boolean
	return data.Worlds.Unlocked[tostring(worldId)] == true
end

-- streams the target area in and moves the character
function WorldService.Teleport(player: Player, cf: CFrame)
	local char = player.Character
	if not char or not char.PrimaryPart then
		return
	end
	pcall(function()
		player:RequestStreamAroundAsync(cf.Position, 6)
	end)
	char:PivotTo(cf)
end

function WorldService.SetLocation(player: Player, location: string)
	player:SetAttribute("Location", location)
end

function WorldService.GetLocation(player: Player): string
	return tostring(player:GetAttribute("Location") or "World:1")
end

function WorldService.CurrentWorldId(player: Player)
	local loc = WorldService.GetLocation(player)
	return tonumber(string.match(loc, "^World:(%d+)$"))
end

function WorldService.Travel(player: Player, worldId: number, silent)
	local data = S.PlayerData.Get(player)
	local world = World.Get(worldId)
	if not data or not world then
		return false, "Unknown world"
	end
	if not WorldService.IsUnlocked(data, worldId) then
		return false, "World is locked"
	end
	S.Training.StopSession(player)
	data.Worlds.Current = worldId
	S.PlayerData.MarkDirty(player, "Worlds")
	WorldService.SetLocation(player, "World:" .. worldId)
	player:SetAttribute("World", worldId)
	WorldService.Teleport(player, World.SpawnCFrame(world))
	if not silent then
		fxRemote:FireClient(player, { Type = "Travel", World = worldId })
	end
	return true
end

-- throw context: where the player is allowed to throw from right now
function WorldService.GetThrowContext(player: Player)
	local loc = WorldService.GetLocation(player)
	if loc == "Event" then
		return S.Event.GetThrowContext(player)
	end
	local worldId = WorldService.CurrentWorldId(player)
	local world = worldId and World.Get(worldId)
	if not world then
		return nil
	end
	local pad = World.HubPosition(world, "ThrowPad")
	local pos = S.AntiExploit.RootPosition(player)
	if not pos or math.abs(pos.Y - pad.Y) > 40 then
		return nil
	end
	if not S.AntiExploit.IsNear(player, pad, World.ThrowPadRadius, true) then
		return nil
	end
	return {
		Kind = "World",
		WorldId = world.Id,
		World = world,
		Origin = pad + Vector3.new(0, 4, 0),
		ZoneStarts = nil,
		ZoneForDistance = function(d)
			return World.ZoneForDistance(world, d)
		end,
		ZoneValueMult = function(z)
			return world.Zones[z].ValueMult
		end,
		ZoneName = function(z)
			return world.Zones[z].Name
		end,
		FieldPosition = function(d, lateral)
			return World.FieldPosition(world, d, lateral)
		end,
		FieldWidth = World.FieldWidth,
	}
end

------------------------------------------------------------------------------------------
-- Actions
------------------------------------------------------------------------------------------
local function unlock(player, payload)
	local data = S.PlayerData.Get(player)
	local id = S.AntiExploit.Integer(payload.World, 2, World.Count)
	if not id then
		return { Ok = false, Error = "Invalid world" }
	end
	if WorldService.IsUnlocked(data, id) then
		return { Ok = false, Error = "Already unlocked" }
	end
	local ok, reasons = Formulas.CanUnlockWorld(data, id)
	if not ok then
		return { Ok = false, Error = reasons[1] or "Requirements not met" }
	end
	local world = World.Get(id)
	if not S.PlayerData.Spend(player, "Cash", world.Requirements.Cash) then
		return { Ok = false, Error = "Not enough cash" }
	end
	data.Worlds.Unlocked[tostring(id)] = true
	data.Worlds.Highest = math.max(data.Worlds.Highest, id)
	local firstTime = id > data.Worlds.HighestEver
	data.Worlds.HighestEver = math.max(data.Worlds.HighestEver, id)
	S.PlayerData.MarkDirty(player, "Worlds")
	S.Stats.Invalidate(player)
	S.Quest.Progress(player, "UnlockWorld", 1)
	S.Quest.Progress(player, "WorldReached", id)
	fxRemote:FireClient(player, { Type = "GateOpen", World = id })
	if firstTime then
		S.Notify.Announce(("%s unlocked %s!"):format(player.DisplayName, world.Name), Color3.fromRGB(120, 220, 255), "🌍")
	end
	task.delay(2.2, function()
		if player.Parent then
			WorldService.Travel(player, id)
		end
	end)
	return { Ok = true }
end

local function travel(player, payload)
	local target = payload.World
	if target == "Event" then
		return S.Event.Travel(player)
	end
	local id = S.AntiExploit.Integer(target, 1, World.Count)
	if not id then
		return { Ok = false, Error = "Invalid world" }
	end
	local ok, err = WorldService.Travel(player, id)
	return { Ok = ok, Error = err }
end

function WorldService.Init(registry)
	S = registry
	S.Action.Register("UnlockWorld", unlock, { Rate = 1, Burst = 3 })
	S.Action.Register("Travel", travel, { Rate = 0.5, Burst = 2 })
end

function WorldService.Start()
	fxRemote = Net.Get("Fx")
	local function onCharacter(player, char)
		local data = S.PlayerData.WaitFor(player, 30)
		if not data or not char.Parent then
			return
		end
		char:WaitForChild("HumanoidRootPart", 10)
		task.wait(0.1)
		local loc = WorldService.GetLocation(player)
		if loc == "Event" and S.Event.GetActive() then
			S.Event.Travel(player)
			return
		end
		local id = data.Worlds.Current
		if not WorldService.IsUnlocked(data, id) then
			id = 1
		end
		WorldService.Travel(player, id, true)
	end
	Players.PlayerAdded:Connect(function(player)
		player.CharacterAdded:Connect(function(char)
			onCharacter(player, char)
		end)
	end)
	for _, p in ipairs(Players:GetPlayers()) do
		p.CharacterAdded:Connect(function(char)
			onCharacter(p, char)
		end)
		if p.Character then
			task.spawn(onCharacter, p, p.Character)
		end
	end
end

WorldService.Format = Format
return WorldService
