-- set_texture_ids.lua: run in Studio EDIT mode after uploading the PNGs from textures/ (Asset Manager > Bulk Import, or
-- the MCP upload_image tool). Paste each asset id next to its file name; decal ids are turned into image ids here
-- (a decal id does not load in a Texture). Stores every id as an attribute on ServerStorage.LayeredFloorTex, where
-- build_arenas.lua, LayeredFloor and TerraceKit read them by name.
local IDS = {
	shade_overlay = 0,
	meadow_low = 0, meadow_rim = 0, meadow_base = 0, meadow_specks = 0,
	meadow_lush = 0, meadow_clover = 0, meadow_path = 0,
	candy_low = 0, candy_rim = 0, candy_base = 0, candy_specks = 0, candy_mint_base = 0,
	candy_mint = 0, candy_cream = 0, candy_pink = 0,
	jungle_low = 0, jungle_rim = 0, jungle_base = 0, jungle_specks = 0, jungle_moss = 0, jungle_dirt = 0, jungle_bed = 0,
	pastel_low = 0, pastel_rim = 0, pastel_base = 0, pastel_specks = 0, pastel_teal_base = 0,
	pastel_white = 0, pastel_teal = 0, pastel_lilac = 0,
	lobby_white = 0,
}

local SS = game:GetService("ServerStorage")
local IS = game:GetService("InsertService")
local store = SS:FindFirstChild("LayeredFloorTex") or Instance.new("Folder")
store.Name = "LayeredFloorTex" store.Parent = SS
local function imageId(id)
	-- a decal asset holds the image id in Decal.Texture; an image id fails LoadAsset and is used as it is
	local ok, model = pcall(function() return IS:LoadAsset(id) end)
	if ok and model then
		local d = model:FindFirstChildWhichIsA("Decal", true)
		local t = d and d.Texture
		model:Destroy()
		if t and t ~= "" then return t end
	end
	return "rbxassetid://" .. tostring(id)
end
local done, missing = 0, {}
for name, id in pairs(IDS) do
	if type(id) == "string" and id:find("^rbxassetid://") then store:SetAttribute(name, id) done += 1
	elseif tonumber(id) and tonumber(id) > 0 then store:SetAttribute(name, imageId(tonumber(id))) done += 1
	else table.insert(missing, name) end
end
table.sort(missing)
return ("texture ids stored: %d%s"):format(done, #missing > 0 and (" | still missing: " .. table.concat(missing, ", ")) or "")
