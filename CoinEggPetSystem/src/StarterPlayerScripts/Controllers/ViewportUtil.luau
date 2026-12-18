--[[
	ViewportUtil
	Explorer: StarterPlayer > StarterPlayerScripts > Controllers > ViewportUtil

	Wyświetlanie modeli 3D (pety, jajka) w ViewportFrame: klonowanie, usuwanie efektów,
	automatyczne kadrowanie kamery na podstawie rozmiaru modelu.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local ModelUtil = require(Shared.Modules.ModelUtil)

local Assets = ReplicatedStorage:WaitForChild("Assets")
local PetAssets = Assets:WaitForChild("Pets")
local EggAssets = Assets:WaitForChild("Eggs")

local ViewportUtil = {}

local MODEL_NAME = "ViewportModel"

export type FrameOptions = {
	Yaw: number?, -- obrót kamery wokół modelu (stopnie)
	Pitch: number?, -- nachylenie kamery (stopnie)
	Zoom: number?, -- < 1 przybliża, > 1 oddala
	FieldOfView: number?,
}

local function getCamera(viewport: ViewportFrame): Camera
	local camera = viewport.CurrentCamera
	if camera and camera.Parent == viewport then
		return camera
	end
	local created = Instance.new("Camera")
	created.Name = "ViewportCamera"
	created.FieldOfView = 30
	created.Parent = viewport
	viewport.CurrentCamera = created
	return created
end

function ViewportUtil.FrameModel(viewport: ViewportFrame, model: Model, options: FrameOptions?)
	local camera = getCamera(viewport)
	local fov = if options and options.FieldOfView then options.FieldOfView else 30
	camera.FieldOfView = fov
	local boxCFrame, size = model:GetBoundingBox()
	local center = boxCFrame.Position
	local radius = math.max(size.X, size.Y, size.Z) * 0.62
	local zoom = if options and options.Zoom then options.Zoom else 1
	local distance = radius / math.tan(math.rad(fov / 2)) * zoom
	local yaw = math.rad(if options and options.Yaw then options.Yaw else 22)
	local pitch = math.rad(if options and options.Pitch then options.Pitch else 12)
	-- przód modelu to -Z, więc kamera stoi po stronie -Z
	local direction = Vector3.new(math.sin(yaw) * math.cos(pitch), math.sin(pitch), -math.cos(yaw) * math.cos(pitch))
	camera.CFrame = CFrame.lookAt(center + direction * distance, center)
end

function ViewportUtil.Clear(viewport: ViewportFrame)
	local existing = viewport:FindFirstChild(MODEL_NAME)
	if existing then
		existing:Destroy()
	end
end

function ViewportUtil.ShowModel(viewport: ViewportFrame, template: Model?, options: FrameOptions?): Model?
	ViewportUtil.Clear(viewport)
	if not template then
		return nil
	end
	local model = template:Clone()
	model.Name = MODEL_NAME
	ModelUtil.StripForViewport(model)
	ModelUtil.GetRoot(model)
	model:PivotTo(CFrame.new())
	model.Parent = viewport
	ViewportUtil.FrameModel(viewport, model, options)
	return model
end

function ViewportUtil.ShowPet(viewport: ViewportFrame, petModelName: string, options: FrameOptions?): Model?
	local template = PetAssets:FindFirstChild(petModelName)
	if not template or not template:IsA("Model") then
		warn(`[ViewportUtil] Pet model "{petModelName}" not found in ReplicatedStorage.Assets.Pets`)
		return nil
	end
	return ViewportUtil.ShowModel(viewport, template, options)
end

function ViewportUtil.ShowEgg(viewport: ViewportFrame, eggModelName: string, options: FrameOptions?): Model?
	local template = EggAssets:FindFirstChild(eggModelName)
	if not template or not template:IsA("Model") then
		warn(`[ViewportUtil] Egg model "{eggModelName}" not found in ReplicatedStorage.Assets.Eggs`)
		return nil
	end
	return ViewportUtil.ShowModel(viewport, template, options)
end

return ViewportUtil
