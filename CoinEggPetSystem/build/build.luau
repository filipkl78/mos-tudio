--[[
	Budowanie pliku CoinEggPetSystem.rbxl (Lune: https://lune-org.github.io)

	Uruchomienie z katalogu CoinEggPetSystem:
		lune run build/build.luau

	Skrypt:
	1. tworzy DataModel i usługi (Workspace, ReplicatedStorage, ServerScriptService, StarterGui, ...),
	2. wczytuje skrypty z src/ (Script / LocalScript / ModuleScript),
	3. uruchamia moduły konfiguracyjne gry (te same, które trafiają do pliku), aby z nich zbudować
	   modele 3D, GUI i billboardy jajek,
	4. tworzy RemoteEventy / RemoteFunction, modele monet, jajek i petów, efekty, szablony GUI,
	5. dodaje stojaki jajek i standardową płytę Baseplate (tylko do testów - można usunąć),
	6. zapisuje binarny plik .rbxl oraz sourcemap.json (do analizy luau-lsp).
]]

local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local R = require("./lib/R")
local Sources = require("./lib/Sources")
local ModuleRunner = require("./lib/ModuleRunner")
local Gui = require("./lib/Gui")
local Coins = require("./lib/Coins")
local Eggs = require("./lib/Eggs")
local Pets = require("./lib/Pets")
local Effects = require("./lib/Effects")
local Templates = require("./lib/Templates")
local MainUI = require("./lib/MainUI")
local HatchUI = require("./lib/HatchUI")

local roblox = R.roblox
local Instance, Vector3, Color3, Enum = R.Instance, R.Vector3, R.Color3, R.Enum

local ROOT = process.args[1] or "."
local OUTPUT = ROOT .. "/CoinEggPetSystem.rbxl"

assert(fs.isDir(ROOT .. "/src"), "Run from the CoinEggPetSystem folder (or pass its path as the first argument)")

-- ===== DataModel =====

local game = Instance.new("DataModel")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
for _, serviceName in {
	"Players",
	"Lighting",
	"ReplicatedFirst",
	"ServerStorage",
	"SoundService",
	"StarterPack",
	"Teams",
	"CollectionService",
} do
	game:GetService(serviceName)
end
local TextChatService = game:GetService("TextChatService")
TextChatService.ChatVersion = Enum.ChatVersion.TextChatService

local starterPlayerScripts = Instance.new("StarterPlayerScripts")
starterPlayerScripts.Parent = StarterPlayer
local starterCharacterScripts = Instance.new("StarterCharacterScripts")
starterCharacterScripts.Parent = StarterPlayer

-- ===== Skrypty =====

Sources.AddDirectory(ROOT .. "/src/ReplicatedStorage", "src/ReplicatedStorage", ReplicatedStorage)
Sources.AddDirectory(ROOT .. "/src/ServerScriptService", "src/ServerScriptService", ServerScriptService)
Sources.AddDirectory(ROOT .. "/src/StarterPlayerScripts", "src/StarterPlayerScripts", starterPlayerScripts)

-- ===== Konfiguracja gry (te same moduły, które trafiają do pliku) =====

local Shared = ReplicatedStorage:FindFirstChild("Shared")
local Config = Shared:FindFirstChild("Config")
local SharedModules = Shared:FindFirstChild("Modules")
local function load(folder: any, name: string): any
	local moduleScript = folder:FindFirstChild(name)
	assert(moduleScript, "Missing module " .. name)
	return ModuleRunner.Require(moduleScript, game)
end

local context = {
	Theme = load(SharedModules, "Theme"),
	Format = load(SharedModules, "Format"),
	ChanceCalculator = load(SharedModules, "ChanceCalculator"),
	CurrencyConfig = load(Config, "CurrencyConfig"),
	RarityConfig = load(Config, "RarityConfig"),
	PetConfig = load(Config, "PetConfig"),
	EggConfig = load(Config, "EggConfig"),
	GameConfig = load(Config, "GameConfig"),
}
Gui.Setup(context)

-- ===== RemoteEventy / RemoteFunction (lista z modułu Remotes) =====

local function parseNameList(source: string, field: string): { string }
	local block = string.match(source, field .. "%s*=%s*(%b{})")
	assert(block, "Could not find " .. field .. " in Remotes module")
	local names = {}
	for name in string.gmatch(block, '"([%w_]+)"') do
		table.insert(names, name)
	end
	return names
end

local remotesSource = SharedModules:FindFirstChild("Remotes").Source
local remotesFolder = Instance.new("Folder")
remotesFolder.Name = "Remotes"
for _, name in parseNameList(remotesSource, "Remotes.EventNames") do
	local remote = Instance.new("RemoteEvent")
	remote.Name = name
	remote.Parent = remotesFolder
end
for _, name in parseNameList(remotesSource, "Remotes.FunctionNames") do
	local remote = Instance.new("RemoteFunction")
	remote.Name = name
	remote.Parent = remotesFolder
end
remotesFolder.Parent = ReplicatedStorage

-- ===== Assety: modele 3D, efekty, szablony GUI =====

local eggIds = {}
for eggId in context.EggConfig.Eggs do
	table.insert(eggIds, eggId)
end
table.sort(eggIds, function(a, b)
	return context.EggConfig.Eggs[a].Order < context.EggConfig.Eggs[b].Order
end)

local assets = Instance.new("Folder")
assets.Name = "Assets"
Coins.Build().Parent = assets
local eggFolder = Eggs.Build(eggIds)
eggFolder.Parent = assets
Pets.Build(context).Parent = assets
local effects = Instance.new("Folder")
effects.Name = "Effects"
Effects.CoinBurst().Parent = effects
effects.Parent = assets
Templates.Build(context).Parent = assets
assets.Parent = ReplicatedStorage

-- ===== GUI =====

MainUI.Build(context).Parent = StarterGui
HatchUI.Build(context).Parent = StarterGui

-- ===== Workspace =====

-- Standardowa płyta z pustego szablonu "Baseplate" Roblox Studio - wyłącznie do testów.
local baseplate = Instance.new("Part")
baseplate.Name = "Baseplate"
baseplate.Size = Vector3.new(2048, 16, 2048)
baseplate.CFrame = R.CFrame.new(0, -8, 0)
baseplate.Anchored = true
baseplate.Locked = true
baseplate.Color = Color3.fromRGB(91, 93, 105)
baseplate.Material = Enum.Material.SmoothPlastic
baseplate.TopSurface = Enum.SurfaceType.Smooth
baseplate.BottomSurface = Enum.SurfaceType.Smooth
baseplate:SetAttribute("TestOnly", true)
baseplate.Parent = Workspace

local stands = Instance.new("Folder")
stands.Name = "EggStands"
for index, eggId in eggIds do
	local template = eggFolder:FindFirstChild(context.EggConfig.Eggs[eggId].Model)
	local position = Vector3.new((index - (#eggIds + 1) / 2) * 18, 0, -26)
	Eggs.BuildStand(eggId, template, position, context).Parent = stands
end
stands.Parent = Workspace

-- ===== Zapis =====

local bytes = roblox.serializePlace(game)
fs.writeFile(OUTPUT, bytes)
fs.writeFile(ROOT .. "/sourcemap.json", serde.encode("json", Sources.BuildSourcemap(game), true))

local scriptCount, partCount, guiCount = 0, 0, 0
for _, descendant in game:GetDescendants() do
	if descendant:IsA("LuaSourceContainer") then
		scriptCount += 1
	elseif descendant:IsA("BasePart") then
		partCount += 1
	elseif descendant:IsA("GuiObject") then
		guiCount += 1
	end
end
print(string.format("Built %s (%d bytes): %d scripts, %d parts, %d GUI objects", OUTPUT, #bytes, scriptCount, partCount, guiCount))
