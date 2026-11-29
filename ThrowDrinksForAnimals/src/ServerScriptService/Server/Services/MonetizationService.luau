--!nonstrict
-- MonetizationService: game passes, developer products (idempotent ProcessReceipt) and the
-- gem shop. Items with Id = 0 are simulated in Studio for testing and hidden live.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Content = require(Shared.Content)

local Mon = Content.Monetization

local MonetizationService = {}
local S

local function simulate(): boolean
	return RunService:IsStudio() and Content.Game.StudioSimulatePurchases
end

local function applyPass(player: Player, key: string, announce)
	local data = S.PlayerData.Get(player)
	if not data or data.Passes[key] then
		return
	end
	data.Passes[key] = true
	if key == "VIP" then
		S.Cosmetic.Unlock(player, "Titles", "VIP")
		S.Cosmetic.Unlock(player, "Trails", "VIPGold")
	end
	S.PlayerData.MarkDirty(player, "Passes")
	S.Stats.Invalidate(player)
	if announce then
		S.Notify.Popup(player, "Thank you! 💖", { Mon.GamePasses[key].Name .. " is now active!", Mon.GamePasses[key].Desc }, Mon.GamePasses[key].Icon)
	end
end

local function refreshPasses(player: Player)
	local data = S.PlayerData.Get(player)
	if not data then
		return
	end
	for key, pass in pairs(Mon.GamePasses) do
		if pass.Id ~= 0 then
			local ok, owns = pcall(function()
				return MarketplaceService:UserOwnsGamePassAsync(player.UserId, pass.Id)
			end)
			if ok and owns then
				applyPass(player, key, false)
			elseif ok and not owns and data.Passes[key] and not data.StudioPasses then
				-- pass removed / refunded
				data.Passes[key] = nil
				S.PlayerData.MarkDirty(player, "Passes")
				S.Stats.Invalidate(player)
			end
		end
	end
end

local function grantProduct(player: Player, key: string)
	local product = Mon.Products[key]
	local lines = S.Reward.Grant(player, product.Grant, "Purchase")
	S.Notify.Popup(player, "Purchase complete! 💖", lines, product.Icon)
end

local function buyPass(player, payload)
	local key = S.AntiExploit.String(payload.Key, 32)
	local pass = key and Mon.GamePasses[key]
	if not pass then
		return { Ok = false, Error = "Unknown item" }
	end
	local data = S.PlayerData.Get(player)
	if data.Passes[key] then
		return { Ok = false, Error = "You already own this" }
	end
	if pass.Id == 0 then
		if simulate() then
			data.StudioPasses = true
			applyPass(player, key, true)
			return { Ok = true, Simulated = true }
		end
		return { Ok = false, Error = "This item is not available yet" }
	end
	MarketplaceService:PromptGamePassPurchase(player, pass.Id)
	return { Ok = true, Prompted = true }
end

local function buyProduct(player, payload)
	local key = S.AntiExploit.String(payload.Key, 32)
	local product = key and Mon.Products[key]
	if not product then
		return { Ok = false, Error = "Unknown item" }
	end
	if product.Id == 0 then
		if simulate() then
			grantProduct(player, key)
			return { Ok = true, Simulated = true }
		end
		return { Ok = false, Error = "This item is not available yet" }
	end
	MarketplaceService:PromptProductPurchase(player, product.Id)
	return { Ok = true, Prompted = true }
end

local function buyGemItem(player, payload)
	local id = S.AntiExploit.String(payload.Id, 32)
	local item
	for _, it in ipairs(Mon.GemShop) do
		if it.Id == id then
			item = it
		end
	end
	if not item then
		return { Ok = false, Error = "Unknown item" }
	end
	if not S.PlayerData.Spend(player, "Gems", item.Cost) then
		return { Ok = false, Error = "Not enough gems" }
	end
	local lines = S.Reward.Grant(player, item.Grant, "GemShop")
	S.Notify.Popup(player, item.Name, lines, item.Icon)
	return { Ok = true }
end

-- idempotent receipt processing: a receipt is granted exactly once
local function processReceipt(receipt)
	local player = Players:GetPlayerByUserId(receipt.PlayerId)
	if not player then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local data = S.PlayerData.WaitFor(player, 15)
	if not data then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local rid = tostring(receipt.PurchaseId)
	if data.Purchases[rid] then
		return Enum.ProductPurchaseDecision.PurchaseGranted
	end
	local key = Mon.FindProductById(receipt.ProductId)
	if not key then
		warn("[Monetization] unknown product id " .. tostring(receipt.ProductId))
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	local ok = pcall(grantProduct, player, key)
	if not ok then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	data.Purchases[rid] = true
	table.insert(data.PurchaseLog, rid)
	while #data.PurchaseLog > 100 do
		local old = table.remove(data.PurchaseLog, 1)
		data.Purchases[old] = nil
	end
	-- persist right away so the grant can't be lost
	if not S.PlayerData.Save(player, false) then
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	return Enum.ProductPurchaseDecision.PurchaseGranted
end

function MonetizationService.Init(registry)
	S = registry
	S.Action.Register("BuyGamePass", buyPass, { Rate = 1, Burst = 3 })
	S.Action.Register("BuyProduct", buyProduct, { Rate = 1, Burst = 3 })
	S.Action.Register("BuyGemItem", buyGemItem, { Rate = 2, Burst = 4 })
end

function MonetizationService.Start()
	MarketplaceService.ProcessReceipt = processReceipt
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if purchased then
			local key = Mon.FindPassById(passId)
			if key then
				applyPass(player, key, true)
			end
		end
	end)
	S.PlayerData.Loaded:Connect(function(player)
		refreshPasses(player)
	end)
end

-- shop visibility for the client (Id = 0 hidden live, shown in Studio)
function MonetizationService.IsAvailable(item): boolean
	return item.Id ~= 0 or simulate()
end

return MonetizationService
