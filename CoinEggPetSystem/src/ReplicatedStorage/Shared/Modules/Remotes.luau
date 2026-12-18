--[[
	Remotes
	Explorer: ReplicatedStorage > Shared > Modules > Remotes

	Dostęp do RemoteEventów i RemoteFunction z folderu ReplicatedStorage > Remotes.
	Serwer tworzy brakujące obiekty (gdyby ktoś je usunął), klient czeka na ich replikację.

	Klient -> Serwer:
		GetData (RF)        - pełny stan gracza po wejściu do gry
		HatchEgg (RF)       - (eggId, count) otwarcie jajek
		PetAction (RF)      - (action, uid) Equip / Unequip / Lock / Unlock / Delete / EquipBest / UnequipAll
		UpdateSetting (RF)  - (key, value, subKey) ustawienia gracza
		CollectCoin (RE)    - (coinId) próba zebrania monety
	Serwer -> Klient:
		CurrencyChanged     - (currencyId, newAmount, delta, source)
		InventoryChanged    - (pets)
		MultipliersChanged  - (snapshot) mnożniki do wyświetlenia
		SettingsChanged     - (settings)
		CoinsSpawned        - ({coin, ...})
		CoinsRemoved        - ({coinId, ...})
		CoinCollected       - (coinId, currencyId, amount)
		Notify              - (message, kind)
		Announcement        - (playerName, petId, eggId, userId) do wszystkich graczy
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local FOLDER_NAME = "Remotes"

local Remotes = {}

Remotes.EventNames = {
	"CollectCoin",
	"CurrencyChanged",
	"InventoryChanged",
	"MultipliersChanged",
	"SettingsChanged",
	"CoinsSpawned",
	"CoinsRemoved",
	"CoinCollected",
	"Notify",
	"Announcement",
}

Remotes.FunctionNames = {
	"GetData",
	"HatchEgg",
	"PetAction",
	"UpdateSetting",
}

local folder: Instance

local function ensure(parent: Instance, name: string, className: string): Instance
	local existing = parent:FindFirstChild(name)
	if existing and existing.ClassName == className then
		return existing
	end
	if existing then
		existing:Destroy()
	end
	local created = Instance.new(className)
	created.Name = name
	created.Parent = parent
	return created
end

if RunService:IsServer() then
	folder = ReplicatedStorage:FindFirstChild(FOLDER_NAME) or ensure(ReplicatedStorage, FOLDER_NAME, "Folder")
	for _, name in Remotes.EventNames do
		ensure(folder, name, "RemoteEvent")
	end
	for _, name in Remotes.FunctionNames do
		ensure(folder, name, "RemoteFunction")
	end
else
	folder = ReplicatedStorage:WaitForChild(FOLDER_NAME)
end

function Remotes.Event(name: string): RemoteEvent
	local remote = folder:FindFirstChild(name) or folder:WaitForChild(name, 15)
	assert(remote and remote:IsA("RemoteEvent"), `[Remotes] RemoteEvent "{name}" not found`)
	return remote
end

function Remotes.Function(name: string): RemoteFunction
	local remote = folder:FindFirstChild(name) or folder:WaitForChild(name, 15)
	assert(remote and remote:IsA("RemoteFunction"), `[Remotes] RemoteFunction "{name}" not found`)
	return remote
end

return Remotes
