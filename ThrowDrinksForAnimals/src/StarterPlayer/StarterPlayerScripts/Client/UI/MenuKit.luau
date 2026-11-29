--!nonstrict
-- MenuKit: layout pieces shared by the menus (split list/detail layout, toolbar,
-- grids, detail panel, currency formatting).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Format = require(Shared.Util.Format)

local Lib = require(script.Parent.Lib)
local Col = Lib.Theme.Colors

local Kit = {}

local CURRENCY_ICON = { Cash = "💵", Gems = "💎", RebirthTokens = "♻️", WorldTokens = "🌍" }

function Kit.Money(amount: number, currency): string
	currency = currency or "Cash"
	if string.sub(currency, 1, 6) == "Event:" then
		local ev = Content.Event.Get(string.sub(currency, 7))
		return Format.Number(amount) .. " " .. (ev and ev.CurrencyIcon or "🎉")
	end
	return (CURRENCY_ICON[currency] or "") .. " " .. Format.Number(amount)
end

-- left (list) and right (detail) columns
function Kit.Split(content, leftFrac)
	leftFrac = leftFrac or 0.63
	local left = Lib.New("Frame", { Name = "Left", Size = UDim2.new(leftFrac, -6, 1, 0), BackgroundTransparency = 1, Parent = content })
	local right = Lib.Panel({ Name = "Right", Position = UDim2.new(leftFrac, 6, 0, 0), Size = UDim2.new(1 - leftFrac, -6, 1, 0), BackgroundColor3 = Col.PanelAlt, Parent = content })
	return left, right
end

-- grid inside a frame starting at y offset
function Kit.Grid(parent, y, cell)
	local scroll = Lib.Scroll({ Name = "Grid", Position = UDim2.fromOffset(0, y or 0), Size = UDim2.new(1, 0, 1, -(y or 0)), Grid = { Cell = cell or UDim2.fromOffset(112, 132), Padding = UDim2.fromOffset(8, 8) }, Padding = { 4, 10, 4, 4 }, Parent = parent })
	return scroll
end

function Kit.List(parent, y)
	return Lib.Scroll({ Name = "List", Position = UDim2.fromOffset(0, y or 0), Size = UDim2.new(1, 0, 1, -(y or 0)), List = { Padding = 8 }, Padding = { 4, 10, 4, 4 }, Parent = parent })
end

-- detail panel: returns a table with fields to fill
function Kit.Detail(parent)
	local d = {}
	-- responsive: the model preview takes a share of the panel height, the stats scroll in the
	-- space left between the description and the buttons (never overlapping them)
	local ICON = 0.24
	d.Icon = Lib.New("Frame", { Name = "IconHolder", Size = UDim2.new(1, -20, ICON, -8), Position = UDim2.fromOffset(10, 6), BackgroundTransparency = 1, Parent = parent })
	d.Title = Lib.DarkText({ Size = UDim2.new(1, -20, 0, 28), Position = UDim2.new(0, 10, ICON, 0), Text = "", MaxText = 26, Parent = parent })
	d.Sub = Lib.Text({ Size = UDim2.new(1, -20, 0, 20), Position = UDim2.new(0, 10, ICON, 28), Text = "", MaxText = 18, Parent = parent })
	d.Desc = Lib.DarkText({ Size = UDim2.new(1, -20, 0, 32), Position = UDim2.new(0, 10, ICON, 48), Text = "", TextWrapped = true, MaxText = 14, TextColor3 = Col.SubText, Parent = parent })
	d.Stats = Lib.Scroll({ Name = "Stats", Size = UDim2.new(1, -14, 1 - ICON, -(82 + 108)), Position = UDim2.new(0, 10, ICON, 82), List = { Padding = 0 }, Parent = parent })
	d.Buttons = Lib.New("Frame", { AnchorPoint = Vector2.new(0, 1), Size = UDim2.new(1, -20, 0, 96), Position = UDim2.new(0, 10, 1, -8), BackgroundTransparency = 1, Grid = { Cell = UDim2.new(0.5, -4, 0, 44), Padding = UDim2.fromOffset(8, 8) }, Parent = parent })
	function d.Clear()
		Lib.Clear(d.Icon)
		for _, ch in ipairs(d.Stats:GetChildren()) do
			if ch:IsA("GuiObject") then
				ch:Destroy()
			end
		end
		for _, ch in ipairs(d.Buttons:GetChildren()) do
			if not ch:IsA("UIGridLayout") then
				ch:Destroy()
			end
		end
		local grid = d.Buttons:FindFirstChildOfClass("UIGridLayout")
		if grid then
			grid.CellSize = UDim2.new(0.5, -4, 0, 44)
		end
		d.Title.Text = ""
		d.Sub.Text = ""
		d.Desc.Text = ""
	end
	function d.Stat(label, value, order)
		local _, v = Lib.StatRow({ Label = label, Value = value, LayoutOrder = order, Size = UDim2.new(1, -6, 0, 24), Parent = d.Stats })
		return v
	end
	function d.Button(text, color, onClick, order)
		local b = Lib.Button({ Text = text, Color = color, TextSize = 18, LayoutOrder = order, OnClick = onClick, Parent = d.Buttons })
		-- 5-6 actions switch to three columns so they always fit the 2-row button area
		local n = 0
		for _, ch in ipairs(d.Buttons:GetChildren()) do
			if ch:IsA("GuiButton") then
				n += 1
			end
		end
		local grid = d.Buttons:FindFirstChildOfClass("UIGridLayout")
		if grid then
			grid.CellSize = n > 4 and UDim2.new(1 / 3, -6, 0, 44) or UDim2.new(0.5, -4, 0, 44)
		end
		return b
	end
	function d.Rarity(rarity)
		d.Sub.Text = rarity
		d.Sub.TextColor3 = Content.Rarity.Color(rarity)
	end
	return d
end

-- toolbar row with optional search + sort cycle; returns frame
function Kit.Toolbar(parent, y, opts)
	local bar = Lib.New("Frame", { Name = "Toolbar", Position = UDim2.fromOffset(0, y or 0), Size = UDim2.new(1, 0, 0, 38), BackgroundTransparency = 1, List = { Dir = Enum.FillDirection.Horizontal, Padding = 6 }, Parent = parent })
	if opts.Search then
		Lib.SearchBox({ Size = UDim2.fromOffset(180, 36), LayoutOrder = 1, OnChange = opts.Search, Parent = bar })
	end
	if opts.Sort then
		Lib.Cycle({ Size = UDim2.fromOffset(170, 36), Prefix = "Sort: ", Options = opts.Sort, OnChange = opts.OnSort, LayoutOrder = 2, Parent = bar })
	end
	for i, extra in ipairs(opts.Buttons or {}) do
		Lib.Button({ Size = UDim2.fromOffset(extra.Width or 130, 36), Text = extra.Text, Color = extra.Color or "Green", TextSize = 16, OnClick = extra.OnClick, LayoutOrder = 10 + i, Parent = bar })
	end
	-- share the row proportionally so the toolbar always fits narrow (phone) columns
	local items, total = {}, 0
	for _, ch in ipairs(bar:GetChildren()) do
		if ch:IsA("GuiObject") then
			table.insert(items, ch)
			total += ch.Size.X.Offset
		end
	end
	local gaps = 6 * math.max(0, #items - 1)
	for _, ch in ipairs(items) do
		local f = ch.Size.X.Offset / math.max(total, 1)
		ch.Size = UDim2.new(f, -gaps * f, 0, ch.Size.Y.Offset)
		local limit = Instance.new("UISizeConstraint")
		limit.MaxSize = Vector2.new(ch.Size.X.Scale * total + 40, 36)
		limit.Parent = ch
	end
	return bar
end

function Kit.Empty(parent, text)
	return Lib.DarkText({ Size = UDim2.new(1, 0, 0, 40), Text = text, TextColor3 = Col.SubText, MaxText = 20, Parent = parent })
end

Kit.Format = Format
return Kit
