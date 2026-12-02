local Players = game:GetService("Players")
local TS = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local lp = Players.LocalPlayer

local SPEED = 250
local TEAM = "Pirates"
local DROP_DUPLICATES = true
local SCRIPT_URL = "https://raw.githubusercontent.com/RTRlox/script/main/fruit.lua"

repeat task.wait() until game:IsLoaded()

-- состояние (сохраняется между серверами)
local STATE_FILE = "ff_state.json"
local VISITED_FILE = "ff_visited.json"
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
btn.Size = UDim2.new(0, 170, 0, 40)
btn.Position = UDim2.new(0, 10, 0.4, 0)
btn.TextColor3 = Color3.new(1, 1, 1)
btn.Parent = gui

local status = Instance.new("TextLabel")
status.Size = UDim2.new(0, 170, 0, 24)
status.Position = UDim2.new(0, 10, 0.4, 44)
status.BackgroundTransparency = 0.4
status.BackgroundColor3 = Color3.new(0, 0, 0)
status.TextColor3 = Color3.new(1, 1, 1)
status.Text = "Запуск..."
status.Parent = gui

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
		RS.Remotes.CommF_:InvokeServer("SetTeam", TEAM)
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
	local duration = math.max(dist / math.max(SPEED, 1), 0.05)
	local tween = TS:Create(hrp, TweenInfo.new(duration, Enum.EasingStyle.Linear), { CFrame = handle.CFrame })
	tween:Play()

	local t0 = tick()
	while tween.PlaybackState == Enum.PlaybackState.Playing
		and fruit.Parent == workspace
		and handle.Parent
		and getgenv().FF_ON
		and (tick() - t0) < 60 do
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

			if duplicate and DROP_DUPLICATES then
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

-- смена сервера
local hopping = false

local function hop()
	if hopping or not getgenv().FF_ON then return end
	hopping = true

	pcall(function()
		if queue_on_teleport then
			queue_on_teleport('loadstring(game:HttpGet("' .. SCRIPT_URL .. '"))()')
		end
	end)

	local cursor = ""
	for _ = 1, 5 do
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
				if not getgenv().FF_ON then
					hopping = false
					return
				end
				if s.id ~= game.JobId and not visited[s.id] and (s.playing or 0) < ((s.maxPlayers or 12) - 1) then
					visited[s.id] = os.time()
					saveVisited()
					local tpOk = pcall(function()
						TeleportService:TeleportToPlaceInstance(game.PlaceId, s.id, lp)
					end)
					if tpOk then
						task.wait(8)
						hopping = false
						return
					end
				end
			end
			cursor = res.nextPageCursor or ""
			if cursor == "" then break end
		else
			task.wait(3)
		end
	end

	pcall(function()
		TeleportService:Teleport(game.PlaceId, lp)
	end)
	task.wait(8)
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
			status.Text = "Фруктов нет, смена сервера..."
			hop()
			task.wait(15)
		end
	else
		status.Text = "Пауза"
		task.wait(1)
	end
end
