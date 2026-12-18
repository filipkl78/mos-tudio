--[[
	SoundController
	Explorer: StarterPlayer > StarterPlayerScripts > Controllers > SoundController

	Odtwarzanie dźwięków interfejsu i efektów (2D) na podstawie SoundConfig.
	Szanuje ustawienie gracza "SoundEffects".
]]

local SoundService = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local SoundConfig = require(Shared.Config.SoundConfig)

local ClientData = require(script.Parent.ClientData)

local SoundController = {}

local MIN_INTERVAL = 0.045 -- ten sam dźwięk nie częściej niż co 45 ms

local templates: { [string]: Sound } = {}
local lastPlayed: { [string]: number } = {}
local folder: Folder? = nil

local function playOnce(template: Sound, speed: number, volume: number)
	local sound = template:Clone()
	sound.PlaybackSpeed = math.max(speed, 0.05)
	sound.Volume = volume
	sound.Parent = folder
	sound:Play()
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	task.delay(6, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

function SoundController.Init()
	local soundFolder = Instance.new("Folder")
	soundFolder.Name = "CoinEggPetSounds"
	soundFolder.Parent = SoundService
	folder = soundFolder
	for name, definition in SoundConfig.Sounds do
		local sound = Instance.new("Sound")
		sound.Name = name
		sound.SoundId = definition.Id
		sound.Volume = definition.Volume
		sound.Parent = soundFolder
		templates[name] = sound
	end
end

function SoundController.Play(name: string, volumeScale: number?)
	if not ClientData.Settings.SoundEffects then
		return
	end
	local definition = SoundConfig.Sounds[name]
	local template = templates[name]
	if not definition or not template then
		return
	end
	local now = os.clock()
	if lastPlayed[name] and now - lastPlayed[name] < MIN_INTERVAL then
		return
	end
	lastPlayed[name] = now

	local volume = definition.Volume * (volumeScale or 1)
	local notes = definition.Notes
	if notes then
		task.spawn(function()
			for _, note in notes do
				playOnce(template, note, volume)
				task.wait(definition.NoteDelay or 0.08)
			end
		end)
		return
	end
	local speed = definition.Speed or 1
	if definition.Variation then
		speed += (math.random() * 2 - 1) * definition.Variation
	end
	playOnce(template, speed, volume)
end

return SoundController
