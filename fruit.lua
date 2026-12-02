--[[
    VITIN MENU 2.0 MAX
    Interface Lua para uso em um LocalScript no Roblox Studio.
    Também tenta usar gethui() quando disponível em ambientes de teste.
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TeleportService = game:GetService("TeleportService")
local HttpService = game:GetService("HttpService")

local player = Players.LocalPlayer
if not player then
    warn("Vitin Menu 2.0: execute como script do cliente.")
    return
end

local genv = (typeof(getgenv) == "function" and getgenv()) or _G
local ANIME_IMAGE_ID = "rbxassetid://130138821388871"
local SLEEP_CONFIG_FILE = "VitinMenu20MAX_SleepConfig.json"
local REJOIN_INTERVAL = 120 -- 2 minutos

local function getGuiParent()
    if typeof(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok and hui then return hui end
    end
    local playerGui = player:FindFirstChildOfClass("PlayerGui") or player:WaitForChild("PlayerGui")
    return playerGui
end

local guiParent = getGuiParent()
local old = guiParent:FindFirstChild("VitinMenu20MAX")
if old then old:Destroy() end

local C = {
    black = Color3.fromRGB(5, 5, 12),
    panel = Color3.fromRGB(12, 10, 23),
    panel2 = Color3.fromRGB(22, 15, 39),
    row = Color3.fromRGB(27, 23, 43),
    purple = Color3.fromRGB(157, 35, 255),
    purple2 = Color3.fromRGB(95, 25, 190),
    pink = Color3.fromRGB(255, 42, 190),
    blue = Color3.fromRGB(33, 145, 255),
    white = Color3.fromRGB(247, 242, 255),
    muted = Color3.fromRGB(181, 169, 203),
    green = Color3.fromRGB(38, 225, 90),
    yellow = Color3.fromRGB(255, 218, 45),
    red = Color3.fromRGB(255, 60, 80),
}

local function make(className, props, parent)
    local obj = Instance.new(className)
    for k, v in pairs(props or {}) do obj[k] = v end
    obj.Parent = parent
    return obj
end

local function round(obj, radius)
    make("UICorner", {CornerRadius = UDim.new(0, radius or 10)}, obj)
end

local function outline(obj, color, thickness, transparency)
    return make("UIStroke", {
        Color = color or C.purple,
        Thickness = thickness or 1,
        Transparency = transparency or 0,
        ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
    }, obj)
end

local function gradient(obj, colors, rotation)
    local points = {}
    for i, color in ipairs(colors) do
        points[#points + 1] = ColorSequenceKeypoint.new((i - 1) / (#colors - 1), color)
    end
    return make("UIGradient", {Color = ColorSequence.new(points), Rotation = rotation or 0}, obj)
end

local function tw(obj, duration, props, style, direction)
    local t = TweenService:Create(obj, TweenInfo.new(duration, style or Enum.EasingStyle.Quint, direction or Enum.EasingDirection.Out), props)
    t:Play()
    return t
end

-- Persistência do estado para автовключение при перезаходе
local function loadSleepConfig()
    local cfg = { autoRejoin = false, autoFruitSelect = false, selectedFruit = "Qualquer" }
    if typeof(isfile) == "function" and typeof(readfile) == "function" then
        local okFile, exists = pcall(isfile, SLEEP_CONFIG_FILE)
        if okFile and exists then
            local okRead, raw = pcall(readfile, SLEEP_CONFIG_FILE)
            if okRead and type(raw) == "string" and raw ~= "" then
                local okDecode, decoded = pcall(function() return HttpService:JSONDecode(raw) end)
                if okDecode and type(decoded) == "table" then
                    if type(decoded.autoRejoin) == "boolean" then cfg.autoRejoin = decoded.autoRejoin end
                    if type(decoded.autoFruitSelect) == "boolean" then cfg.autoFruitSelect = decoded.autoFruitSelect end
                    if type(decoded.selectedFruit) == "string" and decoded.selectedFruit ~= "" then
                        cfg.selectedFruit = decoded.selectedFruit
                    end
                    return cfg
                end
            end
        end
    end
    if type(genv.__VITIN_SLEEP_CFG) == "table" then
        for k, v in pairs(genv.__VITIN_SLEEP_CFG) do cfg[k] = v end
    end
    return cfg
end

local function saveSleepConfig(cfg)
    genv.__VITIN_SLEEP_CFG = {
        autoRejoin = cfg.autoRejoin == true,
        autoFruitSelect = cfg.autoFruitSelect == true,
        selectedFruit = cfg.selectedFruit or "Qualquer",
    }
    if typeof(writefile) == "function" then
        local okEncode, encoded = pcall(function() return HttpService:JSONEncode(genv.__VITIN_SLEEP_CFG) end)
        if okEncode then
            pcall(writefile, SLEEP_CONFIG_FILE, encoded)
        end
    end
end

local sleepCfg = loadSleepConfig()

local gui = make("ScreenGui", {
    Name = "VitinMenu20MAX",
    ResetOnSpawn = false,
    IgnoreGuiInset = true,
    DisplayOrder = 999,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
}, guiParent)

-- Botão flutuante V (celular e acesso rápido)
local floating = make("TextButton", {
    Name = "VitinOpenButton",
    AnchorPoint = Vector2.new(1, 1),
    Position = UDim2.new(1, -22, 1, -24),
    Size = UDim2.fromOffset(54, 54),
    BackgroundColor3 = C.purple,
    Text = "V",
    TextColor3 = C.white,
    TextSize = 25,
    Font = Enum.Font.GothamBlack,
    AutoButtonColor = false,
    Visible = true,
    ZIndex = 100,
}, gui)
round(floating, 18)
gradient(floating, {C.pink, C.purple, C.blue}, 25)
outline(floating, Color3.fromRGB(255, 210, 255), 1.5, 0.12)

-- Janela principal
local main = make("Frame", {
    Name = "MainWindow",
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    Size = UDim2.fromScale(0.84, 0.78),
    BackgroundColor3 = C.black,
    BorderSizePixel = 0,
    Visible = true,
    ClipsDescendants = true,
    ZIndex = 2,
}, gui)
round(main, 17)
outline(main, C.pink, 2, 0.05)
make("UISizeConstraint", {MinSize = Vector2.new(760, 500), MaxSize = Vector2.new(1450, 900)}, main)

local outerGlow = make("Frame", {
    Name = "NeonTopLine",
    Size = UDim2.new(1, 0, 0, 4),
    BackgroundColor3 = C.pink,
    BorderSizePixel = 0,
    ZIndex = 20,
}, main)
gradient(outerGlow, {C.pink, C.purple, C.blue, C.pink}, 0)

-- Cabeçalho
local header = make("Frame", {
    Name = "Header",
    Size = UDim2.new(1, 0, 0.235, 0),
    BackgroundColor3 = Color3.fromRGB(13, 5, 27),
    BorderSizePixel = 0,
    ZIndex = 3,
}, main)
gradient(header, {Color3.fromRGB(8, 5, 18), Color3.fromRGB(30, 8, 53), Color3.fromRGB(9, 8, 25)}, 0)

local smokeLayer = make("Frame", {
    Name = "PurpleSmokeLayer",
    Size = UDim2.fromScale(1, 1),
    BackgroundTransparency = 1,
    ClipsDescendants = true,
    ZIndex = 4,
}, header)

local smokeSpecs = {
    {x = 0.43, y = 0.73, w = 0.15, h = 0.30, dx = 0.045, dy = -0.10, duration = 4.8, delay = 0.0},
    {x = 0.57, y = 0.82, w = 0.18, h = 0.34, dx = -0.035, dy = -0.12, duration = 5.7, delay = 0.6},
    {x = 0.70, y = 0.73, w = 0.16, h = 0.32, dx = 0.035, dy = -0.09, duration = 5.2, delay = 1.1},
    {x = 0.84, y = 0.68, w = 0.20, h = 0.38, dx = -0.045, dy = -0.11, duration = 6.1, delay = 0.3},
    {x = 0.94, y = 0.83, w = 0.13, h = 0.28, dx = -0.030, dy = -0.08, duration = 4.6, delay = 1.4},
    {x = 0.34, y = 0.88, w = 0.13, h = 0.25, dx = 0.035, dy = -0.08, duration = 5.5, delay = 0.9},
}

for i, spec in ipairs(smokeSpecs) do
    local puff = make("Frame", {
        Name = "PurpleSmokePuff" .. i,
        AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(spec.x, spec.y),
        Size = UDim2.fromScale(spec.w, spec.h),
        BackgroundColor3 = Color3.fromRGB(157, 55, 255),
        BackgroundTransparency = 0.60,
        BorderSizePixel = 0,
        ZIndex = 4,
    }, smokeLayer)
    round(puff, 999)
    local puffGradient = make("UIGradient", {
        Rotation = 35 + i * 13,
        Color = ColorSequence.new({
            ColorSequenceKeypoint.new(0, Color3.fromRGB(83, 20, 173)),
            ColorSequenceKeypoint.new(0.5, Color3.fromRGB(190, 105, 255)),
            ColorSequenceKeypoint.new(1, Color3.fromRGB(105, 35, 220)),
        }),
        Transparency = NumberSequence.new({
            NumberSequenceKeypoint.new(0, 0.18),
            NumberSequenceKeypoint.new(0.5, 0.48),
            NumberSequenceKeypoint.new(1, 0.12),
        }),
    }, puff)

    task.delay(spec.delay, function()
        if not puff.Parent then return end
        local drift = TweenInfo.new(spec.duration, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
        TweenService:Create(puff, drift, {
            Position = UDim2.fromScale(spec.x + spec.dx, spec.y + spec.dy),
            Size = UDim2.fromScale(spec.w * 1.22, spec.h * 1.16),
            BackgroundTransparency = 0.76,
        }):Play()
        TweenService:Create(puffGradient, TweenInfo.new(
            spec.duration * 1.35, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true
        ), {Rotation = puffGradient.Rotation + 95}):Play()
    end)
end

make("TextLabel", {
    Position = UDim2.new(0.018, 0, 0.10, 0),
    Size = UDim2.new(0.08, 0, 0.70, 0),
    BackgroundTransparency = 1,
    Text = "♛",
    TextColor3 = C.pink,
    TextSize = 58,
    Font = Enum.Font.GothamBlack,
    ZIndex = 5,
}, header)

local title = make("TextLabel", {
    Position = UDim2.new(0.105, 0, 0.12, 0),
    Size = UDim2.new(0.42, 0, 0.48, 0),
    BackgroundTransparency = 1,
    Text = "VITIN MENU 2.0",
    TextColor3 = C.white,
    TextSize = 38,
    Font = Enum.Font.GothamBlack,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 5,
}, header)
gradient(title, {C.white, C.pink, C.purple, C.blue}, 0)

make("TextLabel", {
    Position = UDim2.new(0.29, 0, 0.59, 0),
    Size = UDim2.new(0.23, 0, 0.23, 0),
    BackgroundTransparency = 1,
    Text = "Blox Fruits  •  MAX EDITION",
    TextColor3 = C.white,
    TextSize = 15,
    Font = Enum.Font.GothamMedium,
    TextXAlignment = Enum.TextXAlignment.Center,
    ZIndex = 5,
}, header)

make("TextLabel", {
    Position = UDim2.new(0.53, 0, 0.16, 0),
    Size = UDim2.new(0.22, 0, 0.65, 0),
    BackgroundTransparency = 1,
    Text = "\"SONHE ALTO, SEJA FORTE\nE NUNCA DESISTA.\"\n— VITIN",
    TextColor3 = Color3.fromRGB(238, 218, 255),
    TextSize = 14,
    Font = Enum.Font.GothamBold,
    TextWrapped = true,
    TextXAlignment = Enum.TextXAlignment.Center,
    ZIndex = 5,
}, header)

make("ImageLabel", {
    Name = "AnimeArtwork",
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -5, 0, 3),
    Size = UDim2.new(0.29, 0, 1.35, 0),
    BackgroundTransparency = 1,
    Image = ANIME_IMAGE_ID,
    ImageTransparency = ANIME_IMAGE_ID == "" and 1 or 0.04,
    ScaleType = Enum.ScaleType.Crop,
    ZIndex = 4,
}, header)

local artFallback = make("Frame", {
    Name = "AnimeGlowFallback",
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, 0, 0, 0),
    Size = UDim2.new(0.30, 0, 1, 0),
    BackgroundColor3 = C.purple2,
    BackgroundTransparency = ANIME_IMAGE_ID == "" and 0.25 or 1,
    BorderSizePixel = 0,
    ZIndex = 3,
}, header)
gradient(artFallback, {Color3.fromRGB(20, 5, 40), C.purple, C.pink}, 20)

local close = make("TextButton", {
    Name = "Close",
    AnchorPoint = Vector2.new(1, 0),
    Position = UDim2.new(1, -12, 0, 12),
    Size = UDim2.fromOffset(40, 40),
    BackgroundColor3 = Color3.fromRGB(30, 10, 46),
    Text = "×",
    TextColor3 = C.white,
    TextSize = 30,
    Font = Enum.Font.GothamBold,
    AutoButtonColor = false,
    ZIndex = 10,
}, header)
round(close, 12)
outline(close, C.pink, 1.5, 0.1)

local separator = make("Frame", {
    Position = UDim2.new(0, 0, 0.235, -2),
    Size = UDim2.new(1, 0, 0, 3),
    BackgroundColor3 = C.purple,
    BorderSizePixel = 0,
    ZIndex = 8,
}, main)
gradient(separator, {C.pink, C.purple, C.blue, C.pink}, 0)

-- Corpo da janela
local body = make("Frame", {
    Name = "Body",
    Position = UDim2.new(0, 0, 0.235, 0),
    Size = UDim2.new(1, 0, 0.765, 0),
    BackgroundTransparency = 1,
    ZIndex = 3,
}, main)

-- Sidebar
local sidebar = make("Frame", {
    Name = "Sidebar",
    Size = UDim2.new(0.185, 0, 1, 0),
    BackgroundColor3 = Color3.fromRGB(7, 7, 14),
    BorderSizePixel = 0,
    ZIndex = 4,
}, body)
outline(sidebar, C.purple, 1, 0.55)

make("TextLabel", {
    Position = UDim2.new(0.08, 0, 0.025, 0),
    Size = UDim2.new(0.84, 0, 0.065, 0),
    BackgroundTransparency = 1,
    Text = "✦  NAVEGAÇÃO",
    TextColor3 = C.muted,
    TextSize = 11,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 5,
}, sidebar)

local sideList = make("ScrollingFrame", {
    Position = UDim2.new(0.055, 0, 0.105, 0),
    Size = UDim2.new(0.89, 0, 0.70, 0),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 2,
    CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ZIndex = 5,
}, sidebar)
make("UIListLayout", {Padding = UDim.new(0, 4), SortOrder = Enum.SortOrder.LayoutOrder}, sideList)

local navItems = {
    {"Principal", "⌂"}, {"Farm", "♟"}, {"Combate", "⚔"}, {"Frutas", "●"},
    {"Visual", "◉"}, {"Teleporte", "➤"}, {"Sono", "☾"}, {"Misc", "☷"}, {"Configurações", "⚙"},
}
local navButtons = {}
local selectedTab = "Principal"

local discord = make("TextButton", {
    Position = UDim2.new(0.055, 0, 0.83, 0),
    Size = UDim2.new(0.89, 0, 0.085, 0),
    BackgroundColor3 = Color3.fromRGB(34, 20, 64),
    Text = "◉  DISCORD\n     comunidade Vitin",
    TextColor3 = C.white,
    TextSize = 10,
    Font = Enum.Font.GothamBold,
    TextWrapped = true,
    AutoButtonColor = false,
    ZIndex = 6,
}, sidebar)
round(discord, 9)
outline(discord, C.purple, 1, 0.4)

make("TextLabel", {
    Position = UDim2.new(0.06, 0, 0.925, 0),
    Size = UDim2.new(0.88, 0, 0.055, 0),
    BackgroundTransparency = 1,
    Text = "♛  Vitin Menu 2.0  •  MAX",
    TextColor3 = C.muted,
    TextSize = 9,
    Font = Enum.Font.GothamMedium,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 5,
}, sidebar)

-- Área central
local center = make("Frame", {
    Name = "CenterArea",
    Position = UDim2.new(0.185, 0, 0, 0),
    Size = UDim2.new(0.535, 0, 1, 0),
    BackgroundTransparency = 1,
    ZIndex = 4,
}, body)

local centerHeading = make("TextLabel", {
    Position = UDim2.new(0.025, 0, 0.015, 0),
    Size = UDim2.new(0.95, 0, 0.055, 0),
    BackgroundTransparency = 1,
    Text = "✦  PAINEL PRINCIPAL",
    TextColor3 = C.white,
    TextSize = 15,
    Font = Enum.Font.GothamBlack,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 5,
}, center)

local grid = make("Frame", {
    Name = "CardsGrid",
    Position = UDim2.new(0.02, 0, 0.085, 0),
    Size = UDim2.new(0.96, 0, 0.88, 0),
    BackgroundTransparency = 1,
    ZIndex = 5,
}, center)

local leftColumn = make("Frame", {
    Position = UDim2.new(0, 0, 0, 0),
    Size = UDim2.new(0.495, 0, 1, 0),
    BackgroundTransparency = 1,
    ZIndex = 5,
}, grid)
local rightColumn = make("Frame", {
    Position = UDim2.new(0.505, 0, 0, 0),
    Size = UDim2.new(0.495, 0, 1, 0),
    BackgroundTransparency = 1,
    ZIndex = 5,
}, grid)

-- Conteúdo dedicado da aba "Sono"
local sleepPage = make("ScrollingFrame", {
    Name = "SleepPage",
    Position = UDim2.new(0.02, 0, 0.085, 0),
    Size = UDim2.new(0.96, 0, 0.88, 0),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 3,
    CanvasSize = UDim2.new(),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    Visible = false,
    ZIndex = 6,
}, center)

local function makeCard(parent, titleText, position, size, symbol)
    local card = make("Frame", {
        Position = position,
        Size = size,
        BackgroundColor3 = C.panel,
        BorderSizePixel = 0,
        ZIndex = 6,
    }, parent)
    round(card, 11)
    outline(card, C.purple, 1, 0.38)
    local cap = make("Frame", {
        Size = UDim2.new(1, 0, 0, 34),
        BackgroundColor3 = Color3.fromRGB(45, 15, 75),
        BorderSizePixel = 0,
        ZIndex = 7,
    }, card)
    round(cap, 10)
    gradient(cap, {Color3.fromRGB(54, 20, 95), Color3.fromRGB(24, 13, 47), Color3.fromRGB(48, 14, 74)}, 0)
    make("TextLabel", {
        Position = UDim2.new(0, 11, 0, 0),
        Size = UDim2.new(1, -20, 1, 0),
        BackgroundTransparency = 1,
        Text = (symbol or "✦") .. "  " .. titleText,
        TextColor3 = Color3.fromRGB(224, 185, 255),
        TextSize = 11,
        Font = Enum.Font.GothamBlack,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 8,
    }, cap)
    local inner = make("Frame", {
        Position = UDim2.new(0, 8, 0, 39),
        Size = UDim2.new(1, -16, 1, -46),
        BackgroundTransparency = 1,
        ZIndex = 7,
    }, card)
    return card, inner
end

local switchControllers = {}

local function createSwitchControl(parent, labelText, yPos, initialOn, onChanged)
    local row = make("Frame", {
        Position = UDim2.new(0, 0, 0, yPos),
        Size = UDim2.new(1, 0, 0, 25),
        BackgroundTransparency = 1,
        ZIndex = 8,
    }, parent)
    make("TextLabel", {
        Position = UDim2.new(0, 3, 0, 0),
        Size = UDim2.new(1, -63, 1, 0),
        BackgroundTransparency = 1,
        Text = labelText,
        TextColor3 = C.white,
        TextSize = 10,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 9,
    }, row)
    local switch = make("TextButton", {
        AnchorPoint = Vector2.new(1, 0.5),
        Position = UDim2.new(1, -2, 0.5, 0),
        Size = UDim2.fromOffset(40, 21),
        BackgroundColor3 = Color3.fromRGB(62, 58, 74),
        Text = "",
        AutoButtonColor = false,
        ZIndex = 9,
    }, row)
    round(switch, 15)
    local knob = make("Frame", {
        Position = UDim2.new(0, 3, 0.5, -8),
        Size = UDim2.fromOffset(16, 16),
        BackgroundColor3 = C.white,
        BorderSizePixel = 0,
        ZIndex = 10,
    }, switch)
    round(knob, 10)

    local on = initialOn == true
    local function paint(instant)
        local bg = on and C.purple or Color3.fromRGB(62, 58, 74)
        local pos = on and UDim2.new(1, -19, 0.5, -8) or UDim2.new(0, 3, 0.5, -8)
        if instant then
            switch.BackgroundColor3 = bg
            knob.Position = pos
        else
            tw(switch, 0.16, {BackgroundColor3 = bg})
            tw(knob, 0.16, {Position = pos}, Enum.EasingStyle.Back)
        end
    end
    paint(true)

    local api = {}
    function api.Set(val, silent)
        on = val == true
        paint(false)
        if not silent and onChanged then
            onChanged(on)
        end
    end
    function api.Get()
        return on
    end

    switch.Activated:Connect(function()
        api.Set(not on, false)
    end)

    switchControllers[#switchControllers + 1] = function()
        api.Set(false, true)
    end

    return row, api
end

local function makeSwitch(parent, labelText, order, stateTable, callback)
    local initial = stateTable[labelText] == true
    local row, api = createSwitchControl(parent, labelText, (order - 1) * 27, initial, function(val)
        stateTable[labelText] = val
        if callback then callback(labelText, val) end
    end)
    return row, api
end

local toggleStates = {}
local statusLine
local function setStatus(text)
    if statusLine then statusLine.Text = "●  " .. text end
end

-- Cartões centrais principais
local farmCard, farmInner = makeCard(leftColumn, "Farm Automático", UDim2.new(0, 0, 0, 0), UDim2.new(1, -5, 0.53, 0), "⚙")
for i, name in ipairs({"Auto Farm Level", "Auto Quest", "Auto Boss", "Auto Elite Hunter", "Auto Raid", "Auto Collect Fruits", "Auto Chest"}) do
    makeSwitch(farmInner, name, i, toggleStates, function(n, v) setStatus(n .. (v and " ligado" or " desligado")) end)
end

local extraCard, extraInner = makeCard(leftColumn, "Outras Funções", UDim2.new(0, 0, 0.55, 0), UDim2.new(1, -5, 0.45, -2), "★")
for i, name in ipairs({"Auto Haki", "Auto Skills", "Fast Attack", "Anti-AFK"}) do
    makeSwitch(extraInner, name, i, toggleStates, function(n, v) setStatus(n .. (v and " ligado" or " desligado")) end)
end

local configCard, configInner = makeCard(rightColumn, "Configurações de Farm", UDim2.new(0, 5, 0, 0), UDim2.new(1, -5, 0.53, 0), "⚙")
make("TextLabel", {
    Position = UDim2.new(0, 3, 0, 4), Size = UDim2.new(0.53, 0, 0, 25),
    BackgroundTransparency = 1, Text = "Selecionar Método", TextColor3 = C.white,
    TextSize = 10, Font = Enum.Font.GothamMedium, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9,
}, configInner)
local methodButton = make("TextButton", {
    Position = UDim2.new(0.56, 0, 0, 2), Size = UDim2.new(0.42, 0, 0, 27),
    BackgroundColor3 = Color3.fromRGB(8, 8, 18), Text = "Normal  ▾", TextColor3 = C.white,
    TextSize = 10, Font = Enum.Font.GothamBold, AutoButtonColor = false, ZIndex = 9,
}, configInner)
round(methodButton, 6)
local modes = {"Normal", "Rápido", "Seguro"}
local modeIndex = 1
methodButton.Activated:Connect(function()
    modeIndex = modeIndex % #modes + 1
    methodButton.Text = modes[modeIndex] .. "  ▾"
    setStatus("Método: " .. modes[modeIndex])
end)

make("TextLabel", {
    Position = UDim2.new(0, 3, 0, 43), Size = UDim2.new(0.55, 0, 0, 25),
    BackgroundTransparency = 1, Text = "Distância do Mob", TextColor3 = C.white,
    TextSize = 10, Font = Enum.Font.GothamMedium, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 9,
}, configInner)
local distance = make("TextBox", {
    Position = UDim2.new(0.56, 0, 0, 42), Size = UDim2.new(0.42, 0, 0, 27),
    BackgroundColor3 = Color3.fromRGB(8, 8, 18), Text = "50", PlaceholderText = "50",
    TextColor3 = C.white, TextSize = 10, Font = Enum.Font.GothamBold,
    ClearTextOnFocus = false, ZIndex = 9,
}, configInner)
round(distance, 6)

local exploreCard, exploreInner = makeCard(rightColumn, "Exploração", UDim2.new(0, 5, 0.55, 0), UDim2.new(1, -5, 0.45, -2), "◉")
for i, name in ipairs({"Auto Próxima Ilha", "Auto Marco", "Auto Desafio", "Auto Gravity"}) do
    makeSwitch(exploreInner, name, i, toggleStates, function(n, v) setStatus(n .. (v and " ligado" or " desligado")) end)
end

-- Lógica de detecção de frutas e связка com Auto Fruit Select
local FRUIT_CANDIDATES = {
    "Qualquer", "Buddha", "Dough", "Dragon", "Kitsune", "Leopard", "Mammoth",
    "Portal", "Magma", "Light", "Rumble", "Venom", "Spirit", "T-Rex", "Yeti", "Gas",
}

local function matchesFruitFilter(nameLower, filterName)
    if not filterName or filterName == "" or filterName == "Qualquer" then
        return true
    end
    return nameLower:find(filterName:lower(), 1, true) ~= nil
end

local function isFruitObject(obj, filterName)
    if not obj or not obj.Parent then return false end
    local nameLower = tostring(obj.Name):lower()
    if not matchesFruitFilter(nameLower, filterName) then return false end

    if obj:IsA("Tool") then
        local orig = obj:GetAttribute("OriginalName")
        if orig and tostring(orig):find("-") then return true end
        if obj.ToolTip and tostring(obj.ToolTip):lower():find("fruit", 1, true) then return true end
        if nameLower:find("fruit", 1, true) or nameLower:find("blox", 1, true) then return true end
    end

    if obj:IsA("Model") or obj:IsA("BasePart") then
        if nameLower:find("fruit", 1, true) and (obj:FindFirstChild("Handle", true) or obj:IsA("BasePart")) then
            return true
        end
    end
    return false
end

local function hasMatchingFruitInServer(filterName)
    local activeFilter = sleepCfg.autoFruitSelect and filterName or "Qualquer"
    for _, child in ipairs(workspace:GetChildren()) do
        if isFruitObject(child, activeFilter) then
            return true, child
        end
    end
    for _, desc in ipairs(workspace:GetDescendants()) do
        if isFruitObject(desc, activeFilter) then
            return true, desc
        end
    end
    return false, nil
end

local function executeServerRejoin()
    setStatus("Sem frutas no servidor — reconectando...")
    local ok = pcall(function()
        if game.JobId and game.JobId ~= "" then
            TeleportService:TeleportToPlaceInstance(game.PlaceId, game.JobId, player)
        else
            TeleportService:Teleport(game.PlaceId, player)
        end
    end)
    if not ok then
        pcall(function()
            TeleportService:Teleport(game.PlaceId, player)
        end)
    end
end

-- Cartões da aba "Sono"
local sleepCard, sleepInner = makeCard(sleepPage, "Sono / Auto Rejoin (2 min)", UDim2.new(0, 0, 0, 0), UDim2.new(1, 0, 0, 245), "☾")

local sleepTimerLabel = make("TextLabel", {
    Position = UDim2.new(0, 3, 0, 140),
    Size = UDim2.new(1, -6, 0, 22),
    BackgroundTransparency = 1,
    Text = "Status: aguardando ativação",
    TextColor3 = C.muted,
    TextSize = 10,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 9,
}, sleepInner)

local sleepRejoinApi
local sleepFruitSelectApi
local sleepLoopGen = 0

local function runSleepTimer()
    sleepLoopGen = sleepLoopGen + 1
    local gen = sleepLoopGen
    if not sleepCfg.autoRejoin then
        sleepTimerLabel.Text = "Status: Auto Rejoin desligado"
        return
    end

    task.spawn(function()
        local remaining = REJOIN_INTERVAL
        while sleepCfg.autoRejoin and sleepLoopGen == gen do
            local found, foundObj = hasMatchingFruitInServer(sleepCfg.selectedFruit)
            local filterText = sleepCfg.autoFruitSelect and (" (" .. sleepCfg.selectedFruit .. ")") or " (Qualquer)"

            if found then
                remaining = REJOIN_INTERVAL
                local objName = foundObj and foundObj.Name or "Fruta"
                sleepTimerLabel.Text = ("Fruta encontrada%s: %s — rejoin pausado"):format(filterText, objName)
                sleepTimerLabel.TextColor3 = C.green
            else
                sleepTimerLabel.Text = ("Sem frutas%s — rejoin em %ds"):format(filterText, remaining)
                sleepTimerLabel.TextColor3 = C.yellow
                if remaining <= 0 then
                    executeServerRejoin()
                    task.wait(5)
                    remaining = REJOIN_INTERVAL
                else
                    remaining = remaining - 1
                end
            end
            task.wait(1)
        end
    end)
end

_, sleepRejoinApi = createSwitchControl(sleepInner, "Auto Rejoin a cada 2 min (sem frutas)", 4, sleepCfg.autoRejoin, function(val)
    sleepCfg.autoRejoin = val
    saveSleepConfig(sleepCfg)
    setStatus(val and "Auto Rejoin (2 min) ligado e salvo" or "Auto Rejoin desligado e salvo")
    runSleepTimer()
end)

_, sleepFruitSelectApi = createSwitchControl(sleepInner, "Auto Fruit Select (par de filtro)", 34, sleepCfg.autoFruitSelect, function(val)
    sleepCfg.autoFruitSelect = val
    saveSleepConfig(sleepCfg)
    setStatus(val and ("Auto Fruit Select ligado: " .. sleepCfg.selectedFruit) or "Auto Fruit Select desligado")
end)

make("TextLabel", {
    Position = UDim2.new(0, 3, 0, 68),
    Size = UDim2.new(0.50, 0, 0, 25),
    BackgroundTransparency = 1,
    Text = "Fruta Alvo (Auto Fruit Select)",
    TextColor3 = C.white,
    TextSize = 10,
    Font = Enum.Font.GothamMedium,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 9,
}, sleepInner)

local fruitIdx = 1
for idx, fname in ipairs(FRUIT_CANDIDATES) do
    if fname == sleepCfg.selectedFruit then
        fruitIdx = idx
        break
    end
end

local fruitSelectBtn = make("TextButton", {
    Position = UDim2.new(0.52, 0, 0, 67),
    Size = UDim2.new(0.46, 0, 0, 27),
    BackgroundColor3 = Color3.fromRGB(8, 8, 18),
    Text = FRUIT_CANDIDATES[fruitIdx] .. "  ▾",
    TextColor3 = C.white,
    TextSize = 10,
    Font = Enum.Font.GothamBold,
    AutoButtonColor = false,
    ZIndex = 9,
}, sleepInner)
round(fruitSelectBtn, 6)

fruitSelectBtn.Activated:Connect(function()
    fruitIdx = (fruitIdx % #FRUIT_CANDIDATES) + 1
    sleepCfg.selectedFruit = FRUIT_CANDIDATES[fruitIdx]
    fruitSelectBtn.Text = sleepCfg.selectedFruit .. "  ▾"
    saveSleepConfig(sleepCfg)
    setStatus("Fruta selecionada: " .. sleepCfg.selectedFruit)
end)

local rejoinNowBtn = make("TextButton", {
    Position = UDim2.new(0, 3, 0, 102),
    Size = UDim2.new(1, -6, 0, 28),
    BackgroundColor3 = C.purple2,
    Text = "Verificar frutas / Rejoin agora se vazio",
    TextColor3 = C.white,
    TextSize = 10,
    Font = Enum.Font.GothamBold,
    AutoButtonColor = false,
    ZIndex = 9,
}, sleepInner)
round(rejoinNowBtn, 7)

rejoinNowBtn.Activated:Connect(function()
    local found, foundObj = hasMatchingFruitInServer(sleepCfg.selectedFruit)
    if found then
        setStatus("Fruta encontrada no servidor: " .. tostring(foundObj and foundObj.Name or "Fruta"))
    else
        executeServerRejoin()
    end
end)

-- Painel de status à direita
local rightPanel = make("Frame", {
    Name = "RightStatusPanel",
    Position = UDim2.new(0.72, 0, 0, 0),
    Size = UDim2.new(0.28, 0, 1, 0),
    BackgroundColor3 = Color3.fromRGB(9, 8, 18),
    BorderSizePixel = 0,
    ZIndex = 4,
}, body)
outline(rightPanel, C.purple, 1, 0.45)

make("TextLabel", {
    Position = UDim2.new(0.06, 0, 0.025, 0),
    Size = UDim2.new(0.88, 0, 0.06, 0),
    BackgroundTransparency = 1,
    Text = "✦  STATUS DO JOGADOR",
    TextColor3 = C.white,
    TextSize = 12,
    Font = Enum.Font.GothamBlack,
    TextXAlignment = Enum.TextXAlignment.Left,
    ZIndex = 5,
}, rightPanel)

statusLine = make("TextLabel", {
    Position = UDim2.new(0.06, 0, 0.09, 0),
    Size = UDim2.new(0.88, 0, 0.05, 0),
    BackgroundTransparency = 1,
    Text = "●  Pronto",
    TextColor3 = C.green,
    TextSize = 10,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
    TextTruncate = Enum.TextTruncate.AtEnd,
    ZIndex = 5,
}, rightPanel)

local statsList = make("Frame", {
    Position = UDim2.new(0.05, 0, 0.15, 0),
    Size = UDim2.new(0.90, 0, 0.62, 0),
    BackgroundTransparency = 1,
    ZIndex = 5,
}, rightPanel)
make("UIListLayout", {Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder}, statsList)

local statLabels = {}
for _, statName in ipairs({"Nível", "Beli", "Fragmentos", "Raça", "Fruta", "Estilo / Arma"}) do
    local row = make("Frame", {
        Size = UDim2.new(1, 0, 0, 32),
        BackgroundColor3 = C.row,
        BorderSizePixel = 0,
        ZIndex = 6,
    }, statsList)
    round(row, 8)
    make("TextLabel", {
        Position = UDim2.new(0.06, 0, 0, 0),
        Size = UDim2.new(0.45, 0, 1, 0),
        BackgroundTransparency = 1,
        Text = statName,
        TextColor3 = C.muted,
        TextSize = 10,
        Font = Enum.Font.GothamMedium,
        TextXAlignment = Enum.TextXAlignment.Left,
        ZIndex = 7,
    }, row)
    local valLbl = make("TextLabel", {
        Position = UDim2.new(0.48, 0, 0, 0),
        Size = UDim2.new(0.46, 0, 1, 0),
        BackgroundTransparency = 1,
        Text = "-",
        TextColor3 = C.white,
        TextSize = 10,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Right,
        TextTruncate = Enum.TextTruncate.AtEnd,
        ZIndex = 7,
    }, row)
    statLabels[statName] = valLbl
end

local resetBtn = make("TextButton", {
    Position = UDim2.new(0.05, 0, 0.80, 0),
    Size = UDim2.new(0.90, 0, 0.075, 0),
    BackgroundColor3 = Color3.fromRGB(48, 14, 34),
    Text = "Resetar Interruptores",
    TextColor3 = C.white,
    TextSize = 10,
    Font = Enum.Font.GothamBold,
    AutoButtonColor = false,
    ZIndex = 6,
}, rightPanel)
round(resetBtn, 8)
outline(resetBtn, C.red, 1, 0.35)

resetBtn.Activated:Connect(function()
    for _, fn in ipairs(switchControllers) do
        fn()
    end
    sleepCfg.autoRejoin = false
    sleepCfg.autoFruitSelect = false
    saveSleepConfig(sleepCfg)
    runSleepTimer()
    setStatus("Interruptores resetados")
end)

-- Navegação lateral
local function selectTabName(tabName)
    selectedTab = tabName
    centerHeading.Text = "✦  " .. tabName:upper()
    local isSleep = (tabName == "Sono")
    grid.Visible = not isSleep
    sleepPage.Visible = isSleep

    for name, btn in pairs(navButtons) do
        local active = (name == tabName)
        btn.BackgroundColor3 = active and C.purple2 or Color3.fromRGB(16, 13, 28)
        btn.TextColor3 = active and C.white or C.muted
    end
end

for idx, item in ipairs(navItems) do
    local tabName, icon = item[1], item[2]
    local btn = make("TextButton", {
        LayoutOrder = idx,
        Size = UDim2.new(1, 0, 0, 28),
        BackgroundColor3 = Color3.fromRGB(16, 13, 28),
        Text = "  " .. icon .. "   " .. tabName,
        TextColor3 = C.muted,
        TextSize = 10,
        Font = Enum.Font.GothamBold,
        TextXAlignment = Enum.TextXAlignment.Left,
        AutoButtonColor = false,
        ZIndex = 6,
    }, sideList)
    round(btn, 7)
    btn.Activated:Connect(function()
        selectTabName(tabName)
    end)
    navButtons[tabName] = btn
end

selectTabName(selectedTab)

-- Atualização periódica de stats expostos
task.spawn(function()
    while gui.Parent do
        local ls = player:FindFirstChild("leaderstats")
        local dataFolder = player:FindFirstChild("Data")

        local function readStat(keys)
            for _, k in ipairs(keys) do
                if ls then
                    local obj = ls:FindFirstChild(k)
                    if obj and obj:IsA("ValueBase") then return tostring(obj.Value) end
                end
                if dataFolder then
                    local obj = dataFolder:FindFirstChild(k)
                    if obj and obj:IsA("ValueBase") then return tostring(obj.Value) end
                end
                local attr = player:GetAttribute(k)
                if attr ~= nil then return tostring(attr) end
            end
            return "-"
        end

        statLabels["Nível"].Text = readStat({"Level", "Nível"})
        statLabels["Beli"].Text = readStat({"Beli", "Money", "Cash"})
        statLabels["Fragmentos"].Text = readStat({"Fragments", "Fragmentos"})
        statLabels["Raça"].Text = readStat({"Race", "Raça"})
        statLabels["Fruta"].Text = readStat({"DevilFruit", "Fruit", "Fruta"})

        local tool = player.Character and player.Character:FindFirstChildOfClass("Tool")
        statLabels["Estilo / Arma"].Text = tool and tool.Name or "-"

        task.wait(2)
    end
end)

-- Abrir / fechar janela
local function toggleWindow(forceState)
    local nextVis = (forceState ~= nil) and forceState or (not main.Visible)
    main.Visible = nextVis
end

floating.Activated:Connect(function()
    toggleWindow()
end)

close.Activated:Connect(function()
    toggleWindow(false)
end)

UserInputService.InputBegan:Connect(function(input, gp)
    if not gp and input.KeyCode == Enum.KeyCode.RightControl then
        toggleWindow()
    end
end)

-- Автовключение при перезаходе, если было сохранено
if sleepCfg.autoRejoin then
    sleepRejoinApi.Set(true, true)
    runSleepTimer()
    setStatus("Auto Rejoin (2 min) restaurado ao entrar")
end
