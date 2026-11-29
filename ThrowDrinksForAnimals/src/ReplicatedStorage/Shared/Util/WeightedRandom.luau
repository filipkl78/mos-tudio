--!nonstrict
-- Weighted random selection helpers.

local WeightedRandom = {}

-- entries: array of { Weight = number, ... }  (or use weightFn)
function WeightedRandom.Pick(entries, rng, weightFn)
	local total = 0
	for _, e in ipairs(entries) do
		local w = weightFn and weightFn(e) or e.Weight
		if w and w > 0 then
			total += w
		end
	end
	if total <= 0 then
		return nil
	end
	local roll = (rng and rng:NextNumber() or math.random()) * total
	local acc = 0
	for _, e in ipairs(entries) do
		local w = weightFn and weightFn(e) or e.Weight
		if w and w > 0 then
			acc += w
			if roll <= acc then
				return e
			end
		end
	end
	return entries[#entries]
end

-- Returns probability of each entry (same order) for UI display.
function WeightedRandom.Probabilities(entries, weightFn)
	local total = 0
	local weights = {}
	for i, e in ipairs(entries) do
		local w = math.max(0, weightFn and weightFn(e) or e.Weight or 0)
		weights[i] = w
		total += w
	end
	local out = {}
	for i = 1, #entries do
		out[i] = total > 0 and weights[i] / total or 0
	end
	return out
end

return WeightedRandom
