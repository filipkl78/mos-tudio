--!nonstrict
-- Minimal Roblox-like module loader for running shared game modules in Lune.
-- It maps the src/ folder to fake Instances so `require(script.Parent.X)`,
-- `script:WaitForChild("X")` and `game:GetService("ReplicatedStorage")` work.

local fs = require("@lune/fs")
local luau = require("@lune/luau")
local roblox = require("@lune/roblox")

local Harness = {}

local SRC = "src"

local FakeMethods = {}
local fakeMeta = {}

local function newFake(path: string, name: string, parent, isModule: boolean)
	local self = setmetatable({ __path = path, __name = name, __parent = parent, __isModule = isModule, __children = nil }, fakeMeta)
	return self
end

-- Lune's fs calls yield, which is not allowed inside metamethods, so the whole tree
-- is scanned eagerly when it is created.
local function scanTree(self)
	local children = {}
	local path = rawget(self, "__path")
	if not rawget(self, "__isModule") and fs.isDir(path) then
		for _, entry in ipairs(fs.readDir(path)) do
			local full = path .. "/" .. entry
			if fs.isDir(full) then
				local child = newFake(full, entry, self, false)
				scanTree(child)
				children[entry] = child
			else
				local base = string.match(entry, "^(.+)%.luau$")
				if base and not string.find(base, "%.server$") and not string.find(base, "%.client$") then
					children[base] = newFake(full, base, self, true)
				end
			end
		end
	end
	rawset(self, "__children", children)
end

local function scan(self)
	return rawget(self, "__children") or {}
end

function FakeMethods:FindFirstChild(name)
	return scan(self)[name]
end
function FakeMethods:WaitForChild(name)
	local c = scan(self)[name]
	assert(c, "WaitForChild: " .. tostring(name) .. " not found in " .. rawget(self, "__path"))
	return c
end
function FakeMethods:GetChildren()
	local out = {}
	for _, c in pairs(scan(self)) do
		table.insert(out, c)
	end
	return out
end
function FakeMethods:IsA()
	return false
end

fakeMeta.__index = function(self, key)
	if key == "Parent" then
		return rawget(self, "__parent")
	elseif key == "Name" then
		return rawget(self, "__name")
	end
	local m = FakeMethods[key]
	if m then
		return m
	end
	local child = scan(self)[key]
	if child then
		return child
	end
	error("Fake instance '" .. rawget(self, "__path") .. "' has no child " .. tostring(key), 2)
end
fakeMeta.__tostring = function(self)
	return rawget(self, "__name")
end

local rootReplicated = newFake(SRC .. "/ReplicatedStorage", "ReplicatedStorage", nil, false)
local rootServerStorage = newFake(SRC .. "/ServerStorage", "ServerStorage", nil, false)
scanTree(rootReplicated)
scanTree(rootServerStorage)

-- deterministic Random implementation (roblox Random may not exist in lune)
local RandomImpl = {}
RandomImpl.__index = RandomImpl
function RandomImpl.new(seed)
	local s = (seed or os.clock() * 1e6) % 2147483647
	if s <= 0 then
		s += 2147483646
	end
	return setmetatable({ s = math.floor(s) }, RandomImpl)
end
function RandomImpl:_next()
	self.s = (self.s * 16807) % 2147483647
	return self.s / 2147483647
end
function RandomImpl:NextNumber(a, b)
	local r = self:_next()
	if a and b then
		return a + (b - a) * r
	end
	return r
end
function RandomImpl:NextInteger(a, b)
	return math.floor(a + (b - a + 1) * self:_next())
end

local fakeGame = {
	GetService = function(_, name)
		if name == "ReplicatedStorage" then
			return rootReplicated
		elseif name == "ServerStorage" then
			return rootServerStorage
		elseif name == "RunService" then
			return { IsServer = function() return true end, IsClient = function() return false end, IsStudio = function() return true end }
		end
		error("GetService(" .. tostring(name) .. ") not supported in harness")
	end,
}

local cache = {}

local function makeEnv(scriptFake)
	local env = {
		script = scriptFake,
		game = fakeGame,
		Color3 = roblox.Color3,
		Vector3 = roblox.Vector3,
		Vector2 = roblox.Vector2,
		CFrame = roblox.CFrame,
		UDim2 = roblox.UDim2,
		UDim = roblox.UDim,
		Enum = roblox.Enum,
		ColorSequence = roblox.ColorSequence,
		NumberSequence = roblox.NumberSequence,
		Random = RandomImpl,
		warn = function(...)
			print("[warn]", ...)
		end,
		print = print,
		error = error,
		assert = assert,
		type = type,
		typeof = typeof,
		tostring = tostring,
		tonumber = tonumber,
		pairs = pairs,
		ipairs = ipairs,
		next = next,
		select = select,
		pcall = pcall,
		xpcall = xpcall,
		unpack = table.unpack,
		rawget = rawget,
		rawset = rawset,
		rawequal = rawequal,
		setmetatable = setmetatable,
		getmetatable = getmetatable,
		math = math,
		string = string,
		table = table,
		os = os,
		coroutine = coroutine,
		utf8 = utf8,
		bit32 = bit32,
		buffer = buffer,
		task = { wait = function() end, spawn = function(f, ...) f(...) end, defer = function(f, ...) f(...) end, delay = function() end },
		tick = os.clock,
		time = os.clock,
	}
	env.require = function(target)
		return Harness.require(target)
	end
	return env
end

function Harness.require(target)
	assert(type(target) == "table" and rawget(target, "__isModule"), "require target must be a fake ModuleScript")
	local path = rawget(target, "__path")
	if cache[path] ~= nil then
		return cache[path]
	end
	local source = fs.readFile(path)
	local fn = luau.load(source, { debugName = path, environment = makeEnv(target) })
	local result = fn()
	cache[path] = result
	return result
end

Harness.ReplicatedStorage = rootReplicated
Harness.ServerStorage = rootServerStorage
Harness.Random = RandomImpl

function Harness.Shared()
	return rootReplicated.Shared
end

return Harness
