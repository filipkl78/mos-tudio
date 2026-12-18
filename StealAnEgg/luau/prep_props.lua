-- prep_props.lua: run in Studio EDIT mode after importing props/Meadow_Assets.glb and props/Candy_Assets.glb with
-- File > Import 3D (and props/Jungle_Assets.glb, props/Lobby_Assets.glb) (keep "Import as a single model" off or on, both work). Finds each imported pack wherever it landed
-- (Workspace or ServerStorage), and lays it out the way dress_arenas.lua wants it:
--   ServerStorage.MeadowAssets / ServerStorage.CandyAssets, one MeshPart per prop, named after the prop
--   Color white (the colour is in the mesh's vertex colours x stud atlas), Anchored, no collision, box collision
--   fidelity, and the exact stud size of the voxel model (from props/*_stats.json), whatever unit the importer used.
local PACKS = {
	{ glb = "Meadow_Assets", folder = "MeadowAssets" },
	{ glb = "Candy_Assets", folder = "CandyAssets" },
	{ glb = "Jungle_Assets", folder = "JungleAssets" },
	{ glb = "Lobby_Assets", folder = "LobbyAssets" },
}
-- prop sizes in studs as Blender built them, {x, y (depth), z (height)}, from props/*_stats.json; Roblox wants
-- (x, height, depth). tools/fill_sizes.py rewrites this table after the packs are rebuilt.
local SIZES = {
--@@SIZES@@
	MeadowAssets = { Oak = { 8, 8, 13 }, Oak_Big = { 13, 12, 19 }, Oak_Small = { 6, 6, 11 }, Oak_Deep = { 10, 10, 15 }, Birch = { 5, 6, 14 }, Birch_Tall = { 7, 7, 17 }, Pine = { 7, 8, 18 }, Pine_Big = { 10, 10, 19 }, Blossom = { 8, 8, 11 }, Blossom_Lilac = { 6, 8, 11 }, Bush = { 4, 4, 3 }, Bush_Big = { 7, 6, 4 }, Bush_Light = { 5, 4, 3 }, Rock = { 5, 4, 4 }, Rock_Big = { 10, 6, 5 }, Grass = { 5, 5, 3 }, Flowers = { 6, 7, 3 }, Tulips = { 5, 5, 5 }, Sunflower = { 5, 3, 11 }, Sunflower_Tall = { 5, 3, 14 }, Mushroom = { 5, 5, 5 }, Mushroom_Big = { 11, 11, 8 }, HayBale = { 6, 3, 3 }, Pumpkin = { 5, 5, 5 }, Barrel = { 3, 3, 5 }, Fence = { 13, 1, 4 }, LanePost = { 5, 5, 19 }, LanePost_Lite = { 4, 4, 19 }, Windmill = { 20, 14, 32 }, Cottage_Red = { 14, 12, 17 }, Cottage_Blue = { 14, 12, 17 }, Well = { 9, 7, 12 }, Balloon_Rainbow = { 14, 14, 25 }, Balloon_Red = { 12, 12, 23 }, Cloud = { 32, 16, 10 }, Cloud_Big = { 42, 22, 14 } },
	CandyAssets = { Lollipop = { 7, 1, 12 }, Lollipop_Blue = { 7, 1, 14 }, Lollipop_Mint = { 5, 1, 11 }, Lollipop_Rainbow = { 9, 2, 18 }, CottonTree_Pink = { 8, 7, 11 }, CottonTree_Blue = { 7, 6, 10 }, CottonTree_Purple = { 8, 8, 12 }, CottonTree_Mint = { 6, 5, 9 }, SwirlTree = { 7, 7, 13 }, SwirlTree_Big = { 11, 11, 17 }, CandyCane = { 8, 3, 15 }, CandyCane_Big = { 14, 5, 28 }, Cupcake = { 7, 7, 12 }, Cupcake_Pink = { 7, 7, 12 }, Cupcake_Big = { 13, 13, 15 }, Donut = { 9, 9, 3 }, Donut_Choco = { 9, 9, 3 }, Donut_Big = { 17, 17, 6 }, IceCream = { 7, 7, 16 }, IceCream_Double = { 7, 7, 20 }, Gumdrops = { 9, 7, 2 }, Sweets = { 13, 7, 2 }, Sprinkles = { 9, 9, 1 }, RockCandy = { 5, 5, 8 }, RockCandy_Big = { 7, 9, 11 }, Lollipop_Giant = { 19, 6, 36 }, IceCream_Tower = { 13, 13, 55 }, Cake = { 17, 17, 17 }, GingerHouse = { 14, 13, 15 }, Donut_Stand = { 23, 10, 23 }, LanePost = { 5, 5, 19 }, LanePost_Lite = { 4, 4, 19 }, Fence = { 13, 1, 5 }, Balloon_Stripe = { 12, 12, 24 }, Balloon_Rainbow = { 14, 14, 25 }, Cloud = { 44, 18, 10 }, Cloud_Big = { 48, 22, 12 } },
	JungleAssets = { JungleTree = { 10, 10, 21 }, JungleTree_Tall = { 12, 12, 29 }, JungleTree_Small = { 8, 8, 14 }, JungleTree_Wide = { 14, 13, 18 }, Fern = { 7, 7, 2 }, Fern_B = { 7, 7, 2 }, JungleBush = { 5, 4, 3 }, JungleBush_Big = { 8, 6, 4 }, FlowerBed = { 7, 7, 3 }, LilyPad = { 5, 5, 2 }, LilyPad_B = { 5, 5, 2 }, Mushroom = { 5, 5, 5 }, Mushroom_Big = { 11, 11, 8 }, MossRock = { 5, 4, 4 }, MossRock_Big = { 10, 6, 6 }, Cherry = { 7, 7, 11 }, Cherry_Big = { 10, 10, 15 }, GiantTree = { 23, 23, 33 }, Cloud = { 32, 16, 10 }, Cloud_Big = { 42, 22, 14 } },
	LobbyAssets = { Egg_Red = { 5, 5, 6 }, Egg_Blue = { 5, 5, 6 }, Egg_Green = { 5, 5, 6 }, Egg_Purple = { 5, 5, 6 }, Egg_Gold = { 5, 5, 6 }, Egg_Big = { 7, 7, 10 }, GiantEgg = { 23, 23, 30 }, Bat = { 2, 2, 11 }, BearTrap = { 7, 7, 2 }, Crate = { 4, 4, 4 }, Bench = { 9, 4, 6 }, LampPost = { 3, 3, 16 }, Planter = { 8, 3, 4 } },
}

local SS = game:GetService("ServerStorage")
local report = {}
local function propName(mp)
	local n = mp.Name
	if mp.Parent and mp.Parent.Name:match("_Node$") then n = mp.Parent.Name:gsub("_Node$", "") end
	return (n:gsub("_Node$", ""))
end
for _, pk in ipairs(PACKS) do
	local src = workspace:FindFirstChild(pk.glb, true) or SS:FindFirstChild(pk.glb, true)
	local dst = SS:FindFirstChild(pk.folder)
	if not src and not dst then
		table.insert(report, pk.glb .. ": not imported yet")
	else
		if not dst then dst = Instance.new("Folder") dst.Name = pk.folder dst.Parent = SS end
		local n, sized = 0, 0
		if src and src ~= dst then
			for _, mp in ipairs(src:GetDescendants()) do
				if mp:IsA("MeshPart") then
					local name = propName(mp)
					local old = dst:FindFirstChild(name) if old then old:Destroy() end
					mp.Name = name mp.Parent = dst n += 1
				end
			end
			src:Destroy()
		end
		for _, mp in ipairs(dst:GetChildren()) do
			if mp:IsA("MeshPart") then
				mp.Anchored = true mp.CanCollide = false mp.CanTouch = false mp.CanQuery = false mp.Color = Color3.new(1, 1, 1)
				mp.CollisionFidelity = Enum.CollisionFidelity.Box mp.CastShadow = true
				for _, ch in ipairs(mp:GetChildren()) do if ch:IsA("SurfaceAppearance") then ch:Destroy() end end
				local s = SIZES[pk.folder] and SIZES[pk.folder][mp.Name]
				if s then mp.Size = Vector3.new(s[1], s[3], s[2]) sized += 1 end
				mp.CFrame = CFrame.new(0, -500, 0)
			end
		end
		table.insert(report, ("%s: %d moved, %d props in ServerStorage.%s, %d sized"):format(pk.glb, n, #dst:GetChildren(), pk.folder, sized))
	end
end
return table.concat(report, "\n")
