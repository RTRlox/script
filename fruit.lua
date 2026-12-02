--[[
  BFHub (trimmed) for Blox Fruits: Chest Farm, Fruit (collect / notify / ESP / fruit hop), Misc.
  + Kitsune / Mirage / Berry / Boat module (merged).
  Executors: Xeno / Solara (feature-detected, not tested here).
  Status: NOT RUN by the author. Game-specific values live in GameData; ASSUMED = unverified guess.
  Nothing here is verified as undetectable. Movement is tween-only, with a conservative default speed.
]]

if not game:IsLoaded() then game.Loaded:Wait() end

--==================================================================================================
-- SERVICES / ENVIRONMENT
--==================================================================================================
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local VirtualUser = game:GetService("VirtualUser")
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local CollectionService = game:GetService("CollectionService")
local LocalPlayer = Players.LocalPlayer

local genv = (type(getgenv) == "function" and getgenv()) or _G
if genv.BFHub_Unload then pcall(genv.BFHub_Unload) end

local Unloaded = false
local Cleanups = {}
local function onCleanup(fn) Cleanups[#Cleanups + 1] = fn end
local function track(conn)
	Cleanups[#Cleanups + 1] = function() pcall(function() conn:Disconnect() end) end
	return conn
end
local function unload()
	if Unloaded then return end
	Unloaded = true
	for i = #Cleanups, 1, -1 do pcall(Cleanups[i]) end
	genv.BFHub_Unload = nil
end
genv.BFHub_Unload = unload

local Caps = {
	gethui = type(gethui) == "function",
	firetouch = type(firetouchinterest) == "function",
	prompt = type(fireproximityprompt) == "function",
	files = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function",
	folders = type(makefolder) == "function" and type(isfolder) == "function",
	queue = type(queue_on_teleport) == "function",
	clipboard = type(setclipboard) == "function",
	request = (type(request) == "function" and request)
		or (type(http_request) == "function" and http_request)
		or (type(syn) == "table" and type(syn.request) == "function" and syn.request)
		or nil,
}

local warned = {}
local function warnOnce(msg)
	msg = tostring(msg)
	if warned[msg] then return end
	warned[msg] = true
	warn("[BFHub] " .. msg)
end

--==================================================================================================
-- GAME DATA (the ONLY place for game-dependent values)
--==================================================================================================
local GameData = {
	Source = "Admin ids: supplied by the user. Everything else ASSUMED or UNSET.",

	IslandsFolder = "Map", -- ASSUMED: Workspace child whose children are islands (used for the chest sweep)
	ChestMatch = "chest",  -- ASSUMED: broad case-insensitive name scan, used only when no tagged chests exist
	ChestTag = "_ChestTagged",        -- ASSUMED (from memory, unverified): CollectionService tag on real chests
	ChestDisabledAttr = "IsDisabled", -- ASSUMED (from memory, unverified): attribute set to true on a collected chest
	BerryMatch = "berry",             -- ASSUMED: case-insensitive substring of berry names (ESP only)
	FruitMatch = "fruit",  -- ASSUMED: case-insensitive substring for fruit MODELS. Any loose Tool in Workspace also counts.

	-- UNSET: extra chest locations the sweep should visit, e.g. { Vector3.new(x, y, z), ... }.
	-- No coordinates were supplied (only place descriptions), so the sweep uses island positions instead.
	ChestSpots = {},

	-- Optional: Call = { path = {"ReplicatedStorage","Remotes","Name"}, method = "InvokeServer" | "FireServer", args = {...} }
	-- StoreFruit token: "{FRUIT}" (fruit name). UNSET: fruits are only touched, not stored.
	Calls = { StoreFruit = nil },

	-- Supplied by the user: owners, developers and staff (UserId -> name).
	AdminIds = {
		[3095250] = "rip_indra",
		[912348] = "mygame43",
		[120173604] = "Zioles",
		[17884881] = "Uzoth",
		[251872158] = "Experimic",
		[21609523] = "norperz",
		[1658122361] = "Guashiem",
		[460701780] = "ShafiDev",
		[17744998] = "dethsmurf",
		[37745455] = "wenlocktoad",
		[52302772] = "rip_axiore",
		[29441836] = "rip_kross",
	},
}

--==================================================================================================
-- SETTINGS / CONFIG
--==================================================================================================
local DEFAULTS = {
	ChestFarm = false, ChestSweep = true, ChestHop = false,
	TweenSpeed = 120, -- studs/s, uncalibrated: deliberately slow
	ChestPattern = "^Chest%d*$", -- Lua pattern for chest names, used only when no tagged chests exist
	FruitExclude = "dealer,gacha,seller,shop", -- names (comma) that are never fruits
	ESPPlayers = false, ESPChests = false, ESPBerries = false, ESPIslands = false,
	ESPUnlimited = true, ESPMaxDistance = 5000,
	AutoExec = true, ScriptFile = "BFHub.lua",

	FruitModels = false, -- also accept fruit-NAMED models (off: they match decorative statues, not Blox Fruits)
	FruitCollect = false, FruitNotify = true, ESPFruits = true, FruitHop = false, FruitScanWait = 10,
	VisitedJobs = "",

	CfgVersion = 2, -- configs saved by older versions do not override the slower TweenSpeed default
	AntiAFK = true, AutoRejoin = false, AntiStaff = true, StaffUserIds = "", WebhookUrl = "",
	WebhookEvents = true, ReloadSource = "", AutoSave = false, WhiteScreen = false,
	HopMin = 1, HopMax = 12,
}
local S = {}
for k, v in pairs(DEFAULTS) do S[k] = v end

local CONFIG_DIR, CONFIG_FILE = "BFHub", "BFHub/config.json"
local UI = { bind = {} }

local function saveConfig()
	if not Caps.files then return false, "file functions unavailable" end
	local ok, err = pcall(function()
		if Caps.folders and not isfolder(CONFIG_DIR) then makefolder(CONFIG_DIR) end
		writefile(CONFIG_FILE, HttpService:JSONEncode(S))
	end)
	return ok, err
end
local function loadConfig()
	if not Caps.files then return false, "file functions unavailable" end
	local ok, res = pcall(function()
		if not isfile(CONFIG_FILE) then return nil end
		return HttpService:JSONDecode(readfile(CONFIG_FILE))
	end)
	if not ok then return false, res end
	if type(res) ~= "table" then return false, "no saved config" end
	if res.CfgVersion ~= DEFAULTS.CfgVersion then res.TweenSpeed = nil end
	for k, v in pairs(res) do
		if DEFAULTS[k] ~= nil and type(v) == type(DEFAULTS[k]) then S[k] = v end
	end
	return true
end

--==================================================================================================
-- HELPERS
--==================================================================================================
local function getHRP() local c = LocalPlayer.Character return c and c:FindFirstChild("HumanoidRootPart") end
local function getHum() local c = LocalPlayer.Character return c and c:FindFirstChildOfClass("Humanoid") end
local function notify(text, kind) if UI.notify then UI.notify(text, kind) else print("[BFHub] " .. tostring(text)) end end

local function loop(interval, fn)
	task.spawn(function()
		while not Unloaded do
			local ok, err = pcall(fn)
			if not ok then warnOnce(err) end
			task.wait(interval)
		end
	end)
end

local function parseList(str)
	local t = {}
	for s in string.gmatch(tostring(str), "[^,]+") do
		s = s:match("^%s*(.-)%s*$")
		if s ~= "" then t[#t + 1] = s:lower() end
	end
	return t
end

local function posOf(i)
	if i:IsA("BasePart") then return i.Position end
	if i:IsA("Model") then return i:GetPivot().Position end
	if i:IsA("Tool") then
		local h = i:FindFirstChild("Handle") or i:FindFirstChildWhichIsA("BasePart", true)
		return h and h.Position
	end
end
local function adorneeOf(i)
	if i:IsA("BasePart") then return i end
	if i:IsA("Model") then
		return i.PrimaryPart or i:FindFirstChild("HumanoidRootPart") or i:FindFirstChildWhichIsA("BasePart", true)
	end
	if i:IsA("Tool") then return i:FindFirstChild("Handle") or i:FindFirstChildWhichIsA("BasePart", true) end
end

local function substitute(v, subs, depth)
	depth = depth or 0
	if type(v) == "string" then
		if subs and subs[v] ~= nil then return subs[v] end
		return v
	end
	if type(v) == "table" and depth < 6 then
		local o = {}
		for k, x in pairs(v) do o[k] = substitute(x, subs, depth + 1) end
		return o
	end
	return v
end
local function invokeCall(call, subs)
	if type(call) ~= "table" or type(call.path) ~= "table" or not call.method then return false, "call unset" end
	local okSvc, obj = pcall(game.GetService, game, call.path[1])
	if not okSvc then return false, "bad service in call.path[1]" end
	for i = 2, #call.path do
		obj = obj and obj:FindFirstChild(call.path[i])
	end
	if not obj then return false, "remote not found" end
	local args, n = {}, 0
	for i, a in ipairs(call.args or {}) do
		args[i] = substitute(a, subs)
		n = i
	end
	if call.method == "InvokeServer" then
		return pcall(obj.InvokeServer, obj, table.unpack(args, 1, n))
	end
	return pcall(obj.FireServer, obj, table.unpack(args, 1, n))
end

local function webhook(msg)
	if S.WebhookUrl == "" or not Caps.request then return end
	task.spawn(function()
		pcall(Caps.request, {
			Url = S.WebhookUrl, Method = "POST",
			Headers = { ["Content-Type"] = "application/json" },
			Body = HttpService:JSONEncode({ content = tostring(msg):sub(1, 1900) }),
		})
	end)
end
local function report(msg, kind)
	notify(msg, kind)
	if S.WebhookEvents then webhook("[BFHub] " .. msg) end
end

local function httpGet(url)
	if Caps.request then
		local ok, r = pcall(Caps.request, { Url = url, Method = "GET" })
		if ok and r and r.Body then return r.Body end
	end
	local ok, body = pcall(function() return game:HttpGet(url) end)
	return ok and body or nil
end

--==================================================================================================
-- MOVEMENT: tween only (no instant teleports)
--==================================================================================================
-- AUTO EXECUTE: queue the hub to run again after any teleport (hop, leave, rejoin). Source = loader text if set,
-- otherwise the script file saved in the executor's workspace folder.
local lastQueue = 0
local function reloadSource()
	if S.ReloadSource ~= "" then return S.ReloadSource end
	if Caps.files and S.ScriptFile ~= "" then
		local ok, exists = pcall(isfile, S.ScriptFile)
		if ok and exists then return ("loadstring(readfile(%q))()"):format(S.ScriptFile) end
	end
	return nil
end
local function queueReload()
	if not S.AutoExec then return false, "auto execute is off" end
	if not Caps.queue then return false, "queue_on_teleport is not available on this executor" end
	if os.clock() - lastQueue < 5 then return true end
	local src = reloadSource()
	if not src then return false, "no loader source and no script file '" .. tostring(S.ScriptFile) .. "' in the workspace folder" end
	local ok, err = pcall(queue_on_teleport, src)
	if ok then lastQueue = os.clock() end
	return ok, err
end
track(LocalPlayer.OnTeleport:Connect(function(state)
	if state == Enum.TeleportState.Started or state == Enum.TeleportState.InProgress or state == Enum.TeleportState.WaitingForServer then
		pcall(saveConfig)
		pcall(queueReload)
	end
end))

local Tweening = 0

local function tweenTo(cf, speed, abort)
	local hrp = getHRP()
	if not hrp then return false end
	local dist = (hrp.Position - cf.Position).Magnitude
	local tw = TweenService:Create(hrp, TweenInfo.new(math.max(dist / math.max(speed, 1), 0.03), Enum.EasingStyle.Linear), { CFrame = cf })
	Tweening += 1
	tw:Play()
	local ok = true
	while tw.PlaybackState == Enum.PlaybackState.Playing do
		if Unloaded or (abort and abort()) or not hrp.Parent then
			ok = false
			tw:Cancel()
			break
		end
		hrp.AssemblyLinearVelocity = Vector3.zero
		task.wait()
	end
	Tweening -= 1
	return ok and hrp.Parent ~= nil
end

track(RunService.Stepped:Connect(function()
	if Tweening <= 0 then return end
	local c = LocalPlayer.Character
	if not c then return end
	for _, p in ipairs(c:GetDescendants()) do
		if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
	end
end))

--==================================================================================================
-- TRACKERS (event driven; one chunked initial scan, no per-frame GetDescendants)
--==================================================================================================
local function isHeld(i)
	local p = i.Parent
	while p and p ~= Workspace do
		if p:IsA("Backpack") then return true end
		if p:IsA("Model") and (p:FindFirstChildOfClass("Humanoid") or Players:GetPlayerFromCharacter(p)) then return true end
		p = p.Parent
	end
	return p == nil
end

local function makeTracker(match, onAdd, onScanned)
	local set, info = {}, { ready = false }
	local function consider(i)
		if (i:IsA("Model") or i:IsA("BasePart") or i:IsA("Tool")) and match(i) and not set[i] then
			set[i] = true
			if info.ready and onAdd then task.defer(function() pcall(onAdd, i) end) end
		end
	end
	task.spawn(function()
		local n = 0
		for _, d in ipairs(Workspace:GetDescendants()) do
			if Unloaded then return end
			consider(d)
			n += 1
			if n % 1500 == 0 then task.wait() end
		end
		info.ready = true
		if onScanned then pcall(onScanned) end
	end)
	track(Workspace.DescendantAdded:Connect(consider))
	track(Workspace.DescendantRemoving:Connect(function(i) set[i] = nil end))
	return set, info
end

local function nameHas(inst, needle) return inst.Name:lower():find(needle:lower(), 1, true) ~= nil end

local function fruitExcluded(i)
	local n = i.Name:lower()
	for _, w in ipairs(parseList(S.FruitExclude)) do
		if n:find(w, 1, true) then return true end
	end
	return false
end
local function fruitAllowed(i)
	if not i.Parent or not i:IsDescendantOf(Workspace) or isHeld(i) then return false end
	if i:IsA("Tool") then return not fruitExcluded(i) end
	if not S.FruitModels or not i:IsA("Model") or fruitExcluded(i) or i:FindFirstChildOfClass("Humanoid") then return false end
	local parts = 0
	for _, d in ipairs(i:GetDescendants()) do
		if d:IsA("ProximityPrompt") or d:IsA("ClickDetector") then return false end
		if d:IsA("BasePart") then
			parts += 1
			if parts > 40 then return false end
		end
	end
	return parts > 0
end
local function fruitMatch(i)
	if i:IsA("Tool") then return true end
	if not i:IsA("Model") or not nameHas(i, GameData.FruitMatch) then return false end
	local p = i.Parent
	while p and p ~= Workspace do
		if p:IsA("Tool") or (p:IsA("Model") and nameHas(p, GameData.FruitMatch)) then return false end
		p = p.Parent
	end
	return true
end

local announcedFruit = setmetatable({}, { __mode = "k" })
local Fruits, FruitInfo
local function liveFruits()
	local out = {}
	for i in pairs(Fruits) do
		if fruitAllowed(i) and adorneeOf(i) then out[i] = true end
	end
	return out
end
local function announceFruit(i)
	if announcedFruit[i] then return end
	task.wait(0.4)
	if announcedFruit[i] or not fruitAllowed(i) then return end
	announcedFruit[i] = true
	local hrp, p = getHRP(), posOf(i)
	local where = (hrp and p) and (" (%dm away)"):format(math.floor((p - hrp.Position).Magnitude)) or ""
	if S.FruitNotify then report("Fruit spawned: " .. i.Name .. where, "good") end
end
Fruits, FruitInfo = makeTracker(fruitMatch, function(i) task.spawn(announceFruit, i) end, function()
	local names, n = {}, 0
	for i in pairs(liveFruits()) do
		announcedFruit[i] = true
		n += 1
		if n <= 6 then names[#names + 1] = i.Name end
	end
	if n > 0 and S.FruitNotify then
		report(("%d fruit(s) already on the map: %s"):format(n, table.concat(names, ", ")), "good")
	end
end)

local function chestBroad(n) return n:lower():find(GameData.ChestMatch:lower(), 1, true) ~= nil end
local Chests = makeTracker(function(i)
	if not (i:IsA("Model") or i:IsA("BasePart")) or not chestBroad(i.Name) then return false end
	local p = i.Parent
	while p and p ~= Workspace do
		if chestBroad(p.Name) then return false end
		p = p.Parent
	end
	return true
end)
local function chestNameOk(inst)
	local ok, r = pcall(string.find, inst.Name, S.ChestPattern)
	return ok and r ~= nil
end
local function chestSet()
	local out, tagged = {}, nil
	pcall(function() tagged = CollectionService:GetTagged(GameData.ChestTag) end)
	if tagged and #tagged > 0 then
		for _, c in ipairs(tagged) do
			if (c:IsA("Model") or c:IsA("BasePart")) and c.Parent and c:IsDescendantOf(Workspace) and not isHeld(c)
				and c:GetAttribute(GameData.ChestDisabledAttr) ~= true then
				out[c] = true
			end
		end
		return out, "tag"
	end
	for c in pairs(Chests) do
		if c.Parent and c:IsDescendantOf(Workspace) and not isHeld(c) and chestNameOk(c) then out[c] = true end
	end
	return out, "name"
end

local function berryBroad(n)
	return GameData.BerryMatch ~= "" and n:lower():find(GameData.BerryMatch:lower(), 1, true) ~= nil
end
local Berries = makeTracker(function(i)
	if not (i:IsA("Model") or i:IsA("BasePart")) or not berryBroad(i.Name) then return false end
	if i:IsA("Model") and i:FindFirstChildOfClass("Humanoid") then return false end
	local p = i.Parent
	while p and p ~= Workspace do
		if berryBroad(p.Name) then return false end
		p = p.Parent
	end
	return true
end)
local function liveBerries()
	local out = {}
	for i in pairs(Berries) do
		if i.Parent and i:IsDescendantOf(Workspace) and not isHeld(i) and adorneeOf(i) then out[i] = true end
	end
	return out
end

local function touch(part)
	local hrp = getHRP()
	if not (hrp and part) then return end
	if Caps.firetouch then
		pcall(firetouchinterest, hrp, part, 0)
		pcall(firetouchinterest, hrp, part, 1)
	end
end
local function firePrompts(root)
	for _, d in ipairs(root:GetDescendants()) do
		if d:IsA("ProximityPrompt") and Caps.prompt then
			pcall(fireproximityprompt, d)
		elseif d:IsA("ClickDetector") and type(fireclickdetector) == "function" then
			pcall(fireclickdetector, d)
		end
	end
end
local function partsOf(c)
	local out = {}
	if c:IsA("BasePart") then out[1] = c end
	for _, d in ipairs(c:GetDescendants()) do
		if d:IsA("BasePart") then
			out[#out + 1] = d
			if #out >= 8 then break end
		end
	end
	return out
end

local function nearestFromSet(set)
	local hrp = getHRP()
	if not hrp then return nil end
	local best, bd
	for i in pairs(set) do
		if i.Parent then
			local p = posOf(i)
			if p then
				local d = (p - hrp.Position).Magnitude
				if not bd or d < bd then best, bd = i, d end
			end
		end
	end
	return best
end

--==================================================================================================
-- SERVER HOP
--==================================================================================================
local hopBusy, hopStarted = false, 0
local function markVisited(id)
	if type(id) ~= "string" or id == "" then return end
	local arr = {}
	for s in tostring(S.VisitedJobs):gmatch("[^,]+") do
		if s ~= id then arr[#arr + 1] = s end
	end
	arr[#arr + 1] = id
	while #arr > 40 do table.remove(arr, 1) end
	S.VisitedJobs = table.concat(arr, ",")
end

local function findAndJoin()
	local visited = {}
	for s in tostring(S.VisitedJobs):gmatch("[^,]+") do visited[s] = true end
	local base = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100"):format(game.PlaceId)
	local cands, cursor = {}, ""
	for _ = 1, 4 do
		local body = httpGet(base .. (cursor ~= "" and ("&cursor=" .. cursor) or ""))
		local ok, data = pcall(HttpService.JSONDecode, HttpService, body or "")
		if not (ok and type(data) == "table" and type(data.data) == "table") then break end
		for _, s in ipairs(data.data) do
			if type(s.id) == "string" and s.id ~= game.JobId and not visited[s.id]
				and type(s.playing) == "number" and type(s.maxPlayers) == "number"
				and s.playing >= S.HopMin and s.playing <= S.HopMax and s.playing < s.maxPlayers then
				cands[#cands + 1] = s.id
			end
		end
		cursor = type(data.nextPageCursor) == "string" and data.nextPageCursor or ""
		if cursor == "" or #cands >= 10 then break end
	end
	if #cands == 0 then
		S.VisitedJobs = ""
		return false, "no unvisited server in the player range (or the server list request failed); visited list reset"
	end
	local id = cands[math.random(#cands)]
	markVisited(id)
	saveConfig()
	local qok, qerr = queueReload()
	if not qok then warnOnce("Auto execute not queued (" .. tostring(qerr) .. "): the hub will not restart in the new server.") end
	TeleportService:TeleportToPlaceInstance(game.PlaceId, id, LocalPlayer)
	return true
end

local function hop()
	if hopBusy and os.clock() - hopStarted < 30 then return false, "a hop is already in progress" end
	hopBusy, hopStarted = true, os.clock()
	local ok, a, b = pcall(findAndJoin)
	if not ok then hopBusy = false return false, a end
	if not a then hopBusy = false return false, b end
	return true
end
track(TeleportService.TeleportInitFailed:Connect(function(player, result)
	if player ~= LocalPlayer then return end
	hopBusy = false
	notify("Teleport failed: " .. tostring(result) .. ". Will retry.", "bad")
end))

--==================================================================================================
-- CHEST FARM
--==================================================================================================
do
	local lastHop, sweep, sweepWait = 0, nil, 0
	local chestTries = setmetatable({}, { __mode = "k" })
	local function sweepTargets()
		local out = {}
		local f = Workspace:FindFirstChild(GameData.IslandsFolder)
		if f then
			for _, c in ipairs(f:GetChildren()) do
				local p = posOf(c)
				if p then out[#out + 1] = p end
			end
		end
		for _, v in ipairs(GameData.ChestSpots) do
			if typeof(v) == "Vector3" then out[#out + 1] = v end
		end
		return out
	end
	local function maybeHop(why)
		if S.ChestHop and os.clock() - lastHop > 20 then
			lastHop = os.clock()
			notify(why .. ", hopping server.", "good")
			local ok, msg = hop()
			if not ok then notify("Server hop: " .. tostring(msg), "bad") end
		end
	end
	loop(0.3, function()
		if not S.ChestFarm then return end
		local hrp, hum = getHRP(), getHum()
		if not hrp or not hum or hum.Health <= 0 then return end
		local now = os.clock()
		local usable = {}
		for c in pairs((chestSet())) do
			local st = chestTries[c]
			if not (st and st.ignoreUntil > now) then usable[c] = true end
		end
		local c = nearestFromSet(usable)
		if c then
			local p = posOf(c)
			local abort = function() return not S.ChestFarm or not c.Parent end
			if p and tweenTo(CFrame.new(p), S.TweenSpeed, abort) then
				for _, part in ipairs(partsOf(c)) do touch(part) end
				firePrompts(c)
				task.wait(0.4)
				local st = chestTries[c] or { n = 0, strikes = 0, ignoreUntil = 0 }
				st.n += 1
				if c.Parent and st.n >= 3 then
					st.n = 0
					st.strikes += 1
					st.ignoreUntil = st.strikes >= 2 and math.huge or (os.clock() + 60)
				end
				chestTries[c] = st
			end
			return
		end
		if not S.ChestSweep then maybeHop("No chests loaded") return end
		if now < sweepWait then return end
		if not sweep then
			local list = sweepTargets()
			if #list == 0 then
				warnOnce("Chest sweep: nothing to visit (no islands under Workspace." .. GameData.IslandsFolder .. ", no ChestSpots).")
				sweepWait = now + 30
				maybeHop("No chests loaded")
				return
			end
			sweep = { remaining = list }
		end
		if #sweep.remaining == 0 then
			sweep = nil
			sweepWait = now + 20
			maybeHop("No chests found after sweeping every location")
			return
		end
		local idx, bd = 1, nil
		for k, v in ipairs(sweep.remaining) do
			local d = (v - hrp.Position).Magnitude
			if not bd or d < bd then idx, bd = k, d end
		end
		local target = table.remove(sweep.remaining, idx)
		tweenTo(CFrame.new(target + Vector3.new(0, 80, 0)), S.TweenSpeed, function() return not S.ChestFarm end)
		task.wait(1.5)
	end)
end

--==================================================================================================
-- FRUIT: collect (tween), hop
--==================================================================================================
local fruitTries = setmetatable({}, { __mode = "k" })
local collecting = 0
local function usableFruits()
	local out, now = {}, os.clock()
	for f in pairs(liveFruits()) do
		local st = fruitTries[f]
		if not (st and st.ignoreUntil > now) then out[f] = true end
	end
	return out
end

local function collectFruit(f, active)
	local p = posOf(f)
	if not p then return false end
	local abort = function() return not active() or not f.Parent or isHeld(f) end
	if not tweenTo(CFrame.new(p + Vector3.new(0, 3, 0)), S.TweenSpeed, abort) then return false end
	local h = f:FindFirstChild("Handle") or adorneeOf(f)
	touch(h)
	for _, part in ipairs(partsOf(f)) do touch(part) end
	firePrompts(f)
	task.wait(0.6)
	return (not f.Parent) or isHeld(f)
end

loop(0.4, function()
	if not (S.FruitCollect or S.FruitHop) then return end
	local hrp, hum = getHRP(), getHum()
	if not hrp or not hum or hum.Health <= 0 then return end
	local f = nearestFromSet(usableFruits())
	if not f then return end
	local name = f.Name
	collecting += 1
	local ok, err = pcall(function()
		local got = collectFruit(f, function() return S.FruitCollect or S.FruitHop end)
		if got then
			announcedFruit[f] = true
			if GameData.Calls.StoreFruit then invokeCall(GameData.Calls.StoreFruit, { ["{FRUIT}"] = name }) end
		else
			local st = fruitTries[f] or { n = 0, ignoreUntil = 0 }
			st.n += 1
			if f.Parent and st.n >= 3 then
				st.n = 0
				st.ignoreUntil = os.clock() + 60
			end
			fruitTries[f] = st
		end
	end)
	collecting -= 1
	if not ok then warnOnce(err) end
end)

local joinClock, lastFruitHop = os.clock(), 0
loop(1, function()
	if not S.FruitHop then return end
	local hrp, hum = getHRP(), getHum()
	if not hrp or not hum or hum.Health <= 0 then return end
	local since = os.clock() - joinClock
	if not FruitInfo.ready and since < 40 then return end
	if since < S.FruitScanWait or collecting > 0 then return end
	if next(usableFruits()) ~= nil then return end
	if os.clock() - lastFruitHop < 12 then return end
	lastFruitHop = os.clock()
	notify("No fruit in this server, hopping.")
	local ok, msg = hop()
	if not ok then notify("Fruit hop: " .. tostring(msg), "bad") end
end)

--==================================================================================================
-- ANTI-STAFF
--==================================================================================================
local leaving = false
local function leaveServer(reason)
	if leaving then return end
	leaving = true
	report(reason, "bad")
	pcall(saveConfig)
	pcall(queueReload)
	task.wait(0.3)
	pcall(function() TeleportService:Teleport(game.PlaceId, LocalPlayer) end)
	task.delay(8, function() pcall(function() LocalPlayer:Kick("BFHub: staff detected") end) end)
end
local function staffLabel(p)
	local n = GameData.AdminIds[p.UserId]
	if n then return n end
	for _, id in ipairs(parseList(S.StaffUserIds)) do
		if tonumber(id) == p.UserId then return "custom id " .. id end
	end
end
local function checkStaff(p)
	if not S.AntiStaff or p == LocalPlayer then return end
	local n = staffLabel(p)
	if n then leaveServer("Admin in server: " .. p.Name .. " (" .. n .. "). Leaving.") end
end
track(Players.PlayerAdded:Connect(function(p) task.spawn(checkStaff, p) end))
loop(5, function()
	if S.AntiStaff then
		for _, p in ipairs(Players:GetPlayers()) do checkStaff(p) end
	end
end)

--==================================================================================================
-- MISC
--==================================================================================================
track(LocalPlayer.Idled:Connect(function()
	if not S.AntiAFK then return end
	pcall(function()
		VirtualUser:CaptureController()
		VirtualUser:ClickButton2(Vector2.new())
	end)
end))

task.spawn(function()
	pcall(function()
		local overlay = game:GetService("CoreGui"):WaitForChild("RobloxPromptGui", 10):WaitForChild("promptOverlay", 10)
		track(overlay.ChildAdded:Connect(function(c)
			if S.AutoRejoin and c.Name == "ErrorPrompt" then
				task.wait(2)
				pcall(saveConfig)
				pcall(queueReload)
				pcall(function() TeleportService:Teleport(game.PlaceId, LocalPlayer) end)
			end
		end))
	end)
end)

local function applyFPSBoost()
	pcall(function() settings().Rendering.QualityLevel = Enum.QualityLevel.Level01 end)
	Lighting.GlobalShadows = false
	Lighting.FogEnd = 9e9
	for _, d in ipairs(Workspace:GetDescendants()) do
		if d:IsA("ParticleEmitter") or d:IsA("Trail") or d:IsA("Smoke") or d:IsA("Fire") or d:IsA("Sparkles") then
			d.Enabled = false
		elseif d:IsA("Decal") or d:IsA("Texture") then
			d.Transparency = 1
		elseif d:IsA("BasePart") then
			d.Material = Enum.Material.SmoothPlastic
		end
	end
	notify("FPS boost applied (not reverted until you rejoin).", "good")
end
loop(0.5, function()
	local want = S.WhiteScreen
	pcall(function() RunService:Set3dRenderingEnabled(not want) end)
end)
onCleanup(function() pcall(function() RunService:Set3dRenderingEnabled(true) end) end)

--==================================================================================================
-- GUI
--==================================================================================================
local Theme = {
	bg = Color3.fromRGB(16, 16, 22), panel = Color3.fromRGB(24, 24, 32), row = Color3.fromRGB(32, 32, 42),
	rowHover = Color3.fromRGB(40, 40, 54),
	stroke = Color3.fromRGB(52, 52, 68), accent = Color3.fromRGB(124, 92, 255),
	text = Color3.fromRGB(235, 235, 245), sub = Color3.fromRGB(150, 150, 170),
	good = Color3.fromRGB(80, 200, 120), bad = Color3.fromRGB(235, 85, 95),
}
local function new(class, props, parent)
	local o = Instance.new(class)
	for k, v in pairs(props or {}) do o[k] = v end
	if parent then o.Parent = parent end
	return o
end
local function corner(o, r) return new("UICorner", { CornerRadius = UDim.new(0, r or 8) }, o) end
local function stroke(o, c) return new("UIStroke", { Color = c or Theme.stroke, Thickness = 1, ApplyStrokeMode = Enum.ApplyStrokeMode.Border }, o) end
local function tween(o, t, props, style, dir)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, dir or Enum.EasingDirection.Out), props)
	tw:Play()
	return tw
end

local function pickContainer()
	if Caps.gethui then
		local ok, h = pcall(gethui)
		if ok and typeof(h) == "Instance" then return h end
	end
	local ok, cg = pcall(function()
		local c = game:GetService("CoreGui")
		local t = Instance.new("Folder")
		t.Parent = c
		t:Destroy()
		return c
	end)
	if ok then return cg end
	return LocalPlayer:WaitForChild("PlayerGui")
end
local container = pickContainer()
local guiName = HttpService:GenerateGUID(false):sub(1, 12)

local screen = new("ScreenGui", {
	Name = guiName, ResetOnSpawn = false, IgnoreGuiInset = true, DisplayOrder = 999,
	ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, container)
onCleanup(function() screen:Destroy() end)
local espFolder = new("Folder", { Name = guiName .. "e" }, screen)

local function viewport()
	local s = screen.AbsoluteSize
	if s.X < 1 or s.Y < 1 then
		local c = Workspace.CurrentCamera
		return c and c.ViewportSize or Vector2.new(1280, 720)
	end
	return s
end

-- Window -------------------------------------------------------------------------------------
local WIN_W, WIN_H = 640, 420
local main = new("CanvasGroup", {
	Size = UDim2.fromOffset(WIN_W, WIN_H), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(0, 0),
	BackgroundColor3 = Theme.bg, BorderSizePixel = 0, ZIndex = 5, GroupTransparency = 1, Visible = false,
}, screen)
corner(main, 12) stroke(main)
local mainScale = new("UIScale", { Scale = 0.92 }, main)
local isOpen, openToken = false, 0
local fab

local winCenter
local function layoutWindow()
	local vp = viewport()
	local w = math.clamp(vp.X - 24, 420, WIN_W)
	local h = math.clamp(vp.Y - 24, 260, WIN_H)
	winCenter = winCenter or Vector2.new(vp.X / 2, vp.Y / 2)
	local cx = math.clamp(winCenter.X, math.min(w / 2, vp.X / 2), math.max(vp.X - w / 2, vp.X / 2))
	local cy = math.clamp(winCenter.Y, math.min(h / 2, vp.Y / 2), math.max(vp.Y - h / 2, vp.Y / 2))
	winCenter = Vector2.new(cx, cy)
	main.Size = UDim2.fromOffset(w, h)
	main.Position = UDim2.fromOffset(cx, cy)
end

local function setOpen(v)
	if Unloaded then return end
	openToken += 1
	local my = openToken
	isOpen = v
	UI.isOpen = v
	if v then
		layoutWindow()
		main.Visible = true
		tween(mainScale, 0.38, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		tween(main, 0.25, { GroupTransparency = 0 })
	else
		tween(mainScale, 0.2, { Scale = 0.92 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		tween(main, 0.2, { GroupTransparency = 1 })
		task.delay(0.22, function()
			if openToken == my and not Unloaded and main.Parent then main.Visible = false end
		end)
	end
	if fab then tween(fab, 0.25, { BackgroundTransparency = v and 0.45 or 0 }) end
end

local titleBar = new("Frame", { Size = UDim2.new(1, 0, 0, 38), BackgroundColor3 = Theme.panel, BorderSizePixel = 0, ZIndex = 6 }, main)
new("Frame", { Size = UDim2.new(1, 0, 0, 1), Position = UDim2.new(0, 0, 1, -1), BackgroundColor3 = Theme.stroke, BorderSizePixel = 0, ZIndex = 7 }, titleBar)
new("TextLabel", {
	Text = "BF Hub", Font = Enum.Font.GothamBold, TextSize = 15, TextColor3 = Theme.text, BackgroundTransparency = 1,
	Size = UDim2.new(0, 70, 1, 0), Position = UDim2.fromOffset(14, 0), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 7,
}, titleBar)
new("TextLabel", {
	Text = "RightShift: hide / show  |  drag this bar to move", Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = Theme.sub,
	BackgroundTransparency = 1, Size = UDim2.new(1, -150, 1, 0), Position = UDim2.fromOffset(86, 0),
	TextXAlignment = Enum.TextXAlignment.Left, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 7,
}, titleBar)
local closeBtn = new("TextButton", {
	Text = "X", Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = Theme.text, BackgroundColor3 = Theme.row,
	Size = UDim2.fromOffset(26, 22), Position = UDim2.new(1, -34, 0, 8), AutoButtonColor = false, ZIndex = 8,
}, titleBar)
corner(closeBtn, 6)
closeBtn.MouseEnter:Connect(function() tween(closeBtn, 0.12, { BackgroundColor3 = Theme.bad }) end)
closeBtn.MouseLeave:Connect(function() tween(closeBtn, 0.15, { BackgroundColor3 = Theme.row }) end)
closeBtn.MouseButton1Click:Connect(function() setOpen(false) end)

do
	local dragging, startCenter, startPtr = false, nil, nil
	track(titleBar.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			if not winCenter then return end
			dragging = true
			startPtr = Vector2.new(i.Position.X, i.Position.Y)
			startCenter = winCenter
		end
	end))
	track(UIS.InputChanged:Connect(function(i)
		if not dragging then return end
		if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then
			winCenter = startCenter + (Vector2.new(i.Position.X, i.Position.Y) - startPtr)
			layoutWindow()
		end
	end))
	track(UIS.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then dragging = false end
	end))
end

local sidebar = new("ScrollingFrame", {
	Size = UDim2.new(0, 132, 1, -46), Position = UDim2.fromOffset(6, 42), BackgroundColor3 = Theme.panel, BorderSizePixel = 0,
	ScrollBarThickness = 0, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 6,
}, main)
corner(sidebar, 10)
new("UIListLayout", { Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder }, sidebar)
new("UIPadding", { PaddingTop = UDim.new(0, 6), PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6) }, sidebar)
local content = new("Frame", { Size = UDim2.new(1, -152, 1, -46), Position = UDim2.fromOffset(144, 42), BackgroundTransparency = 1, ZIndex = 6 }, main)

-- Toasts -------------------------------------------------------------------------------------
local toasts = new("Frame", { Size = UDim2.fromOffset(280, 300), Position = UDim2.new(1, -292, 0, 60), BackgroundTransparency = 1, ZIndex = 50 }, screen)
new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder, HorizontalAlignment = Enum.HorizontalAlignment.Right }, toasts)
local toastOrder = 0
function UI.notify(text, kind)
	if Unloaded then return end
	toastOrder += 1
	local color = kind == "bad" and Theme.bad or kind == "good" and Theme.good or Theme.accent
	local f = new("CanvasGroup", {
		Size = UDim2.fromOffset(270, 0), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme.panel,
		BorderSizePixel = 0, LayoutOrder = toastOrder, ZIndex = 51, GroupTransparency = 1,
	}, toasts)
	corner(f, 8) stroke(f, color)
	local fScale = new("UIScale", { Scale = 0.9 }, f)
	new("UIPadding", { PaddingTop = UDim.new(0, 7), PaddingBottom = UDim.new(0, 7), PaddingLeft = UDim.new(0, 10), PaddingRight = UDim.new(0, 10) }, f)
	local label = new("TextButton", {
		Text = tostring(text), Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = Theme.text, TextWrapped = true,
		BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, AutoButtonColor = false,
		TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 52,
	}, f)
	local dead = false
	local function dismiss()
		if dead then return end
		dead = true
		tween(f, 0.25, { GroupTransparency = 1 })
		tween(fScale, 0.25, { Scale = 0.92 }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
		task.delay(0.3, function() if f.Parent then f:Destroy() end end)
	end
	label.MouseButton1Click:Connect(dismiss)
	tween(f, 0.2, { GroupTransparency = 0 })
	tween(fScale, 0.3, { Scale = 1 }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	task.delay(4.3, dismiss)
end

-- Tabs ---------------------------------------------------------------------------------------
local pages, tabButtons, tabCount = {}, {}, 0
local currentTab
local function selectTab(name)
	local target = pages[name]
	if not target then return end
	for n, p in pairs(pages) do
		if n ~= name then p.Visible = false end
	end
	if currentTab ~= name then
		target.GroupTransparency = 1
		target.Position = UDim2.fromOffset(0, 14)
		target.Visible = true
		tween(target, 0.3, { Position = UDim2.fromOffset(0, 0), GroupTransparency = 0 }, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out)
	else
		target.Visible = true
		target.GroupTransparency = 0
	end
	for n, b in pairs(tabButtons) do
		tween(b, 0.18, {
			BackgroundColor3 = (n == name) and Theme.accent or Theme.row,
			TextColor3 = (n == name) and Theme.text or Theme.sub,
		})
	end
	currentTab = name
end

local function addTab(name)
	tabCount += 1
	local btn = new("TextButton", {
		Text = name, Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = Theme.sub, BackgroundColor3 = Theme.row,
		Size = UDim2.new(1, 0, 0, 30), AutoButtonColor = false, LayoutOrder = tabCount, ZIndex = 7,
	}, sidebar)
	corner(btn, 8)
	tabButtons[name] = btn
	local holder = new("CanvasGroup", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false, ZIndex = 6,
	}, content)
	local page = new("ScrollingFrame", {
		Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, BorderSizePixel = 0, ScrollBarThickness = 3,
		ScrollBarImageColor3 = Theme.accent, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(), ZIndex = 6,
	}, holder)
	new("UIListLayout", { Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder }, page)
	new("UIPadding", { PaddingTop = UDim.new(0, 2), PaddingLeft = UDim.new(0, 2), PaddingRight = UDim.new(0, 8), PaddingBottom = UDim.new(0, 8) }, page)
	pages[name] = holder
	btn.MouseButton1Click:Connect(function() selectTab(name) end)
	btn.MouseEnter:Connect(function()
		if currentTab ~= name then tween(btn, 0.12, { BackgroundColor3 = Theme.stroke, TextColor3 = Theme.text }) end
	end)
	btn.MouseLeave:Connect(function()
		if currentTab ~= name then tween(btn, 0.15, { BackgroundColor3 = Theme.row, TextColor3 = Theme.sub }) end
	end)

	local order = 0
	local function nextOrder() order += 1 return order end
	local function row(h)
		local r = new("Frame", { Size = UDim2.new(1, 0, 0, h), BackgroundColor3 = Theme.row, BorderSizePixel = 0, LayoutOrder = nextOrder(), ZIndex = 7 }, page)
		corner(r, 8)
		return r
	end
	local function rowLabel(r, text)
		return new("TextLabel", {
			Text = text, Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = Theme.text, BackgroundTransparency = 1,
			Size = UDim2.new(0.6, -10, 0, 34), Position = UDim2.fromOffset(10, 0), TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 8,
		}, r)
	end

	local T = {}
	function T.section(text)
		new("TextLabel", {
			Text = string.upper(text), Font = Enum.Font.GothamBold, TextSize = 11, TextColor3 = Theme.accent, BackgroundTransparency = 1,
			Size = UDim2.new(1, 0, 0, 20), TextXAlignment = Enum.TextXAlignment.Left, LayoutOrder = nextOrder(), ZIndex = 7,
		}, page)
	end
	function T.label(text)
		return new("TextLabel", {
			Text = text, Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = Theme.sub, BackgroundTransparency = 1, TextWrapped = true,
			Size = UDim2.new(1, 0, 0, 0), AutomaticSize = Enum.AutomaticSize.Y, TextXAlignment = Enum.TextXAlignment.Left,
			TextYAlignment = Enum.TextYAlignment.Top, LayoutOrder = nextOrder(), ZIndex = 7,
		}, page)
	end
	function T.toggle(text, key, cb)
		local r = row(34)
		rowLabel(r, text)
		local sw = new("Frame", { Size = UDim2.fromOffset(40, 20), Position = UDim2.new(1, -50, 0.5, -10), BackgroundColor3 = Theme.stroke, BorderSizePixel = 0, ZIndex = 8 }, r)
		corner(sw, 10)
		local knob = new("Frame", { Size = UDim2.fromOffset(16, 16), Position = UDim2.fromOffset(2, 2), BackgroundColor3 = Theme.text, BorderSizePixel = 0, ZIndex = 9 }, sw)
		corner(knob, 8)
		local function visual(v)
			tween(sw, 0.2, { BackgroundColor3 = v and Theme.accent or Theme.stroke })
			tween(knob, 0.26, { Position = v and UDim2.fromOffset(22, 2) or UDim2.fromOffset(2, 2) }, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
		end
		UI.bind[key] = function(v) visual(v) end
		visual(S[key])
		local hit = new("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), AutoButtonColor = false, ZIndex = 10 }, r)
		hit.MouseEnter:Connect(function() tween(r, 0.12, { BackgroundColor3 = Theme.rowHover }) end)
		hit.MouseLeave:Connect(function()
			tween(r, 0.15, { BackgroundColor3 = Theme.row })
			tween(knob, 0.12, { Size = UDim2.fromOffset(16, 16) })
		end)
		hit.MouseButton1Down:Connect(function() tween(knob, 0.1, { Size = UDim2.fromOffset(19, 16) }) end)
		hit.MouseButton1Up:Connect(function() tween(knob, 0.15, { Size = UDim2.fromOffset(16, 16) }) end)
		hit.MouseButton1Click:Connect(function()
			local v = not S[key]
			S[key] = v
			visual(v)
			if cb then
				local ok, res = pcall(cb, v)
				if not ok then warnOnce(res) end
				if ok and res == false then S[key] = false visual(false) end
			end
		end)
	end
	function T.slider(text, key, min, max, step, cb)
		local r = row(48)
		rowLabel(r, text)
		local val = new("TextLabel", {
			Text = "", Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = Theme.accent, BackgroundTransparency = 1,
			Size = UDim2.new(0.4, -10, 0, 28), Position = UDim2.new(0.6, 0, 0, 0), TextXAlignment = Enum.TextXAlignment.Right, ZIndex = 8,
		}, r)
		local hit = new("Frame", { Size = UDim2.new(1, -20, 0, 22), Position = UDim2.fromOffset(10, 24), BackgroundTransparency = 1, ZIndex = 8 }, r)
		local bar = new("Frame", { Size = UDim2.new(1, 0, 0, 6), Position = UDim2.fromOffset(0, 8), BackgroundColor3 = Theme.stroke, BorderSizePixel = 0, ZIndex = 8 }, hit)
		corner(bar, 3)
		local fill = new("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = Theme.accent, BorderSizePixel = 0, ZIndex = 9 }, bar)
		corner(fill, 3)
		local thumb = new("Frame", {
			Size = UDim2.fromOffset(12, 12), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0, 0.5),
			BackgroundColor3 = Theme.text, BorderSizePixel = 0, ZIndex = 10,
		}, bar)
		corner(thumb, 6)
		local function visual()
			local pct = math.clamp((S[key] - min) / (max - min), 0, 1)
			fill.Size = UDim2.fromScale(pct, 1)
			thumb.Position = UDim2.fromScale(pct, 0.5)
			val.Text = string.format("%g", S[key])
		end
		UI.bind[key] = visual
		visual()
		local dragging = false
		local function setFrom(x)
			local pct = math.clamp((x - hit.AbsolutePosition.X) / math.max(hit.AbsoluteSize.X, 1), 0, 1)
			local v = min + pct * (max - min)
			v = math.floor(v / step + 0.5) * step
			v = tonumber(string.format("%.4f", math.clamp(v, min, max)))
			S[key] = v
			visual()
			if cb then pcall(cb, v) end
		end
		local function finish()
			if not dragging then return end
			dragging = false
			page.ScrollingEnabled = true
			tween(thumb, 0.12, { Size = UDim2.fromOffset(12, 12) })
		end
		hit.InputBegan:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
				dragging = true
				page.ScrollingEnabled = false
				tween(thumb, 0.12, { Size = UDim2.fromOffset(16, 16) })
				setFrom(i.Position.X)
			end
		end)
		track(UIS.InputChanged:Connect(function(i)
			if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then setFrom(i.Position.X) end
		end))
		track(UIS.InputEnded:Connect(function(i)
			if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then finish() end
		end))
	end
	function T.input(text, key, placeholder)
		local r = row(34)
		rowLabel(r, text)
		local box = new("TextBox", {
			Text = tostring(S[key]), PlaceholderText = placeholder or "", ClearTextOnFocus = false, Font = Enum.Font.Gotham, TextSize = 12,
			TextColor3 = Theme.text, PlaceholderColor3 = Theme.sub, BackgroundColor3 = Theme.bg, BorderSizePixel = 0,
			Size = UDim2.new(0.4, -10, 0, 24), Position = UDim2.new(0.6, 0, 0.5, -12), ZIndex = 8, TextTruncate = Enum.TextTruncate.AtEnd,
		}, r)
		corner(box, 6)
		local boxStroke = stroke(box, Theme.stroke)
		UI.bind[key] = function(v) box.Text = tostring(v) end
		box.Focused:Connect(function() tween(boxStroke, 0.15, { Color = Theme.accent }) end)
		box.FocusLost:Connect(function()
			tween(boxStroke, 0.2, { Color = Theme.stroke })
			if type(DEFAULTS[key]) == "number" then
				local n = tonumber(box.Text)
				if n then S[key] = n end
				box.Text = tostring(S[key])
			else
				S[key] = box.Text
			end
		end)
	end
	function T.button(text, fn)
		local r = row(34)
		local b = new("TextButton", {
			Text = text, Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = Theme.text, BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1), AutoButtonColor = false, ZIndex = 8,
		}, r)
		b.MouseEnter:Connect(function() tween(r, 0.12, { BackgroundColor3 = Theme.rowHover }) end)
		b.MouseLeave:Connect(function() tween(r, 0.15, { BackgroundColor3 = Theme.row }) end)
		b.MouseButton1Down:Connect(function() tween(r, 0.08, { BackgroundColor3 = Theme.accent }) end)
		b.MouseButton1Up:Connect(function() tween(r, 0.2, { BackgroundColor3 = Theme.rowHover }) end)
		b.MouseButton1Click:Connect(function()
			local ok, err = pcall(fn)
			if not ok then warnOnce(err) notify("Error: " .. tostring(err), "bad") end
		end)
		return b
	end
	function T.dropdown(text, key, getOptions, cb)
		local holderRow = new("Frame", {
			Size = UDim2.new(1, 0, 0, 34), AutomaticSize = Enum.AutomaticSize.Y, BackgroundColor3 = Theme.row, BorderSizePixel = 0,
			LayoutOrder = nextOrder(), ZIndex = 7, ClipsDescendants = true,
		}, page)
		corner(holderRow, 8)
		new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, holderRow)
		local head = new("TextButton", { Text = "", BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 34), LayoutOrder = 0, AutoButtonColor = false, ZIndex = 8 }, holderRow)
		rowLabel(head, text)
		local cur = new("TextLabel", {
			Text = (S[key] ~= "" and S[key]) or "select...", Font = Enum.Font.GothamMedium, TextSize = 12, TextColor3 = Theme.accent,
			BackgroundTransparency = 1, Size = UDim2.new(0.4, -10, 1, 0), Position = UDim2.new(0.6, 0, 0, 0),
			TextXAlignment = Enum.TextXAlignment.Right, TextTruncate = Enum.TextTruncate.AtEnd, ZIndex = 9,
		}, head)
		UI.bind[key] = function(v) cur.Text = (v ~= "" and v) or "select..." end
		local list = new("ScrollingFrame", {
			Size = UDim2.new(1, 0, 0, 0), BackgroundColor3 = Theme.bg, BorderSizePixel = 0, ScrollBarThickness = 3,
			ScrollBarImageColor3 = Theme.accent, AutomaticCanvasSize = Enum.AutomaticSize.Y, CanvasSize = UDim2.new(),
			Visible = false, LayoutOrder = 1, ZIndex = 8,
		}, holderRow)
		new("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder }, list)
		local open, token = false, 0
		local function close()
			open = false
			token += 1
			local my = token
			tween(list, 0.18, { Size = UDim2.new(1, 0, 0, 0) }, Enum.EasingStyle.Quad, Enum.EasingDirection.In)
			task.delay(0.2, function() if token == my and list.Parent then list.Visible = false end end)
		end
		head.MouseEnter:Connect(function() tween(holderRow, 0.12, { BackgroundColor3 = Theme.rowHover }) end)
		head.MouseLeave:Connect(function() tween(holderRow, 0.15, { BackgroundColor3 = Theme.row }) end)
		head.MouseButton1Click:Connect(function()
			if open then close() return end
			for _, c in ipairs(list:GetChildren()) do
				if not c:IsA("UIListLayout") then c:Destroy() end
			end
			local ok, opts = pcall(getOptions)
			opts = (ok and type(opts) == "table") and opts or {}
			for i, o in ipairs(opts) do
				local name_ = tostring(o)
				local b = new("TextButton", {
					Text = name_, Font = Enum.Font.Gotham, TextSize = 12, TextColor3 = (S[key] == name_) and Theme.accent or Theme.text,
					BackgroundColor3 = Theme.rowHover, BackgroundTransparency = 1, BorderSizePixel = 0,
					Size = UDim2.new(1, 0, 0, 26), LayoutOrder = i, ZIndex = 9, AutoButtonColor = false,
				}, list)
				b.MouseEnter:Connect(function() tween(b, 0.1, { BackgroundTransparency = 0 }) end)
				b.MouseLeave:Connect(function() tween(b, 0.12, { BackgroundTransparency = 1 }) end)
				b.MouseButton1Click:Connect(function()
					S[key] = name_
					cur.Text = name_
					close()
					if cb then pcall(cb, name_) end
				end)
			end
			if #opts == 0 then
				new("TextLabel", { Text = "(nothing found, see Diagnostics)", Font = Enum.Font.Gotham, TextSize = 11, TextColor3 = Theme.sub, BackgroundTransparency = 1, Size = UDim2.new(1, 0, 0, 26), ZIndex = 9 }, list)
			end
			open = true
			token += 1
			list.Size = UDim2.new(1, 0, 0, 0)
			list.Visible = true
			tween(list, 0.22, { Size = UDim2.new(1, 0, 0, math.min(math.max(#opts, 1), 6) * 26) }, Enum.EasingStyle.Cubic, Enum.EasingDirection.Out)
		end)
	end
	return T
end

-- Floating button (draggable) and hotkey -----------------------------------------------------
fab = new("TextButton", {
	Text = "BF", Font = Enum.Font.GothamBold, TextSize = 13, TextColor3 = Theme.text, BackgroundColor3 = Theme.accent,
	Size = UDim2.fromOffset(40, 40), AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromOffset(0, 0),
	AutoButtonColor = false, ZIndex = 20,
}, screen)
corner(fab, 20)
local fabCenter
local function layoutFab()
	local vp = viewport()
	fabCenter = fabCenter or Vector2.new(vp.X / 2, 30)
	fabCenter = Vector2.new(math.clamp(fabCenter.X, 20, math.max(vp.X - 20, 20)), math.clamp(fabCenter.Y, 20, math.max(vp.Y - 20, 20)))
	fab.Position = UDim2.fromOffset(fabCenter.X, fabCenter.Y)
end
layoutFab()
layoutWindow()
task.defer(function()
	if not Unloaded then layoutWindow() layoutFab() end
end)
track(screen:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
	layoutWindow()
	layoutFab()
end))
do
	local down, moved, startPtr, startPos = false, false, nil, nil
	fab.InputBegan:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
			down, moved = true, false
			startPtr = Vector2.new(i.Position.X, i.Position.Y)
			startPos = fabCenter
		end
	end)
	track(UIS.InputChanged:Connect(function(i)
		if not down then return end
		if i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch then
			local d = Vector2.new(i.Position.X, i.Position.Y) - startPtr
			if moved or d.Magnitude > 6 then
				moved = true
				fabCenter = startPos + d
				layoutFab()
			end
		end
	end))
	track(UIS.InputEnded:Connect(function(i)
		if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then down = false end
	end))
	fab.MouseEnter:Connect(function() tween(fab, 0.15, { Size = UDim2.fromOffset(44, 44) }) end)
	fab.MouseLeave:Connect(function() tween(fab, 0.2, { Size = UDim2.fromOffset(40, 40) }) end)
	fab.MouseButton1Click:Connect(function()
		if moved then return end
		setOpen(not isOpen)
	end)
end
track(UIS.InputBegan:Connect(function(i, gp)
	if gp or UIS:GetFocusedTextBox() then return end
	if i.KeyCode == Enum.KeyCode.RightShift then setOpen(not isOpen) end
end))

--==================================================================================================
-- ESP ENGINE
--==================================================================================================
local ESP = { players = {}, fruits = {}, chests = {}, berries = {}, islands = {} }
local function dropEsp(ent, inst)
	local e = ent[inst]
	if not e then return end
	pcall(function() e.gui:Destroy() end)
	if e.hl then pcall(function() e.hl:Destroy() end) end
	ent[inst] = nil
end
local function islandSet()
	local out = {}
	local f = Workspace:FindFirstChild(GameData.IslandsFolder)
	if f then
		for _, c in ipairs(f:GetChildren()) do
			if c:IsA("Model") or c:IsA("BasePart") then out[c] = true end
		end
	end
	return out
end
local ESPCats = {
	{
		name = "players", key = "ESPPlayers", color = Color3.fromRGB(255, 90, 90), cap = 40,
		get = function()
			local t = {}
			for _, p in ipairs(Players:GetPlayers()) do
				if p ~= LocalPlayer and p.Character and p.Character:FindFirstChildOfClass("Humanoid") then t[p.Character] = true end
			end
			return t
		end,
		text = function(inst, d)
			local p = Players:GetPlayerFromCharacter(inst)
			local h = inst:FindFirstChildOfClass("Humanoid")
			local hp = h and ("%d/%d HP"):format(math.floor(h.Health), math.floor(h.MaxHealth)) or "?"
			return ("%s\n%s  %dm"):format(p and p.Name or inst.Name, hp, math.floor(d))
		end,
	},
	{ name = "fruits", key = "ESPFruits", color = Color3.fromRGB(255, 170, 60), cap = 40, hl = true, get = liveFruits },
	{ name = "chests", key = "ESPChests", color = Color3.fromRGB(255, 225, 90), cap = 60, get = function() return (chestSet()) end },
	{ name = "berries", key = "ESPBerries", color = Color3.fromRGB(255, 120, 200), cap = 60, get = liveBerries },
	{ name = "islands", key = "ESPIslands", color = Color3.fromRGB(90, 200, 255), cap = 60, get = islandSet },
}
loop(0.25, function()
	local cam = Workspace.CurrentCamera
	local cpos = cam and cam.CFrame.Position
	local maxD = S.ESPUnlimited and math.huge or S.ESPMaxDistance
	for _, cat in ipairs(ESPCats) do
		local ent = ESP[cat.name]
		local picked = {}
		if S[cat.key] and cpos then
			local list = {}
			for inst in pairs(cat.get()) do
				local a = adorneeOf(inst)
				if a and a.Parent then
					local d = (a.Position - cpos).Magnitude
					if d <= maxD then list[#list + 1] = { inst = inst, a = a, d = d } end
				end
			end
			table.sort(list, function(x, y) return x.d < y.d end)
			for i = 1, math.min(#list, cat.cap) do picked[list[i].inst] = list[i] end
		end
		for inst, e in pairs(ent) do
			local item = picked[inst]
			if not item or e.adornee ~= item.a then dropEsp(ent, inst) end
		end
		for inst, item in pairs(picked) do
			local e = ent[inst]
			if not e then
				local bb = new("BillboardGui", {
					AlwaysOnTop = true, Size = UDim2.fromOffset(200, 40), StudsOffset = Vector3.new(0, 3, 0),
					ResetOnSpawn = false, LightInfluence = 0, Adornee = item.a,
				}, espFolder)
				pcall(function() bb.MaxDistance = math.huge end)
				local label = new("TextLabel", {
					Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 14,
					TextColor3 = cat.color, TextStrokeTransparency = 0.2, TextStrokeColor3 = Color3.new(0, 0, 0), TextWrapped = true,
				}, bb)
				local hl
				if cat.hl then
					hl = new("Highlight", {
						Adornee = inst:IsA("Model") and inst or item.a, FillColor = cat.color, OutlineColor = Color3.new(1, 1, 1),
						FillTransparency = 0.4, DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
					}, espFolder)
				end
				e = { gui = bb, label = label, adornee = item.a, hl = hl }
				ent[inst] = e
			end
			e.label.Text = cat.text and cat.text(inst, item.d) or ("%s\n%dm"):format(inst.Name, math.floor(item.d))
		end
	end
end)
onCleanup(function() for _, ent in pairs(ESP) do for inst in pairs(ent) do dropEsp(ent, inst) end end end)

--==================================================================================================
-- TABS
--==================================================================================================
do
	local T = addTab("Chest Farm")
	T.section("Chest farm")
	T.toggle("Chest farm (tween to chests)", "ChestFarm")
	T.toggle("Sweep islands to load far chests", "ChestSweep")
	T.toggle("Server hop when no chests", "ChestHop")
	T.slider("Tween speed (studs/s, uncalibrated)", "TweenSpeed", 50, 300, 10)
	T.input("Chest name pattern (fallback)", "ChestPattern", "^Chest%d*$")
	T.label("Real chests are taken from the game's chest tag when one exists (collected and decorative chests are skipped); otherwise chests are matched by the name pattern above. A chest that stays after 3 touches is skipped for 60 s, and twice in a row means skipped for good. Check Misc > Verify chest / fruit detection to see which mode is active.")
end

do
	local T = addTab("Fruit")
	T.section("Collect")
	T.toggle("Fruit farm (tween to fruits and pick up)", "FruitCollect")
	T.button("Tween to nearest fruit now", function()
		local f = nearestFromSet(usableFruits())
		if not f then notify("No fruit on the map right now.", "bad") return end
		task.spawn(function()
			collecting += 1
			local ok, err = pcall(collectFruit, f, function() return not Unloaded end)
			collecting -= 1
			if not ok then warnOnce(err) end
		end)
	end)
	T.section("Notify")
	T.toggle("Fruit spawn notification", "FruitNotify")
	T.input("Never treat as fruit (names, comma)", "FruitExclude", "dealer,gacha,seller,shop")
	T.toggle("Also accept fruit-named models (can pick statues)", "FruitModels")
	T.section("Fruit hop")
	T.toggle("Hop servers until a fruit is found, collect it, hop again", "FruitHop")
	T.slider("Wait after joining before deciding (s)", "FruitScanWait", 3, 40, 1)
	T.label("Roblox does not tell you which servers hold a fruit, so this joins a server, waits, collects any fruit it finds, then hops to a server it has not visited recently. For it to continue after each hop, auto execute must work (Misc). You must be past team select.")
end

do
	local T = addTab("ESP")
	T.toggle("Player ESP", "ESPPlayers")
	T.toggle("Fruit ESP (label + highlight)", "ESPFruits")
	T.toggle("Chest ESP", "ESPChests")
	T.toggle("Berry ESP", "ESPBerries")
	T.toggle("Island ESP", "ESPIslands")
	T.toggle("Unlimited distance", "ESPUnlimited")
	T.slider("Max distance when limited (studs)", "ESPMaxDistance", 500, 50000, 500)
	T.label("Labels have no distance cutoff by default, so range is limited only by what the server has loaded on your client. Each category shows its nearest 40 to 60 objects.")
end

do
	local T = addTab("Misc")
	T.section("Session")
	T.toggle("Anti-AFK", "AntiAFK")
	T.toggle("Auto rejoin on disconnect", "AutoRejoin")
	T.toggle("Leave when an admin joins", "AntiStaff")
	T.input("Extra admin user IDs (comma)", "StaffUserIds", "numeric ids")
	T.section("Auto execute")
	T.toggle("Auto execute after teleport / hop / leave", "AutoExec")
	T.input("Script file in executor workspace", "ScriptFile", "BFHub.lua")
	T.input("Or loader source (overrides the file)", "ReloadSource", 'loadstring(game:HttpGet("..."))()')
	T.button("Queue auto execute now (test)", function()
		local ok, err = queueReload()
		notify(ok and "Auto execute queued for the next teleport." or ("Not queued: " .. tostring(err)), ok and "good" or "bad")
	end)
	T.label("Save this script as BFHub.lua in your executor's workspace folder (or paste a loader above) and it re-runs itself after every hop, leave and rejoin.")
	T.section("Server")
	T.slider("Hop: min players", "HopMin", 0, 30, 1)
	T.slider("Hop: max players", "HopMax", 1, 30, 1)
	T.button("Server hop now", function()
		notify("Searching for a server...")
		task.spawn(function()
			local ok, msg = hop()
			if not ok then notify("Server hop: " .. tostring(msg), "bad") end
		end)
	end)
	T.section("Performance")
	T.button("Apply FPS boost (one way)", applyFPSBoost)
	T.toggle("White screen (3D rendering off)", "WhiteScreen")
	T.section("Webhook")
	T.input("Discord webhook URL", "WebhookUrl", "https://discord.com/api/webhooks/...")
	T.toggle("Send event reports", "WebhookEvents")
	T.button("Send test message", function() webhook("BFHub test from " .. LocalPlayer.Name) notify("Test sent (if URL and request() are available).") end)
	T.section("Config")
	T.toggle("Auto save every 30 s", "AutoSave")
	T.button("Save config", function()
		local ok, err = saveConfig()
		notify(ok and "Config saved." or ("Save failed: " .. tostring(err)), ok and "good" or "bad")
	end)
	T.button("Load config", function()
		local ok, err = loadConfig()
		for k, f in pairs(UI.bind) do pcall(f, S[k]) end
		notify(ok and "Config loaded." or ("Load failed: " .. tostring(err)), ok and "good" or "bad")
	end)
	T.button("Reset to defaults", function()
		for k, v in pairs(DEFAULTS) do S[k] = v end
		for k, f in pairs(UI.bind) do pcall(f, S[k]) end
		notify("Defaults restored (not saved yet).")
	end)
	T.button("Unload hub", function() unload() end)
	loop(30, function() if S.AutoSave then saveConfig() end end)

	T.section("Diagnostics")
	local out = T.label("Run a check. Output also goes to the F9 console and the clipboard when available.")
	local function emit(lines)
		local text = table.concat(lines, "\n")
		out.Text = text
		print("[BFHub diagnostics]\n" .. text)
		if Caps.clipboard then pcall(setclipboard, text) end
	end
	local function cnt(set) local n = 0 for _ in pairs(set) do n += 1 end return n end
	T.button("Executor capability report", function()
		local l = { "Executor capabilities (detected, not assumed):" }
		for _, k in ipairs({ "gethui", "firetouch", "prompt", "files", "folders", "queue", "clipboard" }) do
			l[#l + 1] = ("  %s = %s"):format(k, tostring(Caps[k]))
		end
		l[#l + 1] = "  request = " .. tostring(Caps.request ~= nil)
		local src = reloadSource()
		l[#l + 1] = "  auto execute source = " .. (src and "found" or "NONE (set a loader or save BFHub.lua in the workspace folder)")
		l[#l + 1] = "PlaceId " .. tostring(game.PlaceId) .. "  JobId " .. tostring(game.JobId)
		emit(l)
	end)
	T.button("Verify chest / fruit detection", function()
		local f = Workspace:FindFirstChild(GameData.IslandsFolder)
		local cs, mode = chestSet()
		local tagged = 0
		pcall(function() tagged = #CollectionService:GetTagged(GameData.ChestTag) end)
		local l = {
			"StreamingEnabled = " .. tostring(Workspace.StreamingEnabled),
			("IslandsFolder '%s' -> %s"):format(GameData.IslandsFolder, f and ("found, " .. #f:GetChildren() .. " children") or "NOT FOUND"),
			("Chests: mode = %s, usable = %d, tag '%s' count = %d, broad name matches = %d"):format(mode, cnt(cs), GameData.ChestTag, tagged, cnt(Chests)),
			("Fruit tracker scan finished = %s, live fruits = %d"):format(tostring(FruitInfo.ready), cnt(liveFruits())),
			("Berries ('%s') = %d"):format(GameData.BerryMatch, cnt(liveBerries())),
			"Visited servers remembered = " .. cnt((function() local t = {} for s in tostring(S.VisitedJobs):gmatch("[^,]+") do t[s] = true end return t end)()),
		}
		for i in pairs(liveFruits()) do l[#l + 1] = "  fruit: " .. i:GetFullName() .. " : " .. i.ClassName end
		emit(l)
	end)
	T.button("Find fruit candidates (loose Tools / fruit-named models)", function()
		local l = { "StreamingEnabled = " .. tostring(Workspace.StreamingEnabled), "Candidates (path : class : tracked : accepted):" }
		local n = 0
		for _, d in ipairs(Workspace:GetDescendants()) do
			if (d:IsA("Tool") or (d:IsA("Model") and nameHas(d, GameData.FruitMatch))) and not isHeld(d) then
				n += 1
				if n <= 50 then l[#l + 1] = ("  %s : %s : %s : %s"):format(d:GetFullName(), d.ClassName, tostring(Fruits[d] == true), tostring(fruitAllowed(d))) end
			end
		end
		l[#l + 1] = ("  total %d"):format(n)
		emit(l)
	end)
	T.button("Chest names seen (grouped)", function()
		local groups, order = {}, {}
		for c in pairs(Chests) do
			local key = ("%s  (in %s)"):format(c.Name, c.Parent and c.Parent.Name or "?")
			if not groups[key] then groups[key] = 0 order[#order + 1] = key end
			groups[key] += 1
		end
		table.sort(order)
		local l = { "StreamingEnabled = " .. tostring(Workspace.StreamingEnabled), "Chest-like names (count): pattern '" .. S.ChestPattern .. "'" }
		for _, k in ipairs(order) do l[#l + 1] = ("  %d x %s"):format(groups[k], k) end
		local cs, mode = chestSet()
		l[#l + 1] = ("Currently used: mode %s, %d chest(s)"):format(mode, cnt(cs))
		emit(l)
	end)
end

--==================================================================================================
-- KITSUNE / MIRAGE / BERRY / BOAT MODULE
--==================================================================================================
do
	GameData.Boats = {
		Folder = "Boats",
		SeatClass = "VehicleSeat",
		PickupRange = 300,
		DealerPos = nil,
		Names = {},
		BuyCall = nil,
	}
	GameData.Kitsune = {
		ShrineCall = nil,
	}
	GameData.SeaOrigin = nil

	local NewDefaults = {
		BerryCollect = false, BerryMaxDistance = 1500,
		KitsuneFind = false, KitsuneEmber = false, KitsuneShrine = false,
		MirageFind = false, MoonLock = false, MirageGear = false,
		BoatAutoBuy = true, BoatName = "", BoatTweenSpeed = 80,
		SeaSearchStep = 1500, SeaSearchMax = 12000,
		IslandApproachDist = 400,
		MatchKitsuneIsland = "kitsune", MatchMirageIsland = "mirage",
		MatchEmber = "azure ember", MatchShrine = "shrine", MatchGear = "blue gear",
		ScanText = "",
	}
	for k, v in pairs(NewDefaults) do
		DEFAULTS[k] = v
		if S[k] == nil then S[k] = v end
	end

	local function weak() return setmetatable({}, { __mode = "k" }) end

	local function throttled(fn, interval)
		local last, val = -math.huge, nil
		return function()
			local t = os.clock()
			if t - last >= interval then
				last = t
				val = fn()
			end
			return val
		end
	end

	local function spiralPoints(origin, step, maxR)
		local pts, x, z = {}, 0, 0
		local dirs = { { 1, 0 }, { 0, 1 }, { -1, 0 }, { 0, -1 } }
		local d, leg = 1, 1
		step = math.max(step, 100)
		while math.max(math.abs(x), math.abs(z)) <= maxR and #pts < 400 do
			for _ = 1, 2 do
				local dir = dirs[d]
				x += dir[1] * step * leg
				z += dir[2] * step * leg
				pts[#pts + 1] = Vector3.new(origin.X + x, origin.Y, origin.Z + z)
				d = d % 4 + 1
			end
			leg += 1
		end
		return pts
	end

	local KindOrder = { "Ember", "Shrine", "Gear", "KitsuneIsland", "MirageIsland" }
	local KindKey = {
		Ember = "MatchEmber", Shrine = "MatchShrine", Gear = "MatchGear",
		KitsuneIsland = "MatchKitsuneIsland", MirageIsland = "MatchMirageIsland",
	}
	local function kindOf(i)
		if not (i:IsA("Model") or i:IsA("BasePart") or i:IsA("Tool")) then return nil end
		local n = i.Name:lower()
		for _, k in ipairs(KindOrder) do
			local needle = tostring(S[KindKey[k]] or ""):lower()
			if needle ~= "" and n:find(needle, 1, true) then return k end
		end
		return nil
	end
	local Interest, InterestInfo = makeTracker(function(i)
		local k = kindOf(i)
		if not k then return false end
		if i:IsA("Model") and i:FindFirstChildOfClass("Humanoid") then return false end
		local p = i.Parent
		while p and p ~= Workspace do
			if kindOf(p) == k then return false end
			p = p.Parent
		end
		return true
	end)
	local function liveKind(kind)
		local out = {}
		for i in pairs(Interest) do
			if i.Parent and kindOf(i) == kind and i:IsDescendantOf(Workspace) and not isHeld(i) and adorneeOf(i) then
				out[i] = true
			end
		end
		return out
	end

	local Boat = { seat = nil }
	local function seatNow() local h = getHum() return h and h.SeatPart end
	local function isBoatSeat(s)
		if not (s and s.Parent) then return false end
		local ok, r = pcall(s.IsA, s, GameData.Boats.SeatClass)
		return ok and r == true
	end
	local function leaveSeat()
		local h = getHum()
		if not (h and h.SeatPart) then return true end
		local t0 = os.clock()
		while h.SeatPart and os.clock() - t0 < 2.5 and not Unloaded do
			h.Jump = true
			task.wait(0.1)
		end
		return h.SeatPart == nil
	end
	local function boardSeat(seat)
		local t0 = os.clock()
		while os.clock() - t0 < 12 and not Unloaded do
			local h = getHum()
			if not h or not seat.Parent then return false end
			if h.SeatPart == seat then return true end
			if seat.Occupant ~= nil and seat.Occupant ~= h then return false end
			tweenTo(CFrame.new(seat.Position + Vector3.new(0, 2, 0)), S.TweenSpeed, function() return not seat.Parent end)
			task.wait(0.5)
		end
		local h = getHum()
		return h ~= nil and h.SeatPart == seat
	end
	local function boatRoot() return Workspace:FindFirstChild(GameData.Boats.Folder) or Workspace end
	local function seatsNow()
		local out = {}
		for _, d in ipairs(boatRoot():GetDescendants()) do
			if isBoatSeat(d) then out[d] = true end
		end
		return out
	end

	local lastBuy = 0
	local function buyBoat()
		local call = GameData.Boats.BuyCall
		if not call then
			warnOnce("Auto buy boat: GameData.Boats.BuyCall is UNSET. Buy and sit in a boat yourself, or fill it in.")
			return nil
		end
		if S.BoatName == "" then
			warnOnce("Auto buy boat: no boat selected (Kitsune / Mirage tab > Boat).")
			return nil
		end
		if os.clock() - lastBuy < 20 then return nil end
		lastBuy = os.clock()
		local dealer = GameData.Boats.DealerPos
		if typeof(dealer) == "Vector3" then
			local hrp = getHRP()
			if hrp and (hrp.Position - dealer).Magnitude > 20 then
				leaveSeat()
				tweenTo(CFrame.new(dealer), S.TweenSpeed, function() return not (S.KitsuneFind or S.MirageFind) end)
			end
		end
		local before = seatsNow()
		local ok, res = invokeCall(call, { ["{BOAT}"] = S.BoatName })
		if not ok then
			notify("Boat buy call failed: " .. tostring(res), "bad")
			return nil
		end
		for _ = 1, 8 do
			task.wait(1.5)
			local hrp = getHRP()
			local best, bd
			for s in pairs(seatsNow()) do
				if not before[s] then
					local d = hrp and (s.Position - hrp.Position).Magnitude or 0
					if not bd or d < bd then best, bd = s, d end
				end
			end
			if best then return best end
		end
		notify("Buy call returned (" .. tostring(res) .. ") but no new boat seat appeared. Check Boats.Folder / SeatClass.", "bad")
		return nil
	end

	local function ensureBoat()
		local s = seatNow()
		if isBoatSeat(s) then Boat.seat = s return s end
		local last = Boat.seat
		if last and last.Parent and last:IsDescendantOf(Workspace) and last.Occupant == nil and boardSeat(last) then
			return last
		end
		local target
		if S.BoatAutoBuy then target = buyBoat() end
		if not target then
			local hrp = getHRP()
			local bd
			for cand in pairs(seatsNow()) do
				if cand.Occupant == nil and hrp then
					local d = (cand.Position - hrp.Position).Magnitude
					if d <= GameData.Boats.PickupRange and (not bd or d < bd) then target, bd = cand, d end
				end
			end
		end
		if target and boardSeat(target) then
			Boat.seat = target
			return target
		end
		return nil
	end

	local function sailTo(seat, target, abort)
		local from = seat.Position
		local goalPos = Vector3.new(target.X, from.Y, target.Z)
		local dist = (goalPos - from).Magnitude
		if dist < 5 then return true end
		local goal = CFrame.new(goalPos) * seat.CFrame.Rotation
		local tw = TweenService:Create(seat, TweenInfo.new(dist / math.max(S.BoatTweenSpeed, 1), Enum.EasingStyle.Linear), { CFrame = goal })
		tw:Play()
		local ok = true
		while tw.PlaybackState == Enum.PlaybackState.Playing do
			local h = getHum()
			if Unloaded or not seat.Parent or not h or h.SeatPart ~= seat or (abort and abort()) then
				ok = false
				tw:Cancel()
				break
			end
			seat.AssemblyLinearVelocity = Vector3.zero
			task.wait()
		end
		return ok
	end

	local Search = { kind = nil, points = nil, idx = 1 }
	local function searchLeg(kind)
		local seat = ensureBoat()
		if not seat then
			warnOnce("Sea search needs a boat: none seated, none bought, none nearby.")
			return
		end
		if Search.kind ~= kind or not Search.points then
			local origin = typeof(GameData.SeaOrigin) == "Vector3" and GameData.SeaOrigin or seat.Position
			Search = { kind = kind, points = spiralPoints(origin, S.SeaSearchStep, S.SeaSearchMax), idx = 1 }
		end
		local pt = Search.points[Search.idx]
		if not pt then
			notify(kind .. " not found within the search radius. Restarting the search.", "bad")
			Search.points = nil
			return
		end
		local found = throttled(function() return next(liveKind(kind)) ~= nil end, 0.25)
		if sailTo(seat, pt, found) then Search.idx += 1 end
	end

	local announced, approached = weak(), weak()
	local function islandDuty(kind, label)
		local isl = nearestFromSet(liveKind(kind))
		if not isl then return false end
		if not announced[isl] then
			announced[isl] = true
			report(label .. " found: " .. isl:GetFullName(), "good")
		end
		if approached[isl] then return false end
		local seat = seatNow()
		local p = posOf(isl)
		if not (p and isBoatSeat(seat)) then return false end
		approached[isl] = true
		sailTo(seat, p, function()
			local s = seat.Position
			return (Vector3.new(p.X, s.Y, p.Z) - s).Magnitude <= S.IslandApproachDist
		end)
		return true
	end

	local Tries = { Ember = weak(), Gear = weak(), Berry = weak() }
	local function collectNearest(set, tries, active, maxDist)
		local hrp = getHRP()
		if not hrp then return false end
		local now = os.clock()
		local best, bd
		for i in pairs(set) do
			local st = tries[i]
			if not (st and st.ignoreUntil > now) then
				local p = posOf(i)
				if p then
					local d = (p - hrp.Position).Magnitude
					if (not maxDist or d <= maxDist) and (not bd or d < bd) then best, bd = i, d end
				end
			end
		end
		if not best then return false end
		if not leaveSeat() then return false end
		if collectFruit(best, active) then return true end
		local st = tries[best] or { n = 0, ignoreUntil = 0 }
		st.n += 1
		if best.Parent and st.n >= 3 then
			st.n = 0
			st.ignoreUntil = os.clock() + 60
		end
		tries[best] = st
		return true
	end

	local shrineTries = weak()
	local function doShrine()
		local now, usable = os.clock(), {}
		for s in pairs(liveKind("Shrine")) do
			local st = shrineTries[s]
			if not (st and st.ignoreUntil > now) then usable[s] = true end
		end
		local s = nearestFromSet(usable)
		local p = s and posOf(s)
		if not p or not leaveSeat() then return false end
		if not (Caps.prompt or Caps.firetouch) then warnOnce("Shrine: executor has neither fireproximityprompt nor firetouchinterest.") end
		tweenTo(CFrame.new(p + Vector3.new(0, 3, 0)), S.TweenSpeed, function() return not S.KitsuneShrine or not s.Parent end)
		for _, part in ipairs(partsOf(s)) do touch(part) end
		firePrompts(s)
		local call = GameData.Kitsune.ShrineCall
		if call then
			local ok, err = invokeCall(call)
			if not ok then warnOnce("Shrine call failed: " .. tostring(err)) end
		end
		local st = shrineTries[s] or { n = 0, ignoreUntil = 0 }
		st.n += 1
		st.ignoreUntil = st.n >= 3 and math.huge or (now + 45)
		shrineTries[s] = st
		report(("Kitsune shrine: interaction sent (%d/3). The script cannot verify that it started."):format(st.n), "good")
		return true
	end

	loop(0.5, function()
		if not (S.BerryCollect or S.KitsuneFind or S.KitsuneEmber or S.KitsuneShrine or S.MirageFind or S.MirageGear) then return end
		local hrp, hum = getHRP(), getHum()
		if not hrp or not hum or hum.Health <= 0 then return end
		if not InterestInfo.ready then return end

		if S.KitsuneEmber and collectNearest(liveKind("Ember"), Tries.Ember, function() return S.KitsuneEmber end) then return end
		if S.KitsuneShrine and doShrine() then return end
		if S.MirageGear and collectNearest(liveKind("Gear"), Tries.Gear, function() return S.MirageGear end) then return end
		if S.BerryCollect and collectNearest(liveBerries(), Tries.Berry, function() return S.BerryCollect end, S.BerryMaxDistance) then return end

		if S.KitsuneFind and islandDuty("KitsuneIsland", "Kitsune Island") then return end
		if S.MirageFind and islandDuty("MirageIsland", "Mirage Island") then return end

		if S.KitsuneFind and next(liveKind("KitsuneIsland")) == nil then searchLeg("KitsuneIsland") return end
		if S.MirageFind and next(liveKind("MirageIsland")) == nil then searchLeg("MirageIsland") return end
	end)

	local MOON_BIND = "BFHubMoonLock"
	local function setMoonLock(on)
		pcall(function() RunService:UnbindFromRenderStep(MOON_BIND) end)
		if not on then return end
		RunService:BindToRenderStep(MOON_BIND, Enum.RenderPriority.Camera.Value + 1, function()
			local cam = Workspace.CurrentCamera
			if not cam then return end
			local ok, dir = pcall(Lighting.GetMoonDirection, Lighting)
			if not ok or typeof(dir) ~= "Vector3" or dir.Magnitude < 0.5 or dir.Y < -0.05 then return end
			local pos = cam.CFrame.Position
			cam.CFrame = CFrame.lookAt(pos, pos + dir.Unit * 1000)
		end)
	end
	local moonOn = false
	loop(0.5, function()
		if S.MoonLock ~= moonOn then
			moonOn = S.MoonLock
			setMoonLock(moonOn)
		end
	end)
	onCleanup(function() pcall(function() RunService:UnbindFromRenderStep(MOON_BIND) end) end)

	local T = addTab("Kitsune / Mirage")
	T.section("Berries")
	T.toggle("Auto collect berries", "BerryCollect")
	T.slider("Berry max distance (studs)", "BerryMaxDistance", 200, 10000, 100)
	T.section("Kitsune")
	T.toggle("Auto find Kitsune Island (sails, buys a boat if needed)", "KitsuneFind")
	T.toggle("Auto collect Azure Ember", "KitsuneEmber")
	T.toggle("Auto start Kitsune shrine (when no ember is left)", "KitsuneShrine")
	T.section("Mirage")
	T.toggle("Auto find Mirage Island (sails, buys a boat if needed)", "MirageFind")
	T.toggle("Lock camera on moon", "MoonLock")
	T.toggle("Auto collect blue gear", "MirageGear")
	T.section("Boat")
	T.toggle("Auto buy boat when none is available", "BoatAutoBuy")
	if #GameData.Boats.Names > 0 then
		T.dropdown("Boat to buy", "BoatName", function() return GameData.Boats.Names end)
	else
		T.input("Boat to buy (name sent to the buy call)", "BoatName", "exact boat name")
	end
	T.slider("Boat tween speed (studs/s, uncalibrated)", "BoatTweenSpeed", 20, 500, 10)
	T.slider("Search lane spacing (studs, uncalibrated)", "SeaSearchStep", 300, 5000, 100)
	T.slider("Search radius (studs, uncalibrated)", "SeaSearchMax", 3000, 40000, 1000)
	T.slider("Stop this far from a found island (studs)", "IslandApproachDist", 100, 2000, 50)
	T.section("Name matches (ASSUMED; reload the hub after changing)")
	T.input("Kitsune island name contains", "MatchKitsuneIsland", "kitsune")
	T.input("Mirage island name contains", "MatchMirageIsland", "mirage")
	T.input("Azure Ember name contains", "MatchEmber", "azure ember")
	T.input("Shrine name contains", "MatchShrine", "shrine")
	T.input("Blue gear name contains", "MatchGear", "blue gear")
	T.label("Only one automation should run at a time: do not combine these with Chest farm or Fruit farm, they all move your character.")

	T.section("Diagnostics")
	local out = T.label("Run a check. Output also goes to the F9 console and the clipboard when available.")
	local function emit(lines)
		local text = table.concat(lines, "\n")
		out.Text = text
		print("[BFHub kitsune/mirage]\n" .. text)
		if Caps.clipboard then pcall(setclipboard, text) end
	end
	T.button("Detection report", function()
		local l = {
			"StreamingEnabled = " .. tostring(Workspace.StreamingEnabled),
			"Initial scan finished = " .. tostring(InterestInfo.ready),
			("Berries ('%s') live = %d"):format(GameData.BerryMatch, (function() local n = 0 for _ in pairs(liveBerries()) do n += 1 end return n end)()),
		}
		for _, k in ipairs(KindOrder) do
			local n, paths = 0, {}
			for i in pairs(liveKind(k)) do
				n += 1
				if n <= 5 then paths[#paths + 1] = "    " .. i:GetFullName() .. " : " .. i.ClassName end
			end
			l[#l + 1] = ("%s ('%s') live = %d"):format(k, tostring(S[KindKey[k]]), n)
			for _, p in ipairs(paths) do l[#l + 1] = p end
		end
		emit(l)
	end)
	T.button("Boat check", function()
		local seat = seatNow()
		local folder = Workspace:FindFirstChild(GameData.Boats.Folder)
		local n = 0
		for _ in pairs(seatsNow()) do n += 1 end
		emit({
			("Boats folder '%s' = %s (falls back to all of Workspace when missing)"):format(GameData.Boats.Folder, folder and "found" or "NOT FOUND"),
			("Seat class '%s': %d seat(s) found"):format(GameData.Boats.SeatClass, n),
			"Currently seated = " .. (seat and (seat:GetFullName() .. " : " .. seat.ClassName) or "no"),
			"BuyCall = " .. (GameData.Boats.BuyCall and "set" or "UNSET (auto buy cannot run)"),
			"Selected boat = '" .. S.BoatName .. "'",
			"DealerPos = " .. (typeof(GameData.Boats.DealerPos) == "Vector3" and "set" or "UNSET"),
		})
	end)
	T.input("Scan Workspace for names containing", "ScanText", "any text")
	T.button("Run name scan", function()
		local needle = S.ScanText:lower()
		if needle == "" then emit({ "Type something to scan for first." }) return end
		local l, n = { "Workspace names containing '" .. S.ScanText .. "' (path : class):" }, 0
		for _, d in ipairs(Workspace:GetDescendants()) do
			if d.Name:lower():find(needle, 1, true) then
				n += 1
				if n <= 40 then l[#l + 1] = "  " .. d:GetFullName() .. " : " .. d.ClassName end
			end
		end
		l[#l + 1] = ("  total %d"):format(n)
		emit(l)
	end)
	T.button("Restart sea search", function()
		Search = { kind = nil, points = nil, idx = 1 }
		notify("Sea search will restart from the current boat position.")
	end)
end

--==================================================================================================
-- START
--==================================================================================================
local loaded, why = loadConfig()
markVisited(game.JobId)
for k, f in pairs(UI.bind) do pcall(f, S[k]) end
selectTab("Chest Farm")
setOpen(true)
for _, p in ipairs(Players:GetPlayers()) do task.spawn(checkStaff, p) end

if not LocalPlayer.Character then
	LocalPlayer.CharacterAdded:Wait()
end

local activeModes = {}
for _, flag in ipairs({
	"ChestFarm", "FruitCollect", "FruitHop", "BerryCollect",
	"KitsuneFind", "KitsuneEmber", "KitsuneShrine", "MirageFind", "MirageGear",
}) do
	if S[flag] then activeModes[#activeModes + 1] = flag end
end

if #activeModes > 0 then
	notify("BF Hub loaded. Active: " .. table.concat(activeModes, ", "), "good")
else
	notify(loaded and "BF Hub loaded with saved config." or "BF Hub loaded.", "good")
end

if not loaded and why and why ~= "no saved config" then warnOnce("config: " .. tostring(why)) end
if S.AutoExec then
	local qok, qerr = queueReload()
	if not qok and not reloadSource() then
		warnOnce("Auto execute has no source yet: save this script as '" .. S.ScriptFile .. "' in the executor workspace folder or set a loader (Misc).")
	elseif not qok then
		warnOnce("Queue warning: " .. tostring(qerr))
	end
end
