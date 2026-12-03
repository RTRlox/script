if not game:IsLoaded() then game.Loaded:Wait() end

--==================================================================================================
-- SELF-WRITE & TELEPORT QUEUE (для автоматического перезапуска после смены сервера)
--==================================================================================================
local SELF_SCRIPT_SOURCE = [==[
if not game:IsLoaded() then game.Loaded:Wait() end

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local Workspace = game:GetService("Workspace")
local LocalPlayer = Players.LocalPlayer

local genv = (type(getgenv) == "function" and getgenv()) or _G
if genv.FruitHub_Unload then pcall(genv.FruitHub_Unload) end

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
	genv.FruitHub_Unload = nil
end
genv.FruitHub_Unload = unload

local queueFn = (type(queue_on_teleport) == "function" and queue_on_teleport)
	or (type(syn) == "table" and type(syn.queue_on_teleport) == "function" and syn.queue_on_teleport)
	or (type(fluxus) == "table" and type(fluxus.queue_on_teleport) == "function" and fluxus.queue_on_teleport)
	or nil

local reqFn = (type(request) == "function" and request)
	or (type(http_request) == "function" and http_request)
	or (type(syn) == "table" and type(syn.request) == "function" and syn.request)
	or nil

local Caps = {
	gethui = type(gethui) == "function",
	firetouch = type(firetouchinterest) == "function",
	prompt = type(fireproximityprompt) == "function",
	files = type(writefile) == "function" and type(readfile) == "function" and type(isfile) == "function",
	folders = type(makefolder) == "function" and type(isfolder) == "function",
	queue = queueFn,
	request = reqFn,
}

local function warnOnce(msg)
	warn("[FruitHub] " .. tostring(msg))
end

local GameData = {
	FruitMatch = "fruit",
	Calls = { StoreFruit = nil },
}

local DEFAULTS = {
	FruitExclude = "dealer,gacha,seller,shop",
	FruitModels = false,
	FruitCollect = false,
	FruitNotify = true,
	ESPFruits = true,
	FruitHop = false,
	FruitScanWait = 10,
	TweenSpeed = 140,
	HopMin = 1,
	HopMax = 12,
	VisitedJobs = "",
	AutoExec = true,
	ScriptFile = "FruitHub.lua",
	ReloadSource = "",
}

local S = {}
for k, v in pairs(DEFAULTS) do S[k] = v end

local CONFIG_DIR, CONFIG_FILE = "FruitHub", "FruitHub/config.json"
local UI = { bind = {}, setStatus = nil }

local function saveConfig()
	if not Caps.files then return false end
	return pcall(function()
		if Caps.folders and not isfolder(CONFIG_DIR) then makefolder(CONFIG_DIR) end
		writefile(CONFIG_FILE, HttpService:JSONEncode(S))
	end)
end

local function loadConfig()
	if not Caps.files then return false end
	local ok, data = pcall(function()
		if not isfile(CONFIG_FILE) then return nil end
		return HttpService:JSONDecode(readfile(CONFIG_FILE))
	end)
	if not ok or type(data) ~= "table" then return false end
	for k, v in pairs(data) do
		if DEFAULTS[k] ~= nil and type(v) == type(DEFAULTS[k]) then
			S[k] = v
		end
	end
	return true
end

local function getHRP()
	local c = LocalPlayer.Character
	return c and c:FindFirstChild("HumanoidRootPart")
end
local function getHum()
	local c = LocalPlayer.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end
local function notify(text, kind)
	if UI.notify then UI.notify(text, kind) else print("[FruitHub] " .. tostring(text)) end
end
local function setStatus(text)
	if UI.setStatus then UI.setStatus(tostring(text)) end
end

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

local function nameHas(inst, needle)
	return inst.Name:lower():find(needle:lower(), 1, true) ~= nil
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
	if type(v) == "string" and subs and subs[v] ~= nil then return subs[v] end
	if type(v) == "table" and depth < 6 then
		local o = {}
		for k, x in pairs(v) do o[k] = substitute(x, subs, depth + 1) end
		return o
	end
	return v
end

local function invokeCall(call, subs)
	if type(call) ~= "table" or type(call.path) ~= "table" or not call.method then return false end
	local okSvc, obj = pcall(game.GetService, game, call.path[1])
	if not okSvc then return false end
	for i = 2, #call.path do
		obj = obj and obj:FindFirstChild(call.path[i])
	end
	if not obj then return false end
	local args = {}
	for i, a in ipairs(call.args or {}) do
		args[i] = substitute(a, subs)
	end
	if call.method == "InvokeServer" then
		return pcall(obj.InvokeServer, obj, table.unpack(args))
	end
	return pcall(obj.FireServer, obj, table.unpack(args))
end

local function httpGet(url)
	if Caps.request then
		local ok, r = pcall(Caps.request, { Url = url, Method = "GET" })
		if ok and r and r.Body then return r.Body end
	end
	local ok, body = pcall(function() return game:HttpGet(url) end)
	return ok and body or nil
end

local function report(msg, kind)
	notify(msg, kind)
end

local lastQueue = 0
local function ensureSavedScript()
	if not Caps.files or S.ScriptFile == "" then return false end
	local ok, exists = pcall(isfile, S.ScriptFile)
	if not ok or not exists then
		local src = genv.FruitHub_RawSource
		if type(src) == "string" and #src > 100 then
			pcall(writefile, S.ScriptFile, src)
			exists = true
		end
	end
	return exists == true
end

local function reloadSource()
	if S.ReloadSource ~= "" then return S.ReloadSource end
	if ensureSavedScript() then
		return ("loadstring(readfile(%q))()"):format(S.ScriptFile)
	end
	if type(genv.FruitHub_RawSource) == "string" and #genv.FruitHub_RawSource > 100 then
		return genv.FruitHub_RawSource
	end
	return nil
end

local function queueReload()
	if not S.AutoExec or not Caps.queue then return false end
	if os.clock() - lastQueue < 5 then return true end
	local src = reloadSource()
	if not src then return false end
	local ok = pcall(Caps.queue, src)
	if ok then lastQueue = os.clock() end
	return ok
end

track(LocalPlayer.OnTeleport:Connect(function()
	pcall(saveConfig)
	pcall(queueReload)
end))

local function tweenTo(cf, speed, abort)
	local hrp = getHRP()
	if not hrp then return false end
	local dist = (hrp.Position - cf.Position).Magnitude
	local tw = TweenService:Create(
		hrp,
		TweenInfo.new(math.max(dist / math.max(speed, 1), 0.03), Enum.EasingStyle.Linear),
		{ CFrame = cf }
	)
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
	return ok and hrp.Parent ~= nil
end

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
		return false, "no unvisited server found; visited list reset"
	end
	local id = cands[math.random(#cands)]
	markVisited(id)
	if S.FruitHop then S.FruitCollect = true end
	pcall(saveConfig)
	pcall(queueReload)
	TeleportService:TeleportToPlaceInstance(game.PlaceId, id, LocalPlayer)
	return true
end

local function hop()
	if hopBusy and os.clock() - hopStarted < 30 then return false, "hop already in progress" end
	hopBusy, hopStarted = true, os.clock()
	local ok, a, b = pcall(findAndJoin)
	if not ok then hopBusy = false return false, a end
	if not a then hopBusy = false return false, b end
	return true
end

track(TeleportService.TeleportInitFailed:Connect(function(player, result)
	if player ~= LocalPlayer then return end
	hopBusy = false
	notify("Teleport failed: " .. tostring(result), "bad")
end))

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
	setStatus("Collecting: " .. f.Name)
	local abort = function() return not active() or not f.Parent or isHeld(f) end
	if not tweenTo(CFrame.new(p + Vector3.new(0, 3, 0)), S.TweenSpeed, abort) then return false end
	local h = f:FindFirstChild("Handle") or adorneeOf(f)
	touch(h)
	for _, part in ipairs(partsOf(f)) do touch(part) end
	firePrompts(f)
	task.wait(0.6)
	return (not f.Parent) or isHeld(f)
end

loop(0.5, function()
	if S.FruitHop and not S.FruitCollect then
		S.FruitCollect = true
		if UI.bind.FruitCollect then UI.bind.FruitCollect(true) end
		pcall(saveConfig)
		notify("Fruit Hop enabled Auto Collect", "good")
	end
end)

loop(0.4, function()
	if not (S.FruitCollect or S.FruitHop) then return end
	local hrp, hum = getHRP(), getHum()
	if not hrp or not hum or hum.Health <= 0 then return end
	local f = nearestFromSet(usableFruits())
	if not f then
		setStatus(S.FruitHop and "Scanning for fruits..." or "Idle (Fruit Collect ON)")
		return
	end
	local name = f.Name
	collecting += 1
	local ok, err = pcall(function()
		local got = collectFruit(f, function() return S.FruitCollect or S.FruitHop end)
		if got then
			announcedFruit[f] = true
			notify("Collected: " .. name, "good")
			if GameData.Calls.StoreFruit then
				invokeCall(GameData.Calls.StoreFruit, { ["{FRUIT}"] = name })
			end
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
	setStatus("No fruit here -> Hopping...")
	notify("No fruit in this server, hopping.")
	local ok, msg = hop()
	if not ok then notify("Fruit hop: " .. tostring(msg), "bad") end
end)

local fruitEsp = {}
local function clearFruitEsp(inst)
	local e = fruitEsp[inst]
	if not e then return end
	pcall(function() e.gui:Destroy() end)
	if e.hl then pcall(function() e.hl:Destroy() end) end
	fruitEsp[inst] = nil
end

local function pickContainer()
	if Caps.gethui then
		local ok, h = pcall(gethui)
		if ok and typeof(h) == "Instance" then return h end
	end
	return LocalPlayer:WaitForChild("PlayerGui")
end

local guiParent = pickContainer()
local guiRoot = Instance.new("ScreenGui")
guiRoot.Name = "FruitHubUI_" .. HttpService:GenerateGUID(false):sub(1, 8)
guiRoot.ResetOnSpawn = false
guiRoot.IgnoreGuiInset = true
guiRoot.DisplayOrder = 999
guiRoot.Parent = guiParent
onCleanup(function() guiRoot:Destroy() end)

local espFolder = Instance.new("Folder")
espFolder.Name = "FruitESP"
espFolder.Parent = guiRoot

loop(0.25, function()
	local cam = Workspace.CurrentCamera
	local cpos = cam and cam.CFrame.Position
	local active = {}
	if S.ESPFruits and cpos then
		for inst in pairs(liveFruits()) do
			local a = adorneeOf(inst)
			if a and a.Parent then
				active[inst] = { a = a, d = (a.Position - cpos).Magnitude }
			end
		end
	end
	for inst, e in pairs(fruitEsp) do
		local item = active[inst]
		if not item or e.adornee ~= item.a then clearFruitEsp(inst) end
	end
	for inst, item in pairs(active) do
		local e = fruitEsp[inst]
		if not e then
			local bb = Instance.new("BillboardGui")
			bb.AlwaysOnTop = true
			bb.Size = UDim2.fromOffset(180, 36)
			bb.StudsOffset = Vector3.new(0, 3, 0)
			bb.ResetOnSpawn = false
			bb.Adornee = item.a
			bb.Parent = espFolder

			local lbl = Instance.new("TextLabel")
			lbl.Size = UDim2.fromScale(1, 1)
			lbl.BackgroundTransparency = 1
			lbl.Font = Enum.Font.GothamBold
			lbl.TextSize = 13
			lbl.TextColor3 = Color3.fromRGB(255, 180, 60)
			lbl.TextStrokeTransparency = 0.2
			lbl.Parent = bb

			local hl = Instance.new("Highlight")
			hl.Adornee = inst:IsA("Model") and inst or item.a
			hl.FillColor = Color3.fromRGB(255, 170, 60)
			hl.OutlineColor = Color3.new(1, 1, 1)
			hl.FillTransparency = 0.4
			hl.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			hl.Parent = espFolder

			e = { gui = bb, label = lbl, adornee = item.a, hl = hl }
			fruitEsp[inst] = e
		end
		e.label.Text = ("%s [%dm]"):format(inst.Name, math.floor(item.d))
	end
end)

onCleanup(function()
	for inst in pairs(fruitEsp) do clearFruitEsp(inst) end
end)

local function corner(o, r)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r or 8)
	c.Parent = o
	return c
end

local toggleBtn = Instance.new("TextButton")
toggleBtn.Size = UDim2.fromOffset(92, 32)
toggleBtn.Position = UDim2.new(0.5, -46, 0, 14)
toggleBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 48)
toggleBtn.TextColor3 = Color3.fromRGB(240, 240, 250)
toggleBtn.Font = Enum.Font.GothamBold
toggleBtn.TextSize = 12
toggleBtn.Text = "Fruit Menu"
toggleBtn.Parent = guiRoot
corner(toggleBtn, 8)

local panel = Instance.new("Frame")
panel.Size = UDim2.fromOffset(250, 275)
panel.Position = UDim2.new(0.5, -125, 0, 54)
panel.BackgroundColor3 = Color3.fromRGB(22, 22, 30)
panel.BorderSizePixel = 0
panel.Visible = true
panel.Parent = guiRoot
corner(panel, 10)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -16, 0, 28)
title.Position = UDim2.fromOffset(8, 4)
title.BackgroundTransparency = 1
title.Text = "Fruit Auto & Hop"
title.TextColor3 = Color3.fromRGB(255, 190, 80)
title.Font = Enum.Font.GothamBold
title.TextSize = 14
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = panel

local statusLbl = Instance.new("TextLabel")
statusLbl.Size = UDim2.new(1, -16, 0, 20)
statusLbl.Position = UDim2.fromOffset(8, 28)
statusLbl.BackgroundTransparency = 1
statusLbl.Text = "Status: Ready"
statusLbl.TextColor3 = Color3.fromRGB(165, 165, 185)
statusLbl.Font = Enum.Font.Gotham
statusLbl.TextSize = 11
statusLbl.TextXAlignment = Enum.TextXAlignment.Left
statusLbl.Parent = panel
UI.setStatus = function(t) statusLbl.Text = "Status: " .. t end

local list = Instance.new("Frame")
list.Size = UDim2.new(1, -16, 1, -56)
list.Position = UDim2.fromOffset(8, 52)
list.BackgroundTransparency = 1
list.Parent = panel

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 6)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = list

local order = 0
local function addToggle(labelText, key)
	order += 1
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 30)
	btn.LayoutOrder = order
	btn.Font = Enum.Font.GothamMedium
	btn.TextSize = 12
	btn.TextColor3 = Color3.fromRGB(245, 245, 255)
	btn.Parent = list
	corner(btn, 7)

	local function paint(v)
		btn.Text = ("%s: %s"):format(labelText, v and "ON" or "OFF")
		btn.BackgroundColor3 = v and Color3.fromRGB(55, 135, 85) or Color3.fromRGB(36, 36, 48)
	end

	UI.bind[key] = paint
	paint(S[key])

	btn.MouseButton1Click:Connect(function()
		S[key] = not S[key]
		if key == "FruitHop" and S.FruitHop then
			S.FruitCollect = true
			if UI.bind.FruitCollect then UI.bind.FruitCollect(true) end
		end
		paint(S[key])
		pcall(saveConfig)
	end)
end

local function addAction(labelText, fn)
	order += 1
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, 0, 0, 30)
	btn.LayoutOrder = order
	btn.BackgroundColor3 = Color3.fromRGB(48, 48, 66)
	btn.TextColor3 = Color3.fromRGB(245, 245, 255)
	btn.Font = Enum.Font.GothamMedium
	btn.TextSize = 12
	btn.Text = labelText
	btn.Parent = list
	corner(btn, 7)
	btn.MouseButton1Click:Connect(fn)
end

addToggle("Fruit Hop (Auto Collect)", "FruitHop")
addToggle("Auto Collect Fruit", "FruitCollect")
addToggle("Fruit Notify", "FruitNotify")
addToggle("Fruit ESP", "ESPFruits")

addAction("Hop Now", function()
	if S.FruitHop then
		S.FruitCollect = true
		if UI.bind.FruitCollect then UI.bind.FruitCollect(true) end
	end
	pcall(saveConfig)
	local ok, err = hop()
	if not ok then notify("Hop error: " .. tostring(err), "bad") end
end)

addAction("Save Config", function()
	local ok = saveConfig()
	notify(ok and "Config saved" or "Save failed", ok and "good" or "bad")
end)

toggleBtn.MouseButton1Click:Connect(function()
	panel.Visible = not panel.Visible
end)

local toastHolder = Instance.new("Frame")
toastHolder.Size = UDim2.fromOffset(250, 180)
toastHolder.Position = UDim2.new(1, -262, 0, 20)
toastHolder.BackgroundTransparency = 1
toastHolder.Parent = guiRoot

local toastLayout = Instance.new("UIListLayout")
toastLayout.Padding = UDim.new(0, 6)
toastLayout.VerticalAlignment = Enum.VerticalAlignment.Top
toastLayout.HorizontalAlignment = Enum.HorizontalAlignment.Right
toastLayout.Parent = toastHolder

function UI.notify(text, kind)
	if Unloaded then return end
	local f = Instance.new("Frame")
	f.Size = UDim2.fromOffset(240, 34)
	f.BackgroundColor3 = kind == "bad" and Color3.fromRGB(120, 35, 45)
		or kind == "good" and Color3.fromRGB(30, 95, 55)
		or Color3.fromRGB(35, 35, 50)
	f.BorderSizePixel = 0
	f.Parent = toastHolder
	corner(f, 7)

	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(1, -12, 1, 0)
	lbl.Position = UDim2.fromOffset(6, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = tostring(text)
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.Font = Enum.Font.GothamMedium
	lbl.TextSize = 11
	lbl.TextWrapped = true
	lbl.Parent = f

	task.delay(3.5, function()
		if f.Parent then f:Destroy() end
	end)
end

loadConfig()
markVisited(game.JobId)

if S.FruitHop then
	S.FruitCollect = true
end

for k, fn in pairs(UI.bind) do
	pcall(fn, S[k])
end

pcall(saveConfig)
pcall(queueReload)
notify("Fruit Hub ready" .. (S.FruitHop and " (Fruit Hop + Auto Collect ON)" or ""), "good")
]==]

local genv = (type(getgenv) == "function" and getgenv()) or _G
genv.FruitHub_RawSource = SELF_SCRIPT_SOURCE

if type(writefile) == "function" then
	pcall(writefile, "FruitHub.lua", SELF_SCRIPT_SOURCE)
end

local qFn = (type(queue_on_teleport) == "function" and queue_on_teleport)
	or (type(syn) == "table" and type(syn.queue_on_teleport) == "function" and syn.queue_on_teleport)
	or (type(fluxus) == "table" and type(fluxus.queue_on_teleport) == "function" and fluxus.queue_on_teleport)
	or nil

if qFn then
	if type(isfile) == "function" and type(readfile) == "function" then
		local ok, exists = pcall(isfile, "FruitHub.lua")
		if ok and exists then
			pcall(qFn, 'loadstring(readfile("FruitHub.lua"))()')
		else
			pcall(qFn, SELF_SCRIPT_SOURCE)
		end
	else
		pcall(qFn, SELF_SCRIPT_SOURCE)
	end
end

loadstring(SELF_SCRIPT_SOURCE)()
