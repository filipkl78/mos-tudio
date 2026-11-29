--!nonstrict
-- Animator: procedural animation for rigs built by ModelFactory.
-- States: Idle, Walk, Run, Drink, Celebrate, Fly, Sit.
-- Pose() computes every group transform and moves all parts with a single BulkMoveTo.

local Animator = {}

local sin, abs = math.sin, math.abs
local ANG = CFrame.Angles
local IDENT = CFrame.new()

local function legSwing(name: string, phase: number, amp: number): CFrame
	-- diagonal pairs move together (FL+BR, FR+BL); bipeds alternate L/R
	local s
	if name == "LegFL" or name == "LegBR" or name == "LegL" then
		s = sin(phase)
	else
		s = -sin(phase)
	end
	return ANG(s * amp, 0, 0)
end

-- anim: table name -> CFrame, filled per state
local function compute(rig, state: string, t: number, speed)
	local kind = rig.Kind
	local u = rig.Unit
	local a = {}
	local walk = state == "Walk" or state == "Run"
	local freq = (state == "Run" and 14 or 9) * (speed or 1)
	local ph = t * freq
	local rootOff = IDENT

	if kind == "Serpent" then
		local amp = walk and u * 0.35 or u * 0.12
		local f = walk and 7 or 2
		-- celebrating serpents rear up: the front segments rise with the head (never detach)
		local rear = state == "Celebrate" and abs(sin(t * 6)) * u * 0.8 or 0
		local lift = { 0.72, 0.42, 0.16 }
		for i = 1, 7 do
			a["Seg" .. i] = CFrame.new(sin(t * f - i * 0.9) * amp, rear * (lift[i] or 0), 0)
		end
		local headYaw = sin(t * f + 0.9) * 0.25
		local headPitch = state == "Drink" and 0.5 + sin(t * 10) * 0.1 or (rear > 0 and -0.25 or 0)
		a.Head = CFrame.new(sin(t * f + 0.9) * amp * 0.5, rear, 0) * ANG(-headPitch, headYaw, 0)
		return a, rootOff
	end

	if kind == "Blob" then
		local bounce = walk and abs(sin(t * 8)) * u * 0.35 or abs(sin(t * 2.5)) * u * 0.06
		if state == "Celebrate" then
			bounce = abs(sin(t * 7)) * u * 1.0
		end
		local tilt = walk and sin(t * 8) * 0.12 or 0
		a.Body = CFrame.new(0, bounce, 0) * ANG(state == "Drink" and 0.3 or 0, 0, tilt)
		for i = 0, 5 do
			a["Tent" .. i] = ANG(0, 0, sin(t * 4 + i) * 0.35)
		end
		return a, rootOff
	end

	-- legged / winged / swimming creatures --------------------------------------------
	local bob = 0
	local bodyPitch, bodyRoll = 0, 0
	local headPitch, headYaw = 0, 0
	local tailYaw = sin(t * (walk and 10 or 3)) * (walk and 0.5 or 0.3)
	local legAmp = walk and (state == "Run" and 0.9 or 0.6) or 0
	local armAmp = walk and 0.6 or 0.08
	local flap = 0

	if state == "Idle" then
		bob = sin(t * 2) * u * 0.02
		headYaw = sin(t * 0.7) * 0.35
		headPitch = sin(t * 1.3) * 0.05
	elseif walk then
		bob = abs(sin(ph)) * u * 0.07
		headPitch = sin(ph * 2) * 0.05
		bodyRoll = sin(ph) * 0.04
	elseif state == "Drink" then
		headPitch = 0.55 + sin(t * 12) * 0.08
		bodyPitch = 0.12
		tailYaw = sin(t * 12) * 0.6
		bob = -u * 0.04
	elseif state == "Celebrate" then
		local j = abs(sin(t * 7))
		rootOff = CFrame.new(0, j * u * 0.9, 0) * ANG(0, t * 5, 0)
		headPitch = -0.3
		legAmp = 0.3
		armAmp = 1.2
		tailYaw = sin(t * 18) * 0.7
	elseif state == "Sit" then
		bob = -u * 0.1
		bodyPitch = -0.25
	end

	if kind == "Bird" then
		-- wings are modelled folded: flap >= 0 opens them (small flutter at rest, full beats in flight)
		local flying = walk or state == "Fly"
		if state == "Drink" or state == "Sit" then
			flap = 0
		elseif flying then
			flap = 0.75 + sin(t * 18) * 0.7
		elseif state == "Celebrate" then
			flap = 0.9 + sin(t * 14) * 0.5
		else
			flap = 0.05 + abs(sin(t * 1.7)) * 0.08
		end
		if walk then
			rootOff = rootOff * CFrame.new(0, u * 0.6 + sin(t * 10) * u * 0.1, 0)
			legAmp = 0.2
		end
		if state == "Drink" then
			headPitch = 0.7 + abs(sin(t * 10)) * 0.4
		end
	elseif kind == "Fish" then
		rootOff = rootOff * CFrame.new(0, sin(t * 2) * u * 0.15, 0)
		bodyRoll = 0
		a.Body = CFrame.new(0, bob, 0) * ANG(bodyPitch + sin(t * 1.5) * 0.05, sin(t * (walk and 8 or 3)) * (walk and 0.18 or 0.08), 0)
		a.Tail = ANG(0, sin(t * (walk and 12 or 4)) * 0.6, 0)
		return a, rootOff
	elseif kind == "Dragon" then
		flap = sin(t * (walk and 9 or 2.5)) * (walk and 0.7 or 0.25)
	elseif kind == "Bug" then
		for i = 1, 3 do
			a["LegL" .. i] = ANG(0, sin(t * 18 + i * 2) * (walk and 0.5 or 0.05), 0)
			a["LegR" .. i] = ANG(0, -sin(t * 18 + i * 2) * (walk and 0.5 or 0.05), 0)
		end
		a.ArmL = ANG(0, sin(t * 3) * 0.2, 0)
		a.ArmR = ANG(0, -sin(t * 3) * 0.2, 0)
		a.Tail = ANG(sin(t * 3) * 0.15, 0, 0)
	elseif kind == "Quad" and (rig.Groups.WingL ~= nil) then
		flap = sin(t * (walk and 12 or 3)) * (walk and 0.6 or 0.15)
	end

	a.Body = CFrame.new(0, bob, 0) * ANG(bodyPitch, 0, bodyRoll)
	a.Head = ANG(-headPitch, headYaw, 0)
	if kind ~= "Bug" then
		a.Tail = ANG(0, tailYaw, 0)
	end
	for _, name in ipairs({ "LegFL", "LegFR", "LegBL", "LegBR", "LegL", "LegR" }) do
		if rig.Groups[name] then
			a[name] = legSwing(name, ph, legAmp)
		end
	end
	if kind == "Biped" then
		a.ArmL = ANG(-sin(ph) * armAmp + (state == "Celebrate" and -2.6 or 0), 0, 0)
		a.ArmR = ANG(sin(ph) * armAmp + (state == "Celebrate" and -2.6 or 0), 0, 0)
		if state == "Drink" then
			a.ArmL = ANG(-1.2, 0, 0.2)
			a.ArmR = ANG(-1.2, 0, -0.2)
		end
	end
	if flap ~= 0 then
		a.WingL = ANG(0, 0, -flap)
		a.WingR = ANG(0, 0, flap)
		a.WingL2 = ANG(0, 0, -flap * 0.8)
		a.WingR2 = ANG(0, 0, flap * 0.8)
	end
	return a, rootOff
end

-- Places and animates the rig at rootCF (world space; feet at rootCF.Position)
function Animator.Pose(rig, rootCF: CFrame, state, t, speed)
	t = (t or 0) + rig.Phase
	local anim, rootOff = compute(rig, state or "Idle", t, speed)
	local base = rootCF * rootOff
	local groupCF = {}
	local frames = rig.Frames
	local i = 0
	for _, g in ipairs(rig.Order) do
		local cf
		if g.Name == "Root" then
			cf = base
		else
			cf = (groupCF[g.Parent] or base) * g.RelPivot
			local an = anim[g.Name]
			if an then
				cf = cf * an
			end
		end
		groupCF[g.Name] = cf
		local offsets = g.Offsets
		for k = 1, #offsets do
			i += 1
			frames[i] = cf * offsets[k]
		end
	end
	if workspace then
		workspace:BulkMoveTo(rig.AllParts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	-- rainbow colour cycling
	local rb = rig.Rainbow
	if #rb > 0 then
		for _, entry in ipairs(rb) do
			entry.Part.Color = Color3.fromHSV((t * 0.3 + entry.Offset) % 1, 0.6, 1)
		end
	end
end

-- Moves the whole rig rigidly (no animation) - used for static display / icons
function Animator.Place(rig, rootCF: CFrame)
	rig.Model:PivotTo(rootCF)
end

function Animator.Height(rig): number
	return rig.Ref and rig.Ref.Height or rig.Unit * 2
end

return Animator
