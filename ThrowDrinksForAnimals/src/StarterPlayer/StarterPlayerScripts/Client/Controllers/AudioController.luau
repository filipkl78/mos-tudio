--!nonstrict
-- AudioController: sound groups (Music / SFX / Ambient) with volume settings, sound
-- effects, a procedural music sequencer with a unique melody per world, and ambient
-- sound layers. Real music tracks can be configured in AudioConfig.MusicTracks.

local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)

local Audio = Content.Audio

local AudioController = {}
local C
local groups = {}
local templates = {}
local musicToken = 0
local ambientToken = 0
local currentTheme = nil
local trackSound = nil
local pools = {}

local function group(name: string, volume: number)
	local g = SoundService:FindFirstChild("TDFA_" .. name) or Instance.new("SoundGroup")
	g.Name = "TDFA_" .. name
	g.Volume = volume
	g.Parent = SoundService
	groups[name] = g
	return g
end

local function template(name: string)
	local t = templates[name]
	if t then
		return t
	end
	local cfg = Audio.Sounds[name]
	if not cfg then
		return nil
	end
	t = Instance.new("Sound")
	t.Name = name
	t.SoundId = cfg.Id
	t.Volume = cfg.Volume or 0.5
	t.PlaybackSpeed = cfg.Pitch or 1
	t.SoundGroup = groups.SFX
	templates[name] = t
	return t
end

-- opts: { Pitch = mult, Volume = mult, Position = Vector3, Parent = Instance }
function AudioController.Play(name: string, opts)
	local t = template(name)
	if not t then
		return nil
	end
	local s = t:Clone()
	if opts then
		if opts.Pitch then
			s.PlaybackSpeed *= opts.Pitch
		end
		if opts.Volume then
			s.Volume *= opts.Volume
		end
	end
	if opts and opts.Position then
		local holder = Instance.new("Part")
		holder.Anchored = true
		holder.CanCollide = false
		holder.CanQuery = false
		holder.CanTouch = false
		holder.Transparency = 1
		holder.Size = Vector3.new(0.2, 0.2, 0.2)
		holder.CFrame = CFrame.new(opts.Position)
		holder.Parent = workspace
		s.RollOffMaxDistance = 400
		s.RollOffMinDistance = 30
		s.Parent = holder
		Debris:AddItem(holder, 6)
	else
		s.Parent = (opts and opts.Parent) or SoundService
		Debris:AddItem(s, 6)
	end
	s:Play()
	return s
end

function AudioController.ApplySettings(settings)
	if not settings then
		return
	end
	groups.Music.Volume = (settings.Music or 0.5) * 0.9
	groups.SFX.Volume = settings.SFX or 0.8
	groups.Ambient.Volume = (settings.Ambient or 0.5) * 0.8
end

------------------------------------------------------------------------------------------
-- Procedural music
------------------------------------------------------------------------------------------
local function voicePool(voiceName: string)
	local pool = pools[voiceName]
	if pool then
		return pool
	end
	local v = Audio.Voices[voiceName] or Audio.Voices.Bell
	pool = { Index = 0, Sounds = {}, Base = v.Base, Volume = v.Volume }
	for i = 1, 6 do
		local s = Instance.new("Sound")
		s.Name = "Voice_" .. voiceName .. i
		s.SoundId = v.Id
		s.Volume = v.Volume
		s.SoundGroup = groups.Music
		s.Parent = SoundService
		pool.Sounds[i] = s
	end
	pools[voiceName] = pool
	return pool
end

local function playNote(voiceName: string, semitone: number, velocity)
	local pool = voicePool(voiceName)
	pool.Index = pool.Index % #pool.Sounds + 1
	local s = pool.Sounds[pool.Index]
	s.PlaybackSpeed = pool.Base * 2 ^ (semitone / 12)
	s.Volume = pool.Volume * (velocity or 1)
	s.TimePosition = 0
	s:Play()
end

local function hashString(s: string): number
	local h = 7
	for i = 1, #s do
		h = (h * 31 + string.byte(s, i)) % 2147483647
	end
	return h
end

-- builds a 4-bar song (16 steps per bar) from the theme's scale
local function compose(key: string, music)
	local rng = Random.new(hashString(key))
	local scale = music.Scale
	local n = #scale
	local function note(deg: number, octave: number): number
		local d = deg % n
		local o = math.floor(deg / n)
		return music.Root + scale[d + 1] + 12 * (o + octave)
	end
	local progression = { 0, math.min(4, n - 1), math.min(5, n - 1) % n, math.min(3, n - 1) }
	local song = {}
	local deg = rng:NextInteger(0, n - 1)
	for bar = 1, 4 do
		local chord = progression[bar]
		for step = 0, 15 do
			local events = {}
			if step == 0 or step == 8 then
				table.insert(events, { "Bass", note(chord, -1), 1 })
			end
			if step == 4 or step == 12 then
				table.insert(events, { music.Voice, note(chord + 2, 0), 0.55 })
			end
			if step % 2 == 0 and rng:NextNumber() < 0.62 then
				deg = math.clamp(deg + rng:NextInteger(-2, 2), 0, n * 2 - 1)
				if step == 0 then
					deg = chord + n
				end
				table.insert(events, { music.Voice, note(deg, 0), 0.9 })
			end
			song[(bar - 1) * 16 + step + 1] = events
		end
	end
	return song
end

function AudioController.SetTheme(key: string, music, ambientName)
	if currentTheme == key then
		return
	end
	currentTheme = key
	musicToken += 1
	local token = musicToken
	if trackSound then
		trackSound:Destroy()
		trackSound = nil
	end
	local trackId = Audio.MusicTracks[key]
	if trackId and trackId ~= "" then
		trackSound = Instance.new("Sound")
		trackSound.SoundId = trackId
		trackSound.Looped = true
		trackSound.Volume = 0.5
		trackSound.SoundGroup = groups.Music
		trackSound.Parent = SoundService
		trackSound:Play()
	elseif music then
		task.spawn(function()
			local song = compose(key, music)
			local stepTime = 60 / (music.Tempo or 110) / 4
			while musicToken == token do
				for i = 1, #song do
					if musicToken ~= token then
						return
					end
					for _, ev in ipairs(song[i]) do
						playNote(ev[1], ev[2], ev[3])
					end
					task.wait(stepTime)
				end
				task.wait(stepTime * 4)
			end
		end)
	end
	-- ambient layer
	ambientToken += 1
	local aToken = ambientToken
	local layers = ambientName and Audio.Ambients[ambientName]
	if layers then
		for _, layer in ipairs(layers) do
			task.spawn(function()
				local rng = Random.new()
				while ambientToken == aToken do
					task.wait(rng:NextNumber(layer.Every[1], layer.Every[2]))
					if ambientToken ~= aToken then
						return
					end
					for _ = 1, layer.Burst or 1 do
						local s = Instance.new("Sound")
						s.SoundId = layer.Id
						s.Volume = layer.Volume
						s.PlaybackSpeed = rng:NextNumber(layer.Pitch[1], layer.Pitch[2])
						s.SoundGroup = groups.Ambient
						s.Parent = SoundService
						s:Play()
						Debris:AddItem(s, 4)
						task.wait(rng:NextNumber(0.08, 0.25))
					end
				end
			end)
		end
	end
end

function AudioController.Init(registry)
	C = registry
	group("Music", 0.45)
	group("SFX", 0.8)
	group("Ambient", 0.4)
end

function AudioController.Start()
	C.UI.Lib.ClickSound = function()
		AudioController.Play("UIClick")
	end
	C.Data.Ready:Connect(function(data)
		AudioController.ApplySettings(data.Settings)
	end)
	C.Data.Changed:Connect(function(key)
		if key == "Settings" or key == "*" then
			local data = C.Data.Get()
			AudioController.ApplySettings(data and data.Settings)
		end
	end)
end

return AudioController
