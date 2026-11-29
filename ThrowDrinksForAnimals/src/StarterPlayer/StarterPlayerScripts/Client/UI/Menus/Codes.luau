--!nonstrict
-- Codes menu: redeem promo codes (validated on the server).

return function(UI)
	local Lib, C = UI.Lib, UI.C
	local Col = Lib.Theme.Colors
	local root, content = UI.Window({ Name = "CodesMenu", Title = "Codes", Icon = "🎟️", Color = Col.Teal, Size = UDim2.fromOffset(560, 340) })
	local M: any = { Root = root }
	Lib.DarkText({ Size = UDim2.new(1, 0, 0, 40), Position = UDim2.fromOffset(0, 10), Text = "Enter a code to get free rewards!", MaxText = 24, Parent = content })
	local box = Lib.New("TextBox", {
		Size = UDim2.new(1, -40, 0, 56), Position = UDim2.fromOffset(20, 70), BackgroundColor3 = Col.PanelAlt, BackgroundTransparency = 0,
		PlaceholderText = "ENTER CODE", PlaceholderColor3 = Col.SubText, Text = "", TextColor3 = Col.Text, ClearTextOnFocus = false,
		Corner = 12, Stroke = 3, MaxText = 28, Parent = content,
	})
	local status = Lib.DarkText({ Size = UDim2.new(1, 0, 0, 30), Position = UDim2.fromOffset(0, 200), Text = "Follow the game's group for new codes 💖", MaxText = 18, TextColor3 = Col.SubText, Parent = content })
	local function redeem()
		local code = box.Text
		if #code == 0 then
			return
		end
		local res = C.Data.Request("RedeemCode", { Code = code }, { Silent = true })
		if res.Ok then
			status.Text = "✅ Code redeemed!"
			status.TextColor3 = Col.GreenDark
			box.Text = ""
			C.Audio.Play("Reward")
		else
			status.Text = "❌ " .. (res.Error or "Invalid code")
			status.TextColor3 = Col.RedDark
			C.Audio.Play("Error")
		end
	end
	Lib.Button({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 140), Size = UDim2.fromOffset(220, 50), Text = "Redeem", Color = "Green", OnClick = redeem, Parent = content })
	box.FocusLost:Connect(function(enter)
		if enter then
			redeem()
		end
	end)
	function M.Open()
		status.Text = "Follow the game's group for new codes 💖"
		status.TextColor3 = Col.SubText
	end
	return M
end
