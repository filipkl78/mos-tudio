--!nonstrict
-- A headless Roblox emulator for integration tests (runs in Lune).
--  * Instances validate every property name AND value type against the real Roblox API
--    (tests/mock/api.luau, generated from luau-lsp's definitions)
--  * signals, attributes, tags, Clone/Destroy/PivotTo/GetBoundingBox...
--  * a virtual clock + cooperative scheduler implementing task.spawn/defer/delay/wait
--  * services: Players, DataStoreService (JSON round-trips), RunService, TweenService,
--    CollectionService, MarketplaceService, MessagingService, HttpService, Debris...
--  * one DataModel shared by a "Server" and a "Client" context. Remotes bridge the two
--    and deep-copy arguments like the network would (functions are rejected).

local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local Api = require("./api")

local Env = {}
Env.Errors = {}
Env.Warnings = {}
Env.Log = {}
Env.Context = "Server"
Env.VerboseWarn = false

local V3, CF, C3 = roblox.Vector3, roblox.CFrame, roblox.Color3

------------------------------------------------------------------------------------------
-- Scheduler + virtual clock
------------------------------------------------------------------------------------------
local now = 0
local EPOCH = 1796000000 -- fixed unix time base (2026-11-29) so tests are deterministic
local queue = {}
local seq = 0
local contexts = setmetatable({}, { __mode = "k" }) -- coroutine -> context

function Env.Now()
	return now
end

local function recordError(msg)
	table.insert(Env.Errors, msg)
	print("\n[ERROR] " .. msg)
end
Env.RecordError = recordError

local function resume(co, ...)
	local prev = Env.Context
	Env.Context = contexts[co] or prev
	local ok, err = coroutine.resume(co, ...)
	Env.Context = prev
	if not ok then
		recordError(tostring(err) .. "\n" .. debug.traceback(co))
	end
end

local function schedule(t, co, args)
	seq += 1
	table.insert(queue, { T = t, S = seq, Co = co, Args = args })
end

local function newThread(fn, context)
	local co = coroutine.create(fn)
	contexts[co] = context or Env.Context
	return co
end

local task = {}
function task.spawn(fn, ...)
	local co = type(fn) == "thread" and fn or newThread(fn)
	resume(co, ...)
	return co
end
function task.defer(fn, ...)
	local co = type(fn) == "thread" and fn or newThread(fn)
	schedule(now, co, table.pack(...))
	return co
end
function task.delay(t, fn, ...)
	local co = type(fn) == "thread" and fn or newThread(fn)
	schedule(now + (t or 0), co, table.pack(...))
	return co
end
function task.wait(t)
	local co = coroutine.running()
	if not contexts[co] then
		error("task.wait called outside of a scheduler thread", 2)
	end
	local start = now
	schedule(now + math.max(t or 0, 1 / 60), co, table.pack())
	coroutine.yield()
	return now - start
end
function task.cancel(co)
	for i = #queue, 1, -1 do
		if queue[i].Co == co then
			table.remove(queue, i)
		end
	end
end
function task.synchronize() end
function task.desynchronize() end
Env.task = task

local frameSignals = {}
local function runDue(limit)
	while true do
		local best, bi = nil, nil
		for i, item in ipairs(queue) do
			if item.T <= limit and (not best or item.T < best.T or (item.T == best.T and item.S < best.S)) then
				best, bi = item, i
			end
		end
		if not best then
			return
		end
		table.remove(queue, bi)
		if best.T > now then
			now = best.T
		end
		if coroutine.status(best.Co) == "suspended" then
			resume(best.Co, table.unpack(best.Args, 1, best.Args.n or #best.Args))
		end
	end
end

-- advance virtual time by `seconds`, running frames of `step` seconds
function Env.Advance(seconds, step)
	step = step or (1 / 20)
	local target = now + seconds
	while now < target - 1e-9 do
		local frameEnd = math.min(now + step, target)
		runDue(frameEnd)
		local dt = frameEnd - now
		now = frameEnd
		for _, sig in ipairs(frameSignals) do
			sig:Fire(dt)
		end
		runDue(now)
	end
end

-- run fn with another context inside the current scheduler thread (must not yield)
function Env.WithContext(ctx, fn, ...)
	local co = coroutine.running()
	local prevCo, prev = contexts[co], Env.Context
	contexts[co] = ctx
	Env.Context = ctx
	local r = table.pack(pcall(fn, ...))
	contexts[co] = prevCo
	Env.Context = prev
	if not r[1] then
		error(r[2], 2)
	end
	return table.unpack(r, 2, r.n)
end

-- run a function inside a scheduler thread of the given context
function Env.Run(context, fn, ...)
	local co = newThread(fn, context)
	resume(co, ...)
	return co
end

------------------------------------------------------------------------------------------
-- Signals
------------------------------------------------------------------------------------------
local SignalMeta = {}
SignalMeta.__index = SignalMeta
local ConnMeta = {}
ConnMeta.__index = ConnMeta

local function newSignal(name)
	return setmetatable({ Name = name or "Signal", Handlers = {} }, SignalMeta)
end
Env.NewSignal = newSignal

function ConnMeta:Disconnect()
	self.Connected = false
	local list = self.Signal.Handlers
	local i = table.find(list, self)
	if i then
		table.remove(list, i)
	end
end
function SignalMeta:Connect(fn)
	assert(type(fn) == "function", "Connect expects a function")
	local c = setmetatable({ Fn = fn, Signal = self, Connected = true, Context = Env.Context }, ConnMeta)
	table.insert(self.Handlers, c)
	-- remote events queue messages until the first listener connects (like Roblox)
	if self.Pending and #self.Pending > 0 then
		local pending = self.Pending
		self.Pending = {}
		for _, args in ipairs(pending) do
			schedule(now, newThread(fn, c.Context), args)
		end
	end
	return c
end
function SignalMeta:Once(fn)
	local c
	c = self:Connect(function(...)
		c:Disconnect()
		fn(...)
	end)
	return c
end
SignalMeta.connect = SignalMeta.Connect
function SignalMeta:Wait()
	local co = coroutine.running()
	local c
	c = self:Connect(function(...)
		c:Disconnect()
		schedule(now, co, table.pack(...))
	end)
	return coroutine.yield()
end
function SignalMeta:Fire(...)
	for _, c in ipairs(table.clone(self.Handlers)) do
		if c.Connected then
			resume(newThread(c.Fn, c.Context), ...)
		end
	end
end

------------------------------------------------------------------------------------------
-- Enums (from the API dump)
------------------------------------------------------------------------------------------
local EnumItemMeta = { __tostring = function(self)
	return "Enum." .. rawget(self.EnumType, "__name") .. "." .. self.Name
end }
local EnumTypeMeta = {}
EnumTypeMeta.__index = function(self, key)
	if key == "GetEnumItems" then
		return function(t)
			return rawget(t, "__items")
		end
	end
	error(tostring(key) .. " is not a valid member of Enum " .. tostring(rawget(self, "__name")), 2)
end
local Enum = {}
for name, items in pairs(Api.Enums) do
	local et = setmetatable({ __name = name, __items = {} }, EnumTypeMeta)
	for i, itemName in ipairs(items) do
		local item = setmetatable({ Name = itemName, Value = i - 1, EnumType = et }, EnumItemMeta)
		rawset(et, itemName, item)
		table.insert(et.__items, item)
	end
	Enum[name] = et
end
setmetatable(Enum, { __index = function(_, k)
	error("Enum " .. tostring(k) .. " does not exist", 2)
end })
Env.Enum = Enum

------------------------------------------------------------------------------------------
-- Instances
------------------------------------------------------------------------------------------
local INST = setmetatable({}, { __mode = "k" })
local InstMeta = {}
local memberCache = {}

local function memberOf(class, key)
	local ck = class .. "." .. key
	local cached = memberCache[ck]
	if cached ~= nil then
		return cached[1], cached[2]
	end
	local c = class
	while c do
		local def = Api.Classes[c]
		if not def then
			break
		end
		if def.Props[key] then
			memberCache[ck] = { "Prop", def.Props[key] }
			return "Prop", def.Props[key]
		elseif def.Methods[key] then
			memberCache[ck] = { "Method" }
			return "Method"
		elseif def.Events[key] then
			memberCache[ck] = { "Event" }
			return "Event"
		end
		c = def.P
	end
	memberCache[ck] = { false }
	return false
end

local function isA(class, target)
	local c = class
	while c do
		if c == target then
			return true
		end
		local def = Api.Classes[c]
		c = def and def.P
	end
	return false
end

local function data(inst)
	return rawget(inst, "__")
end

local DATATYPES = {
	Vector3 = true, CFrame = true, Color3 = true, UDim2 = true, UDim = true, Vector2 = true, NumberRange = true,
	NumberSequence = true, ColorSequence = true, Rect = true, Font = true, BrickColor = true, Faces = true, Axes = true,
	Ray = true, PhysicalProperties = true, Region3 = true,
}

local realTypeof = typeof
local function mockTypeof(v)
	if type(v) == "table" then
		if INST[v] then
			return "Instance"
		end
		local mt = getmetatable(v)
		if mt == SignalMeta then
			return "RBXScriptSignal"
		elseif mt == ConnMeta then
			return "RBXScriptConnection"
		elseif mt == EnumItemMeta then
			return "EnumItem"
		elseif mt == EnumTypeMeta then
			return "Enum"
		elseif rawget(v, "__TweenInfo") then
			return "TweenInfo"
		end
		return "table"
	end
	return realTypeof(v)
end
Env.typeof = mockTypeof

local function typeError(inst, key, ptype, value)
	error(("Invalid value for %s.%s (expected %s, got %s %s)"):format(data(inst).Class, key, ptype, mockTypeof(value), tostring(value)), 3)
end

local function checkType(inst, key, ptype, value)
	local optional = string.sub(ptype, -1) == "?"
	local t = optional and string.sub(ptype, 1, -2) or ptype
	if value == nil then
		return -- nil is allowed for instance refs; Roblox errors for value types, but keep lenient
	end
	if t == "number" or t == "boolean" or t == "string" then
		if type(value) ~= t then
			typeError(inst, key, ptype, value)
		end
	elseif t == "Content" or t == "ContentId" then
		if type(value) ~= "string" then
			typeError(inst, key, ptype, value)
		end
	elseif string.sub(t, 1, 4) == "Enum" and Api.Enums[string.sub(t, 5)] then
		local tv = mockTypeof(value)
		if tv ~= "EnumItem" or rawget(value.EnumType, "__name") ~= string.sub(t, 5) then
			typeError(inst, key, ptype, value)
		end
	elseif DATATYPES[t] then
		if mockTypeof(value) ~= t then
			typeError(inst, key, ptype, value)
		end
	elseif Api.Classes[t] then
		if not INST[value] or not isA(data(value).Class, t) then
			typeError(inst, key, ptype, value)
		end
	end
end

local DEFAULTS = {
	BasePart = { Size = V3.new(4, 1, 2), Color = C3.fromRGB(163, 162, 165), Transparency = 0, CFrame = CF.new(), Anchored = false, CanCollide = true, CanQuery = true, CanTouch = true, Reflectance = 0 },
	GuiObject = { Visible = true, BackgroundTransparency = 0, Size = roblox.UDim2.new(), Position = roblox.UDim2.new() },
	GuiBase2d = { AbsoluteSize = roblox.Vector2.new(100, 40), AbsolutePosition = roblox.Vector2.zero },
	LayerCollector = { Enabled = true },
	TextLabel = { Text = "Label", TextTransparency = 0, TextStrokeTransparency = 1 },
	TextButton = { Text = "Button", TextTransparency = 0, TextStrokeTransparency = 1 },
	TextBox = { Text = "", TextTransparency = 0 },
	Camera = { ViewportSize = roblox.Vector2.new(1280, 720), FieldOfView = 70, CFrame = CF.new(0, 10, 20) },
	Humanoid = { Health = 100, MaxHealth = 100, HipHeight = 2, WalkSpeed = 16 },
	Sound = { Volume = 0.5, PlaybackSpeed = 1 },
	UIScale = { Scale = 1 },
	UIStroke = { Thickness = 1, Enabled = true },
	ParticleEmitter = { Enabled = true },
	Light = { Enabled = true },
	SurfaceGui = { Face = nil },
	Beam = { Enabled = true },
}
-- Roblox defaults that differ from "first enum item / zero" (matter for rendering fidelity)
do
	local E = Enum
	local white = C3.new(1, 1, 1)
	local function merge(cls, t)
		DEFAULTS[cls] = DEFAULTS[cls] or {}
		for k, v in pairs(t) do
			DEFAULTS[cls][k] = v
		end
	end
	merge("BasePart", { Material = E.Material.Plastic, CastShadow = true, TopSurface = E.SurfaceType.Smooth, BottomSurface = E.SurfaceType.Smooth })
	merge("Part", { Shape = E.PartType.Block })
	merge("SpawnLocation", { Shape = E.PartType.Block })
	merge("SpecialMesh", { Scale = V3.new(1, 1, 1), MeshType = E.MeshType.Head })
	merge("GuiObject", {
		BackgroundColor3 = C3.fromRGB(163, 162, 165), BorderColor3 = C3.fromRGB(27, 42, 53), BorderSizePixel = 1,
		ZIndex = 1, AnchorPoint = roblox.Vector2.zero, Active = false, Interactable = true,
	})
	for _, cls in ipairs({ "TextLabel", "TextButton", "TextBox" }) do
		merge(cls, {
			TextColor3 = C3.fromRGB(27, 42, 53), TextSize = 14, Font = E.Font.Legacy,
			TextXAlignment = E.TextXAlignment.Center, TextYAlignment = E.TextYAlignment.Center,
			TextStrokeColor3 = C3.new(0, 0, 0), LineHeight = 1, MaxVisibleGraphemes = -1,
		})
	end
	merge("TextButton", { AutoButtonColor = true })
	merge("ImageButton", { AutoButtonColor = true })
	for _, cls in ipairs({ "ImageLabel", "ImageButton" }) do
		merge(cls, { ImageColor3 = white, ImageTransparency = 0, ScaleType = E.ScaleType.Stretch, SliceScale = 1 })
	end
	merge("ScrollingFrame", {
		ScrollBarThickness = 12, ScrollingDirection = E.ScrollingDirection.XY, ScrollingEnabled = true,
		CanvasSize = roblox.UDim2.new(0, 0, 2, 0), ScrollBarImageColor3 = white, ScrollBarImageTransparency = 0,
		ElasticBehavior = E.ElasticBehavior.WhenScrollable, VerticalScrollBarInset = E.ScrollBarInset.None,
		HorizontalScrollBarInset = E.ScrollBarInset.None, AutomaticCanvasSize = E.AutomaticSize.None,
		ClipsDescendants = true,
	})
	merge("UIListLayout", {
		FillDirection = E.FillDirection.Vertical, SortOrder = E.SortOrder.LayoutOrder,
		HorizontalAlignment = E.HorizontalAlignment.Left, VerticalAlignment = E.VerticalAlignment.Top,
		Padding = roblox.UDim.new(0, 0),
	})
	merge("UIGridLayout", {
		FillDirection = E.FillDirection.Horizontal, SortOrder = E.SortOrder.LayoutOrder,
		HorizontalAlignment = E.HorizontalAlignment.Left, VerticalAlignment = E.VerticalAlignment.Top,
		CellSize = roblox.UDim2.fromOffset(100, 100), CellPadding = roblox.UDim2.fromOffset(5, 5),
		StartCorner = E.StartCorner.TopLeft, FillDirectionMaxCells = 0,
	})
	merge("UICorner", { CornerRadius = roblox.UDim.new(0, 8) })
	merge("UIStroke", { Color = C3.new(0, 0, 0), Transparency = 0, ApplyStrokeMode = E.ApplyStrokeMode.Contextual, LineJoinMode = E.LineJoinMode.Round })
	merge("UIGradient", { Color = roblox.ColorSequence.new(white), Transparency = roblox.NumberSequence.new(0), Enabled = true })
	merge("UITextSizeConstraint", { MaxTextSize = 100, MinTextSize = 1 })
	merge("UISizeConstraint", { MinSize = roblox.Vector2.zero, MaxSize = roblox.Vector2.new(math.huge, math.huge) })
	merge("UIAspectRatioConstraint", { AspectRatio = 1, AspectType = E.AspectType.FitWithinMaxSize, DominantAxis = E.DominantAxis.Width })
	merge("ScreenGui", { DisplayOrder = 0, ZIndexBehavior = E.ZIndexBehavior.Sibling, ScreenInsets = E.ScreenInsets.CoreUISafeInsets })
	merge("BillboardGui", { MaxDistance = math.huge, LightInfluence = 1 })
	merge("SurfaceGui", { PixelsPerStud = 50, SizingMode = E.SurfaceGuiSizingMode.FixedSize, LightInfluence = 1 })
	merge("PointLight", { Range = 8, Brightness = 1, Color = white })
	merge("SpotLight", { Range = 16, Brightness = 1, Color = white, Angle = 90 })
	merge("SurfaceLight", { Range = 16, Brightness = 1, Color = white, Angle = 90 })
	merge("ViewportFrame", { ImageColor3 = white, ImageTransparency = 0, Ambient = C3.fromRGB(200, 200, 200), LightColor = C3.fromRGB(140, 140, 140), LightDirection = V3.new(-1, -1, -1) })
	merge("Camera", { FieldOfView = 70 })
	merge("Model", { ModelStreamingMode = E.ModelStreamingMode.Default })
end

local function defaultFor(class, key, ptype)
	local c = class
	while c do
		local d = DEFAULTS[c]
		if d and d[key] ~= nil then
			return d[key]
		end
		local def = Api.Classes[c]
		c = def and def.P
	end
	local t = ptype and string.gsub(ptype, "%?$", "") or ""
	if t == "number" then
		return 0
	elseif t == "boolean" then
		return false
	elseif t == "string" or t == "Content" then
		return ""
	elseif t == "Vector3" then
		return V3.zero
	elseif t == "CFrame" then
		return CF.new()
	elseif t == "Color3" then
		return C3.new(1, 1, 1)
	elseif t == "UDim2" then
		return roblox.UDim2.new()
	elseif t == "UDim" then
		return roblox.UDim.new()
	elseif t == "Vector2" then
		return roblox.Vector2.zero
	elseif string.sub(t, 1, 4) == "Enum" and Enum[string.sub(t, 5)] then
		local ok, items = pcall(function()
			return rawget(Enum[string.sub(t, 5)], "__items")
		end)
		return ok and items and items[1] or nil
	end
	return nil
end

local Methods = {}
local Overrides = {} -- [className] = { [method] = fn }
Env.Overrides = Overrides

local function signalOf(inst, name)
	local d = data(inst)
	local s = d.Signals[name]
	if not s then
		s = newSignal(d.Class .. "." .. name)
		d.Signals[name] = s
	end
	return s
end
Env.SignalOf = signalOf

local function isInGame(inst)
	local p = inst
	while p do
		if p == Env.game then
			return true
		end
		p = data(p).Parent
	end
	return false
end

local tagged = {} -- [tag] = set
local tagAdded = {}

local function setParent(inst, parent)
	local d = data(inst)
	if d.Destroyed and parent ~= nil then
		error("The Parent property of " .. d.Props.Name .. " is locked (destroyed)", 3)
	end
	if parent ~= nil and not INST[parent] then
		error("Parent must be an Instance (got " .. mockTypeof(parent) .. ")", 3)
	end
	if parent == inst then
		error("Attempt to set " .. d.Props.Name .. " as its own parent", 3)
	end
	local old = d.Parent
	if old == parent then
		return
	end
	if old then
		local od = data(old)
		local i = table.find(od.Children, inst)
		if i then
			table.remove(od.Children, i)
		end
		if od.Signals.ChildRemoved then
			od.Signals.ChildRemoved:Fire(inst)
		end
	end
	d.Parent = parent
	if parent then
		table.insert(data(parent).Children, inst)
		local pd = data(parent)
		if pd.Signals.ChildAdded then
			pd.Signals.ChildAdded:Fire(inst)
		end
		local a = parent
		while a do
			local ad = data(a)
			if ad.Signals.DescendantAdded then
				ad.Signals.DescendantAdded:Fire(inst)
			end
			a = ad.Parent
		end
		-- tags: fire added signals when entering the DataModel
		for tag in pairs(d.Tags) do
			if tagAdded[tag] and isInGame(inst) then
				tagAdded[tag]:Fire(inst)
			end
		end
	end
	if d.Signals.AncestryChanged then
		d.Signals.AncestryChanged:Fire(inst, parent)
	end
end

InstMeta.__index = function(self, key)
	local d = rawget(self, "__")
	if key == "Parent" then
		return d.Parent
	elseif key == "Name" then
		return d.Props.Name
	elseif key == "ClassName" then
		return d.Class
	end
	local ov = Overrides[d.Class]
	if ov and ov[key] then
		return ov[key]
	end
	local kind, ptype = memberOf(d.Class, key)
	if kind == "Method" then
		if d.Callbacks[key] then
			return d.Callbacks[key]
		end
		local m = Methods[key]
		if m then
			return m
		end
		return function()
			return nil
		end
	elseif kind == "Event" then
		return signalOf(self, key)
	elseif kind == "Prop" then
		if key == "Position" and isA(d.Class, "BasePart") then
			return (d.Props.CFrame or CF.new()).Position
		end
		local v = d.Props[key]
		if v == nil then
			v = defaultFor(d.Class, key, ptype)
		end
		return v
	end
	for _, child in ipairs(d.Children) do
		if data(child).Props.Name == key then
			return child
		end
	end
	error(("%s is not a valid member of %s \"%s\""):format(tostring(key), d.Class, tostring(d.Props.Name)), 2)
end

InstMeta.__newindex = function(self, key, value)
	local d = rawget(self, "__")
	if key == "Parent" then
		setParent(self, value)
		return
	end
	if key == "Name" then
		if type(value) ~= "string" then
			error("Name must be a string", 2)
		end
		d.Props.Name = value
		return
	end
	local kind, ptype = memberOf(d.Class, key)
	if kind == "Method" and type(value) == "function" then
		d.Callbacks[key] = value -- callbacks like OnServerInvoke / ProcessReceipt
		return
	end
	if kind ~= "Prop" then
		error(("Unable to assign property %s. Property does not exist on %s"):format(tostring(key), d.Class), 2)
	end
	checkType(self, key, ptype, value)
	if key == "Position" and isA(d.Class, "BasePart") then
		local cf = d.Props.CFrame or CF.new()
		d.Props.CFrame = CF.new(value) * cf.Rotation
	else
		d.Props[key] = value
	end
	local ps = d.PropSignals[key]
	if ps then
		ps:Fire()
	end
	if d.Signals.Changed then
		d.Signals.Changed:Fire(key)
	end
end

InstMeta.__tostring = function(self)
	return data(self).Props.Name
end

local function newInstance(className)
	if not Api.Classes[className] then
		error("Unable to create an Instance of type \"" .. tostring(className) .. "\"", 2)
	end
	local inst = setmetatable({ __ = { Class = className, Props = { Name = className }, Children = {}, Attributes = {}, Tags = {}, Signals = {}, PropSignals = {}, AttrSignals = {}, Callbacks = {} } }, InstMeta)
	INST[inst] = true
	Env.InstanceCount = (Env.InstanceCount or 0) + 1
	return inst
end
Env.NewInstance = newInstance

local Instance = {}
function Instance.new(className, parent)
	local inst = newInstance(className)
	if parent then
		inst.Parent = parent
	end
	return inst
end
Env.Instance = Instance

-- generic methods ---------------------------------------------------------------------
function Methods.GetChildren(self)
	return table.clone(data(self).Children)
end
function Methods.GetDescendants(self)
	local out = {}
	local function walk(i)
		for _, c in ipairs(data(i).Children) do
			table.insert(out, c)
			walk(c)
		end
	end
	walk(self)
	return out
end
function Methods.FindFirstChild(self, name, recursive)
	for _, c in ipairs(data(self).Children) do
		if data(c).Props.Name == name then
			return c
		end
	end
	if recursive then
		for _, c in ipairs(data(self).Children) do
			local f = Methods.FindFirstChild(c, name, true)
			if f then
				return f
			end
		end
	end
	return nil
end
function Methods.FindFirstChildOfClass(self, cls)
	for _, c in ipairs(data(self).Children) do
		if data(c).Class == cls then
			return c
		end
	end
	return nil
end
function Methods.FindFirstChildWhichIsA(self, cls, recursive)
	for _, c in ipairs(data(self).Children) do
		if isA(data(c).Class, cls) then
			return c
		end
	end
	if recursive then
		for _, c in ipairs(data(self).Children) do
			local f = Methods.FindFirstChildWhichIsA(c, cls, true)
			if f then
				return f
			end
		end
	end
	return nil
end
function Methods.FindFirstAncestor(self, name)
	local p = data(self).Parent
	while p do
		if data(p).Props.Name == name then
			return p
		end
		p = data(p).Parent
	end
	return nil
end
function Methods.FindFirstAncestorWhichIsA(self, cls)
	local p = data(self).Parent
	while p do
		if isA(data(p).Class, cls) then
			return p
		end
		p = data(p).Parent
	end
	return nil
end
Methods.FindFirstAncestorOfClass = Methods.FindFirstAncestorWhichIsA
function Methods.WaitForChild(self, name, timeout)
	local c = Methods.FindFirstChild(self, name)
	if c then
		return c
	end
	local limit = timeout or 20
	local start = now
	while now - start < limit do
		task.wait(0.1)
		c = Methods.FindFirstChild(self, name)
		if c then
			return c
		end
	end
	if not timeout then
		recordError(("Infinite yield: WaitForChild(\"%s\") on %s"):format(name, Methods.GetFullName(self)))
	end
	return nil
end
function Methods.IsA(self, cls)
	return isA(data(self).Class, cls)
end
function Methods.IsDescendantOf(self, ancestor)
	local p = data(self).Parent
	while p do
		if p == ancestor then
			return true
		end
		p = data(p).Parent
	end
	return false
end
function Methods.IsAncestorOf(self, desc)
	return Methods.IsDescendantOf(desc, self)
end
function Methods.GetFullName(self)
	local parts = {}
	local p = self
	while p and p ~= Env.game do
		table.insert(parts, 1, data(p).Props.Name)
		p = data(p).Parent
	end
	return table.concat(parts, ".")
end
function Methods.Destroy(self)
	local d = data(self)
	for _, c in ipairs(table.clone(d.Children)) do
		Methods.Destroy(c)
	end
	if d.Signals.Destroying then
		d.Signals.Destroying:Fire()
	end
	setParent(self, nil)
	d.Destroyed = true
	for tag in pairs(d.Tags) do
		if tagged[tag] then
			tagged[tag][self] = nil
		end
	end
end
function Methods.ClearAllChildren(self)
	for _, c in ipairs(table.clone(data(self).Children)) do
		Methods.Destroy(c)
	end
end
function Methods.Clone(self)
	local d = data(self)
	local copy = newInstance(d.Class)
	local cd = data(copy)
	for k, v in pairs(d.Props) do
		cd.Props[k] = v
	end
	for k, v in pairs(d.Attributes) do
		cd.Attributes[k] = v
	end
	for k in pairs(d.Tags) do
		cd.Tags[k] = true
	end
	for _, c in ipairs(d.Children) do
		local cc = Methods.Clone(c)
		setParent(cc, copy)
	end
	return copy
end
local ATTR_TYPES = { boolean = true, number = true, string = true, Vector3 = true, Vector2 = true, Color3 = true, CFrame = true, UDim = true, UDim2 = true, NumberRange = true, NumberSequence = true, ColorSequence = true, Rect = true, BrickColor = true, EnumItem = true, Font = true }
function Methods.SetAttribute(self, name, value)
	if type(name) ~= "string" then
		error("Attribute name must be a string", 2)
	end
	if value ~= nil and not ATTR_TYPES[mockTypeof(value)] then
		error(("SetAttribute(%s): %s is not a supported attribute type"):format(name, mockTypeof(value)), 2)
	end
	local d = data(self)
	if d.Attributes[name] == value then
		return
	end
	d.Attributes[name] = value
	local s = d.AttrSignals[name]
	if s then
		s:Fire()
	end
	if d.Signals.AttributeChanged then
		d.Signals.AttributeChanged:Fire(name)
	end
end
function Methods.GetAttribute(self, name)
	return data(self).Attributes[name]
end
function Methods.GetAttributes(self)
	return table.clone(data(self).Attributes)
end
function Methods.GetAttributeChangedSignal(self, name)
	local d = data(self)
	d.AttrSignals[name] = d.AttrSignals[name] or newSignal("Attr." .. name)
	return d.AttrSignals[name]
end
function Methods.GetPropertyChangedSignal(self, prop)
	local d = data(self)
	if memberOf(d.Class, prop) ~= "Prop" then
		error(prop .. " is not a valid property name", 2)
	end
	d.PropSignals[prop] = d.PropSignals[prop] or newSignal("Prop." .. prop)
	return d.PropSignals[prop]
end
function Methods.AddTag(self, tag)
	data(self).Tags[tag] = true
	tagged[tag] = tagged[tag] or setmetatable({}, { __mode = "k" })
	tagged[tag][self] = true
end
function Methods.HasTag(self, tag)
	return data(self).Tags[tag] == true
end
function Methods.RemoveTag(self, tag)
	data(self).Tags[tag] = nil
	if tagged[tag] then
		tagged[tag][self] = nil
	end
end
function Methods.GetTags(self)
	local out = {}
	for t in pairs(data(self).Tags) do
		table.insert(out, t)
	end
	return out
end

-- geometry ------------------------------------------------------------------------------
local function partsOf(model)
	local out = {}
	for _, dsc in ipairs(Methods.GetDescendants(model)) do
		if isA(data(dsc).Class, "BasePart") then
			table.insert(out, dsc)
		end
	end
	return out
end
function Methods.GetBoundingBox(self)
	local parts = partsOf(self)
	if #parts == 0 then
		return CF.new(), V3.zero
	end
	local minV, maxV = V3.new(math.huge, math.huge, math.huge), V3.new(-math.huge, -math.huge, -math.huge)
	for _, p in ipairs(parts) do
		local pd = data(p).Props
		local pos = (pd.CFrame or CF.new()).Position
		local half = (pd.Size or V3.new(4, 1, 2)) / 2
		local r = half.Magnitude
		minV = V3.new(math.min(minV.X, pos.X - r), math.min(minV.Y, pos.Y - r), math.min(minV.Z, pos.Z - r))
		maxV = V3.new(math.max(maxV.X, pos.X + r), math.max(maxV.Y, pos.Y + r), math.max(maxV.Z, pos.Z + r))
	end
	return CF.new((minV + maxV) / 2), maxV - minV
end
function Methods.GetExtentsSize(self)
	local _, s = Methods.GetBoundingBox(self)
	return s
end
function Methods.GetPivot(self)
	local d = data(self)
	if isA(d.Class, "BasePart") then
		return d.Props.CFrame or CF.new()
	end
	local pp = d.Props.PrimaryPart
	if pp then
		return data(pp).Props.CFrame or CF.new()
	end
	local cf = Methods.GetBoundingBox(self)
	return cf
end
function Methods.PivotTo(self, cf)
	if mockTypeof(cf) ~= "CFrame" then
		error("PivotTo expects a CFrame", 2)
	end
	local d = data(self)
	if isA(d.Class, "BasePart") then
		d.Props.CFrame = cf
		return
	end
	local pivot = Methods.GetPivot(self)
	local delta = cf * pivot:Inverse()
	for _, p in ipairs(partsOf(self)) do
		local pd = data(p).Props
		pd.CFrame = delta * (pd.CFrame or CF.new())
	end
end
function Methods.BulkMoveTo(_self, parts, cframes)
	for i, p in ipairs(parts) do
		if not INST[p] then
			error("BulkMoveTo: invalid part at index " .. i, 2)
		end
		if mockTypeof(cframes[i]) ~= "CFrame" then
			error("BulkMoveTo: invalid CFrame at index " .. i, 2)
		end
		data(p).Props.CFrame = cframes[i]
	end
end

-- misc no-ops / simple behaviour
function Methods.Play(self)
	local d = data(self)
	if d.Class == "Tween" then
		for k, v in pairs(d.Goal or {}) do
			d.Target[k] = v
		end
		task.defer(function()
			signalOf(self, "Completed"):Fire(Enum.PlaybackState.Completed)
		end)
	end
end
function Methods.Emit() end
function Methods.Stop() end
function Methods.Cancel() end
function Methods.Pause() end

------------------------------------------------------------------------------------------
-- Network copy (emulates remote serialization)
------------------------------------------------------------------------------------------
local function netCopy(v, seen, path)
	local t = type(v)
	if t == "function" or t == "thread" then
		error("Remote argument cannot be a " .. t .. " (at " .. (path or "?") .. ")", 3)
	end
	if t ~= "table" or INST[v] or getmetatable(v) == EnumItemMeta then
		return v
	end
	seen = seen or {}
	if seen[v] then
		error("Cyclic table sent over a remote (at " .. (path or "?") .. ")", 3)
	end
	seen[v] = true
	local out = {}
	local hasNum, hasStr = false, false
	for k, val in pairs(v) do
		if type(k) == "number" then
			hasNum = true
		elseif type(k) == "string" then
			hasStr = true
		else
			error("Remote table key of type " .. type(k) .. " (at " .. (path or "?") .. ")", 3)
		end
		out[k] = netCopy(val, seen, (path or "") .. "." .. tostring(k))
	end
	if hasNum and hasStr then
		table.insert(Env.Warnings, "Mixed table sent over a remote at " .. (path or "?") .. " (numeric keys would be lost)")
	end
	seen[v] = nil
	return out
end
Env.NetCopy = netCopy

local function copyArgs(...)
	local n = select("#", ...)
	local args = { ... }
	for i = 1, n do
		args[i] = netCopy(args[i], nil, "arg" .. i)
	end
	return table.unpack(args, 1, n)
end

Env.ClientPlayer = nil
Env.Sent = {} -- recorded FireClient messages: { Remote, Args }

Overrides.RemoteEvent = {
	FireServer = function(self, ...)
		local player = Env.ClientPlayer
		local args = table.pack(copyArgs(...))
		local sig = signalOf(self, "OnServerEvent")
		for _, c in ipairs(table.clone(sig.Handlers)) do
			if c.Connected then
				resume(newThread(c.Fn, "Server"), player, table.unpack(args, 1, args.n))
			end
		end
	end,
	FireClient = function(self, player, ...)
		if not INST[player] then
			error("FireClient: player argument must be a Player", 2)
		end
		local args = table.pack(copyArgs(...))
		table.insert(Env.Sent, { Remote = data(self).Props.Name, Player = player, Args = args })
		if player == Env.ClientPlayer then
			local sig = signalOf(self, "OnClientEvent")
			if #sig.Handlers == 0 then
				sig.Pending = sig.Pending or {}
				table.insert(sig.Pending, args)
				return
			end
			for _, c in ipairs(table.clone(sig.Handlers)) do
				if c.Connected then
					resume(newThread(c.Fn, "Client"), table.unpack(args, 1, args.n))
				end
			end
		end
	end,
	FireAllClients = function(self, ...)
		if Env.ClientPlayer then
			Overrides.RemoteEvent.FireClient(self, Env.ClientPlayer, ...)
		end
	end,
}
Overrides.RemoteFunction = {
	InvokeServer = function(self, ...)
		local cb = data(self).Callbacks.OnServerInvoke
		if not cb then
			error("InvokeServer: no OnServerInvoke callback", 2)
		end
		local args = table.pack(copyArgs(...))
		local prev = Env.Context
		Env.Context = "Server"
		local co = coroutine.running()
		contexts[co] = "Server"
		local results = table.pack(pcall(cb, Env.ClientPlayer, table.unpack(args, 1, args.n)))
		contexts[co] = prev
		Env.Context = prev
		if not results[1] then
			error("OnServerInvoke errored: " .. tostring(results[2]), 2)
		end
		return copyArgs(table.unpack(results, 2, results.n))
	end,
}
-- server-side helper used by tests to call actions as any player
function Env.InvokeAs(remote, player, ...)
	local cb = data(remote).Callbacks.OnServerInvoke
	local args = table.pack(copyArgs(...))
	return netCopy(cb(player, table.unpack(args, 1, args.n)))
end

------------------------------------------------------------------------------------------
-- DataModel + services
------------------------------------------------------------------------------------------
local game = newInstance("DataModel")
data(game).Props.Name = "Game"
data(game).Props.JobId = "test-job-" .. tostring(math.random(1000, 9999))
Env.game = game
local services = {}

local function service(className, name)
	if services[className] then
		return services[className]
	end
	local s = newInstance(className)
	data(s).Props.Name = name or className
	setParent(s, game)
	services[className] = s
	return s
end

Overrides.DataModel = {
	GetService = function(_self, name)
		if name == "Workspace" then
			return services.Workspace
		end
		local s = services[name]
		if not s then
			if not Api.Classes[name] then
				error("'" .. tostring(name) .. "' is not a valid Service name", 2)
			end
			s = service(name)
		end
		return s
	end,
	BindToClose = function(_self, fn)
		table.insert(Env.CloseCallbacks, fn)
	end,
}
Env.CloseCallbacks = {}

local workspace = service("Workspace")
local camera = newInstance("Camera")
setParent(camera, workspace)
data(workspace).Props.CurrentCamera = camera
for _, name in ipairs({ "ReplicatedStorage", "ServerStorage", "ServerScriptService", "Lighting", "SoundService", "StarterGui", "StarterPlayer", "Players", "RunService", "UserInputService", "GuiService", "TweenService", "CollectionService", "ProximityPromptService", "MarketplaceService", "MessagingService", "DataStoreService", "HttpService", "Debris", "ContextActionService", "TextChatService" }) do
	service(name)
end
Env.workspace = workspace

-- RunService --------------------------------------------------------------------------
table.insert(frameSignals, signalOf(services.RunService, "Stepped"))
table.insert(frameSignals, signalOf(services.RunService, "Heartbeat"))
table.insert(frameSignals, signalOf(services.RunService, "RenderStepped"))
local renderBindings = {}
Overrides.RunService = {
	IsServer = function()
		return Env.Context == "Server"
	end,
	IsClient = function()
		return Env.Context == "Client"
	end,
	IsStudio = function()
		return true
	end,
	IsRunning = function()
		return true
	end,
	BindToRenderStep = function(_self, name, _priority, fn)
		renderBindings[name] = signalOf(services.RunService, "RenderStepped"):Connect(fn)
	end,
	UnbindFromRenderStep = function(_self, name)
		if renderBindings[name] then
			renderBindings[name]:Disconnect()
		end
	end,
}

-- Players -----------------------------------------------------------------------------
local players = services.Players
Overrides.Players = {
	GetPlayers = function()
		local out = {}
		for _, c in ipairs(data(players).Children) do
			if data(c).Class == "Player" then
				table.insert(out, c)
			end
		end
		return out
	end,
	GetPlayerByUserId = function(_self, id)
		for _, c in ipairs(data(players).Children) do
			if data(c).Class == "Player" and data(c).Props.UserId == id then
				return c
			end
		end
		return nil
	end,
	GetUserThumbnailAsync = function()
		return "rbxthumb://type=AvatarHeadShot&id=1&w=100&h=100", true
	end,
	GetNameFromUserIdAsync = function(_self, id)
		return "Player" .. tostring(id)
	end,
}
-- LocalPlayer depends on the running context
local playersMeta = getmetatable(players)
local origIndex = playersMeta.__index
Env.PlayersIndex = origIndex

Overrides.Player = {
	Kick = function(self, msg)
		table.insert(Env.Log, "Kicked " .. data(self).Props.Name .. ": " .. tostring(msg))
		data(self).Kicked = msg or true
	end,
	GetNetworkPing = function()
		return 0.05
	end,
	RequestStreamAroundAsync = function() end,
}

-- DataStoreService ------------------------------------------------------------------------
local stores = {}
Env.Stores = stores
local function makeStore(name, ordered)
	if stores[name] then
		return stores[name]
	end
	local st = { Name = name, Data = {}, Ordered = ordered, Calls = 0 }
	function st:UpdateAsync(key, fn)
		self.Calls += 1
		local raw = self.Data[key]
		local old = raw and serde.decode("json", raw) or nil
		local new = fn(old)
		if new ~= nil then
			self.Data[key] = serde.encode("json", new)
		end
		return new
	end
	function st:GetAsync(key)
		self.Calls += 1
		local raw = self.Data[key]
		return raw and serde.decode("json", raw) or nil
	end
	function st:SetAsync(key, value)
		self.Calls += 1
		if ordered and (type(value) ~= "number" or value % 1 ~= 0) then
			error("OrderedDataStore values must be integers (got " .. tostring(value) .. ")")
		end
		self.Data[key] = serde.encode("json", value)
	end
	function st:RemoveAsync(key)
		self.Data[key] = nil
	end
	function st:GetSortedAsync(ascending, pageSize)
		local list = {}
		for k, raw in pairs(self.Data) do
			table.insert(list, { key = k, value = serde.decode("json", raw) })
		end
		table.sort(list, function(a, b)
			if ascending then
				return a.value < b.value
			end
			return a.value > b.value
		end)
		local page = {}
		for i = 1, math.min(pageSize, #list) do
			page[i] = list[i]
		end
		return { GetCurrentPage = function()
			return page
		end, IsFinished = true, AdvanceToNextPageAsync = function() end }
	end
	stores[name] = st
	return st
end
Overrides.DataStoreService = {
	GetDataStore = function(_self, name)
		return makeStore(name, false)
	end,
	GetOrderedDataStore = function(_self, name)
		return makeStore("ODS_" .. name, true)
	end,
	GetRequestBudgetForRequestType = function()
		return 100
	end,
}

-- Other services ------------------------------------------------------------------------
Overrides.HttpService = {
	JSONEncode = function(_self, v)
		return serde.encode("json", v)
	end,
	JSONDecode = function(_self, s)
		return serde.decode("json", s)
	end,
	GenerateGUID = function()
		seq += 1
		return "guid-" .. seq
	end,
}
Overrides.MessagingService = {
	SubscribeAsync = function()
		return { Disconnect = function() end }
	end,
	PublishAsync = function(_self, topic, msg)
		netCopy(msg)
		table.insert(Env.Log, "Published " .. topic)
	end,
}
Overrides.MarketplaceService = {
	UserOwnsGamePassAsync = function()
		return false
	end,
	PromptGamePassPurchase = function(_self, _p, id)
		table.insert(Env.Log, "PromptGamePass " .. tostring(id))
	end,
	PromptProductPurchase = function(_self, _p, id)
		table.insert(Env.Log, "PromptProduct " .. tostring(id))
	end,
}
Overrides.Debris = {
	AddItem = function(_self, item, t)
		task.delay(t or 10, function()
			if INST[item] and not data(item).Destroyed then
				Methods.Destroy(item)
			end
		end)
	end,
}
Overrides.StarterGui = { SetCoreGuiEnabled = function() end, SetCore = function() end }
Overrides.CollectionService = {
	AddTag = function(_self, inst, tag)
		Methods.AddTag(inst, tag)
		if tagAdded[tag] and isInGame(inst) then
			tagAdded[tag]:Fire(inst)
		end
	end,
	GetTagged = function(_self, tag)
		local out = {}
		for inst in pairs(tagged[tag] or {}) do
			if isInGame(inst) and not data(inst).Destroyed then
				table.insert(out, inst)
			end
		end
		return out
	end,
	GetInstanceAddedSignal = function(_self, tag)
		tagAdded[tag] = tagAdded[tag] or newSignal("Tag." .. tag)
		return tagAdded[tag]
	end,
	GetInstanceRemovedSignal = function(_self, tag)
		return newSignal("TagRemoved." .. tag)
	end,
	HasTag = function(_self, inst, tag)
		return Methods.HasTag(inst, tag)
	end,
}
Overrides.TweenService = {
	Create = function(_self, obj, info, goal)
		if not INST[obj] then
			error("TweenService:Create expects an Instance", 2)
		end
		if mockTypeof(info) ~= "TweenInfo" then
			error("TweenService:Create expects a TweenInfo", 2)
		end
		-- validate goal properties now (Roblox errors on Create for invalid props)
		for k, v in pairs(goal) do
			local kind, ptype = memberOf(data(obj).Class, k)
			if kind ~= "Prop" then
				error(("TweenService:Create no property named '%s' for %s"):format(k, data(obj).Class), 2)
			end
			checkType(obj, k, ptype, v)
		end
		local tw = newInstance("Tween")
		data(tw).Goal = goal
		data(tw).Target = obj
		return tw
	end,
}
Overrides.UserInputService = {
	GetMouseLocation = function()
		return roblox.Vector2.zero
	end,
	IsKeyDown = function()
		return false
	end,
}
data(services.UserInputService).Props.KeyboardEnabled = true
data(services.UserInputService).Props.MouseEnabled = true

------------------------------------------------------------------------------------------
-- Players and characters for tests
------------------------------------------------------------------------------------------
local nextUserId = 1000
function Env.CreatePlayer(name, userId, isClient)
	nextUserId += 1
	local p = newInstance("Player")
	local d = data(p)
	d.Props.Name = name or ("Tester" .. nextUserId)
	d.Props.DisplayName = d.Props.Name
	d.Props.UserId = userId or nextUserId
	newInstance("PlayerGui").Parent = p
	newInstance("Backpack").Parent = p
	local ps = newInstance("PlayerScripts")
	ps.Parent = p
	p.Parent = players
	if isClient then
		Env.ClientPlayer = p
	end
	signalOf(players, "PlayerAdded"):Fire(p)
	return p
end

function Env.SpawnCharacter(player, position)
	local char = newInstance("Model")
	data(char).Props.Name = data(player).Props.Name
	local hum = newInstance("Humanoid")
	data(hum).Props.RigType = Enum.HumanoidRigType.R15
	hum.Parent = char
	local function part(name, offset, size)
		local p = newInstance("Part")
		data(p).Props.Name = name
		data(p).Props.Size = size or V3.new(1, 1, 1)
		data(p).Props.CFrame = CF.new(position + offset)
		p.Parent = char
		return p
	end
	local hrp = part("HumanoidRootPart", V3.zero, V3.new(2, 2, 1))
	part("Head", V3.new(0, 2, 0))
	local upper = part("UpperTorso", V3.new(0, 0.5, 0))
	local lower = part("LowerTorso", V3.new(0, -0.5, 0))
	local rua = part("RightUpperArm", V3.new(1.5, 0.5, 0))
	local lua = part("LeftUpperArm", V3.new(-1.5, 0.5, 0))
	local rla = part("RightLowerArm", V3.new(1.5, -0.5, 0))
	local lla = part("LeftLowerArm", V3.new(-1.5, -0.5, 0))
	part("RightHand", V3.new(1.5, -1.2, 0))
	local function motor(parentPart, name)
		local m = newInstance("Motor6D")
		data(m).Props.Name = name
		m.Parent = parentPart
	end
	motor(upper, "Waist")
	motor(lower, "Root")
	motor(rua, "RightShoulder")
	motor(lua, "LeftShoulder")
	motor(rla, "RightElbow")
	motor(lla, "LeftElbow")
	data(char).Props.PrimaryPart = hrp
	char.Parent = workspace
	data(player).Props.Character = char
	signalOf(player, "CharacterAdded"):Fire(char)
	return char
end

function Env.MoveCharacter(player, position)
	local char = data(player).Props.Character
	if char then
		Methods.PivotTo(char, CF.new(position))
	end
end

function Env.RemovePlayer(player)
	signalOf(players, "PlayerRemoving"):Fire(player)
	Methods.Destroy(player)
end

------------------------------------------------------------------------------------------
-- Source tree + module loader
------------------------------------------------------------------------------------------
local sources = {} -- [ModuleScript] = source text
local moduleCache = { Server = {}, Client = {} }

local function mountDir(path, parent)
	for _, entry in ipairs(fs.readDir(path)) do
		local full = path .. "/" .. entry
		if fs.isDir(full) then
			local f = newInstance("Folder")
			data(f).Props.Name = entry
			mountDir(full, f)
			setParent(f, parent)
		else
			local base, kind = string.match(entry, "^(.-)%.(%a+)%.luau$")
			local class = "ModuleScript"
			if kind == "server" then
				class = "Script"
			elseif kind == "client" then
				class = "LocalScript"
			else
				base = string.match(entry, "^(.+)%.luau$")
			end
			if base then
				local s = newInstance(class)
				data(s).Props.Name = base
				sources[s] = fs.readFile(full)
				data(s).Path = full
				setParent(s, parent)
			end
		end
	end
end

function Env.Mount(srcRoot)
	local function mountInto(serviceName, dirName, path)
		local f = newInstance("Folder")
		data(f).Props.Name = dirName
		mountDir(path, f)
		setParent(f, services[serviceName])
	end
	mountInto("ReplicatedStorage", "Shared", srcRoot .. "/ReplicatedStorage/Shared")
	mountInto("ServerScriptService", "Server", srcRoot .. "/ServerScriptService/Server")
	mountInto("ServerStorage", "ServerData", srcRoot .. "/ServerStorage/ServerData")
	local sps = newInstance("StarterPlayerScripts")
	setParent(sps, services.StarterPlayer)
	local client = newInstance("Folder")
	data(client).Props.Name = "Client"
	mountDir(srcRoot .. "/StarterPlayer/StarterPlayerScripts/Client", client)
	setParent(client, sps)
end

local RandomImpl = {}
RandomImpl.__index = RandomImpl
function RandomImpl.new(seed)
	local s = math.floor((seed or (os.clock() * 1e6)) % 2147483647)
	if s <= 0 then
		s += 2147483646
	end
	return setmetatable({ s = s }, RandomImpl)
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

local TweenInfo = { new = function(time, style, dir)
	return { __TweenInfo = true, Time = time or 1, EasingStyle = style, EasingDirection = dir }
end }

local mockOs = setmetatable({
	clock = function()
		return now
	end,
	time = function(t)
		if t then
			return os.time(t)
		end
		return EPOCH + math.floor(now)
	end,
}, { __index = os })

-- Lune 0.8.9's CFrame.lookAt returns a transposed rotation whenever the look direction has a
-- Z component; scripts get a CFrame table with a correct lookAt (Roblox semantics).
local CFrameShim = setmetatable({}, { __index = roblox.CFrame })
function CFrameShim.lookAt(at, target, up)
	up = up or roblox.Vector3.new(0, 1, 0)
	local look = target - at
	if look.Magnitude < 1e-9 then
		return roblox.CFrame.new(at)
	end
	look = look.Unit
	local right = look:Cross(up)
	if right.Magnitude < 1e-6 then
		right = look:Cross(roblox.Vector3.new(0, 0, look.Y > 0 and 1 or -1))
	end
	right = right.Unit
	local up2 = right:Cross(look).Unit
	return roblox.CFrame.fromMatrix(at, right, up2, -look)
end
Env.CFrame = CFrameShim

local function makeEnv(scriptInst)
	local env
	env = {
		script = scriptInst, game = game, workspace = workspace, Workspace = workspace,
		Instance = Instance, Enum = Enum, task = task, typeof = mockTypeof,
		Vector3 = roblox.Vector3, Vector2 = roblox.Vector2, CFrame = CFrameShim, Color3 = roblox.Color3,
		UDim2 = roblox.UDim2, UDim = roblox.UDim, NumberRange = roblox.NumberRange, NumberSequence = roblox.NumberSequence,
		NumberSequenceKeypoint = roblox.NumberSequenceKeypoint, ColorSequence = roblox.ColorSequence,
		ColorSequenceKeypoint = roblox.ColorSequenceKeypoint, Rect = roblox.Rect, Font = roblox.Font, BrickColor = roblox.BrickColor,
		TweenInfo = TweenInfo, Random = RandomImpl,
		warn = function(...)
			local parts = {}
			for i = 1, select("#", ...) do
				table.insert(parts, tostring((select(i, ...))))
			end
			local msg = table.concat(parts, " ")
			table.insert(Env.Warnings, "[" .. Env.Context .. "] " .. msg)
			if Env.VerboseWarn then
				print("[warn] " .. msg)
			end
		end,
		print = function(...)
			if Env.VerbosePrint then
				print(...)
			end
		end,
		error = error, assert = assert, type = type, tostring = tostring, tonumber = tonumber,
		pairs = pairs, ipairs = ipairs, next = next, select = select, pcall = pcall, xpcall = xpcall,
		unpack = table.unpack, rawget = rawget, rawset = rawset, rawequal = rawequal, rawlen = rawlen,
		setmetatable = setmetatable, getmetatable = getmetatable,
		math = math, string = string, table = table, os = mockOs, coroutine = coroutine, utf8 = utf8,
		bit32 = bit32, buffer = buffer, debug = debug,
		tick = function()
			return EPOCH + now
		end,
		time = function()
			return now
		end,
		wait = task.wait, delay = task.delay, spawn = task.spawn,
		_G = Env.G, shared = Env.G,
	}
	env.require = function(target)
		return Env.Require(target)
	end
	return env
end
Env.G = {}

function Env.Require(target)
	if not INST[target] or data(target).Class ~= "ModuleScript" then
		error("Attempted to call require with invalid argument(s).", 2)
	end
	local cache = moduleCache[Env.Context]
	local entry = cache[target]
	if entry then
		if entry.Loading then
			error("Requested module was required recursively: " .. Methods.GetFullName(target), 2)
		end
		return entry.Value
	end
	entry = { Loading = true }
	cache[target] = entry
	local src = sources[target]
	local fn = luau.load(src, { debugName = data(target).Path, environment = makeEnv(target) })
	local value = fn()
	entry.Value = value
	entry.Loading = false
	return value
end

function Env.RunScript(scriptInst, context)
	return Env.Run(context, function()
		local fn = luau.load(sources[scriptInst], { debugName = data(scriptInst).Path, environment = makeEnv(scriptInst) })
		fn()
	end)
end

-- ScreenGui.AbsoluteSize follows the camera viewport minus the device insets
-- (Env.GuiInsets = { left, top, right, bottom }, like CoreUISafeInsets on a real device)
Env.GuiInsets = { 0, 58, 0, 0 }
do
	local prevIndex = InstMeta.__index
	InstMeta.__index = function(self, key)
		if key == "AbsoluteSize" then
			local d = rawget(self, "__")
			if d and d.Class == "ScreenGui" then
				local cam = data(workspace).Props.CurrentCamera
				local vp = cam and data(cam).Props.ViewportSize or roblox.Vector2.new(1280, 720)
				local ins = Env.GuiInsets
				local none = d.Props.ScreenInsets and d.Props.ScreenInsets.Name == "None"
				if none then
					return vp
				end
				return roblox.Vector2.new(vp.X - ins[1] - ins[3], vp.Y - ins[2] - ins[4])
			end
		end
		return prevIndex(self, key)
	end
end

-- LocalPlayer per context
Overrides.Players.__LocalPlayer = true
local playersData = data(players)
playersData.Callbacks = playersData.Callbacks or {}
local oldIndex = InstMeta.__index
InstMeta.__index = function(self, key)
	if key == "LocalPlayer" and self == players then
		return Env.Context == "Client" and Env.ClientPlayer or nil
	end
	return oldIndex(self, key)
end

Env.Methods = Methods
Env.Data = data
Env.IsInstance = function(v)
	return INST[v] == true
end
return Env
