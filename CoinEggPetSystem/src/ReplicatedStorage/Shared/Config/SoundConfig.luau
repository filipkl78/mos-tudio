--!strict
--[[
	SoundConfig
	Explorer: ReplicatedStorage > Shared > Config > SoundConfig

	Domyślnie używane są dźwięki wbudowane w klienta Roblox (rbxasset://sounds/...),
	które działają zawsze, bez uploadu i bez uprawnień do audio.
	Aby użyć dźwięków z Creator Store, podmień Id na "rbxassetid://<ID>".

	Speed     - PlaybackSpeed (wysokość dźwięku)
	Variation - losowe odchylenie Speed (+/-), żeby powtarzane dźwięki nie brzmiały identycznie
	Notes     - lista Speed odtwarzanych po kolei (arpeggio / fanfara)
	NoteDelay - odstęp między nutami (s)
]]

export type SoundDefinition = {
	Id: string,
	Volume: number,
	Speed: number?,
	Variation: number?,
	Notes: { number }?,
	NoteDelay: number?,
}

local SoundConfig = {}

local TICK = "rbxasset://sounds/volume_slider.ogg"
local BOUNCE = "rbxasset://sounds/action_jump.mp3"
local TAP = "rbxasset://sounds/action_footsteps_plastic.mp3"
local POP = "rbxasset://sounds/impact_explosion_03.mp3"
local THUD = "rbxasset://sounds/action_jump_land.mp3"

SoundConfig.Sounds = {
	Click = { Id = TICK, Volume = 0.45, Speed = 1.15 },
	Hover = { Id = TICK, Volume = 0.12, Speed = 1.6 },
	Open = { Id = BOUNCE, Volume = 0.22, Speed = 1.55 },
	Close = { Id = BOUNCE, Volume = 0.18, Speed = 1.25 },
	Error = { Id = TICK, Volume = 0.6, Notes = { 0.62, 0.5 }, NoteDelay = 0.08 },
	Success = { Id = TICK, Volume = 0.45, Notes = { 1.2, 1.6 }, NoteDelay = 0.07 },
	CoinPickup = { Id = TICK, Volume = 0.4, Speed = 1.9, Variation = 0.12 },
	CoinBig = { Id = TICK, Volume = 0.5, Notes = { 1.5, 1.9, 2.4 }, NoteDelay = 0.05 },
	EggShake = { Id = TAP, Volume = 0.7, Speed = 1.3, Variation = 0.12 },
	EggCrack = { Id = POP, Volume = 0.22, Speed = 1.9 },
	EggLand = { Id = THUD, Volume = 0.5, Speed = 1.2 },
	Reveal = { Id = BOUNCE, Volume = 0.55, Speed = 1.15 },
	RareReveal = { Id = TICK, Volume = 0.6, Notes = { 1, 1.26, 1.5, 2, 2.52 }, NoteDelay = 0.075 },
	Deleted = { Id = THUD, Volume = 0.35, Speed = 0.8 },
	Announcement = { Id = TICK, Volume = 0.45, Notes = { 1.5, 2, 1.5, 2 }, NoteDelay = 0.06 },
	Equip = { Id = BOUNCE, Volume = 0.3, Speed = 1.8 },
	Delete = { Id = POP, Volume = 0.15, Speed = 2.2 },
} :: { [string]: SoundDefinition }

return SoundConfig
