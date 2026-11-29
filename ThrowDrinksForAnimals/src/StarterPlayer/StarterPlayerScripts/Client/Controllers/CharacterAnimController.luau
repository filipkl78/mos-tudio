--!nonstrict
-- CharacterAnimController: procedural character animation (no animation assets needed)
-- by overriding Motor6D.Transform after the default Animator runs. Supports R15 and R6.
--   * charge / throw animations per style (Overhand, Sidearm, Lob, Spin, Slam)
--   * training animations per station type (PullUp, Dumbbell, Weights, Power, Cosmic)
--   * the equipped drink held in every player's right hand

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)
local ModelFactory = require(Shared.Visual.ModelFactory)

local Training = Content.Training

local Anim = {}
local C
local rigs = {} -- [character] = { Joints, Kind, State }
local held = {} -- [player] = { Model, DrinkId }

local ANG = CFrame.Angles
local sin, abs = math.sin, math.abs

local function jointsFor(char: Model)
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum then
		return nil
	end
	if hum.RigType == Enum.HumanoidRigType.R15 then
		local function m(partName, jointName)
			local p = char:FindFirstChild(partName)
			return p and p:FindFirstChild(jointName)
		end
		return {
			Kind = "R15",
			RShoulder = m("RightUpperArm", "RightShoulder"),
			LShoulder = m("LeftUpperArm", "LeftShoulder"),
			RElbow = m("RightLowerArm", "RightElbow"),
			LElbow = m("LeftLowerArm", "LeftElbow"),
			Waist = m("UpperTorso", "Waist"),
			Root = m("LowerTorso", "Root"),
			RHip = m("RightUpperLeg", "RightHip"),
			LHip = m("LeftUpperLeg", "LeftHip"),
			Hand = char:FindFirstChild("RightHand"),
		}
	else
		local torso = char:FindFirstChild("Torso")
		local hrp = char:FindFirstChild("HumanoidRootPart")
		return {
			Kind = "R6",
			RShoulder = torso and torso:FindFirstChild("Right Shoulder"),
			LShoulder = torso and torso:FindFirstChild("Left Shoulder"),
			Root = hrp and hrp:FindFirstChild("RootJoint"),
			Hand = char:FindFirstChild("Right Arm"),
		}
	end
end

local function rigFor(char: Model)
	local r = rigs[char]
	if r and r.Joints and r.Joints.RShoulder and r.Joints.RShoulder.Parent then
		return r
	end
	local j = jointsFor(char)
	if not j or not j.RShoulder then
		return nil
	end
	r = { Joints = j, State = nil }
	rigs[char] = r
	return r
end

-- pitch for an arm in the joint's own frame (R15: X axis, R6: Z axis with mirrored sides)
local function arm(j, side: string, pitch: number, yaw, roll)
	local motor = side == "R" and j.RShoulder or j.LShoulder
	if not motor then
		return
	end
	if j.Kind == "R15" then
		motor.Transform = ANG(pitch, yaw or 0, roll or 0)
	else
		local sign = side == "R" and 1 or -1
		motor.Transform = ANG(roll or 0, 0, sign * pitch)
	end
end

local function elbow(j, side: string, bend: number)
	local motor = side == "R" and j.RElbow or j.LElbow
	if motor then
		motor.Transform = ANG(bend, 0, 0)
	end
end

local function rootOffset(j, cf: CFrame)
	if j.Root then
		j.Root.Transform = j.Root.Transform * cf
	end
end

------------------------------------------------------------------------------------------
-- Public API
------------------------------------------------------------------------------------------
function Anim.PlayCharge(player: Player, style: string)
	local char = player.Character
	local r = char and rigFor(char)
	if r then
		r.State = { Mode = "Charge", Start = os.clock(), Style = style or "Overhand" }
	end
end

function Anim.PlayThrow(player: Player, style: string)
	local char = player.Character
	local r = char and rigFor(char)
	if r then
		r.State = { Mode = "Throw", Start = os.clock(), Style = style or "Overhand" }
	end
	Anim.HideHeld(player, 0.9)
end

function Anim.Stop(player: Player)
	local char = player.Character
	local r = char and rigs[char]
	if r then
		r.State = nil
	end
end

function Anim.SetTraining(player: Player, stationType)
	local char = player.Character
	local r = char and rigFor(char)
	if not r then
		return
	end
	if stationType then
		r.State = { Mode = "Train", Start = os.clock(), Type = stationType }
	elseif r.State and r.State.Mode == "Train" then
		r.State = nil
	end
end

-- resolves the throw style for a drink + cosmetic choice
function Anim.StyleFor(player: Player, drinkId)
	local chosen = player:GetAttribute("ThrowStyle")
	if chosen and chosen ~= "Auto" then
		return chosen
	end
	local def = drinkId and Content.Drink.Get(drinkId)
	return def and def.Anim or "Overhand"
end

------------------------------------------------------------------------------------------
-- Animation evaluation
------------------------------------------------------------------------------------------
local function evalThrow(j, st, t)
	local style = st.Style
	if st.Mode == "Charge" then
		local k = math.min(t / 0.25, 1)
		local wobble = sin(os.clock() * 14) * 0.05
		if style == "Lob" then
			arm(j, "R", -0.9 * k + wobble)
		elseif style == "Sidearm" then
			arm(j, "R", 0.4 * k, 1.2 * k, 1.3 * k + wobble)
		elseif style == "Slam" then
			arm(j, "R", 3.2 * k + wobble)
			arm(j, "L", 3.2 * k - wobble)
		else
			arm(j, "R", 3.5 * k + wobble)
			arm(j, "L", 0.6 * k)
		end
		if j.Waist then
			j.Waist.Transform = ANG(0, -0.5 * k, 0)
		end
		return true
	end
	-- release / follow-through (0.55 s)
	local dur = 0.55
	if t > dur then
		return false
	end
	local p = t / dur
	local swing = 1 - (1 - p) ^ 3
	if style == "Lob" then
		arm(j, "R", -0.9 + 2.9 * swing)
	elseif style == "Sidearm" then
		arm(j, "R", 0.4, 1.2 - 2.6 * swing, 1.3 - 0.6 * swing)
	elseif style == "Spin" then
		arm(j, "R", 3.5 - 4 * swing)
		rootOffset(j, ANG(0, swing * math.pi * 2, 0))
	elseif style == "Slam" then
		arm(j, "R", 3.2 - 3.8 * swing)
		arm(j, "L", 3.2 - 3.8 * swing)
		rootOffset(j, CFrame.new(0, sin(p * math.pi) * 2.2, 0))
	else
		arm(j, "R", 3.5 - 4.1 * swing)
		arm(j, "L", 0.6 - 0.6 * swing)
	end
	if j.Waist then
		j.Waist.Transform = ANG(0.15 * sin(p * math.pi), -0.5 + 0.9 * swing, 0)
	end
	return true
end

local function evalTrain(j, st, t)
	local typ = st.Type
	if typ == "PullUp" then
		local up = abs(sin(t * 3.2))
		arm(j, "R", 3.05)
		arm(j, "L", 3.05)
		elbow(j, "R", 0.2 + up * 1.4)
		elbow(j, "L", 0.2 + up * 1.4)
		rootOffset(j, CFrame.new(0, 1.2 + up * 1.4, 0))
	elseif typ == "Dumbbell" then
		local a = abs(sin(t * 3.5))
		local b = abs(sin(t * 3.5 + math.pi / 2))
		arm(j, "R", 0.35)
		arm(j, "L", 0.35)
		elbow(j, "R", 0.3 + a * 1.9)
		elbow(j, "L", 0.3 + b * 1.9)
		if j.Kind == "R6" then
			arm(j, "R", 0.3 + a * 1.6)
			arm(j, "L", 0.3 + b * 1.6)
		end
	elseif typ == "Weights" then
		local up = abs(sin(t * 3))
		arm(j, "R", 1.6 + up * 1.4)
		arm(j, "L", 1.6 + up * 1.4)
		elbow(j, "R", 1.4 - up * 1.3)
		elbow(j, "L", 1.4 - up * 1.3)
	elseif typ == "Power" then
		local phase = (t * 4) % 2
		local right = phase < 1
		local ext = sin((phase % 1) * math.pi)
		arm(j, right and "R" or "L", 1.5 + ext * 0.1)
		elbow(j, right and "R" or "L", 1.6 - ext * 1.5)
		arm(j, right and "L" or "R", 1.2)
		elbow(j, right and "L" or "R", 1.8)
		if j.Waist then
			j.Waist.Transform = ANG(0, (right and -1 or 1) * 0.35 * ext, 0)
		end
	else -- Cosmic
		local f = sin(t * 2)
		arm(j, "R", 1.2, 0, -1.2 + f * 0.2)
		arm(j, "L", 1.2, 0, 1.2 - f * 0.2)
		rootOffset(j, CFrame.new(0, 2.5 + f * 0.6, 0) * ANG(0, t * 0.8, 0))
	end
	return true
end

local function step()
	local now = os.clock()
	for char, r in pairs(rigs) do
		if not char.Parent then
			rigs[char] = nil
		elseif r.State then
			local t = now - r.State.Start
			local alive
			if r.State.Mode == "Train" then
				alive = evalTrain(r.Joints, r.State, t)
			else
				alive = evalThrow(r.Joints, r.State, t)
			end
			if not alive then
				r.State = nil
			end
		end
	end
end

------------------------------------------------------------------------------------------
-- Held drinks
------------------------------------------------------------------------------------------
local function clearHeld(player)
	local h = held[player]
	if h and h.Model then
		h.Model:Destroy()
	end
	held[player] = nil
end

local function attachHeld(player: Player)
	local char = player.Character
	local drinkId = player:GetAttribute("EquippedDrink")
	if not char or not drinkId then
		clearHeld(player)
		return
	end
	local h = held[player]
	if h and h.DrinkId == drinkId and h.Model and h.Model.Parent == char then
		return
	end
	clearHeld(player)
	local def = Content.Drink.Get(drinkId)
	local r = rigFor(char)
	local hand = r and r.Joints.Hand
	if not def or not hand then
		return
	end
	local m = ModelFactory.BuildDrink(def, { Scale = 0.85, NoFx = true })
	local root = m.PrimaryPart
	for _, p in ipairs(m:GetDescendants()) do
		if p:IsA("BasePart") then
			p.Anchored = false
			p.CanCollide = false
			p.CanQuery = false
			p.CanTouch = false
			p.Massless = true
			if p ~= root then
				local w = Instance.new("WeldConstraint")
				w.Part0 = root
				w.Part1 = p
				w.Parent = p
			end
		end
	end
	local offset = r.Joints.Kind == "R15" and CFrame.new(0, -0.35, -0.25) or CFrame.new(0, -1.1, -0.35)
	m:PivotTo(hand.CFrame * offset)
	local weld = Instance.new("Weld")
	weld.Part0 = hand
	weld.Part1 = root
	weld.C0 = offset
	weld.Parent = root
	m.Name = "HeldDrink"
	m.Parent = char
	held[player] = { Model = m, DrinkId = drinkId }
end

function Anim.HideHeld(player: Player, seconds: number)
	local h = held[player]
	if not h or not h.Model then
		return
	end
	for _, p in ipairs(h.Model:GetDescendants()) do
		if p:IsA("BasePart") then
			p.LocalTransparencyModifier = 1
		end
	end
	task.delay(seconds, function()
		if h.Model and h.Model.Parent then
			for _, p in ipairs(h.Model:GetDescendants()) do
				if p:IsA("BasePart") then
					p.LocalTransparencyModifier = 0
				end
			end
		end
	end)
end

local function hookPlayer(player: Player)
	player.CharacterAdded:Connect(function(char)
		char:WaitForChild("Humanoid", 10)
		task.wait(0.5)
		rigs[char] = nil
		attachHeld(player)
		local station = player:GetAttribute("TrainingStation")
		if station then
			local st = Training.Get(station)
			Anim.SetTraining(player, st and st.Type)
		end
	end)
	player:GetAttributeChangedSignal("EquippedDrink"):Connect(function()
		attachHeld(player)
	end)
	player:GetAttributeChangedSignal("TrainingStation"):Connect(function()
		local station = player:GetAttribute("TrainingStation")
		local st = station and Training.Get(station)
		Anim.SetTraining(player, st and st.Type)
	end)
	if player.Character then
		task.spawn(attachHeld, player)
	end
end

function Anim.Init(registry)
	C = registry
end

function Anim.Start()
	for _, p in ipairs(Players:GetPlayers()) do
		hookPlayer(p)
	end
	Players.PlayerAdded:Connect(hookPlayer)
	Players.PlayerRemoving:Connect(clearHeld)
	RunService.Stepped:Connect(step)
end

return Anim
