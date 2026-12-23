-------------------------------------------------------------------------------
--  Dispel Watch: cure buttons on EllesmereUI party/raid frames, and Test Mode
--  Per unit and curable type, one engine aura container matching that type:
--    - an aura group, which makes the engine size the container to the shown
--      aura (1x1 when none). Our secure spell button is pinned inside it, so
--      it only has area while the unit has a debuff of that type.
--    - an aura slot, a single engine frame shown only while such a debuff is
--      up. The visible parts (fill, icon, border, glow) live on it, so nothing
--      draws or animates while idle, even borders drawn outside the button.
--  Everything here runs out of combat; restyles retry when auras unlock.
-------------------------------------------------------------------------------
local _, ns = ...

local B, Style, Test = {}, {}, {}
ns.Buttons, ns.Style, ns.Test = B, Style, Test

local GROUP, SLOT = "DW", "DWV"
local PER_PASS = 6        -- entries created per frame (each group builds an engine frame batch)
local LEVEL_ABOVE = 30    -- above EUI's own frame parts

-------------------------------------------------------------------------------
--  Pixel grid: one physical pixel in a frame's own units
-------------------------------------------------------------------------------
function ns.Pixel(f)
    local _, h = GetPhysicalScreenSize()
    if not h or h <= 0 then return 1 end
    return 768 / h / (f or UIParent):GetEffectiveScale()
end

function ns.Snap(v, px)
    if v == 0 then return 0 end
    local n = math.floor(math.abs(v) / px + 0.5)
    if n == 0 then n = 1 end
    return (v < 0 and -n or n) * px
end

-------------------------------------------------------------------------------
--  Look, shared by the real buttons, Test Mode and the options preview
-------------------------------------------------------------------------------
function ns.BorderColor()
    local db = ns.db.buttons
    local c = db.borderColor
    if c then return c.r, c.g, c.b, c.a or 1 end
    local d = EllesmereUI.GetBorderStyleSelectDefaults and EllesmereUI.GetBorderStyleSelectDefaults(db.borderStyle)
    if d then return d.r, d.g, d.b, 1 end
    return 0, 0, 0, 1
end

function Style.Build(f)
    f.dwFill = f:CreateTexture(nil, "BACKGROUND")
    f.dwFill:SetAllPoints()
    f.dwIcon = f:CreateTexture(nil, "ARTWORK")
    f.dwBorder = CreateFrame("Frame", nil, f)
    f.dwBorder:SetAllPoints()
    f.dwBorder:EnableMouse(false)
    f.dwGlow = CreateFrame("Frame", nil, f)
    f.dwGlow:SetAllPoints()
    f.dwGlow:EnableMouse(false)
end

-- px: one physical pixel in f's units; size: the button's snapped size there
local function ApplyLook(f, t, px, size)
    local db = ns.db.buttons
    local c = db.colors[t] or ns.DefaultColor(t)
    f.dwFill:SetColorTexture(c.r, c.g, c.b, 1)
    local inset = ns.Snap(math.max(2 * px, size * 0.18), px)
    f.dwIcon:ClearAllPoints()
    f.dwIcon:SetPoint("TOPLEFT", inset, -inset)
    f.dwIcon:SetPoint("BOTTOMRIGHT", -inset, inset)
    f.dwIcon:SetAtlas(ns.TypeAtlas(t))
    f.dwIcon:SetShown(db.showIcon)

    local lvl = f:GetFrameLevel()
    f.dwBorder:SetFrameLevel(lvl + 2)
    if EllesmereUI.ApplyBorderStyle then
        local r, g, b, a = ns.BorderColor()
        local step, tex = db.borderSize, db.borderStyle
        local edge = step > 0 and EllesmereUI.BorderPx and EllesmereUI.BorderPx(db.borderSizePx, step, tex) or nil
        EllesmereUI.ApplyBorderStyle(f.dwBorder, step, r, g, b, step > 0 and a or 0, tex,
            nil, nil, nil, nil, nil, step, nil, edge)
    end

    local G = EllesmereUI.Glows
    f.dwGlow:SetFrameLevel(lvl + 4)
    local idx = tonumber(db.glow) or 0
    local sig = idx .. ":" .. size .. ":" .. c.r .. c.g .. c.b
    if f.dwGlowSig ~= sig and G then
        f.dwGlowSig = sig
        if idx > 0 and G.StartEngineGlow then
            G.StartEngineGlow(f.dwGlow, idx, size, c.r, c.g, c.b)
            f.dwGlow:SetAlpha(1)
        elseif G.StopGlow then
            G.StopGlow(f.dwGlow)
        end
    end
end

-- False when the frame refused the restyle (auras locked); it retries later.
function Style.Apply(f, t, px, size)
    local ok = pcall(ApplyLook, f, t, px, size)
    if not ok then f.dwGlowSig = nil end
    return ok
end

-- Frame levels: higher-priority types sit on top.
local function Level(frame, i)
    return frame:GetFrameLevel() + LEVEL_ABOVE + (#ns.ORDER - i) * 4
end

-------------------------------------------------------------------------------
--  Real buttons
-------------------------------------------------------------------------------
local pool = {}       -- [unit] = { [type] = { c, b, v, t, elem } }
local broken          -- error text once creation failed; the feature stays off
B.stale = false       -- a restyle was refused; Core retries when auras unlock

local function Fail(err)
    broken = tostring(err)
    print("|cffe0a060Malice's Tweak Suite|r: Dispel Watch cure buttons are unavailable this session (" .. broken .. ").")
end

local function CreateEntry(unit, t, parent)
    if not C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer") then
        C_AddOns.LoadAddOn("Blizzard_AuraContainer")
    end
    local px = ns.Pixel(UIParent)
    local size = ns.Snap(ns.db.buttons.size, px)
    local elem = size + 2 * px
    local c = CreateFrame("AuraContainer", nil, parent, "CustomAuraContainerTemplate")
    c:SetSize(1, 1)
    c:SetPoint("CENTER")
    local ok, err = pcall(c.AddAuraGroup, c, GROUP, "HARMFUL", {
        maxFrameCount = 1,
        sortMethod = 0,
        sortDirection = 0,
        candidateFilters = ns.Candidates(t),
        layout = { elementWidth = elem, elementHeight = elem },
        initializeFrame = function(f) f:EnableMouse(false) end,
    })
    if not ok then c:Hide() Fail(err) return nil end

    -- Visible parts: built inside the slot's creation window, where every call is allowed.
    local v
    ok, err = pcall(c.AddAuraSlot, c, SLOT, "HARMFUL", {
        sortMethod = 0,
        sortDirection = 0,
        candidateFilters = ns.Candidates(t),
        initializeFrame = function(s)
            s:EnableMouse(false)
            s:ClearAllPoints()
            s:SetPoint("TOPLEFT", c, "TOPLEFT", px, -px)
            s:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -px, px)
            v = CreateFrame("Frame", nil, s)
            v:SetAllPoints(s)
            v:EnableMouse(false)
            Style.Build(v)
            Style.Apply(v, t, px, size)
        end,
    })
    if not (ok and v) then c:Hide() Fail(err or "no slot frame") return nil end
    c:SetUnit(unit)

    local okB, b = pcall(CreateFrame, "Button", nil, parent,
        "SecureActionButtonTemplate, DisableUntrustedLayoutScriptsTemplate")
    if not okB then c:Hide() Fail(b) return nil end
    b:RegisterForClicks("AnyUp")
    b:SetAttribute("useOnKeyDown", false)
    b:SetAttribute("type", "spell")
    b:SetAttribute("unit", unit)
    b:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    return { c = c, b = b, v = v, t = t, elem = elem }
end

local function Park(e)
    pcall(e.c.SetEnabled, e.c, false)
    e.c:Hide()
    e.b:Hide()
end

local function Place(e, frame, i, spell, cfg)
    local db = ns.db.buttons
    local c, b = e.c, e.b
    local px = ns.Pixel(c)
    local size = ns.Snap(cfg.size, px)
    local elem = size + 2 * px
    if e.elem ~= elem then
        pcall(c.SetAuraGroupLayout, c, GROUP, { elementWidth = elem, elementHeight = elem })
        e.elem = elem
    end
    c:ClearAllPoints()
    c:SetPoint(cfg.point, frame, cfg.point, ns.Snap(cfg.x, px), ns.Snap(cfg.y, px))
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", c, "TOPLEFT", px, -px)
    b:SetPoint("BOTTOMRIGHT", c, "BOTTOMRIGHT", -px, px)
    local strata, lvl = frame:GetFrameStrata(), Level(frame, i)
    c:SetFrameStrata(strata)
    c:SetFrameLevel(lvl)
    b:SetFrameStrata(strata)
    b:SetFrameLevel(lvl + 3)
    b:SetAttribute("spell", spell)
    pcall(e.v.SetAlpha, e.v, db.alpha)
    if not Style.Apply(e.v, e.t, px, size) then B.stale = true end
    c:Show()
    pcall(c.SetEnabled, c, true)
    b:Show()
end

-- EUI unit frames that can carry buttons. Friendly-only ones hide while the unit is hostile.
local UNIT_FRAMES = {
    { key = "player", unit = "player", global = "EllesmereUIUnitFrames_Player" },
    { key = "focus", unit = "focus", global = "EllesmereUIUnitFrames_Focus", friendly = true },
}
ns.UNIT_FRAMES = UNIT_FRAMES

-- Unit frame buttons live under a holder parented to EUI's frame, so they hide
-- and fade with it; a friendly-only holder also follows a secure visibility rule.
local holders = {}
local function Holder(uf, frame)
    local h = holders[uf.key]
    if not h then
        h = CreateFrame("Frame", nil, frame, uf.friendly and "SecureHandlerStateTemplate" or nil)
        if uf.friendly then
            RegisterStateDriver(h, "visibility", "[@" .. uf.unit .. ",help] show; hide")
        end
        holders[uf.key] = h
    elseif h:GetParent() ~= frame then
        h:SetParent(frame)
    end
    h:SetAllPoints(frame)
    return h
end

-- key -> { unit, frame, cfg, parent } for every frame that should carry buttons
local function Targets()
    local out = {}
    local db = ns.db.buttons
    if db.enabled and EllesmereUI.GetUnitFrame then
        for _, unit in ipairs(ns.GroupUnits()) do
            local f = EllesmereUI.GetUnitFrame(unit)
            if f then out[unit] = { unit = unit, frame = f, cfg = db, parent = UIParent } end
        end
    end
    for _, uf in ipairs(UNIT_FRAMES) do
        local cfg = ns.db.unitFrames[uf.key]
        local f = _G[uf.global]
        if cfg and cfg.enabled and f and f.GetObjectType then
            out["uf:" .. uf.key] = { unit = uf.unit, frame = f, cfg = cfg, uf = uf }
        end
    end
    return out
end
B.Targets = Targets

function B.Layout()
    if InCombatLockdown() then ns.RequestUpdate() return end
    B.stale = false
    local db = ns.db.buttons
    local cures = ns.Cures()
    local want = not broken and Targets() or {}

    for key, set in pairs(pool) do
        for t, e in pairs(set) do
            if not (want[key] and cures[t]) then Park(e) end
        end
    end

    local created, more = 0, false
    for key, tg in pairs(want) do
        local parent = tg.parent or Holder(tg.uf, tg.frame)
        local set = pool[key]
        if not set then set = {}; pool[key] = set end
        for i, t in ipairs(ns.ORDER) do
            local spell = cures[t]
            if spell and not broken then
                local e = set[t]
                if not e then
                    if created < PER_PASS then
                        e = CreateEntry(tg.unit, t, parent)
                        set[t] = e
                        created = created + 1
                    else
                        more = true
                    end
                end
                if e then Place(e, tg.frame, i, spell, tg.cfg) end
            end
        end
    end
    if more then C_Timer.After(0, B.Layout) end
end

function B.UpdateFilters()
    local ex = ns.ExcludeSet()
    for _, set in pairs(pool) do
        for t, e in pairs(set) do
            local cf = { includeDispelTypes = { [t] = true }, excludeSpellIDs = ex }
            pcall(e.c.SetAuraGroupCandidateFilters, e.c, GROUP, cf)
            pcall(e.c.SetAuraSlotCandidateFilters, e.c, SLOT, cf)
        end
    end
end

function B.Broken() return broken end

-------------------------------------------------------------------------------
--  Test Mode: plain (non-clickable) lookalikes on every visible group frame,
--  cycling through the types this character can cure. Not saved.
-------------------------------------------------------------------------------
local fakes = {}   -- [unit] = frame

local function TestTypes()
    local list = {}
    local cures = ns.Cures()
    for _, t in ipairs(ns.ORDER) do
        if cures[t] then list[#list + 1] = t end
    end
    if #list == 0 then list = ns.ORDER end
    return list
end
Test.Types = TestTypes

-- Returns how many frames got a sample button.
function Test.Update()
    local db = ns.db.buttons
    if not ns.testMode then
        for _, f in pairs(fakes) do f:Hide() end
        return 0
    end
    local types = TestTypes()
    local targets = Targets()
    local i = 0
    for key, tg in pairs(targets) do
        local parent = tg.parent or tg.frame
        local f = fakes[key]
        if not f then
            f = CreateFrame("Frame", nil, parent)
            Style.Build(f)
            fakes[key] = f
        elseif f:GetParent() ~= parent then
            f:SetParent(parent)
        end
        i = i + 1
        local cfg, frame = tg.cfg, tg.frame
        local px = ns.Pixel(f)
        local size = ns.Snap(cfg.size, px)
        local t = types[(i - 1) % #types + 1]
        f:ClearAllPoints()
        f:SetSize(size, size)
        f:SetPoint(cfg.point, frame, cfg.point, ns.Snap(cfg.x, px), ns.Snap(cfg.y, px))
        f:SetFrameStrata(frame:GetFrameStrata())
        f:SetFrameLevel(Level(frame, 1) + 8)
        f:Show()
        Style.Apply(f, t, px, size)
        f:SetAlpha(db.alpha)
    end
    for key, f in pairs(fakes) do
        if not targets[key] then f:Hide() end
    end
    return i
end

function Test.Stop()
    if ns.testMode then
        ns.testMode = nil
        Test.Update()
    end
end
