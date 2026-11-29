--!nonstrict
-- SecretService: secret chests (one-time rewards), hidden passages (teleport pads into
-- secret caves) and the "found a secret" flow. Chests and pads are built by WorldBuilder
-- and tagged with attributes; this service wires their ProximityPrompts.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Net = require(Shared.Net)

local Secrets = Content.Reward.Secrets

local SecretService = {}
local S

local function claim(player: Player, chest)
	local data = S.PlayerData.Get(player)
	local id = chest:GetAttribute("SecretId")
	local secret = id and Secrets[id]
	if not data or not secret then
		return
	end
	if not S.AntiExploit.IsNear(player, chest.Position, 20) then
		return
	end
	if data.Secrets[id] then
		S.Notify.Toast(player, "You already opened this chest.", "Info", "🗝️")
		return
	end
	if not S.World.IsUnlocked(data, secret.World) then
		return
	end
	data.Secrets[id] = true
	data.Stats.SecretsFound += 1
	S.PlayerData.MarkDirty(player, "Secrets")
	S.PlayerData.MarkDirty(player, "Stats")
	local lines = S.Reward.Grant(player, secret.Rewards, "Secret")
	S.Notify.Popup(player, "🗝️ SECRET FOUND: " .. secret.Name, lines, "🗝️")
	Net.Get("Fx"):FireClient(player, { Type = "Secret", Position = chest.Position })
	S.Quest.Progress(player, "Secret", data.Stats.SecretsFound)
	S.Notify.Announce(player.DisplayName .. " discovered a secret in " .. Content.World.Get(secret.World).Name .. "!", Color3.fromRGB(200, 120, 255), "🗝️")
end

local function teleport(player: Player, pad)
	local target = pad:GetAttribute("TeleportTo")
	if typeof(target) ~= "Vector3" then
		return
	end
	if not S.AntiExploit.IsNear(player, pad.Position, 20) then
		return
	end
	local worldId = pad:GetAttribute("World")
	local data = S.PlayerData.Get(player)
	if worldId and data and not S.World.IsUnlocked(data, worldId) then
		return
	end
	S.World.Teleport(player, CFrame.new(target + Vector3.new(0, 4, 0)))
	Net.Get("Fx"):FireClient(player, { Type = "Teleport" })
end

local function wire(instance, kind: string)
	local prompt = instance:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not prompt then
		return
	end
	prompt.Triggered:Connect(function(player)
		if kind == "Chest" then
			claim(player, instance)
		else
			teleport(player, instance)
		end
	end)
end

function SecretService.Init(registry)
	S = registry
end

function SecretService.Start()
	for _, c in ipairs(CollectionService:GetTagged("SecretChest")) do
		wire(c, "Chest")
	end
	CollectionService:GetInstanceAddedSignal("SecretChest"):Connect(function(c)
		wire(c, "Chest")
	end)
	for _, p in ipairs(CollectionService:GetTagged("TeleportPad")) do
		wire(p, "Pad")
	end
	CollectionService:GetInstanceAddedSignal("TeleportPad"):Connect(function(p)
		wire(p, "Pad")
	end)
end

return SecretService
