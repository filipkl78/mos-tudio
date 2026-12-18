--[[
	ModuleRunner
	Uruchamia ModuleScripty z zbudowanego DataModelu (Lune) z namiastką API Roblox:
	script / game / require / WaitForChild / typy danych. Pozwala skryptowi budującemu
	i testom korzystać z TYCH SAMYCH modułów konfiguracyjnych, które trafiają do gry.
]]

local luau = require("@lune/luau")
local R = require("./R")

local roblox = R.roblox

local ModuleRunner = {}

local wrapCache = setmetatable({}, { __mode = "k" })
local unwrapMap = setmetatable({}, { __mode = "k" })
local moduleCache: { [any]: any } = {}

-- Opcjonalne haki (testy integracyjne): podmiana usług, globalnych i właściwości instancji.
export type Hooks = {
	Index: ((instance: any, key: string) -> (boolean, any))?,
	NewIndex: ((instance: any, key: string, value: any) -> boolean)?,
	Services: { [string]: any }?,
	Globals: { [string]: any }?,
}
local hooks: Hooks = {}

function ModuleRunner.SetHooks(newHooks: Hooks)
	hooks = newHooks
end

local wrap: (any) -> any

local function wrapValue(value: any): any
	if typeof(value) == "Instance" then
		return wrap(value)
	end
	return value
end

local function unwrapValue(value: any): any
	if type(value) == "table" and unwrapMap[value] then
		return unwrapMap[value]
	end
	return value
end

wrap = function(instance: any): any
	if instance == nil then
		return nil
	end
	local existing = wrapCache[instance]
	if existing then
		return existing
	end
	local proxy = {}
	setmetatable(proxy, {
		__index = function(_, key)
			if hooks.Index then
				local handled, hooked = hooks.Index(instance, key)
				if handled then
					return hooked
				end
			end
			if key == "WaitForChild" or key == "FindFirstChild" then
				return function(_, name, recursive)
					return wrap(instance:FindFirstChild(name, if type(recursive) == "boolean" then recursive else nil))
				end
			elseif key == "GetService" then
				return function(_, name)
					if hooks.Services and hooks.Services[name] ~= nil then
						return hooks.Services[name]
					end
					return wrap(instance:GetService(name))
				end
			elseif key == "GetChildren" or key == "GetDescendants" then
				return function()
					local list = if key == "GetChildren" then instance:GetChildren() else instance:GetDescendants()
					local out = {}
					for index, child in list do
						out[index] = wrap(child)
					end
					return out
				end
			end
			local value = instance[key]
			if type(value) == "function" then
				return function(_, ...)
					local args = table.pack(...)
					for index = 1, args.n do
						args[index] = unwrapValue(args[index])
					end
					local results = table.pack(value(instance, table.unpack(args, 1, args.n)))
					for index = 1, results.n do
						results[index] = wrapValue(results[index])
					end
					return table.unpack(results, 1, results.n)
				end
			end
			return wrapValue(value)
		end,
		__newindex = function(_, key, value)
			if hooks.NewIndex and hooks.NewIndex(instance, key, value) then
				return
			end
			instance[key] = unwrapValue(value)
		end,
		__tostring = function()
			return "Proxy(" .. instance:GetFullName() .. ")"
		end,
	})
	wrapCache[instance] = proxy
	unwrapMap[proxy] = instance
	return proxy
end

-- Prosta namiastka klasy Random z Roblox (deterministyczna przy podanym ziarnie).
local function makeRandom()
	local Random = {}
	Random.__index = Random
	function Random.new(seed: number?)
		local state = seed or math.random(1, 2 ^ 30)
		local self = setmetatable({ State = state }, Random)
		return self
	end
	function Random:_next(): number
		-- LCG (Numerical Recipes) - wystarczające do testów rozkładu
		self.State = (1664525 * self.State + 1013904223) % 4294967296
		return self.State / 4294967296
	end
	function Random:NextNumber(min: number?, max: number?): number
		local lo, hi = min or 0, max or 1
		return lo + (hi - lo) * self:_next()
	end
	function Random:NextInteger(min: number, max: number): number
		return min + math.floor(self:_next() * (max - min + 1))
	end
	return Random
end

local RandomClass = makeRandom()

function ModuleRunner.Wrap(instance: any): any
	return wrap(instance)
end

function ModuleRunner.Unwrap(value: any): any
	return unwrapValue(value)
end

local function makeEnvironment(scriptInstance: any, game: any): { [string]: any }
	local environment = {
		script = wrap(scriptInstance),
		game = wrap(game),
		workspace = wrap(game:GetService("Workspace")),
		require = function(target)
			return ModuleRunner.Require(target, game)
		end,
		Color3 = R.Color3,
		ColorSequence = R.ColorSequence,
		ColorSequenceKeypoint = R.ColorSequenceKeypoint,
		NumberSequence = R.NumberSequence,
		NumberSequenceKeypoint = R.NumberSequenceKeypoint,
		NumberRange = R.NumberRange,
		Vector3 = R.Vector3,
		Vector2 = R.Vector2,
		CFrame = R.CFrame,
		UDim = R.UDim,
		UDim2 = R.UDim2,
		Enum = R.Enum,
		Instance = roblox.Instance,
		Random = RandomClass,
		warn = function(...)
			print("[warn]", ...)
		end,
	}
	if hooks.Globals then
		for name, value in hooks.Globals do
			environment[name] = value
		end
	end
	return environment
end

function ModuleRunner.Require(moduleScript: any, game: any): any
	moduleScript = unwrapValue(moduleScript)
	if moduleCache[moduleScript] ~= nil then
		return moduleCache[moduleScript]
	end
	assert(typeof(moduleScript) == "Instance" and moduleScript.ClassName == "ModuleScript", "ModuleRunner.Require expects a ModuleScript")
	local chunk = luau.load(moduleScript.Source, {
		debugName = moduleScript:GetFullName(),
		environment = makeEnvironment(moduleScript, game),
		injectGlobals = true,
	})
	local result = chunk()
	moduleCache[moduleScript] = result
	return result
end

-- Uruchamia Script (np. ServerScriptService.Main) w tym samym środowisku.
function ModuleRunner.RunScript(scriptInstance: any, game: any)
	local chunk = luau.load(scriptInstance.Source, {
		debugName = scriptInstance:GetFullName(),
		environment = makeEnvironment(scriptInstance, game),
		injectGlobals = true,
	})
	chunk()
end

function ModuleRunner.ClearCache()
	table.clear(moduleCache)
end

ModuleRunner.Random = RandomClass

return ModuleRunner
