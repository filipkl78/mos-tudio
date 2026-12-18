--[[
	ModelUtil
	Explorer: ReplicatedStorage > Shared > Modules > ModelUtil

	Przygotowanie modeli wizualnych (monety, pety, jajka) do użycia w świecie:
	- korzeń (PrimaryPart) zakotwiczony, pozostałe części przyspawane (WeldConstraint),
	  dzięki czemu animacja to tylko jedna zmiana CFrame na model,
	- brak kolizji, zapytań i dotyku - modele są wyłącznie efektem wizualnym.
]]

local ModelUtil = {}

function ModelUtil.GetRoot(model: Model): BasePart?
	if model.PrimaryPart then
		return model.PrimaryPart
	end
	local root = model:FindFirstChild("Root")
	if root and root:IsA("BasePart") then
		model.PrimaryPart = root
		return root
	end
	local part = model:FindFirstChildWhichIsA("BasePart", true)
	if part then
		model.PrimaryPart = part
	end
	return part
end

-- Skaluje model względem jego obecnej skali (Model:ScaleTo).
function ModelUtil.Scale(model: Model, factor: number)
	if factor == 1 or factor <= 0 then
		return
	end
	local ok, err = pcall(function()
		model:ScaleTo(model:GetScale() * factor)
	end)
	if not ok then
		warn("[ModelUtil] ScaleTo failed:", err)
	end
end

function ModelUtil.PrepareVisual(model: Model, castShadow: boolean?): BasePart?
	local root = ModelUtil.GetRoot(model)
	if not root then
		warn(`[ModelUtil] Model {model.Name} has no BasePart`)
		return nil
	end
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.CanQuery = false
			descendant.Massless = true
			if castShadow ~= nil then
				descendant.CastShadow = castShadow
			end
			if descendant ~= root then
				descendant.Anchored = false
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = root
				weld.Part1 = descendant
				weld.Parent = descendant
			end
		elseif descendant:IsA("JointInstance") then
			descendant:Destroy()
		end
	end
	root.Anchored = true
	return root
end

-- Usuwa efekty, które nie działają / nie są potrzebne w ViewportFrame.
function ModelUtil.StripForViewport(model: Model)
	for _, descendant in model:GetDescendants() do
		if
			descendant:IsA("ParticleEmitter")
			or descendant:IsA("Light")
			or descendant:IsA("BillboardGui")
			or descendant:IsA("Sound")
			or descendant:IsA("Script")
			or descendant:IsA("LocalScript")
			or descendant:IsA("Trail")
			or descendant:IsA("Beam")
		then
			descendant:Destroy()
		end
	end
end

function ModelUtil.SetParticlesEnabled(model: Instance, enabled: boolean)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("ParticleEmitter") then
			descendant.Enabled = enabled
		end
	end
end

return ModelUtil
