--!nonstrict
-- Profile menu: your stats, title selection, animal showcase (shown to others) and
-- the profiles of the other players in the server.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Format = require(Shared.Util.Format)
local ModelFactory = require(Shared.Visual.ModelFactory)

local Animal = Content.Animal
local Pet = Content.Pet

return function(UI)
	local Lib, C = UI.Lib, UI.C
	local Kit = require(script.Parent.Parent.MenuKit)
	local Col = Lib.Theme.Colors
	local root, content = UI.Window({ Name = "ProfileMenu", Title = "Profile", Icon = "👤", Color = Col.Blue })
	local M: any = { Root = root, Keys = { Showcase = true, Cosmetics = true } }
	local left, right = Kit.Split(content, 0.62)
	local viewing = Players.LocalPlayer.UserId

	local function render(profile)
		Lib.Clear(left)
		Lib.DarkText({ Size = UDim2.new(1, 0, 0, 40), Text = profile.Name, MaxText = 30, Parent = left })
		local t = Content.Cosmetic.Titles[profile.Title]
		Lib.Text({ Position = UDim2.fromOffset(0, 40), Size = UDim2.new(1, 0, 0, 28), Text = "« " .. (t and t.Name or "Rookie") .. " »", TextColor3 = t and t.Color or Col.Gray, MaxText = 20, Parent = left })
		local stats = Lib.New("Frame", { Position = UDim2.fromOffset(0, 76), Size = UDim2.new(1, 0, 0, 200), BackgroundTransparency = 1, Grid = { Cell = UDim2.new(0.5, -4, 0, 30), Padding = UDim2.fromOffset(8, 4) }, Parent = left })
		local rows = {
			{ "♻️ Rebirths", Format.Number(profile.Rebirths) }, { "💪 Throw Power", Format.Number(profile.Power) },
			{ "📏 Best Throw", Format.Distance(profile.BestDistance) }, { "🌍 Best World", tostring(profile.World) },
			{ "📖 Species", tostring(profile.Species) }, { "🐾 Animals", Format.Commas(profile.Animals) },
			{ "🥤 Throws", Format.Commas(profile.Throws) }, { "⏰ Play time", Format.LongTime(profile.PlayTime or 0) },
		}
		for i, rr in ipairs(rows) do
			Lib.StatRow({ Label = rr[1], Value = rr[2], LayoutOrder = i, Parent = stats })
		end
		Lib.DarkText({ Position = UDim2.fromOffset(0, 284), Size = UDim2.new(1, 0, 0, 28), Text = "🏆 Animal Showcase", MaxText = 20, Parent = left })
		local show = Lib.New("Frame", { Position = UDim2.fromOffset(0, 314), Size = UDim2.new(1, 0, 0, 130), BackgroundTransparency = 1, List = { Dir = Enum.FillDirection.Horizontal, Padding = 8 }, Parent = left })
		for i, key in ipairs(profile.Showcase or {}) do
			local id, tier = Animal.ParseKey(key)
			local def = id and Animal.Get(id)
			if def then
				Lib.Card({ LayoutOrder = i, Size = UDim2.fromOffset(110, 128), Title = def.Name, Sub = Animal.GetTier(tier).Name, RarityColor = Content.Rarity.Color(def.Rarity), Builder = function()
					return ModelFactory.BuildAnimal(def, tier, { NoFx = true }).Model
				end, Parent = show })
			end
		end
		if #(profile.Showcase or {}) == 0 then
			Kit.Empty(show, profile.UserId == Players.LocalPlayer.UserId and "Pick up to 3 animals in the Animals menu (🏆 Showcase)" or "No showcase yet")
		end
		Lib.DarkText({ Position = UDim2.fromOffset(0, 450), Size = UDim2.new(1, 0, 0, 24), Text = "🐶 Pets: " .. #(profile.Pets or {}), MaxText = 16, TextXAlignment = Enum.TextXAlignment.Left, Parent = left })
		local pets = {}
		for _, p in ipairs(profile.Pets or {}) do
			local def = Pet.Get(p.Id)
			if def then
				table.insert(pets, def.Name)
			end
		end
		Lib.DarkText({ Position = UDim2.fromOffset(0, 474), Size = UDim2.new(1, 0, 0, 22), Text = table.concat(pets, ", "), MaxText = 14, TextColor3 = Col.SubText, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, Parent = left })
	end

	local function load(userId)
		viewing = userId
		local res = C.Data.Request("GetProfile", { UserId = userId })
		if res.Ok then
			render(res.Profile)
		end
	end

	local function buildRight()
		Lib.Clear(right)
		Lib.DarkText({ Size = UDim2.new(1, -20, 0, 30), Position = UDim2.fromOffset(10, 8), Text = "👥 Players", MaxText = 20, Parent = right })
		local list = Lib.Scroll({ Position = UDim2.fromOffset(8, 44), Size = UDim2.new(1, -16, 0.5, -50), List = { Padding = 6 }, Parent = right })
		for i, p in ipairs(Players:GetPlayers()) do
			Lib.Button({ Size = UDim2.new(1, -10, 0, 40), LayoutOrder = i, Text = (p == Players.LocalPlayer and "⭐ " or "") .. p.DisplayName, Color = p.UserId == viewing and "Yellow" or "Blue", TextSize = 18, OnClick = function()
				load(p.UserId)
				buildRight()
			end, Parent = list })
		end
		-- title selection for yourself
		local data = C.Data.Get()
		Lib.DarkText({ Size = UDim2.new(1, -20, 0, 28), Position = UDim2.new(0, 10, 0.5, 0), Text = "🏷️ Your titles", MaxText = 18, Parent = right })
		local titles = Lib.Scroll({ Position = UDim2.new(0, 8, 0.5, 30), Size = UDim2.new(1, -16, 0.5, -38), List = { Padding = 6 }, Parent = right })
		local i = 0
		for id in pairs(data.Cosmetics.Titles) do
			i += 1
			local cfg = Content.Cosmetic.Titles[id]
			local b = Lib.Button({ Size = UDim2.new(1, -10, 0, 36), LayoutOrder = i, Text = (data.Cosmetics.Title == id and "✅ " or "") .. id, Color = data.Cosmetics.Title == id and "Green" or "White", TextSize = 16, OnClick = function()
				C.Data.Request("EquipCosmetic", { Category = "Titles", Id = id })
			end, Parent = titles })
			local label = b:FindFirstChild("Label")
			if label and cfg and data.Cosmetics.Title ~= id then
				label.TextColor3 = cfg.Color
			end
		end
	end

	function M.Refresh()
		buildRight()
		if viewing == Players.LocalPlayer.UserId then
			load(viewing)
		end
	end

	function M.Open()
		viewing = Players.LocalPlayer.UserId
		buildRight()
		load(viewing)
	end

	return M
end
