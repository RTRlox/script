repeat task.wait() until game:IsLoaded()
local P, H, T, R, Tw = game:GetService("Players"), game:GetService("HttpService"), game:GetService("TeleportService"), game:GetService("ReplicatedStorage"), game:GetService("TweenService")
local LP, PID, ign, hop, tried = P.LocalPlayer, game.PlaceId, {}, false, {[game.JobId]=true}
local Comm = function() return R:FindFirstChild("Remotes") and R.Remotes:FindFirstChild("CommF_") end

task.spawn(function() while not LP.Character do pcall(function() Comm():InvokeServer("SetTeam","Pirates") end) task.wait(1) end end)
repeat task.wait() until LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")

local function serverHop()
    if hop then return end hop = true
    local req = request or http_request or (syn and syn.request) if not req then return end
    while task.wait(3.5) do pcall(function()
        local d = H:JSONDecode(req({Url="https://games.roblox.com/v1/games/"..PID.."/servers/Public?sortOrder=Asc&limit=100",Method="GET"}).Body)
        local c = {} for _,s in ipairs(d.data or {}) do if s.playing < s.maxPlayers-1 and not tried[s.id] then table.insert(c,s.id) end end
        if #c>0 then local id=c[math.random(1,#c)] tried[id]=true T:TeleportToPlaceInstance(PID,id,LP) else tried={[game.JobId]=true} end
    end) end
end

task.spawn(function() while task.wait(15) do pcall(function() Comm():InvokeServer("Cousin","Buy") end) end end)

task.spawn(function() while task.wait(1) do
    local t = LP.Character:FindFirstChildOfClass("Tool") or LP.Backpack:FindFirstChildOfClass("Tool")
    if t and t.Name:find("Fruit") then
        pcall(function() Comm():InvokeServer("StoreFruit",t.Name,t) end) task.wait(2.5)
        if t and t.Parent then
            ign[t.Name] = os.clock() + 30
            pcall(function() LP.Character.Humanoid:EquipTool(t) task.wait(0.2) Comm():InvokeServer("Drop",t.Name) end)
            if t.Parent == LP.Character then t.Parent = workspace end
        end
    end
end end)

task.spawn(function() while task.wait(0.5) do if not hop then
    for _,o in ipairs(workspace:GetChildren()) do
        if o.Name:find("Fruit") and (not ign[o.Name] or os.clock()>ign[o.Name]) then
            local p = o:FindFirstChild("Handle") or (o:IsA("BasePart") and o)
            if p and LP.Character and LP.Character:FindFirstChild("HumanoidRootPart") then
                local hrp = LP.Character.HumanoidRootPart
                Tw:Create(hrp, TweenInfo.new(math.clamp((hrp.Position-p.Position).Magnitude/350, 0.2, 20), Enum.EasingStyle.Linear), {CFrame=p.CFrame+Vector3.new(0,1.5,0)}):Play()
                task.wait(1) break
            end
        end
    end
end end end)

task.wait(12)
local s = os.clock()
while os.clock()-s < 300 do
    local f = false for _,o in ipairs(workspace:GetChildren()) do if o.Name:find("Fruit") and (not ign[o.Name] or os.clock()>ign[o.Name]) then f=true break end end
    if not f then break end task.wait(2)
end
serverHop()\
