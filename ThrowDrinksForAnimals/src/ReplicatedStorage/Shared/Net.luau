--!nonstrict
-- Net: the complete list of remotes. The server creates them; clients wait for them.
-- Deliberately few remotes: most requests go through the "Action" RemoteFunction router
-- (validated + rate limited per action on the server).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Net = {}

Net.Events = {
	"ThrowCharge", -- C->S  player started charging (server starts timing the meter)
	"ThrowRelease", -- C->S  { Meter = number, Auto = bool }
	"ThrowResult", -- S->C  result of your throw (distance, animals, rewards...)
	"ThrowVisual", -- S->C  someone else's throw, for spectating
	"TrainRep", -- C->S  one training rep at the current station
	"DataSync", -- S->C  full or partial player data replication
	"Notify", -- S->C  toast / announcement / popup
	"Fx", -- S->C  server-driven effects (rebirth, gate open, boss, fusion...)
}

Net.Functions = {
	"Action", -- C->S  generic validated request router: (actionName, payload) -> result
}

local folder

function Net.Init()
	assert(RunService:IsServer(), "Net.Init is server only")
	folder = ReplicatedStorage:FindFirstChild("Remotes") or Instance.new("Folder")
	folder.Name = "Remotes"
	for _, name in ipairs(Net.Events) do
		if not folder:FindFirstChild(name) then
			local r = Instance.new("RemoteEvent")
			r.Name = name
			r.Parent = folder
		end
	end
	for _, name in ipairs(Net.Functions) do
		if not folder:FindFirstChild(name) then
			local r = Instance.new("RemoteFunction")
			r.Name = name
			r.Parent = folder
		end
	end
	folder.Parent = ReplicatedStorage
end

function Net.Get(name: string)
	if not folder then
		folder = ReplicatedStorage:WaitForChild("Remotes")
	end
	return folder:WaitForChild(name)
end

return Net
