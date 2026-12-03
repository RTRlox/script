repeat task.wait() until game:IsLoaded()

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local LocalPlayer = Players.LocalPlayer
local PlaceId = game.PlaceId

local State = {
    Fly = true,
    AutoStore = true,
    DropDup = true,
    AutoRoll = true,
    AutoHop = true,
    FlySpeed = 185,
    HopTime = 300
}

local ignoredUntil = {}
local hopping = false
local busyFlying = false
local tried = { [game.JobId] = true }

local function comm()
    local r = ReplicatedStorage:FindFirstChild("Remotes")
    return r and r:FindFirstChild("CommF_")
end

task.spawn(function()
    while not LocalPlayer.Character do
        pcall(function() comm():InvokeServer("SetTeam", "Pirates") end)
        task.wait(1)
    end
end)

repeat task.wait() until LocalPlayer.Character and LocalPlayer.Character:FindFirstChild("HumanoidRootPart")

local function isIgnored(name)
    local t = ignoredUntil[name]
    if not t then return false end
    if os.clock() < t then return true end
    ignoredUntil[name] = nil
    return false
end

local function getHeldFruit()
    local c = LocalPlayer.Character
    local b = LocalPlayer:FindFirstChild("Backpack")
    for _, container in ipairs({ c, b }) do
        if container then
            for _, item in ipairs(container:GetChildren()) do
                if item:IsA("Tool") and string.find(item.Name, "Fruit") then
                    return item
                end
            end
        end
    end
    return nil
end

local function dropFruit(tool)
    if not tool or not tool.Parent then return end
    ignoredUntil[tool.Name] = os.clock() + 30
    local c = LocalPlayer.Character
    local h = c and c:FindFirstChildOfClass("Humanoid")
    if h and tool.Parent ~= c then
        pcall(function() h:EquipTool(tool) end)
        task.wait(0.25)
    end
    pcall(function() comm():InvokeServer("Drop", tool.Name) end)
    task.wait(0.2)
    if tool and tool.Parent == c then
        pcall(function() tool.Parent = workspace end)
    end
end

local function findFruit()
    for _, o in ipairs(workspace:GetChildren()) do
        if string.find(o.Name, "Fruit") and not isIgnored(o.Name) then
            local part = o:FindFirstChild("Handle") or (o:IsA("BasePart") and o)
            if part then return part.CFrame end
        end
    end
    return nil
end

local function smoothFlyTo(targetCF)
    if busyFlying or hopping then return end
    local c = LocalPlayer.Character
    local hrp = c and c:FindFirstChild("HumanoidRootPart")
    local hum = c and c:FindFirstChildOfClass("Humanoid")
    if not hrp or not hum then return end

    busyFlying = true

    local bv = Instance.new("BodyVelocity")
    bv.MaxForce = Vector3.new(1e5, 1e5, 1e5)
    bv.Velocity = Vector3.zero
    bv.Parent = hrp

    local noclip = RunService.Stepped:Connect(function()
        if c then
            for _, p in ipairs(c:GetDescendants()) do
                if p:IsA("BasePart") then p.CanCollide = false end
            end
            hrp.AssemblyLinearVelocity = Vector3.zero
            hrp.AssemblyAngularVelocity = Vector3.zero
        end
    end)

    local goalCF = targetCF + Vector3.new(0, 1.5, 0)
    local dist = (hrp.Position - goalCF.Position).Magnitude
    local spd = math.clamp(State.FlySpeed, 80, 260)
    local steps = math.max(1, math.ceil(dist / 250))

    for i = 1, steps do
        if not hrp.Parent or not State.Fly or hopping then break end
        local pos = (i == steps) and goalCF.Position or hrp.Position:Lerp(goalCF.Position, i / steps)
        local segDist = (hrp.Position - pos).Magnitude
        local dur = math.clamp(segDist / spd, 0.15, 10)
        local tw = TweenService:Create(hrp, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = CFrame.new(pos
                    
