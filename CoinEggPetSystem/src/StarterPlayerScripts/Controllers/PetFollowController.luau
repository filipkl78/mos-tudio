--[[
	PetFollowController
	Explorer: StarterPlayer > StarterPlayerScripts > Controllers > PetFollowController

	Renderuje założone pety WSZYSTKICH graczy (atrybut gracza "EquippedPets" ustawiany przez serwer).
	Modele istnieją tylko po stronie klienta (Workspace > ClientPets), więc ruch jest płynny
	i nie obciąża sieci. Pety ustawiają się w rzędach za graczem, podskakują przy chodzeniu,
	unoszą się w miejscu, a latające pety szybują wyżej. Pozycja Y wyznaczana raycastem do podłoża.
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local PetConfig = require(Shared.Config.PetConfig)
local RarityConfig = require(Shared.Config.RarityConfig)
local GameConfig = require(Shared.Config.GameConfig)
local ModelUtil = require(Shared.Modules.ModelUtil)
local Theme = require(Shared.Modules.Theme)

local ClientData = require(script.Parent.ClientData)

local PetAssets = ReplicatedStorage:WaitForChild("Assets"):WaitForChild("Pets")

local PetFollowController = {}

local PETS = GameConfig.Pets
local SPAWN_TIME = 0.35
local RAY_INTERVAL = 0.1
local TELEPORT_DISTANCE = 70

type PetVisual = {
	Uid: string,
	PetId: string,
	Model: Model,
	Root: BasePart,
	BaseScale: number,
	Flying: boolean,
	Position: Vector3,
	Look: Vector3,
	GroundY: number,
	LastRay: number,
	Phase: number,
	SpawnTime: number,
	Grown: boolean,
	RainbowParts: { BasePart },
}

type Tracked = {
	Player: Player,
	Folder: Folder,
	Pets: { [string]: PetVisual },
	Order: { string },
	Hidden: boolean,
	Connection: RBXScriptConnection?,
}

local localPlayer = Players.LocalPlayer
local tracked: { [Player]: Tracked } = {}
local petsFolder: Folder
local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
local lastFilterUpdate = 0

local function easeOutBack(x: number): number
	local c1 = 1.70158
	local c3 = c1 + 1
	return 1 + c3 * (x - 1) ^ 3 + c1 * (x - 1) ^ 2
end

local function parseEquipped(value: any): { { u: string, p: string } }
	if type(value) ~= "string" or value == "" then
		return {}
	end
	local ok, decoded = pcall(function()
		return HttpService:JSONDecode(value)
	end)
	if not ok or type(decoded) ~= "table" then
		return {}
	end
	local list = {}
	for _, entry in decoded do
		if type(entry) == "table" and type(entry.u) == "string" and PetConfig.IsValid(entry.p) then
			table.insert(list, { u = entry.u, p = entry.p })
		end
	end
	return list
end

local function getRoot(player: Player): BasePart?
	local character = player.Character
	local root = character and character:FindFirstChild("HumanoidRootPart")
	return if root and root:IsA("BasePart") then root else nil
end

local function createPet(entry: Tracked, uid: string, petId: string): PetVisual?
	local definition = PetConfig.Get(petId)
	if not definition then
		return nil
	end
	local template = PetAssets:FindFirstChild(definition.Model)
	if not template or not template:IsA("Model") then
		warn(`[PetFollowController] Pet model "{definition.Model}" not found`)
		return nil
	end
	local model = template:Clone()
	model.Name = uid
	local rarity = RarityConfig.Get(definition.Rarity)
	if rarity and rarity.Scale ~= 1 then
		ModelUtil.Scale(model, rarity.Scale)
	end
	local root = ModelUtil.PrepareVisual(model, true)
	if not root then
		model:Destroy()
		return nil
	end
	local rainbowParts: { BasePart } = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") and descendant:GetAttribute("Rainbow") then
			table.insert(rainbowParts, descendant)
		end
	end
	local playerRoot = getRoot(entry.Player)
	local start = if playerRoot then playerRoot.Position else Vector3.zero
	model:PivotTo(CFrame.new(start))
	model.Parent = entry.Folder
	return {
		Uid = uid,
		PetId = petId,
		Model = model,
		Root = root,
		BaseScale = model:GetScale(),
		Flying = definition.Flying,
		Position = start,
		Look = Vector3.new(0, 0, -1),
		GroundY = start.Y - 3,
		LastRay = 0,
		Phase = math.random() * math.pi * 2,
		SpawnTime = os.clock(),
		Grown = false,
		RainbowParts = rainbowParts,
	}
end

local function syncPlayer(player: Player)
	local entry = tracked[player]
	if not entry then
		return
	end
	local list = parseEquipped(player:GetAttribute("EquippedPets"))
	if player ~= localPlayer and not ClientData.Settings.ShowOtherPets then
		list = {}
	end

	local wanted: { [string]: string } = {}
	local order: { string } = {}
	for _, item in list do
		wanted[item.u] = item.p
		table.insert(order, item.u)
	end
	for uid, pet in entry.Pets do
		if wanted[uid] ~= pet.PetId then
			pet.Model:Destroy()
			entry.Pets[uid] = nil
		end
	end
	local finalOrder: { string } = {}
	for _, uid in order do
		if not entry.Pets[uid] then
			local pet = createPet(entry, uid, wanted[uid])
			if pet then
				entry.Pets[uid] = pet
			end
		end
		if entry.Pets[uid] then
			table.insert(finalOrder, uid)
		end
	end
	entry.Order = finalOrder
end

local function trackPlayer(player: Player)
	if tracked[player] then
		return
	end
	local folder = Instance.new("Folder")
	folder.Name = tostring(player.UserId)
	folder.Parent = petsFolder
	local entry: Tracked = {
		Player = player,
		Folder = folder,
		Pets = {},
		Order = {},
		Hidden = false,
		Connection = nil,
	}
	tracked[player] = entry
	entry.Connection = player:GetAttributeChangedSignal("EquippedPets"):Connect(function()
		syncPlayer(player)
	end)
	syncPlayer(player)
end

local function untrackPlayer(player: Player)
	local entry = tracked[player]
	if not entry then
		return
	end
	if entry.Connection then
		entry.Connection:Disconnect()
	end
	entry.Folder:Destroy()
	tracked[player] = nil
end

local function formationOffset(index: number, count: number): Vector3
	local perRow = math.max(PETS.PerRow, 1)
	local row = math.floor((index - 1) / perRow)
	local inRow = math.min(perRow, count - row * perRow)
	local column = (index - 1) % perRow
	local x = (column - (inRow - 1) / 2) * PETS.Spacing
	local z = PETS.FollowDistance + row * PETS.RowSpacing - math.abs(x) * 0.22
	return Vector3.new(x, 0, z)
end

local function updateFilter(now: number)
	if now - lastFilterUpdate < 1 then
		return
	end
	lastFilterUpdate = now
	local ignore: { Instance } = { petsFolder }
	for _, name in { "ClientCoins", "ClientFX" } do
		local folder = Workspace:FindFirstChild(name)
		if folder then
			table.insert(ignore, folder)
		end
	end
	for _, player in Players:GetPlayers() do
		if player.Character then
			table.insert(ignore, player.Character)
		end
	end
	rayParams.FilterDescendantsInstances = ignore
end

local function update(dt: number)
	local now = os.clock()
	updateFilter(now)
	local camera = Workspace.CurrentCamera
	local cameraPosition = if camera then camera.CFrame.Position else Vector3.zero
	local alpha = 1 - math.exp(-PETS.FollowSmoothing * dt)

	for player, entry in tracked do
		local root = getRoot(player)
		local visible = root ~= nil
			and (player == localPlayer or (root.Position - cameraPosition).Magnitude <= PETS.RenderDistance)
		if visible ~= not entry.Hidden then
			entry.Hidden = not visible
			entry.Folder.Parent = if visible then petsFolder else nil
		end
		if not visible or not root then
			continue
		end

		local rootCFrame = root.CFrame
		local flatLook = Vector3.new(rootCFrame.LookVector.X, 0, rootCFrame.LookVector.Z)
		if flatLook.Magnitude < 0.01 then
			flatLook = Vector3.new(0, 0, -1)
		end
		flatLook = flatLook.Unit
		local basis = CFrame.lookAt(rootCFrame.Position, rootCFrame.Position + flatLook)
		local velocity = root.AssemblyLinearVelocity
		local planarVelocity = Vector3.new(velocity.X, 0, velocity.Z)
		local moving = planarVelocity.Magnitude > 2
		local count = #entry.Order

		for index, uid in entry.Order do
			local pet = entry.Pets[uid]
			if not pet then
				continue
			end
			local targetXZ = (basis * CFrame.new(formationOffset(index, count))).Position
			if now - pet.LastRay > RAY_INTERVAL then
				pet.LastRay = now
				local result = Workspace:Raycast(Vector3.new(targetXZ.X, root.Position.Y + 4, targetXZ.Z), Vector3.new(0, -30, 0), rayParams)
				pet.GroundY = if result then result.Position.Y else root.Position.Y - 3
			end

			local scale = pet.BaseScale
			local height: number
			local offsetY: number
			if pet.Flying then
				height = PETS.FlyingHeight * math.max(scale, 1)
				offsetY = math.sin(now * 2.6 + pet.Phase) * 0.45
			else
				height = PETS.GroundHeight * scale
				offsetY = if moving then math.abs(math.sin(now * 10 + pet.Phase)) * 1.1 else math.sin(now * 2 + pet.Phase) * 0.12
			end
			local target = Vector3.new(targetXZ.X, pet.GroundY + height + offsetY, targetXZ.Z)
			if (pet.Position - target).Magnitude > TELEPORT_DISTANCE then
				pet.Position = target
			else
				pet.Position = pet.Position:Lerp(target, alpha)
			end

			local desiredLook = if moving then planarVelocity.Unit else flatLook
			local look = pet.Look:Lerp(desiredLook, alpha)
			if look.Magnitude > 0.01 then
				pet.Look = look.Unit
			end

			local cframe = CFrame.lookAt(pet.Position, pet.Position + pet.Look)
			if pet.Flying then
				cframe *= CFrame.Angles(if moving then math.rad(-10) else 0, 0, math.sin(now * 1.8 + pet.Phase) * 0.08)
			elseif moving then
				cframe *= CFrame.Angles(math.rad(-6), 0, math.sin(now * 10 + pet.Phase) * 0.06)
			end
			pet.Root.CFrame = cframe

			if not pet.Grown then
				local age = now - pet.SpawnTime
				if age < SPAWN_TIME then
					pet.Model:ScaleTo(pet.BaseScale * math.max(easeOutBack(age / SPAWN_TIME), 0.05))
				else
					pet.Grown = true
					pet.Model:ScaleTo(pet.BaseScale)
				end
			end

			for partIndex, part in pet.RainbowParts do
				part.Color = Theme.RainbowColor(now, partIndex * 0.1, 0.7, 1)
			end
		end
	end
end

function PetFollowController.Init()
	petsFolder = Instance.new("Folder")
	petsFolder.Name = "ClientPets"
	petsFolder.Parent = Workspace

	for _, player in Players:GetPlayers() do
		trackPlayer(player)
	end
	Players.PlayerAdded:Connect(trackPlayer)
	Players.PlayerRemoving:Connect(untrackPlayer)

	ClientData.SettingsChanged:Connect(function()
		for player in tracked do
			if player ~= localPlayer then
				syncPlayer(player)
			end
		end
	end)

	RunService.RenderStepped:Connect(update)
end

return PetFollowController
