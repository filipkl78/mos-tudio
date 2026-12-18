--!strict
--[[
	RateLimiter
	Explorer: ServerScriptService > Modules > RateLimiter

	Limiter typu "token bucket" per gracz. Rate = tokeny odnawiane na sekundę,
	Burst = maksymalna liczba tokenów (ile wywołań można wykonać naraz).
	RateLimiter.RemovePlayer(player) czyści dane gracza we wszystkich limiterach.
]]

type Bucket = {
	Tokens: number,
	Last: number,
}

local RateLimiter = {}
RateLimiter.__index = RateLimiter

export type RateLimiter = typeof(setmetatable(
	{} :: {
		Rate: number,
		Burst: number,
		Buckets: { [any]: Bucket },
	},
	RateLimiter
))

local allLimiters: { RateLimiter } = {}

-- Zegar można podmienić w testach.
RateLimiter.Clock = os.clock

function RateLimiter.new(rate: number, burst: number): RateLimiter
	local self = setmetatable({
		Rate = rate,
		Burst = math.max(burst, 1),
		Buckets = {},
	}, RateLimiter)
	table.insert(allLimiters, self)
	return self
end

function RateLimiter.Check(self: RateLimiter, key: any): boolean
	local now = RateLimiter.Clock()
	local bucket = self.Buckets[key]
	if not bucket then
		bucket = { Tokens = self.Burst, Last = now }
		self.Buckets[key] = bucket
	end
	bucket.Tokens = math.min(self.Burst, bucket.Tokens + (now - bucket.Last) * self.Rate)
	bucket.Last = now
	if bucket.Tokens >= 1 then
		bucket.Tokens -= 1
		return true
	end
	return false
end

function RateLimiter.Remove(self: RateLimiter, key: any)
	self.Buckets[key] = nil
end

function RateLimiter.RemovePlayer(key: any)
	for _, limiter in allLimiters do
		limiter.Buckets[key] = nil
	end
end

return RateLimiter
