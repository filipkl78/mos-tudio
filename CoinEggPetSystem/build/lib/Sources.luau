--[[
	Sources
	Zamienia katalog src/ na instancje skryptów (konwencja jak w Rojo):
		*.server.luau -> Script, *.client.luau -> LocalScript, *.luau -> ModuleScript, katalog -> Folder.
	Zapamiętuje ścieżki plików (do sourcemap.json dla luau-lsp).
]]

local fs = require("@lune/fs")
local R = require("./R")

local Instance = R.Instance

local Sources = {}

-- instancja -> ścieżka pliku względem katalogu projektu
Sources.FilePaths = {} :: { [any]: string }

local function sortedEntries(path: string): { string }
	local entries = fs.readDir(path)
	table.sort(entries)
	return entries
end

local function scriptFor(fileName: string): (string?, string?)
	local base = string.match(fileName, "^(.+)%.server%.luau$")
	if base then
		return "Script", base
	end
	base = string.match(fileName, "^(.+)%.client%.luau$")
	if base then
		return "LocalScript", base
	end
	base = string.match(fileName, "^(.+)%.luau$")
	if base then
		return "ModuleScript", base
	end
	return nil, nil
end

function Sources.AddDirectory(path: string, relativePath: string, parent: any)
	for _, name in sortedEntries(path) do
		local fullPath = path .. "/" .. name
		local relative = relativePath .. "/" .. name
		if fs.isDir(fullPath) then
			local folder = parent:FindFirstChild(name)
			if not folder then
				folder = Instance.new("Folder")
				folder.Name = name
				folder.Parent = parent
			end
			Sources.AddDirectory(fullPath, relative, folder)
		else
			local className, instanceName = scriptFor(name)
			if className and instanceName then
				local scriptInstance = Instance.new(className)
				scriptInstance.Name = instanceName
				scriptInstance.Source = fs.readFile(fullPath)
				scriptInstance.Parent = parent
				Sources.FilePaths[scriptInstance] = relative
			end
		end
	end
end

-- Sourcemap w formacie Rojo (dla luau-lsp analyze).
function Sources.BuildSourcemap(root: any): { [string]: any }
	local function node(instance: any): { [string]: any }?
		local entry: { [string]: any } = {
			name = instance.Name,
			className = instance.ClassName,
		}
		local filePath = Sources.FilePaths[instance]
		if filePath then
			entry.filePaths = { filePath }
		end
		local children = {}
		-- części modeli 3D i elementy GUI nie są potrzebne do analizy typów
		if not instance:IsA("BasePart") and not instance:IsA("GuiObject") then
			for _, child in instance:GetChildren() do
				local childNode = node(child)
				if childNode then
					table.insert(children, childNode)
				end
			end
		end
		if #children > 0 then
			entry.children = children
		end
		return entry
	end
	local tree = node(root) :: { [string]: any }
	tree.name = "Game"
	return tree
end

return Sources
