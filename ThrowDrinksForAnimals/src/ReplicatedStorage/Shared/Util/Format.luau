--!nonstrict
-- Format: number / time / distance formatting shared by client and server.

local Format = {}

local SUFFIXES = {
	"", "K", "M", "B", "T", "Qa", "Qi", "Sx", "Sp", "Oc", "No", "Dc",
	"Ud", "Dd", "Td", "Qad", "Qid", "Sxd", "Spd", "Ocd", "Nod", "Vg",
}

local function trimZeros(s: string): string
	if string.find(s, "%.") then
		s = string.gsub(s, "0+$", "")
		s = string.gsub(s, "%.$", "")
	end
	return s
end

-- Abbreviates big numbers: 1234 -> "1.23K", 5.5e12 -> "5.5T"
function Format.Number(n, maxDecimals): string
	n = tonumber(n) or 0
	if n ~= n then
		return "0"
	end
	if n == math.huge then
		return "∞"
	end
	local negative = n < 0
	n = math.abs(n)
	local prefix = negative and "-" or ""
	if n < 1000 then
		if n < 10 and n % 1 ~= 0 then
			return prefix .. trimZeros(string.format("%.2f", math.floor(n * 100) / 100))
		elseif n < 100 and n % 1 ~= 0 then
			return prefix .. trimZeros(string.format("%.1f", math.floor(n * 10) / 10))
		end
		return prefix .. tostring(math.floor(n))
	end
	local tier = math.floor(math.log10(n) / 3)
	if tier >= #SUFFIXES then
		return prefix .. string.format("%.2e", n)
	end
	local scaled = n / (10 ^ (tier * 3))
	if scaled >= 1000 then
		-- floating point guard: log10 may round down (e.g. 1e15 -> 14.9999)
		tier += 1
		scaled = scaled / 1000
		if tier >= #SUFFIXES then
			return prefix .. string.format("%.2e", n)
		end
	end
	local decimals = maxDecimals or (scaled < 10 and 2 or (scaled < 100 and 1 or 0))
	local factor = 10 ^ decimals
	scaled = math.floor(scaled * factor) / factor
	return prefix .. trimZeros(string.format("%." .. decimals .. "f", scaled)) .. SUFFIXES[tier + 1]
end

-- 1234567 -> "1,234,567"
function Format.Commas(n): string
	n = math.floor(tonumber(n) or 0)
	local s = tostring(math.abs(n))
	local out = string.reverse((string.gsub(string.reverse(s), "(%d%d%d)", "%1,")))
	if string.sub(out, 1, 1) == "," then
		out = string.sub(out, 2)
	end
	return (n < 0 and "-" or "") .. out
end

function Format.Cash(n): string
	return "$" .. Format.Number(n)
end

function Format.Distance(meters): string
	return Format.Number(meters) .. "m"
end

function Format.Multiplier(mult): string
	mult = tonumber(mult) or 1
	if mult >= 1000 then
		return "x" .. Format.Number(mult)
	end
	return "x" .. trimZeros(string.format("%.2f", mult))
end

function Format.Percent(fraction, signed): string
	fraction = tonumber(fraction) or 0
	local pct = fraction * 100
	local s
	if math.abs(pct) >= 100 then
		s = Format.Number(pct)
	else
		s = trimZeros(string.format("%.1f", pct))
	end
	if signed and fraction >= 0 then
		s = "+" .. s
	end
	return s .. "%"
end

-- Chance (0..1) -> "1 in 2.5K" or "12.5%"
function Format.Chance(p): string
	p = tonumber(p) or 0
	if p <= 0 then
		return "0%"
	end
	if p >= 0.01 then
		return trimZeros(string.format("%.2f", p * 100)) .. "%"
	end
	return "1 in " .. Format.Number(1 / p)
end

-- 3725 -> "1h 2m", 75 -> "1:15"
function Format.Time(seconds): string
	seconds = math.max(0, math.floor(tonumber(seconds) or 0))
	local d = math.floor(seconds / 86400)
	local h = math.floor((seconds % 86400) / 3600)
	local m = math.floor((seconds % 3600) / 60)
	local s = seconds % 60
	if d > 0 then
		return string.format("%dd %dh", d, h)
	elseif h > 0 then
		return string.format("%dh %02dm", h, m)
	end
	return string.format("%d:%02d", m, s)
end

function Format.LongTime(seconds): string
	seconds = math.max(0, math.floor(tonumber(seconds) or 0))
	local h = math.floor(seconds / 3600)
	local m = math.floor((seconds % 3600) / 60)
	if h > 0 then
		return string.format("%dh %dm", h, m)
	end
	if m > 0 then
		return string.format("%dm %ds", m, seconds % 60)
	end
	return string.format("%ds", seconds)
end

return Format
