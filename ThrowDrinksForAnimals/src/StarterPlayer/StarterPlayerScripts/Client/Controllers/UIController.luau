--!nonstrict
-- UIController: the root ScreenGui, responsive scaling (PC / phone / tablet / console),
-- layers (HUD, menus, overlay), the menu manager (one menu at a time, open/close
-- animations, gamepad selection) and the public UI API used by other controllers.

local Players = game:GetService("Players")
local GuiService = game:GetService("GuiService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Formulas = require(Shared.Util.Formulas)
local Net = require(Shared.Net)

local UIFolder = script.Parent.Parent:WaitForChild("UI")
local Lib = require(UIFolder:WaitForChild("Lib"))

local UI: any = {}
UI.Lib = Lib
local C
local player = Players.LocalPlayer
local menus: any = {}
local current = nil
local currentName = nil
local dim
local layoutCallbacks = {}
local menuCallbacks = {}

-- height of the Roblox top bar that the ScreenGui insets (CoreUISafeInsets)
local TOPBAR = 58

local MENU_MODULES = {
	"Drinks", "Animals", "Pets", "Eggs", "Shop", "Upgrades", "Rebirth", "Worlds", "Index", "Settings",
	"Quests", "Daily", "Events", "Codes", "Trade", "Fusion", "Achievements", "Profile", "Gate",
}

------------------------------------------------------------------------------------------
-- Root + scaling
------------------------------------------------------------------------------------------
local function buildRoot()
	local gui = Instance.new("ScreenGui")
	gui.Name = "TDFA_UI"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.ScreenInsets = Enum.ScreenInsets.CoreUISafeInsets
	gui.Parent = player:WaitForChild("PlayerGui")
	UI.Gui = gui
	local scale = Instance.new("UIScale")
	scale.Parent = gui
	local function rescale()
		local cam = workspace.CurrentCamera
		local vp = cam and cam.ViewportSize or Vector2.new(1280, 720)
		local s = math.min(vp.X / 1280, vp.Y / 720)
		if UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled then
			s *= 1.12 -- phones / tablets: slightly bigger touch targets
		end
		scale.Scale = math.clamp(s, 0.5, 1.35)
		UI.Scale = scale.Scale
	end
	rescale()
	workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
		rescale()
		task.defer(function()
			for _, fn in ipairs(layoutCallbacks) do
				pcall(fn)
			end
		end)
	end)
	-- the content frames live in a virtual canvas so anchors work at every scale
	local function layer(name, z)
		local f = Instance.new("Frame")
		f.Name = name
		f.BackgroundTransparency = 1
		f.Size = UDim2.fromScale(1, 1)
		f.ZIndex = z
		f.Parent = gui
		return f
	end
	UI.HudLayer = layer("HUDLayer", 1)
	UI.MenuLayer = layer("MenuLayer", 10)
	UI.Overlay = layer("Overlay", 20)
	-- compensate UIScale so 1 "unit" = 1/scale of the screen in the layers
	local function resizeLayers()
		local inv = 1 / scale.Scale
		for _, f in ipairs({ UI.HudLayer, UI.MenuLayer, UI.Overlay }) do
			f.Size = UDim2.fromScale(inv, inv)
		end
	end
	resizeLayers()
	scale:GetPropertyChangedSignal("Scale"):Connect(resizeLayers)
	dim = Lib.New("TextButton", { Name = "Dim", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.fromRGB(10, 8, 25), BackgroundTransparency = 1, Text = "", Visible = false, Parent = UI.MenuLayer })
	dim.Activated:Connect(function()
		UI.Close()
	end)
end

------------------------------------------------------------------------------------------
-- Responsive layout helpers (sizes are in UI units = pixels / UI.Scale)
------------------------------------------------------------------------------------------
local function viewport(): Vector2
	local cam = workspace.CurrentCamera
	return cam and cam.ViewportSize or Vector2.new(1280, 720)
end

-- usable canvas size in UI units (the ScreenGui already excludes the top bar and notches)
function UI.Canvas(): Vector2
	local s = UI.Scale or 1
	local abs = UI.Gui and UI.Gui.AbsoluteSize
	if abs and abs.X > 200 and abs.Y > 150 then
		return Vector2.new(abs.X / s, abs.Y / s)
	end
	local vp = viewport()
	return Vector2.new(vp.X / s, math.max(200, vp.Y - TOPBAR) / s)
end

-- phones / tablets without a keyboard (on-screen thumbstick + jump button)
function UI.IsTouch(): boolean
	return UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
end

-- short screens (phones in landscape): compact HUD layout
function UI.IsCompact(): boolean
	return UI.Canvas().Y < 640
end

-- top of the touch thumbstick area (bottom-left) and of the jump button (bottom-right), in
-- canvas units; nil without touch controls
function UI.ThumbstickTop()
	if not UI.IsTouch() then
		return nil
	end
	return (viewport().Y - TOPBAR - 220) / (UI.Scale or 1)
end
function UI.JumpTop()
	if not UI.IsTouch() then
		return nil
	end
	return (viewport().Y - TOPBAR - 165) / (UI.Scale or 1)
end

-- fn() runs whenever the screen size / scale changes
function UI.OnLayout(fn)
	table.insert(layoutCallbacks, fn)
end

-- fn(menuName or nil) runs whenever a menu opens or closes
function UI.OnMenuChanged(fn)
	table.insert(menuCallbacks, fn)
end
local function menuChanged()
	for _, fn in ipairs(menuCallbacks) do
		pcall(fn, currentName)
	end
end

------------------------------------------------------------------------------------------
-- Menu manager
------------------------------------------------------------------------------------------
-- helper for menus: creates a window inside the menu layer
function UI.Window(props)
	props.Parent = UI.MenuLayer
	-- windows never exceed the screen (phones are only ~530 units tall)
	local canvas = UI.Canvas()
	local w = props.Size and props.Size.X.Offset or 860
	local h = props.Size and props.Size.Y.Offset or 540
	props.Size = UDim2.fromOffset(math.min(w, canvas.X - 24), math.min(h, canvas.Y - 12))
	local root, content, close, header = Lib.Window(props)
	if UI.IsCompact() then
		root.Position = UDim2.fromScale(0.5, 0.5)
	end
	return root, content, close, header
end

function UI.GamepadSelect(obj)
	if UserInputService.GamepadEnabled and obj then
		GuiService.SelectedObject = obj
	end
end

function UI.IsMenuOpen(): boolean
	return current ~= nil
end

function UI.CurrentMenu()
	return currentName
end

function UI.Close()
	if not current then
		return
	end
	local m = current
	current = nil
	currentName = nil
	local root = m.Root
	local scale = root:FindFirstChildOfClass("UIScale")
	if scale then
		Lib.Tween(scale, 0.12, { Scale = 0.85 })
	end
	Lib.Tween(dim, 0.15, { BackgroundTransparency = 1 })
	task.delay(0.13, function()
		if current ~= m then
			root.Visible = false
		end
		if not current then
			dim.Visible = false
		end
	end)
	if m.OnClose then
		m.OnClose()
	end
	C.Audio.Play("UIClose")
	GuiService.SelectedObject = nil
	menuChanged()
end

function UI.Open(name: string, params)
	local m = menus[name]
	if not m then
		warn("[UI] unknown menu " .. tostring(name))
		return
	end
	if current and current ~= m then
		current.Root.Visible = false
		if current.OnClose then
			current.OnClose()
		end
	end
	current = m
	currentName = name
	dim.Visible = true
	Lib.Tween(dim, 0.15, { BackgroundTransparency = 0.55 })
	local root = m.Root
	root.Visible = true
	local scale = root:FindFirstChildOfClass("UIScale")
	if scale then
		scale.Scale = 0.8
		Lib.Tween(scale, 0.22, { Scale = 1 }, Enum.EasingStyle.Back)
	end
	local ok, err = pcall(m.Open, params or {})
	if not ok then
		warn("[UI] " .. name .. ".Open failed: " .. tostring(err))
	end
	C.Audio.Play("UIOpen")
	local close = root:FindFirstChild("Close", true)
	UI.GamepadSelect(m.FirstSelectable and m.FirstSelectable() or close)
	menuChanged()
end

function UI.Toggle(name: string, params)
	if currentName == name then
		UI.Close()
	else
		UI.Open(name, params)
	end
end

-- keys that change every second (income, playtime) refresh open menus at most every 2s;
-- menus full of 3D icons can ask for a longer delay with M.RefreshDelay
local SLOW_KEYS = { Cash = true, Stats = true, Playtime = true, Gems = true, EventTokens = true, ThrowPower = true }
local pendingFast, pendingSlow = false, false
local function scheduleRefresh(key)
	local m = current
	if not m or not m.Refresh then
		return
	end
	if key ~= "*" and m.Keys and not m.Keys[key] then
		return
	end
	local slow = SLOW_KEYS[key] == true
	if slow then
		if pendingSlow or pendingFast then
			return
		end
		pendingSlow = true
	else
		if pendingFast then
			return
		end
		pendingFast = true
	end
	local delay = slow and math.max(2, m.RefreshDelay or 0) or 0.15
	task.delay(delay, function()
		if slow then
			pendingSlow = false
		else
			pendingFast = false
		end
		if current == m then
			local ok, err = pcall(m.Refresh)
			if not ok then
				warn("[UI] refresh failed: " .. tostring(err))
			end
		end
	end)
end

------------------------------------------------------------------------------------------
-- Shared helpers for menus
------------------------------------------------------------------------------------------
function UI.AchievementStat(data, stat: string): number
	if stat == "Species" then
		return Formulas.DiscoveredCount(data)
	elseif stat == "ThrowPower" then
		return data.ThrowPower
	elseif stat == "BestDistance" then
		return data.BestDistance
	elseif stat == "Rebirths" then
		return data.Rebirths
	elseif stat == "HighestWorld" then
		return data.Worlds.HighestEver
	elseif stat == "PlayTimeHours" then
		return (data.Stats.PlayTime or 0) / 3600
	elseif stat == "BestStreak" then
		return data.Daily.BestStreak or 0
	end
	return data.Stats[stat] or 0
end

-- describes a reward table for UI rows
function UI.RewardText(r): string
	if not r then
		return ""
	end
	local parts = {}
	if r.Gems then
		table.insert(parts, "💎" .. r.Gems)
	end
	if r.CashSeconds or r.Cash then
		table.insert(parts, "💵 Cash")
	end
	if r.WorldTokens then
		table.insert(parts, "🌍" .. r.WorldTokens)
	end
	if r.RebirthTokens then
		table.insert(parts, "♻️" .. r.RebirthTokens)
	end
	if r.EventTokens then
		table.insert(parts, "🎉" .. r.EventTokens)
	end
	if r.Boost then
		local b = Content.Monetization.Boosts[r.Boost.Type]
		table.insert(parts, (b and b.Icon or "🚀") .. r.Boost.Minutes .. "m")
	end
	if r.Drink then
		table.insert(parts, "🥤" .. Content.Drink.Get(r.Drink).Name)
	end
	if r.Animal then
		table.insert(parts, "🐾" .. Content.Animal.Get(r.Animal).Name)
	end
	if r.Title then
		table.insert(parts, "🏷️" .. r.Title)
	end
	return table.concat(parts, "  ")
end

------------------------------------------------------------------------------------------
-- Pass-throughs to Notifications / HUD
------------------------------------------------------------------------------------------
local N
function UI.Toast(...)
	if N then
		N.Toast(...)
	end
end
function UI.Popup(...)
	if N then
		N.Popup(...)
	end
end
function UI.Banner(...)
	if N then
		N.Banner(...)
	end
end
function UI.WorldTitle(...)
	if N then
		N.WorldTitle(...)
	end
end
function UI.Fade(...)
	if N then
		N.Fade(...)
	end
end
function UI.Cinematic(...)
	if N then
		N.Cinematic(...)
	end
end
function UI.CatchCard(...)
	if N then
		N.CatchCard(...)
	end
end
function UI.RebirthCinematic(...)
	if N then
		N.RebirthCinematic(...)
	end
end
function UI.FusionCinematic(...)
	if N then
		N.FusionCinematic(...)
	end
end
function UI.Tutorial(...)
	if N then
		N.Tutorial(...)
	end
end
function UI.Pulse(name)
	if UI.HUD then
		UI.HUD.Pulse(name)
	end
end
function UI.OnTrade(msg)
	local m = menus.Trade
	if m and m.OnMessage then
		m.OnMessage(msg)
	end
end

------------------------------------------------------------------------------------------
function UI.Init(registry)
	C = registry
	UI.C = registry
	pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)
	buildRoot()
	N = require(UIFolder.Notifications)(UI)
	UI.HUD = require(UIFolder.HUD)(UI)
	local menuFolder = UIFolder:WaitForChild("Menus")
	for _, name in ipairs(MENU_MODULES) do
		local mod = menuFolder:FindFirstChild(name)
		if mod then
			local ok, menu = pcall(function()
				return require(mod)(UI)
			end)
			if ok and menu then
				menus[name] = menu
				menu.Root.Visible = false
				local close = menu.Root:FindFirstChild("Close", true)
				if close then
					close.Activated:Connect(UI.Close)
				end
			else
				warn("[UI] menu " .. name .. " failed: " .. tostring(menu))
			end
		end
	end
end

function UI.Start()
	task.spawn(N.Loading)
	Net.Get("Notify").OnClientEvent:Connect(function(msg)
		if type(msg) ~= "table" then
			return
		end
		if msg.Type == "Toast" then
			N.Toast(msg.Text, msg.Kind, msg.Icon)
		elseif msg.Type == "Popup" then
			N.Popup(msg.Title, msg.Lines, msg.Icon)
		elseif msg.Type == "Announce" then
			N.Announce(msg.Text, msg.Color, msg.Icon)
		end
	end)
	C.Data.Changed:Connect(scheduleRefresh)
	C.Data.Changed:Connect(function()
		if UI.HUD then
			pcall(UI.HUD.Update)
		end
	end)
	UserInputService.InputBegan:Connect(function(input, processed)
		if input.KeyCode == Enum.KeyCode.ButtonB or input.KeyCode == Enum.KeyCode.Escape then
			if current then
				UI.Close()
			end
		elseif input.KeyCode == Enum.KeyCode.ButtonSelect then
			-- controller: jump into the HUD menu buttons
			if not current and UI.HUD then
				UI.GamepadSelect(UI.HUD.Buttons.Drinks)
			end
		elseif not processed and not current then
			local keyMenus = { [Enum.KeyCode.G] = "Animals", [Enum.KeyCode.P] = "Pets", [Enum.KeyCode.B] = "Drinks", [Enum.KeyCode.U] = "Upgrades", [Enum.KeyCode.Q] = "Quests", [Enum.KeyCode.M] = "Worlds", [Enum.KeyCode.J] = "Index" }
			local name = keyMenus[input.KeyCode]
			if name then
				UI.Open(name)
			end
		end
	end)
end

return UI
