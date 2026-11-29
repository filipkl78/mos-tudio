--!nonstrict
-- ThrowController: input (mouse / touch button / keyboard F / gamepad R2), the charge
-- meter with the PERFECT window, auto throw, and the presentation of throw results:
-- flying drink, landing, distance text, attracted animals and catch notifications.
-- The server decides every outcome; this controller only animates what it was told.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local Formulas = require(Shared.Util.Formulas)
local Format = require(Shared.Util.Format)
local Net = require(Shared.Net)

local World = Content.World
local Economy = Content.Economy
local EventConfig = Content.Event

local ThrowController = {}
local C
local player = Players.LocalPlayer
local charging = false
local chargeStart = 0
local lastThrow = 0
local lastHint = 0
local lastAuto = 0
local chargeRemote, releaseRemote
local guideBeam

local function padPosition(): Vector3?
	local loc = player:GetAttribute("Location") or "World:1"
	if loc == "Event" then
		return World.EventOrigin + EventConfig.PadLocal()
	end
	local id = tonumber(string.match(loc, "^World:(%d+)$"))
	local world = id and World.Get(id)
	return world and World.HubPosition(world, "ThrowPad")
end

function ThrowController.IsOnPad(): boolean
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local pad = padPosition()
	if not hrp or not pad then
		return false
	end
	local d = (hrp.Position - pad) * Vector3.new(1, 0, 1)
	return d.Magnitude <= World.ThrowPadRadius - 3 and math.abs(hrp.Position.Y - pad.Y) < 40
end

local function showGuide()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local pad = padPosition()
	if not hrp or not pad then
		return
	end
	if guideBeam then
		guideBeam:Destroy()
	end
	local holder = Instance.new("Part")
	holder.Anchored = true
	holder.CanCollide = false
	holder.CanQuery = false
	holder.Transparency = 1
	holder.Size = Vector3.new(0.2, 0.2, 0.2)
	holder.CFrame = CFrame.new(pad + Vector3.new(0, 2, 0))
	holder.Parent = C.Effects.Folder
	local a0 = Instance.new("Attachment")
	a0.Parent = hrp
	local a1 = Instance.new("Attachment")
	a1.Parent = holder
	local beam = Instance.new("Beam")
	beam.Attachment0 = a0
	beam.Attachment1 = a1
	beam.Width0 = 1.5
	beam.Width1 = 1.5
	beam.LightEmission = 1
	beam.FaceCamera = true
	beam.TextureSpeed = 2
	beam.Color = ColorSequence.new(Color3.fromRGB(255, 230, 90))
	beam.Transparency = NumberSequence.new(0.2)
	beam.Parent = holder
	guideBeam = holder
	task.delay(5, function()
		if guideBeam == holder then
			holder:Destroy()
			a0:Destroy()
			guideBeam = nil
		end
	end)
end

local function cooldownLeft(): number
	local stats = C.Data.Stats()
	local cd = stats and stats.Cooldown or Economy.ThrowCooldown
	return math.max(0, cd - (os.clock() - lastThrow))
end
ThrowController.CooldownLeft = cooldownLeft

function ThrowController.BeginCharge()
	if charging or not C.Data.IsReady then
		return
	end
	if player:GetAttribute("TrainingStation") then
		return
	end
	if not ThrowController.IsOnPad() then
		if os.clock() - lastHint > 2 then
			lastHint = os.clock()
			C.UI.Toast("Walk to the glowing THROW PAD to throw!", "Warning", "🥤")
			showGuide()
		end
		return
	end
	if cooldownLeft() > 0.05 then
		return
	end
	charging = true
	chargeStart = os.clock()
	chargeRemote:FireServer()
	C.Effects.CancelFollow()
	C.Anim.PlayCharge(player, C.Anim.StyleFor(player, player:GetAttribute("EquippedDrink")))
	C.Audio.Play("Charge")
end

function ThrowController.Release()
	if not charging then
		return
	end
	charging = false
	local meter = Formulas.MeterValue(os.clock() - chargeStart)
	lastThrow = os.clock()
	releaseRemote:FireServer({ Meter = meter })
	C.Anim.PlayThrow(player, C.Anim.StyleFor(player, player:GetAttribute("EquippedDrink")))
	C.UI.HUD.MeterReleased(meter)
	local drink = Content.Drink.Get(player:GetAttribute("EquippedDrink") or "WaterBottle")
	C.Audio.Play("Throw_" .. (drink and drink.Sound or "Plastic"))
end

function ThrowController.IsCharging(): boolean
	return charging
end

function ThrowController.Meter(): number
	return charging and Formulas.MeterValue(os.clock() - chargeStart) or 0
end

------------------------------------------------------------------------------------------
-- Results
------------------------------------------------------------------------------------------
local lastErrorAt = 0
local function onResult(r)
	if not r.Ok then
		if r.Error and r.Error ~= "Cooldown" and os.clock() - lastErrorAt > 1.5 then
			lastErrorAt = os.clock()
			C.UI.Toast(r.Error, "Warning", "🥤")
		end
		return
	end
	if r.Auto then
		C.Anim.PlayThrow(player, C.Anim.StyleFor(player, r.Drink))
		local drink = Content.Drink.Get(r.Drink)
		C.Audio.Play("Throw_" .. (drink and drink.Sound or "Plastic"), { Volume = 0.6 })
	end
	local data = C.Data.Get()
	local settings = data and data.Settings or {}
	local drinkDef = Content.Drink.Get(r.Drink)
	C.UI.HUD.ThrowFeedback(r)
	C.Effects.FlyDrink(r.Drink, r.Origin, r.Landing, r.Flight, {
		Local = true,
		Follow = settings.FollowCamera ~= false and not r.Auto,
		Trail = data and data.Cosmetics and data.Cosmetics.Trail,
		OnLand = function(pos)
			local big = r.Perfect or r.Crit or r.Zone >= 5
			C.Effects.Landing(pos, drinkDef, data and data.Cosmetics and data.Cosmetics.LandingEffect, big)
			local tags = {}
			if r.Perfect then
				table.insert(tags, "PERFECT")
			end
			if r.Crit then
				table.insert(tags, "CRIT x2")
			end
			if r.Lucky then
				table.insert(tags, "LUCKY")
			end
			local text = Format.Distance(r.Distance)
			if #tags > 0 then
				text = text .. "  " .. table.concat(tags, " · ")
			end
			C.Effects.FloatText(pos + Vector3.new(0, 6, 0), text, r.Perfect and Color3.fromRGB(255, 230, 90) or Color3.new(1, 1, 1), big and 420 or 320, 2)
			C.Effects.FloatText(pos + Vector3.new(0, 2, 0), "+$" .. Format.Number(r.Cash), Color3.fromRGB(130, 255, 120), 220, 1.6)
			if r.Boss then
				C.Effects.FloatText(pos + Vector3.new(0, 14, 0), "💥 -" .. r.Boss.Damage, Color3.fromRGB(255, 90, 90), 260, 1.4)
				C.Audio.Play("BossHit", { Position = pos })
			end
			C.Animals.Lure(pos)
			C.Animals.Spawn(r.Animals or {}, pos, function(result, def)
				C.UI.CatchCard(def, result.Tier, result.Result, result.New)
			end)
			if r.Crit then
				C.Audio.Play("Crit")
				C.Effects.Shake(0.35, 0.3)
			end
			if r.NewBest then
				C.UI.Banner("📏 NEW BEST DISTANCE! " .. Format.Distance(r.Distance), Color3.fromRGB(120, 220, 255))
			end
		end,
	})
	C.UI.Tutorial("Throw")
end

local function onVisual(v)
	local data = C.Data.Get()
	if data and data.Settings and data.Settings.ShowOthersThrows == false then
		return
	end
	local other = Players:GetPlayerByUserId(v.UserId)
	if other then
		C.Anim.PlayThrow(other, C.Anim.StyleFor(other, v.Drink))
	end
	local drinkDef = Content.Drink.Get(v.Drink)
	C.Effects.FlyDrink(v.Drink, v.From, v.To, v.Flight, {
		Trail = v.Trail,
		Scale = 1.2,
		OnLand = function(pos)
			C.Effects.Shockwave(pos, drinkDef and drinkDef.Liquid or Color3.new(1, 1, 1), 14)
			C.Animals.Lure(pos)
		end,
	})
end

------------------------------------------------------------------------------------------
-- Input
------------------------------------------------------------------------------------------
local THROW_KEYS = { [Enum.KeyCode.F] = true, [Enum.KeyCode.ButtonR2] = true, [Enum.KeyCode.ButtonX] = false }

local function inputBegan(input, processed)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		if processed or C.UI.IsMenuOpen() then
			return
		end
		if ThrowController.IsOnPad() then
			ThrowController.BeginCharge()
		end
	elseif input.KeyCode and THROW_KEYS[input.KeyCode] then
		if processed and input.KeyCode ~= Enum.KeyCode.ButtonR2 then
			return
		end
		ThrowController.BeginCharge()
	end
end

local function inputEnded(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or (input.KeyCode and THROW_KEYS[input.KeyCode]) then
		ThrowController.Release()
	end
end

function ThrowController.Init(registry)
	C = registry
	chargeRemote = Net.Get("ThrowCharge")
	releaseRemote = Net.Get("ThrowRelease")
end

function ThrowController.Start()
	Net.Get("ThrowResult").OnClientEvent:Connect(onResult)
	Net.Get("ThrowVisual").OnClientEvent:Connect(onVisual)
	UserInputService.InputBegan:Connect(inputBegan)
	UserInputService.InputEnded:Connect(inputEnded)
	RunService.RenderStepped:Connect(function()
		if charging then
			local elapsed = os.clock() - chargeStart
			if elapsed > Economy.MaxChargeHold then
				ThrowController.Release()
				return
			end
			if not ThrowController.IsOnPad() then
				charging = false
				C.Anim.Stop(player)
			end
		end
		-- auto throw (only when unlocked and enabled)
		local data = C.Data.Get()
		local stats = C.Data.Stats()
		if data and stats and data.Settings.AutoThrow and stats.AutoThrow and not charging then
			local interval = math.max(stats.Cooldown, Economy.AutoThrowInterval) + 0.15
			if os.clock() - lastAuto >= interval and os.clock() - lastThrow >= interval and ThrowController.IsOnPad()
				and not player:GetAttribute("TrainingStation") then
				lastAuto = os.clock()
				lastThrow = os.clock()
				releaseRemote:FireServer({ Auto = true })
			end
		end
	end)
end

return ThrowController
