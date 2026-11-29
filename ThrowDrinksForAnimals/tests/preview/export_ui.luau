--!nonstrict
-- UI preview exporter: boots the real server + client in the mock Roblox environment for a
-- given device profile, gives the player some progress, then dumps the ScreenGui tree (HUD
-- and every menu) to JSON for tests/preview/ui.html.
--
--   lune run tests/preview/export_ui.luau <profile> [menu...]
--   profiles: pc (1920x1080), laptop (1366x768), phone (844x390, touch), phone_small (667x375, touch),
--             tablet (1180x820, touch)

local fs = require("@lune/fs")
local serde = require("@lune/serde")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local Env = require("../mock/env")

local V2, V3 = roblox.Vector2, roblox.Vector3

local PROFILES = {
	pc = { 1920, 1080, false, { 0, 58, 0, 0 } },
	laptop = { 1366, 768, false, { 0, 58, 0, 0 } },
	phone = { 844, 390, true, { 44, 48, 44, 21 } },
	phone_small = { 667, 375, true, { 0, 48, 0, 0 } },
	tablet = { 1180, 820, true, { 0, 58, 0, 20 } },
}
local profileName = process.args[1] or "pc"
local profile = assert(PROFILES[profileName], "unknown profile " .. profileName)
local onlyMenus = {}
for i = 2, #process.args do
	onlyMenus[process.args[i]] = true
end

Env.Mount("src")
local game = Env.game
local RS = game:GetService("ReplicatedStorage")
local SSS = game:GetService("ServerScriptService")
local SPS = game:GetService("StarterPlayer"):FindFirstChildOfClass("StarterPlayerScripts")
local Enum = Env.Enum

-- device
local cam = Env.workspace.CurrentCamera
Env.Data(cam).Props.ViewportSize = V2.new(profile[1], profile[2])
Env.GuiInsets = profile[4]
local uis = game:GetService("UserInputService")
Env.Data(uis).Props.TouchEnabled = profile[3]
Env.Data(uis).Props.KeyboardEnabled = not profile[3]
Env.Data(uis).Props.MouseEnabled = not profile[3]

local function wait(t)
	Env.Advance(t)
end
local function serverModule(path)
	return Env.WithContext("Server", function()
		local inst = SSS.Server
		for part in string.gmatch(path, "[^%.]+") do
			inst = inst[part]
		end
		return Env.Require(inst)
	end)
end
local function clientModule(path)
	return Env.WithContext("Client", function()
		local inst = SPS.Client
		for part in string.gmatch(path, "[^%.]+") do
			inst = inst[part]
		end
		return Env.Require(inst)
	end)
end

Env.RunScript(SSS.Server.MainServer, "Server")
local t0 = Env.Now()
while not RS:GetAttribute("WorldsReady") and Env.Now() - t0 < 600 do
	wait(0.5)
end
local Content = Env.WithContext("Server", function()
	return Env.Require(RS.Shared.Content)
end)
local World = Content.World
local P1 = Env.CreatePlayer("Preview_Player", 7001, true)
wait(1)
Env.SpawnCharacter(P1, World.SpawnCFrame(World.Get(1)).Position)
wait(1)

-- some progress so menus have content
local PD = serverModule("Services.PlayerDataService")
local AnimalS = serverModule("Services.AnimalService")
local data = PD.Get(P1)
data.Cash = 2.5e6
data.Gems = 1250
data.ThrowPower = 4200
data.BestDistance = 1234
data.RebirthTokens = 12
PD.MarkDirty(P1, "Cash")
PD.MarkDirty(P1, "Gems")
PD.MarkDirty(P1, "ThrowPower")
PD.MarkDirty(P1, "RebirthTokens")
Env.WithContext("Server", function()
	for i, def in ipairs(Content.Animal.ByWorld[1]) do
		if i <= 9 then
			for _ = 1, (i % 3) + 1 do
				AnimalS.Give(P1, def.Id, 0, "Preview")
			end
		end
	end
	AnimalS.Give(P1, "Rabbit", 1, "Preview")
	AnimalS.Give(P1, "Cat", 2, "Preview")
end)
wait(0.5)

Env.RunScript(SPS.Client.ClientMain, "Client")
wait(5)
local CData = clientModule("Controllers.DataController")
local CUI = clientModule("Controllers.UIController")
-- hatch a few pets through the real remote
for _ = 1, 3 do
	Env.WithContext("Client", function()
		CData.Request("HatchEgg", { Egg = "MeadowEgg", Count = 1 })
	end)
	wait(0.6)
end
Env.WithContext("Client", function()
	CData.Request("EquipBestPets", {})
end)
wait(3)

------------------------------------------------------------------------------------------
-- Serialisation
------------------------------------------------------------------------------------------
local function rgb(c)
	return math.floor(math.clamp(c.R, 0, 1) * 255 + 0.5) * 65536 + math.floor(math.clamp(c.G, 0, 1) * 255 + 0.5) * 256 + math.floor(math.clamp(c.B, 0, 1) * 255 + 0.5)
end
local function r3(x)
	return math.floor(x * 1000 + 0.5) / 1000
end
local function udim2(u)
	return { r3(u.X.Scale), r3(u.X.Offset), r3(u.Y.Scale), r3(u.Y.Offset) }
end
local function udim(u)
	return { r3(u.Scale), r3(u.Offset) }
end
local function enumName(e)
	return e and e.Name or nil
end

local MATS, MATIDX = {}, {}
local function matIndex(m)
	local i = MATIDX[m.Name]
	if not i then
		table.insert(MATS, m.Name)
		i = #MATS
		MATIDX[m.Name] = i
	end
	return i - 1
end

local function viewportParts(vp)
	local parts = {}
	for _, d in ipairs(vp:GetDescendants()) do
		if d:IsA("BasePart") and d.Transparency < 0.999 then
			local size = d.Size
			local kind = 0
			if d.ClassName == "WedgePart" then
				kind = 3
			elseif d.ClassName == "Part" then
				if d.Shape == Enum.PartType.Ball then
					kind = 1
				elseif d.Shape == Enum.PartType.Cylinder then
					kind = 2
				end
			end
			local mesh = d:FindFirstChildOfClass("SpecialMesh")
			if mesh then
				local sc = mesh.Scale
				size = V3.new(size.X * sc.X, size.Y * sc.Y, size.Z * sc.Z)
				if mesh.MeshType == Enum.MeshType.Sphere then
					kind = 5
				end
			end
			local x, y, z, a, b, c, e, f, g, h, i, j = d.CFrame:GetComponents()
			table.insert(parts, { kind, r3(size.X), r3(size.Y), r3(size.Z), r3(x), r3(y), r3(z), r3(a), r3(b), r3(c), r3(e), r3(f), r3(g), r3(h), r3(i), r3(j), rgb(d.Color), matIndex(d.Material), r3(d.Transparency), r3(d.Reflectance) })
		end
	end
	return parts
end

local function seq(s)
	local out = {}
	for _, k in ipairs(s.Keypoints) do
		if typeof(k.Value) == "number" then
			table.insert(out, { r3(k.Time), r3(k.Value) })
		else
			table.insert(out, { r3(k.Time), rgb(k.Value) })
		end
	end
	return out
end

local function node(inst)
	local cls = inst.ClassName
	local n = { c = cls, n = inst.Name }
	if inst:IsA("GuiObject") then
		if not inst.Visible then
			return nil
		end
		n.sz = udim2(inst.Size)
		n.pos = udim2(inst.Position)
		n.ap = { r3(inst.AnchorPoint.X), r3(inst.AnchorPoint.Y) }
		n.z = inst.ZIndex
		n.lo = inst.LayoutOrder
		n.rot = r3(inst.Rotation)
		n.bg = rgb(inst.BackgroundColor3)
		n.bgt = r3(inst.BackgroundTransparency)
		n.bs = inst.BorderSizePixel
		n.bc = rgb(inst.BorderColor3)
		n.clip = inst.ClipsDescendants
		n.as = enumName(inst.AutomaticSize)
		if inst:IsA("TextLabel") or inst:IsA("TextButton") or inst:IsA("TextBox") then
			n.t = inst.Text
			if cls == "TextBox" and inst.Text == "" then
				n.t = inst.PlaceholderText
				n.ph = true
			end
			n.tc = rgb(inst.TextColor3)
			n.tt = r3(inst.TextTransparency)
			n.ts = inst.TextSize
			n.tsc = inst.TextScaled
			n.tw = inst.TextWrapped
			n.f = enumName(inst.Font)
			n.tx = enumName(inst.TextXAlignment)
			n.ty = enumName(inst.TextYAlignment)
			n.st = r3(inst.TextStrokeTransparency)
			n.sc = rgb(inst.TextStrokeColor3)
			n.rich = inst.RichText
			n.lh = inst.LineHeight
		elseif inst:IsA("ImageLabel") or inst:IsA("ImageButton") then
			n.img = inst.Image
			n.ic = rgb(inst.ImageColor3)
			n.it = r3(inst.ImageTransparency)
		elseif cls == "ScrollingFrame" then
			n.cs = udim2(inst.CanvasSize)
			n.acs = enumName(inst.AutomaticCanvasSize)
			n.sbt = inst.ScrollBarThickness
			n.sdir = enumName(inst.ScrollingDirection)
			n.sbc = rgb(inst.ScrollBarImageColor3)
		elseif cls == "ViewportFrame" then
			n.ic = rgb(inst.ImageColor3)
			n.it = r3(inst.ImageTransparency)
			n.amb = rgb(inst.Ambient)
			n.lc = rgb(inst.LightColor)
			local ld = inst.LightDirection
			n.ld = { r3(ld.X), r3(ld.Y), r3(ld.Z) }
			local camera = inst.CurrentCamera
			if camera then
				local x, y, z, a, b, c, e, f, g, h, i, j = camera.CFrame:GetComponents()
				n.cam = { r3(x), r3(y), r3(z), r3(a), r3(b), r3(c), r3(e), r3(f), r3(g), r3(h), r3(i), r3(j), camera.FieldOfView }
			end
			n.parts = viewportParts(inst)
		end
	elseif cls == "UIListLayout" then
		n.fd = enumName(inst.FillDirection)
		n.ha = enumName(inst.HorizontalAlignment)
		n.va = enumName(inst.VerticalAlignment)
		n.pad = udim(inst.Padding)
		n.so = enumName(inst.SortOrder)
	elseif cls == "UIGridLayout" then
		n.cell = udim2(inst.CellSize)
		n.cpad = udim2(inst.CellPadding)
		n.fd = enumName(inst.FillDirection)
		n.ha = enumName(inst.HorizontalAlignment)
		n.va = enumName(inst.VerticalAlignment)
		n.max = inst.FillDirectionMaxCells
		n.so = enumName(inst.SortOrder)
	elseif cls == "UIPadding" then
		n.p = { udim(inst.PaddingTop), udim(inst.PaddingRight), udim(inst.PaddingBottom), udim(inst.PaddingLeft) }
	elseif cls == "UICorner" then
		n.r = udim(inst.CornerRadius)
	elseif cls == "UIStroke" then
		if not inst.Enabled then
			return nil
		end
		n.color = rgb(inst.Color)
		n.th = r3(inst.Thickness)
		n.tr = r3(inst.Transparency)
		n.mode = enumName(inst.ApplyStrokeMode)
	elseif cls == "UIGradient" then
		if not inst.Enabled then
			return nil
		end
		n.col = seq(inst.Color)
		n.tra = seq(inst.Transparency)
		n.rot = r3(inst.Rotation)
		n.off = { r3(inst.Offset.X), r3(inst.Offset.Y) }
	elseif cls == "UIScale" then
		n.s = r3(inst.Scale)
	elseif cls == "UIAspectRatioConstraint" then
		n.ar = r3(inst.AspectRatio)
		n.at = enumName(inst.AspectType)
		n.da = enumName(inst.DominantAxis)
	elseif cls == "UISizeConstraint" then
		n.min = { inst.MinSize.X, inst.MinSize.Y }
		n.max = { math.min(inst.MaxSize.X, 1e6), math.min(inst.MaxSize.Y, 1e6) }
	elseif cls == "UITextSizeConstraint" then
		n.min = inst.MinTextSize
		n.max = inst.MaxTextSize
	elseif cls == "ScreenGui" then
		if not inst.Enabled then
			return nil
		end
		n.ignoreInset = inst.IgnoreGuiInset
		n.insets = enumName(inst.ScreenInsets)
		n.order = inst.DisplayOrder
	elseif cls == "Frame" or cls == "Folder" then
		-- handled above for Frame (GuiObject); Folder just groups
	else
		return nil
	end
	local kids = {}
	for _, ch in ipairs(inst:GetChildren()) do
		local k = node(ch)
		if k then
			table.insert(kids, k)
		end
	end
	if #kids > 0 then
		n.k = kids
	end
	return n
end

local function exportState(name)
	local guis = {}
	for _, g in ipairs(P1.PlayerGui:GetChildren()) do
		if g.ClassName == "ScreenGui" then
			local n = node(g)
			if n then
				table.insert(guis, n)
			end
		end
	end
	local file = ("tests/preview/out/ui_%s_%s.json"):format(profileName, name)
	fs.writeFile(file, serde.encode("json", {
		viewport = { profile[1], profile[2] }, touch = profile[3], insets = profile[4], materials = MATS,
		state = name, profile = profileName, guis = guis,
	}))
	return file
end

local function want(name)
	return next(onlyMenus) == nil or onlyMenus[name]
end

if want("hud") then
	exportState("hud")
end
local MENUS = {
	"Drinks", "Animals", "Pets", "Eggs", "Shop", "Upgrades", "Rebirth", "Worlds", "Index", "Settings",
	"Quests", "Daily", "Events", "Codes", "Trade", "Fusion", "Achievements", "Profile", "Gate",
}
for _, name in ipairs(MENUS) do
	if want(name) then
		Env.WithContext("Client", function()
			CUI.Open(name, name == "Gate" and { World = 2 } or {})
		end)
		wait(1.5)
		exportState(name)
		Env.WithContext("Client", function()
			CUI.Close()
		end)
		wait(0.5)
	end
end
print(("exported UI for profile %s (%d runtime errors)"):format(profileName, #Env.Errors))
for i, e in ipairs(Env.Errors) do
	if i <= 5 then
		print("  error: " .. tostring(e))
	end
end
