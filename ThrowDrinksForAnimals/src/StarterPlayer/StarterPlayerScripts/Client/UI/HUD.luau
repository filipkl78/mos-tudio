--!nonstrict
-- HUD: profile + currencies (top-left), menu rail (left), rewards rail (right),
-- throw area with power meter / PERFECT zone / combo (bottom), training panel,
-- boost timers + event timer (top), storage warning and notification badges.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Formulas = require(Shared.Util.Formulas)
local Format = require(Shared.Util.Format)
local ModelFactory = require(Shared.Visual.ModelFactory)

local World = Content.World

return function(UI)
	local Lib = UI.Lib
	local C = UI.C
	local Col = Lib.Theme.Colors
	local player = Players.LocalPlayer
	local H: any = {}
	local root = Lib.New("Frame", { Name = "HUD", Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Parent = UI.HudLayer })
	H.Root = root
	H.Buttons = {}

	--------------------------------------------------------------------------------------
	-- Profile + currencies
	--------------------------------------------------------------------------------------
	local profile = Lib.New("TextButton", { Name = "Profile", Position = UDim2.fromOffset(12, 12), Size = UDim2.fromOffset(270, 66), BackgroundColor3 = Col.White, BackgroundTransparency = 0, Text = "", Corner = 16, Stroke = 3, Gradient = { Col.White, Col.PanelDark, 90 }, OnClick = function()
		UI.Open("Profile")
	end, Parent = root })
	local avatar = Lib.New("ImageLabel", { Size = UDim2.fromOffset(54, 54), Position = UDim2.fromOffset(6, 6), BackgroundColor3 = Col.Blue, BackgroundTransparency = 0, Corner = 27, Stroke = 2, Parent = profile })
	task.spawn(function()
		local ok, img = pcall(function()
			return Players:GetUserThumbnailAsync(player.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size100x100)
		end)
		if ok then
			avatar.Image = img
		end
	end)
	Lib.DarkText({ Size = UDim2.new(1, -72, 0, 26), Position = UDim2.fromOffset(66, 6), Text = player.DisplayName, TextXAlignment = Enum.TextXAlignment.Left, MaxText = 22, Parent = profile })
	local titleLabel = Lib.DarkText({ Size = UDim2.new(1, -72, 0, 22), Position = UDim2.fromOffset(66, 34), Text = "Rookie", TextXAlignment = Enum.TextXAlignment.Left, MaxText = 17, Parent = profile })

	local pills = Lib.New("Frame", { Position = UDim2.fromOffset(12, 84), Size = UDim2.fromOffset(240, 200), BackgroundTransparency = 1, List = { Padding = 6 }, Parent = root })
	local function pill(name, icon, color, order, onClick)
		local p = Lib.New("TextButton", { Name = name, Size = UDim2.fromOffset(230, 38), LayoutOrder = order, BackgroundColor3 = Col.White, BackgroundTransparency = 0, Text = "", Corner = 19, Stroke = 3, Gradient = { color, color:Lerp(Col.Ink, 0.3), 90 }, OnClick = onClick, Parent = pills })
		Lib.New("TextLabel", { Size = UDim2.fromOffset(34, 34), Position = UDim2.fromOffset(4, 2), Text = icon, Parent = p })
		local v = Lib.Text({ Name = "Value", Size = UDim2.new(1, -46, 0, 24), Position = UDim2.fromOffset(40, 2), Text = "0", TextXAlignment = Enum.TextXAlignment.Left, MaxText = 24, Parent = p })
		local sub = Lib.Text({ Name = "Sub", Size = UDim2.new(1, -46, 0, 12), Position = UDim2.fromOffset(40, 24), Text = "", TextXAlignment = Enum.TextXAlignment.Left, MaxText = 12, Parent = p })
		return p, v, sub
	end
	local _, cashV, cashSub = pill("Cash", "💵", Col.Cash, 1, function()
		UI.Open("Upgrades")
	end)
	local _, gemsV = pill("Gems", "💎", Col.Gems, 2, function()
		UI.Open("Shop", { Tab = "Gems" })
	end)
	local rebirthPill, rebirthV = pill("Rebirth", "♻️", Col.Rebirth, 3, function()
		UI.Open("Rebirth")
	end)
	local worldPill, worldV = pill("WorldTokens", "🌍", Col.WorldToken, 4, function()
		UI.Open("Shop", { Tab = "Perks" })
	end)
	local eventPill, eventV = pill("EventTokens", "🎉", Col.Event, 5, function()
		UI.Open("Events")
	end)
	local storageWarn = Lib.Button({ Size = UDim2.fromOffset(230, 34), Color = "Red", Text = "🏠 Storage full! Upgrade", TextSize = 17, LayoutOrder = 6, Visible = false, OnClick = function()
		UI.Open("Upgrades")
	end, Parent = pills })

	--------------------------------------------------------------------------------------
	-- Left rail (menus)
	--------------------------------------------------------------------------------------
	local left = Lib.New("Frame", { Name = "LeftRail", Position = UDim2.fromOffset(12, 300), Size = UDim2.fromOffset(144, 380), BackgroundTransparency = 1, Grid = { Cell = UDim2.fromOffset(68, 68), Padding = UDim2.fromOffset(8, 8) }, Parent = root })
	local MENU_BUTTONS = {
		{ "Drinks", "🥤", "Blue" }, { "Animals", "🐾", "Green" }, { "Pets", "🐶", "Orange" }, { "Shop", "🛒", "Pink" },
		{ "Upgrades", "⬆️", "Purple" }, { "Rebirth", "♻️", "Yellow" }, { "Worlds", "🌍", "Teal" }, { "Index", "📖", "Blue" },
		{ "Achievements", "🏆", "Yellow" }, { "Settings", "⚙️", "Gray" },
	}
	for i, b in ipairs(MENU_BUTTONS) do
		local btn = Lib.IconButton({ Name = b[1], Icon = b[2], Text = b[1] == "Achievements" and "Awards" or b[1], Color = b[3], LayoutOrder = i, OnClick = function()
			UI.Toggle(b[1])
		end, Parent = left })
		H.Buttons[b[1]] = btn
	end

	--------------------------------------------------------------------------------------
	-- Right rail (rewards / social)
	--------------------------------------------------------------------------------------
	local right = Lib.New("Frame", { Name = "RightRail", AnchorPoint = Vector2.new(1, 0.5), Position = UDim2.new(1, -12, 0.45, 0), Size = UDim2.fromOffset(68, 460), BackgroundTransparency = 1, Grid = { Cell = UDim2.fromOffset(68, 68), Padding = UDim2.fromOffset(8, 8) }, Parent = root })
	local RIGHT_BUTTONS = {
		{ "Daily", "🎁", "Pink" }, { "Gifts", "⏰", "Orange" }, { "Quests", "📜", "Yellow" },
		{ "Events", "🎉", "Purple" }, { "Codes", "🎟️", "Teal" }, { "Trade", "🤝", "Green" },
	}
	for i, b in ipairs(RIGHT_BUTTONS) do
		local btn = Lib.IconButton({ Name = b[1], Icon = b[2], Text = b[1], Color = b[3], LayoutOrder = i, OnClick = function()
			UI.Toggle(b[1] == "Gifts" and "Daily" or b[1], b[1] == "Gifts" and { Tab = "Playtime" } or nil)
		end, Parent = right })
		H.Buttons[b[1]] = btn
	end

	--------------------------------------------------------------------------------------
	-- Responsive layout: PC / tablet / phone (keeps the rails clear of the currency pills,
	-- the touch thumbstick (bottom-left) and the jump button (bottom-right))
	--------------------------------------------------------------------------------------
	local lastLayoutKey = nil
	local function visiblePills(): number
		local n = 0
		for _, ch in ipairs(pills:GetChildren()) do
			if ch:IsA("GuiObject") and ch.Visible then
				n += 1
			end
		end
		return n
	end
	local function relayout(force)
		local canvas = UI.Canvas()
		local compact = UI.IsCompact()
		local nPills = visiblePills()
		local key = ("%d:%d:%s:%d"):format(canvas.X, canvas.Y, tostring(compact), nPills)
		if key == lastLayoutKey and not force then
			return
		end
		lastLayoutKey = key
		profile.Visible = not compact
		local pillTop = compact and 8 or 84
		local pillW = compact and 200 or 230
		pills.Position = UDim2.fromOffset(12, pillTop)
		for _, ch in ipairs(pills:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch.Size = UDim2.fromOffset(pillW, ch.Size.Y.Offset)
			end
		end
		-- left rail (menus)
		local count = #MENU_BUTTONS
		local cell, gap = 68, 8
		local railX, railY = 12, pillTop + nPills * 44 + 8
		local limit = UI.ThumbstickTop() or (canvas.Y - 12)
		local cols
		if compact then
			-- phones: grid to the right of the currency pills, above the thumbstick
			cell, gap = 58, 6
			railX, railY = 12 + pillW + 10, 52
			cols = 5
		else
			cols = 2
			while cols < 5 and math.ceil(count / cols) * (cell + gap) - gap > limit - railY do
				cols += 1
			end
		end
		local rows = math.ceil(count / cols)
		left.Position = UDim2.fromOffset(railX, railY)
		left.Size = UDim2.fromOffset(cols * (cell + gap) - gap, rows * (cell + gap) - gap)
		local lg = left:FindFirstChildOfClass("UIGridLayout")
		lg.CellSize = UDim2.fromOffset(cell, cell)
		lg.CellPadding = UDim2.fromOffset(gap, gap)
		-- right rail (rewards)
		local rCount = #RIGHT_BUTTONS
		local rg = right:FindFirstChildOfClass("UIGridLayout")
		local jumpTop = UI.JumpTop()
		if compact then
			rg.CellSize = UDim2.fromOffset(58, 58)
			rg.CellPadding = UDim2.fromOffset(6, 6)
			right.AnchorPoint = Vector2.new(1, 0)
			right.Position = UDim2.new(1, -12, 0, 8)
			right.Size = UDim2.fromOffset(2 * 64 - 6, math.ceil(rCount / 2) * 64 - 6)
		else
			rg.CellSize = UDim2.fromOffset(68, 68)
			rg.CellPadding = UDim2.fromOffset(8, 8)
			local colsR = 1
			local h = rCount * 76 - 8
			local top = canvas.Y * 0.45 - h / 2
			if jumpTop and top + h > jumpTop - 8 then
				colsR = 2
				h = math.ceil(rCount / 2) * 76 - 8
			end
			right.AnchorPoint = Vector2.new(1, 0)
			right.Position = UDim2.new(1, -12, 0, math.max(60, math.min(canvas.Y * 0.45 - h / 2, (jumpTop or canvas.Y) - h - 12)))
			right.Size = UDim2.fromOffset(colsR * 76 - 8, h)
		end
	end
	H.Relayout = relayout
	UI.OnLayout(function()
		relayout(true)
	end)

	--------------------------------------------------------------------------------------
	-- Top centre: boosts + event timer
	--------------------------------------------------------------------------------------
	local top = Lib.New("Frame", { Name = "Top", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 10), Size = UDim2.fromOffset(560, 40), BackgroundTransparency = 1, List = { Dir = Enum.FillDirection.Horizontal, Padding = 6, HAlign = Enum.HorizontalAlignment.Center }, Parent = root })
	local worldLabel = Lib.Panel({ Size = UDim2.fromOffset(220, 36), BackgroundColor3 = Col.Shade, BackgroundTransparency = 0.25, LayoutOrder = 0, Parent = top })
	local worldText = Lib.Text({ Size = UDim2.new(1, -12, 1, -6), Position = UDim2.fromOffset(6, 3), Text = "🌍 Green Paradise", MaxText = 18, Parent = worldLabel })
	local boostFrames = {}
	for i, t in ipairs({ "Cash", "Luck", "Training", "SuperLuck", "Event" }) do
		local def = Content.Monetization.Boosts[t]
		local f = Lib.Panel({ Size = UDim2.fromOffset(96, 36), BackgroundColor3 = Col.Yellow, LayoutOrder = i, Visible = false, Parent = top })
		local tl = Lib.Text({ Size = UDim2.new(1, -8, 1, -6), Position = UDim2.fromOffset(4, 3), Text = def.Icon, MaxText = 18, Parent = f })
		boostFrames[t] = { Frame = f, Label = tl, Icon = def.Icon }
	end
	local eventTimer = Lib.Button({ Size = UDim2.fromOffset(200, 36), Color = "Purple", Text = "🎉 Event", TextSize = 16, LayoutOrder = 10, OnClick = function()
		UI.Open("Events")
	end, Parent = top })

	--------------------------------------------------------------------------------------
	-- Bottom: throw area
	--------------------------------------------------------------------------------------
	local bottom = Lib.New("Frame", { Name = "ThrowArea", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.fromOffset(760, 190), BackgroundTransparency = 1, Parent = root })
	H.ThrowArea = bottom
	-- power meter
	local meter = Lib.Panel({ Name = "Meter", AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 22), Size = UDim2.fromOffset(380, 28), BackgroundColor3 = Col.Shade, BackgroundTransparency = 0.2, Parent = bottom })
	local meterFill = Lib.New("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Col.White, BackgroundTransparency = 0, Corner = 12, Gradient = { Col.Green, Col.Orange, 0 }, Parent = meter })
	local perfectZone = Lib.New("Frame", { AnchorPoint = Vector2.new(1, 0), Position = UDim2.fromScale(1, 0), Size = UDim2.fromScale(0.07, 1), BackgroundColor3 = Col.Yellow, BackgroundTransparency = 0.15, Corner = 10, ZIndex = 2, Parent = meter })
	local meterText = Lib.Text({ Size = UDim2.new(1, 0, 1, -4), Position = UDim2.fromOffset(0, 2), Text = "HOLD TO CHARGE", MaxText = 17, ZIndex = 3, Parent = meter })
	local comboLabel = Lib.Text({ AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 0, 20), Size = UDim2.fromOffset(300, 24), Text = "", TextColor3 = Col.Orange, MaxText = 22, Parent = bottom })
	-- throw button
	local throwBtn = Lib.New("TextButton", { Name = "ThrowButton", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(128, 128), BackgroundColor3 = Col.White, BackgroundTransparency = 0, Text = "", Corner = 64, Stroke = 4, Gradient = { Col.Red, Col.RedDark, 90 }, Hover = true, Parent = bottom })
	local throwIcon = Lib.New("TextLabel", { Size = UDim2.new(1, 0, 0.5, 0), Position = UDim2.fromScale(0, 0.1), Text = "🥤", Parent = throwBtn })
	local throwText = Lib.Text({ Size = UDim2.new(0.9, 0, 0.26, 0), Position = UDim2.new(0.05, 0, 0.6, 0), Text = "THROW", MaxText = 30, Parent = throwBtn })
	local cooldownShade = Lib.New("Frame", { AnchorPoint = Vector2.new(0, 1), Position = UDim2.fromScale(0, 1), Size = UDim2.fromScale(1, 0), BackgroundColor3 = Col.Shade, BackgroundTransparency = 0.5, Corner = 64, ZIndex = 3, Parent = throwBtn })
	throwBtn.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			C.Throw.BeginCharge()
		end
	end)
	throwBtn.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			C.Throw.Release()
		end
	end)
	-- auto throw toggle
	local autoBtn = Lib.Button({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 74, 1, -6), Size = UDim2.fromOffset(96, 40), Color = "Gray", Text = "AUTO", TextSize = 18, Visible = false, OnClick = function()
		local data = C.Data.Get()
		local value = not (data and data.Settings.AutoThrow)
		data.Settings.AutoThrow = value
		C.Data.Request("SetSetting", { Key = "AutoThrow", Value = value })
		H.Update()
	end, Parent = bottom })
	-- drink card
	local drinkCard = Lib.New("TextButton", { AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.5, -82, 1, -8), Size = UDim2.fromOffset(220, 78), BackgroundColor3 = Col.White, BackgroundTransparency = 0, Text = "", Corner = 16, Stroke = 3, Gradient = { Col.White, Col.PanelDark, 90 }, OnClick = function()
		UI.Open("Drinks")
	end, Parent = bottom })
	local drinkIconHolder = Lib.New("Frame", { Size = UDim2.fromOffset(70, 70), Position = UDim2.fromOffset(4, 4), BackgroundTransparency = 1, Parent = drinkCard })
	local drinkName = Lib.DarkText({ Size = UDim2.new(1, -82, 0, 28), Position = UDim2.fromOffset(78, 8), Text = "Water Bottle", TextXAlignment = Enum.TextXAlignment.Left, MaxText = 20, Parent = drinkCard })
	local drinkRarity = Lib.Text({ Size = UDim2.new(1, -82, 0, 22), Position = UDim2.fromOffset(78, 40), Text = "Common", TextXAlignment = Enum.TextXAlignment.Left, MaxText = 16, Parent = drinkCard })
	-- stats card
	local statsCard = Lib.Panel({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 180, 1, -8), Size = UDim2.fromOffset(200, 92), Parent = bottom })
	local powerText = Lib.DarkText({ Size = UDim2.new(1, -12, 0, 26), Position = UDim2.fromOffset(8, 4), Text = "💪 10", TextXAlignment = Enum.TextXAlignment.Left, MaxText = 20, Parent = statsCard })
	local bestText = Lib.DarkText({ Size = UDim2.new(1, -12, 0, 26), Position = UDim2.fromOffset(8, 32), Text = "📏 Best 0m", TextXAlignment = Enum.TextXAlignment.Left, MaxText = 18, Parent = statsCard })
	local previewText = Lib.DarkText({ Size = UDim2.new(1, -12, 0, 24), Position = UDim2.fromOffset(8, 60), Text = "🎯 ~10m · Zone 1", TextXAlignment = Enum.TextXAlignment.Left, MaxText = 16, TextColor3 = Col.SubText, Parent = statsCard })

	-- training panel (replaces the throw area while training)
	local trainPanel = Lib.New("Frame", { Name = "TrainPanel", AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Size = UDim2.fromOffset(520, 170), BackgroundTransparency = 1, Visible = false, Parent = root })
	local trainTitle = Lib.Text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0), Size = UDim2.fromOffset(500, 30), Text = "Training", MaxText = 24, Parent = trainPanel })
	local trainGain = Lib.Text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 30), Size = UDim2.fromOffset(500, 22), Text = "", TextColor3 = Col.Yellow, MaxText = 18, Parent = trainPanel })
	local trainBtn = Lib.New("TextButton", { AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, 0), Size = UDim2.fromOffset(118, 110), BackgroundColor3 = Col.White, BackgroundTransparency = 0, Text = "", Corner = 55, Stroke = 4, Gradient = { Col.Orange, Col.OrangeDark, 90 }, Hover = true, Parent = trainPanel })
	Lib.New("TextLabel", { Size = UDim2.new(1, 0, 0.5, 0), Position = UDim2.fromScale(0, 0.1), Text = "💪", Parent = trainBtn })
	Lib.Text({ Size = UDim2.new(0.9, 0, 0.26, 0), Position = UDim2.new(0.05, 0, 0.6, 0), Text = "TRAIN", MaxText = 28, Parent = trainBtn })
	local trainScale = trainBtn:FindFirstChildOfClass("UIScale")
	trainBtn.Activated:Connect(function()
		C.Training.Rep()
	end)
	local autoTrainBtn = Lib.Button({ AnchorPoint = Vector2.new(0, 1), Position = UDim2.new(0.5, 70, 1, -30), Size = UDim2.fromOffset(130, 40), Color = "Gray", Text = "AUTO TRAIN", TextSize = 16, OnClick = function()
		local data = C.Data.Get()
		local stats = C.Data.Stats()
		if not stats.AutoTrain then
			UI.Toast("Auto Train: buy it in Upgrades (gems) or reach Rebirth 2", "Info", "🤖")
			return
		end
		local value = not data.Settings.AutoTrain
		data.Settings.AutoTrain = value
		C.Data.Request("SetSetting", { Key = "AutoTrain", Value = value })
		H.Update()
	end, Parent = trainPanel })
	Lib.Button({ AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.5, -70, 1, -30), Size = UDim2.fromOffset(110, 40), Color = "Red", Text = "LEAVE", TextSize = 16, OnClick = function()
		C.Training.Leave()
	end, Parent = trainPanel })

	--------------------------------------------------------------------------------------
	-- API used by controllers
	--------------------------------------------------------------------------------------
	local meterFlashUntil = 0
	function H.MeterReleased(m)
		meterFlashUntil = os.clock() + 0.6
		meterFill.Size = UDim2.fromScale(m, 1)
		local stats = C.Data.Stats()
		if Formulas.IsPerfect(m, stats) then
			meterText.Text = "✨ PERFECT! ✨"
			C.Audio.Play("PerfectReady")
		else
			meterText.Text = math.floor(m * 100) .. "%"
		end
	end

	local comboUntil = 0
	function H.ThrowFeedback(r)
		if r.Combo and r.Combo >= 2 then
			comboLabel.Text = "🔥 x" .. r.Combo .. " COMBO  (+" .. math.floor(r.Combo * Content.Economy.ComboStep * 100) .. "%)"
			comboUntil = os.clock() + (C.Data.Stats().ComboWindow or 5)
			C.Audio.Play("Combo", { Pitch = 1 + math.min(r.Combo, 25) * 0.03 })
		end
	end

	function H.TrainPulse()
		if trainScale then
			trainScale.Scale = 0.9
			Lib.Tween(trainScale, 0.15, { Scale = 1 })
		end
	end

	local trainingStation = nil
	function H.SetTraining(station)
		trainingStation = station
		trainPanel.Visible = station ~= nil
		bottom.Visible = station == nil
		if station then
			trainTitle.Text = "🏋️ " .. station.Name
		end
		H.Update()
	end

	local lastDrink = nil
	function H.Update()
		local data = C.Data.Get()
		local stats = C.Data.Stats()
		if not data or not stats then
			return
		end
		cashV.Text = Format.Number(data.Cash)
		cashSub.Text = "+" .. Format.Number(stats.Income) .. "/s"
		gemsV.Text = Format.Number(data.Gems)
		rebirthV.Text = Format.Number(data.RebirthTokens) .. "  ·  R" .. data.Rebirths
		rebirthPill.Visible = data.Rebirths > 0 or data.RebirthTokens > 0
		worldV.Text = Format.Number(data.WorldTokens)
		worldPill.Visible = data.WorldTokens > 0 or data.Worlds.HighestEver > 1
		local evId = ReplicatedStorage:GetAttribute("ActiveEvent")
		local ev = evId and Content.Event.Get(evId)
		if ev then
			eventV.Text = Format.Number(data.EventTokens[ev.Id] or 0) .. " " .. ev.CurrencyIcon
			eventPill.Visible = (data.EventTokens[ev.Id] or 0) > 0 or player:GetAttribute("Location") == "Event"
		else
			eventPill.Visible = false
		end
		local title = Content.Cosmetic.Titles[data.Cosmetics.Title]
		titleLabel.Text = (title and title.Name or "Rookie") .. (data.Rebirths > 0 and ("  ·  ♻️ " .. data.Rebirths) or "")
		titleLabel.TextColor3 = title and title.Color or Col.SubText
		storageWarn.Visible = Formulas.AnimalCount(data) >= stats.Capacity
		relayout()
		-- drink card
		local drinkDef, ds = Formulas.GetEquippedDrinkStats(data)
		if lastDrink ~= drinkDef.Id then
			lastDrink = drinkDef.Id
			Lib.Clear(drinkIconHolder)
			Lib.Viewport({ Size = UDim2.fromScale(1, 1), Parent = drinkIconHolder }, function()
				return ModelFactory.BuildDrink(drinkDef, { NoFx = true })
			end)
			drinkName.Text = drinkDef.Name
			drinkRarity.Text = drinkDef.Rarity
			drinkRarity.TextColor3 = Content.Rarity.Color(drinkDef.Rarity)
			throwIcon.Text = "🥤"
		end
		powerText.Text = "💪 " .. Format.Number(data.ThrowPower)
		bestText.Text = "📏 Best " .. Format.Distance(data.BestDistance)
		local loc = player:GetAttribute("Location") or "World:1"
		local wid = tonumber(string.match(loc, "^World:(%d+)$"))
		local preview = Formulas.ThrowDistance(data.ThrowPower, ds, stats, 1, false, false, 0)
		if wid then
			local world = World.Get(wid)
			local zone = World.ZoneForDistance(world, preview)
			previewText.Text = "🎯 ~" .. Format.Distance(preview) .. " · Zone " .. zone .. "/6"
			worldText.Text = "🌍 " .. world.Name
		else
			previewText.Text = "🎯 ~" .. Format.Distance(preview)
			worldText.Text = "🎉 Event Area"
		end
		autoBtn.Visible = stats.AutoThrow
		Lib.SetButtonColor(autoBtn, data.Settings.AutoThrow and "Green" or "Gray")
		Lib.SetButtonText(autoBtn, data.Settings.AutoThrow and "AUTO ON" or "AUTO")
		Lib.SetButtonColor(autoTrainBtn, (stats.AutoTrain and data.Settings.AutoTrain) and "Green" or "Gray")
		if trainingStation then
			trainGain.Text = "+" .. Format.Number(C.Training.GainPerRep()) .. " 💪 per rep  ·  " .. Format.Number(data.ThrowPower) .. " Throw Power"
		end
		perfectZone.Size = UDim2.fromScale(math.clamp(stats.PerfectWindow, 0.02, 0.3), 1)
	end

	-- badges: claimable rewards
	local function updateBadges()
		local data = C.Data.Get()
		if not data then
			return
		end
		local claimableQuests = 0
		local q = data.Quests
		for _, list in ipairs({ q.Daily.List, q.Weekly.List }) do
			for _, e in ipairs(list) do
				if not e.C and e.P >= e.T then
					claimableQuests += 1
				end
			end
		end
		for _, st in pairs(q.Chains) do
			if not st.Done and st.T and st.T > 0 and st.P >= st.T then
				claimableQuests += 1
			end
		end
		Lib.SetBadge(H.Buttons.Quests, claimableQuests)
		local today = math.floor(C.Data.ServerNow() / 86400)
		Lib.SetBadge(H.Buttons.Daily, (data.Daily.LastDay or 0) < today)
		local gifts = 0
		for i, g in ipairs(Content.Reward.Playtime) do
			if not data.Playtime.Claimed[tostring(i)] and data.Playtime.Seconds >= g.Minutes * 60 then
				gifts += 1
			end
		end
		Lib.SetBadge(H.Buttons.Gifts, gifts)
		local ach = 0
		for _, a in ipairs(Content.Achievement.List) do
			local nextTier = (data.Achievements[a.Id] or 0) + 1
			if a.Tiers[nextTier] and C.UI.AchievementStat(data, a.Stat) >= a.Tiers[nextTier] then
				ach += 1
			end
		end
		Lib.SetBadge(H.Buttons.Achievements, ach)
		local ok = Formulas.CanRebirth(data)
		Lib.SetBadge(H.Buttons.Rebirth, ok)
		local nextWorld = World.Get(data.Worlds.Highest + 1)
		Lib.SetBadge(H.Buttons.Worlds, nextWorld and (Formulas.CanUnlockWorld(data, nextWorld.Id)) or false)
	end

	-- per-frame meter + cooldown, 4x per second for the rest
	RunService.RenderStepped:Connect(function()
		if C.Throw.IsCharging() then
			local m = C.Throw.Meter()
			meterFill.Size = UDim2.fromScale(m, 1)
			local perfect = Formulas.IsPerfect(m, C.Data.Stats())
			meterText.Text = perfect and "RELEASE NOW!" or "CHARGING..."
			meterText.TextColor3 = perfect and Col.Yellow or Col.White
		elseif os.clock() > meterFlashUntil then
			meterFill.Size = UDim2.fromScale(0, 1)
			meterText.Text = C.Throw.IsOnPad() and "HOLD TO CHARGE" or "GO TO THE THROW PAD"
			meterText.TextColor3 = Col.White
		end
		local cdLeft = C.Throw.CooldownLeft()
		local stats = C.Data.Stats()
		local cd = stats and stats.Cooldown or 1.5
		cooldownShade.Size = UDim2.fromScale(1, math.clamp(cdLeft / cd, 0, 1))
		throwText.Text = cdLeft > 0.05 and string.format("%.1f", cdLeft) or "THROW"
		if os.clock() > comboUntil and comboLabel.Text ~= "" then
			comboLabel.Text = ""
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.25)
			pcall(H.Update)
			-- boosts / event timers
			local data = C.Data.Get()
			if data then
				local now = C.Data.ServerNow()
				for t, f in pairs(boostFrames) do
					local exp = data.Boosts[t]
					f.Frame.Visible = exp ~= nil and exp > now
					if f.Frame.Visible then
						f.Label.Text = f.Icon .. " " .. Format.Time(exp - now)
					end
				end
				local evId = ReplicatedStorage:GetAttribute("ActiveEvent")
				local ev = evId and Content.Event.Get(evId)
				local ends = ReplicatedStorage:GetAttribute("EventEndsAt") or 0
				eventTimer.Visible = ev ~= nil
				if ev then
					Lib.SetButtonText(eventTimer, ev.CurrencyIcon .. " " .. ev.Name:gsub(" Event", "") .. " · " .. Format.Time(ends - now))
				end
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(1)
			pcall(updateBadges)
		end
	end)

	function H.Pulse(name: string)
		local btn = H.Buttons[name]
		local scale = btn and btn:FindFirstChildOfClass("UIScale")
		if scale then
			scale.Scale = 1.25
			Lib.Tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
		end
	end

	return H
end
