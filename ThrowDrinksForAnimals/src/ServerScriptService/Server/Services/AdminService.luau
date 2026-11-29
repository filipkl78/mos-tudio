--!nonstrict
-- AdminService: test commands for admins (GameConfig.Admins) and for anyone in Studio.
--   /tdfa cash <n> | gems <n> | power <n> | tokens <n> | world <n> | boss | event <Id>
--   /tdfa rebirths <n> | animal <Id> [tier] | reset

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)

local AdminService = {}
local S

local function isAdmin(player: Player): boolean
	return RunService:IsStudio() or table.find(Content.Game.Admins, player.UserId) ~= nil
end

local function run(player: Player, msg: string)
	local args = string.split(msg, " ")
	if args[1] ~= "/tdfa" then
		return
	end
	if not isAdmin(player) then
		return
	end
	local data = S.PlayerData.Get(player)
	if not data then
		return
	end
	local cmd, a, b = args[2], args[3], args[4]
	local n = tonumber(a)
	if cmd == "cash" and n then
		S.PlayerData.Add(player, "Cash", n, "Admin")
	elseif cmd == "gems" and n then
		S.PlayerData.Add(player, "Gems", n, "Admin")
	elseif cmd == "tokens" and n then
		S.PlayerData.Add(player, "RebirthTokens", n, "Admin")
		S.PlayerData.Add(player, "WorldTokens", n, "Admin")
	elseif cmd == "power" and n then
		data.ThrowPower = n
		S.PlayerData.MarkDirty(player, "ThrowPower")
	elseif cmd == "rebirths" and n then
		data.Rebirths = math.floor(n)
		S.PlayerData.MarkDirty(player, "Rebirths")
		S.Stats.Invalidate(player)
	elseif cmd == "world" and n then
		for w = 1, math.clamp(n, 1, Content.World.Count) do
			data.Worlds.Unlocked[tostring(w)] = true
		end
		data.Worlds.Highest = math.max(data.Worlds.Highest, n)
		data.Worlds.HighestEver = math.max(data.Worlds.HighestEver, n)
		S.PlayerData.MarkDirty(player, "Worlds")
		S.World.Travel(player, math.clamp(n, 1, Content.World.Count))
	elseif cmd == "boss" then
		S.Boss.Spawn(S.World.CurrentWorldId(player))
	elseif cmd == "event" and a then
		ReplicatedStorage:SetAttribute("ForceEvent", a)
	elseif cmd == "animal" and a then
		S.Animal.Give(player, a, tonumber(b) or 0, "Admin")
	elseif cmd == "reset" then
		S.Notify.Toast(player, "Rejoin to reset is not supported; data kept.", "Info")
		return
	else
		S.Notify.Toast(player, "Commands: cash gems power tokens rebirths world boss event animal", "Info", "🛠️")
		return
	end
	S.Notify.Toast(player, "Admin: " .. msg, "Success", "🛠️")
end

function AdminService.Init(registry)
	S = registry
end

function AdminService.Start()
	local function hook(p)
		p.Chatted:Connect(function(msg)
			pcall(run, p, msg)
		end)
	end
	Players.PlayerAdded:Connect(hook)
	for _, p in ipairs(Players:GetPlayers()) do
		hook(p)
	end
end

return AdminService
