-- language: Lua, file: rivals_smith_v13.lua, target: Roblox Rivals, executor: Xeno
-- ESP + 에임봇(J) + Fly(L, Shift/Ctrl) + NoClip(N) + K 면제

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local UIS = game:GetService("UserInputService")
local CoreGui = game:GetService("CoreGui")
local Camera = Workspace.CurrentCamera
local LP = Players.LocalPlayer

local Cfg = {
    esp_on = true, esp_hl = true, esp_name = true, esp_dist = true,
    esp_team = true, esp_max = 2000,
    aim_on = true, aim_auto = true, aim_fov = 2000, aim_smooth = 2.0, aim_pred = true,
    aim_team = true, aim_wall = true, aim_part = "Head",
    fly_on = false, fly_speed = 60, fly_key = Enum.KeyCode.L,
    noclip_on = false, noclip_key = Enum.KeyCode.N,
    aim_toggle_key = Enum.KeyCode.J,
    exempt_key = Enum.KeyCode.K,
    team_threshold = 45,
}

local exempt = {}

-- ===== 유틸 =====
local function root(p)
    local c = p.Character
    return c and (c:FindFirstChild("HumanoidRootPart") or c:FindFirstChild("Head"))
end
local function hum(p)
    local c = p.Character
    return c and c:FindFirstChildOfClass("Humanoid")
end
local function visible(part)
    if not part then return false end
    local o = Camera.CFrame.Position
    local hit = Workspace:FindPartOnRayWithIgnoreList(Ray.new(o, part.Position - o), {LP.Character, part.Parent})
    return hit == nil
end

-- ===== 팀 판정 =====
local spawnPos, spawnTime = {}, {}
local ROUND_STALE = 20

local function recordSpawns()
    local now = os.clock()
    for _, p in ipairs(Players:GetPlayers()) do
        local r = root(p)
        if r then spawnPos[p] = r.Position spawnTime[p] = now end
    end
end

local function teammate(p)
    if p == LP then return true end
    if LP.Team ~= nil and p.Team ~= nil then return LP.Team == p.Team end
    local a, b = spawnPos[LP], spawnPos[p]
    local ta, tb = spawnTime[LP], spawnTime[p]
    local now = os.clock()
    if a and b and ta and tb then
        local fresh = (now - ta < ROUND_STALE) and (now - tb < ROUND_STALE)
        if fresh then
            if (a - b).Magnitude < Cfg.team_threshold then
                local ra, rb = root(LP), root(p)
                if ra and rb and (ra.Position - rb.Position).Magnitude > 200 then
                    return false
                end
                return true
            end
        end
    end
    return false
end

-- ===== ESP =====
local espFolder = Instance.new("Folder")
espFolder.Name = "SMITH_ESP"
espFolder.Parent = Workspace
local cache = {}

local function buildESP(p)
    local char = p.Character
    if not char then return end
    local hl = Instance.new("Highlight")
    hl.Name = "SMITH_HL"
    hl.FillColor = Color3.fromRGB(255, 60, 60)
    hl.OutlineColor = Color3.fromRGB(255, 255, 255)
    hl.FillTransparency = 0.5
    hl.Parent = char

    local bb = Instance.new("BillboardGui")
    bb.Name = "SMITH_BB"
    bb.AlwaysOnTop = true
    bb.Size = UDim2.new(0, 120, 0, 40)
    bb.StudsOffset = Vector3.new(0, 3, 0)
    bb.Parent = espFolder

    local nm = Instance.new("TextLabel")
    nm.Size = UDim2.new(1, 0, 0.5, 0)
    nm.BackgroundTransparency = 1
    nm.TextColor3 = Color3.new(1, 1, 1)
    nm.TextStrokeTransparency = 0
    nm.TextScaled = true
    nm.Parent = bb

    local ds = Instance.new("TextLabel")
    ds.Size = UDim2.new(1, 0, 0.5, 0)
    ds.Position = UDim2.new(0, 0, 0.5, 0)
    ds.BackgroundTransparency = 1
    ds.TextColor3 = Color3.fromRGB(200, 200, 200)
    ds.TextStrokeTransparency = 0
    ds.TextScaled = true
    ds.Parent = bb

    cache[p] = {hl=hl, bb=bb, nm=nm, ds=ds}
end

local function updateESP()
    for _, p in ipairs(Players:GetPlayers()) do
        if p == LP then continue end
        local c = p.Character
        local h = hum(p)
        if not (c and h and h.Health > 0) then
            if cache[p] then cache[p].hl.Adornee = nil cache[p].bb.Adornee = nil end
            continue
        end
        if not cache[p] or cache[p].hl.Parent ~= c then
            if cache[p] then
                pcall(function() cache[p].hl:Destroy() cache[p].bb:Destroy() end)
                cache[p] = nil
            end
            buildESP(p)
        end
        local e = cache[p]
        if not e then continue end
        local r = root(p)
        local d = r and (r.Position - Camera.CFrame.Position).Magnitude or 0
        local tm = teammate(p)
        local ex = exempt[p] == true
        local show = Cfg.esp_on and d <= Cfg.esp_max and not (Cfg.esp_team and tm)
        e.hl.Adornee = Cfg.esp_hl and show and c or nil
        e.bb.Adornee = (Cfg.esp_name or Cfg.esp_dist) and show and r or nil
        e.nm.Visible = Cfg.esp_name
        e.ds.Visible = Cfg.esp_dist
        e.nm.Text = p.Name .. (ex and " [면제]" or "")
        e.ds.Text = string.format("%d", d)
        if tm then
            e.hl.FillColor = Color3.fromRGB(60, 255, 60)
            e.nm.TextColor3 = Color3.fromRGB(60, 255, 60)
        elseif ex then
            e.hl.FillColor = Color3.fromRGB(160, 160, 160)
            e.nm.TextColor3 = Color3.fromRGB(160, 160, 160)
        else
            e.hl.FillColor = Color3.fromRGB(255, 60, 60)
            e.nm.TextColor3 = Color3.new(1, 1, 1)
        end
    end
end

-- ===== 에임봇 =====
local function findTarget()
    local bestPart, bestPlr, bestDist = nil, nil, Cfg.aim_fov
    local center = Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y/2)
    for _, p in ipairs(Players:GetPlayers()) do
        if p == LP then continue end
        if Cfg.aim_team and teammate(p) then continue end
        if exempt[p] then continue end
        local c = p.Character
        local h = hum(p)
        if not (c and h and h.Health > 0) then continue end
        local part = c:FindFirstChild(Cfg.aim_part) or root(p)
        if not part then continue end
        local sp, on = Camera:WorldToViewportPoint(part.Position)
        if not on then continue end
        local d = (Vector2.new(sp.X, sp.Y) - center).Magnitude
        if d > bestDist then continue end
        if Cfg.aim_wall and not visible(part) then continue end
        bestPart = part
        bestPlr = p
        bestDist = d
    end
    return bestPart, bestPlr
end

local function aimStep()
    if not (Cfg.aim_on and Cfg.aim_auto) then return end
    local part, plr = findTarget()
    if not part or not plr then return end
    local tp = part.Position
    if Cfg.aim_pred then tp = tp + part.AssemblyLinearVelocity * 0.02 end
    local sp, on = Camera:WorldToViewportPoint(tp)
    if not on then return end
    local center = Vector2.new(Camera.ViewportSize.X/2, Camera.ViewportSize.Y/2)
    local dx = (sp.X - center.X) * Cfg.aim_smooth
    local dy = (sp.Y - center.Y) * Cfg.aim_smooth
    if mousemoverel then mousemoverel(dx, dy) end
end

-- ===== Fly =====
local bodyVel, alignOri, flyAttached = nil, nil, false

local function startFly()
    if flyAttached then return end
    local r = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if not r then return end
    bodyVel = Instance.new("BodyVelocity")
    bodyVel.Name = "SMITH_FLY_VEL"
    bodyVel.MaxForce = Vector3.new(1e5, 1e5, 1e5)
    bodyVel.Velocity = Vector3.zero
    bodyVel.Parent = r
    alignOri = Instance.new("AlignOrientation")
    alignOri.Name = "SMITH_FLY_ORI"
    alignOri.Mode = Enum.OrientationAlignmentMode.OneAttachment
    alignOri.PrimaryAxisOnly = false
    alignOri.CFrame = CFrame.new()
    alignOri.Parent = r
    flyAttached = true
end

local function stopFly()
    if not flyAttached then return end
    if bodyVel then bodyVel:Destroy() bodyVel = nil end
    if alignOri then alignOri:Destroy() alignOri = nil end
    flyAttached = false
end

local function updateFly()
    if not flyAttached then return end
    local r = LP.Character and LP.Character:FindFirstChild("HumanoidRootPart")
    if not r then stopFly() return end
    local move = Vector3.zero
    local look = Camera.CFrame.LookVector
    local flatLook = Vector3.new(look.X, 0, look.Z)
    if flatLook.Magnitude > 0 then flatLook = flatLook.Unit end
    local rv = Camera.CFrame.RightVector
    local flatRight = Vector3.new(rv.X, 0, rv.Z)
    if flatRight.Magnitude > 0 then flatRight = flatRight.Unit end
    if UIS:IsKeyDown(Enum.KeyCode.W) then move += flatLook end
    if UIS:IsKeyDown(Enum.KeyCode.S) then move -= flatLook end
    if UIS:IsKeyDown(Enum.KeyCode.A) then move -= flatRight end
    if UIS:IsKeyDown(Enum.KeyCode.D) then move += flatRight end
    if UIS:IsKeyDown(Enum.KeyCode.LeftShift) then move += Vector3.new(0, 1, 0) end
    if UIS:IsKeyDown(Enum.KeyCode.LeftControl) then move -= Vector3.new(0, 1, 0) end
    if move.Magnitude > 0 then move = move.Unit * Cfg.fly_speed end
    bodyVel.Velocity = move
    alignOri.CFrame = Camera.CFrame
end

-- ===== NoClip =====
local origCanCollide = {} -- [part] = 원래 값

local function applyNoClip(on)
    local char = LP.Character
    if not char then return end
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            if on then
                if origCanCollide[part] == nil then
                    origCanCollide[part] = part.CanCollide
                end
                part.CanCollide = false
            else
                if origCanCollide[part] ~= nil then
                    part.CanCollide = origCanCollide[part]
                    origCanCollide[part] = nil
                end
            end
        end
    end
end

local function updateNoClip()
    if not Cfg.noclip_on then return end
    local char = LP.Character
    if not char then return end
    -- 매 프레임 새로 생긴 파트까지 커버
    for _, part in ipairs(char:GetDescendants()) do
        if part:IsA("BasePart") then
            if part.CanCollide then
                if origCanCollide[part] == nil then
                    origCanCollide[part] = true
                end
                part.CanCollide = false
            end
        end
    end
end

-- ===== 키 토글 =====
UIS.InputBegan:Connect(function(input, processed)
    if processed then return end
    if input.KeyCode == Cfg.fly_key then
        Cfg.fly_on = not Cfg.fly_on
        if Cfg.fly_on then startFly() else stopFly() end
    elseif input.KeyCode == Cfg.aim_toggle_key then
        Cfg.aim_on = not Cfg.aim_on
    elseif input.KeyCode == Cfg.noclip_key then
        Cfg.noclip_on = not Cfg.noclip_on
        applyNoClip(Cfg.noclip_on)
    elseif input.KeyCode == Cfg.exempt_key then
        local part, plr = findTarget()
        if plr then
            if exempt[plr] then exempt[plr] = nil else exempt[plr] = true end
        end
    end
end)

LP.CharacterAdded:Connect(function()
    stopFly()
    origCanCollide = {}
    task.wait(0.5)
    recordSpawns()
    if Cfg.noclip_on then applyNoClip(true) end
end)

-- ===== FOV 서클 =====
local fovCircle = Instance.new("Frame")
fovCircle.BackgroundTransparency = 1
fovCircle.BorderSizePixel = 2
fovCircle.BorderColor3 = Color3.new(1, 1, 1)
fovCircle.AnchorPoint = Vector2.new(0.5, 0.5)
fovCircle.Size = UDim2.new(0, Cfg.aim_fov*2, 0, Cfg.aim_fov*2)
fovCircle.Visible = false
fovCircle.Parent = CoreGui

-- ===== GUI =====
local gui = Instance.new("ScreenGui")
gui.Name = "SMITH_GUI"
gui.ResetOnSpawn = false
gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
gui.Parent = CoreGui

local main = Instance.new("Frame")
main.Size = UDim2.new(0, 280, 0, 640)
main.Position = UDim2.new(0, 20, 0, 80)
main.BackgroundColor3 = Color3.fromRGB(22, 22, 26)
main.BorderSizePixel = 0
main.Active = true
main.Draggable = true
main.Parent = gui
Instance.new("UICorner", main).CornerRadius = UDim.new(0, 8)

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, 0, 0, 32)
title.BackgroundColor3 = Color3.fromRGB(32, 32, 38)
title.BorderSizePixel = 0
title.Text = "SMITH — Rivals"
title.TextColor3 = Color3.fromRGB(230, 230, 240)
title.Font = Enum.Font.GothamBold
title.TextSize = 14
title.Parent = main
Instance.new("UICorner", title).CornerRadius = UDim.new(0, 8)

local content = Instance.new("ScrollingFrame")
content.Size = UDim2.new(1, 0, 1, -32)
content.Position = UDim2.new(0, 0, 0, 32)
content.BackgroundTransparency = 1
content.BorderSizePixel = 0
content.ScrollBarThickness = 4
content.CanvasSize = UDim2.new(0, 0, 0, 0)
content.AutomaticCanvasSize = Enum.AutomaticSize.Y
content.Parent = main

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 6)
layout.SortOrder = Enum.SortOrder.LayoutOrder
layout.Parent = content

local pad = Instance.new("UIPadding")
pad.PaddingTop = UDim.new(0, 8)
pad.PaddingLeft = UDim.new(0, 10)
pad.PaddingRight = UDim.new(0, 10)
pad.PaddingBottom = UDim.new(0, 8)
pad.Parent = content

local function section(text)
    local l = Instance.new("TextLabel")
    l.Size = UDim2.new(1, 0, 0, 20)
    l.BackgroundTransparency = 1
    l.Text = text
    l.TextColor3 = Color3.fromRGB(150, 150, 165)
    l.Font = Enum.Font.GothamBold
    l.TextSize = 11
    l.TextXAlignment = Enum.TextXAlignment.Left
    l.Parent = content
end

local function toggle(text, get, set)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 26)
    row.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
    row.BorderSizePixel = 0
    row.Parent = content
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 4)

    local lb = Instance.new("TextLabel")
    lb.Size = UDim2.new(1, -50, 1, 0)
    lb.Position = UDim2.new(0, 8, 0, 0)
    lb.BackgroundTransparency = 1
    lb.Text = text
    lb.TextColor3 = Color3.fromRGB(220, 220, 230)
    lb.Font = Enum.Font.Gotham
    lb.TextSize = 12
    lb.TextXAlignment = Enum.TextXAlignment.Left
    lb.Parent = row

    local st = Instance.new("TextLabel")
    st.Size = UDim2.new(0, 40, 0, 18)
    st.Position = UDim2.new(1, -46, 0.5, -9)
    st.BackgroundColor3 = get() and Color3.fromRGB(80, 200, 120) or Color3.fromRGB(60, 60, 70)
    st.BorderSizePixel = 0
    st.Text = get() and "ON" or "OFF"
    st.TextColor3 = Color3.new(1, 1, 1)
    st.Font = Enum.Font.GothamBold
    st.TextSize = 10
    st.Parent = row
    Instance.new("UICorner", st).CornerRadius = UDim.new(0, 4)

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, 0, 1, 0)
    btn.BackgroundTransparency = 1
    btn.Text = ""
    btn.Parent = row

    btn.MouseButton1Click:Connect(function()
        set(not get())
        st.Text = get() and "ON" or "OFF"
        st.BackgroundColor3 = get() and Color3.fromRGB(80, 200, 120) or Color3.fromRGB(60, 60, 70)
    end)
end

local function slider(text, mn, mx, get, set, isInt)
    local row = Instance.new("Frame")
    row.Size = UDim2.new(1, 0, 0, 42)
    row.BackgroundColor3 = Color3.fromRGB(30, 30, 36)
    row.BorderSizePixel = 0
    row.Parent = content
    Instance.new("UICorner", row).CornerRadius = UDim.new(0, 4)

    local lb = Instance.new("TextLabel")
    lb.Size = UDim2.new(1, -60, 0, 18)
    lb.Position = UDim2.new(0, 8, 0, 2)
    lb.BackgroundTransparency = 1
    lb.Text = text
    lb.TextColor3 = Color3.fromRGB(220, 220, 230)
    lb.Font = Enum.Font.Gotham
    lb.TextSize = 12
    lb.TextXAlignment = Enum.TextXAlignment.Left
    lb.Parent = row

    local vl = Instance.new("TextLabel")
    vl.Size = UDim2.new(0, 50, 0, 18)
    vl.Position = UDim2.new(1, -56, 0, 2)
    vl.BackgroundTransparency = 1
    vl.Text = tostring(get())
    vl.TextColor3 = Color3.fromRGB(180, 180, 200)
    vl.Font = Enum.Font.Gotham
    vl.TextSize = 11
    vl.TextXAlignment = Enum.TextXAlignment.Right
    vl.Parent = row

    local bar = Instance.new("Frame")
    bar.Size = UDim2.new(1, -16, 0, 8)
    bar.Position = UDim2.new(0, 8, 0, 24)
    bar.BackgroundColor3 = Color3.fromRGB(50, 50, 60)
    bar.BorderSizePixel = 0
    bar.Parent = row
    Instance.new("UICorner", bar).CornerRadius = UDim.new(0, 4)

    local fill = Instance.new("Frame")
    fill.Size = UDim2.new((get()-mn)/(mx-mn), 0, 1, 0)
    fill.BackgroundColor3 = Color3.fromRGB(100, 160, 255)
    fill.BorderSizePixel = 0
    fill.Parent = bar
    Instance.new("UICorner", fill).CornerRadius = UDim.new(0, 4)

    local function setFromX(x)
        local rel = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
        local v = mn + rel * (mx - mn)
        if isInt then v = math.floor(v + 0.5) end
        set(v)
        vl.Text = isInt and tostring(v) or string.format("%.2f", v)
        fill.Size = UDim2.new(rel, 0, 1, 0)
        fovCircle.Size = UDim2.new(0, Cfg.aim_fov*2, 0, Cfg.aim_fov*2)
    end

    local btn = Instance.new("TextButton")
    btn.Size = UDim2.new(1, -16, 0, 20)
    btn.Position = UDim2.new(0, 8, 0, 20)
    btn.BackgroundTransparency = 1
    btn.Text = ""
    btn.Parent = row

    local dragging = false
    btn.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            setFromX(i.Position.X)
        end
    end)
    UIS.InputChanged:Connect(function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            setFromX(i.Position.X)
        end
    end)
    UIS.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
end

section("ESP")
toggle("ESP 전체", function() return Cfg.esp_on end, function(v) Cfg.esp_on = v end)
toggle("하이라이트", function() return Cfg.esp_hl end, function(v) Cfg.esp_hl = v end)
toggle("이름", function() return Cfg.esp_name end, function(v) Cfg.esp_name = v end)
toggle("거리", function() return Cfg.esp_dist end, function(v) Cfg.esp_dist = v end)
toggle("팀 체크", function() return Cfg.esp_team end, function(v) Cfg.esp_team = v end)
slider("최대 거리", 50, 5000, function() return Cfg.esp_max end, function(v) Cfg.esp_max = v end, true)

section("AIMBOT (J 토글 / K 면제)")
toggle("에임봇", function() return Cfg.aim_on end, function(v) Cfg.aim_on = v end)
toggle("자동 조준", function() return Cfg.aim_auto end, function(v) Cfg.aim_auto = v end)
toggle("예측", function() return Cfg.aim_pred end, function(v) Cfg.aim_pred = v end)
toggle("팀 체크", function() return Cfg.aim_team end, function(v) Cfg.aim_team = v end)
toggle("벽 체크", function() return Cfg.aim_wall end, function(v) Cfg.aim_wall = v end)
toggle("FOV 표시", function() return fovCircle.Visible end, function(v) fovCircle.Visible = v end)
slider("FOV", 10, 5000, function() return Cfg.aim_fov end, function(v) Cfg.aim_fov = v end, true)
slider("스무딩", 0.01, 2.0, function() return Cfg.aim_smooth end, function(v) Cfg.aim_smooth = v end, false)

section("FLY (L 토글)")
toggle("플라이 (L)", function() return Cfg.fly_on end, function(v)
    Cfg.fly_on = v
    if v then startFly() else stopFly() end
end)
slider("플라이 속도", 10, 300, function() return Cfg.fly_speed end, function(v) Cfg.fly_speed = v end, true)

section("NOCLIP (N 토글)")
toggle("노클립 (N)", function() return Cfg.noclip_on end, function(v)
    Cfg.noclip_on = v
    applyNoClip(v)
end)

-- ===== 루프 =====
RunService.RenderStepped:Connect(function()
    updateESP()
    aimStep()
    updateFly()
    updateNoClip()
    local c = Camera.ViewportSize / 2
    fovCircle.Position = UDim2.new(0, c.X, 0, c.Y)
end)

Players.PlayerRemoving:Connect(function(p)
    spawnPos[p] = nil
    spawnTime[p] = nil
    exempt[p] = nil
    if cache[p] then
        pcall(function() cache[p].hl:Destroy() cache[p].bb:Destroy() end)
        cache[p] = nil
    end
end)

task.wait(1)
recordSpawns()

print("[SMITH] v13 loaded — NoClip (N) added")
