local Players = game:GetService("Players")
local TS = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local lp = Players.LocalPlayer

repeat task.wait() until game:IsLoaded()

local STATE_FILE = "ff_state.json"
local VISITED_FILE = "ff_visited.json"
local CONFIG_FILE = "ff_config.json"
local SCRIPT_URL = "https://raw.githubusercontent.com/RTRlox/script/main/fruit.lua"

local config = {
	speed = 250,
	team = "Pirates",
	dropDuplicates = true,
	flyTimeout = 60,
	hopWait = 8,
	maxPages = 5
}

pcall(function()
	if isfile(CONFIG_FILE) then
		local decoded = HttpService:JSONDecode(readfile(CONFIG_FILE))
		if type(decoded) == "table" then
			if type(decoded.speed) == "number" and decoded.speed >= 20 then
				config.speed = decoded.speed
			end
			if decoded.team == "Pirates" or decoded.team == "Marines" then
				config.team = decoded.team
			end
			if type(decoded.dropDuplicates) == "boolean" then
				config.dropDuplicates = decoded.dropDuplicates
			end
			if type(decoded.flyTimeout) == "number" and decoded.flyTimeout >= 5 then
				config.flyTimeout = decoded.flyTimeout
			end
			if type(decoded.hopWait) == "number" and decoded.hopWait >= 2 then
				config.hopWait = decoded.hopWait
			end
			if type(decoded.maxPages) == "number" and decoded.maxPages >= 1 then
				config.maxPages = math.clamp(math.floor(decoded.maxPages), 1, 20)
			end
		end
	end
end)

local function saveConfig()
	pcall(function()
		writefile(CONFIG_FILE, HttpService:JSONEncode(config))
	end)
end

getgenv().FF_ON = true
pcall(function()
	if isfile(STATE_FILE) then
		local data = HttpService:JSONDecode(readfile(STATE_FILE))
		if type(data) == "table" and type(data.on) == "boolean" then
			getgenv().FF_ON = data.on
		end
	end
end)

local function saveState()
	pcall(function()
		writefile(STATE_FILE, HttpService:JSONEncode({ on = getgenv().FF_ON }))
	end)
end

-- GUI
local guiParent
pcall(function() guiParent = gethui and gethui() end)
if not guiParent then
	local ok = pcall(function() local _ = game:GetService("CoreGui").Name end)
	guiParent = ok and game:GetService("CoreGui") or lp:WaitForChild("PlayerGui")
end
pcall(function()
	local old = guiParent:FindFirstChild("FruitFinderGUI")
	if old then old:Destroy() end
end)

local gui = Instance.new("ScreenGui")
gui.Name = "FruitFinderGUI"
gui.ResetOnSpawn = false
gui.Parent = guiParent

local btn = Instance.new("TextButton")
btn.Size = UDim2.new(0, 170, 0, 36)
btn.Position = UDim2.new(0, 10, 0.35, 0)
btn.TextColor3 = Color3.new(1, 1, 1)
btn.Parent = gui

local cfgBtn = Instance.new("TextButton")
cfgBtn.Size = UDim2.new(0, 170, 0, 30)
cfgBtn.Position = UDim2.new(0, 10, 0.35, 40)
cfgBtn.BackgroundColor3 = Color3.fromRGB(45, 50, 65)
cfgBtn.TextColor3 = Color3.new(1, 1, 1)
cfgBtn.Text = "Настройки"
cfgBtn.Parent = gui

local status = Instance.new("TextLabel")
status.Size = UDim2.new(0, 170, 0, 24)
status.Position = UDim2.new(0, 10, 0.35, 74)
status.BackgroundTransparency = 0.35
status.BackgroundColor3 = Color3.new(0, 0, 0)
status.TextColor3 = Color3.new(1, 1, 1)
status.Text = "Запуск..."
status.Parent = gui

local panel = Instance.new("Frame")
panel.Size = UDim2.new(0, 240, 0, 278)
panel.Position = UDim2.new(0, 190, 0.35, 0)
panel.BackgroundColor3 = Color3.fromRGB(25, 28, 36)
panel.BorderSizePixel = 0
panel.Visible = false
panel.Parent = gui

local function makeLabel(text, y)
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0, 120, 0, 24)
	lbl.Position = UDim2.new(0, 10, 0, y)
	lbl.BackgroundTransparency = 1
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.TextSize = 13
	lbl.Text = text
	lbl.Parent = panel
	return lbl
end

local function makeBox(defaultVal, y)
	local box = Instance.new("TextBox")
	box.Size = UDim2.new(0, 90, 0, 24)
	box.Position = UDim2.new(0, 140, 0, y)
	box.BackgroundColor3 = Color3.fromRGB(40, 45, 58)
	box.TextColor3 = Color3.new(1, 1, 1)
	box.TextSize = 13
	box.ClearTextOnFocus = false
	box.Text = tostring(defaultVal)
	box.Parent = panel
	return box
end

makeLabel("Скорость:", 10)
local speedBox = makeBox(config.speed, 10)

makeLabel("Таймаут (с):", 40)
local timeoutBox = makeBox(config.flyTimeout, 40)

makeLabel("Ожидание hop (с):", 70)
local hopWaitBox = makeBox(config.hopWait, 70)

makeLabel("Страниц поиска:", 100)
local pagesBox = makeBox(config.maxPages, 100)

makeLabel("Команда:", 130)
local teamBtn = Instance.new("TextButton")
teamBtn.Size = UDim2.new(0, 90, 0, 24)
teamBtn.Position = UDim2.new(0, 140, 0, 130)
teamBtn.BackgroundColor3 = Color3.fromRGB(55, 65, 85)
teamBtn.TextColor3 = Color3.new(1, 1, 1)
teamBtn.TextSize = 13
teamBtn.Text = config.team
teamBtn.Parent = panel

makeLabel("Дубликаты:", 160)
local dropBtn = Instance.new("TextButton")
dropBtn.Size = UDim2.new(0, 90, 0, 24)
dropBtn.Position = UDim2.new(0, 140, 0, 160)
dropBtn.TextColor3 = Color3.new(1, 1, 1)
dropBtn.TextSize = 13
dropBtn.Parent = panel

local function refreshDropBtn()
	dropBtn.Text = config.dropDuplicates and "Выбрасывать" or "Оставлять"
	dropBtn.BackgroundColor3 = config.dropDuplicates and Color3.fromRGB(140, 60, 60) or Color3.fromRGB(60, 120, 80)
end
refreshDropBtn()

local saveBtn = Instance.new("TextButton")
saveBtn.Size = UDim2.new(0, 220, 0, 30)
saveBtn.Position = UDim2.new(0, 10, 0, 198)
saveBtn.BackgroundColor3 = Color3.fromRGB(45, 135, 210)
saveBtn.TextColor3 = Color3.new(1, 1, 1)
saveBtn.TextSize = 13
saveBtn.Text = "Сохранить настройки"
saveBtn.Parent = panel

local noteLbl = Instance.new("TextLabel")
noteLbl.Size = UDim2.new(0, 220, 0, 34)
noteLbl.Position = UDim2.new(0, 10, 0, 234)
noteLbl.BackgroundTransparency = 1
noteLbl.TextColor3 = Color3.fromRGB(180, 190, 210)
noteLbl.TextSize = 11
noteLbl.TextWrapped = true
noteLbl.Text = "Автопереход на сервер с наименьшим числом игроков"
noteLbl.Parent = panel

cfgBtn.MouseButton1Click:Connect(function()
	panel.Visible = not panel.Visible
end)

teamBtn.MouseButton1Click:Connect(function()
	config.team = (config.team == "Pirates") and "Marines" or "Pirates"
	teamBtn.Text = config.team
end)

dropBtn.MouseButton1Click:Connect(function()
	config.dropDuplicates = not config.dropDuplicates
	refreshDropBtn()
end)

saveBtn.MouseButton1Click:Connect(function()
	local sp = tonumber(speedBox.Text)
	local to = tonumber(timeoutBox.Text)
	local hw = tonumber(hopWaitBox.Text)
	local pg = tonumber(pagesBox.Text)

	if sp and sp >= 20 then config.speed = sp end
	if to and to >= 5 then config.flyTimeout = to end
	if hw and hw >= 2 then config.hopWait = hw end
	if pg and pg >= 1 then config.maxPages = math.clamp(math.floor(pg), 1, 20) end

	speedBox.Text = tostring(config.speed)
	timeoutBox.Text = tostring(config.flyTimeout)
	hopWaitBox.Text = tostring(config.hopWait)
	pagesBox.Text = tostring(config.maxPages)
	teamBtn.Text = config.team
	refreshDropBtn()

	saveConfig()
	saveBtn.Text = "Сохранено!"
	task.delay(1.2, function()
		if saveBtn then saveBtn.Text = "Сохранить настройки" end
	end)
end)

local function refreshBtn()
	btn.Text = "Fruit Finder: " .. (getgenv().FF_ON and "ON" or "OFF")
	btn.BackgroundColor3 = getgenv().FF_ON and Color3.fromRGB(40, 170, 80) or Color3.fromRGB(170, 40, 40)
end
refreshBtn()

btn.MouseButton1Click:Connect(function()
	getgenv().FF_ON = not getgenv().FF_ON
	saveState()
	refreshBtn()
end)

-- выбор команды
status.Text = "Выбор команды..."
pcall(function()
	if not lp.Team or lp.Team.Name == "Neutral" then
		RS.Remotes.CommF_:InvokeServer("SetTeam", config.team)
	end
end)
task.wait(4)
repeat task.wait() until lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")

-- посещенные серверы
local visited = {}
pcall(function()
	if isfile(VISITED_FILE) then
		local decoded = HttpService:JSONDecode(readfile(VISITED_FILE))
		if type(decoded) == "table" then
			visited = decoded
		end
	end
end)

local function saveVisited()
	pcall(function()
		writefile(VISITED_FILE, HttpService:JSONEncode(visited))
	end)
end

local now = os.time()
visited[game.JobId] = now
for id, t in pairs(visited) do
	if type(t) ~= "number" or (now - t) > 3600 then
		visited[id] = nil
	end
end
saveVisited()

local function isFruit(t)
	return t and t:IsA("Tool") and t:FindFirstChild("Handle") ~= nil and t.Name:lower():find("fruit") ~= nil
end

local function findFruit()
	for _, v in ipairs(workspace:GetChildren()) do
		if isFruit(v) then
			return v
		end
	end
	return nil
end

-- полет
local function flyTo(fruit)
	local char = lp.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local handle = fruit and fruit:FindFirstChild("Handle")
	if not hrp or not handle then return end

	local bv = Instance.new("BodyVelocity")
	bv.Velocity = Vector3.zero
	bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
	bv.Parent = hrp

	local noclip = RunService.Stepped:Connect(function()
		if not char then return end
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") then
				p.CanCollide = false
			end
		end
	end)

	local dist = (hrp.Position - handle.Position).Magnitude
	local duration = math.max(dist / math.max(config.speed, 1), 0.05)
	local tween = TS:Create(hrp, TweenInfo.new(duration, Enum.EasingStyle.Linear), { CFrame = handle.CFrame })
	tween:Play()

	local t0 = tick()
	while tween.PlaybackState == Enum.PlaybackState.Playing
		and fruit.Parent == workspace
		and handle.Parent
		and getgenv().FF_ON
		and (tick() - t0) < config.flyTimeout do
		task.wait(0.1)
	end

	tween:Cancel()

	if fruit.Parent == workspace and handle.Parent and hrp.Parent then
		pcall(function()
			hrp.CFrame = handle.CFrame
			if firetouchinterest then
				firetouchinterest(hrp, handle, 0)
				task.wait(0.1)
				firetouchinterest(hrp, handle, 1)
			end
		end)
	end

	if noclip then noclip:Disconnect() end
	if bv then bv:Destroy() end
end

-- фрукты в сохраненном инвентаре
local function getStored()
	local set = {}
	pcall(function()
		local inv = RS.Remotes.CommF_:InvokeServer("getInventory")
		if type(inv) == "table" then
			for _, item in pairs(inv) do
				if type(item) == "table" and item.Type == "Blox Fruit" and type(item.Name) == "string" then
					set[item.Name:lower()] = true
				end
			end
		end
	end)
	return set
end

-- убрать в инвентарь / выбросить дубликаты
local function handleFruits()
	local stored = getStored()
	local seen = {}
	local char = lp.Character
	local humanoid = char and char:FindFirstChildOfClass("Humanoid")

	for _, tool in ipairs(lp.Backpack:GetChildren()) do
		if isFruit(tool) then
			local name = tool:GetAttribute("OriginalName") or tool.Name
			local key = tostring(name):lower()
			local duplicate = seen[key] or stored[key]
			seen[key] = true

			if duplicate and config.dropDuplicates then
				status.Text = "Дубликат: " .. tostring(name)
				pcall(function()
					if humanoid then
						humanoid:EquipTool(tool)
						task.wait(0.3)
					end
					tool.Parent = workspace
					task.wait(0.2)
					if humanoid then
						humanoid:UnequipTools()
					end
				end)
			else
				pcall(function()
					RS.Remotes.CommF_:InvokeServer("StoreFruit", name, tool)
				end)
			end
		end
	end
end

-- смена сервера на самый пустой доступный
local hopping = false

local function hop()
	if hopping or not getgenv().FF_ON then return end
	hopping = true

	pcall(function()
		if queue_on_teleport then
			queue_on_teleport('loadstring(game:HttpGet("' .. SCRIPT_URL .. '"))()')
		end
	end)

	local bestServer = nil
	local bestPlayers = math.huge
	local cursor = ""

	for _ = 1, config.maxPages do
		if not getgenv().FF_ON then
			hopping = false
			return
		end

		local url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100%s")
			:format(game.PlaceId, cursor ~= "" and ("&cursor=" .. cursor) or "")

		local ok, res = pcall(function()
			return HttpService:JSONDecode(game:HttpGet(url))
		end)

		if ok and type(res) == "table" and type(res.data) == "table" then
			for _, s in ipairs(res.data) do
				local playing = s.playing or 0
				local maxPlayers = s.maxPlayers or 12
				if s.id ~= game.JobId and not visited[s.id] and playing > 0 and playing < (maxPlayers - 1) then
					if playing < bestPlayers then
						bestPlayers = playing
						bestServer = s.id
					end
				end
			end
			cursor = res.nextPageCursor or ""
			if cursor == "" then break end
		else
			task.wait(3)
		end
	end

	if bestServer then
		status.Text = "Сервер (" .. tostring(bestPlayers) .. " игр.)..."
		visited[bestServer] = os.time()
		saveVisited()
		local tpOk = pcall(function()
			TeleportService:TeleportToPlaceInstance(game.PlaceId, bestServer, lp)
		end)
		if tpOk then
			task.wait(config.hopWait)
			hopping = false
			return
		end
	end

	pcall(function()
		TeleportService:Teleport(game.PlaceId, lp)
	end)
	task.wait(config.hopWait)
	hopping = false
end

TeleportService.TeleportInitFailed:Connect(function()
	task.wait(2)
	hopping = false
	if getgenv().FF_ON then
		hop()
	end
end)

-- основной цикл
while true do
	if getgenv().FF_ON then
		local fruit = findFruit()
		while fruit and getgenv().FF_ON do
			status.Text = "Лечу к: " .. fruit.Name
			flyTo(fruit)
			task.wait(1)
			handleFruits()
			fruit = findFruit()
		end
		if getgenv().FF_ON then
			status.Text = "Поиск пустого сервера..."
			hop()
			task.wait(15)
		end
	else
		status.Text = "Пауза"
		task.wait(1)
	end
end
