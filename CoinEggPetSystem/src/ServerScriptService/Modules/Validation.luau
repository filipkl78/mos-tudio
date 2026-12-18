--!strict
--[[
	Validation
	Explorer: ServerScriptService > Modules > Validation

	Sprawdzanie typów argumentów przychodzących od klienta.
	Każdy argument RemoteEventu / RemoteFunction jest niezaufany (może być dowolnym typem,
	NaN, nieskończonością, ogromnym stringiem itp.).
]]

local Validation = {}

function Validation.IsFiniteNumber(value: any): boolean
	return type(value) == "number" and value == value and value ~= math.huge and value ~= -math.huge
end

function Validation.IsInteger(value: any): boolean
	return Validation.IsFiniteNumber(value) and value % 1 == 0
end

function Validation.IsString(value: any, maxLength: number?): boolean
	return type(value) == "string" and #value > 0 and #value <= (maxLength or 64)
end

function Validation.IsBoolean(value: any): boolean
	return type(value) == "boolean"
end

-- Identyfikator peta w ekwipunku: "P" + liczba (np. "P15").
function Validation.IsPetUid(value: any): boolean
	return type(value) == "string" and #value <= 24 and string.match(value, "^P%d+$") ~= nil
end

return Validation
