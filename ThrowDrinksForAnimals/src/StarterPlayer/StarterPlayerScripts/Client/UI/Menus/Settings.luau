--!nonstrict
-- Settings menu: Music / SFX / Ambient volume, graphics and gameplay toggles, auto-sell
-- per rarity. Settings are saved on the server (validated) and applied immediately.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)

return function(UI)
	local Lib, C = UI.Lib, UI.C
	local Kit = require(script.Parent.Parent.MenuKit)
	local Col = Lib.Theme.Colors
	local root, content = UI.Window({ Name = "SettingsMenu", Title = "Settings", Icon = "⚙️", Color = Col.GrayDark, Size = UDim2.fromOffset(720, 540) })
	local M: any = { Root = root }
	local list = Kit.List(content, 0)

	local function set(key, value)
		local data = C.Data.Get()
		data.Settings[key] = value
		C.Audio.ApplySettings(data.Settings)
		C.Data.Request("SetSetting", { Key = key, Value = value }, { Silent = true })
	end

	local function build()
		Lib.Clear(list)
		local data = C.Data.Get()
		if not data then
			return
		end
		local s = data.Settings
		local order = 0
		local function header(text)
			order += 1
			Lib.DarkText({ Size = UDim2.new(1, -10, 0, 32), LayoutOrder = order, Text = text, MaxText = 22, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Col.BlueDark, Parent = list })
		end
		local function slider(label, key)
			order += 1
			Lib.Slider({ Text = label, Value = s[key] or 0.5, LayoutOrder = order, Size = UDim2.new(1, -10, 0, 46), OnChange = function(v)
				local d = C.Data.Get()
				d.Settings[key] = v
				C.Audio.ApplySettings(d.Settings)
			end, OnRelease = function(v)
				set(key, v)
			end, Parent = list })
		end
		local function toggle(label, key)
			order += 1
			Lib.Toggle({ Text = label, Value = s[key] == true, LayoutOrder = order, Size = UDim2.new(1, -10, 0, 44), OnChange = function(v)
				set(key, v)
			end, Parent = list })
		end
		header("🔊 Audio")
		slider("🎵 Music", "Music")
		slider("🔔 Sound Effects", "SFX")
		slider("🌿 Ambient", "Ambient")
		header("🎮 Gameplay")
		toggle("🎥 Follow camera after throwing", "FollowCamera")
		toggle("👀 Show other players' throws", "ShowOthersThrows")
		toggle("🐶 Auto equip best pets after hatching", "AutoEquipPets")
		toggle("🔄 When storage is full, replace the worst animal", "ReplaceWorst")
		toggle("📉 Low graphics (fewer particles & ambient animals)", "LowGraphics")
		header("💵 Auto Sell (new catches of these rarities are sold instantly)")
		for i = 1, 6 do
			local rarity = Content.Rarity.Order[i]
			order += 1
			Lib.Toggle({ Text = rarity, Value = s.AutoSell and s.AutoSell[rarity] == true, LayoutOrder = order, Size = UDim2.new(1, -10, 0, 40), OnChange = function(v)
				local d = C.Data.Get()
				d.Settings.AutoSell[rarity] = v or nil
				C.Data.Request("SetSetting", { Key = "AutoSell", Rarity = rarity, Value = v }, { Silent = true })
			end, Parent = list })
		end
		header("ℹ️ " .. Content.Game.GameName .. "  v" .. Content.Game.Version)
	end

	function M.Open()
		build()
	end

	return M
end
