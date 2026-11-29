--!nonstrict
-- TrainingConfig: training stations of every world.
-- Each world has 4 stations; gains scale with the power needed for the next world.
--   Type   PullUp | Dumbbell | Weights | Power | Cosmic  (model + animation)

local WorldConfig = require(script.Parent.WorldConfig)

local TrainingConfig = {}

TrainingConfig.MaxStationLevel = 5
TrainingConfig.LevelBonus = 0.25 -- +25% gain per station level

local GAIN_FACTORS = { 1, 2.2, 4.5, 8 }
local REQ_FACTORS = { 0, 0.12, 0.3, 0.55 }
local UPGRADE_FACTORS = { 0.006, 0.015, 0.035, 0.07 } -- station upgrade base cost (x next world cash)

local NAMES = {
	{ "Oak Pull-up Bar", "Stone Dumbbells", "Log Weight Bench", "Power Stump" },
	{ "Palm Pull-up Bar", "Coconut Dumbbells", "Driftwood Press", "Tiki Power Totem" },
	{ "Vine Pull-up Bar", "Ruin Stone Dumbbells", "Temple Weight Machine", "Jungle Power Idol" },
	{ "Icicle Pull-up Bar", "Frozen Dumbbells", "Glacier Weight Machine", "Frost Power Crystal" },
	{ "Candy Cane Bar", "Gumdrop Dumbbells", "Chocolate Weight Machine", "Sugar Power Machine" },
	{ "Obelisk Pull-up Bar", "Golden Dumbbells", "Pharaoh Weight Machine", "Sun Power Machine" },
	{ "Obsidian Pull-up Bar", "Magma Dumbbells", "Lava Weight Machine", "Inferno Power Machine" },
	{ "Laser Pull-up Bar", "Plasma Dumbbells", "Hydraulic Weight Machine", "Quantum Power Machine" },
	{ "Meteor Pull-up Bar", "Planet Dumbbells", "Gravity Weight Machine", "Cosmic Training Device" },
	{ "Golden Pull-up Bar", "Halo Dumbbells", "Celestial Weight Machine", "Divine Training Device" },
}
local TYPES = { "PullUp", "Dumbbell", "Weights", "Power" }

local function nice(x: number): number
	if x < 10 then
		return math.max(1, math.floor(x + 0.5))
	end
	local mag = 10 ^ (math.floor(math.log10(x)) - 1)
	return math.floor(x / mag + 0.5) * mag
end

TrainingConfig.Stations = {} -- [worldId] = { station, ... }
TrainingConfig.ById = {}

for w, world in ipairs(WorldConfig.Worlds) do
	local list = {}
	for s = 1, 4 do
		local gain, req
		if w == 1 then
			gain = ({ 1, 2, 3, 5 })[s]
			req = ({ 0, 120, 300, 550 })[s]
		else
			gain = nice(world.NextPower * GAIN_FACTORS[s] / 5000)
			req = nice(math.max(world.Requirements.Power, world.NextPower * REQ_FACTORS[s]))
			if s == 1 then
				req = 0
			end
		end
		local stype = TYPES[s]
		if s == 4 and w >= 9 then
			stype = "Cosmic"
		end
		local station = {
			Id = string.format("W%d_S%d", w, s),
			World = w,
			Index = s,
			Name = NAMES[w][s],
			Type = stype,
			Gain = gain,
			RequiredPower = req,
			UpgradeBaseCost = math.max(100, nice(world.NextCash * UPGRADE_FACTORS[s])),
		}
		list[s] = station
		TrainingConfig.ById[station.Id] = station
	end
	TrainingConfig.Stations[w] = list
end

function TrainingConfig.Get(id: string)
	return TrainingConfig.ById[id]
end

function TrainingConfig.GetUpgradeCost(station, level: number): number
	return nice(station.UpgradeBaseCost * (3 ^ level))
end

-- local offset of station s inside a world hub (left side of the hub)
function TrainingConfig.LocalPosition(world, s: number): Vector3
	local half = world.HubHalf
	local startZ = world.IsLobby and (-half + 70) or (-half + 40)
	return Vector3.new(-half + 34, 0, startZ + (s - 1) * 36)
end

return TrainingConfig
