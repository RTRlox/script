local Players = game:GetService("Players")
local TS = game:GetService("TweenService")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local VIM = game:GetService("VirtualInputManager")
local lp = Players.LocalPlayer

repeat task.wait() until game:IsLoaded()

local CONFIG_FILE = "ff_hub_config.json"
local VISITED_FILE = "ff_visited.json"
local SCRIPT_URL = "https://raw.githubusercontent.com/RTRlox/script/main/fruit.lua"

local RarityOrder = { "Common", "Uncommon", "Rare", "Legendary", "Mythical" }
local RarityRank = {
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Legendary = 4,
	Mythical = 5
}

local FruitRarityMap = {
	rocket = 1, spin = 1, blade = 1, chop = 1, spring = 1, bomb = 1, smoke = 1, spike = 1,
	flame = 2, falcon = 2, ice = 2, sand = 2, dark = 2, diamond = 2,
	light = 3, rubber = 3, barrier = 3, ghost = 3, magma = 3, quake = 3, buddha = 3, love = 3, spider = 3,
	sound = 4, phoenix = 4, portal = 4, rumble = 4, pain = 4, blizzard = 4, gravity = 4, mammoth = 4, trex = 4, dough = 4, shadow = 4, venom = 4, control = 4, spirit = 4,
	leopard = 5, kitsune = 5, dragon = 5, yeti = 5, gas = 5
}

local config = {
	fruitFinder = true,
	minRarity = "Common",
	autoServerHop = true,
	hopInterval = 120,

	autoFarmLevel = false,
	autoQuest = true,
	autoFarmBoss = false,
	selectedBoss = "All",
	autoChest = false,

	speed = 260,
	farmOffsetY = 18,
	weaponType = "Melee",
	autoClick = true,
	autoHaki = true,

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
			for k, v in pairs(decoded) do
				if type(config[k]) == type(v) then
					config[k] = v
				end
			end
		end
	end
end)

if not RarityRank[config.minRarity] then
	config.minRarity = "Common"
end

local function saveConfig()
	pcall(function()
		writefile(CONFIG_FILE, HttpService:JSONEncode(config))
	end)
end

local QuestTable = {
	{ minLvl = 1,   maxLvl = 9,   quest = "BanditQuest1", level = 1, mob = "Bandit",       questPos = Vector3.new(1059, 16, 1549),   mobPos = Vector3.new(1145, 17, 1634) },
	{ minLvl = 10,  maxLvl = 14,  quest = "JungleQuest",  level = 1, mob = "Monkey",       questPos = Vector3.new(-1598, 37, 153),   mobPos = Vector3.new(-1448, 50, 63) },
	{ minLvl = 15,  maxLvl = 29,  quest = "JungleQuest",  level = 2, mob = "Gorilla",      questPos = Vector3.new(-1598, 37, 153),   mobPos = Vector3.new(-1142, 40, -515) },
	{ minLvl = 30,  maxLvl = 39,  quest = "BuggyQuest1",  level = 1, mob = "Pirate",       questPos = Vector3.new(-1140, 5, 3828),   mobPos = Vector3.new(-1219, 5, 3915) },
	{ minLvl = 40,  maxLvl = 59,  quest = "BuggyQuest1",  level = 2, mob = "Brute",        questPos = Vector3.new(-1140, 5, 3828),   mobPos = Vector3.new(-1146, 15, 4350) },
	{ minLvl = 60,  maxLvl = 74,  quest = "DesertQuest",  level = 1, mob = "Desert Bandit",questPos = Vector3.new(897, 7, 4388),     mobPos = Vector3.new(932, 7, 4484) },
	{ minLvl = 75,  maxLvl = 89,  quest = "DesertQuest",  level = 2, mob = "Desert Officer",questPos = Vector3.new(897, 7, 4388),    mobPos = Vector3.new(1572, 10, 4373) },
	{ minLvl = 90,  maxLvl = 99,  quest = "SnowQuest",    level = 1, mob = "Snow Bandit",  questPos = Vector3.new(1386, 87, -1297),  mobPos = Vector3.new(1354, 87, -1393) },
	{ minLvl = 100, maxLvl = 119, quest = "SnowQuest",    level = 2, mob = "Snowman",      questPos = Vector3.new(1386, 87, -1297),  mobPos = Vector3.new(1189, 105, -1410) },
	{ minLvl = 120, maxLvl = 9999,quest = "MarineQuest2", level = 1, mob = "Chief Petty Officer", questPos = Vector3.new(-5035, 29, 4324), mobPos = Vector3.new(-4855, 23, 4308) }
}

local BossList = {
	"All", "The Gorilla King", "Bobby", "The Saw", "Yeti", "Mob Leader",
	"Vice Admiral", "Warden", "Chief Warden", "Swan", "Magma Admiral",
	"Fishman Lord", "Wysper", "Thunder God", "Cyborg", "Saber Expert"
}

-- ================= GUI =================
local guiParent
pcall(function() guiParent = gethui and gethui() end)
if not guiParent then
	local ok = pcall(function() local _ = game:GetService("CoreGui").Name end)
	guiParent = ok and game:GetService("CoreGui") or lp:WaitForChild("PlayerGui")
end
pcall(function()
	local old = guiParent:FindFirstChild("BloxHubGUI")
	if old then old:Destroy() end
end)

local gui = Instance.new("ScreenGui")
gui.Name = "BloxHubGUI"
gui.ResetOnSpawn = false
gui.Parent = guiParent

local main = Instance.new("Frame")
main.Size = UDim2.new(0, 405, 0, 325)
main.Position = UDim2.new(0, 20, 0.3, 0)
main.BackgroundColor3 = Color3.fromRGB(20, 22, 28)
main.BorderSizePixel = 0
main.Active = true
main.Draggable = true
main.Parent = gui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = main

local header = Instance.new("Frame")
header.Size = UDim2.new(1, 0, 0, 34)
header.BackgroundColor3 = Color3.fromRGB(28, 32, 42)
header.BorderSizePixel = 0
header.Parent = main

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -80, 1, 0)
title.Position = UDim2.new(0, 12, 0, 0)
title.BackgroundTransparency = 1
title.TextXAlignment = Enum.TextXAlignment.Left
title.TextColor3 = Color3.fromRGB(235, 240, 255)
title.Font = Enum.Font.GothamBold
title.TextSize = 14
title.Text = "Blox Fruits Hub"
title.Parent = header

local minBtn = Instance.new("TextButton")
minBtn.Size = UDim2.new(0, 28, 0, 24)
minBtn.Position = UDim2.new(1, -34, 0, 5)
minBtn.BackgroundColor3 = Color3.fromRGB(45, 50, 65)
minBtn.TextColor3 = Color3.new(1, 1, 1)
minBtn.Font = Enum.Font.GothamBold
minBtn.TextSize = 14
minBtn.Text = "-"
minBtn.Parent = header

local status = Instance.new("TextLabel")
status.Size = UDim2.new(1, -20, 0, 22)
status.Position = UDim2.new(0, 10, 1, -28)
status.BackgroundColor3 = Color3.fromRGB(14, 16, 20)
status.TextColor3 = Color3.fromRGB(130, 210, 255)
status.Font = Enum.Font.Gotham
status.TextSize = 12
status.Text = "Статус: Запуск"
status.Parent = main

local tabBar = Instance.new("Frame")
tabBar.Size = UDim2.new(0, 105, 1, -72)
tabBar.Position = UDim2.new(0, 8, 0, 40)
tabBar.BackgroundColor3 = Color3.fromRGB(25, 28, 36)
tabBar.BorderSizePixel = 0
tabBar.Parent = main

local contentHolder = Instance.new("Frame")
contentHolder.Size = UDim2.new(1, -126, 1, -72)
contentHolder.Position = UDim2.new(0, 118, 0, 40)
contentHolder.BackgroundColor3 = Color3.fromRGB(25, 28, 36)
contentHolder.BorderSizePixel = 0
contentHolder.Parent = main

local minimized = false
minBtn.MouseButton1Click:Connect(function()
	minimized = not minimized
	tabBar.Visible = not minimized
	contentHolder.Visible = not minimized
	status.Visible = not minimized
	main.Size = minimized and UDim2.new(0, 220, 0, 34) or UDim2.new(0, 405, 0, 325)
	minBtn.Text = minimized and "+" or "-"
end)

local tabs = {}
local tabButtons = {}

local function createTab(name, order)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, -10, 0, 30)
	btn.Position = UDim2.new(0, 5, 0, 6 + (order - 1) * 35)
	btn.BackgroundColor3 = Color3.fromRGB(35, 40, 52)
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Font = Enum.Font.GothamSemibold
	btn.TextSize = 12
	btn.Text = name
	btn.Parent = tabBar

	local page = Instance.new("ScrollingFrame")
	page.Size = UDim2.new(1, -10, 1, -10)
	page.Position = UDim2.new(0, 5, 0, 5)
	page.BackgroundTransparency = 1
	page.BorderSizePixel = 0
	page.ScrollBarThickness = 4
	page.CanvasSize = UDim2.new(0, 0, 0, 340)
	page.Visible = (order == 1)
	page.Parent = contentHolder

	tabs[name] = page
	tabButtons[name] = btn

	btn.MouseButton1Click:Connect(function()
		for k, p in pairs(tabs) do
			p.Visible = (k == name)
			tabButtons[k].BackgroundColor3 = (k == name) and Color3.fromRGB(50, 115, 200) or Color3.fromRGB(35, 40, 52)
		end
	end)

	if order == 1 then
		btn.BackgroundColor3 = Color3.fromRGB(50, 115, 200)
	end
	return page
end

local function addToggle(parent, text, y, configKey, onChange)
	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(1, -10, 0, 28)
	btn.Position = UDim2.new(0, 5, 0, y)
	btn.Font = Enum.Font.Gotham
	btn.TextSize = 12
	btn.TextColor3 = Color3.new(1, 1, 1)
	btn.Parent = parent

	local function refresh()
		local state = config[configKey]
		btn.Text = text .. ": " .. (state and "ВКЛ" or "ВЫКЛ")
		btn.BackgroundColor3 = state and Color3.fromRGB(40, 155, 75) or Color3.fromRGB(145, 45, 45)
	end
	refresh()

	btn.MouseButton1Click:Connect(function()
		config[configKey] = not config[configKey]
		saveConfig()
		refresh()
		if onChange then onChange(config[configKey]) end
	end)
	return btn
end

local function addNumberInput(parent, labelText, y, configKey, minVal, maxVal)
	local lbl = Instance.new("TextLabel")
	lbl.Size = UDim2.new(0.62, 0, 0, 26)
	lbl.Position = UDim2.new(0, 6, 0, y)
	lbl.BackgroundTransparency = 1
	lbl.TextXAlignment = Enum.TextXAlignment.Left
	lbl.TextColor3 = Color3.new(1, 1, 1)
	lbl.Font = Enum.Font.Gotham
	lbl.TextSize = 12
	lbl.Text = labelText
	lbl.Parent = parent

	local box = Instance.new("TextBox")
	box.Size = UDim2.new(0.33, -8, 0, 26)
	box.Position = UDim2.new(0.67, 0, 0, y)
	box.BackgroundColor3 = Color3.fromRGB(38, 43, 56)
	box.TextColor3 = Color3.new(1, 1, 1)
	box.Font = Enum.Font.Gotham
	box.TextSize = 12
	box.ClearTextOnFocus = false
	box.Text = tostring(config[configKey])
	box.Parent = parent

	box.FocusLost:Connect(function()
		local n = tonumber(box.Text)
		if n then
			config[configKey] = math.clamp(n, minVal, maxVal)
			saveConfig()
		end
		box.Text = tostring(config[configKey])
	end)
end

local pageFarm = createTab("Авто-фарм", 1)
local pageBoss = createTab("Боссы / Луты", 2)
local pageFruit = createTab("Фрукты", 3)
local pageSettings = createTab("Настройки", 4)

-- Вкладка 1
addToggle(pageFarm, "Фарм уровней", 4, "autoFarmLevel")
addToggle(pageFarm, "Авто-квесты", 38, "autoQuest")
addToggle(pageFarm, "Авто-клик (атака)", 72, "autoClick")
addToggle(pageFarm, "Авто-Хаки (Buso)", 106, "autoHaki")

local weaponBtn = Instance.new("TextButton")
weaponBtn.Size = UDim2.new(1, -10, 0, 28)
weaponBtn.Position = UDim2.new(0, 5, 0, 140)
weaponBtn.BackgroundColor3 = Color3.fromRGB(55, 70, 105)
weaponBtn.TextColor3 = Color3.new(1, 1, 1)
weaponBtn.Font = Enum.Font.Gotham
weaponBtn.TextSize = 12
weaponBtn.Text = "Оружие: " .. config.weaponType
weaponBtn.Parent = pageFarm

local weaponOrder = { "Melee", "Sword", "Blox Fruit" }
weaponBtn.MouseButton1Click:Connect(function()
	local idx = table.find(weaponOrder, config.weaponType) or 1
	config.weaponType = weaponOrder[(idx % #weaponOrder) + 1]
	weaponBtn.Text = "Оружие: " .. config.weaponType
	saveConfig()
end)

addNumberInput(pageFarm, "Высота над мобом:", 176, "farmOffsetY", 5, 45)

-- Вкладка 2
addToggle(pageBoss, "Фарм боссов", 4, "autoFarmBoss")

local bossSelectBtn = Instance.new("TextButton")
bossSelectBtn.Size = UDim2.new(1, -10, 0, 28)
bossSelectBtn.Position = UDim2.new(0, 5, 0, 38)
bossSelectBtn.BackgroundColor3 = Color3.fromRGB(55, 70, 105)
bossSelectBtn.TextColor3 = Color3.new(1, 1, 1)
bossSelectBtn.Font = Enum.Font.Gotham
bossSelectBtn.TextSize = 12
bossSelectBtn.Text = "Цель: " .. config.selectedBoss
bossSelectBtn.Parent = pageBoss

bossSelectBtn.MouseButton1Click:Connect(function()
	local idx = table.find(BossList, config.selectedBoss) or 1
	config.selectedBoss = BossList[(idx % #BossList) + 1]
	bossSelectBtn.Text = "Цель: " .. config.selectedBoss
	saveConfig()
end)

addToggle(pageBoss, "Сбор сундуков по карте", 72, "autoChest")

-- Вкладка 3 (Фрукты + Авто-смена сервера раз в 2 мин)
addToggle(pageFruit, "Поиск фруктов по карте", 4, "fruitFinder")

local rarityBtn = Instance.new("TextButton")
rarityBtn.Size = UDim2.new(1, -10, 0, 28)
rarityBtn.Position = UDim2.new(0, 5, 0, 38)
rarityBtn.BackgroundColor3 = Color3.fromRGB(85, 65, 130)
rarityBtn.TextColor3 = Color3.new(1, 1, 1)
rarityBtn.Font = Enum.Font.Gotham
rarityBtn.TextSize = 12
rarityBtn.Text = "Мин. редкость: " .. config.minRarity
rarityBtn.Parent = pageFruit

rarityBtn.MouseButton1Click:Connect(function()
	local idx = table.find(RarityOrder, config.minRarity) or 1
	config.minRarity = RarityOrder[(idx % #RarityOrder) + 1]
	rarityBtn.Text = "Мин. редкость: " .. config.minRarity
	saveConfig()
end)

addToggle(pageFruit, "Выбрасывать дубликаты", 72, "dropDuplicates")
addToggle(pageFruit, "Авто-hop раз в 2 мин", 106, "autoServerHop")
addNumberInput(pageFruit, "Интервал hop (сек):", 140, "hopInterval", 15, 600)

local hopNowBtn = Instance.new("TextButton")
hopNowBtn.Size = UDim2.new(1, -10, 0, 28)
hopNowBtn.Position = UDim2.new(0, 5, 0, 174)
hopNowBtn.BackgroundColor3 = Color3.fromRGB(45, 115, 190)
hopNowBtn.TextColor3 = Color3.new(1, 1, 1)
hopNowBtn.Font = Enum.Font.Gotham
hopNowBtn.TextSize = 12
hopNowBtn.Text = "Сменить сервер сейчас"
hopNowBtn.Parent = pageFruit

-- Вкладка 4
addNumberInput(pageSettings, "Скорость полёта:", 4, "speed", 50, 450)
addNumberInput(pageSettings, "Таймаут полёта (с):", 36, "flyTimeout", 10, 180)
addNumberInput(pageSettings, "Ожидание hop (с):", 68, "hopWait", 3, 30)
addNumberInput(pageSettings, "Страниц поиска:", 100, "maxPages", 1, 15)

local teamBtn = Instance.new("TextButton")
teamBtn.Size = UDim2.new(1, -10, 0, 28)
teamBtn.Position = UDim2.new(0, 5, 0, 136)
teamBtn.BackgroundColor3 = Color3.fromRGB(55, 70, 105)
teamBtn.TextColor3 = Color3.new(1, 1, 1)
teamBtn.Font = Enum.Font.Gotham
teamBtn.TextSize = 12
teamBtn.Text = "Команда: " .. config.team
teamBtn.Parent = pageSettings

teamBtn.MouseButton1Click:Connect(function()
	config.team = (config.team == "Pirates") and "Marines" or "Pirates"
	teamBtn.Text = "Команда: " .. config.team
	saveConfig()
end)

-- ============ ПОДГОТОВКА ============
status.Text = "Статус: Выбор команды..."
pcall(function()
	if not lp.Team or lp.Team.Name == "Neutral" then
		RS.Remotes.CommF_:InvokeServer("SetTeam", config.team)
	end
end)
task.wait(2)
repeat task.wait() until lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")

local visited = {}
pcall(function()
	if isfile(VISITED_FILE) then
		local decoded = HttpService:JSONDecode(readfile(VISITED_FILE))
		if type(decoded) == "table" then visited = decoded end
	end
end)

local function saveVisited()
	pcall(function() writefile(VISITED_FILE, HttpService:JSONEncode(visited)) end)
end

local now = os.time()
visited[game.JobId] = now
for id, t in pairs(visited) do
	if type(t) ~= "number" or (now - t) > 3600 then visited[id] = nil end
end
saveVisited()

local function moveToCFrame(targetCF, stopCondition)
	local char = lp.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	local bv = Instance.new("BodyVelocity")
	bv.Velocity = Vector3.zero
	bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
	bv.Parent = hrp

	local noclip = RunService.Stepped:Connect(function()
		if not char then return end
		for _, p in ipairs(char:GetDescendants()) do
			if p:IsA("BasePart") then p.CanCollide = false end
		end
	end)

	local dist = (hrp.Position - targetCF.Position).Magnitude
	local duration = math.max(dist / math.max(config.speed, 1), 0.05)
	local tween = TS:Create(hrp, TweenInfo.new(duration, Enum.EasingStyle.Linear), { CFrame = targetCF })
	tween:Play()

	local t0 = tick()
	while tween.PlaybackState == Enum.PlaybackState.Playing and (tick() - t0) < config.flyTimeout do
		if stopCondition and stopCondition() then
			break
		end
		task.wait(0.1)
	end

	tween:Cancel()
	if noclip then noclip:Disconnect() end
	if bv then bv:Destroy() end
end

local function flyAcrossMap(targetCF, stopCondition)
	local char = lp.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end

	local dist = (hrp.Position - targetCF.Position).Magnitude
	if dist > 220 then
		local highPos = Vector3.new(hrp.Position.X, math.max(hrp.Position.Y, targetCF.Position.Y) + 90, hrp.Position.Z)
		moveToCFrame(CFrame.new(highPos), stopCondition)
		if stopCondition and stopCondition() then return end

		hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
		if not hrp then return end
		local aboveTarget = CFrame.new(targetCF.Position.X, targetCF.Position.Y + 90, targetCF.Position.Z)
		moveToCFrame(aboveTarget, stopCondition)
		if stopCondition and stopCondition() then return end
	end

	moveToCFrame(targetCF, stopCondition)
end

local function equipWeapon()
	local char = lp.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not char or not hum then return end

	if config.autoHaki and not char:FindFirstChild("HasBuso") then
		pcall(function() RS.Remotes.CommF_:InvokeServer("Buso") end)
	end

	for _, tool in ipairs(lp.Backpack:GetChildren()) do
		if tool:IsA("Tool") and tool.ToolTip == config.weaponType then
			hum:EquipTool(tool)
			break
		end
	end
end

local function doAttack()
	if not config.autoClick then return end
	pcall(function()
		VIM:SendMouseButtonEvent(0, 0, 0, true, game, 1)
		task.wait(0.02)
		VIM:SendMouseButtonEvent(0, 0, 0, false, game, 1)
	end)
end

-- ============ ФРУКТЫ И HOP ============
local function getFruitName(obj)
	local raw = obj:GetAttribute("OriginalName") or obj.Name or ""
	return tostring(raw)
end

local function getFruitRarityRank(name)
	local clean = name:lower():gsub("fruit", ""):gsub("%s+", "")
	for key, rank in pairs(FruitRarityMap) do
		if clean:find(key, 1, true) then
			return rank
		end
	end
	return 1
end

local function meetsRarityFilter(name)
	local minRank = RarityRank[config.minRarity] or 1
	return getFruitRarityRank(name) >= minRank
end

local function isFruit(obj)
	if not obj or not obj:IsA("Tool") then return false end
	if not obj:FindFirstChild("Handle") then return false end
	local nameLower = obj.Name:lower()
	local origLower = tostring(obj:GetAttribute("OriginalName") or ""):lower()
	return nameLower:find("fruit") ~= nil or origLower:find("fruit") ~= nil
end

local function findFruit()
	local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
	local bestFruit = nil
	local bestDist = math.huge

	for _, v in ipairs(workspace:GetDescendants()) do
		if isFruit(v) and meetsRarityFilter(getFruitName(v)) then
			local handle = v:FindFirstChild("Handle")
			if handle and handle:IsA("BasePart") then
				local d = hrp and (hrp.Position - handle.Position).Magnitude or 0
				if d < bestDist then
					bestDist = d
					bestFruit = v
				end
			end
		end
	end

	return bestFruit
end

local function getStoredFruits()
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

local function handleFruits()
	local stored = getStoredFruits()
	local seen = {}
	local char = lp.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")

	for _, tool in ipairs(lp.Backpack:GetChildren()) do
		if isFruit(tool) then
			local name = getFruitName(tool)
			local key = name:lower()
			local duplicate = seen[key] or stored[key]
			seen[key] = true

			if duplicate and config.dropDuplicates then
				status.Text = "Выброс дубликата: " .. name
				pcall(function()
					if hum then hum:EquipTool(tool) task.wait(0.25) end
					tool.Parent = workspace
					task.wait(0.2)
					if hum then hum:UnequipTools() end
				end)
			else
				pcall(function() RS.Remotes.CommF_:InvokeServer("StoreFruit", name, tool) end)
			end
		end
	end
end

local hopping = false
local lastHopTime = tick()

local function hopLowestPlayers()
	if hopping then return end
	hopping = true
	lastHopTime = tick()

	pcall(function()
		if queue_on_teleport then
			queue_on_teleport('loadstring(game:HttpGet("' .. SCRIPT_URL .. '"))()')
		end
	end)

	local bestServer = nil
	local bestPlayers = math.huge
	local cursor = ""

	for _ = 1, config.maxPages do
		local url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100%s")
			:format(game.PlaceId, cursor ~= "" and ("&cursor=" .. cursor) or "")

		local ok, res = pcall(function() return HttpService:JSONDecode(game:HttpGet(url)) end)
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
			task.wait(2)
		end
	end

	if bestServer then
		status.Text = "Переход (игроков: " .. tostring(bestPlayers) .. ")..."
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

	pcall(function() TeleportService:Teleport(game.PlaceId, lp) end)
	task.wait(config.hopWait)
	hopping = false
end

hopNowBtn.MouseButton1Click:Connect(function()
	hopLowestPlayers()
end)

TeleportService.TeleportInitFailed:Connect(function()
	task.wait(2)
	hopping = false
end)

-- ============ КВЕСТЫ, МОБЫ, БОССЫ, СУНДУКИ ============
local function getCurrentQuestData()
	local lvl = 1
	pcall(function()
		lvl = lp.Data.Level.Value
	end)
	local chosen = QuestTable[1]
	for _, q in ipairs(QuestTable) do
		if lvl >= q.minLvl and lvl <= q.maxLvl then
			chosen = q
			break
		end
	end
	return chosen
end

local function hasActiveQuest()
	local guiMain = lp:FindFirstChild("PlayerGui") and lp.PlayerGui:FindFirstChild("Main")
	local questFrame = guiMain and guiMain:FindFirstChild("Quest")
	return questFrame and questFrame.Visible == true
end

local function findEnemy(targetName, exactMatch)
	local enemies = workspace:FindFirstChild("Enemies")
	if not enemies then return nil end
	for _, enemy in ipairs(enemies:GetChildren()) do
		local hum = enemy:FindFirstChildOfClass("Humanoid")
		local hrp = enemy:FindFirstChild("HumanoidRootPart")
		if hum and hrp and hum.Health > 0 then
			if exactMatch then
				if enemy.Name == targetName then return enemy end
			else
				if enemy.Name:find(targetName) then return enemy end
			end
		end
	end
	return nil
end

local function findBoss()
	local enemies = workspace:FindFirstChild("Enemies")
	if not enemies then return nil end
	for _, enemy in ipairs(enemies:GetChildren()) do
		local hum = enemy:FindFirstChildOfClass("Humanoid")
		local hrp = enemy:FindFirstChild("HumanoidRootPart")
		if hum and hrp and hum.Health > 0 then
			if config.selectedBoss == "All" then
				if table.find(BossList, enemy.Name) then return enemy end
			elseif enemy.Name == config.selectedBoss then
				return enemy
			end
		end
	end
	return nil
end

local collectedChests = {}

local function isChestReady(obj)
	if not obj or not obj.Parent then return false end
	if collectedChests[obj] and (tick() - collectedChests[obj]) < 45 then
		return false
	end

	local part = nil
	if obj:IsA("BasePart") then
		part = obj
	elseif obj:IsA("Model") then
		part = obj.PrimaryPart or obj:FindFirstChildWhichIsA("BasePart", true)
	end

	if not part then return false end
	if part.Transparency >= 1 then return false end
	if not part:FindFirstChildOfClass("TouchTransmitter") and not obj:FindFirstChildWhichIsA("TouchTransmitter", true) then
		return false
	end

	return true, part
end

local function findChest()
	local hrp = lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")
	local bestChest = nil
	local bestPart = nil
	local bestDist = math.huge

	for _, obj in ipairs(workspace:GetDescendants()) do
		local n = obj.Name
		if n == "Chest1" or n == "Chest2" or n == "Chest3" or n:find("Chest") then
			local ready, part = isChestReady(obj)
			if ready and part then
				local d = hrp and (hrp.Position - part.Position).Magnitude or 0
				if d < bestDist then
					bestDist = d
					bestChest = obj
					bestPart = part
				end
			end
		end
	end

	return bestChest, bestPart
end

-- ============ ОСНОВНОЙ ЦИКЛ ============
while true do
	task.wait(0.15)

	-- Авто-перезаход на сервер по таймеру (по умолчанию каждые 120 сек = 2 мин)
	if config.autoServerHop and (tick() - lastHopTime) >= config.hopInterval then
		status.Text = "Таймер hop (" .. tostring(config.hopInterval) .. "с)..."
		hopLowestPlayers()
		task.wait(5)
		continue
	end

	-- 1. Поиск фруктов по всей карте
	if config.fruitFinder then
		local fruit = findFruit()
		if fruit and fruit:FindFirstChild("Handle") then
			local fName = getFruitName(fruit)
			status.Text = "Полёт к фрукту: " .. fName
			flyAcrossMap(fruit.Handle.CFrame, function()
				return not config.fruitFinder or not fruit.Parent or not fruit:FindFirstChild("Handle")
			end)
			if fruit.Parent and fruit:FindFirstChild("Handle") and lp.Character and lp.Character:FindFirstChild("HumanoidRootPart") then
				pcall(function()
					lp.Character.HumanoidRootPart.CFrame = fruit.Handle.CFrame
					if firetouchinterest then
						firetouchinterest(lp.Character.HumanoidRootPart, fruit.Handle, 0)
						task.wait(0.1)
						firetouchinterest(lp.Character.HumanoidRootPart, fruit.Handle, 1)
					end
				end)
			end
			task.wait(0.6)
			handleFruits()
			continue
		elseif not config.autoFarmLevel and not config.autoFarmBoss and not config.autoChest then
			local left = math.max(0, math.ceil(config.hopInterval - (tick() - lastHopTime)))
			if config.autoServerHop then
				status.Text = "Фруктов нет (" .. config.minRarity .. "+). Hop через " .. tostring(left) .. "с"
			else
				status.Text = "Фруктов нет (" .. config.minRarity .. "+). Авто-hop ВЫКЛ"
			end
			continue
		end
	end

	-- 2. Фарм боссов
	if config.autoFarmBoss then
		local boss = findBoss()
		if boss and boss:FindFirstChild("HumanoidRootPart") then
			status.Text = "Босс: " .. boss.Name
			equipWeapon()
			local targetCF = boss.HumanoidRootPart.CFrame * CFrame.new(0, config.farmOffsetY, 0)
			moveToCFrame(targetCF, function()
				return not config.autoFarmBoss or not boss.Parent or boss.Humanoid.Health <= 0
			end)
			if lp.Character and lp.Character:FindFirstChild("HumanoidRootPart") and boss:FindFirstChild("HumanoidRootPart") then
				lp.Character.HumanoidRootPart.CFrame = boss.HumanoidRootPart.CFrame * CFrame.new(0, config.farmOffsetY, 0)
				doAttack()
			end
			continue
		end
	end

	-- 3. Фарм уровней и квестов
	if config.autoFarmLevel then
		local qData = getCurrentQuestData()
		if config.autoQuest and not hasActiveQuest() then
			status.Text = "Беру квест: " .. qData.quest
			moveToCFrame(CFrame.new(qData.questPos), function()
				return not config.autoFarmLevel or hasActiveQuest()
			end)
			pcall(function()
				RS.Remotes.CommF_:InvokeServer("StartQuest", qData.quest, qData.level)
			end)
			task.wait(0.5)
		else
			local mob = findEnemy(qData.mob, true)
			if mob and mob:FindFirstChild("HumanoidRootPart") then
				status.Text = "Фарм: " .. mob.Name
				equipWeapon()
				local targetCF = mob.HumanoidRootPart.CFrame * CFrame.new(0, config.farmOffsetY, 0)
				moveToCFrame(targetCF, function()
					return not config.autoFarmLevel or not mob.Parent or mob.Humanoid.Health <= 0
				end)
				if lp.Character and lp.Character:FindFirstChild("HumanoidRootPart") and mob:FindFirstChild("HumanoidRootPart") then
					lp.Character.HumanoidRootPart.CFrame = mob.HumanoidRootPart.CFrame * CFrame.new(0, config.farmOffsetY, 0)
					doAttack()
				end
			else
				status.Text = "Лечу к зоне: " .. qData.mob
				moveToCFrame(CFrame.new(qData.mobPos), function()
					return not config.autoFarmLevel or findEnemy(qData.mob, true) ~= nil
				end)
			end
		end
		continue
	end

	-- 4. Авто-сбор сундуков по всей карте
	if config.autoChest then
		local chest, chestPart = findChest()
		if chest and chestPart then
			status.Text = "Сбор сундука: " .. chest.Name
			flyAcrossMap(chestPart.CFrame, function()
				return not config.autoChest or not chest.Parent or not chestPart.Parent or chestPart.Transparency >= 1
			end)
			if chest.Parent and chestPart.Parent and lp.Character and lp.Character:FindFirstChild("HumanoidRootPart") then
				pcall(function()
					lp.Character.HumanoidRootPart.CFrame = chestPart.CFrame
					if firetouchinterest then
						firetouchinterest(lp.Character.HumanoidRootPart, chestPart, 0)
						task.wait(0.1)
						firetouchinterest(lp.Character.HumanoidRootPart, chestPart, 1)
					end
				end)
				collectedChests[chest] = tick()
			end
			task.wait(0.25)
			continue
		end
	end

	-- 5. Ожидание
	status.Text = "Статус: Ожидание"
end
