-- move_arenas.lua: run LAST, in Studio EDIT mode. Moves the finished workspace.Arenas model to where the lanes belong
-- in your place and remembers the move (Arenas.Origin attribute), so ArenaZones / ArenaLighting still know which arena
-- the camera is in. build_arenas.lua and dress_arenas.lua work in the arenas' own coordinates: to rebuild or re-dress,
-- run this with TARGET = nil first (back to where they were built), rebuild, then move them again.
-- TARGET = the floor centre of the first lane's start; the lanes run along TARGET's +Z axis (opposite its LookVector).
local TARGET = nil                       -- e.g. CFrame.new(0, 10, 300) * CFrame.Angles(0, math.rad(90), 0); nil = back home

local A = workspace:FindFirstChild("Arenas")
assert(A and A:IsA("Model"), "workspace.Arenas (a Model) not found: run build_arenas.lua first")
local home = A:GetAttribute("Home") or CFrame.new(0, -24, 62)   -- lane start where the arenas were built
local origin = A:GetAttribute("Origin") or CFrame.new()          -- built space -> world, as it is now
local dest = TARGET or home
local newOrigin = dest * home:Inverse()
A:PivotTo(newOrigin * origin:Inverse() * A:GetPivot())          -- works wherever the model's pivot is
A:SetAttribute("Home", home)
A:SetAttribute("Origin", newOrigin)
return ("Arenas moved: lane start now at %s"):format(tostring(dest.Position))
