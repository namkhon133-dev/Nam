-- ============================================================
-- Outer Loader + QoS/Stealth -> nạp code gốc chạy sau
-- + Log Panel góc dưới phải
-- ============================================================

-- FIX: reset cờ nếu kẹt từ lần chạy trước
if _G.NetLoaderActive then
    pcall(function()
        if _G.NetBridge and _G.NetBridge.Destroy then
            _G.NetBridge:Destroy()
        end
    end)
    _G.NetLoaderActive = nil
    _G.NetBridge = nil
end
_G.NetLoaderActive = true

local CFG = {
    -- ĐIỀN LINK RAW FILE CODE GỐC VÀO ĐÂY
    OriginalURLs = {
        "https://gist.githubusercontent.com/namkhon133-dev/0c6bc4c725bc7aa25ad5a1b344543ea1/raw/3b1d9ee19176443d02e2b8297597164b11ac7052/core.lua",
        "https://raw.githubusercontent.com/TENBAN/TENREPO/refs/heads/main/VzNamHub_1File.lua",
    },
    RetryPerURL = 2,
    RetryDelay  = 2,
    MinSize     = 100,
    CacheFile   = "orig_cache.lua",
    CacheEnable = true,

    -- Lớp ngoài
    Enabled        = true,
    Verbose        = true,
    BlockKick      = true,
    LimitFire      = true,
    FirePerSecond  = 25,
    Burst          = 40,
    LimitInvoke    = false,
    WaitJitter     = 0.15,
    IdleGuard      = false,
    SessionGuard   = true,
    SessionMinutes = 90,
    BreakMinutes   = 5,

    -- Nhận diện UI code gốc
    UIKey           = "vznam",
    UIStatusKey     = "_CoreUI",
    UITimeout       = 8,
    MonitorInterval = 1,
}

local Players     = game:GetService("Players")
local StarterGui  = game:GetService("StarterGui")
local LocalPlayer = Players.LocalPlayer

-- ================= LOG PANEL (góc dưới phải) =================
local LogPanel = (function()
    local pg = LocalPlayer:WaitForChild("PlayerGui")
    local old = pg:FindFirstChild("__OuterLog")
    if old then old:Destroy() end

    local gui = Instance.new("ScreenGui")
    gui.Name = "__OuterLog"
    gui.ResetOnSpawn = false
    gui.IgnoreGuiInset = true
    gui.DisplayOrder = 999999
    gui.Parent = pg

    local frame = Instance.new("Frame")
    frame.Name = "Panel"
    frame.AnchorPoint = Vector2.new(1, 1)
    frame.Position = UDim2.new(1, -12, 1, -12)
    frame.Size = UDim2.new(0, 380, 0, 220)
    frame.BackgroundColor3 = Color3.fromRGB(15, 15, 15)
    frame.BackgroundTransparency = 0.15
    frame.BorderSizePixel = 0
    frame.Parent = gui

    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, 8)
    corner.Parent = frame

    local stroke = Instance.new("UIStroke")
    stroke.Color = Color3.fromRGB(60, 60, 60)
    stroke.Thickness = 1
    stroke.Parent = frame

    local title = Instance.new("TextLabel")
    title.Size = UDim2.new(1, -34, 0, 24)
    title.Position = UDim2.new(0, 6, 0, 4)
    title.BackgroundTransparency = 1
    title.Text = "Outer Log"
    title.TextColor3 = Color3.fromRGB(120, 200, 255)
    title.TextSize = 14
    title.Font = Enum.Font.GothamBold
    title.TextXAlignment = Enum.TextXAlignment.Left
    title.Parent = frame

    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 22, 0, 22)
    closeBtn.Position = UDim2.new(1, -26, 0, 5)
    closeBtn.BackgroundColor3 = Color3.fromRGB(80, 30, 30)
    closeBtn.Text = "×"
    closeBtn.TextColor3 = Color3.fromRGB(255, 120, 120)
    closeBtn.TextSize = 16
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.AutoButtonColor = false
    closeBtn.BorderSizePixel = 0
    closeBtn.Parent = frame

    local cc = Instance.new("UICorner")
    cc.CornerRadius = UDim.new(0, 4)
    cc.Parent = closeBtn

    local scroll = Instance.new("ScrollingFrame")
    scroll.Size = UDim2.new(1, -12, 1, -34)
    scroll.Position = UDim2.new(0, 6, 0, 30)
    scroll.BackgroundTransparency = 1
    scroll.BorderSizePixel = 0
    scroll.ScrollBarThickness = 4
    scroll.ScrollBarImageColor3 = Color3.fromRGB(100, 100, 100)
    scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
    scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
    scroll.ScrollingDirection = Enum.ScrollingDirection.Y
    scroll.Parent = frame

    local layout = Instance.new("UIListLayout")
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 2)
    layout.Parent = scroll

    local lines = {}
    local lineObjs = {}
    local MAX_LINES = 60

    local function trimOld()
        while #lines > MAX_LINES do
            local lbl = table.remove(lineObjs, 1)
            table.remove(lines, 1)
            if lbl then lbl:Destroy() end
        end
    end

    local function addLine(msg, color)
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, -4, 0, 16)
        lbl.BackgroundTransparency = 1
        lbl.Text = tostring(msg)
        lbl.TextColor3 = color or Color3.fromRGB(220, 220, 220)
        lbl.TextSize = 12
        lbl.Font = Enum.Font.Code
        lbl.TextXAlignment = Enum.TextXAlignment.Left
        lbl.TextYAlignment = Enum.TextYAlignment.Top
        lbl.TextWrapped = false
        lbl.LayoutOrder = #lines + 1
        lbl.Parent = scroll

        table.insert(lines, tostring(msg))
        table.insert(lineObjs, lbl)
        trimOld()

        task.defer(function()
            pcall(function()
                scroll.CanvasPosition = Vector2.new(0, scroll.AbsoluteCanvasSize.Y)
            end)
        end)
    end

    local function clear()
        for _, l in ipairs(lineObjs) do l:Destroy() end
        lines = {}
        lineObjs = {}
    end

    closeBtn.MouseButton1Click:Connect(function()
        frame.Visible = false
    end)

    return {
        gui      = gui,
        frame    = frame,
        addLine  = addLine,
        clear    = clear,
        destroy  = function() gui:Destroy() end,
    }
end)()

-- lv: 1=lỗi(đỏ), 2=info(trắng), 3=OK(xanh), 4=cảnh báo(vàng)
local function log(lv, ...)
    local parts = {}
    for i = 1, select("#", ...) do
        parts[i] = tostring(select(i, ...))
    end
    local msg = table.concat(parts, " ")

    pcall(warn, "[Outer]", msg)

    local color
    if lv == 1 then
        color = Color3.fromRGB(255, 120, 120)
    elseif lv == 3 then
        color = Color3.fromRGB(120, 255, 140)
    elseif lv == 4 then
        color = Color3.fromRGB(255, 220, 100)
    else
        color = Color3.fromRGB(220, 220, 220)
    end

    LogPanel.addLine("[ " .. os.date("%H:%M:%S") .. " ] " .. msg, color)
end

local function notify(t, x, d)
    log(4, tostring(t) .. ": " .. tostring(x))
end

-- ================= HTTP =================
local function httpGet(url)
    if type(game.HttpGet) == "function" then
        local ok, r = pcall(function() return game:HttpGet(url) end)
        if ok and type(r) == "string" and #r > 0 then return r end
    end
    if type(game.HttpGetAsync) == "function" then
        local ok, r = pcall(function() return game:HttpGetAsync(url) end)
        if ok and type(r) == "string" and #r > 0 then return r end
    end
    if type(request) == "function" then
        local ok, r = pcall(function()
            local t = request({ Url = url, Method = "GET" })
            return t and t.Body
        end)
        if ok and type(r) == "string" and #r > 0 then return r end
    end
    if type(http_request) == "function" then
        local ok, r = pcall(function()
            local t = http_request({ Url = url, Method = "GET" })
            return t and t.Body
        end)
        if ok and type(r) == "string" and #r > 0 then return r end
    end
    return nil
end

local function saveCache(code)
    if not CFG.CacheEnable or type(writefile) ~= "function" then return end
    pcall(writefile, CFG.CacheFile, code)
end

local function loadCache()
    if not CFG.CacheEnable or type(readfile) ~= "function" then return nil end
    local ok, code = pcall(readfile, CFG.CacheFile)
    if ok and type(code) == "string" and #code > CFG.MinSize then return code end
    return nil
end

-- ================= QoS / Stealth =================
local QoS = {}
QoS.__index = QoS

local nc  = newcclosure or function(f) return f end
local grm = getrawmetatable or getmetatable
local ro  = setreadonly or function() end
local gnm = getnamecallmethod or function() return nil end

local function newQoS()
    local self = setmetatable({}, QoS)
    self.cfg = {
        Enabled        = CFG.Enabled,
        Verbose        = CFG.Verbose,
        BlockKick      = CFG.BlockKick,
        LimitFire      = CFG.LimitFire,
        FirePerSecond  = CFG.FirePerSecond,
        Burst          = CFG.Burst,
        LimitInvoke    = CFG.LimitInvoke,
        WaitJitter     = CFG.WaitJitter,
        IdleGuard      = CFG.IdleGuard,
        SessionGuard   = CFG.SessionGuard,
        SessionMinutes = CFG.SessionMinutes,
        BreakMinutes   = CFG.BreakMinutes,
        BreakCallback  = function()
            if type(_G.CorePauseFarm) == "function" then pcall(_G.CorePauseFarm) end
        end,
        ResumeCallback = function()
            if type(_G.CoreResumeFarm) == "function" then pcall(_G.CoreResumeFarm) end
        end,
    }
    self.stats   = { blocked = 0, limited = 0, fired = 0, start = tick() }
    self.buckets = {}
    self.hooks   = {}
    self.dead    = false
    self.ready   = false

    self.VU = game:GetService("VirtualUser")

    if self.cfg.Enabled then self:Enable() end
    return self
end

function QoS:allow(remote)
    if not self.cfg.LimitFire then return true end
    local key = tostring(remote)
    local now = tick()
    local b = self.buckets[key]
    if not b then
        b = { tokens = self.cfg.Burst, last = now }
        self.buckets[key] = b
    end
    local dt = now - b.last
    b.last = now
    b.tokens = math.min(self.cfg.Burst, b.tokens + dt * self.cfg.FirePerSecond)
    if b.tokens >= 1 then
        b.tokens = b.tokens - 1
        return true
    end
    return false
end

function QoS:hookNamecall()
    if self.hooks.nc then return end
    local mt = grm(game)
    if not mt or not mt.__namecall then return end
    local old = mt.__namecall
    local ref = self
    ro(mt, false)
    mt.__namecall = nc(function(obj, ...)
        if ref.cfg.Enabled then
            local m = gnm()
            if m == "Kick" and ref.cfg.BlockKick then
                ref.stats.blocked = ref.stats.blocked + 1
                return nil
            end
            if m == "FireServer" then
                ref.stats.fired = ref.stats.fired + 1
                if not ref:allow(obj) then
                    ref.stats.limited = ref.stats.limited + 1
                    return nil
                end
            end
            if m == "InvokeServer" and ref.cfg.LimitInvoke then
                if not ref:allow(obj) then
                    ref.stats.limited = ref.stats.limited + 1
                    return nil
                end
            end
        end
        return old(obj, ...)
    end)
    ro(mt, true)
    self.hooks.nc = { mt = mt, old = old }
end

function QoS:hookWait()
    if self.hooks.wait then return end
    local old = task.wait
    local ref = self
    local ok = pcall(function()
        task.wait = function(t)
            if ref.cfg.Enabled then
                local j = ref.cfg.WaitJitter
                if type(t) == "number" and t > 0 and j > 0 then
                    t = t * (1 - j + math.random() * (2 * j))
                end
            end
            return old(t)
        end
    end)
    if ok then
        self.hooks.wait = { old = old }
    end
end

function QoS:hookIdle()
    if self.hooks.idle then return end
    self.hooks.idle = LocalPlayer.Idled:Connect(function()
        if not self.cfg.Enabled or not self.cfg.IdleGuard then return end
        pcall(function()
            self.VU:CaptureController()
            local r = Random.new()
            self.VU:ClickButton2(Vector2.new(r:NextInteger(-40, 40), r:NextInteger(-40, 40)))
            task.wait(r:NextNumber(0.08, 0.35))
            self.VU:ClickButton2(Vector2.new())
        end)
    end)
end

function QoS:sessionLoop()
    if self.hooks.session then return end
    local ref = self
    self.hooks.session = task.spawn(function()
        while not ref.dead do
            task.wait(10)
            if ref.cfg.Enabled and ref.cfg.SessionGuard then
                local lim = ref.cfg.SessionMinutes * 60
                if lim > 0 and (tick() - ref.stats.start) >= lim then
                    notify("Thông báo", "Tạm nghỉ " .. ref.cfg.BreakMinutes .. " phút", 8)
                    if type(ref.cfg.BreakCallback) == "function" then pcall(ref.cfg.BreakCallback) end
                    task.wait(ref.cfg.BreakMinutes * 60)
                    ref.stats.start = tick()
                    if type(ref.cfg.ResumeCallback) == "function" then pcall(ref.cfg.ResumeCallback) end
                end
            end
        end
    end)
end

function QoS:Enable()
    if self.dead then return end
    self.cfg.Enabled = true
    if not self.ready then
        pcall(function() self:hookNamecall() end)
        pcall(function() self:hookWait() end)
        pcall(function() self:hookIdle() end)
        pcall(function() self:sessionLoop() end)
        self.ready = true
    end
end

function QoS:Disable() self.cfg.Enabled = false end
function QoS:Toggle()
    if self.cfg.Enabled then self:Disable() return false end
    self:Enable() return true
end
function QoS:IsEnabled() return self.cfg.Enabled end
function QoS:GetStats() return self.stats end

function QoS:Sleep(base)
    base = base or 0
    local j = self.cfg.WaitJitter
    if self.cfg.Enabled and j > 0 then
        base = base * (1 - j + math.random() * (2 * j))
    end
    return task.wait(base)
end

function QoS:Rand(a, b)
    if not b then return math.random() * a end
    return a + math.random() * (b - a)
end

function QoS:SafeFire(remote, ...)
    if self.cfg.Enabled and not self:allow(remote) then
        self.stats.limited = self.stats.limited + 1
        return false
    end
    return pcall(function() remote:FireServer(...) end)
end

function QoS:BindToggle(obj, onChange)
    if not obj then return end
    local function apply(state)
        if state then self:Enable() else self:Disable() end
        if type(onChange) == "function" then pcall(onChange, state) end
    end
    if pcall(function() obj:OnChanged(function(s) apply(s) end) end) then
        pcall(function() apply(obj.Value) end)
        return
    end
    if pcall(function()
        obj.Changed:Connect(function(p) if p == "Value" then apply(obj.Value) end end)
    end) then
        pcall(function() apply(obj.Value) end)
        return
    end
    pcall(function()
        if obj:IsA("GuiButton") then
            obj.MouseButton1Click:Connect(function()
                local cur = not (obj:GetAttribute("Enabled") or false)
                obj:SetAttribute("Enabled", cur)
                apply(cur)
            end)
        end
    end)
end

function QoS:Destroy()
    if self.dead then return end
    self.dead = true
    self.cfg.Enabled = false
    if self.hooks.nc then
        local h = self.hooks.nc
        pcall(function()
            ro(h.mt, false)
            h.mt.__namecall = h.old
            ro(h.mt, true)
        end)
        self.hooks.nc = nil
    end
    if self.hooks.wait then
        pcall(function() task.wait = self.hooks.wait.old end)
        self.hooks.wait = nil
    end
    if self.hooks.idle then
        pcall(function() self.hooks.idle:Disconnect() end)
        self.hooks.idle = nil
    end
    self.hooks.session = nil
end

-- ================= Nạp code gốc =================
local function fetchOriginal()
    for _, url in ipairs(CFG.OriginalURLs) do
        local delay = CFG.RetryDelay
        for attempt = 1, CFG.RetryPerURL do
            log(2, "fetch", url, attempt)
            local code = httpGet(url)
            if code and #code >= CFG.MinSize then
                log(3, "fetch OK", #code, "bytes")
                return code, url
            end
            task.wait(delay)
            delay = delay * 2
        end
    end
    return nil, nil
end

local NetBridge = newQoS()
_G.NetBridge = NetBridge

local function loadOriginalOnce()
    local code, src = fetchOriginal()
    if not code then
        log(4, "mạng lỗi, dùng cache")
        code = loadCache()
        if code then src = "cache" end
    end
    if not code then
        log(1, "Không tải được code gốc — kiểm tra URL")
        return false
    end
    if src ~= "cache" then saveCache(code) end

    local fn, err = (loadstring or load)(code, "original")
    if not fn then
        log(1, "compile error: " .. tostring(err))
        return false
    end
    local ok, rerr = pcall(fn)
    if not ok then
        log(1, "runtime error: " .. tostring(rerr))
        return false
    end
    log(3, "đã chạy code gốc từ", src)
    return true
end

local function hasUI()
    local ref = _G[CFG.UIStatusKey] or _G.VzNamUI
    if ref and typeof(ref) == "Instance" and ref.Parent then return true end
    local pg = LocalPlayer:FindFirstChild("PlayerGui")
    if not pg then return false end
    for _, g in ipairs(pg:GetChildren()) do
        if g:IsA("ScreenGui")
           and (g:GetAttribute("CoreUI") or g.Name:lower():find(CFG.UIKey, 1, true)) then
            return true
        end
    end
    return false
end

local function waitUI(timeout)
    local t0 = tick()
    while tick() - t0 < timeout do
        if hasUI() then return true end
        task.wait(0.2)
    end
    return false
end

_G.CoreUnload = function()
    pcall(function() NetBridge:Destroy() end)
    _G.NetBridge = nil
    _G.NetLoaderActive = nil
end

-- ================= Chạy =================
task.spawn(function()
    task.wait(1)

    log(2, "bắt đầu nạp code gốc")

    local ok = loadOriginalOnce()
    if not ok then
        for i = 1, 2 do
            task.wait(5)
            if loadOriginalOnce() then
                ok = true
                break
            end
        end
        if not ok then
            log(1, "không nạp được code gốc sau 3 lần thử")
            return
        end
    end

    if not waitUI(CFG.UITimeout) then
        log(4, "không detect được UI — giữ NetBridge, không monitor")
        return
    end

    log(3, "UI OK, bắt đầu monitor")
    local miss = 0
    while task.wait(CFG.MonitorInterval) do
        if hasUI() then
            miss = 0
        else
            miss = miss + 1
            if miss >= 3 then
                log(2, "UI đã bị xoá, dọn hook")
                _G.CoreUnload()
                break
            end
        end
    end
end)
