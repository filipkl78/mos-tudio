-- FPS Counter
-- Umieść jako LocalScript w: StarterPlayer > StarterPlayerScripts
-- Klawisz F3 pokazuje/ukrywa licznik.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local UPDATE_INTERVAL = 0.5 -- co ile sekund odświeżać wynik
local TOGGLE_KEY = Enum.KeyCode.F3

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- GUI
local gui = Instance.new("ScreenGui")
gui.Name = "FPSCounter"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.DisplayOrder = 1000
gui.Parent = playerGui

local label = Instance.new("TextLabel")
label.Name = "FPS"
label.AnchorPoint = Vector2.new(1, 0)
label.Position = UDim2.new(1, -10, 0, 10)
label.Size = UDim2.fromOffset(110, 32)
label.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
label.BackgroundTransparency = 0.4
label.Font = Enum.Font.GothamBold
label.TextSize = 18
label.TextColor3 = Color3.new(1, 1, 1)
label.Text = "FPS: --"
label.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = label

local stroke = Instance.new("UIStroke")
stroke.Thickness = 1.5
stroke.Color = Color3.new(1, 1, 1)
stroke.Transparency = 0.6
stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
stroke.Parent = label

local function colorFor(fps)
	if fps >= 55 then
		return Color3.fromRGB(80, 255, 120) -- zielony
	elseif fps >= 30 then
		return Color3.fromRGB(255, 210, 60) -- żółty
	else
		return Color3.fromRGB(255, 80, 80) -- czerwony
	end
end

-- Liczenie klatek
local frames = 0
local elapsed = 0

RunService.RenderStepped:Connect(function(dt)
	frames += 1
	elapsed += dt
	if elapsed >= UPDATE_INTERVAL then
		local fps = math.floor(frames / elapsed + 0.5)
		label.Text = "FPS: " .. fps
		label.TextColor3 = colorFor(fps)
		frames = 0
		elapsed = 0
	end
end)

-- Pokaż / ukryj
UserInputService.InputBegan:Connect(function(input, processed)
	if not processed and input.KeyCode == TOGGLE_KEY then
		gui.Enabled = not gui.Enabled
	end
end)
