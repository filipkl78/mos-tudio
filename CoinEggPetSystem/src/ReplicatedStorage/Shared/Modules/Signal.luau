--!strict
--[[
	Signal
	Explorer: ReplicatedStorage > Shared > Modules > Signal

	Lekka implementacja zdarzeń (bez BindableEvent). Każdy handler wykonywany jest
	w osobnym wątku (task.spawn), więc błąd w jednym nie blokuje pozostałych.
]]

export type Connection = {
	Connected: boolean,
	Disconnect: (self: Connection) -> (),
}

type Handler = {
	Callback: (...any) -> (),
	Connected: boolean,
}

local Signal = {}
Signal.__index = Signal

export type Signal = typeof(setmetatable({} :: { _handlers: { Handler } }, Signal))

function Signal.new(): Signal
	return setmetatable({ _handlers = {} :: { Handler } }, Signal)
end

function Signal.Connect(self: Signal, callback: (...any) -> ()): Connection
	local handler: Handler = { Callback = callback, Connected = true }
	table.insert(self._handlers, handler)

	local connection = {
		Connected = true,
	} :: any
	function connection.Disconnect(conn: any)
		if not handler.Connected then
			return
		end
		handler.Connected = false
		conn.Connected = false
		local index = table.find(self._handlers, handler)
		if index then
			table.remove(self._handlers, index)
		end
	end
	return connection
end

function Signal.Once(self: Signal, callback: (...any) -> ()): Connection
	local connection: Connection
	connection = self:Connect(function(...)
		connection:Disconnect()
		callback(...)
	end)
	return connection
end

function Signal.Fire(self: Signal, ...: any)
	for _, handler in table.clone(self._handlers) do
		if handler.Connected then
			task.spawn(handler.Callback, ...)
		end
	end
end

function Signal.Wait(self: Signal): ...any
	local thread = coroutine.running()
	self:Once(function(...)
		task.spawn(thread, ...)
	end)
	return coroutine.yield()
end

function Signal.DisconnectAll(self: Signal)
	for _, handler in self._handlers do
		handler.Connected = false
	end
	table.clear(self._handlers)
end

return Signal
