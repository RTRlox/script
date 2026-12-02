local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")

local LocalPlayer = Players.LocalPlayer
local PlaceId = game.PlaceId

-- Настройки: максимальное число игроков на сервере, которое считаем "не много"
local MAX_ALLOWED_PLAYERS = 4
local SORT_ORDER = "Asc" -- "Asc" сначала показывает серверы с меньшим онлайном
local VISITED_SERVERS = {}

local function fetchServers(cursor)
	local url = string.format(
		"https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=%s&limit=100%s",
		PlaceId,
		SORT_ORDER,
		cursor and ("&cursor=" .. cursor) or ""
	)

	local raw = game:HttpGet(url)
	return HttpService:JSONDecode(raw)
end

local function findLowPlayerServer()
	local cursor = nil
	local fallbackServer = nil

	repeat
		local ok, page = pcall(fetchServers, cursor)
		if not ok or not page or not page.data then
			break
		end

		for _, server in ipairs(page.data) do
			local serverId = tostring(server.id)
			local playing = tonumber(server.playing) or 999
			local maxPlayers = tonumber(server.maxPlayers) or 12

			-- Пропускаем текущий сервер, уже посещённые и заполненные
			if serverId ~= tostring(game.JobId)
				and not VISITED_SERVERS[serverId]
				and playing < maxPlayers
			then
				-- Запоминаем самый малолюдный вариант на случай, если строгий порог не найден
				if not fallbackServer or playing < fallbackServer.playing then
					fallbackServer = { id = serverId, playing = playing }
				end

				-- Идеальный вариант: строго меньше заданного порога игроков
				if playing <= MAX_ALLOWED_PLAYERS then
					return serverId, playing
				end
			end
		end

		cursor = page.nextPageCursor
	until not cursor

	if fallbackServer then
		return fallbackServer.id, fallbackServer.playing
	end

	return nil, nil
end

local function hopToLowServer()
	local targetId, playerCount = findLowPlayerServer()
	if not targetId then
		warn("Подходящий сервер не найден")
		return
	end

	VISITED_SERVERS[targetId] = true
	print("Переход на сервер:", targetId, "| Игроков:", playerCount)
	TeleportService:TeleportToPlaceInstance(PlaceId, targetId, LocalPlayer)
end

hopToLowServer()
