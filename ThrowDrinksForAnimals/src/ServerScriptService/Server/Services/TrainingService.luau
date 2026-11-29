--!nonstrict
-- TrainingService: training stations. A player starts a session at a station (proximity
-- prompt or action), then every rep (manual click or server-side Auto Train) grants
-- Throw Power. All checks (distance, requirement, rep interval) are done on the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Formulas = require(Shared.Util.Formulas)
local Format = require(Shared.Util.Format)
local Net = require(Shared.Net)

local Training = Content.Training
local World = Content.World
local Economy = Content.Economy

local TrainingService = {}
local S
local sessions = {} -- [player] = { Station, Position, LastRep, Reps }

function TrainingService.StationPosition(station): Vector3
	local world = World.Get(station.World)
	return world.Origin + Training.LocalPosition(world, station.Index)
end

function TrainingService.StopSession(player: Player)
	if sessions[player] then
		sessions[player] = nil
		player:SetAttribute("TrainingStation", nil)
	end
end

function TrainingService.StartSession(player: Player, stationId: string)
	local data = S.PlayerData.Get(player)
	local station = Training.Get(stationId)
	if not data or not station then
		return false, "Unknown station"
	end
	if not S.World.IsUnlocked(data, station.World) then
		return false, "World locked"
	end
	if data.ThrowPower < station.RequiredPower then
		return false, ("Requires %s Throw Power"):format(Format.Number(station.RequiredPower))
	end
	local pos = TrainingService.StationPosition(station)
	if not S.AntiExploit.IsNear(player, pos, Economy.StationUseRadius + 6, true) then
		return false, "Get closer to the station"
	end
	sessions[player] = { Station = station, Position = pos, LastRep = 0, Reps = 0 }
	player:SetAttribute("TrainingStation", station.Id)
	return true
end

local function doRep(player: Player, session, auto)
	local data = S.PlayerData.Get(player)
	if not data then
		return false
	end
	local stats = S.Stats.Get(player)
	local now = os.clock()
	if now - session.LastRep < stats.RepInterval * (auto and 1 or 0.85) then
		return false
	end
	if not S.AntiExploit.IsNear(player, session.Position, Economy.StationUseRadius + 8, true) then
		TrainingService.StopSession(player)
		return false
	end
	session.LastRep = now
	session.Reps += 1
	local level = data.StationLevels[session.Station.Id] or 0
	local gain = Formulas.TrainingGain(session.Station, level, stats)
	data.ThrowPower += gain
	data.Stats.TotalReps += 1
	S.PlayerData.MarkDirty(player, "ThrowPower")
	if session.Reps % 5 == 0 then
		S.PlayerData.MarkDirty(player, "Stats")
	end
	S.Quest.Progress(player, "Train", 1)
	S.Quest.Progress(player, "Power", data.ThrowPower)
	S.Pet.AddXP(player, 0.25)
	return true, gain
end

local function onRep(player: Player)
	if not S.AntiExploit.Allow(player, "TrainRep", 8, 10) then
		return
	end
	local session = sessions[player]
	if session then
		doRep(player, session, false)
	end
end

------------------------------------------------------------------------------------------
-- Actions
------------------------------------------------------------------------------------------
local function startAction(player, payload)
	local id = S.AntiExploit.String(payload.Station, 16)
	if not id then
		return { Ok = false, Error = "Invalid station" }
	end
	local ok, err = TrainingService.StartSession(player, id)
	return { Ok = ok, Error = err }
end

local function stopAction(player)
	TrainingService.StopSession(player)
	return { Ok = true }
end

local function upgradeStation(player, payload)
	local data = S.PlayerData.Get(player)
	local id = S.AntiExploit.String(payload.Station, 16)
	local station = id and Training.Get(id)
	if not station then
		return { Ok = false, Error = "Invalid station" }
	end
	if not S.World.IsUnlocked(data, station.World) then
		return { Ok = false, Error = "World locked" }
	end
	local level = data.StationLevels[id] or 0
	if level >= Training.MaxStationLevel then
		return { Ok = false, Error = "Max level" }
	end
	local cost = Training.GetUpgradeCost(station, level)
	if not S.PlayerData.Spend(player, "Cash", cost) then
		return { Ok = false, Error = "Not enough cash" }
	end
	data.StationLevels[id] = level + 1
	S.PlayerData.MarkDirty(player, "StationLevels")
	return { Ok = true, Level = level + 1 }
end

function TrainingService.ResetForRebirth(player: Player)
	local data = S.PlayerData.Get(player)
	data.StationLevels = {}
	S.PlayerData.MarkDirty(player, "StationLevels")
	TrainingService.StopSession(player)
end

function TrainingService.Init(registry)
	S = registry
	S.Action.Register("StartTraining", startAction, { Rate = 2, Burst = 4 })
	S.Action.Register("StopTraining", stopAction, { Rate = 2, Burst = 4 })
	S.Action.Register("UpgradeStation", upgradeStation, { Rate = 4, Burst = 6 })
end

function TrainingService.Start()
	Net.Get("TrainRep").OnServerEvent:Connect(onRep)
	Players.PlayerRemoving:Connect(function(p)
		sessions[p] = nil
	end)
	-- Auto Train: the server performs reps for players that unlocked it
	task.spawn(function()
		while true do
			task.wait(0.1)
			for player, session in pairs(sessions) do
				local data = S.PlayerData.Get(player)
				if data and data.Settings.AutoTrain then
					local stats = S.Stats.Get(player)
					if stats and stats.AutoTrain then
						doRep(player, session, true)
					end
				end
			end
		end
	end)
end

return TrainingService
