--!nonstrict
-- DataController: client replica of the player's data (read-only mirror of the server),
-- change signals, cached stats (same Formulas as the server, for display only) and the
-- request wrapper for the server Action router.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)
local Signal = require(Shared.Util.Signal)
local Formulas = require(Shared.Util.Formulas)

local DataController = {}
DataController.Data = nil
DataController.Changed = Signal.new() -- (key)
DataController.Ready = Signal.new()
DataController.IsReady = false

local C
local serverOffset = 0
local statsCache, statsAt, statsDirty = nil, 0, true
local actionRemote

function DataController.ServerNow(): number
	return os.time() + serverOffset
end

function DataController.Get()
	return DataController.Data
end

function DataController.WaitForData()
	while not DataController.IsReady do
		task.wait(0.1)
	end
	return DataController.Data
end

function DataController.Stats()
	local data = DataController.Data
	if not data then
		return nil
	end
	if statsDirty or os.clock() - statsAt > 2 or not statsCache then
		statsCache = Formulas.GetStats(data, DataController.ServerNow())
		statsCache.Income = Formulas.Income(data, statsCache)
		statsAt = os.clock()
		statsDirty = false
	end
	return statsCache
end

function DataController.Income(): number
	local s = DataController.Stats()
	return s and s.Income or 0
end

-- Invokes a server action. Shows an error toast unless opts.Silent.
function DataController.Request(action: string, payload, opts)
	local ok, result = pcall(function()
		return actionRemote:InvokeServer(action, payload)
	end)
	if not ok or type(result) ~= "table" then
		result = { Ok = false, Error = "Connection problem, try again" }
	end
	if not result.Ok and result.Error and not (opts and opts.Silent) and C.UI then
		C.UI.Toast(result.Error, "Error", "⚠️")
		if C.Audio then
			C.Audio.Play("Error")
		end
	end
	return result
end

local function onSync(msg)
	if type(msg) ~= "table" or type(msg.Data) ~= "table" then
		return
	end
	if msg.ServerTime then
		serverOffset = msg.ServerTime - os.time()
	end
	if msg.Full then
		DataController.Data = msg.Data
		statsDirty = true
		if not DataController.IsReady then
			DataController.IsReady = true
			DataController.Ready:Fire(DataController.Data)
		end
		DataController.Changed:Fire("*")
		return
	end
	local data = DataController.Data
	if not data then
		return
	end
	for key, value in pairs(msg.Data) do
		data[key] = value
		statsDirty = true
		DataController.Changed:Fire(key)
	end
end

function DataController.Init(registry)
	C = registry
	actionRemote = Net.Get("Action")
	Net.Get("DataSync").OnClientEvent:Connect(onSync)
end

function DataController.Start() end

return DataController
