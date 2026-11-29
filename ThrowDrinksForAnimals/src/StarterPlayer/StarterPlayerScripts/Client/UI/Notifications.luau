--!nonstrict
-- Notifications: toasts, reward popups, announcements, catch cards, rarity cinematics,
-- banners, world titles, fades, the loading screen and the tutorial hint.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local ModelFactory = require(Shared.Visual.ModelFactory)
local Format = require(Shared.Util.Format)

local Rarity = Content.Rarity
local Animal = Content.Animal

return function(UI)
	local Lib = UI.Lib
	local C = UI.C
	local Col = Lib.Theme.Colors
	local overlay = UI.Overlay
	local N: any = {}

	--------------------------------------------------------------------------------------
	-- Toasts
	--------------------------------------------------------------------------------------
	local toastStack = Lib.New("Frame", {
		Name = "Toasts",
		AnchorPoint = Vector2.new(1, 1),
		Position = UDim2.new(1, -96, 1, -200),
		Size = UDim2.fromOffset(380, 300),
		BackgroundTransparency = 1,
		List = { Padding = 6, VAlign = Enum.VerticalAlignment.Bottom, HAlign = Enum.HorizontalAlignment.Right },
		Parent = overlay,
	})
	local KIND_COLOR = { Info = Col.Blue, Success = Col.Green, Error = Col.Red, Warning = Col.Orange, Reward = Col.Yellow, Rare = Col.Purple }
	local toastCount = 0
	function N.Toast(text: string, kind, icon)
		toastCount += 1
		local children = toastStack:GetChildren()
		local frames = {}
		for _, ch in ipairs(children) do
			if ch:IsA("Frame") then
				table.insert(frames, ch)
			end
		end
		if #frames >= 5 then
			frames[1]:Destroy()
		end
		local color = KIND_COLOR[kind or "Info"] or Col.Blue
		local t = Lib.Panel({ Size = UDim2.fromOffset(370, 48), LayoutOrder = toastCount, BackgroundColor3 = Col.White, StrokeColor = color, Parent = toastStack })
		t:FindFirstChildOfClass("UIStroke").Thickness = 3
		Lib.New("TextLabel", { Size = UDim2.fromOffset(36, 36), Position = UDim2.fromOffset(6, 6), Text = icon or "🔔", Parent = t })
		Lib.DarkText({ Size = UDim2.new(1, -52, 1, -10), Position = UDim2.fromOffset(46, 5), Text = text, TextXAlignment = Enum.TextXAlignment.Left, TextWrapped = true, MaxText = 19, Parent = t })
		local scale = Instance.new("UIScale")
		scale.Scale = 0.6
		scale.Parent = t
		Lib.Tween(scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
		task.delay(3.6, function()
			if t.Parent then
				Lib.Tween(scale, 0.2, { Scale = 0 })
				task.wait(0.22)
				t:Destroy()
			end
		end)
		if kind ~= "Error" then
			C.Audio.Play("Notify")
		end
	end

	--------------------------------------------------------------------------------------
	-- Reward popup (queued)
	--------------------------------------------------------------------------------------
	local popupQueue = {}
	local popupShowing = false
	local function showNextPopup()
		if popupShowing or #popupQueue == 0 then
			return
		end
		popupShowing = true
		local p = table.remove(popupQueue, 1)
		local dim = Lib.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Col.Shade, BackgroundTransparency = 0.45, ZIndex = 40, Parent = overlay })
		local card = Lib.Panel({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(440, 120 + #p.Lines * 34), ZIndex = 41, Parent = dim })
		Lib.New("TextLabel", { Size = UDim2.fromOffset(70, 70), Position = UDim2.new(0.5, -35, 0, -40), Text = p.Icon or "🎁", ZIndex = 42, Parent = card })
		Lib.DarkText({ Size = UDim2.new(1, -30, 0, 36), Position = UDim2.fromOffset(15, 32), Text = p.Title, MaxText = 28, ZIndex = 42, Parent = card })
		for i, line in ipairs(p.Lines) do
			Lib.DarkText({ Size = UDim2.new(1, -40, 0, 30), Position = UDim2.fromOffset(20, 68 + (i - 1) * 32), Text = line, MaxText = 22, TextColor3 = Col.SubText, ZIndex = 42, Parent = card })
		end
		local btn = Lib.Button({ Size = UDim2.fromOffset(180, 46), AnchorPoint = Vector2.new(0.5, 1), Position = UDim2.new(0.5, 0, 1, -12), Color = "Green", Text = "Awesome!", ZIndex = 43, Parent = card })
		local scale = Instance.new("UIScale")
		scale.Scale = 0.5
		scale.Parent = card
		Lib.Tween(scale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back)
		C.Audio.Play("Reward")
		local closed = false
		local function close()
			if closed then
				return
			end
			closed = true
			dim:Destroy()
			popupShowing = false
			task.delay(0.15, showNextPopup)
		end
		btn.Activated:Connect(close)
		task.delay(8, close)
		if UI.GamepadSelect then
			UI.GamepadSelect(btn)
		end
	end
	function N.Popup(title: string, lines, icon)
		table.insert(popupQueue, { Title = title, Lines = lines or {}, Icon = icon })
		showNextPopup()
	end

	--------------------------------------------------------------------------------------
	-- Announcements (server / global)
	--------------------------------------------------------------------------------------
	local announceQueue = {}
	local announcing = false
	local function nextAnnounce()
		if announcing or #announceQueue == 0 then
			return
		end
		announcing = true
		local a = table.remove(announceQueue, 1)
		local color = a.Color and Color3.fromHex(a.Color) or Col.Yellow
		local bar = Lib.Panel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, -60), Size = UDim2.fromOffset(640, 46), BackgroundColor3 = Col.Shade, BackgroundTransparency = 0.15, StrokeColor = color, ZIndex = 30, Parent = overlay })
		Lib.Text({ Size = UDim2.new(1, -20, 1, -8), Position = UDim2.fromOffset(10, 4), Text = (a.Icon or "📣") .. " " .. a.Text, TextColor3 = color, MaxText = 22, ZIndex = 31, Parent = bar })
		Lib.Tween(bar, 0.35, { Position = UDim2.new(0.5, 0, 0, 118) }, Enum.EasingStyle.Back)
		task.delay(4.2, function()
			Lib.Tween(bar, 0.3, { Position = UDim2.new(0.5, 0, 0, -60) })
			task.wait(0.32)
			bar:Destroy()
			announcing = false
			nextAnnounce()
		end)
	end
	function N.Announce(text: string, colorHex, icon)
		table.insert(announceQueue, { Text = text, Color = colorHex, Icon = icon })
		if #announceQueue > 6 then
			table.remove(announceQueue, 1)
		end
		nextAnnounce()
	end

	--------------------------------------------------------------------------------------
	-- Catch cards (small, stacked, not modal)
	--------------------------------------------------------------------------------------
	local catchStack = Lib.New("Frame", {
		Name = "Catches",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -96, 0.42, 0),
		Size = UDim2.fromOffset(250, 330),
		BackgroundTransparency = 1,
		List = { Padding = 6, VAlign = Enum.VerticalAlignment.Bottom, HAlign = Enum.HorizontalAlignment.Right },
		Parent = overlay,
	})
	local catchOrder = 0
	function N.CatchCard(def, tier, result, isNew)
		if not def then
			return
		end
		catchOrder += 1
		local frames = {}
		for _, ch in ipairs(catchStack:GetChildren()) do
			if ch:IsA("Frame") then
				table.insert(frames, ch)
			end
		end
		if #frames >= 5 then
			frames[1]:Destroy()
		end
		local rc = Rarity.Color(def.Rarity)
		local card = Lib.Panel({ Size = UDim2.fromOffset(240, 58), LayoutOrder = catchOrder, Gradient = { rc:Lerp(Col.White, 0.5), rc:Lerp(Col.White, 0.1), 0 }, Parent = catchStack })
		Lib.Viewport({ Size = UDim2.fromOffset(52, 52), Position = UDim2.fromOffset(3, 3), Parent = card }, function()
			return ModelFactory.BuildAnimal(def, tier, { NoFx = true }).Model
		end)
		local tierName = tier > 0 and (Animal.GetTier(tier).Name .. " ") or ""
		Lib.Text({ Size = UDim2.new(1, -64, 0.5, 0), Position = UDim2.fromOffset(60, 3), Text = tierName .. def.Name, TextXAlignment = Enum.TextXAlignment.Left, MaxText = 20, Parent = card })
		local sub = def.Rarity
		if result == "Sold" then
			sub ..= " · sold 💵"
		elseif result == "Replaced" then
			sub ..= " · replaced worst"
		end
		Lib.Text({ Size = UDim2.new(1, -64, 0.4, 0), Position = UDim2.new(0, 60, 0.52, 0), Text = sub, TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = Col.White, MaxText = 15, Parent = card })
		if isNew then
			Lib.Text({ Size = UDim2.fromOffset(52, 22), Position = UDim2.new(1, -56, 0, -6), BackgroundColor3 = Col.Red, BackgroundTransparency = 0, Text = "NEW!", MaxText = 15, Corner = 8, ZIndex = 3, Parent = card })
		end
		local scale = Instance.new("UIScale")
		scale.Scale = 0.3
		scale.Parent = card
		Lib.Tween(scale, 0.25, { Scale = 1 }, Enum.EasingStyle.Back)
		local r = Rarity.Get(def.Rarity)
		C.Audio.Play(r.Index >= 3 and "CatchRare" or "Catch", { Pitch = 0.9 + r.Index * 0.05 })
		task.delay(3.2, function()
			if card.Parent then
				Lib.Tween(scale, 0.2, { Scale = 0 })
				task.wait(0.22)
				card:Destroy()
			end
		end)
		if isNew then
			C.UI.Tutorial("Catch")
		end
		UI.Pulse("Animals")
	end

	--------------------------------------------------------------------------------------
	-- Rarity cinematic (Legendary and above)
	--------------------------------------------------------------------------------------
	local cineQueue = {}
	local cinePlaying = false
	local function playCinematic(spec)
		cinePlaying = true
		local color = spec.Color
		local root = Lib.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Col.Shade, BackgroundTransparency = 1, ZIndex = 60, Parent = overlay })
		Lib.Tween(root, 0.25, { BackgroundTransparency = spec.Big and 0.25 or 0.5 })
		local flash = Lib.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = color:Lerp(Col.White, 0.5), BackgroundTransparency = 0.2, ZIndex = 61, Parent = root })
		Lib.Tween(flash, 0.5, { BackgroundTransparency = 1 })
		local rays = Lib.New("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.45), Size = UDim2.fromOffset(900, 900), BackgroundTransparency = 1, ZIndex = 61, Parent = root })
		for i = 0, 11 do
			local ray = Lib.New("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), Size = UDim2.fromOffset(70, 900), Rotation = i * 15, BackgroundColor3 = color, BackgroundTransparency = 0.55, ZIndex = 61, Parent = rays })
			local g = Instance.new("UIGradient")
			g.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(0.5, 0.2), NumberSequenceKeypoint.new(1, 1) })
			g.Rotation = 90
			g.Parent = ray
		end
		local vp
		if spec.Builder then
			vp = Lib.Viewport({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.42), Size = UDim2.fromOffset(300, 300), ZIndex = 63, Parent = root }, spec.Builder)
		end
		local title = Lib.Text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.64), Size = UDim2.fromOffset(700, 70), Text = spec.Title, TextColor3 = color, ZIndex = 64, Parent = root })
		Lib.Text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.75), Size = UDim2.fromOffset(600, 44), Text = spec.Sub or "", ZIndex = 64, Parent = root })
		local tScale = Instance.new("UIScale")
		tScale.Scale = 2.2
		tScale.Parent = title
		Lib.Tween(tScale, 0.4, { Scale = 1 }, Enum.EasingStyle.Back)
		if spec.Sound then
			C.Audio.Play(spec.Sound)
		end
		C.Effects.Shake(spec.Big and 0.8 or 0.4, 0.5)
		local start = os.clock()
		local conn = RunService.RenderStepped:Connect(function()
			local t = os.clock() - start
			rays.Rotation = t * 25
			if spec.Rainbow then
				title.TextColor3 = Color3.fromHSV((t * 0.4) % 1, 0.7, 1)
			end
			if vp and vp.CurrentCamera then
				local m = vp:FindFirstChildOfClass("Model")
				if m then
					local cf, size = m:GetBoundingBox()
					local dist = size.Magnitude * 0.5 / math.tan(math.rad(17.5)) * 1.05
					local a = t * 1.2
					vp.CurrentCamera.CFrame = CFrame.lookAt(cf.Position + Vector3.new(math.sin(a), 0.35, -math.cos(a)) * dist, cf.Position)
				end
			end
		end)
		task.delay(spec.Duration, function()
			Lib.Tween(root, 0.3, { BackgroundTransparency = 1 })
			for _, d in ipairs(root:GetDescendants()) do
				if d:IsA("TextLabel") then
					Lib.Tween(d, 0.3, { TextTransparency = 1, TextStrokeTransparency = 1 })
				elseif d:IsA("ViewportFrame") then
					Lib.Tween(d, 0.3, { ImageTransparency = 1 })
				elseif d:IsA("Frame") and d ~= root then
					Lib.Tween(d, 0.3, { BackgroundTransparency = 1 })
				end
			end
			task.wait(0.32)
			conn:Disconnect()
			root:Destroy()
			cinePlaying = false
			if #cineQueue > 0 then
				playCinematic(table.remove(cineQueue, 1))
			end
		end)
	end
	local function queueCinematic(spec)
		if cinePlaying then
			if #cineQueue < 4 then
				table.insert(cineQueue, spec)
			end
		else
			playCinematic(spec)
		end
	end
	function N.Cinematic(def, tier, isNew)
		local r = Rarity.Get(def.Rarity)
		local tierName = (tier or 0) > 0 and (Animal.GetTier(tier).Name .. " ") or ""
		queueCinematic({
			Title = string.upper(def.Rarity) .. "!",
			Sub = (isNew and "NEW! " or "") .. tierName .. def.Name,
			Color = r.Rainbow and Color3.fromRGB(255, 120, 230) or r.Color,
			Rainbow = r.Rainbow,
			Big = r.Cinematic >= 2,
			Duration = r.Cinematic >= 2 and 3 or 2,
			Sound = r.Index >= 8 and "CatchSecret" or "CatchLegendary",
			Builder = function()
				return ModelFactory.BuildAnimal(def, tier, { NoFx = true }).Model
			end,
		})
	end
	function N.RebirthCinematic(rebirths, tokens)
		queueCinematic({
			Title = "♻️ REBIRTH #" .. tostring(rebirths) .. "!",
			Sub = "+" .. tostring(tokens) .. " Rebirth Tokens · permanent boosts increased!",
			Color = Col.Orange, Big = true, Duration = 3, Sound = "Reward",
		})
	end
	function N.FusionCinematic(id, tier, count)
		local def = Animal.Get(id)
		if not def then
			return
		end
		local t = Animal.GetTier(tier)
		queueCinematic({
			Title = "🧪 " .. string.upper(t.Name) .. " " .. string.upper(def.Name) .. "!",
			Sub = (count and count > 1) and (count .. " fusions completed · x" .. t.Mult .. " income") or ("x" .. t.Mult .. " income"),
			Color = t.Color or Col.Purple, Big = tier >= 3, Duration = 2.4, Sound = "Fusion",
			Builder = function()
				return ModelFactory.BuildAnimal(def, tier, { NoFx = true }).Model
			end,
		})
	end

	--------------------------------------------------------------------------------------
	-- Banner / world title / fade
	--------------------------------------------------------------------------------------
	function N.Banner(text: string, color)
		local label = Lib.Text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.3), Size = UDim2.fromOffset(760, 60), Text = text, TextColor3 = color or Col.Yellow, ZIndex = 50, Parent = overlay })
		local scale = Instance.new("UIScale")
		scale.Scale = 0.3
		scale.Parent = label
		Lib.Tween(scale, 0.35, { Scale = 1 }, Enum.EasingStyle.Back)
		task.delay(2, function()
			Lib.Tween(label, 0.4, { TextTransparency = 1, TextStrokeTransparency = 1, Position = UDim2.fromScale(0.5, 0.25) })
			task.wait(0.42)
			label:Destroy()
		end)
	end

	function N.WorldTitle(text: string, color)
		local holder = Lib.New("Frame", { AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 60), Size = UDim2.fromOffset(760, 70), BackgroundTransparency = 1, ZIndex = 20, Parent = overlay })
		local t = Lib.Text({ Size = UDim2.fromScale(1, 1), Text = text, TextColor3 = color or Col.White, TextTransparency = 1, TextStrokeTransparency = 1, ZIndex = 20, Parent = holder })
		Lib.Tween(t, 0.6, { TextTransparency = 0, TextStrokeTransparency = 0 })
		task.delay(2.8, function()
			Lib.Tween(t, 0.8, { TextTransparency = 1, TextStrokeTransparency = 1 })
			task.wait(0.85)
			holder:Destroy()
		end)
	end

	local fader = Lib.New("Frame", { Size = UDim2.fromScale(1, 1), BackgroundColor3 = Color3.new(0, 0, 0), BackgroundTransparency = 1, ZIndex = 90, Visible = false, Parent = overlay })
	function N.Fade(duration)
		fader.Visible = true
		fader.BackgroundTransparency = 1
		Lib.Tween(fader, duration or 0.3, { BackgroundTransparency = 0 })
		task.delay((duration or 0.3) + 0.35, function()
			Lib.Tween(fader, 0.45, { BackgroundTransparency = 1 })
			task.wait(0.5)
			fader.Visible = false
		end)
	end

	--------------------------------------------------------------------------------------
	-- Loading screen
	--------------------------------------------------------------------------------------
	function N.Loading()
		local root = Lib.New("Frame", { Name = "Loading", Size = UDim2.fromScale(1, 1), BackgroundColor3 = Col.White, Gradient = { Color3.fromRGB(90, 180, 255), Color3.fromRGB(150, 90, 255), 45 }, ZIndex = 100, Parent = overlay })
		local title = Lib.Text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.28), Size = UDim2.fromOffset(820, 100), Text = "THROW DRINKS FOR ANIMALS", ZIndex = 101, Parent = root })
		Lib.Text({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.37), Size = UDim2.fromOffset(600, 40), Text = "🥤 Throw · 🐾 Collect · 💪 Train · 🌍 Explore", TextColor3 = Col.Yellow, ZIndex = 101, Parent = root })
		local drink = Lib.Viewport({ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.55), Size = UDim2.fromOffset(180, 180), ZIndex = 101, Parent = root }, function()
			return ModelFactory.BuildDrink(Content.Drink.Get("StrawberryJuice"), { NoFx = true })
		end)
		local _, setBar = Lib.Progress({ Size = UDim2.fromOffset(480, 30), Position = UDim2.new(0.5, -240, 0.72, 0), Color = Col.Yellow, Parent = root })
		local tips = {
			"Release the throw in the yellow PERFECT zone for +30% distance!",
			"Rare animals live in the far zones — train to throw further.",
			"Fuse 5 identical animals into a Silver one in the Fusion Lab.",
			"Rebirth keeps your animals and pets but multiplies your earnings.",
			"Every world hides a secret cave... look behind the scenery!",
			"Secret Bosses appear randomly. Throw drinks at them for rewards!",
		}
		local tip = Lib.Text({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.fromScale(0.5, 0.8), Size = UDim2.fromOffset(760, 34), Text = tips[1], ZIndex = 101, Parent = root })
		local start = os.clock()
		local conn = RunService.RenderStepped:Connect(function()
			local t = os.clock() - start
			local cam = drink.CurrentCamera
			local m = drink:FindFirstChildOfClass("Model")
			if cam and m then
				m:PivotTo(CFrame.Angles(0, t * 2, 0.3))
			end
			title.Rotation = math.sin(t * 2) * 2
		end)
		local tipIndex = 1
		task.spawn(function()
			while root.Parent do
				task.wait(3)
				tipIndex = tipIndex % #tips + 1
				tip.Text = tips[tipIndex]
			end
		end)
		local function progress(): number
			local built = ReplicatedStorage:GetAttribute("WorldsBuilt") or 0
			local ready = C.Data.IsReady and 0.4 or 0
			return math.clamp(built / Content.World.Count * 0.6 + ready, 0, 1)
		end
		while true do
			local p = progress()
			setBar(p, math.floor(p * 100) .. "%")
			local char = Players.LocalPlayer.Character
			if C.Data.IsReady and (ReplicatedStorage:GetAttribute("WorldsBuilt") or 0) >= 1 and char and char:FindFirstChild("HumanoidRootPart") and os.clock() - start > 1.5 then
				break
			end
			task.wait(0.15)
		end
		setBar(1, "100%")
		task.wait(0.3)
		for _, d in ipairs(root:GetDescendants()) do
			if d:IsA("TextLabel") then
				Lib.Tween(d, 0.5, { TextTransparency = 1, TextStrokeTransparency = 1 })
			elseif d:IsA("ViewportFrame") then
				Lib.Tween(d, 0.5, { ImageTransparency = 1 })
			elseif d:IsA("Frame") then
				Lib.Tween(d, 0.5, { BackgroundTransparency = 1 })
			end
		end
		Lib.Tween(root, 0.5, { BackgroundTransparency = 1 })
		task.wait(0.55)
		conn:Disconnect()
		root:Destroy()
	end

	--------------------------------------------------------------------------------------
	-- Tutorial
	--------------------------------------------------------------------------------------
	local STEPS = {
		{ Text = "👋 Welcome! Walk onto the glowing THROW PAD in front of you.", Done = "OnPad" },
		{ Text = "🥤 Hold THROW (mouse / F / R2) and release in the yellow PERFECT zone!", Done = "Throw" },
		{ Text = "🐾 Animals that drink join your collection and earn 💵 every second!", Done = "Catch" },
		{ Text = "💪 Train at the stations on the left side of the hub to grow Throw Power.", Done = "Train" },
		{ Text = "🛒 Buy a better drink in the Drink Shop to throw even further!", Done = "BuyDrink" },
		{ Text = "🌍 Unlock new worlds at the GATE behind the hub. Have fun!", Done = "Timer" },
	}
	local hint = Lib.Panel({ AnchorPoint = Vector2.new(0.5, 0), Position = UDim2.new(0.5, 0, 0, 176), Size = UDim2.fromOffset(620, 54), BackgroundColor3 = Col.Yellow, Visible = false, ZIndex = 25, Parent = overlay })
	local hintText = Lib.Text({ Size = UDim2.new(1, -20, 1, -10), Position = UDim2.fromOffset(10, 5), Text = "", MaxText = 22, ZIndex = 26, Parent = hint })
	local function currentStep(): number
		local data = C.Data.Get()
		return data and (data.TutorialStep or 0) or 99
	end
	local function placeHint()
		if UI.IsCompact() then
			hint.AnchorPoint = Vector2.new(0, 0)
			hint.Position = UDim2.fromOffset(560, 56)
			hint.Size = UDim2.new(0, math.max(300, UI.Canvas().X - 560 - 150), 0, 50)
		else
			hint.AnchorPoint = Vector2.new(0.5, 0)
			hint.Position = UDim2.new(0.5, 0, 0, 176)
			hint.Size = UDim2.fromOffset(620, 54)
		end
	end
	local function render()
		local s = currentStep()
		local step = STEPS[s + 1]
		-- never cover an open menu
		hint.Visible = step ~= nil and not UI.IsMenuOpen()
		if step then
			hintText.Text = step.Text
		end
	end
	placeHint()
	UI.OnLayout(placeHint)
	UI.OnMenuChanged(function()
		render()
	end)
	local advancing = false
	function N.Tutorial(event: string)
		local s = currentStep()
		local step = STEPS[s + 1]
		if not step or step.Done ~= event or advancing then
			return
		end
		advancing = true
		local data = C.Data.Get()
		data.TutorialStep = s + 1
		C.Data.Request("SetTutorialStep", { Step = s + 1 }, { Silent = true })
		C.Audio.Play("Upgrade")
		render()
		advancing = false
		local nextStep = STEPS[s + 2]
		if nextStep and nextStep.Done == "Timer" then
			task.delay(9, function()
				N.Tutorial("Timer")
			end)
		end
	end
	task.spawn(function()
		C.Data.WaitForData()
		render()
		C.Data.Changed:Connect(function(key)
			if key == "TutorialStep" or key == "*" then
				render()
			elseif key == "Drinks" then
				local data = C.Data.Get()
				local n = 0
				for _ in pairs(data.Drinks.Owned) do
					n += 1
				end
				if n > 1 then
					N.Tutorial("BuyDrink")
				end
			end
		end)
		while true do
			task.wait(0.5)
			if currentStep() == 0 and C.Throw.IsOnPad() then
				N.Tutorial("OnPad")
			end
			if currentStep() >= #STEPS then
				hint.Visible = false
			end
		end
	end)

	N.Format = Format
	return N
end
