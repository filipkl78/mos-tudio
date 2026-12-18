--!strict
--[[
	Format
	Explorer: ReplicatedStorage > Shared > Modules > Format

	Formatowanie liczb do GUI: skróty (1.25K, 3.4M), separatory tysięcy, szanse i mnożniki.
]]

local Format = {}

local SUFFIXES = { "", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc" }

local function isFinite(n: number): boolean
	return n == n and n ~= math.huge and n ~= -math.huge
end

-- Usuwa końcowe zera po przecinku: "2.50" -> "2.5", "3.00" -> "3".
local function trimDecimals(text: string): string
	if string.find(text, ".", 1, true) then
		text = string.gsub(text, "0+$", "")
		text = string.gsub(text, "%.$", "")
	end
	return text
end
Format.TrimDecimals = trimDecimals

function Format.Commas(n: number): string
	if not isFinite(n) then
		return "0"
	end
	local negative = n < 0
	local digits = tostring(math.floor(math.abs(n)))
	if #digits > 15 then
		-- tostring może przejść w notację naukową - używamy wtedy skrótów
		return Format.Abbreviate(n)
	end
	local formatted = digits
	while true do
		local replaced, count = string.gsub(formatted, "^(%d+)(%d%d%d)", "%1,%2")
		formatted = replaced
		if count == 0 then
			break
		end
	end
	return if negative then "-" .. formatted else formatted
end

function Format.Abbreviate(n: number): string
	if not isFinite(n) then
		return "0"
	end
	local negative = n < 0
	local value = math.abs(n)
	if value < 1000 then
		local text = tostring(math.floor(value))
		return if negative then "-" .. text else text
	end
	local index = 1
	while value >= 1000 and index < #SUFFIXES do
		value /= 1000
		index += 1
	end
	local text
	if value < 10 then
		text = string.format("%.2f", math.floor(value * 100) / 100)
	elseif value < 100 then
		text = string.format("%.1f", math.floor(value * 10) / 10)
	else
		text = string.format("%d", math.floor(value))
	end
	text = trimDecimals(text) .. SUFFIXES[index]
	return if negative then "-" .. text else text
end

-- Krótki zapis dla liczników: pełna liczba z przecinkami do 100 000, dalej skróty.
function Format.Currency(n: number): string
	if math.abs(n) < 100000 then
		return Format.Commas(n)
	end
	return Format.Abbreviate(n)
end

-- percent: 0-100. 45 -> "45%", 0.9 -> "0.9%", 0.004 -> "1/25,000"
function Format.Chance(percent: number): string
	if not isFinite(percent) or percent <= 0 then
		return "0%"
	end
	if percent >= 10 then
		return trimDecimals(string.format("%.1f", percent)) .. "%"
	elseif percent >= 1 then
		return trimDecimals(string.format("%.2f", percent)) .. "%"
	elseif percent >= 0.01 then
		return trimDecimals(string.format("%.3f", percent)) .. "%"
	end
	return "1/" .. Format.Commas(math.floor(100 / percent + 0.5))
end

function Format.Multiplier(m: number): string
	if not isFinite(m) then
		return "x1"
	end
	if m >= 1000 then
		return "x" .. Format.Abbreviate(m)
	end
	return "x" .. trimDecimals(string.format("%.2f", m))
end

return Format
