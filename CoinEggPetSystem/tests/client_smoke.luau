--[[
	Test dymny klienta + serwera (Lune).
	W jednym procesie uruchamia prawdziwe skrypty serwera (Main + serwisy) ORAZ klienta
	(ClientMain + wszystkie kontrolery) z pliku CoinEggPetSystem.rbxl. Usługi Roblox, których
	Lune nie posiada (TweenService, RunService, UserInputService, zdalne wywołania, kamera...),
	są zastąpione atrapami. Test "klika" przyciski GUI (zdarzenie Activated) i sprawdza,
	czy cały przepływ działa bez błędów wykonania:
	wejście -> HUD -> monety -> panel jajka -> wyklucie -> ekwipunek -> założenie peta ->
	pet w świecie -> ustawienia / Auto Delete -> usuwanie peta -> ogłoszenie.

	Uruchomienie z katalogu CoinEggPetSystem:
		lune run build/build.luau
		lune run tests/client_smoke.luau
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local lunetask = require("@lune/task")

local ModuleRunner = require("../build/lib/ModuleRunner")

local ROOT = process.args[1] or "."
local game = roblox.deserializePlace(fs.readFile(ROOT .. "/CoinEggPetSystem.rbxl"))
local Vector3, Vector2, CFrame = roblox.Vector3, roblox.Vector2, roblox.CFrame
local wrap, unwrap = ModuleRunner.Wrap, ModuleRunner.Unwrap

local realPlayers = game:GetService("Players")
local realWorkspace = game:GetService("Workspace")
local remotesFolder = game:GetService("ReplicatedStorage"):FindFirstChild("Remotes")

-- ===== Rejestrowanie błędów wykonania =====

local runtimeErrors: { string } = {}
local seenErrors: { [string]: boolean } = {}
local function guarded(callback: (...any) -> ...any): (...any) -> ()
	return function(...)
		local ok, err = xpcall(callback, function(message)
			local text = tostring(message)
			local okTrace, trace = pcall(debug.traceback, nil, 2)
			return text .. (if okTrace and trace then "\n" .. trace else "")
		end, ...)
		if not ok then
			local text = tostring(err)
			local firstLine = string.match(text, "^[^\n]*") or text
			if not seenErrors[firstLine] then
				seenErrors[firstLine] = true
				print("[runtime error] " .. text)
			end
			table.insert(runtimeErrors, text)
		end
	end
end

local task = {
	spawn = function(callback, ...)
		if type(callback) == "thread" then
			return lunetask.spawn(callback, ...)
		end
		return lunetask.spawn(guarded(callback), ...)
	end,
	defer = function(callback, ...)
		if type(callback) == "thread" then
			return lunetask.defer(callback, ...)
		end
		return lunetask.defer(guarded(callback), ...)
	end,
	delay = function(seconds, callback, ...)
		if type(callback) == "thread" then
			return lunetask.delay(seconds, callback, ...)
		end
		return lunetask.delay(seconds, guarded(callback), ...)
	end,
	wait = lunetask.wait,
	cancel = lunetask.cancel,
}

local function newSignal()
	local signal = { Handlers = {} }
	function signal:Connect(callback)
		local entry = { Callback = callback, Connected = true }
		table.insert(self.Handlers, entry)
		local connection = { Connected = true }
		function connection.Disconnect()
			entry.Connected = false
			connection.Connected = false
		end
		return connection
	end
	function signal:Once(callback)
		local connection
		connection = self:Connect(function(...)
			connection.Disconnect()
			callback(...)
		end)
		return connection
	end
	function signal:Wait()
		local thread = coroutine.running()
		self:Once(function(...)
			lunetask.spawn(thread, ...)
		end)
		return coroutine.yield()
	end
	function signal:Fire(...)
		for _, entry in table.clone(self.Handlers) do
			if entry.Connected then
				task.spawn(entry.Callback, ...)
			end
		end
	end
	return signal
end

-- ===== Atrapy usług =====

local instanceSignals: { [any]: { [string]: any } } = {}
local function signalOf(instance: any, name: string)
	instanceSignals[instance] = instanceSignals[instance] or {}
	local signals = instanceSignals[instance]
	signals[name] = signals[name] or newSignal()
	return signals[name]
end

local playerAdded, playerRemoving = newSignal(), newSignal()
local renderStepped, heartbeat = newSignal(), newSignal()
local inputBegan = newSignal()
local serverEvent: { [any]: any } = {}
local clientEvent: { [any]: any } = {}
local functionHandlers: { [any]: any } = {}
local cameraOf: { [any]: any } = {}
local scaleOf: { [any]: number } = {}
local kicked: { [any]: string } = {}
local localPlayer: any = nil
local clientCamera = roblox.Instance.new("Camera")
clientCamera.Name = "Camera"
clientCamera.Parent = realWorkspace

local stores: { [string]: { [string]: string } } = {}
local DataStoreService = {}
function DataStoreService:GetDataStore(name: string)
	stores[name] = stores[name] or {}
	local data = stores[name]
	return {
		UpdateAsync = function(_, key, transform)
			local current = if data[key] then serde.decode("json", data[key]) else nil
			local result = transform(current)
			if result ~= nil then
				data[key] = serde.encode("json", result)
			end
			return result
		end,
	}
end

local function modelParts(model: any): { any }
	local parts = {}
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			table.insert(parts, descendant)
		end
	end
	return parts
end

local function modelPivot(model: any): any
	return if model.PrimaryPart then model.PrimaryPart.CFrame else model.WorldPivot
end

local function boundingBox(model: any): (any, any)
	local minV, maxV = Vector3.new(math.huge, math.huge, math.huge), Vector3.new(-math.huge, -math.huge, -math.huge)
	for _, part in modelParts(model) do
		local half = part.Size / 2
		local center = part.CFrame.Position
		minV = Vector3.new(math.min(minV.X, center.X - half.X), math.min(minV.Y, center.Y - half.Y), math.min(minV.Z, center.Z - half.Z))
		maxV = Vector3.new(math.max(maxV.X, center.X + half.X), math.max(maxV.Y, center.Y + half.Y), math.max(maxV.Z, center.Z + half.Z))
	end
	if minV.X == math.huge then
		return CFrame.new(), Vector3.new(1, 1, 1)
	end
	return CFrame.new((minV + maxV) / 2), maxV - minV
end

local hooks = {}
hooks.Services = {
	DataStoreService = DataStoreService,
	RunService = {
		IsStudio = function()
			return false
		end,
		IsServer = function()
			return true
		end,
		RenderStepped = renderStepped,
		Heartbeat = heartbeat,
	},
	MarketplaceService = {
		UserOwnsGamePassAsync = function()
			return false
		end,
		PromptGamePassPurchaseFinished = newSignal(),
		PromptGamePassPurchase = function() end,
	},
	CollectionService = {
		GetTagged = function(_, tag)
			local list = {}
			for _, descendant in game:GetDescendants() do
				if descendant:HasTag(tag) then
					table.insert(list, wrap(descendant))
				end
			end
			return list
		end,
		GetInstanceAddedSignal = function()
			return newSignal()
		end,
		GetInstanceRemovedSignal = function()
			return newSignal()
		end,
	},
	HttpService = {
		JSONEncode = function(_, value)
			return serde.encode("json", value)
		end,
		JSONDecode = function(_, value)
			return serde.decode("json", value)
		end,
		GenerateGUID = function()
			return "guid"
		end,
	},
	TweenService = {
		Create = function(_, instance, _info, properties)
			local completed = newSignal()
			return {
				Completed = completed,
				Play = function()
					for key, value in properties do
						instance[key] = value
					end
					task.defer(function()
						completed:Fire(roblox.Enum.PlaybackState.Completed)
					end)
				end,
				Cancel = function() end,
			}
		end,
	},
	UserInputService = {
		TouchEnabled = false,
		KeyboardEnabled = true,
		InputBegan = inputBegan,
	},
	GuiService = {
		GetGuiInset = function()
			return Vector2.new(0, 58), Vector2.new(0, 0)
		end,
	},
}
hooks.Globals = {
	task = task,
	TweenInfo = {
		new = function(...)
			return { ... }
		end,
	},
	RaycastParams = {
		new = function()
			return { FilterDescendantsInstances = {} }
		end,
	},
	Instance = {
		new = function(className)
			return wrap(roblox.Instance.new(className))
		end,
	},
}
hooks.Index = function(instance: any, key: string): (boolean, any)
	local className = instance.ClassName
	-- zdarzenia i sygnały
	if key == "GetPropertyChangedSignal" then
		return true, function(_, property)
			return signalOf(instance, "Prop_" .. property)
		end
	elseif key == "GetAttributeChangedSignal" then
		return true, function(_, attribute)
			return signalOf(instance, "Attr_" .. attribute)
		end
	elseif key == "SetAttribute" then
		return true, function(_, name, value)
			instance:SetAttribute(name, value)
			signalOf(instance, "Attr_" .. name):Fire()
		end
	end
	if instance == realPlayers then
		if key == "PlayerAdded" then
			return true, playerAdded
		elseif key == "PlayerRemoving" then
			return true, playerRemoving
		elseif key == "LocalPlayer" then
			return true, wrap(localPlayer)
		elseif key == "GetPlayers" then
			return true, function()
				local list = {}
				for _, child in realPlayers:GetChildren() do
					if child.ClassName == "Player" then
						table.insert(list, wrap(child))
					end
				end
				return list
			end
		end
	elseif className == "DataModel" then
		if key == "JobId" then
			return true, "server-smoke"
		elseif key == "BindToClose" then
			return true, function() end
		end
	elseif className == "Player" and key == "Kick" then
		return true, function(_, message)
			kicked[instance] = message
		end
	elseif className == "Humanoid" and key == "Health" then
		return true, 100
	elseif className == "Workspace" then
		if key == "Raycast" then
			return true, function(_, origin, direction)
				if direction.Y < 0 and origin.Y >= 0 and origin.Y + direction.Y <= 0 then
					return { Position = Vector3.new(origin.X, 0, origin.Z), Normal = Vector3.new(0, 1, 0) }
				end
				return nil
			end
		elseif key == "CurrentCamera" then
			return true, wrap(clientCamera)
		elseif key == "BulkMoveTo" then
			return true, function(_, parts, cframes)
				for index, part in parts do
					unwrap(part).CFrame = cframes[index]
				end
			end
		end
	elseif className == "Camera" and instance == clientCamera then
		if key == "ViewportSize" then
			return true, Vector2.new(1366, 768)
		elseif key == "WorldToViewportPoint" then
			return true, function()
				return Vector3.new(683, 384, 10), true
			end
		end
	elseif className == "Model" then
		if key == "GetPivot" then
			return true, function()
				return modelPivot(instance)
			end
		elseif key == "PivotTo" then
			return true, function(_, target)
				local transform = target * modelPivot(instance):Inverse()
				for _, part in modelParts(instance) do
					part.CFrame = transform * part.CFrame
				end
				instance.WorldPivot = target
			end
		elseif key == "GetScale" then
			return true, function()
				return scaleOf[instance] or 1
			end
		elseif key == "ScaleTo" then
			return true, function(_, scale)
				assert(type(scale) == "number" and scale > 0 and scale == scale, "invalid ScaleTo " .. tostring(scale))
				scaleOf[instance] = scale
			end
		elseif key == "GetBoundingBox" then
			return true, function()
				return boundingBox(instance)
			end
		end
	elseif className == "ViewportFrame" and key == "CurrentCamera" then
		return true, if cameraOf[instance] then wrap(cameraOf[instance]) else nil
	elseif className == "Attachment" and key == "WorldPosition" then
		local parentPart = instance.Parent
		return true, if parentPart and parentPart:IsA("BasePart") then parentPart.CFrame:PointToWorldSpace(instance.Position) else instance.Position
	elseif className == "Sound" then
		if key == "Play" or key == "Stop" then
			return true, function() end
		elseif key == "Ended" then
			return true, signalOf(instance, "Ended")
		end
	elseif className == "ParticleEmitter" and key == "Emit" then
		return true, function(_, count)
			assert(type(count) == "number", "Emit count")
		end
	elseif className == "NumberValue" and key == "Changed" then
		return true, signalOf(instance, "Changed")
	elseif className == "RemoteEvent" then
		if key == "OnServerEvent" then
			serverEvent[instance] = serverEvent[instance] or newSignal()
			return true, serverEvent[instance]
		elseif key == "OnClientEvent" then
			clientEvent[instance] = clientEvent[instance] or newSignal()
			return true, clientEvent[instance]
		elseif key == "FireServer" then
			return true, function(_, ...)
				local signal = serverEvent[instance]
				if signal then
					signal:Fire(wrap(localPlayer), ...)
				end
			end
		elseif key == "FireClient" then
			return true, function(_, player, ...)
				if unwrap(player) == localPlayer and clientEvent[instance] then
					clientEvent[instance]:Fire(...)
				end
			end
		elseif key == "FireAllClients" then
			return true, function(_, ...)
				if clientEvent[instance] then
					clientEvent[instance]:Fire(...)
				end
			end
		end
	elseif className == "RemoteFunction" then
		if key == "OnServerInvoke" then
			return true, functionHandlers[instance]
		elseif key == "InvokeServer" then
			return true, function(_, ...)
				local handler = functionHandlers[instance]
				assert(handler, "no server handler for " .. instance.Name)
				return handler(wrap(localPlayer), ...)
			end
		end
	end
	if instance:IsA("GuiObject") then
		if key == "MouseEnter" or key == "MouseLeave" or key == "InputBegan" or key == "InputEnded" or key == "Activated" then
			return true, signalOf(instance, key)
		elseif key == "AbsolutePosition" then
			return true, Vector2.new(10, 10)
		elseif key == "AbsoluteSize" then
			return true, Vector2.new(60, 60)
		end
	end
	if instance:IsA("BasePart") then
		if key == "Position" then
			return true, instance.CFrame.Position
		elseif key == "AssemblyLinearVelocity" then
			return true, Vector3.zero
		end
	end
	return false, nil
end
hooks.NewIndex = function(instance: any, key: string, value: any): boolean
	local className = instance.ClassName
	if className == "RemoteFunction" and key == "OnServerInvoke" then
		functionHandlers[instance] = value
		return true
	elseif className == "ViewportFrame" and key == "CurrentCamera" then
		cameraOf[instance] = unwrap(value)
		return true
	elseif className == "Attachment" and key == "WorldPosition" then
		local parentPart = instance.Parent
		instance.Position = if parentPart and parentPart:IsA("BasePart") then parentPart.CFrame:PointToObjectSpace(value) else value
		return true
	elseif className == "NumberValue" and key == "Value" then
		instance.Value = value
		signalOf(instance, "Changed"):Fire(value)
		return true
	end
	local signals = instanceSignals[instance]
	if signals and signals["Prop_" .. key] then
		instance[key] = unwrap(value)
		signals["Prop_" .. key]:Fire()
		return true
	end
	return false
end
ModuleRunner.SetHooks(hooks)

-- ===== Pomocnicze =====

local passed, failed = 0, 0
local function check(condition: any, label: string)
	if condition then
		passed += 1
		print("  PASS  " .. label)
	else
		failed += 1
		print("  FAIL  " .. label)
	end
end

local function frames(count: number)
	for _ = 1, count do
		renderStepped:Fire(1 / 60)
		heartbeat:Fire(1 / 60)
		lunetask.wait(1 / 120)
	end
end

local function waitFor(predicate: () -> boolean, timeout: number?): boolean
	local deadline = os.clock() + (timeout or 4)
	while os.clock() < deadline do
		if predicate() then
			return true
		end
		frames(3)
	end
	return predicate()
end

local function click(guiObject: any)
	assert(guiObject, "click target missing")
	signalOf(guiObject, "Activated"):Fire()
	frames(2)
end

local function setPosition(position: any)
	localPlayer.Character:FindFirstChild("HumanoidRootPart").CFrame = CFrame.new(position)
end

-- ===== Start =====

local ServerScriptService = game:GetService("ServerScriptService")
local Shared = game:GetService("ReplicatedStorage"):FindFirstChild("Shared")
local GameConfig = ModuleRunner.Require(Shared.Config.GameConfig, game)
GameConfig.Coins.SpawnInterval = 0.05
ModuleRunner.RunScript(ServerScriptService:FindFirstChild("Main"), game)
local Services = ServerScriptService:FindFirstChild("Services")
local DataService = ModuleRunner.Require(Services.DataService, game)
local CurrencyService = ModuleRunner.Require(Services.CurrencyService, game)
local Format = ModuleRunner.Require(Shared.Modules.Format, game)

localPlayer = roblox.Instance.new("Player")
localPlayer.Name = "Hero"
localPlayer.DisplayName = "Hero"
localPlayer.UserId = 5005
local character = roblox.Instance.new("Model")
character.Name = "Hero"
local hrp = roblox.Instance.new("Part")
hrp.Name = "HumanoidRootPart"
hrp.CFrame = CFrame.new(0, 3, 0)
hrp.Parent = character
roblox.Instance.new("Humanoid").Parent = character
character.Parent = realWorkspace
localPlayer.Character = character
localPlayer.Parent = realPlayers
local playerGui = roblox.Instance.new("PlayerGui")
playerGui.Parent = localPlayer
for _, gui in game:GetService("StarterGui"):GetChildren() do
	gui:Clone().Parent = playerGui
end
playerAdded:Fire(wrap(localPlayer))
assert(lunetask.wait(0.1))

print("== Start klienta ==")
local clientScript = game:GetService("StarterPlayer"):FindFirstChild("StarterPlayerScripts"):FindFirstChild("ClientMain")
task.spawn(function()
	ModuleRunner.RunScript(clientScript, game)
end)
frames(10)
local mainUI = playerGui:FindFirstChild("MainUI")
local hud = mainUI.HUD
check(#runtimeErrors == 0, "client starts without runtime errors")
check(hud.Currencies.Gold.Pill.Amount.Text == "0", "HUD shows balance")
check(math.abs(hud:FindFirstChild("AutoScale").Scale - 1) < 1e-6, "GUI scale computed for 1366x768")

print("== Monety ==")
local clientCoins = realWorkspace:FindFirstChild("ClientCoins")
check(waitFor(function()
	return clientCoins ~= nil and #clientCoins:GetChildren() >= GameConfig.Coins.InitialBurst
end), "coin models created on the client")
local coinModel = clientCoins:GetChildren()[1]
local coinRoot = coinModel.PrimaryPart
frames(40)
check(coinRoot.Anchored == true, "coin root anchored, parts welded")
local target = coinRoot.CFrame.Position
setPosition(target)
local goldBefore = CurrencyService:Get(wrap(localPlayer), "Gold")
local totalBefore = goldBefore + CurrencyService:Get(wrap(localPlayer), "Turquoise") + CurrencyService:Get(wrap(localPlayer), "Rainbow")
check(waitFor(function()
	local total = CurrencyService:Get(wrap(localPlayer), "Gold") + CurrencyService:Get(wrap(localPlayer), "Turquoise") + CurrencyService:Get(wrap(localPlayer), "Rainbow")
	return total > totalBefore
end), "walking into a coin collects it (server paid)")
frames(30)
local hudMatches = true
for _, currencyId in { "Gold", "Turquoise", "Rainbow" } do
	hudMatches = hudMatches and hud.Currencies[currencyId].Pill.Amount.Text == Format.Currency(CurrencyService:Get(wrap(localPlayer), currencyId))
end
check(hudMatches, "HUD counters follow the server balance")
check(#runtimeErrors == 0, "no runtime errors during coin collection")

print("== Jajka ==")
local stand = realWorkspace.EggStands.GoldenEgg
CurrencyService:Add(wrap(localPlayer), "Gold", 100000, "Test")
setPosition(stand.PrimaryPart.CFrame.Position + Vector3.new(0, 3, 7))
local eggPanel = mainUI.EggPanel
local window = eggPanel.Window
check(waitFor(function()
	return eggPanel.Visible and window.Title.Text == "Golden Egg"
end), "egg panel appears next to the stand")
check(window.Title.Text == "Golden Egg", "panel title")
local slots = 0
for _, child in window.Chances:GetChildren() do
	if child:IsA("GuiButton") then
		slots += 1
	end
end
check(slots == 8, "chances for all 8 pets")
check(window.Actions.Hatch1.Face.Sub.Text == "500", "Hatch x1 price")
check(stand.BillboardAnchor.Info.Card.List.Row8.Chance.Text == "0.1%", "billboard shows chances")

click(window.Options.SkipToggle)
check(waitFor(function()
	return window.Options.SkipToggle.Box.Check.Visible == true
end), "Skip Animation toggled")
click(window.Actions.Hatch1)
local pets = ModuleRunner.Require(game:GetService("StarterPlayer").StarterPlayerScripts.Controllers.ClientData, game)
check(waitFor(function()
	return #pets.Pets == 1
end, 6), "Hatch x1 adds a pet (client data)")
waitFor(function()
	return not playerGui.HatchUI.Root.Visible
end, 6)
lunetask.wait(0.5)
click(window.Options.SkipToggle)
waitFor(function()
	return window.Options.SkipToggle.Box.Check.Visible == false
end)
click(window.Actions.Hatch3)
check(waitFor(function()
	return playerGui.HatchUI.Root.Visible
end, 3), "full hatch animation shown")
check(waitFor(function()
	return #pets.Pets == 4
end, 8), "Hatch x3 adds 3 pets")
check(waitFor(function()
	return not playerGui.HatchUI.Root.Visible
end, 10), "hatch animation finishes")
check(#runtimeErrors == 0, "no runtime errors while hatching")

print("== Ekwipunek ==")
local inventory = mainUI.Inventory
click(hud.Buttons.PetsButton)
check(inventory.Visible, "Pets button opens the inventory")
check(eggPanel.Visible == false or waitFor(function()
	return eggPanel.Visible == false
end), "egg panel hidden while a window is open")
local cards = {}
for _, child in inventory.Window.Grid:GetChildren() do
	if child:IsA("GuiButton") then
		table.insert(cards, child)
	end
end
check(#cards == 4, "4 pet cards")
click(cards[1])
local content = inventory.Window.Details.Content
check(content.Visible and content.PetName.Text ~= "", "details panel shows the selected pet")
click(content.EquipButton)
check(waitFor(function()
	return pets.EquippedCount() == 1
end), "Equip")
local petFolder = realWorkspace:FindFirstChild("ClientPets")
check(waitFor(function()
	local folder = petFolder and petFolder:FindFirstChild("5005")
	return folder ~= nil and #folder:GetChildren() == 1
end), "equipped pet follows the player in the world")
click(inventory.Window.Toolbar.EquipBest)
check(waitFor(function()
	return pets.EquippedCount() == 4
end), "Equip Best equips all 4")
check(inventory.Window.Stats.Equipped.Label.Text == "Equipped 4/4", "equipped counter")
check(waitFor(function()
	return #petFolder:FindFirstChild("5005"):GetChildren() == 4
end), "4 pets rendered")
frames(30)
click(content.LockButton)
check(waitFor(function()
	for _, pet in pets.Pets do
		if pet.Locked then
			return true
		end
	end
	return false
end), "Lock")
click(content.DeleteButton)
frames(5)
check(#pets.Pets == 4, "locked pet cannot be deleted")
click(content.LockButton)
waitFor(function()
	for _, pet in pets.Pets do
		if pet.Locked then
			return false
		end
	end
	return true
end)
lunetask.wait(0.3)
click(content.DeleteButton)
check(content.DeleteButton.Face.Label.Text == "Sure?", "delete asks for confirmation")
click(content.DeleteButton)
check(waitFor(function()
	return #pets.Pets == 3
end), "Delete removes the pet")
click(inventory.Window.Toolbar.UnequipAll)
check(waitFor(function()
	return pets.EquippedCount() == 0
end), "Unequip All")
click(inventory.Window.Close)
check(waitFor(function()
	return not inventory.Visible
end), "close inventory")

print("== Ustawienia i Auto Delete ==")
click(hud.Buttons.SettingsButton)
local settings = mainUI.Settings
check(settings.Visible, "settings window opens")
click(settings.Window.List.SoundEffects.Switch)
check(waitFor(function()
	return pets.Settings.SoundEffects == false
end), "Sound Effects switch")
check(DataService:GetData(wrap(localPlayer)).Settings.SoundEffects == false, "setting saved on the server")
click(settings.Window.Close)
waitFor(function()
	return eggPanel.Visible
end)
click(window.Options.AutoDeleteButton)
local popup = mainUI.AutoDeletePopup
check(popup.Visible, "Auto Delete popup opens")
click(popup.Window.List.Common)
check(waitFor(function()
	return DataService:GetData(wrap(localPlayer)).Settings.AutoDelete.Common == true
end), "Auto Delete Common enabled on the server")
click(popup.Window.List.Secret)
frames(5)
check(DataService:GetData(wrap(localPlayer)).Settings.AutoDelete.Secret == false, "Secret stays protected")
click(popup.Window.Close)

print("== Auto Hatch ==")
click(window.Options.SkipToggle)
lunetask.wait(0.3)
local before = DataService:GetData(wrap(localPlayer)).Stats.EggsOpened
click(window.Actions.Auto)
lunetask.wait(4)
signalOf(window.Actions.Auto, "Activated"):Fire()
frames(5)
local opened = DataService:GetData(wrap(localPlayer)).Stats.EggsOpened - before
check(opened >= 8, "Auto Hatch keeps opening eggs (" .. opened .. ")")

print("== Ogłoszenia ==")
remotesFolder.Announcement:SetAttribute("Probe", true)
local announcement = mainUI.Announcement
clientEvent[remotesFolder.Announcement]:Fire("SomeoneElse", "AbyssAngel", "TurquoiseEgg", 999)
check(waitFor(function()
	return announcement.Visible
end, 25), "server announcement banner shown")

frames(60)
print("")
if #runtimeErrors > 0 then
	print(#runtimeErrors .. " runtime error(s) recorded")
end
check(#runtimeErrors == 0, "no runtime errors in the whole session")
print(string.format("\n%d passed, %d failed", passed, failed))
process.exit(if failed > 0 then 1 else 0)
