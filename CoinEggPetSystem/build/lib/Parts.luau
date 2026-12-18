--[[
	Parts
	Pomocnicze funkcje do budowania modeli 3D z prymitywów (bez meshy z zewnątrz).
	Konwencja: model budowany w punkcie (0,0,0), przód modelu = -Z, góra = +Y.
	Części w szablonach są zakotwiczone i bez kolizji; klient (ModelUtil.PrepareVisual)
	spawa je z korzeniem przy klonowaniu do świata.
]]

local R = require("./R")

local Instance, Vector3, CFrame, Color3, Enum = R.Instance, R.Vector3, R.CFrame, R.Color3, R.Enum

export type PartProps = {
	Color: any?,
	Material: any?,
	Transparency: number?,
	Reflectance: number?,
	CastShadow: boolean?,
	Rainbow: boolean?,
	CanCollide: boolean?,
	Anchored: boolean?,
}

local Parts = {}

local function toCFrame(value: any): any
	if typeof(value) == "Vector3" then
		return CFrame.new(value)
	end
	return value
end

local function apply(part: any, props: PartProps?)
	local p = props or {}
	part.Anchored = if p.Anchored == nil then true else p.Anchored
	part.CanCollide = p.CanCollide == true
	part.CanTouch = false
	part.CanQuery = p.CanCollide == true
	part.CastShadow = p.CastShadow ~= false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Material = p.Material or Enum.Material.SmoothPlastic
	part.Color = p.Color or Color3.new(1, 1, 1)
	if p.Transparency then
		part.Transparency = p.Transparency
	end
	if p.Reflectance then
		part.Reflectance = p.Reflectance
	end
	if p.Rainbow then
		part:SetAttribute("Rainbow", true)
	end
end

function Parts.Model(name: string): any
	local model = Instance.new("Model")
	model.Name = name
	return model
end

-- Niewidoczny korzeń modelu (PrimaryPart) w punkcie 0,0,0.
function Parts.Root(model: any, size: any?): any
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = size or Vector3.new(0.4, 0.4, 0.4)
	root.CFrame = CFrame.new()
	root.Transparency = 1
	apply(root, { CastShadow = false })
	root.Parent = model
	model.PrimaryPart = root
	return root
end

function Parts.Block(model: any, name: string, size: any, cframe: any, props: PartProps?): any
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = toCFrame(cframe)
	apply(part, props)
	part.Parent = model
	return part
end

function Parts.Ball(model: any, name: string, diameter: number, cframe: any, props: PartProps?): any
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Ball
	part.Size = Vector3.new(diameter, diameter, diameter)
	part.CFrame = toCFrame(cframe)
	apply(part, props)
	part.Parent = model
	return part
end

-- Elipsoida: Part + SpecialMesh (Sphere) dopasowany do rozmiaru części.
function Parts.Ellipsoid(model: any, name: string, size: any, cframe: any, props: PartProps?): any
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = toCFrame(cframe)
	apply(part, props)
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = part
	part.Parent = model
	return part
end

-- Walec: oś walca = lokalna oś X części.
function Parts.Cylinder(model: any, name: string, length: number, diameter: number, cframe: any, props: PartProps?): any
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = Enum.PartType.Cylinder
	part.Size = Vector3.new(length, diameter, diameter)
	part.CFrame = toCFrame(cframe)
	apply(part, props)
	part.Parent = model
	return part
end

-- Pionowy dysk (oś Y) - np. podstawa stojaka.
function Parts.VerticalDisc(model: any, name: string, height: number, diameter: number, center: any, props: PartProps?): any
	return Parts.Cylinder(model, name, height, diameter, CFrame.new(center) * CFrame.Angles(0, 0, math.rad(90)), props)
end

function Parts.Wedge(model: any, name: string, size: any, cframe: any, props: PartProps?): any
	local part = Instance.new("WedgePart")
	part.Name = name
	part.Size = size
	part.CFrame = toCFrame(cframe)
	apply(part, props)
	part.Parent = model
	return part
end

-- Trójkąt równoramienny z dwóch klinów (np. spiczaste uszy).
-- baseCFrame: środek podstawy trójkąta; trójkąt rośnie w kierunku lokalnego +Y, grubość wzdłuż lokalnego Z.
function Parts.Triangle(model: any, name: string, width: number, height: number, thickness: number, baseCFrame: any, props: PartProps?)
	local half = width / 2
	local size = Vector3.new(thickness, height, half)
	-- klin: wysoka krawędź na lokalnym +Z; obrót o +90° wokół Y kieruje ją na +X (do środka trójkąta)
	Parts.Wedge(model, name .. "L", size, baseCFrame * CFrame.new(-half / 2, height / 2, 0) * CFrame.Angles(0, math.rad(90), 0), props)
	Parts.Wedge(model, name .. "R", size, baseCFrame * CFrame.new(half / 2, height / 2, 0) * CFrame.Angles(0, math.rad(-90), 0), props)
end

-- "Diament" - sześcian obrócony o 45° (ozdoby, kryształy, kolce).
function Parts.Diamond(model: any, name: string, size: number, cframe: any, props: PartProps?, depth: number?): any
	return Parts.Block(model, name, Vector3.new(size, size, depth or size), toCFrame(cframe) * CFrame.Angles(0, 0, math.rad(45)), props)
end

-- Kryształ: wydłużony diament obrócony tak, by szpic wskazywał lokalne +Y.
function Parts.Crystal(model: any, name: string, width: number, height: number, cframe: any, props: PartProps?): any
	local part = Parts.Block(model, name, Vector3.new(width, height, width), toCFrame(cframe) * CFrame.Angles(0, math.rad(45), 0), props)
	return part
end

-- Punkt na powierzchni elipsoidy o rozmiarze size (środek w center): współrzędna z (z przodu, -Z).
function Parts.FrontZ(size: any, center: any, x: number, y: number): number
	local nx = (x - center.X) / (size.X / 2)
	local ny = (y - center.Y) / (size.Y / 2)
	local inside = math.max(0, 1 - nx * nx - ny * ny)
	return center.Z - (size.Z / 2) * math.sqrt(inside)
end

-- Wysokość górnej powierzchni elipsoidy w punkcie (x, z).
function Parts.TopY(size: any, center: any, x: number, z: number): number
	local nx = (x - center.X) / (size.X / 2)
	local nz = (z - center.Z) / (size.Z / 2)
	local inside = math.max(0, 1 - nx * nx - nz * nz)
	return center.Y + (size.Y / 2) * math.sqrt(inside)
end

-- Odpowiednik Model:PivotTo (Lune nie implementuje geometrii modeli).
function Parts.PivotModel(model: any, target: any)
	local pivot = if model.PrimaryPart then model.PrimaryPart.CFrame else model.WorldPivot
	local transform = target * pivot:Inverse()
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CFrame = transform * descendant.CFrame
		end
	end
	model.WorldPivot = target
end

function Parts.Light(parent: any, color: any, brightness: number, range: number): any
	local light = Instance.new("PointLight")
	light.Color = color
	light.Brightness = brightness
	light.Range = range
	light.Shadows = false
	light.Parent = parent
	return light
end

return Parts
