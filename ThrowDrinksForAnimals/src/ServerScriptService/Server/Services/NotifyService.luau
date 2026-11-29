--!nonstrict
-- NotifyService: toasts, reward popups, server-wide and cross-server announcements.

local Players = game:GetService("Players")
local MessagingService = game:GetService("MessagingService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Net = require(Shared.Net)

local NotifyService = {}
local remote
local GLOBAL_TOPIC = "TDFA_Global_v1"
local lastGlobal = 0

-- kind: Info | Success | Error | Reward | Rare | Warning
function NotifyService.Toast(player: Player, text: string, kind, icon)
	if remote and player.Parent then
		remote:FireClient(player, { Type = "Toast", Text = text, Kind = kind or "Info", Icon = icon })
	end
end

function NotifyService.Error(player: Player, text: string)
	NotifyService.Toast(player, text, "Error", "⚠️")
end

-- big centred reward popup with a list of reward lines
function NotifyService.Popup(player: Player, title: string, lines, icon)
	if remote and player.Parent and lines and #lines > 0 then
		remote:FireClient(player, { Type = "Popup", Title = title, Lines = lines, Icon = icon })
	end
end

function NotifyService.Announce(text: string, color: Color3?, icon)
	if remote then
		remote:FireAllClients({ Type = "Announce", Text = text, Color = color and color:ToHex() or nil, Icon = icon })
	end
end

-- cross-server announcement (rate limited); also shown in this server
function NotifyService.Global(text: string, color: Color3?, icon)
	NotifyService.Announce(text, color, icon)
	if os.clock() - lastGlobal < 3 then
		return
	end
	lastGlobal = os.clock()
	task.spawn(function()
		pcall(function()
			MessagingService:PublishAsync(GLOBAL_TOPIC, { Text = text, Color = color and color:ToHex() or nil, Icon = icon, JobId = game.JobId })
		end)
	end)
end

function NotifyService.Init() end

function NotifyService.Start()
	remote = Net.Get("Notify")
	task.spawn(function()
		pcall(function()
			MessagingService:SubscribeAsync(GLOBAL_TOPIC, function(message)
				local d = message.Data
				if type(d) == "table" and d.JobId ~= game.JobId and type(d.Text) == "string" then
					remote:FireAllClients({ Type = "Announce", Text = "🌐 " .. string.sub(d.Text, 1, 200), Color = d.Color, Icon = d.Icon, Global = true })
				end
			end)
		end)
	end)
	Players.PlayerAdded:Connect(function() end)
end

return NotifyService
