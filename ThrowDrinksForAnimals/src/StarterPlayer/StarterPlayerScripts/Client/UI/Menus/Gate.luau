--!nonstrict
-- Gate dialog: preview of the next world (signature animal + best drink + description),
-- every requirement with a progress bar, the unlock cost and the Unlock button.
-- Unlocking plays the gate opening animation and teleports you into the new world.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Formulas = require(Shared.Util.Formulas)
local Format = require(Shared.Util.Format)
local ModelFactory = require(Shared.Visual.ModelFactory)

local World = Content.World

return function(UI)
	local Lib, C = UI.Lib, UI.C
	local Col = Lib.Theme.Colors
	local root, content, _, header = UI.Window({ Name = "GateMenu", Title = "World Gate", Icon = "🌍", Color = Col.Teal, Size = UDim2.fromOffset(820, 520) })
	local M: any = { Root = root, Keys = { Cash = true, ThrowPower = true, Index = true, Worlds = true } }
	local worldId = 2
	local spinConn

	local function animalsOf(id)
		local list = {}
		for _, def in ipairs(Content.Animal.ByWorld[id] or {}) do
			if Content.Rarity.Index(def.Rarity) <= 7 then
				table.insert(list, def)
			end
		end
		table.sort(list, function(a, b)
			return Content.Rarity.Index(a.Rarity) > Content.Rarity.Index(b.Rarity)
		end)
		return list
	end

	local function build()
		local data = C.Data.Get()
		local w = World.Get(worldId)
		if not data or not w then
			return
		end
		Lib.Clear(content)
		header:FindFirstChild("Title").Text = "🌍  World " .. w.Id .. " · " .. w.Name
		local preview = Lib.Panel({ Size = UDim2.new(0.5, -6, 1, 0), Gradient = { w.Palette.Sky or w.Palette.Ground, w.Palette.Ground, 90 }, Parent = content })
		local animals = animalsOf(w.Id)
		local vp
		if animals[1] then
			vp = Lib.Viewport({ Size = UDim2.new(1, -20, 0.55, 0), Position = UDim2.fromOffset(10, 10), Parent = preview }, function()
				return ModelFactory.BuildAnimal(animals[1], 0, { NoFx = true }).Model
			end)
		end
		local drinks = Content.Drink.GetByWorld(w.Id)
		for i = 1, math.min(3, #drinks) do
			local d = drinks[#drinks - i + 1]
			Lib.Viewport({ Size = UDim2.fromOffset(70, 70), Position = UDim2.new(0, 10 + (i - 1) * 76, 0.57, 0), Parent = preview }, function()
				return ModelFactory.BuildDrink(d, { NoFx = true })
			end)
		end
		Lib.Text({ Size = UDim2.new(1, -20, 0, 60), Position = UDim2.new(0, 10, 0.75, 0), Text = w.Description, TextWrapped = true, MaxText = 17, Parent = preview })
		local names = {}
		for i = 1, math.min(4, #animals) do
			table.insert(names, animals[i].Name)
		end
		Lib.Text({ Size = UDim2.new(1, -20, 0, 26), Position = UDim2.new(0, 10, 0.89, 0), Text = "🐾 " .. table.concat(names, " · "), MaxText = 14, Parent = preview })
		-- requirements
		local req = w.Requirements
		local panel = Lib.Panel({ Position = UDim2.new(0.5, 6, 0, 0), Size = UDim2.new(0.5, -6, 1, 0), BackgroundColor3 = Col.PanelAlt, Parent = content })
		local unlocked = data.Worlds.Unlocked[tostring(w.Id)] == true
		Lib.DarkText({ Size = UDim2.new(1, -20, 0, 34), Position = UDim2.fromOffset(10, 10), Text = unlocked and "✅ Unlocked" or "🔒 Requirements", MaxText = 24, Parent = panel })
		local species = Formulas.DiscoveredCount(data, w.Id - 1)
		local prevUnlocked = w.Id == 1 or data.Worlds.Unlocked[tostring(w.Id - 1)]
		local rows = {
			{ "🔓 Previous world unlocked", prevUnlocked and 1 or 0, prevUnlocked and "Done" or World.Get(w.Id - 1).Name },
			{ "💪 Throw Power", data.ThrowPower / math.max(req.Power, 1), Format.Number(math.min(data.ThrowPower, req.Power)) .. " / " .. Format.Number(req.Power) },
			{ "🐾 Species from " .. World.Get(math.max(1, w.Id - 1)).Name, species / math.max(req.Species, 1), math.min(species, req.Species) .. " / " .. req.Species },
			{ "💵 Unlock cost", data.Cash / math.max(req.Cash, 1), Format.Number(math.min(data.Cash, req.Cash)) .. " / " .. Format.Number(req.Cash) },
		}
		for i, r in ipairs(rows) do
			local y = 54 + (i - 1) * 74
			Lib.DarkText({ Size = UDim2.new(1, -20, 0, 26), Position = UDim2.fromOffset(10, y), Text = r[1], MaxText = 18, TextXAlignment = Enum.TextXAlignment.Left, Parent = panel })
			local _, set = Lib.Progress({ Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, y + 28), Color = r[2] >= 1 and Col.Green or Col.Orange, Parent = panel })
			set(unlocked and 1 or r[2], r[3])
		end
		local ok = Formulas.CanUnlockWorld(data, w.Id)
		if unlocked then
			Lib.Button({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -30, 0, 56), Text = "✈️ Travel to " .. w.Name, Color = "Green", TextSize = 22, OnClick = function()
				if C.Data.Request("Travel", { World = w.Id }).Ok then
					UI.Close()
				end
			end, Parent = panel })
		else
			Lib.Button({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.new(1, -30, 0, 56), Text = ok and ("🔓 UNLOCK for 💵 " .. Format.Number(req.Cash)) or "Requirements not met", Color = ok and "Yellow" or "Gray", TextSize = 22, OnClick = function()
				if ok then
					local res = C.Data.Request("UnlockWorld", { World = w.Id })
					if res.Ok then
						UI.Close()
					end
				end
			end, Parent = panel })
		end
		if spinConn then
			spinConn:Disconnect()
		end
		if vp then
			local start = os.clock()
			spinConn = RunService.RenderStepped:Connect(function()
				if not root.Visible then
					spinConn:Disconnect()
					spinConn = nil
					return
				end
				local m = vp:FindFirstChildOfClass("Model")
				local cam = vp.CurrentCamera
				if m and cam then
					local cf, size = m:GetBoundingBox()
					local dist = size.Magnitude * 0.5 / math.tan(math.rad(17.5)) * 1.05
					local a = (os.clock() - start) * 0.8
					cam.CFrame = CFrame.lookAt(cf.Position + Vector3.new(math.sin(a), 0.3, -math.cos(a)) * dist, cf.Position)
				end
			end)
		end
	end

	function M.Open(params)
		local data = C.Data.Get()
		worldId = params.World or (data and math.min(data.Worlds.Highest + 1, World.Count)) or 2
		build()
	end

	function M.Refresh()
		build()
	end

	return M
end
