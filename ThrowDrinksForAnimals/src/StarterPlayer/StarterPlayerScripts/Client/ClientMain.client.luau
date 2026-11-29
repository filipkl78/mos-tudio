--!nonstrict
-- ClientMain: boots every client controller with a shared registry `C`.
-- All modules are required first (so they can reference each other), then initialised,
-- then started.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
ReplicatedStorage:WaitForChild("Shared")
ReplicatedStorage:WaitForChild("Remotes")

local Controllers = script.Parent:WaitForChild("Controllers")

local C = {}
local ORDER = {
	{ "Data", "DataController" },
	{ "Audio", "AudioController" },
	{ "Effects", "EffectsController" },
	{ "Anim", "CharacterAnimController" },
	{ "Animals", "AnimalVisualController" },
	{ "Pets", "PetController" },
	{ "Throw", "ThrowController" },
	{ "Training", "TrainingController" },
	{ "World", "WorldController" },
	{ "UI", "UIController" },
}

for _, entry in ipairs(ORDER) do
	C[entry[1]] = require(Controllers:WaitForChild(entry[2]))
end
for _, entry in ipairs(ORDER) do
	local ctrl = C[entry[1]]
	if ctrl.Init then
		local ok, err = pcall(ctrl.Init, C)
		if not ok then
			warn("[Client] " .. entry[2] .. ".Init failed: " .. tostring(err))
		end
	end
end
for _, entry in ipairs(ORDER) do
	local ctrl = C[entry[1]]
	if ctrl.Start then
		local ok, err = pcall(ctrl.Start)
		if not ok then
			warn("[Client] " .. entry[2] .. ".Start failed: " .. tostring(err))
		end
	end
end
