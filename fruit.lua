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
        getgenv().FF_ON = HttpService:JSONDecode(readfile(STATE_FILE)).on
    end
end)
local function saveState()
    pcall(function() writefile(STATE_FILE, HttpService:JSONEncode({on = getgenv().FF_ON})) end)
end

-- GUI
local guiParent
pcall(function() guiParent = gethui and gethui() end)
if not guiParent then
    local ok = pcall(function() local _ = game:GetService("CoreGui").Name end)
    guiParent = ok and game:GetService("CoreGui") or lp:WaitForChild("PlayerGui")
end
pcall(function() guiParent:FindFirstChild("FruitFinderGUI"):Destroy() end)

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
    btn.BackgroundColor3 = getgenv().FF_ON and Color3.fromRGB(40,170,80) or Color3.fromRGB(170,40,40)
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
    while tween.PlaybackState == Enu
