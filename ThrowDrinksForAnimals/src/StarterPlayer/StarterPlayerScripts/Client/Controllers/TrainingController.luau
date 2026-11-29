--!nonstrict
-- TrainingController: client side of training stations. Shows the training panel while a
-- session is active, sends reps (server validates everything), and shows power popups
-- for manual and Auto Train reps.

local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Formulas = require(Shared.Util.Formulas)
local Format = require(Shared.Util.Format)
local Net = require(Shared.Net)

local Training = Content.Training

local TrainingController = {}
local C
local player = Players.LocalPlayer
local repRemote
local lastRep = 0
local lastPower = nil
local station = nil

function TrainingController.Station()
	return station
end

function TrainingController.Rep()
	if not station then
		return
	end
	local stats = C.Data.Stats()
	local interval = stats and stats.RepInterval or Content.Economy.RepInterval
	if os.clock() - lastRep < interval then
		return
	end
	lastRep = os.clock()
	repRemote:FireServer()
	C.Audio.Play("Train", { Pitch = 0.9 + math.random() * 0.2 })
	C.UI.HUD.TrainPulse()
end

function TrainingController.Leave()
	C.Data.Request("StopTraining", {}, { Silent = true })
end

local function onStationChanged()
	local id = player:GetAttribute("TrainingStation")
	station = id and Training.Get(id) or nil
	C.UI.HUD.SetTraining(station)
	if station then
		C.UI.Tutorial("Train")
	end
end

local function onPowerChanged()
	local data = C.Data.Get()
	if not data then
		return
	end
	local p = data.ThrowPower
	if lastPower and p > lastPower and station then
		local char = player.Character
		local head = char and char:FindFirstChild("Head")
		if head then
			C.Effects.FloatText(head.Position + Vector3.new(math.random(-2, 2), 2, math.random(-2, 2)), "+" .. Format.Number(p - lastPower) .. " 💪", Color3.fromRGB(255, 220, 90), 180, 0.9)
		end
	end
	lastPower = p
end

-- predicted gain per rep for the training panel
function TrainingController.GainPerRep(): number
	local data = C.Data.Get()
	local stats = C.Data.Stats()
	if not station or not data or not stats then
		return 0
	end
	return Formulas.TrainingGain(station, data.StationLevels[station.Id] or 0, stats)
end

function TrainingController.Init(registry)
	C = registry
	repRemote = Net.Get("TrainRep")
end

function TrainingController.Start()
	player:GetAttributeChangedSignal("TrainingStation"):Connect(onStationChanged)
	C.Data.Changed:Connect(function(key)
		if key == "ThrowPower" or key == "*" then
			onPowerChanged()
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if not station then
			return
		end
		if input.KeyCode == Enum.KeyCode.F or input.KeyCode == Enum.KeyCode.ButtonR2 then
			TrainingController.Rep()
		elseif input.UserInputType == Enum.UserInputType.MouseButton1 and not processed and not C.UI.IsMenuOpen() then
			TrainingController.Rep()
		end
	end)
	-- walking away ends the session (the server also checks this)
	task.spawn(function()
		while true do
			task.wait(0.5)
			if station then
				local char = player.Character
				local hrp = char and char:FindFirstChild("HumanoidRootPart")
				local world = Content.World.Get(station.World)
				local pos = world.Origin + Training.LocalPosition(world, station.Index)
				if hrp and ((hrp.Position - pos) * Vector3.new(1, 0, 1)).Magnitude > Content.Economy.StationUseRadius + 10 then
					TrainingController.Leave()
				end
			end
		end
	end)
end

return TrainingController
