--[[
	ClientMain
	Explorer: StarterPlayer > StarterPlayerScripts > ClientMain (LocalScript)

	Punkt startowy klienta: pobiera stan gracza z serwera (GetData) i uruchamia kontrolery
	w ustalonej kolejności. Kontrolery leżą w folderze Controllers obok tego skryptu.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Remotes = require(Shared.Modules.Remotes)

local Controllers = script.Parent:WaitForChild("Controllers")
local ClientData = require(Controllers:WaitForChild("ClientData"))
local UIUtil = require(Controllers:WaitForChild("UIUtil"))
local SoundController = require(Controllers:WaitForChild("SoundController"))
local NotificationController = require(Controllers:WaitForChild("NotificationController"))
local HUDController = require(Controllers:WaitForChild("HUDController"))
local InventoryController = require(Controllers:WaitForChild("InventoryController"))
local SettingsController = require(Controllers:WaitForChild("SettingsController"))
local HatchController = require(Controllers:WaitForChild("HatchController"))
local EggController = require(Controllers:WaitForChild("EggController"))
local CoinController = require(Controllers:WaitForChild("CoinController"))
local PetFollowController = require(Controllers:WaitForChild("PetFollowController"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local mainUI = playerGui:WaitForChild("MainUI")
local hatchUI = playerGui:WaitForChild("HatchUI")

UIUtil.Init()
UIUtil.RegisterScaledGui(mainUI)
UIUtil.RegisterScaledGui(hatchUI)
SoundController.Init()

-- Pobranie danych (serwer może czekać na zwolnienie blokady sesji z innego serwera).
local snapshot = nil
for attempt = 1, 6 do
	local ok, result = pcall(function()
		return Remotes.Function("GetData"):InvokeServer()
	end)
	if ok and type(result) == "table" then
		snapshot = result
		break
	end
	task.wait(1.5 * attempt)
end

if not snapshot then
	warn("[CoinEggPetSystem] Could not load player data from the server")
	return
end

ClientData.Init(snapshot)

local function start(name: string, controller: { Init: () -> () })
	local ok, err = pcall(controller.Init)
	if not ok then
		warn(`[CoinEggPetSystem] {name} failed to start: {err}`)
	end
end

start("NotificationController", NotificationController)
start("HUDController", HUDController)
start("InventoryController", InventoryController)
start("SettingsController", SettingsController)
start("HatchController", HatchController)
start("EggController", EggController)
start("CoinController", CoinController)
start("PetFollowController", PetFollowController)

if not ClientData.CanSave then
	NotificationController.Toast("DataStore unavailable - progress will NOT be saved (Studio: enable API Services).", "Warning", 7)
end
