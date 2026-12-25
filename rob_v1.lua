--[[
================================================================
   HEXSA - RR   |  ROB RAID [Beta]
   placeId 87822890065772
   ------------------------------------------------------------
   PC     : RIGHT SHIFT = menu | RMB = aim | F = fly | V = ESP
   MOBILE : tombol "HEXSA" bisa digeser & diatur ukurannya
   Unload : END  atau tombol UNLOAD di tab SETTINGS
   Auto save / auto load config: hexsa_rr.json
================================================================
]]

--========================= CLEANUP =============================
if getgenv then
    local old = getgenv().HEXSA_RR
    if old and old.destroy then pcall(old.destroy) end
    getgenv().HEXSA_RR = nil
end

local Players      = game:GetService("Players")
local RunService   = game:GetService("RunService")
local UserInput    = game:GetService("UserInputService")
local Tween        = game:GetService("TweenService")
local Lighting     = game:GetService("Lighting")
local HttpService  = game:GetService("HttpService")
local WS           = workspace
local LP           = Players.LocalPlayer
local CAM          = WS.CurrentCamera

local CoreGui = (function()
    local ok, svc = pcall(function() return game:GetService("CoreGui") end)
    if ok and svc then return svc end
    return LP:WaitForChild("PlayerGui")
end)()

local function env(name)
    local ok, v = pcall(function() return rawget(getfenv(), name) end)
    if ok and v ~= nil then return v end
    return rawget(_G, name)
end

local fireprox = env("fireproximityprompt")
local wfile    = env("writefile")
local rfile    = env("readfile")
local ifile    = env("isfile")
local delfile  = env("delfile")
local gethui_  = env("gethui")
local unpack_  = env("unpack") or table.unpack

local SAVEFILE = "hexsa_rr.json"

--========================= FLAGS ==============================
local F = {
    -- combat
    aimbot = false, silent = false, trigger = false, nospread = false,
    fov = 130, showsfov = true, smooth = 0.28, predict = 0.12,
    wallcheck = false, friendcheck = true, hitpart = "Head",
    aimalways = false,
    -- esp
    esp = false, ename = true, ehealth = true, eweapon = true, edist = true,
    echams = true, etracer = false,
    lootesp = false, lootnames = false,
    fullbright = false, nofog = false, camfov = 70,
    -- player
    speed = 16, jump = 50, infjump = false, heal = false,
    hitbox = false, hitboxsize = 6, antiafk = true,
    fly = false, flymode = "velocity", flyspeed = 45,
    noclip = false, noclipmode = "normal",
    -- vehicle
    carfly = false, carnoclip = false, carboost = false, carboostspeed = 220,
    -- farm
    autoloot = false, lootradius = 26,
    -- ui
    fbtn = 60, fbtnshow = true, quickbar = true, uiopacity = 0,
    watermark = true, autosave = true, debug = false,
}

local TGT, TGT_POS, SILENT_POS = nil, nil, nil
local MOBILE_AIM, MOB_UP, MOB_DOWN = false, false, false
local CONNS, ESP_OBJ, LOOT_OBJ, HITBOX, LOOT_PROMPTS = {}, {}, {}, {}, {}

--========================= HELPERS ============================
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

local GUI = (function()
    local g = new("ScreenGui", {
        Name = "hexsa_rr", ResetOnSpawn = false, IgnoreGuiInset = true,
        ZIndexBehavior = Enum.ZIndexBehavior.Sibling, DisplayOrder = 999,
    })
    local ok = pcall(function() g.Parent = (gethui_ and gethui_()) or CoreGui end)
    if not ok then g.Parent = LP:WaitForChild("PlayerGui") end
    return g
end)()

local ACCENT  = Color3.fromRGB(139, 92, 246)
local ACCENT2 = Color3.fromRGB(56, 189, 248)
local ON      = Color3.fromRGB(52, 211, 153)
local RED     = Color3.fromRGB(248, 113, 113)
local BG      = Color3.fromRGB(12, 12, 16)
local CARD    = Color3.fromRGB(20, 20, 27)
local CARD2   = Color3.fromRGB(28, 28, 37)
local LINE    = Color3.fromRGB(44, 44, 58)
local FG      = Color3.fromRGB(236, 236, 242)
local DIM     = Color3.fromRGB(128, 128, 148)

--========================= SAVE / LOAD ========================
local saveDirty, saveAt = false, 0
local AUTO = true

local function applyConfig(tbl)
    if type(tbl) ~= "table" then return end
    for k, v in pairs(tbl) do
        if F[k] ~= nil then
            local t = type(F[k])
            if type(v) == t then F[k] = v end
        end
    end
end

local function saveNow()
    if not wfile then return false end
    local ok = pcall(function()
        wfile(SAVEFILE, HttpService:JSONEncode(F))
    end)
    saveDirty = false
    return ok
end

local function loadNow()
    if not (rfile and ifile) then return false end
    local okFile = pcall(ifile, SAVEFILE)
    if not okFile then return false end
    local ok, data = pcall(function() return HttpService:JSONDecode(rfile(SAVEFILE)) end)
    if ok and type(data) == "table" then applyConfig(data); return true end
    return false
end

local function touchConfig()
    saveDirty = true
    saveAt = os.clock() + 1.6
end

local function setF(key, val)
    F[key] = val
    touchConfig()
end


local IS_MOBILE = UserInput.TouchEnabled and not UserInput.KeyboardEnabled

local VPS = (CAM and CAM.ViewportSize) or Vector2.new(1280, 720)
if VPS.X < 10 or VPS.Y < 10 then VPS = Vector2.new(1280, 720) end
local ESC  = math.clamp(VPS.Y / 720, 0.80, 1.15)
local MW   = math.clamp(math.floor(VPS.X * 0.93), 300, 540)
local MH   = math.clamp(math.floor(VPS.Y * 0.82), 360, 460)
local SIDEW = IS_MOBILE and 84 or 112
local ROWH  = IS_MOBILE and 34 or 30
local BTNH  = IS_MOBILE and 34 or 28
local SLH   = IS_MOBILE and 50 or 42
local FONTS = IS_MOBILE and 12 or 11
F.aimalways = IS_MOBILE

local function round1(n) return math.floor((n + 0.5)) end

--========================= NOTIFY =============================
local function notify(msg, col)
    local old = CoreGui:FindFirstChild("hexsaToast")
    if old then old:Destroy() end
    local sg = new("ScreenGui", {
        Name = "hexsaToast", ResetOnSpawn = false, IgnoreGuiInset = true,
        DisplayOrder = 1000, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
    })
    local ok = pcall(function() sg.Parent = (gethui_ and gethui_()) or CoreGui end)
    if not ok then sg.Parent = LP:WaitForChild("PlayerGui") end

    local w = math.clamp(round1(VPS.X * 0.62), 200, 300)
    local f = new("Frame", {
        Size = UDim2.fromOffset(w, 36),
        Position = UDim2.new(0.5, -round1(w/2), 1, -96),
        BackgroundColor3 = Color3.fromRGB(18, 18, 24),
        BackgroundTransparency = 0.05, BorderSizePixel = 0,
    }, sg)
    new("UICorner", { CornerRadius = UDim.new(0, 10) }, f)
    new("UIStroke", { Color = col or ACCENT, Transparency = 0.35 }, f)
    new("Frame", {
        Size = UDim2.new(0, 3, 0.62, 0), Position = UDim2.new(0, 0, 0.19, 0),
        BackgroundColor3 = col or ACCENT, BorderSizePixel = 0,
    }, f)
    new("TextLabel", {
        Size = UDim2.new(1, -16, 1, 0), Position = UDim2.fromOffset(14, 0),
        BackgroundTransparency = 1, Font = Enum.Font.GothamMedium,
        TextSize = IS_MOBILE and 12 or 12,
        TextColor3 = FG, TextXAlignment = Enum.TextXAlignment.Left,
        TextTruncate = Enum.TextTruncate.AtEnd,
        Text = "Hexsa - RR   " .. msg,
    }, f)
    Tween:Create(f, TweenInfo.new(0.22, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Position = UDim2.new(0.5, -round1(w/2), 1, -124),
    }):Play()
    task.delay(2.2, function()
        if f.Parent then
            Tween:Create(f, TweenInfo.new(0.28), { BackgroundTransparency = 1 }):Play()
            task.wait(0.3)
            if sg.Parent then sg:Destroy() end
        end
    end)
end

--==================== LOOT DETECTION (PROMPT-BASED) ===========
-- Hanya objek yang benar-benar bisa diambil:
--   1. punya ProximityPrompt aktif
--   2. punya ClickDetector
--   3. punya attribute "CanBeTaken"/"Takeable"
--   4. turunan langsung dari folder/object yang punya prompt
local IGNORE_NAME = {
    tree = true, rock = true, bush = true, grass = true, leaf = true, leaves = true,
    building = true, wall = true, floor = true, road = true, terrain = true,
    baseplate = true, spawn = true, sign = true, lamp = true, light = true,
    door = true, window = true, chair = true, table = true, fence = true,
}

local function hasPromptOrClick(obj)
    for _, d in ipairs(obj:GetDescendants()) do
        if d:IsA("ProximityPrompt") and d.Enabled then return d end
        if d:IsA("ClickDetector") and d.Enabled then return d end
    end
    return nil
end

local function isTakeable(part)
    if not part or not part.Parent then return false end
    if IGNORE_NAME[string.lower(part.Name)] then return false end

    local attr = part:GetAttribute("CanBeTaken") or part:GetAttribute("Takeable")
        or part:GetAttribute("IsLoot") or part:GetAttribute("Value")
    if attr ~= nil then return true end

    local prompt = hasPromptOrClick(part)
    if prompt then
        LOOT_PROMPTS[part] = prompt
        return true
    end

    -- parent chain: cek 2 tingkat ke atas (misal part di dalam model loot)
    local up = part.Parent
    local depth = 0
    while up and up ~= WS and depth < 2 do
        if up:IsA("Model") and not up:IsA("Player") then
            local p2 = hasPromptOrClick(up)
            if p2 then LOOT_PROMPTS[part] = p2; return true end
        end
        up = up.Parent
        depth = depth + 1
    end
    return false
end


--========================= UI BASE ============================
local function bind(sig, fn)
    local c = sig:Connect(fn)
    table.insert(CONNS, c)
    return c
end

local function loop(sig, fn)
    return bind(sig, function(...)
        local ok, err = pcall(fn, ...)
        if not ok and F.debug then warn("[Hexsa] " .. tostring(err)) end
    end)
end

local MAIN = new("Frame", {
    Size = UDim2.fromOffset(MW, MH),
    Position = UDim2.new(0.5, -round1(MW/2), 0.5, -round1(MH/2)),
    BackgroundColor3 = BG, BorderSizePixel = 0,
    ClipsDescendants = true,
}, GUI)
new("UICorner", { CornerRadius = UDim.new(0, 14) }, MAIN)
new("UIStroke", { Color = LINE, Thickness = 1 }, MAIN)
local grad = new("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0.00, Color3.fromRGB(139, 92, 246)),
        ColorSequenceKeypoint.new(0.55, Color3.fromRGB(99, 102, 241)),
        ColorSequenceKeypoint.new(1.00, Color3.fromRGB(56, 189, 248)),
    }),
    Rotation = 35,
}, MAIN:FindFirstChildOfClass("UIStroke"))

-- glow line atas
local glow = new("Frame", {
    Size = UDim2.new(1, 0, 0, 2), BackgroundColor3 = ACCENT,
    BorderSizePixel = 0, BackgroundTransparency = 0.15,
}, MAIN)
new("UIGradient", {
    Color = ColorSequence.new({
        ColorSequenceKeypoint.new(0, Color3.fromRGB(139, 92, 246)),
        ColorSequenceKeypoint.new(1, Color3.fromRGB(56, 189, 248)),
    }),
}, glow)

--=========================== TOPBAR ===========================
local TOP = new("Frame", {
    Size = UDim2.new(1, 0, 0, 44), BackgroundColor3 = CARD,
    BackgroundTransparency = 0.15, BorderSizePixel = 0,
}, MAIN)

local LOGO = new("Frame", {
    Size = UDim2.fromOffset(26, 26), Position = UDim2.fromOffset(14, 9),
    BackgroundColor3 = ACCENT, BorderSizePixel = 0,
}, TOP)
new("UICorner", { CornerRadius = UDim.new(0, 8) }, LOGO)
new("UIGradient", {
    Color = ColorSequence.new(ACCENT, ACCENT2), Rotation = 45,
}, LOGO)
new("TextLabel", {
    Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
    Font = Enum.Font.GothamBlack, TextSize = 12, TextColor3 = Color3.new(1,1,1),
    Text = "H",
}, LOGO)

new("TextLabel", {
    Size = UDim2.new(0, 140, 0, 16), Position = UDim2.fromOffset(48, 8),
    BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 13,
    TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = FG,
    Text = "Hexsa - RR",
}, TOP)
new("TextLabel", {
    Size = UDim2.new(0, 160, 0, 12), Position = UDim2.fromOffset(48, 24),
    BackgroundTransparency = 1, Font = Enum.Font.Gotham, TextSize = 9,
    TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = DIM,
    Text = IS_MOBILE and "ROB RAID  |  mobile mode" or "ROB RAID  |  desktop mode",
}, TOP)

local FB, QUICK_BTNS, QUICK_SHOW = nil, {}, true

local function topBtn(txt, right, cb, col, w)
    w = w or (IS_MOBILE and 34 or 28)
    local b = new("TextButton", {
        Size = UDim2.fromOffset(w, IS_MOBILE and 28 or 24),
        Position = UDim2.new(1, -right, 0.5, -(IS_MOBILE and 14 or 12)),
        BackgroundColor3 = CARD2, BorderSizePixel = 0,
        Font = Enum.Font.GothamBold, TextSize = IS_MOBILE and 14 or 13,
        TextColor3 = col or FG, Text = txt, AutoButtonColor = true,
    }, TOP)
    new("UICorner", { CornerRadius = UDim.new(0, 7) }, b)
    b.MouseButton1Click:Connect(cb)
    return b
end

topBtn("X", 10, function()
    MAIN.Visible = false
    if F.fbtnshow then FB.Visible = true end
    if F.quickbar and QUICK_SHOW then for _, q in ipairs(QUICK_BTNS) do q.Visible = true end end
end, RED)
local minBtn = topBtn("—", 10 + (IS_MOBILE and 40 or 34), function()
    MAIN.Visible = false
    if F.fbtnshow then FB.Visible = true end
    if F.quickbar and QUICK_SHOW then for _, q in ipairs(QUICK_BTNS) do q.Visible = true end end
end)
local UNLOAD_BTN

--=========================== BODY =============================
local SIDE = new("Frame", {
    Size = UDim2.new(0, SIDEW, 1, -56), Position = UDim2.fromOffset(8, 50),
    BackgroundColor3 = CARD, BackgroundTransparency = 0.25,
    BorderSizePixel = 0,
}, MAIN)
new("UICorner", { CornerRadius = UDim.new(0, 10) }, SIDE)

local CONTENT = new("ScrollingFrame", {
    Size = UDim2.new(1, -(SIDEW + 26), 1, -64),
    Position = UDim2.new(0, SIDEW + 18, 0, 50),
    BackgroundTransparency = 1, BorderSizePixel = 0,
    ScrollBarThickness = IS_MOBILE and 4 or 3,
    ScrollBarImageColor3 = ACCENT,
    CanvasSize = UDim2.new(0, 0, 0, 0),
    AutomaticCanvasSize = Enum.AutomaticSize.Y,
    ScrollingDirection = Enum.ScrollingDirection.Y,
}, MAIN)
new("UIPadding", {
    PaddingTop = UDim.new(0, 2), PaddingBottom = UDim.new(0, 22),
    PaddingRight = UDim.new(0, 6),
}, CONTENT)
local LIST = new("UIListLayout", {
    Padding = UDim.new(0, 6), SortOrder = Enum.SortOrder.LayoutOrder,
}, CONTENT)

local LO = 0
local function ord() LO = LO + 1; return LO end

--========================= WIDGETS ============================
local function section(txt)
    local holder = new("Frame", {
        Size = UDim2.new(1, -4, 0, 22), BackgroundTransparency = 1,
        LayoutOrder = ord(),
    }, CONTENT)
    new("Frame", {
        Size = UDim2.fromOffset(2, 11), Position = UDim2.new(0, 0, 0.5, -6),
        BackgroundColor3 = ACCENT, BorderSizePixel = 0,
    }, holder)
    new("TextLabel", {
        Size = UDim2.new(1, -10, 1, 0), Position = UDim2.fromOffset(9, 0),
        BackgroundTransparency = 1, Font = Enum.Font.GothamBold, TextSize = 10,
        TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = DIM,
        Text = string.upper(txt),
    }, holder)
    return holder
end

local function note(txt, col)
    return new("TextLabel", {
        Size = UDim2.new(1, -4, 0, 16), BackgroundTransparency = 1,
        Font = Enum.Font.Gotham, TextSize = IS_MOBILE and 11 or 10,
        TextXAlignment = Enum.TextXAlignment.Left, TextColor3 = col or DIM,
        TextWrapped = true, LayoutOrder = ord(), Text = txt,
    }, CONTENT)
end

local function toggle(name, key, cb)
    local b = new("TextButton", {
        Size = UDim2.new(1, -4, 0, ROWH), BackgroundColor3 = CARD2,
        BorderSizePixel = 0, Text = "", AutoButtonColor = false,
        LayoutOrder = ord(),
    }, CONTENT)
    new("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
    new("TextLabel", {
        Size = UDim2.new(1, -54, 1, 0), Position = UDim2.fromOffset(11, 0),
        BackgroundTransparency = 1, Font = Enum.Font.GothamMedium,
        TextSize = FONTS, TextXAlignment = Enum.TextXAlignment.Left,
        TextColor3 = FG, Text = name,
    }, b)
    local dot = new("Frame", {
        Size = UDim2.fromOffset(30, 15), Position = UDim2.new(1, -41, 0.5, -7),
        BackgroundColor3 = Color3.fromRGB(46, 46, 58), BorderSizePixel = 0,
    }, b)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, dot)
    local kn = new("Frame", {
        Size = UDim2.fromOffset(11, 11), Position = UDim2.fromOffset(2, 2),
        BackgroundColor3 = Color3.fromRGB(130, 130, 150), BorderSizePixel = 0,
    }, dot)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, kn)

    local on = F[key] and true or false
    local handle
    local function render()
        Tween:Create(dot, TweenInfo.new(0.14), {
            BackgroundColor3 = on and ON or Color3.fromRGB(46, 46, 58),
        }):Play()
        Tween:Create(kn, TweenInfo.new(0.14), {
            Position = on and UDim2.fromOffset(17, 2) or UDim2.fromOffset(2, 2),
            BackgroundColor3 = on and Color3.fromRGB(255,255,255) or Color3.fromRGB(130,130,150),
        }):Play()
    end
    render()
    handle = function(set)
        on = not on
        if set ~= nil then on = set end
        setF(key, on)
        render()
        if cb then cb(on) end
    end
    b.MouseButton1Click:Connect(function() handle() end)
    return { set = function(v) handle(v) end, btn = b }
end

local DRAG = nil
bind(UserInput.InputEnded, function(i)
    if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
        DRAG = nil
    end
end)
bind(UserInput.InputChanged, function(i)
    if not DRAG then return end
    if i.UserInputType ~= Enum.UserInputType.MouseMovement and i.UserInputType ~= Enum.UserInputType.Touch then return end
    local bar, fn, mn, mx = DRAG[1], DRAG[2], DRAG[3], DRAG[4]
    if not (bar and bar.Parent) then DRAG = nil return end
    local rel = i.Position.X - bar.AbsolutePosition.X
    fn(mn + (rel / math.max(bar.AbsoluteSize.X, 1)) * (mx - mn))
end)

local function slider(name, key, mn, mx, fmt, cb)
    local holder = new("Frame", {
        Size = UDim2.new(1, -4, 0, SLH), BackgroundColor3 = CARD2,
        BorderSizePixel = 0, LayoutOrder = ord(),
    }, CONTENT)
    new("UICorner", { CornerRadius = UDim.new(0, 8) }, holder)
    new("TextLabel", {
        Size = UDim2.new(1, -70, 0, 20), Position = UDim2.fromOffset(11, 3),
        BackgroundTransparency = 1, Font = Enum.Font.GothamMedium,
        TextSize = FONTS, TextXAlignment = Enum.TextXAlignment.Left,
        TextColor3 = FG, Text = name,
    }, holder)
    local val = new("TextLabel", {
        Size = UDim2.fromOffset(58, 20), Position = UDim2.new(1, -64, 0, 3),
        BackgroundTransparency = 1, Font = Enum.Font.GothamBold,
        TextSize = FONTS, TextXAlignment = Enum.TextXAlignment.Right,
        TextColor3 = ACCENT2, Text = "",
    }, holder)
    local bar = new("Frame", {
        Size = UDim2.new(1, -22, 0, IS_MOBILE and 8 or 6),
        Position = UDim2.new(0, 11, 1, IS_MOBILE and -17 or -14),
        BackgroundColor3 = Color3.fromRGB(38, 38, 50), BorderSizePixel = 0,
    }, holder)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, bar)
    local fill = new("Frame", {
        Size = UDim2.fromScale(0, 1), BackgroundColor3 = ACCENT, BorderSizePixel = 0,
    }, bar)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, fill)
    local kg = new("Frame", {
        Size = UDim2.fromOffset(IS_MOBILE and 12 or 10, IS_MOBILE and 12 or 10),
        AnchorPoint = Vector2.new(0.5, 0.5), BackgroundColor3 = Color3.new(1,1,1),
        BorderSizePixel = 0, ZIndex = 3,
    }, bar)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, kg)

    local function fmtv(v)
        if fmt == "int" then return tostring(math.floor(v + 0.5)) end
        return string.format(fmt or "%.2f", v)
    end
    local function set(v, noCb)
        v = math.clamp(v, mn, mx)
        local a = (v - mn) / math.max(mx - mn, 0.0001)
        fill.Size = UDim2.fromScale(a, 1)
        kg.Position = UDim2.new(a, 0, 0.5, 0)
        val.Text = fmtv(v)
        F[key] = (fmt == "int") and math.floor(v + 0.5) or v
        if not noCb then touchConfig() end
        if cb then cb(F[key]) end
    end
    set(tonumber(F[key]) or mn, true)

    bar.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            DRAG = { bar, set, mn, mx }
            local rel = i.Position.X - bar.AbsolutePosition.X
            set(mn + (rel / math.max(bar.AbsoluteSize.X, 1)) * (mx - mn))
        end
    end)
    return { set = set, holder = holder }
end

local function button(name, cb, col, h)
    local b = new("TextButton", {
        Size = UDim2.new(1, -4, 0, h or BTNH), BackgroundColor3 = col or CARD2,
        BorderSizePixel = 0, Font = Enum.Font.GothamMedium, TextSize = FONTS,
        TextColor3 = FG, Text = name, LayoutOrder = ord(), AutoButtonColor = true,
    }, CONTENT)
    new("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
    b.MouseButton1Click:Connect(cb)
    return b
end

local function cycle(name, key, values, cb)
    local b
    b = button(name .. " :  " .. tostring(F[key]), function()
        local idx = 1
        for i, v in ipairs(values) do if v == F[key] then idx = i end end
        idx = (idx % #values) + 1
        setF(key, values[idx])
        if b then b.Text = name .. " :  " .. tostring(values[idx]) end
        if cb then cb(values[idx]) end
    end)
    return b
end

local TABS, TAB_BTNS = {}, {}
local unloadAll

local function setTab(name)
    for n, b in pairs(TAB_BTNS) do
        local on = (n == name)
        b.BackgroundColor3 = on and ACCENT or Color3.fromRGB(26, 26, 34)
        b.TextColor3 = on and Color3.new(1,1,1) or DIM
    end
    for _, c in ipairs(CONTENT:GetChildren()) do
        if c ~= LIST and not c:IsA("UIPadding") then c:Destroy() end
    end
    LO = 0
    if TABS[name] then TABS[name]() end
end

local ORDER = { "AIM", "ESP", "PLAYER", "CAR", "FARM", "SETTINGS" }
for i, name in ipairs(ORDER) do
    local th = IS_MOBILE and 34 or 30
    local b = new("TextButton", {
        Size = UDim2.new(1, -12, 0, th),
        Position = UDim2.fromOffset(6, 8 + (i - 1) * (th + 5)),
        BackgroundColor3 = Color3.fromRGB(26, 26, 34), BorderSizePixel = 0,
        Font = Enum.Font.GothamBold, TextSize = IS_MOBILE and 9 or 9,
        TextColor3 = DIM, Text = name, AutoButtonColor = false,
    }, SIDE)
    new("UICorner", { CornerRadius = UDim.new(0, 8) }, b)
    b.MouseButton1Click:Connect(function() setTab(name) end)
    TAB_BTNS[name] = b
end


--=================== OVERLAY (FOV + TRACER) ===================
-- Digambar pakai GUI 2D, jadi tetap muncul di HP (bukan pakai Drawing lib)
local OV = new("ScreenGui", {
    Name = "hexsa_overlay", ResetOnSpawn = false, IgnoreGuiInset = true,
    DisplayOrder = 5, ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
})
do
    local ok = pcall(function() OV.Parent = (gethui_ and gethui_()) or CoreGui end)
    if not ok then OV.Parent = LP:WaitForChild("PlayerGui") end
end

local FOVC = new("Frame", {
    Size = UDim2.fromOffset(10, 10),
    AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5),
    BackgroundTransparency = 1, BorderSizePixel = 0, Visible = false,
}, OV)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, FOVC)
local fovStroke = new("UIStroke", { Color = ACCENT, Thickness = 1.6, Transparency = 0.15 }, FOVC)
local fovDot = new("Frame", {
    Size = UDim2.fromOffset(3, 3), AnchorPoint = Vector2.new(0.5, 0.5),
    Position = UDim2.fromScale(0.5, 0.5), BackgroundColor3 = ACCENT,
    BorderSizePixel = 0,
}, FOVC)
new("UICorner", { CornerRadius = UDim.new(1, 0) }, fovDot)

local TRACERS = {}
local function getTracer(idx)
    if TRACERS[idx] then return TRACERS[idx] end
    local f = new("Frame", {
        AnchorPoint = Vector2.new(0, 0.5), BorderSizePixel = 0,
        BackgroundColor3 = ACCENT, BackgroundTransparency = 0.35, Visible = false,
    }, OV)
    TRACERS[idx] = f
    return f
end

local function updateFovCircle()
    local show = F.aimbot and F.showsfov
    FOVC.Visible = show
    if not show then return end
    local r = F.fov
    FOVC.Size = UDim2.fromOffset(r * 2, r * 2)
    fovStroke.Color = (TGT and Color3.fromRGB(52, 211, 153)) or ACCENT
end

local function drawTracers()
    if not (F.esp and F.etracer) then
        for _, t in pairs(TRACERS) do t.Visible = false end
        return
    end
    local idx = 0
    local myHrp = select(3, getChar())
    if not myHrp then return end
    local from = w2s(myHrp.Position)
    if not from then return end
    local vp = CAM.ViewportSize
    for _, plr in ipairs(Players:GetPlayers()) do
        if plr ~= LP then
            local c, h, hrp = getChar(plr)
            if c and h and h.Health > 0 then
                local to = w2s(hrp.Position)
                if to then
                    idx = idx + 1
                    local tr = getTracer(idx)
                    local d = to - from
                    tr.Visible = true
                    tr.Position = UDim2.fromOffset(from.X, from.Y)
                    tr.Size = UDim2.fromOffset(math.max(d.Magnitude, 1), 1)
                    tr.Rotation = math.deg(math.atan2(d.Y, d.X))
                    tr.BackgroundColor3 = ACCENT2
                end
            end
        end
    end
    for i = idx + 1, #TRACERS do
        if TRACERS[i] then TRACERS[i].Visible = false end
    end
end

--============================ ESP =============================
local function ensureESP(plr)
    local e = ESP_OBJ[plr]
    if e then return e end
    local bb = new("BillboardGui", {
        Name = "hexsa_esp", AlwaysOnTop = true,
        Size = UDim2.fromOffset(round1(150 * ESC), round1(50 * ESC)),
        StudsOffset = Vector3.new(0, 2.9, 0),
        MaxDistance = 800, ResetOnSpawn = false,
    })
    local nm = new("TextLabel", {
        Size = UDim2.new(1, 0, 0, round1(14 * ESC)), BackgroundTransparency = 1,
        Font = Enum.Font.GothamBold, TextSize = round1(11 * ESC),
        TextStrokeTransparency = 0.4,
        TextColor3 = Color3.fromRGB(255, 96, 96), Text = "",
    }, bb)
    local hpBg = new("Frame", {
        Size = UDim2.new(1, -round1(34 * ESC), 0, math.max(3, round1(4 * ESC))),
        Position = UDim2.new(0, round1(17 * ESC), 0, round1(16 * ESC)),
        BackgroundColor3 = Color3.fromRGB(10, 10, 14), BorderSizePixel = 0,
    }, bb)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, hpBg)
    local hpFill = new("Frame", {
        Size = UDim2.fromScale(1, 1), BackgroundColor3 = ON, BorderSizePixel = 0,
    }, hpBg)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, hpFill)
    local info = new("TextLabel", {
        Size = UDim2.new(1, 0, 0, round1(13 * ESC)),
        Position = UDim2.new(0, 0, 0, round1(22 * ESC)),
        BackgroundTransparency = 1, Font = Enum.Font.Gotham,
        TextSize = round1(10 * ESC), TextStrokeTransparency = 0.5,
        TextColor3 = Color3.fromRGB(226, 226, 238), Text = "",
    }, bb)
    e = { bb = bb, name = nm, hpBg = hpBg, hpFill = hpFill, info = info, hl = nil }
    ESP_OBJ[plr] = e
    return e
end

local function clearESP(plr)
    local e = ESP_OBJ[plr]
    if not e then return end
    pcall(function() if e.bb then e.bb:Destroy() end end)
    pcall(function() if e.hl then e.hl:Destroy() end end)
    ESP_OBJ[plr] = nil
end

--========================== LOOT ESP ==========================
local function clearLootESP()
    for d, bb in pairs(LOOT_OBJ) do pcall(function() bb:Destroy() end) end
    LOOT_OBJ = {}
end

local function spawnLootESP()
    local count = 0
    for d, bb in pairs(LOOT_OBJ) do
        if not d.Parent then bb:Destroy(); LOOT_OBJ[d] = nil end
    end
    for _, d in ipairs(WS:GetDescendants()) do
        if count >= 45 then break end
        if d:IsA("BasePart") and not LOOT_OBJ[d] then
            if isTakeable(d) then
                local bb = new("BillboardGui", {
                    Name = "hexsa_loot", AlwaysOnTop = true,
                    Size = UDim2.fromOffset(round1(104 * ESC), round1(17 * ESC)),
                    StudsOffset = Vector3.new(0, 1.7, 0), Adornee = d, ResetOnSpawn = false,
                }, d)
                new("TextLabel", {
                    Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1,
                    Font = Enum.Font.GothamBold, TextSize = round1(10 * ESC),
                    TextColor3 = Color3.fromRGB(125, 255, 170),
                    TextStrokeTransparency = 0.35,
                    Text = (F.lootnames and d.Name or "LOOT"),
                }, bb)
                LOOT_OBJ[d] = bb
                count = count + 1
            end
        end
    end
end


--======================= TARGETING ============================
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

local function getTarget()
    local limit = F.fov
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

--========================= SILENT AIM =========================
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
                            if (v - camPos).Magnitude < 90 then tbl[i] = SILENT_POS end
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

--===================== MOBILE CONTROLS =========================
local function roundBtn(txt, size, pos, col, parent)
    local b = new("TextButton", {
        Size = UDim2.fromOffset(size, size), Position = pos,
        BackgroundColor3 = col or Color3.fromRGB(20, 20, 28),
        BackgroundTransparency = 0.1, BorderSizePixel = 0,
        Font = Enum.Font.GothamBold,
        TextSize = math.max(9, math.floor(size * 0.26)),
        TextColor3 = FG, Text = txt, AutoButtonColor = true, ZIndex = 20,
    }, parent)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, b)
    new("UIStroke", { Color = ACCENT, Transparency = 0.45, Thickness = 1 }, b)
    return b
end

-- floating opener (bisa digeser + ukuran diatur di SETTINGS)
FB = roundBtn("HEXSA", F.fbtn, UDim2.new(0, 12, 0, 96), nil, GUI)
FB.Text = (F.fbtn >= 54) and "HEXSA" or "H"
do
    local dragging, dstart, dpos = false, nil, nil
    FB.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging, dstart, dpos = true, i.Position, FB.Position
        end
    end)
    bind(UserInput.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)
    bind(UserInput.InputChanged, function(i)
        if not dragging then return end
        if i.UserInputType ~= Enum.UserInputType.MouseMovement and i.UserInputType ~= Enum.UserInputType.Touch then return end
        local d = i.Position - dstart
        FB.Position = UDim2.new(dpos.X.Scale, dpos.X.Offset + d.X, dpos.Y.Scale, dpos.Y.Offset + d.Y)
    end)
    FB.Activated:Connect(function()
        MAIN.Visible = not MAIN.Visible
        if MAIN.Visible then
            FB.Visible = false
            setTab("AIM")
        else
            if F.fbtnshow then FB.Visible = true end
        end
    end)
end

-- quickbar (AIM / FLY / ESP) — bisa dimatikan
local function buildQuickbar()
    local QS = IS_MOBILE and 58 or 46
    local gap = 8
    local baseY = -(QS * 2 + gap + 14)
    local qAim = roundBtn("AIM", QS, UDim2.new(1, -(QS + 12), 1, baseY), Color3.fromRGB(62, 24, 32), GUI)
    local qFly = roundBtn("FLY", QS, UDim2.new(1, -(QS + 12), 1, baseY + QS + gap), nil, GUI)
    local qEsp = roundBtn("ESP", QS, UDim2.new(1, -(QS * 2 + 20), 1, baseY + QS + gap), nil, GUI)
    QUICK_BTNS = { qAim, qFly, qEsp }

    qAim.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            MOBILE_AIM = true
            F.aimbot = true
            qAim.BackgroundColor3 = Color3.fromRGB(160, 44, 56)
        end
    end)
    local function release()
        MOBILE_AIM = false
        qAim.BackgroundColor3 = Color3.fromRGB(62, 24, 32)
    end
    bind(UserInput.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then release() end
    end)
    qAim.InputEnded:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.Touch then release() end
    end)

    qFly.Activated:Connect(function()
        F.fly = not F.fly
        qFly.BackgroundColor3 = F.fly and ACCENT or Color3.fromRGB(20, 20, 28)
        if not F.fly then
            local _, _, hrp = getChar()
            if hrp then
                local bv = hrp:FindFirstChild("hexsa_fly")
                if bv then bv:Destroy() end
            end
        end
        touchConfig()
    end)
    qEsp.Activated:Connect(function()
        F.esp = not F.esp
        qEsp.BackgroundColor3 = F.esp and ACCENT or Color3.fromRGB(20, 20, 28)
        touchConfig()
    end)

    local show = F.quickbar and QUICK_SHOW and not MAIN.Visible
    for _, q in ipairs(QUICK_BTNS) do q.Visible = show end
end
buildQuickbar()

local function refreshQuickbar()
    QUICK_SHOW = F.quickbar
    local show = F.quickbar and not MAIN.Visible
    for _, q in ipairs(QUICK_BTNS) do q.Visible = show end
    FB.Visible = F.fbtnshow and not MAIN.Visible
end

--=================== MOBILE FLY JOYSTICK =======================
local JOY, JOY_KNOB, JOYDIR = nil, nil, Vector2.new(0, 0)
local JUP, JDOWN = nil, nil

if IS_MOBILE then
    local JS = 108
    JOY = new("Frame", {
        Size = UDim2.fromOffset(JS, JS), Position = UDim2.new(0, 16, 1, -(JS + 20)),
        BackgroundColor3 = Color3.fromRGB(18, 18, 26), BackgroundTransparency = 0.35,
        BorderSizePixel = 0, Visible = false, ZIndex = 18,
    }, GUI)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, JOY)
    new("UIStroke", { Color = ACCENT, Transparency = 0.6 }, JOY)
    JOY_KNOB = new("Frame", {
        Size = UDim2.fromOffset(44, 44), AnchorPoint = Vector2.new(0.5, 0.5),
        Position = UDim2.fromScale(0.5, 0.5),
        BackgroundColor3 = ACCENT, BackgroundTransparency = 0.15,
        BorderSizePixel = 0, ZIndex = 19,
    }, JOY)
    new("UICorner", { CornerRadius = UDim.new(1, 0) }, JOY_KNOB)

    JUP = roundBtn("UP", 46, UDim2.new(0, 132, 1, -(150)), nil, GUI)
    JDOWN = roundBtn("DN", 46, UDim2.new(0, 132, 1, -(96)), nil, GUI)
    JUP.Visible = false
    JDOWN.Visible = false

    local jdrag = false
    JOY.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            jdrag = true
        end
    end)
    bind(UserInput.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            jdrag = false
            JOYDIR = Vector2.new(0, 0)
            if JOY_KNOB then JOY_KNOB.Position = UDim2.fromScale(0.5, 0.5) end
        end
    end)
    bind(UserInput.InputChanged, function(i)
        if not jdrag then return end
        if i.UserInputType ~= Enum.UserInputType.MouseMovement and i.UserInputType ~= Enum.UserInputType.Touch then return end
        local c = JOY.AbsolutePosition + JOY.AbsoluteSize * 0.5
        local d = Vector2.new((i.Position.X - c.X) / (JOY.AbsoluteSize.X * 0.5),
                              (i.Position.Y - c.Y) / (JOY.AbsoluteSize.Y * 0.5))
        if d.Magnitude > 1 then d = d.Unit end
        JOYDIR = d
        JOY_KNOB.Position = UDim2.new(0.5, d.X * (JOY.AbsoluteSize.X * 0.34),
                                      0.5, d.Y * (JOY.AbsoluteSize.Y * 0.34))
    end)

    JUP.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then MOB_UP = true end
    end)
    JDOWN.InputBegan:Connect(function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then MOB_DOWN = true end
    end)
    bind(UserInput.InputEnded, function(i)
        if i.UserInputType == Enum.UserInputType.MouseButton1 or i.UserInputType == Enum.UserInputType.Touch then
            MOB_UP, MOB_DOWN = false, false
        end
    end)
end

local function setJoyVisible(v)
    if JOY then JOY.Visible = v end
    if JUP then JUP.Visible = v end
    if JDOWN then JDOWN.Visible = v end
end


--=========================== TABS =============================
TABS.AIM = function()
    section("TARGET")
    toggle("Aimbot  (RMB / tombol AIM)", "aimbot")
    toggle("Aim Always  (tanpa tahan)", "aimalways")
    toggle("Show FOV Circle", "showsfov")
    toggle("Wall Check", "wallcheck")
    toggle("Ignore Friends", "friendcheck")
    slider("FOV Radius", "fov", 30, 500, "int")
    slider("Smoothness", "smooth", 0.02, 1, "%.2f")
    slider("Prediction", "predict", 0, 0.5, "%.2f")
    cycle("Target Bone", "hitpart", { "Head", "HumanoidRootPart", "UpperTorso", "Torso" })

    section("SILENT AIM")
    if SILENT_OK then
        toggle("Silent Aim  (magic bullet)", "silent", function(v)
            notify(v and "silent aim ON" or "silent aim OFF", v and ON or nil)
        end)
        note("Nembak ke arah posisi target walau crosshair meleset.")
    else
        note("Executor ini tidak punya hookmetamethod.", RED)
        note("Silent aim tidak tersedia — pakai Aimbot.", RED)
    end
    toggle("Triggerbot  (auto fire)", "trigger")

    section("SENJATA")
    toggle("No Recoil / No Spread", "nospread")
    note("Mencoba menolkan NumberValue recoil/spread di tool.")
end

TABS.ESP = function()
    section("PLAYER ESP")
    toggle("Master ESP  (V)", "esp")
    toggle("Name", "ename")
    toggle("Health Bar", "ehealth")
    toggle("Weapon", "eweapon")
    toggle("Distance", "edist")
    toggle("Chams  (Highlight)", "echams")
    toggle("Tracer Line", "etracer")

    section("LOOT ESP")
    toggle("Loot ESP  (hanya item takeable)", "lootesp")
    toggle("Tampilkan Nama Item", "lootnames")
    note("Filter: ProximityPrompt / ClickDetector / attribute. Pohon & dekor tidak masuk.")

    section("DUNIA")
    toggle("Fullbright", "fullbright", function(v)
        Lighting.Ambient = v and Color3.fromRGB(205,205,205) or Color3.fromRGB(70,70,70)
        Lighting.OutdoorAmbient = v and Color3.fromRGB(205,205,205) or Color3.fromRGB(128,128,128)
        Lighting.Brightness = v and 3 or 2
        Lighting.GlobalShadows = not v
    end)
    toggle("No Fog", "nofog", function(v) Lighting.FogEnd = v and 100000 or 1000 end)
    slider("Camera FOV", "camfov", 50, 120, "int", function(v)
        if CAM then CAM.FieldOfView = v end
    end)
end

TABS.PLAYER = function()
    section("GERAK")
    slider("WalkSpeed", "speed", 16, 200, "int", function(v)
        local _, h = getChar(); if h then h.WalkSpeed = v end
    end)
    slider("JumpPower", "jump", 50, 300, "int", function(v)
        local _, h = getChar(); if h then h.UseJumpPower = true; h.JumpPower = v end
    end)
    toggle("Infinite Jump", "infjump")
    toggle("Auto Heal  (lokal)", "heal")
    toggle("Anti AFK", "antiafk")

    section("FLY")
    toggle("Fly", "fly", function(v)
        setJoyVisible(v)
        if not v then
            local _, _, hrp = getChar()
            if hrp then
                local bv = hrp:FindFirstChild("hexsa_fly")
                if bv then bv:Destroy() end
            end
        end
    end)
    cycle("Fly Mode", "flymode", { "velocity", "cframe" })
    slider("Fly Speed", "flyspeed", 10, 250, "int")
    note(IS_MOBILE and "HP: pakai joystick + tombol UP/DN." or "PC: WASD + Space/Ctrl.", DIM)

    section("NOCLIP")
    toggle("Noclip", "noclip")
    cycle("Noclip Mode", "noclipmode", { "normal", "cframe" })
    note("normal = CanCollide off (halus). cframe = jalan tembus dinding.", DIM)

    section("HITBOX")
    toggle("Hitbox Expander", "hitbox")
    slider("Hitbox Size", "hitboxsize", 2, 15, "int")

    section("TELEPORT")
    button("TP ke Player Acak", function()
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
        if hrp and thrp then pcall(function() hrp.CFrame = thrp.CFrame * CFrame.new(0, 3, -4) end) end
    end)
    button("Simpan Waypoint", function()
        local _, _, hrp = getChar()
        if hrp then F.wp = hrp.CFrame; notify("waypoint disimpan", ON) end
    end)
    button("TP ke Waypoint", function()
        local _, _, hrp = getChar()
        if hrp and F.wp then pcall(function() hrp.CFrame = F.wp end) end
    end)
end

TABS.CAR = function()
    section("KENDARAAN")
    toggle("Car Fly", "carfly")
    toggle("Car Noclip", "carnoclip")
    toggle("Car Boost  (hold SHIFT)", "carboost")
    slider("Boost Speed", "carboostspeed", 50, 600, "int")
    button("Cek Kendaraan", function()
        local _, h = getChar()
        local seat = h and h.SeatPart
        if seat and typeof(seat) == "Instance" then
            notify("duduk di : " .. seat.Name, ON)
        else
            notify("tidak di kendaraan")
        end
    end)
    button("Keluar dari Kendaraan", function()
        local _, h = getChar()
        if h then h.Sit = false end
    end)
end

TABS.FARM = function()
    section("LOOT")
    toggle("Auto Loot  (ProximityPrompt)", "autoloot")
    slider("Loot Radius", "lootradius", 8, 120, "int")
    toggle("Loot ESP", "lootesp")
    button("TP ke Loot Terdekat", function()
        local _, _, hrp = getChar()
        if not hrp then return end
        local best, bd = nil, math.huge
        for _, d in ipairs(WS:GetDescendants()) do
            if d:IsA("BasePart") and isTakeable(d) then
                local dist = (d.Position - hrp.Position).Magnitude
                if dist < bd then best, bd = d, dist end
            end
        end
        if best then
            pcall(function() hrp.CFrame = best.CFrame * CFrame.new(0, 4, 0) end)
            notify("tp loot (" .. math.floor(bd) .. "m)", ON)
        else
            notify("loot tidak ditemukan")
        end
    end)
    button("Scan Loot Terdekat (info)", function()
        local _, _, hrp = getChar()
        if not hrp then return end
        local n = 0
        for _, d in ipairs(WS:GetDescendants()) do
            if d:IsA("BasePart") and isTakeable(d) then n = n + 1 end
        end
        notify("item takeable ditemukan : " .. n, ON)
    end)
end

TABS.SETTINGS = function()
    section("TOMBOL FLOATING")
    toggle("Tampilkan Tombol HEXSA", "fbtnshow", function(v) refreshQuickbar() end)
    slider("Ukuran Tombol", "fbtn", 36, 96, "int", function(v)
        FB.Size = UDim2.fromOffset(v, v)
        FB.TextSize = math.max(9, math.floor(v * 0.26))
        FB.Text = (v >= 54) and "HEXSA" or "H"
    end)
    toggle("Quickbar (AIM/FLY/ESP)", "quickbar", function(v) refreshQuickbar() end)
    note("Matikan quickbar kalau mengganggu saat main.", DIM)

    section("CONFIG")
    toggle("Auto Save", "autosave")
    button("Save Sekarang", function()
        local ok = saveNow()
        notify(ok and "config disimpan" or "executor tanpa writefile", ok and ON or RED)
    end)
    button("Load Sekarang", function()
        local ok = loadNow()
        if ok then
            setTab("SETTINGS")
            notify("config dimuat", ON)
        else
            notify("belum ada config", RED)
        end
    end)
    note("Auto load saat script dijalankan, auto save tiap perubahan.", DIM)

    section("SCRIPT")
    button("Unload / Destroy", function() unloadAll() end, Color3.fromRGB(74, 28, 34))
    note("Hexsa - RR  |  v2.0  |  " .. (IS_MOBILE and "MOBILE" or "DESKTOP"), DIM)
end


--=========================== DRAG UI ==========================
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
        if not dragging then return end
        if i.UserInputType ~= Enum.UserInputType.MouseMovement and i.UserInputType ~= Enum.UserInputType.Touch then return end
        local d = i.Position - start
        MAIN.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + d.X,
                                  startPos.Y.Scale, startPos.Y.Offset + d.Y)
    end)
end

--========================== UNLOAD ============================
unloadAll = function()
    if F.autosave ~= false then saveNow() end
    pcall(function() GUI:Destroy() end)
    pcall(function() OV:Destroy() end)
    for _, c in ipairs(CONNS) do pcall(function() c:Disconnect() end) end
    pcall(unhook)
    for plr in pairs(ESP_OBJ) do clearESP(plr) end
    clearLootESP()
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
    local _, _, hrp = getChar()
    if hrp then
        local bv = hrp:FindFirstChild("hexsa_fly")
        if bv then bv:Destroy() end
    end
    if getgenv then getgenv().HEXSA_RR = nil end
end

bind(UserInput.InputBegan, function(i, gp)
    if gp then return end
    if i.KeyCode == Enum.KeyCode.RightShift then
        MAIN.Visible = not MAIN.Visible
        refreshQuickbar()
    elseif i.KeyCode == Enum.KeyCode.End then
        unloadAll()
    elseif UserInput:GetFocusedTextBox() then
        return
    elseif i.KeyCode == Enum.KeyCode.F then
        F.fly = not F.fly
        setJoyVisible(F.fly)
        if not F.fly then
            local _, _, hrp = getChar()
            if hrp then local bv = hrp:FindFirstChild("hexsa_fly") if bv then bv:Destroy() end end
        end
        touchConfig()
        notify(F.fly and "fly on" or "fly off")
    elseif i.KeyCode == Enum.KeyCode.V then
        F.esp = not F.esp
        touchConfig()
        notify(F.esp and "esp on" or "esp off")
    end
end)

--========================= MAIN LOOPS =========================
local espAcc, lootAcc, cfgAcc = 0, 0, 0

loop(RunService.Heartbeat, function(dt)
    CAM = WS.CurrentCamera
    espAcc = espAcc + dt
    lootAcc = lootAcc + dt
    cfgAcc = cfgAcc + dt

    -- auto save
    if saveDirty and AUTO and cfgAcc >= 2 and os.clock() >= saveAt then
        cfgAcc = 0
        saveNow()
    end

    if espAcc < 0.15 then return end
    espAcc = 0

    local myChar, myHum, myHrp = getChar()
    local myPos = myHrp and myHrp.Position or Vector3.new()

    -- ESP player
    for plr in pairs(ESP_OBJ) do
        if not F.esp or plr == LP or not plr.Parent then clearESP(plr) end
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
                        round1(70 + (1 - ratio) * 185), round1(90 + ratio * 130), 95)
                    local tool = c:FindFirstChildOfClass("Tool")
                    local dist = myHrp and round1((hrp.Position - myPos).Magnitude) or 0
                    local parts = {}
                    if F.eweapon and tool then table.insert(parts, tool.Name) end
                    if F.edist then table.insert(parts, dist .. "m") end
                    e.info.Visible = #parts > 0
                    e.info.Text = table.concat(parts, "  |  ")

                    if F.echams then
                        if not e.hl or not e.hl.Parent then
                            e.hl = new("Highlight", {
                                Name = "hexsa_hl",
                                FillColor = Color3.fromRGB(255, 66, 66),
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
                    clearESP(plr)
                end
            end
        end
    end

    -- loot esp (scan lebih jarang)
    if lootAcc >= 1.1 then
        lootAcc = 0
        if F.lootesp then
            spawnLootESP()
        else
            clearLootESP()
        end
    end
end)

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

    updateFovCircle()
    drawTracers()

    if F.trigger and TGT and (not IS_MOBILE or aiming) then
        local tool = char:FindFirstChildOfClass("Tool")
        if tool then pcall(function() tool:Activate() end) end
    end

    -- NOCLIP
    if F.noclip then
        if F.noclipmode == "normal" then
            for _, p in ipairs(char:GetDescendants()) do
                if p:IsA("BasePart") and p.CanCollide then p.CanCollide = false end
            end
        else
            -- mode cframe: dorong ke depan sedikit tiap frame (tembus objek)
            local vel = hrp.AssemblyLinearVelocity
            if vel.Magnitude > 1 then
                local dir = vel.Unit
                pcall(function()
                    hrp.CFrame = hrp.CFrame + dir * math.min(vel.Magnitude * 0.016, 3)
                end)
            end
            for _, p in ipairs(char:GetDescendants()) do
                if p:IsA("BasePart") then p.CanCollide = false end
            end
        end
    end

    -- FLY
    if JOY then
        local want = F.fly and not MAIN.Visible
        if JOY.Visible ~= want then setJoyVisible(want) end
    end
    if F.fly then
        local dir = Vector3.new()
        if IS_MOBILE then
            if JOYDIR.Magnitude > 0.08 then
                dir = CAM.CFrame.LookVector * (-JOYDIR.Y) + CAM.CFrame.RightVector * JOYDIR.X
            end
            if MOB_UP then dir = dir + Vector3.new(0, 1, 0) end
            if MOB_DOWN then dir = dir - Vector3.new(0, 1, 0) end
        else
            if UserInput:IsKeyDown(Enum.KeyCode.W) then dir = dir + CAM.CFrame.LookVector end
            if UserInput:IsKeyDown(Enum.KeyCode.S) then dir = dir - CAM.CFrame.LookVector end
            if UserInput:IsKeyDown(Enum.KeyCode.A) then dir = dir - CAM.CFrame.RightVector end
            if UserInput:IsKeyDown(Enum.KeyCode.D) then dir = dir + CAM.CFrame.RightVector end
            if UserInput:IsKeyDown(Enum.KeyCode.Space) then dir = dir + Vector3.new(0, 1, 0) end
            if UserInput:IsKeyDown(Enum.KeyCode.LeftControl) then dir = dir - Vector3.new(0, 1, 0) end
        end
        if dir.Magnitude > 0 then dir = dir.Unit end

        if F.flymode == "velocity" then
            local bv = hrp:FindFirstChild("hexsa_fly")
            if not bv then
                bv = new("BodyVelocity", {
                    Name = "hexsa_fly",
                    MaxForce = Vector3.new(9e9, 9e9, 9e9),
                    Velocity = Vector3.new(),
                }, hrp)
            end
            bv.Velocity = dir * F.flyspeed
        else
            pcall(function()
                hrp.CFrame = hrp.CFrame + dir * (F.flyspeed * 0.016)
                hrp.AssemblyLinearVelocity = Vector3.new()
            end)
        end
    else
        local bv = hrp:FindFirstChild("hexsa_fly")
        if bv then bv:Destroy() end
    end

    if F.heal and hum.Health > 0 and hum.Health < hum.MaxHealth then
        hum.Health = hum.MaxHealth
    end

    -- HITBOX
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


--====================== WEAPON TWEAK ==========================
local wAcc = 0
loop(RunService.Heartbeat, function(dt)
    if not F.nospread then return end
    wAcc = wAcc + dt
    if wAcc < 0.6 then return end
    wAcc = 0
    local char = getChar()
    if not char then return end
    local tool = char:FindFirstChildOfClass("Tool")
    if not tool then return end
    for _, d in ipairs(tool:GetDescendants()) do
        if d:IsA("NumberValue") or d:IsA("IntValue") then
            local n = string.lower(d.Name)
            if string.find(n, "recoil") or string.find(n, "spread")
                or string.find(n, "kick") or string.find(n, "sway")
                or string.find(n, "bloom") or string.find(n, "shake") then
                pcall(function() d.Value = 0 end)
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

--======================== AUTO LOOT ===========================
local lAcc = 0
loop(RunService.Heartbeat, function(dt)
    if not F.autoloot then return end
    lAcc = lAcc + dt
    if lAcc < 0.4 then return end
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

--======================= INFINITE JUMP ========================
bind(UserInput.JumpRequest, function()
    if not F.infijump then return end
    local _, hum = getChar()
    if hum and hum:GetState() ~= Enum.HumanoidStateType.Jumping then
        hum:ChangeState(Enum.HumanoidStateType.Jumping)
    end
end)

--============================ CAR =============================
local LAST_SEAT = nil
loop(RunService.RenderStepped, function()
    CAM = WS.CurrentCamera
    local _, hum = getChar()
    local seat = hum and hum.SeatPart
    if not seat or typeof(seat) ~= "Instance" or not seat:IsA("BasePart") then
        if LAST_SEAT then
            local bv = LAST_SEAT:FindFirstChild("hexsa_car")
            if bv then bv:Destroy() end
            LAST_SEAT = nil
        end
        return
    end
    LAST_SEAT = seat

    if F.carfly then
        local bv = seat:FindFirstChild("hexsa_car")
        if not bv then
            bv = new("BodyVelocity", {
                Name = "hexsa_car",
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
        local bv = seat:FindFirstChild("hexsa_car")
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

--========================== ANTI AFK ==========================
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

--========================= CHARACTER ==========================
local function onChar(c)
    local h = c:WaitForChild("Humanoid", 6)
    if h then
        h.WalkSpeed = F.speed
        h.UseJumpPower = true
        h.JumpPower = F.jump
    end
    if F.autosave ~= false then
        for plr in pairs(ESP_OBJ) do clearESP(plr) end
        clearLootESP()
    end
end
if LP.Character then onChar(LP.Character) end
bind(LP.CharacterAdded, onChar)

--=========================== START ============================
loadNow()
F.autosave = (F.autosave == nil) and true or F.autosave

-- terapkan hasil load ke UI state
if CAM then CAM.FieldOfView = F.camfov end
Lighting.Ambient = F.fullbright and Color3.fromRGB(205,205,205) or Lighting.Ambient
if F.fbtnshow == nil then F.fbtnshow = true end
if F.quickbar == nil then F.quickbar = true end
if F.fbtn == nil then F.fbtn = IS_MOBILE and 60 or 44 end

FB.Size = UDim2.fromOffset(F.fbtn, F.fbtn)
FB.TextSize = math.max(9, math.floor(F.fbtn * 0.26))
FB.Text = (F.fbtn >= 54) and "HEXSA" or "H"

setTab("AIM")
MAIN.Visible = true
FB.Visible = false
refreshQuickbar()
setJoyVisible(F.fly)
notify((IS_MOBILE and "mobile" or "desktop") .. " mode  |  auto-load ON", ON)

if getgenv then
    getgenv().HEXSA_RR = {
        flags = F,
        destroy = unloadAll,
        gui = GUI,
        save = saveNow,
        load = loadNow,
        silent_ok = SILENT_OK,
    }
end
