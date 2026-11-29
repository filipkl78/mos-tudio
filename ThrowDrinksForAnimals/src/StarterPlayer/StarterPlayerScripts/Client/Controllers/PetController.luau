--!nonstrict
-- PetController: renders the equipped pets of every nearby player (from the replicated
-- "EquippedPets" attribute) following their owner in a formation, walking or hovering.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local ModelFactory = require(Shared.Visual.ModelFactory)
local Animator = require(Shared.Visual.Animator)

local Pet = Content.Pet
local Rarity = Content.Rarity

local PetController = {}
local C
local owners = {} -- [player] = { Key, Pets = { {Rig, Pos, Facing, Flying} } }
local folder
local local_player = Players.LocalPlayer
local RENDER_DISTANCE = 160
local FLYING = { Bird = true, Fish = true, Blob = true, Dragon = true }

local function clear(player)
	local o = owners[player]
	if o then
		for _, p in ipairs(o.Pets) do
			p.Rig.Model:Destroy()
		end
	end
	owners[player] = nil
end

local function rebuild(player: Player)
	local key = player:GetAttribute("EquippedPets") or ""
	local o = owners[player]
	if o and o.Key == key then
		return
	end
	clear(player)
	o = { Key = key, Pets = {} }
	owners[player] = o
	if key == "" then
		return
	end
	local low = C.Effects.LowGraphics()
	for entry in string.gmatch(key, "[^,]+") do
		local id, tier = string.match(entry, "^(.+):(%d)$")
		local def = id and Pet.Get(id)
		if def then
			local rig = ModelFactory.BuildPet(def, tonumber(tier) or 0, { NoFx = low or player ~= local_player, RarityColor = Rarity.Color(def.Rarity) })
			rig.Model.Parent = folder
			table.insert(o.Pets, { Rig = rig, Pos = nil, Facing = 0, Flying = FLYING[def.M.T] == true })
		end
	end
end

local function slotOffset(i: number, n: number): Vector3
	-- arc behind the owner, second row if many pets
	local row = i > 4 and 1 or 0
	local inRow = row == 0 and math.min(n, 4) or (n - 4)
	local idx = row == 0 and i or (i - 4)
	local spread = math.rad(110)
	local a = inRow > 1 and (-spread / 2 + spread * (idx - 1) / (inRow - 1)) or 0
	local r = 6 + row * 4.5
	return Vector3.new(math.sin(a) * r, 0, math.cos(a) * r)
end

local function update(dt: number)
	local now = os.clock()
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position or Vector3.zero
	for player, o in pairs(owners) do
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if not hrp or not player.Parent then
			for _, p in ipairs(o.Pets) do
				p.Rig.Model.Parent = nil
			end
		else
			local far = player ~= local_player and (hrp.Position - camPos).Magnitude > RENDER_DISTANCE
			local groundY = hrp.Position.Y - (hum and (hum.HipHeight + hrp.Size.Y / 2) or 3)
			local ownerCF = CFrame.new(hrp.Position) * CFrame.Angles(0, select(2, hrp.CFrame:ToOrientation()), 0)
			local moving = hrp.AssemblyLinearVelocity.Magnitude > 3
			for i, p in ipairs(o.Pets) do
				if far then
					p.Rig.Model.Parent = nil
				else
					p.Rig.Model.Parent = folder
					local target = (ownerCF * CFrame.new(slotOffset(i, #o.Pets))).Position
					target = Vector3.new(target.X, groundY, target.Z)
					if p.Flying then
						target += Vector3.new(0, 2.5 + math.sin(now * 2 + i) * 0.6, 0)
					end
					if not p.Pos or (p.Pos - target).Magnitude > 60 then
						p.Pos = target
					end
					local delta = target - p.Pos
					p.Pos += delta * math.min(1, dt * 7)
					local flat = delta * Vector3.new(1, 0, 1)
					if flat.Magnitude > 0.3 then
						p.Facing = math.atan2(-flat.X, -flat.Z)
					else
						local _, yaw = hrp.CFrame:ToOrientation()
						p.Facing = yaw
					end
					local state = (moving or flat.Magnitude > 1.2) and "Walk" or "Idle"
					Animator.Pose(p.Rig, CFrame.new(p.Pos) * CFrame.Angles(0, p.Facing, 0), state, now, 1.3)
				end
			end
		end
	end
end

local function hook(player: Player)
	player:GetAttributeChangedSignal("EquippedPets"):Connect(function()
		rebuild(player)
	end)
	rebuild(player)
end

function PetController.Init(registry)
	C = registry
	folder = workspace:FindFirstChild("ClientPets") or Instance.new("Folder")
	folder.Name = "ClientPets"
	folder.Parent = workspace
end

function PetController.Start()
	for _, p in ipairs(Players:GetPlayers()) do
		hook(p)
	end
	Players.PlayerAdded:Connect(hook)
	Players.PlayerRemoving:Connect(clear)
	RunService.Heartbeat:Connect(function(dt)
		update(math.min(dt, 0.1))
	end)
end

return PetController
