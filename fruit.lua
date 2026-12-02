local SRC = [==[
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

repeat task.wait() until game:IsLoaded() and lp.Character and lp.Character:FindFirstChild("HumanoidRootPart")

-- состояние (сохраняется между серверами)
local STATE_FILE = "ff_state.json"
local VISITED_FILE = "ff_visited.json"
getgenv().FF_ON = true
pcall(function()
    if isfile(STATE_FILE) then
        getgenv().FF_ON = HttpService:JSONDecode(readfile(STATE_FILE)).on
    end
end)
local function saveState()
    pcall(function() writefile(STATE_FILE, HttpService:JSONEncode({on = getgenv().FF_ON})) end)
end

-- GUI
pcall(function() game:GetService("CoreGui"):FindFirstChild("FruitFinderGUI"):Destroy() end)
local gui = Instance.new("ScreenGui")
gui.Name = "FruitFinderGUI"
gui.ResetOnSpawn = false
if not pcall(function() gui.Parent = game:GetService("CoreGui") end) then
    gui.Parent = lp:WaitForChild("PlayerGui")
end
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
    btn.BackgroundColor3 = getgenv().FF_ON and Color3.fromRGB(40,170,80) or Color3.fromRGB(170,40,40)
end
refreshBtn()
btn.MouseButton1Click:Connect(function()
    getgenv().FF_ON = not getgenv().FF_ON
    saveState()
    refreshBtn()
end)

-- команда
pcall(function()
    if not lp.Team then RS.Remotes.CommF_:InvokeServer("SetTeam", TEAM) end
end)
task.wait(4)

-- посещенные серверы
local visited = {}
pcall(function()
    if isfile(VISITED_FILE) then visited = HttpService:JSONDecode(readfile(VISITED_FILE)) end
end)
local function saveVisited()
    pcall(function() writefile(VISITED_FILE, HttpService:JSONEncode(visited)) end)
end
visited[game.JobId] = os.time()
for id, t in pairs(visited) do
    if os.time() - t > 3600 then visited[id] = nil end
end
saveVisited()

local function isFruit(t)
    return t:IsA("Tool") and t.Name:lower():find("fruit") ~= nil
end

local function findFruit()
    for _, v in ipairs(workspace:GetChildren()) do
        if isFruit(v) and v:FindFirstChild("Handle") then return v end
    end
end

-- полет
local function flyTo(fruit)
    local char = lp.Character
    local hrp = char and char:FindFirstChild("HumanoidRootPart")
    local handle = fruit:FindFirstChild("Handle")
    if not hrp or not handle then return end

    local bv = Instance.new("BodyVelocity")
    bv.Velocity = Vector3.zero
    bv.MaxForce = Vector3.new(1e9, 1e9, 1e9)
    bv.Parent = hrp
    local noclip = RunService.Stepped:Connect(function()
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") then p.CanCollide = false end
        end
    end)

    local dist = (hrp.Position - handle.Position).Magnitude
    local tween = TS:Create(hrp, TweenInfo.new(dist / SPEED, Enum.EasingStyle.Linear), {CFrame = handle.CFrame})
    tween:Play()
    local t0 = tick()
    while tween.PlaybackState == Enum.PlaybackState.Playing and fruit.Parent == workspace
        and getgenv().FF_ON and tick() - t0 < 60 do
        task.wait(0.1)
    end
    tween:Cancel()
    if fruit.Parent == workspace and handle.Parent then
        pcall(function()
            hrp.CFrame = handle.CFrame
            firetouchinterest(hrp, handle, 0)
            task.wait(0.1)
            firetouchinterest(hrp, handle, 1)
        end)
    end
    noclip:Disconnect()
    bv:Destroy()
end

-- имена фруктов в сохраненном инвентаре
local function getStored()
    local set = {}
    pcall(function()
        local inv = RS.Remotes.CommF_:InvokeServer("getInventory")
        for _, item in pairs(inv) do
            if type(item) == "table" and item.Type == "Blox Fruit" and item.Name then
                set[item.Name:lower()] = true
            end
        end
    end)
    return set
end

-- убрать в инвентарь / выбросить дубликаты
local function handleFruits()
    local stored = getStored()
    local seen = {}
    for _, tool in ipairs(lp.Backpack:GetChildren()) do
        if isFruit(tool) then
            local name = tool:GetAttribute("OriginalName") or tool.Name
            local key = name:lower()
            local duplicate = seen[key] or stored[key]
            seen[key] = true
            if duplicate and DROP_DUPLICATES then
                status.Text = "Дубликат: " .. name
                pcall(function()
                    lp.Character.Humanoid:EquipTool(tool)
                    task.wait(0.3)
                    RS.Remotes.CommF_:InvokeServer("DropFruit", tool)
                end)
                pcall(function() lp.Character.Humanoid:UnequipTools() end)
            else
                pcall(function() RS.Remotes.CommF_:InvokeServer("StoreFruit", name, tool) end)
            end
        end
    end
end

-- смена сервера
local function hop()
    pcall(function()
        queue_on_teleport("local S=[==[" .. getgenv().FF_SRC .. "]==] getgenv().FF_SRC=S loadstring(S)()")
    end)
    local cursor = ""
    for _ = 1, 5 do
        if not getgenv().FF_ON then return end
        local url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100%s")
            :format(game.PlaceId, cursor ~= "" and ("&cursor=" .. cursor) or "")
        local ok, res = pcall(function() return HttpService:JSONDecode(game:HttpGet(url)) end)
        if ok and res and res.data then
            for _, s in ipairs(res.data) do
                if s.id ~= game.JobId and not visited[s.id] and s.playing < s.maxPlayers - 1 then
                    visited[s.id] = os.time()
                    saveVisited()
                    pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, s.id, lp) end)
                    task.wait(8)
                end
            end
            cursor = res.nextPageCursor or ""
            if cursor == "" then break end
        else
            task.wait(3)
        end
    end
    TeleportService:Teleport(game.PlaceId, lp)
end

TeleportService.TeleportInitFailed:Connect(function()
    task.wait(2)
    if getgenv().FF_ON then hop() end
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
]==]

getgenv().FF_SRC = SRC
loadstring(SRC)()
