-- Standalone Blox Fruits Lite: Auto Fruit, Auto Chest, Fruit ESP, Hop if No Fruit, Speed, PVP + Auto-Rejoin/Auto-Start
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")
local UIS = game:GetService("UserInputService")
local VIM = game:GetService("VirtualInputManager")
local LP = Players.LocalPlayer

local genv = (getgenv and getgenv()) or _G
if genv.BFLiteUnload then pcall(genv.BFLiteUnload) end

local CFG_FILE = "BFLite_auto.json"

local State = {
    menuOpen = true,
    minimized = false,
    autoFruit = false,
    autoStore = false,
    fruitEsp = false,
    hopNoFruit = false,
    hopNoFruitDelay = 6,
    autoChest = false,
    speedOn = false,
    walkSpeed = 65,
    walkWater = true,
    pvpAutoAttack = false,
    pvpRange = 60,
    pvpFast = false,
    pvpAura = false,
    pvpAuraRange = 60,
    pvpLos = true,
    pvpAim = false,
    pvpAimSmooth = 0.15,
    pvpSkills = false,
    pvpIntervalMs = 250,
    pvpKeys = { Z = true, X = true, C = false, V = false, F = false },
    autoSave = true,
    autoStartOnRejoin = true,
}

local conns = {}
local loops = {}
local activeTween = nil
local waterPart = nil
local waterY = nil
local lastHitId = nil
local combo = 0
local hooked = false
local capturing = false
local hopping = false
local noFruitTimer = 0
local chestVisited = {}
local fruitEspMap = {}
local fruitSkip = setmetatable({}, { __mode = "k" })
local fruitTries = setmetatable({}, { __mode = "k" })
local setters = {}

local function trackConn(c)
    conns[#conns + 1] = c
    return c
end

local function spawnLoop(fn)
    local runner = task and task.spawn or function(f) return coroutine.wrap(f)() end
    local th = runner(function()
        while genv.BFLiteActive do
            local ok = pcall(fn)
            if not ok then task.wait(0.2) end
        end
    end)
    loops[#loops + 1] = th
    return th
end

local function hrp()
    local ch = LP.Character
    return ch and ch:FindFirstChild("HumanoidRootPart")
end

local function hum()
    local ch = LP.Character
    return ch and ch:FindFirstChildOfClass("Humanoid")
end

local function commF()
    local r = RS:FindFirstChild("Remotes")
    return r and r:FindFirstChild("CommF_")
end

local function cancelTween()
    if activeTween then
        pcall(function() activeTween:Cancel() end)
        activeTween = nil
    end
end

-- Обход: твин с нулевой скоростью и noclip без Anchor (чтобы сервер не отклонял удары/действия)
local function flyTo(pos, speed, waitArrived)
    local root = hrp()
    if not root then return end
    cancelTween()
    local spd = math.max(speed or 140, 20)
    local dist = (root.Position - pos).Magnitude
    local dur = math.clamp(dist / spd, 0.05, 60)
    local tw = TweenService:Create(root, TweenInfo.new(dur, Enum.EasingStyle.Linear), { CFrame = CFrame.new(pos) })
    activeTween = tw
    tw.Completed:Connect(function()
        if activeTween == tw then activeTween = nil end
    end)
    tw:Play()
    if waitArrived then
        task.wait(dur + 0.15)
    end
end

trackConn(RunService.Heartbeat:Connect(function()
    if activeTween then
        local root = hrp()
        if root then root.AssemblyLinearVelocity = Vector3.zero end
        local ch = LP.Character
        if ch then
            for _, part in ipairs(ch:GetDescendants()) do
                if part:IsA("BasePart") and part.CanCollide then
                    part.CanCollide = false
                end
            end
        end
    end
end))

-- Walk on Water (обход с платформой под ногами при плавании)
trackConn(RunService.Heartbeat:Connect(function()
    local root = hrp()
    local h = hum()
    if State.walkWater and root and h then
        local swimming = (h:GetState() == Enum.HumanoidStateType.Swimming)
        if swimming and not waterPart then
            waterPart = Instance.new("Part")
            waterPart.Size = Vector3.new(30, 1, 30)
            waterPart.Anchored = true
            waterPart.CanCollide = true
            waterPart.Transparency = 1
            waterPart.Parent = workspace
            waterY = root.Position.Y - 1
        end
        if waterPart and waterY then
            waterPart.Position = Vector3.new(root.Position.X, waterY, root.Position.Z)
            if root.Position.Y < waterY + 1 then
                root.CFrame = CFrame.new(root.Position.X, waterY + 3, root.Position.Z)
            end
        end
    elseif waterPart then
        waterPart:Destroy()
        waterPart = nil
        waterY = nil
    end
end))

-- Speed буст в RenderStepped, чтобы перебивать сброс от контроллера
trackConn(RunService.RenderStepped:Connect(function()
    local h = hum()
    if h and State.speedOn then
        h.WalkSpeed = State.walkSpeed
    end
end))

-- Сохранение и загрузка состояния
local function serializeState()
    return {
        autoFruit = State.autoFruit,
        autoStore = State.autoStore,
        fruitEsp = State.fruitEsp,
        hopNoFruit = State.hopNoFruit,
        hopNoFruitDelay = State.hopNoFruitDelay,
        autoChest = State.autoChest,
        speedOn = State.speedOn,
        walkSpeed = State.walkSpeed,
        walkWater = State.walkWater,
        pvpAutoAttack = State.pvpAutoAttack,
        pvpRange = State.pvpRange,
        pvpFast = State.pvpFast,
        pvpAura = State.pvpAura,
        pvpAuraRange = State.pvpAuraRange,
        pvpLos = State.pvpLos,
        pvpAim = State.pvpAim,
        pvpAimSmooth = State.pvpAimSmooth,
        pvpSkills = State.pvpSkills,
        pvpIntervalMs = State.pvpIntervalMs,
        pvpKeys = State.pvpKeys,
        autoSave = State.autoSave,
        autoStartOnRejoin = State.autoStartOnRejoin,
    }
end

local function saveState()
    if not writefile then return false end
    local ok, encoded = pcall(function() return HttpService:JSONEncode(serializeState()) end)
    if not ok then return false end
    return pcall(writefile, CFG_FILE, encoded)
end

local function applySavedState(data)
    if type(data) ~= "table" then return end
    for k, v in pairs(data) do
        if State[k] ~= nil then
            State[k] = v
        end
    end
    for key, fn in pairs(setters) do
        pcall(fn, State[key])
    end
end

local function loadState()
    if not (isfile and readfile) then return false end
    local ok, exists = pcall(isfile, CFG_FILE)
    if not (ok and exists) then return false end
    local rok, raw = pcall(readfile, CFG_FILE)
    if not (rok and raw) then return false end
    local dok, data = pcall(function() return HttpService:JSONDecode(raw) end)
    if dok and type(data) == "table" then
        applySavedState(data)
        return true
    end
    return false
end

local function markDirty()
    if State.autoSave then
        saveState()
    end
end

-- Автозапуск при перезаходе / телепорте между серверами
local function setupAutoRejoin()
    local qot = queue_on_teleport or (syn and syn.queue_on_teleport)
    if not qot then return end
    local bootstrap = [[
        if not game:IsLoaded() then game.Loaded:Wait() end
        task.wait(1.5)
        local g = (getgenv and getgenv()) or _G
        if g.BFLiteAutoStart then g.BFLiteAutoStart() end
    ]]
    pcall(qot, bootstrap)
end

-- Переход на другой сервер (с попыткой подобрать другой JobId через Roblox HTTP API, если доступно)
local function hopServer()
    if hopping or not genv.BFLiteActive then return end
    hopping = true
    cancelTween()
    setupAutoRejoin()

    local targetJobId = nil
    local req = (syn and syn.request) or (http and http.request) or http_request or request
    if req and HttpService then
        local ok, resp = pcall(function()
            return req({
                Url = ("https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100"):format(game.PlaceId),
                Method = "GET",
            })
        end)
        if ok and resp and resp.Body then
            local dok, body = pcall(function() return HttpService:JSONDecode(resp.Body) end)
            if dok and type(body) == "table" and type(body.data) == "table" then
                for _, srv in ipairs(body.data) do
                    if type(srv) == "table"
                        and srv.id
                        and tostring(srv.id) ~= tostring(game.JobId)
                        and tonumber(srv.playing) and tonumber(srv.maxPlayers)
                        and srv.playing < srv.maxPlayers then
                        targetJobId = srv.id
                        break
                    end
                end
            end
        end
    end

    if targetJobId then
        pcall(function() TeleportService:TeleportToPlaceInstance(game.PlaceId, targetJobId, LP) end)
        task.wait(2.5)
    end
    pcall(function() TeleportService:Teleport(game.PlaceId, LP) end)
    task.wait(3)
    hopping = false
end

-- FRUIT ESP + AUTO FRUIT + STORE + HOP IF NO FRUIT
local function fruitPart(tool)
    return tool:FindFirstChild("Handle") or tool:FindFirstChildWhichIsA("BasePart")
end

local function getGroundFruits()
    local list = {}
    for _, obj in ipairs(workspace:GetChildren()) do
        if obj:IsA("Tool") and (obj:GetAttribute("OriginalName") or obj.Name:find("-")) and fruitPart(obj) then
            list[#list + 1] = obj
        end
    end
    return list
end

local function clearFruitEsp()
    for _, e in pairs(fruitEspMap) do
        pcall(function()
            if e.hl then e.hl:Destroy() end
            if e.bb then e.bb:Destroy() end
        end)
    end
    fruitEspMap = {}
end

local function syncFruitEsp()
    if not State.fruitEsp then
        clearFruitEsp()
        return
    end
    local live = {}
    local root = hrp()
    for _, f in ipairs(getGroundFruits()) do
        local part = fruitPart(f)
        if part then
            live[f] = true
            local e = fruitEspMap[f]
            if not e then
                local hl = Instance.new("Highlight")
                hl.FillColor = Color3.fromRGB(120, 220, 255)
                hl.OutlineColor = Color3.fromRGB(255, 255, 255)
                hl.Adornee = part
                hl.Parent = part

                local bb = Instance.new("BillboardGui")
                bb.Size = UDim2.fromOffset(150, 20)
                bb.StudsOffset = Vector3.new(0, 2.5, 0)
                bb.AlwaysOnTop = true
                bb.Adornee = part
                bb.Parent = part

                local lbl = Instance.new("TextLabel")
                lbl.BackgroundTransparency = 1
                lbl.Size = UDim2.fromScale(1, 1)
                lbl.Font = Enum.Font.GothamBold
                lbl.TextSize = 13
                lbl.TextColor3 = Color3.fromRGB(120, 220, 255)
                lbl.TextStrokeTransparency = 0.4
                lbl.Parent = bb

                e = { hl = hl, bb = bb, lbl = lbl, part = part }
                fruitEspMap[f] = e
            end
            local d = root and math.floor((part.Position - root.Position).Magnitude) or 0
            e.lbl.Text = ("%s  %dm"):format(f.Name, d)
        end
    end
    for f, e in pairs(fruitEspMap) do
        if not live[f] then
            pcall(function()
                if e.hl then e.hl:Destroy() end
                if e.bb then e.bb:Destroy() end
            end)
            fruitEspMap[f] = nil
        end
    end
end

local function nearestFruit()
    local root = hrp()
    local bestTool, bestPart, bestDist
    for _, f in ipairs(getGroundFruits()) do
        if not fruitSkip[f] then
            local p = fruitPart(f)
            if p then
                local d = root and (p.Position - root.Position).Magnitude or 0
                if not bestDist or d < bestDist then
                    bestTool, bestPart, bestDist = f, p, d
                end
            end
        end
    end
    return bestTool, bestPart
end

local function storeHeldFruits()
    local c = commF()
    if not c then return end
    local pools = {}
    if LP.Character then pools[#pools + 1] = LP.Character end
    local bp = LP:FindFirstChild("Backpack")
    if bp then pools[#pools + 1] = bp end
    for _, pool in ipairs(pools) do
        for _, item in ipairs(pool:GetChildren()) do
            if item:IsA("Tool") then
                local orig = item:GetAttribute("OriginalName")
                if orig and tostring(orig):find("-") then
                    pcall(function() c:InvokeServer("StoreFruit", orig, item) end)
                end
            end
        end
    end
end

spawnLoop(function()
    syncFruitEsp()
    task.wait(0.5)
end)

spawnLoop(function()
    if not State.autoFruit then
        noFruitTimer = 0
        task.wait(0.4)
        return
    end
    local f, part = nearestFruit()
    if f and part then
        noFruitTimer = 0
        fruitTries[f] = (fruitTries[f] or 0) + 1
        if fruitTries[f] > 6 then
            fruitSkip[f] = true
        else
            flyTo(part.Position, 160, true)
        end
        task.wait(0.35)
    else
        if State.hopNoFruit then
            noFruitTimer = noFruitTimer + 0.8
            if noFruitTimer >= math.max(tonumber(State.hopNoFruitDelay) or 6, 1) then
                noFruitTimer = 0
                hopServer()
                return
            end
        else
            noFruitTimer = 0
        end
        task.wait(0.8)
    end
end)

spawnLoop(function()
    if not State.autoStore then
        task.wait(0.8)
        return
    end
    storeHeldFruits()
    task.wait(2)
end)

-- AUTO CHEST
local function getChests()
    local list = {}
    for _, d in ipairs(workspace:GetDescendants()) do
        if d:IsA("Model") and (d.Name:match("^Chest%d*$") or d.Name == "SilverChest") and not chestVisited[d] then
            local ok, piv = pcall(function() return d:GetPivot().Position end)
            if ok and piv then
                list[#list + 1] = { model = d, pos = piv }
            end
        end
    end
    return list
end

spawnLoop(function()
    if not State.autoChest then
        task.wait(0.4)
        return
    end
    local root = hrp()
    if not root then
        task.wait(0.6)
        return
    end
    local chests = getChests()
    if #chests == 0 then
        chestVisited = {}
        task.wait(2.5)
        return
    end
    table.sort(chests, function(a, b)
        return (a.pos - root.Position).Magnitude < (b.pos - root.Position).Magnitude
    end)
    local target = chests[1]
    flyTo(target.pos + Vector3.new(0, 3, 0), 150, true)
    chestVisited[target.model] = true
    task.wait(1.2)
end)

-- PVP (Attack, Aura, hitId capture, Aimbot, Auto Skills)
local function getCombatRemotes()
    local mods = RS:FindFirstChild("Modules")
    local net = mods and mods:FindFirstChild("Net")
    if not net then return end
    return net:FindFirstChild("RE/RegisterAttack"), net:FindFirstChild("RE/RegisterHit")
end

local function isFishingRod(tool)
    if not tool then return false end
    local tip = tool.ToolTip
    return (tip and (tostring(tip):find("Fishing") or tostring(tip):find("Rod"))) or tool.Name:find("Rod") ~= nil
end

local function ensureNotRod()
    local ch = LP.Character
    local eq = ch and ch:FindFirstChildOfClass("Tool")
    if eq and isFishingRod(eq) then
        local h = ch:FindFirstChildOfClass("Humanoid")
        if h then pcall(function() h:UnequipTools() end) end
    end
end

local function installHitCapture()
    if hooked then return end
    if not (hookmetamethod and getnamecallmethod and checkcaller and newcclosure) then return end
    local _, regHit = getCombatRemotes()
    capturing = true
    local old
    old = hookmetamethod(game, "__namecall", newcclosure(function(self, ...)
        if capturing and not checkcaller() and getnamecallmethod() == "FireServer" and self == regHit then
            local a = table.pack(...)
            if a[4] ~= nil then
                lastHitId = a[4]
            elseif a.n == 1 and type(a[1]) == "string" then
                lastHitId = a[1]
            end
        end
        return old(self, ...)
    end))
    hooked = true
end

installHitCapture()

local function hasLos(fromPos, part, ignoreModel)
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { LP.Character, ignoreModel }
    return workspace:Raycast(fromPos, part.Position - fromPos, params) == nil
end

local function nearestPlayerChar(maxRange)
    local root = hrp()
    if not root then return end
    local best, bestDist
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP and plr.Character then
            local ph = plr.Character:FindFirstChild("HumanoidRootPart")
            local pHum = plr.Character:FindFirstChildOfClass("Humanoid")
            if ph and pHum and pHum.Health > 0 then
                local d = (ph.Position - root.Position).Magnitude
                if (not maxRange or d <= maxRange) and (not bestDist or d < bestDist) then
                    best, bestDist = plr.Character, d
                end
            end
        end
    end
    return best
end

local function attackChar(targetChar)
    ensureNotRod()
    local regAtk, regHit = getCombatRemotes()
    if not (regAtk and regHit and targetChar) then return end
    local part = targetChar:FindFirstChild("HumanoidRootPart") or targetChar.PrimaryPart or targetChar:FindFirstChildWhichIsA("BasePart")
    if not part then return end
    combo = (combo % 4) + 1
    regAtk:FireServer(0.4, combo)
    regHit:FireServer(part, {}, nil, lastHitId)
end

local function attackManyChars(list)
    ensureNotRod()
    local regAtk, regHit = getCombatRemotes()
    if not (regAtk and regHit) or #list == 0 then return end
    combo = (combo % 4) + 1
    regAtk:FireServer(0.4, combo)
    for _, ch in ipairs(list) do
        local part = ch:FindFirstChild("HumanoidRootPart") or ch.PrimaryPart
        if part then
            regHit:FireServer(part, {}, nil, lastHitId)
        end
    end
end

spawnLoop(function()
    if not State.pvpAutoAttack then
        task.wait(0.2)
        return
    end
    local root = hrp()
    if root then
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LP and plr.Character then
                local ph = plr.Character:FindFirstChild("HumanoidRootPart")
                local pHum = plr.Character:FindFirstChildOfClass("Humanoid")
                if ph and pHum and pHum.Health > 0 and (ph.Position - root.Position).Magnitude <= State.pvpRange then
                    attackChar(plr.Character)
                end
            end
        end
    end
    task.wait(State.pvpFast and 0.08 or 0.18)
end)

spawnLoop(function()
    if not State.pvpAura then
        task.wait(0.2)
        return
    end
    local root = hrp()
    if root then
        local targets = {}
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LP and plr.Character then
                local ph = plr.Character:FindFirstChild("HumanoidRootPart")
                local pHum = plr.Character:FindFirstChildOfClass("Humanoid")
                if ph and pHum and pHum.Health > 0 and (ph.Position - root.Position).Magnitude <= State.pvpAuraRange then
                    if not State.pvpLos or hasLos(root.Position, ph, plr.Character) then
                        targets[#targets + 1] = plr.Character
                    end
                end
            end
        end
        attackManyChars(targets)
    end
    task.wait(State.pvpFast and 0.08 or 0.18)
end)

spawnLoop(function()
    if not State.pvpSkills then
        task.wait(0.25)
        return
    end
    for _, keyName in ipairs({ "Z", "X", "C", "V", "F" }) do
        if not State.pvpSkills then break end
        if State.pvpKeys[keyName] then
            local kc = Enum.KeyCode[keyName]
            if kc then
                pcall(function()
                    VIM:SendKeyEvent(true, kc, false, game)
                    task.wait(0.03)
                    VIM:SendKeyEvent(false, kc, false, game)
                end)
            end
        end
    end
    task.wait(math.max((State.pvpIntervalMs or 250) / 1000, 0.08))
end)

trackConn(RunService.RenderStepped:Connect(function()
    if not State.pvpAim then return end
    local cam = workspace.CurrentCamera
    local ch = nearestPlayerChar(250)
    local ph = ch and ch:FindFirstChild("HumanoidRootPart")
    if cam and ph then
        cam.CFrame = cam.CFrame:Lerp(CFrame.lookAt(cam.CFrame.Position, ph.Position), State.pvpAimSmooth)
    end
end))

-- ПРОСТОЕ МЕНЮ (Auto / PVP / Save)
local host = (gethui and gethui()) or game:GetService("CoreGui")
local gui = Instance.new("ScreenGui")
gui.Name = "BFLiteUI"
gui.ResetOnSpawn = false
gui.IgnoreGuiInset = true
gui.Parent = host

local function makeCorner(inst, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r or 6)
    c.Parent = inst
    return c
end

local rootFrame = Instance.new("Frame")
rootFrame.Size = UDim2.fromOffset(420, 320)
rootFrame.Position = UDim2.fromScale(0.5, 0.5)
rootFrame.AnchorPoint = Vector2.new(0.5, 0.5)
rootFrame.BackgroundColor3 = Color3.fromRGB(28, 28, 32)
rootFrame.BorderSizePixel = 0
rootFrame.Parent = gui
makeCorner(rootFrame, 8)

local topBar = Instance.new("Frame")
topBar.Size = UDim2.new(1, 0, 0, 36)
topBar.BackgroundColor3 = Color3.fromRGB(38, 38, 44)
topBar.BorderSizePixel = 0
topBar.Parent = rootFrame
makeCorner(topBar, 8)

local titleLbl = Instance.new("TextLabel")
titleLbl.Text = "BF Lite"
titleLbl.Font = Enum.Font.GothamBold
titleLbl.TextSize = 14
titleLbl.TextColor3 = Color3.fromRGB(235, 60, 75)
titleLbl.TextXAlignment = Enum.TextXAlignment.Left
titleLbl.BackgroundTransparency = 1
titleLbl.Size = UDim2.new(1, -90, 1, 0)
titleLbl.Position = UDim2.fromOffset(12, 0)
titleLbl.Parent = topBar

local function makeTopBtn(txt, xOff, col)
    local b = Instance.new("TextButton")
    b.Text = txt
    b.Font = Enum.Font.GothamBold
    b.TextSize = 12
    b.TextColor3 = Color3.new(1, 1, 1)
    b.BackgroundColor3 = col
    b.BorderSizePixel = 0
    b.Size = UDim2.fromOffset(24, 22)
    b.Position = UDim2.new(1, xOff, 0.5, -11)
    b.Parent = topBar
    makeCorner(b, 5)
    return b
end

local minBtn = makeTopBtn("-", -56, Color3.fromRGB(90, 90, 100))
local offBtn = makeTopBtn("X", -28, Color3.fromRGB(190, 55, 65))

-- Перетаскивание окна
do
    local dragging, dragStart, startPos
    trackConn(topBar.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            dragging, dragStart, startPos = true, inp.Position, rootFrame.Position
        end
    end))
    trackConn(UIS.InputChanged:Connect(function(inp)
        if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement or inp.UserInputType == Enum.UserInputType.Touch) then
            local delta = inp.Position - dragStart
            rootFrame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
        end
    end))
    trackConn(UIS.InputEnded:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1 or inp.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end))
end

local body = Instance.new("Frame")
body.Size = UDim2.new(1, 0, 1, -36)
body.Position = UDim2.fromOffset(0, 36)
body.BackgroundTransparency = 1
body.Parent = rootFrame

local tabBar = Instance.new("Frame")
tabBar.Size = UDim2.new(1, 0, 0, 32)
tabBar.BackgroundColor3 = Color3.fromRGB(33, 33, 38)
tabBar.BorderSizePixel = 0
tabBar.Parent = body

local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.Padding = UDim.new(0, 6)
tabLayout.Parent = tabBar

local tabPad = Instance.new("UIPadding")
tabPad.PaddingLeft = UDim.new(0, 8)
tabPad.PaddingTop = UDim.new(0, 4)
tabPad.Parent = tabBar

local pagesWrap = Instance.new("Frame")
pagesWrap.Size = UDim2.new(1, 0, 1, -32)
pagesWrap.Position = UDim2.fromOffset(0, 32)
pagesWrap.BackgroundTransparency = 1
pagesWrap.Parent = body

local pages = {}
local tabBtns = {}

local function selectTab(name)
    for n, pg in pairs(pages) do
        pg.Visible = (n == name)
    end
    for n, tb in pairs(tabBtns) do
        tb.BackgroundColor3 = (n == name) and Color3.fromRGB(214, 48, 60) or Color3.fromRGB(50, 50, 58)
    end
end

local function createPage(name, order)
    local tb = Instance.new("TextButton")
    tb.Text = name
    tb.Font = Enum.Font.GothamBold
    tb.TextSize = 12
    tb.TextColor3 = Color3.new(1, 1, 1)
    tb.BackgroundColor3 = Color3.fromRGB(50, 50, 58)
    tb.BorderSizePixel = 0
    tb.Size = UDim2.fromOffset(90, 24)
    tb.LayoutOrder = order
    tb.Parent = tabBar
    makeCorner(tb, 5)
    tabBtns[name] = tb

    local sf = Instance.new("ScrollingFrame")
    sf.Size = UDim2.new(1, 0, 1, 0)
    sf.BackgroundTransparency = 1
    sf.BorderSizePixel = 0
    sf.ScrollBarThickness = 3
    sf.CanvasSize = UDim2.new()
    sf.AutomaticCanvasSize = Enum.AutomaticSize.Y
    sf.Visible = false
    sf.Parent = pagesWrap
    pages[name] = sf

    local ll = Instance.new("UIListLayout")
    ll.Padding = UDim.new(0, 6)
    ll.SortOrder = Enum.SortOrder.LayoutOrder
    ll.Parent = sf

    local pad = Instance.new("UIPadding")
    pad.PaddingTop = UDim.new(0, 8)
    pad.PaddingLeft = UDim.new(0, 10)
    pad.PaddingRight = UDim.new(0, 10)
    pad.PaddingBottom = UDim.new(0, 8)
    pad.Parent = sf

    tb.MouseButton1Click:Connect(function() selectTab(name) end)
    return sf
end

local function addToggle(page, label, stateKey, onChange)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 32)
    row.BackgroundColor3 = Color3.fromRGB(40, 40, 46)
    row.BorderSizePixel = 0
    row.Parent = page
    makeCorner(row, 6)

    local lbl = Instance.new("TextLabel")
    lbl.Text = label
    lbl.Font = Enum.Font.Gotham
    lbl.TextSize = 12
    lbl.TextColor3 = Color3.fromRGB(238, 238, 242)
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.BackgroundTransparency = 1
    lbl.Size = UDim2.new(1, -76, 1, 0)
    lbl.Position = UDim2.fromOffset(10, 0)
    lbl.Parent = row

    local btn = Instance.new("TextButton")
    btn.Font = Enum.Font.GothamBold
    btn.TextSize = 11
    btn.TextColor3 = Color3.new(1, 1, 1)
    btn.BorderSizePixel = 0
    btn.Size = UDim2.fromOffset(56, 22)
    btn.Position = UDim2.new(1, -64, 0.5, -11)
    btn.Parent = row
    makeCorner(btn, 5)

    local function syncVisual(val)
        val = val and true or false
        State[stateKey] = val
        btn.Text = val and "ON" or "OFF"
        btn.BackgroundColor3 = val and Color3.fromRGB(55, 165, 95) or Color3.fromRGB(95, 95, 105)
    end

    setters[stateKey] = function(val)
        syncVisual(val)
        if onChange then onChange(val) end
    end

    btn.MouseButton1Click:Connect(function()
        local nextVal = not State[stateKey]
        syncVisual(nextVal)
        if onChange then onChange(nextVal) end
        markDirty()
    end)

    syncVisual(State[stateKey])
end

local function addNumberBox(page, label, stateKey, minVal, maxVal, onChange)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 32)
    row.BackgroundColor3 = Color3.fromRGB(40, 40, 46)
    row.BorderSizePixel = 0
    row.Parent = page
    makeCorner(row, 6)

    local lbl = Instance.new("TextLabel")
    lbl.Text = label
    lbl.Font = Enum.Font.Gotham
    lbl.TextSize = 12
    lbl.TextColor3 = Color3.fromRGB(238, 238, 242)
    lbl.TextXAlignment = Enum.TextXAlignment.Left
    lbl.BackgroundTransparency = 1
    lbl.Size = UDim2.new(1, -86, 1, 0)
    lbl.Position = UDim2.fromOffset(10, 0)
    lbl.Parent = row

    local box = Instance.new("TextBox")
    box.Text = tostring(State[stateKey])
    box.Font = Enum.Font.GothamBold
    box.TextSize = 12
    box.TextColor3 = Color3.new(1, 1, 1)
    box.BackgroundColor3 = Color3.fromRGB(58, 58, 66)
    box.BorderSizePixel = 0
    box.Size = UDim2.fromOffset(66, 22)
    box.Position = UDim2.new(1, -74, 0.5, -11)
    box.ClearTextOnFocus = false
    box.Parent = row
    makeCorner(box, 5)

    local function applyNum(raw)
        local n = tonumber(raw)
        if not n then
            box.Text = tostring(State[stateKey])
            return
        end
        n = math.clamp(n, minVal, maxVal)
        State[stateKey] = n
        box.Text = tostring(n)
        if onChange then onChange(n) end
    end

    setters[stateKey] = function(val)
        State[stateKey] = val
        box.Text = tostring(val)
        if onChange then onChange(val) end
    end

    box.FocusLost:Connect(function()
        applyNum(box.Text)
        markDirty()
    end)
end

local autoPage = createPage("Auto", 1)
local pvpPage = createPage("PVP", 2)
local cfgPage = createPage("Save", 3)
selectTab("Auto")

-- Вкладка Auto: Fruit, ESP, Hop if No Fruit, Chest, Speed
addToggle(autoPage, "Auto Fruit (сбор с земли)", "autoFruit", function(on)
    noFruitTimer = 0
    if not on then cancelTween() end
end)
addToggle(autoPage, "Auto Store Fruit (в инвентарь)", "autoStore", nil)
addToggle(autoPage, "Fruit ESP (подсветка фруктов)", "fruitEsp", function(on)
    if not on then clearFruitEsp() else syncFruitEsp() end
end)
addToggle(autoPage, "Hop если нет фрукта", "hopNoFruit", function(on)
    noFruitTimer = 0
    if on then setupAutoRejoin() end
end)
addNumberBox(autoPage, "Задержка до Hop сек (1-60)", "hopNoFruitDelay", 1, 60, nil)
addToggle(autoPage, "Auto Chest (сбор сундуков)", "autoChest", function(on)
    if not on then cancelTween() end
end)
addToggle(autoPage, "Speed Boost", "speedOn", function(on)
    local h = hum()
    if h and not on then h.WalkSpeed = 16 end
end)
addNumberBox(autoPage, "Walk Speed (16-300)", "walkSpeed", 16, 300, nil)
addToggle(autoPage, "Walk on Water", "walkWater", function(on)
    if not on and waterPart then
        waterPart:Destroy()
        waterPart = nil
        waterY = nil
    end
end)

-- Вкладка PVP
addToggle(pvpPage, "PVP Auto Attack (игроки рядом)", "pvpAutoAttack", nil)
addNumberBox(pvpPage, "PVP Range (10-200)", "pvpRange", 10, 200, nil)
addToggle(pvpPage, "Fast Attack (мин. задержка)", "pvpFast", nil)
addToggle(pvpPage, "Kill Aura (игроки в радиусе)", "pvpAura", nil)
addNumberBox(pvpPage, "Aura Range (10-200)", "pvpAuraRange", 10, 200, nil)
addToggle(pvpPage, "Line of Sight (проверка стен)", "pvpLos", nil)
addToggle(pvpPage, "Aimbot (наводка камеры)", "pvpAim", nil)
addToggle(pvpPage, "Auto Skills (Z / X)", "pvpSkills", nil)
addNumberBox(pvpPage, "Skills Interval ms (100-1000)", "pvpIntervalMs", 100, 1000, nil)

-- Вкладка Save / Auto-Rejoin
addToggle(cfgPage, "Автосохранение при переключении", "autoSave", function(on)
    if on then saveState() end
end)
addToggle(cfgPage, "Автозапуск при перезаходе", "autoStartOnRejoin", function(on)
    if on then setupAutoRejoin() end
end)

local saveNowBtn = Instance.new("TextButton")
saveNowBtn.Text = "Сохранить сейчас"
saveNowBtn.Font = Enum.Font.GothamBold
saveNowBtn.TextSize = 12
saveNowBtn.TextColor3 = Color3.new(1, 1, 1)
saveNowBtn.BackgroundColor3 = Color3.fromRGB(214, 48, 60)
saveNowBtn.BorderSizePixel = 0
saveNowBtn.Size = UDim2.new(1, 0, 0, 32)
saveNowBtn.Parent = cfgPage
makeCorner(saveNowBtn, 6)
saveNowBtn.MouseButton1Click:Connect(function()
    saveState()
    setupAutoRejoin()
end)

-- Кнопки свернуть и выключить скрипт
minBtn.MouseButton1Click:Connect(function()
    State.minimized = not State.minimized
    body.Visible = not State.minimized
    rootFrame.Size = State.minimized and UDim2.fromOffset(420, 36) or UDim2.fromOffset(420, 320)
end)

local function fullUnload()
    genv.BFLiteActive = false
    capturing = false
    cancelTween()
    clearFruitEsp()
    if waterPart then
        waterPart:Destroy()
        waterPart = nil
    end
    local h = hum()
    if h then h.WalkSpeed = 16 end
    for _, c in ipairs(conns) do
        pcall(function() c:Disconnect() end)
    end
    conns = {}
    for _, th in ipairs(loops) do
        if task and task.cancel then pcall(task.cancel, th) end
    end
    loops = {}
    if gui then pcall(function() gui:Destroy() end) end
end

offBtn.MouseButton1Click:Connect(fullUnload)
genv.BFLiteUnload = fullUnload
genv.BFLiteActive = true

-- Горячая клавиша RightShift: скрыть/показать меню (не выключая функции)
trackConn(UIS.InputBegan:Connect(function(inp, gpe)
    if not gpe and inp.KeyCode == Enum.KeyCode.RightShift then
        State.menuOpen = not State.menuOpen
        gui.Enabled = State.menuOpen
    end
end))

-- Загрузка сохранённых настроек и постановка автозапуска при перезаходе
loadState()
if State.autoStartOnRejoin then
    setupAutoRejoin()
end
genv.BFLiteAutoStart = function()
    loadState()
    if State.autoStartOnRejoin then
        setupAutoRejoin()
    end
end
