-- ============================================================
-- OUTER LOADER FULL (FIXED - NO LOG PANEL)
-- ============================================================

local Players    = game:GetService("Players")
local LP         = Players.LocalPlayer
local StarterGui = game:GetService("StarterGui")

-- Reset sạch lần chạy trước
pcall(function()
    if type(_G.NetBridge) == "table" and _G.NetBridge.Destroy then
        _G.NetBridge:Destroy()
    end
end)
_G.NetBridge = nil
_G.NetLoaderActive = true

local CFG = {
    OriginalURLs = {
        "https://gist.githubusercontent.com/namkhon133-dev/0c6bc4c725bc7aa25ad5a1b344543ea1/raw/3b1d9ee19176443d02e2b8297597164b11ac7052/core.lua",
        "https://gist.githubusercontent.com/namkhon133-dev/0c6bc4c725bc7aa25ad5a1b344543ea1/raw/core.lua",
    },
    RetryPerURL   = 2,
    RetryDelay    = 2,
    MinSize       = 50,
    CacheFile     = "orig_cache.lua",
    CacheEnable   = true,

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

    UIKey       = "vznam",
    UIStatusKey = "_CoreUI",
}

-- ================= NOTIFY =================
local function notify(t, x, d)
    pcall(function()
        StarterGui:SetCore("SendNotification", {
            Title = tostring(t),
            Text = tostring(x),
            Duration = d or 8,
        })
    end)
end

local function log(lv, ...)
    local parts = {}
    for i = 1, select("#", ...) do
        parts[i] = tostring(select(i, ...))
    end
    local msg = table.concat(parts, " ")
    pcall(warn, "[Outer]", msg)
    if lv == 1 or lv == 3 then
        notify("Outer", msg, 5)
    end
end

log(2, "OUTER START")

-- ================= HTTP =================
local function looksLikeErrorPage(s)
    if type(s) ~= "string" or #s < 10 then return true end
    local head = s:sub(1, 400):lower()
    if head:find("<!doctype", 1, true) then return true end
    if head:find("<html", 1, true) then return true end
    if head:find("404: not found", 1, true) then return true end
    return false
end

local function httpGet(url)
    if type(request) == "function" then
        local ok, res = pcall(function()
            return request({ Url = url, Method = "GET" })
        end)
        if ok and type(res) == "table" then
            local body = res.Body or res.body
            local status = res.StatusCode or res.Status or res.status
            if type(body) == "string" and #body > 50 then
                if (status == nil) or (status >= 200 and status < 300) then
                    if not looksLikeErrorPage(body) then
                        return body, "request"
                    end
                else
                    log(4, "request status " .. tostring(status))
                end
            end
        end
    end

    if type(http_request) == "function" then
        local ok, res = pcall(function()
            return http_request({ Url = url, Method = "GET" })
        end)
        if ok and type(res) == "table" then
            local body = res.Body or res.body
            if type(body) == "string" and #body > 50 and not looksLikeErrorPage(body) then
                return body, "http_request"
            end
        end
    end

    if type(game.HttpGet) == "function" then
        local ok, r = pcall(function() return game:HttpGet(url) end)
        if ok and type(r) == "string" and #r > 50 and not looksLikeErrorPage(r) then
            return r, "HttpGet"
        end
    end

    return nil, nil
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

local function newQoS(noHook)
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
    self.VU      = game:GetService("VirtualUser")
    if not noHook and self.cfg.Enabled then
        self:Enable()
    end
    return self
end

-- Dùng trực tiếp instance remote làm key, tránh trùng tên
function QoS:allow(remote)
    if not self.cfg.LimitFire then return true end
    local now = tick()
    local b = self.buckets[remote]
    if not b then
        b = { tokens = self.cfg.Burst, last = now }
        self.buckets[remote] = b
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
    if self.hooks.nc then return true end
    local ref = self

    if type(hookmetamethod) == "function"
    and type(newcclosure) == "function"
    and type(getnamecallmethod) == "function" then
        local oldHMM
        local ok = pcall(function()
            oldHMM = hookmetamethod(game, "__namecall", newcclosure(function(selfObj, ...)
                if ref.cfg.Enabled then
                    local m = getnamecallmethod()
                    if m == "Kick" and ref.cfg.BlockKick then
                        ref.stats.blocked = ref.stats.blocked + 1
                        return nil
                    end
                    if m == "FireServer" then
                        ref.stats.fired = ref.stats.fired + 1
                        if not ref:allow(selfObj) then
                            ref.stats.limited = ref.stats.limited + 1
                            return nil
                        end
                    end
                    if m == "InvokeServer" and ref.cfg.LimitInvoke then
                        if not ref:allow(selfObj) then
                            ref.stats.limited = ref.stats.limited + 1
                            return nil
                        end
                    end
                end
                return oldHMM(selfObj, ...)
            end))
        end)
        if ok and oldHMM then
            self.hooks.nc = { mode = "hmm", old = oldHMM }
            return true
        end
    end

    local mt = grm(game)
    if not mt or not mt.__namecall then return false end
    local old = mt.__namecall
    local installOk = false

    pcall(function()
        ro(mt, false)
        local ok1 = pcall(function()
            mt.__namecall = nc(function(selfObj, ...)
                if ref.cfg.Enabled then
                    local m = gnm()
                    if m == "Kick" and ref.cfg.BlockKick then
                        ref.stats.blocked = ref.stats.blocked + 1
                        return nil
                    end
                    if m == "FireServer" then
                        ref.stats.fired = ref.stats.fired + 1
                        if not ref:allow(selfObj) then
                            ref.stats.limited = ref.stats.limited + 1
                            return nil
                        end
                    end
                    if m == "InvokeServer" and ref.cfg.LimitInvoke then
                        if not ref:allow(selfObj) then
                            ref.stats.limited = ref.stats.limited + 1
                            return nil
                        end
                    end
                end
                return old(selfObj, ...)
            end)
        end)
        if ok1 then installOk = true end
        pcall(function() ro(mt, true) end) -- luôn cố khóa lại metatable
    end)

    if installOk then
        self.hooks.nc = { mode = "raw", mt = mt, old = old }
        return true
    end
    return false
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
    if ok then self.hooks.wait = { old = old } end
end

function QoS:hookIdle()
    if self.hooks.idle then return end
    self.hooks.idle = LP.Idled:Connect(function()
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
                    notify("Thong bao", "Tam nghi " .. ref.cfg.BreakMinutes .. " phut", 8)
                    if type(ref.cfg.BreakCallback) == "function" then pcall(ref.cfg.BreakCallback) end
                    task.wait(ref.cfg.BreakMinutes * 60)
                    ref.stats.start = tick()
                    if type(ref.cfg.ResumeCallback) == "function" then pcall(ref.cfg.ResumeCallback) end
                end
            end
        end
    end)
end

-- Cài hooks mà không động vào trạng thái Enabled
function QoS:InstallHooks()
    if self.dead or self.ready then return end
    local okNC = false
    pcall(function() okNC = self:hookNamecall() end)
    pcall(function() self:hookWait() end)
    pcall(function() self:hookIdle() end)
    pcall(function() self:sessionLoop() end)
    self.ready = true
    if okNC then
        log(3, "QoS hooks da bat")
    else
        log(4, "QoS hook namecall khong ho tro (van chay SafeFire/Toggle)")
    end
end

function QoS:Enable()
    if self.dead then return end
    self.cfg.Enabled = true
    self:InstallHooks()
end

function QoS:Disable()
    self.cfg.Enabled = false
end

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
    self.stats.fired = self.stats.fired + 1
    return pcall(remote.FireServer, remote, ...)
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
            if h.mode == "raw" and h.mt then
                ro(h.mt, false)
                h.mt.__namecall = h.old
                ro(h.mt, true)
            end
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

-- Tạo NetBridge trước để core bind được, chưa hook vội
local NetBridge = newQoS(true)
_G.NetBridge = NetBridge
log(2, "NetBridge da tao")

-- ================= TẢI VÀ CHẠY CORE =================
local function fetchOriginal()
    for _, url in ipairs(CFG.OriginalURLs) do
        local delay = CFG.RetryDelay
        for attempt = 1, CFG.RetryPerURL do
            log(2, "fetch lan " .. attempt .. " ..." .. url:sub(-35))
            local code, via = httpGet(url)
            if code and #code >= CFG.MinSize then
                log(3, "tai OK " .. #code .. " bytes (" .. tostring(via) .. ")")
                return code, url
            end
            task.wait(delay)
            delay = delay * 2
        end
    end
    return nil, nil
end

local function loadOriginalOnce()
    local code, src = fetchOriginal()
    if not code then
        log(4, "mang loi, dung cache")
        code = loadCache()
        if code then src = "cache" end
    end
    if not code then
        log(1, "Khong tai duoc core.lua")
        return false
    end
    if src ~= "cache" then saveCache(code) end

    local fn, err = loadstring(code, "core.lua")
    if not fn then
        log(1, "loadstring loi: " .. tostring(err))
        return false
    end
    log(2, "loadstring OK, dang chay core...")
    local ok, rerr = pcall(fn)
    if not ok then
        log(1, "core runtime loi: " .. tostring(rerr))
        return false
    end
    log(3, "CORE.LUA CHAY THANH CONG")
    return true
end

_G.CoreUnload = function()
    pcall(function() NetBridge:Destroy() end)
    _G.NetBridge = nil
    _G.NetLoaderActive = nil
end

-- ================= MAIN =================
task.spawn(function()
    task.wait(0.5)
    log(2, "bat dau nap core.lua")

    local ok = loadOriginalOnce()
    if not ok then
        task.wait(3)
        ok = loadOriginalOnce()
    end
    if not ok then
        log(1, "THAT BAI: khong nap duoc core.lua")
        return
    end

    notify("Outer Loader", "Core da chay! Bam logo goc duoi trai hoac Ctrl de mo UI", 10)

    task.wait(0.5)
    -- Chỉ cài hooks, không ép cfg.Enabled = true để tránh ghi đè trạng thái nút OFF
    if not NetBridge.dead then
        pcall(function() NetBridge:InstallHooks() end)
    end
end)
