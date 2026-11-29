--!nonstrict
-- ActionService: the single validated entry point for client requests.
-- Services register handlers:  Action.Register("BuyDrink", fn, { Rate = 4, Burst = 6 })
-- Client calls:  Action:InvokeServer("BuyDrink", { Id = "Lemonade" })
-- Every call is rate limited, payload-type checked, pcall protected and requires
-- the player's data to be loaded.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)

local ActionService = {}
local S
local handlers = {}

function ActionService.Register(name: string, fn, opts)
	assert(handlers[name] == nil, "duplicate action " .. name)
	opts = opts or {}
	handlers[name] = { Fn = fn, Rate = opts.Rate or 5, Burst = opts.Burst or 8, NoData = opts.NoData }
end

local function handle(player: Player, name, payload)
	if type(name) ~= "string" or #name > 40 then
		S.AntiExploit.Flag(player, "bad action name", 5)
		return { Ok = false, Error = "Invalid request" }
	end
	local h = handlers[name]
	if not h then
		S.AntiExploit.Flag(player, "unknown action " .. name, 3)
		return { Ok = false, Error = "Unknown action" }
	end
	if payload ~= nil and type(payload) ~= "table" then
		S.AntiExploit.Flag(player, "bad payload type for " .. name, 5)
		return { Ok = false, Error = "Invalid request" }
	end
	if not S.AntiExploit.Allow(player, "A_" .. name, h.Rate, h.Burst) then
		S.AntiExploit.Flag(player, "rate limit " .. name, 1)
		return { Ok = false, Error = "Slow down!" }
	end
	if not h.NoData and not S.PlayerData.Get(player) then
		return { Ok = false, Error = "Your data is still loading..." }
	end
	local ok, result = pcall(h.Fn, player, payload or {})
	if not ok then
		warn(("[Action] %s failed for %s: %s"):format(name, player.Name, tostring(result)))
		return { Ok = false, Error = "Something went wrong" }
	end
	if type(result) ~= "table" then
		result = { Ok = result ~= false }
	end
	if result.Ok == nil then
		result.Ok = true
	end
	return result
end

function ActionService.Init(registry)
	S = registry
end

function ActionService.Start()
	local remote = Net.Get("Action")
	remote.OnServerInvoke = handle
end

return ActionService
