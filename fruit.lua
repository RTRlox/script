local API_CONFIG = {
	DISCORD_INVITE = "https://discord.gg/quantumonyx",
	KEY_LINKS = {
		Lootlabs = "https://ads.luarmor.net/get_key?for=Quantum_Onyx_Keysytem-kHpMaTAIVYzX",
		Linkvertise = "https://ads.luarmor.net/get_key?for=Quantum_Onyx_Key_Sytem-BlvCDdtfIvfJ",
	}
}

local Directory = "https://raw.githubusercontent.com/flazhy/QuantumOnyx/refs/heads/main/Games"
local Scripts = {
	Free = {
		[994732206] = Directory .. "/BloxFruits.lua",
		[9186719164] = Directory .. "/SailorPiece.lua",
		[8191429227] = Directory .. "/CutTrees.lua",
	},
}

local STOCK_LOADER_URL = "https://api.luarmor.net/files/v4/loaders/0ae9fe4cf963e3a13d25eed0e2ce5940.lua"
local FOLDER = "Quantum Onyx Hub"
local KEY_FILE = FOLDER .. "/Key.json"
local AUTO_REJOIN_FILE = FOLDER .. "/AutoRejoinState.json"
local AUTO_REJOIN_INTERVAL = 600 -- 10 минут (600 секунд)
local MAX_ALLOWED_PLAYERS = 4 -- Не заходить на серверы, где больше указанного числа игроков

-- Укажите прямую (raw) ссылку на этот скрипт для автозапуска после телепортации
local SELF_SCRIPT_URL = "https://raw.githubusercontent.com/ВАШ_НИК/ВАШ_РЕПО/main/Script.lua"

local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local TeleportService = game:GetService("TeleportService")

local LocalPlayer = Players.LocalPlayer
local Mouse = LocalPlayer:GetMouse()
local GameId = game.GameId
local gameId = GameId

local IsFileFunc = isfile or function() return false end
local ReadFileFunc = readfile or function() return "" end
local WriteFileFunc = writefile or function() end
local MakeFolderFunc = makefolder or function() end
local IsFolderFunc = isfolder or function() return false end

local QueueOnTeleport = queue_on_teleport
	or (syn and syn.queue_on_teleport)
	or (fluxus and fluxus.queue_on_teleport)

local function GetExecutorName()
	if identifyexecutor then return identifyexecutor() end
	if syn then return "Synapse X" end
	if KRNL_LOADED then return "Krnl" end
	if fluxus then return "Fluxus" end
	if is_sirhurt_closure then return "SirHurt" end
	return "Unknown Executor"
end

local function GetHWID()
	local hwid
	if gethwid then pcall(function() hwid = gethwid() end) end
	if get_hwid then pcall(function() hwid = get_hwid() end) end
	if not hwid or tostring(hwid) == "" then
		pcall(function() hwid = game:GetService("RbxAnalyticsService"):GetClientId() end)
	end
	if not hwid or tostring(hwid) == "" then
		hwid = "FALLBACK-" .. tostring(LocalPlayer.UserId) .. "-" .. tostring(game.PlaceId)
	end
	return tostring(hwid)
end

local function Tween(obj, props, t, style, dir)
	style = style or Enum.EasingStyle.Quint
	dir = dir or Enum.EasingDirection.Out
	TweenService:Create(obj, TweenInfo.new(t, style, dir), props):Play()
end

local function Protect(gui)
	local env = (getgenv and getgenv()) or _G
	if env.HIDEUI then
		gui.Parent = env.HIDEUI
	elseif gethui then
		gui.Parent = gethui()
	elseif syn and syn.protect_gui then
		syn.protect_gui(gui)
		gui.Parent = game:GetService("CoreGui")
	else
		gui.Parent = game:GetService("CoreGui")
	end
end

local function New(class, props, parent)
	local inst = Instance.new(class)
	for k, v in pairs(props) do
		if k ~= "Children" and k ~= "Parent" then
			pcall(function() inst[k] = v end)
		end
	end
	if props.Children then
		for _, c in ipairs(props.Children) do
			pcall(function() c.Parent = inst end)
		end
	end
	inst.Parent = props.Parent or parent
	return inst
end

local function CircleRipple(btn, mx, my)
	task.spawn(function()
		btn.ClipsDescendants = true
		local nx = mx - btn.AbsolutePosition.X
		local ny = my - btn.AbsolutePosition.Y
		local sz = math.max(btn.AbsoluteSize.X, btn.AbsoluteSize.Y) * 1.6
		local c = New("ImageLabel", {
			Name = "Ripple",
			Image = "rbxassetid://266543268",
			ImageColor3 = Color3.fromRGB(255, 255, 255),
			ImageTransparency = 0.82,
			BackgroundTransparency = 1,
			ZIndex = btn.ZIndex + 5,
			Size = UDim2.new(0, 0, 0, 0),
			Position = UDim2.new(0, nx, 0, ny),
		}, btn)
		Tween(c, { Size = UDim2.new(0, sz, 0, sz), Position = UDim2.new(0.5, -sz / 2, 0.5, -sz / 2) }, 0.45, Enum.EasingStyle.Quad)
		Tween(c, { ImageTransparency = 1 }, 0.45, Enum.EasingStyle.Linear)
		task.wait(0.46)
		c:Destroy()
	end)
end

local function Notify(title, desc, accent, duration)
	pcall(function()
		StarterGui:SetCore("SendNotification", {
			Title = title or "Quantum Onyx",
			Text = desc or "",
			Duration = duration or 5,
		})
	end)
end

local function FormatCountdown(sec)
	sec = math.max(0, math.floor(sec))
	local m = math.floor(sec / 60)
	local s = sec % 60
	return string.format("%02d:%02d", m, s)
end

local function SaveAutoRejoinState(enabled)
	pcall(function()
		if not IsFolderFunc(FOLDER) then MakeFolderFunc(FOLDER) end
		WriteFileFunc(AUTO_REJOIN_FILE, HttpService:JSONEncode({
			enabled = enabled and true or false,
			updatedAt = os.time(),
		}))
	end)
end

local function LoadAutoRejoinState()
	if IsFolderFunc(FOLDER) and IsFileFunc(AUTO_REJOIN_FILE) then
		local ok, data = pcall(function()
			return HttpService:JSONDecode(ReadFileFunc(AUTO_REJOIN_FILE))
		end)
		if ok and type(data) == "table" then
			return data.enabled == true
		end
	end
	return false
end

local function QueueSelfForNextServer()
	if type(QueueOnTeleport) ~= "function" then
		warn("[Quantum Onyx] queue_on_teleport не поддерживается этим executor'ом")
		return
	end

	local codeToRun
	if SELF_SCRIPT_URL and SELF_SCRIPT_URL ~= "" and not string.find(SELF_SCRIPT_URL, "ВАШ_НИК", 1, true) then
		codeToRun = string.format([[
			repeat task.wait(0.5) until game:IsLoaded()
			task.wait(2)
			loadstring(game:HttpGet(%q))()
		]], SELF_SCRIPT_URL)
	else
		local localFile = FOLDER .. "/Loader.lua"
		if IsFileFunc(localFile) then
			codeToRun = string.format([[
				repeat task.wait(0.5) until game:IsLoaded()
				task.wait(2)
				loadstring(readfile(%q))()
			]], localFile)
		end
	end

	if codeToRun then
		pcall(function()
			QueueOnTeleport(codeToRun)
		end)
	end
end

local function RejoinServer(preferNewServer)
	task.spawn(function()
		local placeId = game.PlaceId
		local currentJobId = tostring(game.JobId)

		-- Ставим скрипт в очередь до начала телепортации
		QueueSelfForNextServer()

		if preferNewServer then
			local cursor = nil
			local chosenId = nil
			local fallbackId = nil
			local fallbackPlayers = math.huge

			repeat
				local ok, res = pcall(function()
					local url = string.format(
						"https://games.roblox.com/v1/games/%d/servers/Public?sortOrder=Asc&limit=100%s",
						placeId,
						cursor and ("&cursor=" .. cursor) or ""
					)
					return HttpService:JSONDecode(game:HttpGet(url))
				end)

				if not ok or type(res) ~= "table" or type(res.data) ~= "table" then
					break
				end

				for _, srv in ipairs(res.data) do
					if type(srv) == "table" and srv.id then
						local srvId = tostring(srv.id)
						local playing = tonumber(srv.playing) or 999
						local maxPlayers = tonumber(srv.maxPlayers) or 12

						if srvId ~= currentJobId and playing < maxPlayers then
							if playing < fallbackPlayers then
								fallbackPlayers = playing
								fallbackId = srvId
							end
							if playing <= MAX_ALLOWED_PLAYERS then
								chosenId = srvId
								break
							end
						end
					end
				end

				cursor = res.nextPageCursor
			until chosenId or not cursor

			local targetServer = chosenId or fallbackId
			if targetServer then
				local tpOk = pcall(function()
					TeleportService:TeleportToPlaceInstance(placeId, targetServer, LocalPlayer)
				end)
				if tpOk then return end
			end
		end

		pcall(function()
			TeleportService:Teleport(placeId, LocalPlayer)
		end)
	end)
end

-- Глобальное состояние автоперезахода (переживает переоткрытие UI)
local env = (getgenv and getgenv()) or _G
env.QuantumAutoRejoin = env.QuantumAutoRejoin or {
	enabled = false,
	nextRejoinAt = nil,
	loopRunning = false,
	listeners = {},
}
local AutoRejoinState = env.QuantumAutoRejoin

local function NotifyAutoRejoinListeners()
	for _, fn in pairs(AutoRejoinState.listeners) do
		if type(fn) == "function" then
			pcall(fn)
		end
	end
end

local function SetAutoRejoinEnabled(enabled)
	local state = enabled and true or false
	AutoRejoinState.enabled = state
	SaveAutoRejoinState(state)
	if state then
		AutoRejoinState.nextRejoinAt = os.clock() + AUTO_REJOIN_INTERVAL
	else
		AutoRejoinState.nextRejoinAt = nil
	end
	NotifyAutoRejoinListeners()
end

if not AutoRejoinState.loopRunning then
	AutoRejoinState.loopRunning = true
	task.spawn(function()
		while true do
			task.wait(1)
			if AutoRejoinState.enabled and AutoRejoinState.nextRejoinAt then
				local remaining = AutoRejoinState.nextRejoinAt - os.clock()
				if remaining <= 0 then
					AutoRejoinState.nextRejoinAt = os.clock() + AUTO_REJOIN_INTERVAL
					Notify("Auto Rejoin", "Перезаход на сервер через 10 минут...", nil, 4)
					RejoinServer(true)
					task.wait(8)
				end
			end
		end
	end)
end

local function ToTime(expire)
	if not expire or expire <= 0 then return "Lifetime" end
	local left = expire - os.time()
	if left < 0 then return "Expired" end
	local days = math.floor(left / 86400)
	local hours = math.floor((left % 86400) / 3600)
	local minutes = math.floor((left % 3600) / 60)
	if days > 0 then return string.format("%dd %dh", days, hours) end
	if hours > 0 then return string.format("%dh %dm", hours, minutes) end
	return string.format("%dm", minutes)
end

local function SaveKey(key)
	pcall(function()
		if not IsFolderFunc(FOLDER) then MakeFolderFunc(FOLDER) end
		WriteFileFunc(KEY_FILE, HttpService:JSONEncode({ key = tostring(key):gsub("%s+", "") }))
	end)
end

local function LoadSavedKey()
	if IsFolderFunc(FOLDER) and IsFileFunc(KEY_FILE) then
		local ok, v = pcall(function() return HttpService:JSONDecode(ReadFileFunc(KEY_FILE)) end)
		if ok and type(v) == "table" and v.key then return tostring(v.key):gsub("%s+", "") end
	end
	return ""
end

local function ClearKey()
	pcall(function()
		if not IsFolderFunc(FOLDER) then MakeFolderFunc(FOLDER) end
		WriteFileFunc(KEY_FILE, HttpService:JSONEncode({}))
	end)
end

local function LoadStockLoader()
	pcall(function() loadstring(game:HttpGet(STOCK_LOADER_URL))() end)
end

local function LoadScript(tier)
	if tier == "Free" then
		local url = Scripts.Free[GameId]
		if url then
			pcall(function() loadstring(game:HttpGet(url))() end)
		else
			warn("[Quantum Onyx] No free script for GameId: " .. tostring(GameId))
		end
	elseif tier == "Premium" then
		LoadStockLoader()
	end
end

local function ResolveAndLoadKey(keyStr, hooks)
	hooks = hooks or {}
	local onStatus = hooks.onStatus or function() end
	local onSuccess = hooks.onSuccess or function() end
	local onFail = hooks.onFail or function() end

	keyStr = keyStr and tostring(keyStr):gsub("%s+", "") or ""
	if keyStr == "" then
		onFail("empty")
		return
	end

	local startTime = os.clock()
	onStatus("Verifying key with Luarmor...")

	local sdkOk, LuarmorAPI = pcall(function()
		return loadstring(game:HttpGet("https://sdkapi-public.luarmor.net/library.lua"))()
	end)
	if not sdkOk or type(LuarmorAPI) ~= "table" then
		onFail("sdk_unreachable")
		return
	end

	LuarmorAPI.script_id = "0ae9fe4cf963e3a13d25eed0e2ce5940"
	local checkOk, status = pcall(function() return LuarmorAPI.check_key(keyStr) end)
	if not checkOk or type(status) ~= "table" then
		onFail("check_error")
		return
	end

	local code = status.code or ""
	local data = status.data
	if code ~= "KEY_VALID" then
		ClearKey()
		onFail(code, status.message)
		return
	end

	local expire = data and data.auth_expire or 0
	if expire and expire > 0 and expire ~= -1 and expire <= os.time() then
		ClearKey()
		onFail("KEY_EXPIRED", "Key expired")
		return
	end

	local permanent = (not expire) or expire == 0 or expire == -1
	local elapsedStr = string.format("%.2fs", os.clock() - startTime)

	SaveKey(keyStr)
	getgenv().script_key = keyStr
	getgenv().key = keyStr
	getgenv().key_expire = expire
	getgenv().key_note = (data and data.note) or ""
	getgenv().key_executions = (data and data.total_executions) or 0
	if type(_G) == "table" then _G.script_key = keyStr end
	if type(shared) == "table" then shared.script_key = keyStr end
	pcall(function()
		if type(getrenv) == "function" then
			local envRenv = getrenv()
			if type(envRenv) == "table" then envRenv.script_key = keyStr end
		end
	end)

	onStatus("Key valid! Loading via Luarmor...")
	onSuccess({ permanent = permanent, expire = expire, elapsedStr = elapsedStr })
	LoadStockLoader()
end

local function ShowKeyUI()
	local submitting = false
	local gameName = "Unknown"
	pcall(function()
		gameName = game:GetService("MarketplaceService"):GetProductInfo(game.PlaceId).Name
	end)

	local supportInfo = {
		{ label = "Discord", value = "discord.gg/quantumonyx" },
		{ label = "Game", value = gameName },
		{ label = "Version", value = "v.Freemium" },
	}

	local SG = Instance.new("ScreenGui")
	SG.Name = "KL_" .. tostring(math.random(1e6))
	SG.ZIndexBehavior = Enum.ZIndexBehavior.Global
	SG.ResetOnSpawn = false
	SG.IgnoreGuiInset = true
	Protect(SG)

	local Backdrop = New("Frame", {
		BackgroundColor3 = Color3.fromRGB(0, 0, 0),
		BackgroundTransparency = 0.45,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 1, 0),
		ZIndex = 200,
		Parent = SG,
	})

	local W, H = 460, 324
	local Card = New("Frame", {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.5, 0),
		Size = UDim2.new(0, W, 0, H),
		BackgroundColor3 = Color3.fromRGB(15, 12, 24),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		ZIndex = 201,
		ClipsDescendants = true,
		Parent = SG,
		Children = {
			New("UICorner", { CornerRadius = UDim.new(0, 14) }),
			New("UIStroke", {
				Color = Color3.fromRGB(120, 60, 220),
				Transparency = 0.3,
				Thickness = 1.5,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
			}),
		}
	})

	New("Frame", {
		BackgroundColor3 = Color3.fromRGB(80, 20, 160),
		BackgroundTransparency = 0.85,
		BorderSizePixel = 0,
		Position = UDim2.new(0, -60, 0, -60),
		Size = UDim2.new(0, 220, 0, 220),
		ZIndex = 201,
		Parent = Card,
		Children = { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }
	})
	New("Frame", {
		BackgroundColor3 = Color3.fromRGB(40, 10, 110),
		BackgroundTransparency = 0.85,
		BorderSizePixel = 0,
		Position = UDim2.new(1, -100, 1, -100),
		Size = UDim2.new(0, 180, 0, 180),
		ZIndex = 201,
		Parent = Card,
		Children = { New("UICorner", { CornerRadius = UDim.new(1, 0) }) }
	})

	local Header = New("Frame", {
		BackgroundColor3 = Color3.fromRGB(22, 16, 36),
		BackgroundTransparency = 0,
		BorderSizePixel = 0,
		Size = UDim2.new(1, 0, 0, 44),
		ZIndex = 202,
		Parent = Card,
		Children = {
			New("UICorner", { CornerRadius = UDim.new(0, 14) }),
			New("Frame", {
				BackgroundColor3 = Color3.fromRGB(22, 16, 36),
				BackgroundTransparency = 0,
				BorderSizePixel = 0,
				Position = UDim2.new(0, 0, 0.5, 0),
				Size = UDim2.new(1, 0, 0.5, 0),
				ZIndex = 202
			}),
		}
	})

	New("ImageLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 13, 0.5, -8),
		Size = UDim2.new(0, 16, 0, 16),
		Image = "rbxassetid://7733992528",
		ImageColor3 = Color3.fromRGB(155, 90, 255),
		ZIndex = 203,
		Parent = Header
	})

	New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 35, 0, 0),
		Size = UDim2.new(1, -130, 1, 0),
		Font = Enum.Font.FredokaOne,
		Text = "Quantum Onyx — Key System",
		TextColor3 = Color3.fromRGB(220, 200, 255),
		TextSize = 14,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 203,
		Parent = Header
	})

	local Body = New("Frame", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 18, 0, 56),
		Size = UDim2.new(1, -36, 1, -72),
		ZIndex = 202,
		Parent = Card,
	})

	local KeyBox = New("TextBox", {
		BackgroundColor3 = Color3.fromRGB(24, 18, 40),
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0, 0),
		Size = UDim2.new(1, 0, 0, 38),
		Font = Enum.Font.Gotham,
		PlaceholderText = "Paste or enter your key...",
		PlaceholderColor3 = Color3.fromRGB(130, 115, 165),
		Text = LoadSavedKey(),
		TextColor3 = Color3.fromRGB(240, 230, 255),
		TextSize = 13,
		ClearTextOnFocus = false,
		ZIndex = 203,
		Parent = Body,
		Children = {
			New("UICorner", { CornerRadius = UDim.new(0, 8) }),
			New("UIStroke", { Color = Color3.fromRGB(95, 50, 180), Thickness = 1 }),
		}
	})

	local StatusLabel = New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 0, 0, 44),
		Size = UDim2.new(1, 0, 0, 20),
		Font = Enum.Font.Gotham,
		Text = "Executor: " .. GetExecutorName() .. " | HWID: " .. GetHWID(),
		TextColor3 = Color3.fromRGB(165, 150, 205),
		TextSize = 11,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 203,
		Parent = Body,
	})

	local SubmitBtn = New("TextButton", {
		BackgroundColor3 = Color3.fromRGB(115, 55, 225),
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0, 72),
		Size = UDim2.new(1, 0, 0, 36),
		Font = Enum.Font.FredokaOne,
		Text = "Verify & Launch",
		TextColor3 = Color3.fromRGB(255, 255, 255),
		TextSize = 14,
		AutoButtonColor = true,
		ZIndex = 203,
		Parent = Body,
		Children = { New("UICorner", { CornerRadius = UDim.new(0, 8) }) }
	})

	local RejoinToggleBtn = New("TextButton", {
		BackgroundColor3 = AutoRejoinState.enabled and Color3.fromRGB(45, 130, 75) or Color3.fromRGB(36, 28, 58),
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0, 116),
		Size = UDim2.new(1, 0, 0, 32),
		Font = Enum.Font.GothamBold,
		Text = "Auto Rejoin (Low Server): " .. (AutoRejoinState.enabled and "ON" or "OFF"),
		TextColor3 = Color3.fromRGB(235, 225, 255),
		TextSize = 12,
		ZIndex = 203,
		Parent = Body,
		Children = {
			New("UICorner", { CornerRadius = UDim.new(0, 8) }),
			New("UIStroke", { Color = Color3.fromRGB(95, 50, 180), Thickness = 1 }),
		}
	})

	local function RefreshRejoinButton()
		RejoinToggleBtn.Text = "Auto Rejoin (Low Server): " .. (AutoRejoinState.enabled and "ON" or "OFF")
		RejoinToggleBtn.BackgroundColor3 = AutoRejoinState.enabled and Color3.fromRGB(45, 130, 75) or Color3.fromRGB(36, 28, 58)
	end

	table.insert(AutoRejoinState.listeners, RefreshRejoinButton)

	RejoinToggleBtn.MouseButton1Click:Connect(function()
		CircleRipple(RejoinToggleBtn, Mouse.X, Mouse.Y)
		SetAutoRejoinEnabled(not AutoRejoinState.enabled)
		RefreshRejoinButton()
	end)

	local FreeBtn = New("TextButton", {
		BackgroundColor3 = Color3.fromRGB(32, 24, 52),
		BorderSizePixel = 0,
		Position = UDim2.new(0, 0, 0, 156),
		Size = UDim2.new(0.49, 0, 0, 32),
		Font = Enum.Font.GothamBold,
		Text = "Free Script",
		TextColor3 = Color3.fromRGB(210, 195, 255),
		TextSize = 12,
		ZIndex = 203,
		Parent = Body,
		Children = {
			New("UICorner", { CornerRadius = UDim.new(0, 8) }),
			New("UIStroke", { Color = Color3.fromRGB(95, 50, 180), Thickness = 1 }),
		}
	})

	local HopNowBtn = New("TextButton", {
		BackgroundColor3 = Color3.fromRGB(32, 24, 52),
		BorderSizePixel = 0,
		Position = UDim2.new(0.51, 0, 0, 156),
		Size = UDim2.new(0.49, 0, 0, 32),
		Font = Enum.Font.GothamBold,
		Text = "Hop Low Server Now",
		TextColor3 = Color3.fromRGB(165, 235, 195),
		TextSize = 12,
		ZIndex = 203,
		Parent = Body,
		Children = {
			New("UICorner", { CornerRadius = UDim.new(0, 8) }),
			New("UIStroke", { Color = Color3.fromRGB(70, 150, 105), Thickness = 1 }),
		}
	})

	HopNowBtn.MouseButton1Click:Connect(function()
		CircleRipple(HopNowBtn, Mouse.X, Mouse.Y)
		SetAutoRejoinEnabled(true)
		StatusLabel.Text = "Searching for a low-player server..."
		RejoinServer(true)
	end)

	FreeBtn.MouseButton1Click:Connect(function()
		CircleRipple(FreeBtn, Mouse.X, Mouse.Y)
		StatusLabel.Text = "Loading free script..."
		LoadScript("Free")
		SG:Destroy()
	end)

	local MetaLabel = New("TextLabel", {
		BackgroundTransparency = 1,
		Position = UDim2.new(0, 0, 1, -20),
		Size = UDim2.new(1, 0, 0, 18),
		Font = Enum.Font.Gotham,
		Text = supportInfo[1].label .. ": " .. supportInfo[1].value .. "  •  " .. supportInfo[2].label .. ": " .. supportInfo[2].value .. "  •  " .. supportInfo[3].value,
		TextColor3 = Color3.fromRGB(135, 120, 175),
		TextSize = 10,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 203,
		Parent = Body,
	})

	SubmitBtn.MouseButton1Click:Connect(function()
		if submitting then return end
		submitting = true
		CircleRipple(SubmitBtn, Mouse.X, Mouse.Y)
		ResolveAndLoadKey(KeyBox.Text, {
			onStatus = function(msg)
				StatusLabel.Text = msg
			end,
			onSuccess = function(info)
				StatusLabel.Text = "Loaded in " .. info.elapsedStr .. " (" .. ToTime(info.expire) .. ")"
				task.wait(0.4)
				SG:Destroy()
			end,
			onFail = function(errCode, errMsg)
				submitting = false
				StatusLabel.Text = "Error: " .. tostring(errMsg or errCode)
			end,
		})
	end)

	-- Перетаскивание окна за шапку
	local dragging, dragInput, dragStart, startPos
	Header.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = Card.Position
			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)
	Header.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input == dragInput and dragging then
			local delta = input.Position - dragStart
			Card.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)
end

-- Автозапуск при входе на сервер, если Auto Rejoin был включён до телепортации
local wasAutoRejoinEnabled = LoadAutoRejoinState()

if wasAutoRejoinEnabled then
	SetAutoRejoinEnabled(true)
	local savedKey = LoadSavedKey()
	if savedKey ~= "" then
		ResolveAndLoadKey(savedKey, {
			onStatus = function(msg)
				print("[Quantum Onyx]", msg)
			end,
			onSuccess = function()
				Notify("Quantum Onyx", "Auto Rejoin активен. Скрипт перезапущен!", nil, 4)
			end,
			onFail = function()
				ShowKeyUI()
			end,
		})
	else
		ShowKeyUI()
	end
else
	ShowKeyUI()
end
