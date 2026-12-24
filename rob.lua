--[[
==========================================================
   MADX HUB  |  ROB RAID [Beta]  |  v1.1
   Game   : Rob Raid  (placeId 87822890065772)
   Toggle menu : RIGHT SHIFT      Unload : END
   Aim hold    : RMB              Fly : F      ESP : V
==========================================================
   Nama objek (cash / prompt / tool) bisa beda tiap update
   game. Edit tabel CFG di bawah kalau ada fitur kosong.
==========================================================
]]

--========================= CLEANUP =========================
if getgenv then
    local old = getgenv().MADX_ROBRAID
    if old and old.destroy then pcall(old.destroy) end
    getgenv().MADX_ROBRAID = nil
end

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInput = game:GetService("UserInputService")
local Tween = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
local HttpService = game:GetService("HttpService")
local WS = workspace
local LP = Players.LocalPlayer
local CAM = WS.CurrentCamera

local CoreGui = (function()
    local ok, svc = pcall(function() return game:GetService("CoreGui") end)
    if ok then return svc end
    return LP:WaitForChild("PlayerGui")
end)()

local function env(name)
    local ok, v = pcall(function() return rawget(getfenv(), name) end)
    if ok and v ~= nil then return v end
    return rawget(_G, name)
end

local fireprox = env("fireproximityprompt")
local wfile = env("writefile")
local rfile = env("readfile")
local ifile = env("isfile")
local gethui_ = env("gethui")
local unpack_ = env("unpack") or table.unpack

--========================= CONFIG =========================
local CFG = {
    CashNames  = { "cash", "money", "loot", "bag", "valuable", "diamond", "gold", "stack", "briefcase" },
    RecoilVals = { "recoil", "spread", "kick", "sway", "bloom", "shake" },
    MaxESPDist = 600,
}

--========================= FLAGS ==========================
local F = {
    aimbot = false, silent = false, trigger = false, nospread = false,
    fov = 140, smooth = 0.30, predict = 0.12, wallcheck = false, friendcheck = true,
    hitpart = "Head",

    esp = false, ebox = true, ename = true, ehealth = true, eweapon = true,
    edist = true, echams = true, lootesp = false,
    fullbright = false, nofog = false, camfov = 70,

    speed = 16, jump = 50, fly = false, flyspeed = 45, noclip = false,
    infjump = false, heal = false, hitbox = false, hitboxsize = 6, antiafk = true,

    carfly = false, carnoclip = false, carboost = false, carboostspeed = 220,

    autoloot = false, lootradius = 32,

    wp = nil,
    debug = false,
    aimalways = false,   -- mobile: aim tanpa tahan RMB
}

--========================= STATE ==========================
local TGT, TGT_POS, SILENT_POS = nil, nil, nil
local MOBILE_AIM = false   -- ditahan dari tombol AIM di layar
local CONNS, ESP_OBJ, LOOT_OBJ, HITBOX = {}, {}, {}, {}

local function bind(sig, fn)
    local c = sig:Connect(fn)
    table.insert(CONNS, c)
    return c
end

-- wrap frame loops: satu instance rusak tidak boleh mematikan seluruh loop
local function loop(sig, fn)
    return bind(sig, function(...)
        local ok, err = pcall(fn, ...)
        if not ok and F.debug then warn("[madX] " .. tostring(err)) end
    end)
end

local function new(class, props, parent)
    local o = Instance.new(class)
    for k, v in pairs(props or {}) do o[k] = v end
    if parent then o.Parent = parent end
    return o
end

local function getChar(plr)
    plr = plr or LP
    local c = plr.Character
    if not c then return nil end
    local h = c:FindFirstChildOfClass("Humanoid")
    local hrp = c:FindFirstChild("HumanoidRootPart") or c:FindFirstChild("UpperTorso") or c:FindFirstChild("Torso")
    if h and hrp then return c, h, hrp end
    return nil
end

local function w2s(pos)
    if not CAM then return nil end
    local rel = CAM.CFrame:PointToObjectSpace(pos)
    local z = -rel.Z
    if z <= 0 then return nil end
    local vp = CAM.ViewportSize
    local h = (vp.Y * 0.5) / math.tan(math.rad(CAM.FieldOfView * 0.5))
    return Vector2.new(vp.X * 0.5 + (rel.X / z) * h, vp.Y * 0.5 - (rel.Y / z) * h)
end

local function visible(part)
    local char = getChar()
    if not char then return true end
    local origin = CAM.CFrame.Position
    local params = RaycastParams.new()
    params.FilterType = Enum.RaycastFilterType.Exclude
    params.FilterDescendantsInstances = { char }
    params.IgnoreWater = true
    local hit = WS:Raycast(origin, part.Position - origin, params)
    if not hit then return true end
    return hit.Instance:IsDescendantOf(part.Parent)
end

local function isFriend(plr)
    if not F.friendcheck then return false end
    local ok, res = pcall(function() return LP:IsFriendsWith(plr.UserId) end)
    return ok and res
end

local function notify(msg)
    local old = CoreGui:FindFirstChild("madXToast")
    if old then old:Destroy() end
    local sg = new("ScreenGui", {
        Name = "madXToast", ResetOnSpawn = false, IgnoreGuiInset = true,
        DisplayOrder = 999, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    })
    local ok = pcall(function() sg.Parent = gethui_ and gethui_() or CoreGui end)
    if not ok then sg.Parent = LP:WaitForChild("PlayerGui") end
    local f = new("Frame", {
        Size = UDim2.fromOffset(240, 34),
        Position = UDim2.new(0.5, -120, 1, -90),
        BackgroundColor3 = Color3.fromRGB(16, 16, 20),
        BackgroundTransparency = 0.08, BorderSizePixel = 0,
    }, sg)
    new("UICorner", { CornerRadius = UDim.new(0, 6) }, f)
    new("UIStroke", { Color = Color3.fromRGB(126, 66, 240), Transparency = 0.35 }, f)
    new("TextLabel", {
        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
        Font = Enum.Font.GothamMedium, TextSize = 12,
        TextColor3 = Color3.fromRGB(235, 235, 240), Text = "madX  " .. msg,
    }, f)
    Tween:Create(f, TweenInfo.new(0.25, Enum.EasingStyle.Quad), {
        Position = UDim2.new(0.5, -120, 1, -120),
    }):Play()
    task.delay(2.2, function()
        if f.Parent then
            Tween:Create(f, TweenInfo.new(0.3), { BackgroundTransparency = 1 }):Play()
            task.wait(0.32)
            if sg.Parent then sg:Destroy() end
        end
    end)
end

--========================= TARGETING =======================
local function getTarget(maxDist)
    local limit = maxDist or F.fov
    local center = Vector2.new(CAM.ViewportSize.X * 0.5, CAM.ViewportSize.Y * 0.5)
    local best, bestScore = nil, limit
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and (LP.Team == nil or p.Team ~= LP.Team) then
            local c, h = getChar(p)
            if c and h and h.Health > 0 and not isFriend(p) then
                local aimPart = c:FindFirstChild(F.hitpart) or c:FindFirstChild("HumanoidRootPart")
                if aimPart then
                    local sp = w2s(aimPart.Position)
                    if sp then
                        local d = (sp - center).Magnitude
                        if d < bestScore then
                            if not F.wallcheck or visible(aimPart) then
                                bestScore = d
                                best = { player = p, part = aimPart, char = c, hum = h }
                            end
                        end
                    end
                end
            end
        end
    end
    return best
end

--========================= SILENT AIM ======================
local SILENT_OK = false
local HOOK_MT, HOOK_OLD = nil, nil
local function unhook()
    if HOOK_MT and HOOK_OLD then
        pcall(function() setreadonly(HOOK_MT, false) end)
        pcall(function() HOOK_MT.__namecall = HOOK_OLD end)
        pcall(function() setreadonly(HOOK_MT, true) end)
        HOOK_MT, HOOK_OLD = nil, nil
    end
end

do
    local mt = getrawmetatable and getrawmetatable(game)
    if mt and hookmetamethod and getnamecallmethod then
        SILENT_OK = true
        HOOK_MT = mt
        local oldIdx = mt.__namecall
        HOOK_OLD = oldIdx
        pcall(function() setreadonly(mt, false) end)
        mt.__namecall = newcclosure(function(self, ...)
            local method = getnamecallmethod()
            if F.silent and SILENT_POS and (method == "FireServer" or method == "InvokeServer") then
                local args = { ... }
                local camPos = CAM.CFrame.Position
                local function patch(tbl, depth)
                    if depth > 2 then return end
                    for i = 1, #tbl do
                        local v = tbl[i]
                        if typeof(v) == "Vector3" then
                            if (v - camPos).Magnitude < 80 then tbl[i] = SILENT_POS end
                        elseif type(v) == "table" then
                            patch(v, depth + 1)
                        end
                    end
                end
                pcall(patch, args, 1)
                return oldIdx(self, unpack_(args))
            end
            return oldIdx(self, ...)
        end)
        pcall(function() setreadonly(mt, true) end)
    end
end

--=========================== UI ============================
local GUI = new("ScreenGui", {
    Name = "madX", ResetOnSpawn = false, IgnoreGuiInset = true,
    ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999,
})
do
    local ok = pcall(function() GUI.Parent = gethui_ and gethui_() or CoreGui end)
    if not ok then GUI.Parent = LP:WaitForChild("PlayerGui") end
end

--==== deteksi perangkat & ukuran layar ====
local IS_MOBILE = UserInput.TouchEnabled and not UserInput.KeyboardEnabled
local VPS = (CAM and CAM.ViewportSize) or Vector2.new(1280, 720)
if VPS.X < 10 or VPS.Y < 10 then VPS = Vector2.new(1280, 720) end
local MW = math.clamp(math.floor(VPS.X * 0.94), 300, 560)
local MH = math.clamp(math.floor(VPS.Y * 0.80), 340, 440)
local SIDEW  = IS_MOBILE and 86 or 118
local ROWH   = IS_MOBILE and 34 or 28
local BTNH   = IS_MOBILE and 34 or 26
local SLH    = IS_MOBILE and 48 or 40
local FONTS  = IS_MOBILE and 12 or 11
F.aimalways  = IS_MOBILE

local ESC = math.clamp(VPS.Y / 720, 0.78, 1.15)   -- skala ESP untuk layar kecil

local ACCENT = Color3.fromRGB(126, 66, 240)
local BG = Color3.fromRGB(14, 14, 18)
local BG2 = Color3.fromRGB(22, 22, 28)
local SUB = Color3.fromRGB(34, 34, 44)
local FG = Color3.fromRGB(232, 232, 238)

local MAIN = new("Frame", {
    Size = UDim2.fromOffset(MW, MH),
    Position = UDim2.new(0.5, -math.floor(MW / 2), 0.5, -math.floor(MH / 2)),
    BackgroundColor3 = BG, BorderSizePixel = 0,
}, GUI)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, MAIN)
new("UIStroke", { Color = Color3.fromRGB(48, 48, 60), Thickness = 1 }, MAIN)

local TOP = new("Frame", {
    Size = UDim2.new(1, 0, 0, 36), BackgroundColor3 = BG2, BorderSizePixel = 0,
}, MAIN)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, TOP)
new("Frame", {
    Size = UDim2.new(1, 0, 0, 12), Position = UDim2.new(0, 0, 1, -12),
    BackgroundColor3 = BG2, BorderSizePixel = 0,
}, TOP)
new("TextLabel", {
    Size = UDim2.new(1, -110, 1, 0), Position = UDim2.fromOffset(14, 0),
    BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = ACCENT,
    Text = "madX  <  ROB RAID",
}, TOP)

local function topBtn(txt, x, cb, col)
    local bw = IS_MOBILE and 34 or 28
    local b = new("TextButton", {
        Size = UDim2.fromOffset(bw, IS_MOBILE and 26 or 22),
        Position = UDim2.new(1, x - (IS_MOBILE and 6 or 0), 0, IS_MOBILE and 5 or 7),
        BackgroundColor3 = SUB, BorderSizePixel = 0, Font = Enum.Font.GothamBold,
        TextSize = 12, TextColor3 = col or FG, Text = txt,
    }, TOP)
    new("UICorner", { CornerRadius = UDim.new(0, 5) }, b)
    b.MouseButton1Click:Connect(cb)
    return b
end
topBtn("—", IS_MOBILE and -84 or -66, function() MAIN.Visible = not MAIN.Visible end)
topBtn("X", IS_MOBILE and -46 or -34, function()
    MAIN.Visible = false
    notify(IS_MOBILE and "menu ditutup  |  tap tombol MADX" or "menu ditutup  |  RIGHT SHIFT untuk buka")
end, Color3.fromRGB(255, 105, 105))

local SIDE = new("Frame", {
    Size = UDim2.new(0, SIDEW, 1, -48), Position = UDim2.fromOffset(6, 42),
    BackgroundColor3 = BG2, BorderSizePixel = 0,
}, MAIN)
new("UICorner", { CornerRadius = UDim.new(0, 6) }, SIDE)

local CONTENT = new("ScrollingFrame", {
    Size = UDim2.new(1, -(SIDEW + 22), 1, -56), Position = UDim2.new(0, SIDEW + 14, 0, 42),
    BackgroundTransparency = 1, BorderSizePixel = 0,
    ScrollBarThickness = 3, ScrollBarImageColor3 = ACCENT,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
}, MAIN)
new("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 24) }, CONTENT)
local LIST = new("UIListLayout", {
    Padding = UDim.new(0, 5), SortOrder = Enum.SortOrder.LayoutOrder,
}, CONTENT)

local LO = 0
local function ord()
    LO = LO + 1
    return LO
end

local function label(parent, txt, size, col)
    return new("TextLabel", {
        Size = UDim2.new(1, -6, 0, size or 18),
        BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = FONTS,
        TextXAlignment = Enum.TextXAlignment.Left,
        TextColor3 = col or Color3.fromRGB(128, 128, 145),
        LayoutOrder = ord(), Text = txt,
    }, parent)
end

local function toggle(parent, name, state, cb)
    local b = new("TextButton", {
        Size = UDim2.new(1, -6, 0, ROWH), BackgroundColor3 = SUB,
        BorderSizePixel = 0, Text = "", AutoButtonColor = false,
        LayoutOrder = ord(),
    }, parent)
    new("UICorner", { CornerRadius = UDim.new(0, 5) }, b)
    new("TextLabel", {
        Size = UDim2.new(1, -50, 1, 0), Position = UDim2.fromOffset(10, 0),
        BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextSize = FONTS,
        TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = FG, Text = name,
    }, b)
    local dot = new("Frame", {
        Size = UDim2.fromOffset(24, 12), Position = UDim2.new(1, -34, 0.5, -6),
        BackgroundColor3 = Color3.fromRGB(45, 45, 55), BorderSizePixel = 0,
    }, b)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
    local kn = new("Frame", {
        Size = UDim2.fromOffset(10, 10), Position = UDim2.fromOffset(1, 1),
        BackgroundColor3 = Color3.fromRGB(120, 120, 135), BorderSizePixel = 0,
    }, dot)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, kn)

    local on = state
    local function render()
        Tween:Create(dot, TweenInfo.new(0.15), {
            BackgroundColor3 = on and ACCENT or Color3.fromRGB(45, 45, 55),
        }):Play()
        Tween:Create(kn, TweenInfo.new(0.15), {
            Position = on and UDim2.fromOffset(13, 1) or UDim2.fromOffset(1, 1),
        }):Play()
    end
    render()
    local function set(v)
        on = v
        render()
        if cb then cb(v) end
    end
    b.MouseButton1Click:Connect(function() set(not on) end)
    return set
end

local SLIDER_DRAG = false
bind(UserInput.InputEnded, function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        SLIDER_DRAG = nil
    end
end)
bind(UserInput.InputChanged, function(i)
    if SLIDER_DRAG and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
        local bar, setfn, mn, mx = SLIDER_DRAG[1], SLIDER_DRAG[2], SLIDER_DRAG[3], SLIDER_DRAG[4]
        if bar and bar.Parent then
            local rel = i.Position.X - bar.AbsolutePosition.X
            setfn(mn + (rel / math.max(bar.AbsoluteSize.X, 1)) * (mx - mn))
        else
            SLIDER_DRAG = nil
        end
    end
end)

local function slider(parent, name, mn, mx, default, cb)
    local holder = new("Frame", {
        Size = UDim2.new(1, -6, 0, SLH), BackgroundColor3 = SUB, BorderSizePixel = 0,
        LayoutOrder = ord(),
    }, parent)
    new("UICorner", { CornerRadius = UDim.new(0, 5) }, holder)
    new("TextLabel", {
        Size = UDim2.new(1, -60, 0, 22), Position = UDim2.fromOffset(10, 2),
        BackgroundTransparency = 1, Font = Enum.Font.GothamMedium, TextSize = FONTS,
        TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = FG, Text = name,
    }, holder)
    local val = new("TextLabel", {
        Size = UDim2.fromOffset(46, 22), Position = UDim2.new(1, -52, 0, 2),
        BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 11,
        TextXAlignment = Enum.TextXAlignment.Right, TextColor3 = ACCENT,
        Text = tostring(default),
    }, holder)
    local bar = new("Frame", {
        Size = UDim2.new(1, -20, 0, IS_MOBILE and 8 or 5),
        Position = UDim2.new(0, 10, 1, IS_MOBILE and -16 or -12),
        BackgroundColor3 = Color3.fromRGB(40, 40, 50), BorderSizePixel = 0,
    }, holder)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, bar)
    local fill = new("Frame", {
        Size = UDim2.fromScale((default - mn) / (mx - mn), 1),
        BackgroundColor3 = ACCENT, BorderSizePixel = 0,
    }, bar)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)

    local cur = default
    local function set(v)
        cur = math.clamp(v, mn, mx)
        fill.Size = UDim2.fromScale((cur - mn) / (mx - mn), 1)
        val.Text = (cur % 1 == 0) and tostring(math.floor(cur)) or string.format("%.2f", cur)
        if cb then cb(cur) end
    end
    local function setFn(v) set(v) end
    bar.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            SLIDER_DRAG = { bar, setFn, mn, mx }
            local rel = i.Position.X - bar.AbsolutePosition.X
            set(mn + (rel / math.max(bar.AbsoluteSize.X, 1)) * (mx - mn))
        end
    end)
    return set
end

local function button(parent, name, cb, col)
    local b = new("TextButton", {
        Size = UDim2.new(1, -6, 0, BTNH), BackgroundColor3 = col or SUB,
        BorderSizePixel = 0, Font = Enum.Font.GothamMedium, TextSize = FONTS,
        TextColor3 = FG, Text = name, LayoutOrder = ord(),
    }, parent)
    new("UICorner", { CornerRadius = UDim.new(0, 5) }, b)
    b.MouseButton1Click:Connect(cb)
    return b
end

local TABS, TAB_BTNS = {}, {}
local unloadAll

local function setTab(name)
    for n, b in pairs(TAB_BTNS) do
        b.BackgroundColor3 = (n == name) and ACCENT or Color3.fromRGB(26, 26, 34)
    end
    for _, c in ipairs(CONTENT:GetChildren()) do
        if c ~= LIST and not c:IsA("UIPadding") then c:Destroy() end
    end
    LO = 0
    if TABS[name] then TABS[name]() end
end

local ORDER = { "COMBAT", "VISUAL", "PLAYER", "MOBIL", "FARM", "CONFIG" }
for i, name in ipairs(ORDER) do
    local th = IS_MOBILE and 34 or 28
    local b = new("TextButton", {
        Size = UDim2.new(1, -12, 0, th), Position = UDim2.fromOffset(6, 6 + (i - 1) * (th + 4)),
        BackgroundColor3 = Color3.fromRGB(26, 26, 34), BorderSizePixel = 0,
        Font = Enum.Font.GothamBold, TextSize = IS_MOBILE and 9 or 10, TextColor3 = FG,
        Text = name, AutoButtonColor = false,
    }, SIDE)
    new("UICorner", { CornerRadius = UDim.new(0, 5) }, b)
    b.MouseButton1Click:Connect(function() setTab(name) end)
    TAB_BTNS[name] = b
end

--========================== COMBAT =========================
TABS.COMBAT = function()
    label(CONTENT, "AIM")
    toggle(CONTENT, "Aimbot  (hold RMB)", F.aimbot, function(v) F.aimbot = v end)
    toggle(CONTENT, "Silent Aim  (magic bullet)", F.silent, function(v)
        if v and not SILENT_OK then
            F.silent = false
            return notify("executor tidak support hookmetamethod")
        end
        F.silent = v
        notify(v and "silent aim on" or "silent aim off")
    end)
    toggle(CONTENT, "Triggerbot  (auto fire)", F.trigger, function(v) F.trigger = v end)
    toggle(CONTENT, "Aim Always  (tanpa tahan apa pun)", F.aimalways, function(v)
        F.aimalways = v
        notify(v and "aim selalu aktif" or "aim hanya saat RMB/AIM")
    end)
    toggle(CONTENT, "Wall Check", F.wallcheck, function(v) F.wallcheck = v end)
    toggle(CONTENT, "Ignore Friends", F.friendcheck, function(v) F.friendcheck = v end)
    slider(CONTENT, "FOV (pixel)", 30, 600, F.fov, function(v) F.fov = v end)
    slider(CONTENT, "Smoothness", 0.02, 1, F.smooth, function(v) F.smooth = v end)
    slider(CONTENT, "Prediction", 0, 0.5, F.predict, function(v) F.predict = v end)
    button(CONTENT, "Target Bone :  " .. F.hitpart, function()
        F.hitpart = (F.hitpart == "Head") and "HumanoidRootPart" or "Head"
        setTab("COMBAT")
    end)
    label(CONTENT, "SENJATA")
    toggle(CONTENT, "Weapon Tweak  (recoil/spread 0)", F.nospread, function(v)
        F.nospread = v
        if v then notify("weapon tweak on") end
    end)
end

--========================== VISUAL =========================
TABS.VISUAL = function()
    label(CONTENT, "PLAYER ESP")
    toggle(CONTENT, "Master ESP  (V)", F.esp, function(v) F.esp = v end)
    toggle(CONTENT, "Name", F.ename, function(v) F.ename = v end)
    toggle(CONTENT, "Health Bar", F.ehealth, function(v) F.ehealth = v end)
    toggle(CONTENT, "Weapon", F.eweapon, function(v) F.eweapon = v end)
    toggle(CONTENT, "Distance", F.edist, function(v) F.edist = v end)
    toggle(CONTENT, "Chams  (Highlight)", F.echams, function(v) F.echams = v end)
    toggle(CONTENT, "Loot ESP", F.lootesp, function(v) F.lootesp = v end)
    label(CONTENT, "DUNIA")
    toggle(CONTENT, "Fullbright", F.fullbright, function(v)
        F.fullbright = v
        Lighting.Ambient = v and Color3.fromRGB(205, 205, 205) or Color3.fromRGB(70, 70, 70)
        Lighting.OutdoorAmbient = v and Color3.fromRGB(205, 205, 205) or Color3.fromRGB(128, 128, 128)
        Lighting.Brightness = v and 3 or 2
        Lighting.GlobalShadows = not v
    end)
    toggle(CONTENT, "No Fog", F.nofog, function(v)
        F.nofog = v
        Lighting.FogEnd = v and 100000 or 1000
    end)
    slider(CONTENT, "Camera FOV", 50, 120, F.camfov, function(v)
        F.camfov = v
        if CAM then CAM.FieldOfView = v end
    end)
end

--========================== PLAYER =========================
TABS.PLAYER = function()
    label(CONTENT, "GERAK")
    slider(CONTENT, "WalkSpeed", 16, 200, F.speed, function(v)
        F.speed = v
        local _, h = getChar()
        if h then h.WalkSpeed = v end
    end)
    slider(CONTENT, "JumpPower", 50, 300, F.jump, function(v)
        F.jump = v
        local _, h = getChar()
        if h then h.UseJumpPower = true; h.JumpPower = v end
    end)
    toggle(CONTENT, "Infinite Jump", F.infjump, function(v) F.infjump = v end)
    toggle(CONTENT, "Fly  (F)", F.fly, function(v) F.fly = v end)
    slider(CONTENT, "Fly Speed", 10, 200, F.flyspeed, function(v) F.flyspeed = v end)
    toggle(CONTENT, "Noclip", F.noclip, function(v) F.noclip = v end)
    label(CONTENT, "SURVIVAL")
    toggle(CONTENT, "Auto Heal  (lokal)", F.heal, function(v) F.heal = v end)
    toggle(CONTENT, "Hitbox Expander", F.hitbox, function(v) F.hitbox = v end)
    slider(CONTENT, "Hitbox Size", 2, 15, F.hitboxsize, function(v) F.hitboxsize = v end)
    toggle(CONTENT, "Anti AFK", F.antiafk, function(v) F.antiafk = v end)
    label(CONTENT, "TELEPORT")
    button(CONTENT, "TP ke Player Acak", function()
        local list = {}
        for _, p in ipairs(Players:GetPlayers()) do
            if p ~= LP and p.Character and p.Character:FindFirstChild("HumanoidRootPart") then
                table.insert(list, p)
            end
        end
        if #list == 0 then return notify("tidak ada player") end
        local t = list[math.random(1, #list)]
        local _, _, hrp = getChar()
        local thrp = t.Character and t.Character:FindFirstChild("HumanoidRootPart")
        if hrp and thrp then
            pcall(function() hrp.CFrame = thrp.CFrame * CFrame.new(0, 3, -4) end)
        end
    end)
    button(CONTENT, "Simpan Waypoint", function()
        local _, _, hrp = getChar()
        if hrp then F.wp = hrp.CFrame; notify("waypoint disimpan") end
    end)
    button(CONTENT, "TP ke Waypoint", function()
        local _, _, hrp = getChar()
        if hrp and F.wp then hrp.CFrame = F.wp end
    end)
end

--=========================== MOBIL =========================
TABS.MOBIL = function()
    label(CONTENT, "KENDARAAN")
    toggle(CONTENT, "Car Fly", F.carfly, function(v) F.carfly = v end)
    toggle(CONTENT, "Car Noclip", F.carnoclip, function(v) F.carnoclip = v end)
    toggle(CONTENT, "Car Boost  (hold SHIFT)", F.carboost, function(v) F.carboost = v end)
    slider(CONTENT, "Boost Speed", 50, 600, F.carboostspeed, function(v) F.carboostspeed = v end)
    label(CONTENT, "INFO")
    button(CONTENT, "Cek Kendaraan", function()
        local _, h = getChar()
        local seat = h and h.SeatPart
        if seat and typeof(seat) == "Instance" then
            notify("duduk di kendaraan : " .. seat.Name)
        else
            notify("tidak di kendaraan")
        end
    end)
    button(CONTENT, "Keluar dari Kendaraan", function()
        local _, h = getChar()
        if h then h.Sit = false end
    end)
end

--=========================== FARM ==========================
TABS.FARM = function()
    label(CONTENT, "LOOT")
    toggle(CONTENT, "Auto Loot  (radius)", F.autoloot, function(v) F.autoloot = v end)
    slider(CONTENT, "Loot Radius", 8, 120, F.lootradius, function(v) F.lootradius = v end)
    toggle(CONTENT, "Loot ESP", F.lootesp, function(v) F.lootesp = v end)
    label(CONTENT, "TELEPORT")
    button(CONTENT, "TP ke Loot Terdekat", function()
        local _, _, hrp = getChar()
        if not hrp then return end
        local best, bd = nil, math.huge
        for _, d in ipairs(WS:GetDescendants()) do
            if d:IsA("BasePart") then
                local n = string.lower(d.Name)
                for _, key in ipairs(CFG.CashNames) do
                    if string.find(n, key, 1, true) then
                        local dist = (d.Position - hrp.Position).Magnitude
                        if dist < bd then best, bd = d, dist end
                        break
                    end
                end
            end
        end
        if best then
            hrp.CFrame = best.CFrame * CFrame.new(0, 4, 0)
            notify("tp loot (" .. math.floor(bd) .. "m)")
        else
            notify("loot tidak ditemukan")
        end
    end)
    label(CONTENT, "KEYWORD LOOT : " .. #CFG.CashNames .. " entri", 15, Color3.fromRGB(100, 100, 115))
end

--========================== CONFIG =========================
TABS.CONFIG = function()
    label(CONTENT, "SLOT")
    button(CONTENT, "Save Config", function()
        if not wfile then return notify("executor tanpa writefile") end
        local data = HttpService:JSONEncode({
            fov = F.fov, smooth = F.smooth, predict = F.predict,
            speed = F.speed, jump = F.jump, flyspeed = F.flyspeed,
            lootradius = F.lootradius, hitboxsize = F.hitboxsize,
        })
        local ok = pcall(wfile, "madX_robraid.json", data)
        notify(ok and "config disimpan" or "gagal simpan")
    end)
    button(CONTENT, "Load Config", function()
        if not rfile or not ifile then return notify("executor tanpa readfile") end
        if not pcall(ifile, "madX_robraid.json") then return notify("config kosong") end
        local ok, data = pcall(function() return HttpService:JSONDecode(rfile("madX_robraid.json")) end)
        if ok and data then
            for k, v in pairs(data) do pcall(function() F[k] = v end) end
            setTab("CONFIG")
            notify("config dimuat")
        end
    end)
    label(CONTENT, IS_MOBILE and "KONTROL (HP)" or "KEYBIND (PC)")
    if IS_MOBILE then
        label(CONTENT, "tombol MADX        buka/tutup menu", 15, FG)
        label(CONTENT, "tombol AIM          tahan = aimbot", 15, FG)
        label(CONTENT, "tombol FLY / ESP   on-off cepat", 15, FG)
        label(CONTENT, "menu bisa digeser  (drag topbar)", 15, FG)
    else
        label(CONTENT, "RMB            aim (aimbot aktif)", 15, FG)
        label(CONTENT, "F                 fly on/off", 15, FG)
        label(CONTENT, "V                 ESP on/off", 15, FG)
        label(CONTENT, "RIGHT SHIFT       buka/tutup menu", 15, FG)
        label(CONTENT, "END               unload script", 15, FG)
    end
    label(CONTENT, (IS_MOBILE and "MODE: HP" or "MODE: PC") .. "  |  " .. MW .. "x" .. MH, 15, Color3.fromRGB(120, 120, 140))
    label(CONTENT, "SCRIPT")
    button(CONTENT, "Unload / Destroy", function() unloadAll() end, Color3.fromRGB(72, 30, 36))
    label(CONTENT, "madX hub  v1.1  |  rob raid [beta]", 15, Color3.fromRGB(92, 92, 108))
end


--==================== MOBILE CONTROLS ======================
-- tombol floating pembuka menu + quickbar AIM/FLY/ESP
do
    local function mkBtn(txt, size, pos, col, parent)
        local b = new("TextButton", {
            Size = UDim2.fromOffset(size, size),
            Position = pos,
            BackgroundColor3 = col or Color3.fromRGB(24, 24, 32),
            BackgroundTransparency = 0.12,
            BorderSizePixel = 0,
            Font = Enum.Font.GothamBold,
            TextSize = math.floor(size * 0.30),
            TextColor3 = FG,
            Text = txt,
            AutoButtonColor = true,
            ZIndex = 5,
        }, parent)
        new("UICorner", { CornerRadius = UDim.new(1, 0) }, b)
        local st = new("UIStroke", { Color = ACCENT, Transparency = 0.45, Thickness = 1 }, b)
        return b
    end

    local QUICK = {}   -- tombol quickbar supaya bisa disembunyikan saat menu terbuka

    -- dipakai di desktop juga, tapi kecil & semi transparan
    local FB = mkBtn(IS_MOBILE and "MADX" or "M", IS_MOBILE and 64 or 44,
        UDim2.new(0, IS_MOBILE and 14 or 10, 0, IS_MOBILE and 90 or 110), nil, GUI)
    FB.ZIndex = 20
    local fstroke = FB:FindFirstChildOfClass("UIStroke")
    if fstroke then fstroke.Transparency = 0.2 end

    local dragging, dstart, dpos = false, nil, nil
    FB.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, dstart, dpos = true, i.Position, FB.Position
        end
    end)
    bind(UserInput.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
            fstroke.Transparency = 0.2
        end
    end)
    bind(UserInput.InputChanged, function(i)
        if not dragging then return end
        if i.UserInputType ~= Enum.UserInputType.MouseMovement and i.UserInputType ~= Enum.UserInputType.Touch then return end
        local d = i.Position - dstart
        FB.Position = UDim2.new(dpos.X.Scale, dpos.X.Offset + d.X, dpos.Y.Scale, dpos.Y.Offset + d.Y)
        fstroke.Transparency = 0
    end)
    FB.Activated:Connect(function()
        MAIN.Visible = not MAIN.Visible
        for _, q in ipairs(QUICK) do q.Visible = not MAIN.Visible end
        if MAIN.Visible then setTab("COMBAT") end
    end)

    -- quickbar hanya untuk HP
    if IS_MOBILE then
        local QS = IS_MOBILE and 60 or 48
        local gap = 8
        local baseY = -math.floor(QS * 2 + gap + 16)

        local qAim = mkBtn("AIM", QS, UDim2.new(1, -(QS + 12), 1, baseY), Color3.fromRGB(60, 24, 30), GUI)
        local qFly = mkBtn("FLY", QS, UDim2.new(1, -(QS + 12), 1, baseY + QS + gap), nil, GUI)
        local qEsp = mkBtn("ESP", QS, UDim2.new(1, -(QS * 2 + 20), 1, baseY + QS + gap), nil, GUI)
        QUICK = { qAim, qFly, qEsp }

        local aimstroke = qAim:FindFirstChildOfClass("UIStroke")

        qAim.InputBegan:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                MOBILE_AIM = true
                F.aimbot = true
                qAim.BackgroundColor3 = Color3.fromRGB(150, 40, 50)
                qAim.Text = "AIM"
            end
        end)
        bind(UserInput.InputEnded, function(i)
            if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
                MOBILE_AIM = false
                qAim.BackgroundColor3 = Color3.fromRGB(60, 24, 30)
            end
        end)
        qAim.InputEnded:Connect(function(i)
            if i.UserInputType == Enum.UserInputType.Touch then
                MOBILE_AIM = false
                qAim.BackgroundColor3 = Color3.fromRGB(60, 24, 30)
            end
        end)

        qFly.Activated:Connect(function()
            F.fly = not F.fly
            qFly.BackgroundColor3 = F.fly and ACCENT or Color3.fromRGB(24, 24, 32)
            notify(F.fly and "fly on" or "fly off")
        end)
        qEsp.Activated:Connect(function()
            F.esp = not F.esp
            qEsp.BackgroundColor3 = F.esp and ACCENT or Color3.fromRGB(24, 24, 32)
            notify(F.esp and "esp on" or "esp off")
        end)
    end
end

--=========================== DRAG ==========================
do
    local dragging, start, startPos = false, nil, nil
    TOP.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, start, startPos = true, i.Position, MAIN.Position
        end
    end)
    bind(UserInput.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
    bind(UserInput.InputChanged, function(i)
        if dragging and (i.UserInputType == Enum.UserInputType.MouseMovement or i.UserInputType == Enum.UserInputType.Touch) then
            local d = i.Position - start
            MAIN.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X,
                                      startPos.Y.Scale, startPos.Y.Offset + d.Y)
        end
    end)
end

unloadAll = function()
    pcall(function() GUI:Destroy() end)
    for _, c in ipairs(CONNS) do pcall(function() c:Disconnect() end) end
    pcall(unhook)
    for plr, e in pairs(ESP_OBJ) do
        pcall(function() if e.bb then e.bb:Destroy() end; if e.hl then e.hl:Destroy() end end)
    end
    ESP_OBJ = {}
    for d, bb in pairs(LOOT_OBJ) do pcall(function() bb:Destroy() end) end
    LOOT_OBJ = {}
    for t, orig in pairs(HITBOX) do
        pcall(function()
            if t.Parent then
                t.Size = orig.size
                t.Transparency = orig.trans
                t.CanCollide = orig.collide
            end
        end)
    end
    HITBOX = {}
    if getgenv then getgenv().MADX_ROBRAID = nil end
end

bind(UserInput.InputBegan, function(i, gp)
    if gp then return end
    if i.KeyCode == Enum.KeyCode.RightShift then
        MAIN.Visible = not MAIN.Visible
    elseif i.KeyCode == Enum.KeyCode.End then
        unloadAll()
    elseif UserInput:GetFocusedTextBox() then
        return
    elseif i.KeyCode == Enum.KeyCode.F then
        F.fly = not F.fly
        notify(F.fly and "fly on" or "fly off")
    elseif i.KeyCode == Enum.KeyCode.V then
        F.esp = not F.esp
        notify(F.esp and "esp on" or "esp off")
    end
end)

--============================ ESP ==========================
local function ensureESP(plr)
    local e = ESP_OBJ[plr]
    if e then return e end
    local bb = new("BillboardGui", {
        Name = "madXesp", AlwaysOnTop = true,
        Size = UDim2.fromOffset(math.floor(150 * ESC), math.floor(48 * ESC)),
        StudsOffset = Vector3.new(0, 2.8, 0),
        MaxDistance = CFG.MaxESPDist,
    })
    local nm = new("TextLabel", {
        Size = UDim2.new(1, 0, 0, math.floor(14 * ESC)), BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold, TextSize = math.floor(11 * ESC),
        TextStrokeTransparency = 0.35,
        TextColor3 = Color3.fromRGB(255, 95, 95), Text = "",
    }, bb)
    local hpBg = new("Frame", {
        Size = UDim2.new(1, -math.floor(34 * ESC), 0, math.max(3, math.floor(4 * ESC))),
        Position = UDim2.new(0, math.floor(17 * ESC), 0, math.floor(16 * ESC)),
        BackgroundColor3 = Color3.fromRGB(18, 18, 22), BorderSizePixel = 0,
    }, bb)
    local hpFill = new("Frame", {
        Size = UDim2.fromScale(1, 1),
        BackgroundColor3 = Color3.fromRGB(95, 220, 125), BorderSizePixel = 0,
    }, hpBg)
    local info = new("TextLabel", {
        Size = UDim2.new(1, 0, 0, math.floor(12 * ESC)),
        Position = UDim2.new(0, 0, 0, math.floor(22 * ESC)),
        BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = math.floor(10 * ESC),
        TextStrokeTransparency = 0.45,
        TextColor3 = Color3.fromRGB(228, 228, 238), Text = "",
    }, bb)
    e = { bb = bb, name = nm, hpBg = hpBg, hpFill = hpFill, info = info, hl = nil }
    ESP_OBJ[plr] = e
    return e
end

local espAcc, lootAcc = 0, 0
loop(RunService.Heartbeat, function(dt)
    CAM = WS.CurrentCamera
    espAcc = espAcc + dt
    if espAcc < 0.15 then return end
    espAcc = 0

    local myChar, myHum, myHrp = getChar()
    local myPos = myHrp and myHrp.Position or Vector3.new()

    for plr, e in pairs(ESP_OBJ) do
        if not F.esp or plr == LP or not plr.Parent then
            if e.bb then e.bb:Destroy() end
            if e.hl then pcall(function() e.hl:Destroy() end) end
            ESP_OBJ[plr] = nil
        end
    end

    if F.esp then
        for _, plr in ipairs(Players:GetPlayers()) do
            if plr ~= LP then
                local c, h, hrp = getChar(plr)
                if c and h and hrp and h.Health > 0 then
                    local e = ensureESP(plr)
                    local head = c:FindFirstChild("Head") or hrp
                    if e.bb.Parent ~= head then
                        e.bb.Adornee = head
                        e.bb.Parent = head
                    end
                    e.name.Visible = F.ename
                    local teamTag = ""
                    if plr.Team then
                        local okT, tn = pcall(function() return plr.Team.Name end)
                        if okT and type(tn) == "string" then teamTag = "  [" .. tn .. "]" end
                    end
                    e.name.Text = (plr.DisplayName or plr.Name) .. teamTag
                    e.hpBg.Visible = F.ehealth
                    local ratio = math.clamp(h.Health / math.max(h.MaxHealth, 1), 0, 1)
                    e.hpFill.Size = UDim2.fromScale(ratio, 1)
                    e.hpFill.BackgroundColor3 = Color3.fromRGB(
                        math.floor(70 + (1 - ratio) * 185),
                        math.floor(90 + ratio * 130), 95)
                    local tool = c:FindFirstChildOfClass("Tool")
                    local dist = myHrp and math.floor((hrp.Position - myPos).Magnitude) or 0
                    local parts = {}
                    if F.eweapon and tool then table.insert(parts, tool.Name) end
                    if F.edist then table.insert(parts, dist .. "m") end
                    e.info.Visible = #parts > 0
                    e.info.Text = table.concat(parts, "  |  ")

                    if F.echams then
                        if not e.hl or not e.hl.Parent then
                            e.hl = new("Highlight", {
                                Name = "madXhl",
                                FillColor = Color3.fromRGB(255, 60, 60),
                                FillTransparency = 0.68,
                                OutlineColor = Color3.fromRGB(255, 130, 130),
                                DepthMode = Enum.HighlightDepthMode.AlwaysOnTop,
                                Adornee = c,
                            }, c)
                        end
                    elseif e.hl then
                        pcall(function() e.hl:Destroy() end)
                        e.hl = nil
                    end
                elseif ESP_OBJ[plr] then
                    local e = ESP_OBJ[plr]
                    if e.bb then e.bb:Destroy() end
                    if e.hl then pcall(function() e.hl:Destroy() end) end
                    ESP_OBJ[plr] = nil
                end
            end
        end
    end

    -- loot esp
    lootAcc = lootAcc + 0.15
    if F.lootesp and lootAcc >= 0.9 then
        lootAcc = 0
        local count = 0
        for d, bb in pairs(LOOT_OBJ) do
            if not d.Parent then
                bb:Destroy()
                LOOT_OBJ[d] = nil
            end
        end
        for _, d in ipairs(WS:GetDescendants()) do
            if count >= 60 then break end
            if d:IsA("BasePart") and not LOOT_OBJ[d] then
                local n = string.lower(d.Name)
                local hit = false
                for _, key in ipairs(CFG.CashNames) do
                    if string.find(n, key, 1, true) then hit = true break end
                end
                if hit then
                    local bb = new("BillboardGui", {
                        Size = UDim2.fromOffset(math.floor(96 * ESC), math.floor(16 * ESC)),
                        AlwaysOnTop = true,
                        StudsOffset = Vector3.new(0, 1.6, 0), Adornee = d,
                    }, d)
                    new("TextLabel", {
                        Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
                        Font = Enum.Font.GothamBold, TextSize = math.floor(10 * ESC),
                        TextColor3 = Color3.fromRGB(125, 255, 165),
                        TextStrokeTransparency = 0.35, Text = "$ " .. d.Name,
                    }, bb)
                    LOOT_OBJ[d] = bb
                    count = count + 1
                end
            end
        end
    elseif not F.lootesp then
        for d, bb in pairs(LOOT_OBJ) do
            pcall(function() bb:Destroy() end)
            LOOT_OBJ[d] = nil
        end
    end
end)

--======================= AIM / MOVEMENT ====================
loop(RunService.RenderStepped, function()
    CAM = WS.CurrentCamera
    local char, hum, hrp = getChar()
    if not char then return end

    TGT = getTarget()
    if TGT then
        local p = TGT.part.Position
        local vel = TGT.part.AssemblyLinearVelocity
        if typeof(vel) ~= "Vector3" then vel = Vector3.new() end
        TGT_POS = p + vel * F.predict
        SILENT_POS = TGT_POS
    else
        TGT_POS, SILENT_POS = nil, nil
    end

    local aiming = UserInput:IsMouseButtonPressed(Enum.UserInputType.MouseButton2) or MOBILE_AIM or F.aimalways
    if F.aimbot and TGT_POS and aiming then
        local goal = CFrame.new(CAM.CFrame.Position, TGT_POS)
        CAM.CFrame = CAM.CFrame:Lerp(goal, math.clamp(F.smooth, 0.02, 1))
    end

    if F.trigger and TGT and (not IS_MOBILE or aiming) then
        local tool = char:FindFirstChildOfClass("Tool")
        if tool then pcall(function() tool:Activate() end) end
    end

    if F.noclip then
        for _, p in ipairs(char:GetDescendants()) do
            if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
        end
    end

    if F.fly then
        local bv = hrp:FindFirstChild("madXfly")
        if not bv then
            bv = new("BodyVelocity", {
                Name = "madXfly",
                MaxForce = Vector3.new(9e9, 9e9, 9e9),
                Velocity = Vector3.new(),
            }, hrp)
        end
        local dir = Vector3.new()
        if UserInput:IsKeyDown(Enum.KeyCode.W) then dir = dir + CAM.CFrame.LookVector end
        if UserInput:IsKeyDown(Enum.KeyCode.S) then dir = dir - CAM.CFrame.LookVector end
        if UserInput:IsKeyDown(Enum.KeyCode.A) then dir = dir - CAM.CFrame.RightVector end
        if UserInput:IsKeyDown(Enum.KeyCode.D) then dir = dir + CAM.CFrame.RightVector end
        if UserInput:IsKeyDown(Enum.KeyCode.Space) then dir = dir + Vector3.new(0, 1, 0) end
        if UserInput:IsKeyDown(Enum.KeyCode.LeftControl) then dir = dir - Vector3.new(0, 1, 0) end
        if dir.Magnitude > 0 then dir = dir.Unit end
        bv.Velocity = dir * F.flyspeed
    else
        local bv = hrp:FindFirstChild("madXfly")
        if bv then bv:Destroy() end
    end

    if F.heal and hum.Health > 0 and hum.Health < hum.MaxHealth then
        hum.Health = hum.MaxHealth
    end

    local seen = {}
    for _, p in ipairs(Players:GetPlayers()) do
        if p ~= LP and p.Character then
            local t = p.Character:FindFirstChild("HumanoidRootPart")
            if t and t:IsA("BasePart") then
                seen[t] = true
                if F.hitbox then
                    if not HITBOX[t] then
                        HITBOX[t] = { size = t.Size, trans = t.Transparency, collide = t.CanCollide }
                    end
                    t.Size = Vector3.new(F.hitboxsize, F.hitboxsize, F.hitboxsize)
                    t.Transparency = 0.65
                    t.CanCollide = false
                elseif HITBOX[t] then
                    t.Size = HITBOX[t].size
                    t.Transparency = HITBOX[t].trans
                    t.CanCollide = HITBOX[t].collide
                    HITBOX[t] = nil
                end
            end
        end
    end
    for t, orig in pairs(HITBOX) do
        if not seen[t] then
            pcall(function()
                if t.Parent then
                    t.Size = orig.size
                    t.Transparency = orig.trans
                    t.CanCollide = orig.collide
                end
            end)
            HITBOX[t] = nil
        end
    end
end)

--======================= WEAPON TWEAK ======================
local wAcc = 0
loop(RunService.Heartbeat, function(dt)
    if not F.nospread then return end
    wAcc = wAcc + dt
    if wAcc < 0.5 then return end
    wAcc = 0
    local char = getChar()
    if not char then return end
    local tool = char:FindFirstChildOfClass("Tool")
    if not tool then return end
    for _, d in ipairs(tool:GetDescendants()) do
        if d:IsA("NumberValue") or d:IsA("IntValue") then
            local n = string.lower(d.Name)
            for _, key in ipairs(CFG.RecoilVals) do
                if string.find(n, key, 1, true) then
                    pcall(function() d.Value = 0 end)
                    break
                end
            end
        end
    end
    for _, d in ipairs(tool:GetDescendants()) do
        if d:IsA("BasePart") then
            pcall(function()
                if d:GetAttribute("Recoil") then d:SetAttribute("Recoil", 0) end
                if d:GetAttribute("Spread") then d:SetAttribute("Spread", 0) end
            end)
        end
    end
end)

--========================= AUTO LOOT =======================
local lAcc = 0
loop(RunService.Heartbeat, function(dt)
    if not F.autoloot then return end
    lAcc = lAcc + dt
    if lAcc < 0.35 then return end
    lAcc = 0
    local _, _, hrp = getChar()
    if not hrp then return end
    for _, pr in ipairs(WS:GetDescendants()) do
        if pr:IsA("ProximityPrompt") and pr.Enabled then
            local parent = pr.Parent
            if parent and parent:IsA("BasePart") then
                if (parent.Position - hrp.Position).Magnitude <= F.lootradius then
                    if fireprox then
                        pcall(fireprox, pr)
                    else
                        pcall(function()
                            pr:InputHoldBegin()
                            task.wait(0.05)
                            pr:InputHoldEnd()
                        end)
                    end
                end
            end
        end
    end
end)

--======================= INFINITE JUMP =====================
bind(UserInput.JumpRequest, function()
    if not F.infjump then return end
    local _, hum = getChar()
    if hum and hum:GetState() ~= Enum.HumanoidStateType.Jumping then
        hum:ChangeState(Enum.HumanoidStateType.Jumping)
    end
end)

--=========================== CAR ===========================
local LAST_SEAT = nil
loop(RunService.RenderStepped, function()
    CAM = WS.CurrentCamera
    local _, hum = getChar()
    local seat = hum and hum.SeatPart
    if not seat or typeof(seat) ~= "Instance" or not seat:IsA("BasePart") then
        if LAST_SEAT then
            local bv = LAST_SEAT:FindFirstChild("madXcar")
            if bv then bv:Destroy() end
            LAST_SEAT = nil
        end
        return
    end
    LAST_SEAT = seat

    if F.carfly then
        local bv = seat:FindFirstChild("madXcar")
        if not bv then
            bv = new("BodyVelocity", {
                Name = "madXcar",
                MaxForce = Vector3.new(9e9, 9e9, 9e9),
            }, seat)
        end
        local dir = Vector3.new()
        if UserInput:IsKeyDown(Enum.KeyCode.W) then dir = dir + CAM.CFrame.LookVector end
        if UserInput:IsKeyDown(Enum.KeyCode.S) then dir = dir - CAM.CFrame.LookVector end
        if UserInput:IsKeyDown(Enum.KeyCode.A) then dir = dir - CAM.CFrame.RightVector end
        if UserInput:IsKeyDown(Enum.KeyCode.D) then dir = dir + CAM.CFrame.RightVector end
        if UserInput:IsKeyDown(Enum.KeyCode.Space) then dir = dir + Vector3.new(0, 1, 0) end
        if UserInput:IsKeyDown(Enum.KeyCode.LeftControl) then dir = dir - Vector3.new(0, 1, 0) end
        if dir.Magnitude > 0 then dir = dir.Unit end
        bv.Velocity = dir * math.max(F.flyspeed, 35)
    else
        local bv = seat:FindFirstChild("madXcar")
        if bv then bv:Destroy() end
    end

    if F.carnoclip then
        local model = seat:FindFirstAncestorOfClass("Model")
        if model then
            for _, p in ipairs(model:GetDescendants()) do
                if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
            end
        end
    end

    if F.carboost and UserInput:IsKeyDown(Enum.KeyCode.LeftShift) then
        seat.AssemblyLinearVelocity = CAM.CFrame.LookVector * F.carboostspeed
    end
end)

--========================= ANTI AFK ========================
task.spawn(function()
    local vu = game:GetService("VirtualUser")
    while GUI.Parent do
        if F.antiafk then
            pcall(function()
                vu:CaptureController()
                vu:ClickButton2(Vector2.new())
            end)
        end
        task.wait(25)
    end
end)

--======================= CHARACTER =========================
local function onChar(c)
    local h = c:WaitForChild("Humanoid", 6)
    if h then
        h.WalkSpeed = F.speed
        h.UseJumpPower = true
        h.JumpPower = F.jump
    end
end
if LP.Character then onChar(LP.Character) end
bind(LP.CharacterAdded, onChar)

--=========================== START ==========================
setTab("COMBAT")
MAIN.Visible = true
notify(IS_MOBILE and "loaded  |  tap MADX = menu" or "loaded  |  RIGHT SHIFT = menu")

if getgenv then
    getgenv().MADX_ROBRAID = {
        flags = F,
        destroy = unloadAll,
        gui = GUI,
    }
end
