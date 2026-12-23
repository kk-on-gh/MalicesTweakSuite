-------------------------------------------------------------------------------
--  Dispel Watch: core
--  Settings, cure spells per class, group units, events, and the out-of-combat
--  update queue. Off by default: with both features off nothing is registered
--  and no frames exist.
-------------------------------------------------------------------------------
local ADDON, ns = ...

ns.ORDER = { "Magic", "Curse", "Disease", "Poison" }   -- also draw priority, top first
ns.TYPE_LABEL = { Magic = "Magic", Curse = "Curse", Disease = "Disease", Poison = "Poison" }

function ns.TypeAtlas(t) return "RaidFrame-Icon-Debuff" .. t end

-- type -> candidate spell IDs, best first (vanilla spells on Forever)
local CURES = {
    PRIEST  = { Magic = { 527, 988 }, Disease = { 552, 528 } },
    PALADIN = { Magic = { 4987 }, Poison = { 4987, 1152 }, Disease = { 4987, 1152 } },
    DRUID   = { Curse = { 2782 }, Poison = { 2893, 8946 } },
    SHAMAN  = { Poison = { 526 }, Disease = { 2870 } },
    MAGE    = { Curse = { 475 } },
    WARLOCK = { Magic = { 19505, 19731, 19734, 19736 } },  -- Felhunter's Devour Magic
}
local PET_CURES = { WARLOCK = true }

local DEFAULTS = {
    buttons = {
        enabled = false, size = 18, point = "RIGHT", x = -2, y = 0, alpha = 1, showIcon = true,
        -- EUI border: style key, legacy step, optional exact size ("px|step|style"); color nil = the style's own
        borderStyle = "pixels", borderSize = 1,
        glow = "0",   -- EllesmereUI.Glows style index as a string, "0" = none
        colors = {
            Magic   = { r = 0.349, g = 0.475, b = 1.0 },
            Curse   = { r = 0.636, g = 0.0,   b = 0.64 },
            Disease = { r = 0.671, g = 0.384, b = 0.098 },
            Poison  = { r = 0.0,   g = 0.706, b = 0.286 },
        },
    },
    unitFrames = {
        player = { enabled = false, point = "RIGHT", size = 22, x = -4, y = 0 },
        focus  = { enabled = false, point = "RIGHT", size = 22, x = -4, y = 0 },
    },
    sound = { enabled = false, key = "decursive" },
    learn = true,
    debuffs = {},   -- [spellID] = { t = type, ignore = true|nil, src = "learned"|"decursive" }
}

local function Fill(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            if type(dst[k]) ~= "table" then dst[k] = {} end
            Fill(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

function ns.Secret(v) return issecretvalue and issecretvalue(v) end

function ns.DefaultColor(t)
    local c = DEFAULTS.buttons.colors[t]
    return { r = c.r, g = c.g, b = c.b }
end

-------------------------------------------------------------------------------
--  Cure spells
-------------------------------------------------------------------------------
local _, playerClass = UnitClass("player")
local curesCache

local function Known(id, pet)
    local banks = Enum.SpellBookSpellBank
    if pet then
        return banks and C_SpellBook.IsSpellInSpellBook
            and C_SpellBook.IsSpellInSpellBook(id, banks.Pet, true) or false
    end
    if IsPlayerSpell and IsPlayerSpell(id) then return true end
    return banks and C_SpellBook.IsSpellInSpellBook
        and C_SpellBook.IsSpellInSpellBook(id, banks.Player, true) or false
end

-- type -> spell name for the types this character can cure right now
function ns.Cures()
    if curesCache then return curesCache end
    local out = {}
    for t, ids in pairs(CURES[playerClass] or {}) do
        for _, id in ipairs(ids) do
            if Known(id, PET_CURES[playerClass]) then
                local name = C_Spell.GetSpellName(id)
                if name then out[t] = name end
                break
            end
        end
    end
    curesCache = out
    return out
end

function ns.ClassCanCure() return CURES[playerClass] ~= nil end

-------------------------------------------------------------------------------
--  Debuff list helpers
-------------------------------------------------------------------------------
-- The engine can only skip spells it never treats as secret.
function ns.CanHideButton(id)
    if not (C_Secrets and C_Secrets.GetSpellAuraSecrecy and Enum.SecrecyLevel) then return false end
    local ok, level = pcall(C_Secrets.GetSpellAuraSecrecy, id)
    return ok and level == Enum.SecrecyLevel.NeverSecret
end

local excludeSet, excludeDirty = {}, true
function ns.ExcludeSet()
    if excludeDirty then
        excludeDirty = false
        wipe(excludeSet)
        for id, d in pairs(ns.db.debuffs) do
            if d.ignore and ns.CanHideButton(id) then excludeSet[id] = true end
        end
    end
    return excludeSet
end

function ns.Candidates(t)
    return { includeDispelTypes = { [t] = true }, excludeSpellIDs = ns.ExcludeSet() }
end

function ns.DebuffCount()
    local n = 0
    for _ in pairs(ns.db.debuffs) do n = n + 1 end
    return n
end

-------------------------------------------------------------------------------
--  Group units
-------------------------------------------------------------------------------
local units = {}
function ns.GroupUnits()
    wipe(units)
    if IsInRaid() then
        for i = 1, GetNumGroupMembers() do units[#units + 1] = "raid" .. i end
    else
        units[1] = "player"
        for i = 1, GetNumSubgroupMembers() do units[#units + 1] = "party" .. i end
    end
    return units
end

-------------------------------------------------------------------------------
--  Update queue: buttons and sound registrations change out of combat only
-------------------------------------------------------------------------------
local events = CreateFrame("Frame")
local pending, timer = false, nil

local function Defer()
    pending = true
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
end

local function RunUpdate()
    timer = nil
    if InCombatLockdown() then Defer() return end
    pending = false
    ns.Buttons.Layout()
    ns.Sound.Rebuild()
    ns.Test.Update()
    if not ns.Active() then events:UnregisterAllEvents() end
end

-- Coalesces bursts; delay lets EUI's headers reassign units after roster events.
function ns.RequestUpdate(delay)
    if InCombatLockdown() then Defer() return end
    if timer then timer:Cancel() end
    timer = C_Timer.NewTimer(delay or 0, RunUpdate)
end

function ns.AnyButtons()
    local uf = ns.db.unitFrames
    return ns.db.buttons.enabled or uf.player.enabled or uf.focus.enabled
end

function ns.Active()
    return ns.db and (ns.AnyButtons() or ns.db.sound.enabled) or false
end

events:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then
        if pending then ns.RequestUpdate(0) end
        ns.Learn.ScanGroup()
    elseif event == "SPELLS_CHANGED" then
        local before = curesCache
        curesCache = nil
        local now = ns.Cures()
        local same = before ~= nil
        if same then
            for _, t in ipairs(ns.ORDER) do
                if before[t] ~= now[t] then same = false break end
            end
        end
        if not same then
            ns.RequestUpdate(0)
            ns.Preview.Update()
        end
    elseif event == "ADDON_RESTRICTION_STATE_CHANGED" then
        if ns.Buttons.stale or ns.Sound.failed > 0 then ns.RequestUpdate(0.2) end
    elseif event == "GROUP_ROSTER_UPDATE" then
        ns.Sound.resetAll = true
        ns.RequestUpdate(0.5)
    elseif event == "PLAYER_ENTERING_WORLD" then
        curesCache = nil
        ns.Sound.resetAll = true
        ns.RequestUpdate(1)
    end
end)

-- Settings changed: start, stop or restyle everything.
function ns.Refresh()
    if not ns.db then return end
    if ns.Active() then
        events:RegisterEvent("PLAYER_REGEN_ENABLED")
        events:RegisterEvent("SPELLS_CHANGED")
        events:RegisterEvent("GROUP_ROSTER_UPDATE")
        events:RegisterEvent("PLAYER_ENTERING_WORLD")
        events:RegisterEvent("ADDON_RESTRICTION_STATE_CHANGED")
    else
        events:UnregisterAllEvents()
        if pending then events:RegisterEvent("PLAYER_REGEN_ENABLED") end
    end
    ns.Learn.SetActive(ns.Active() and ns.db.learn)
    ns.RequestUpdate(0)
    ns.Preview.Update()
end

-- Debuff list changed (learned, imported, ignored, cleared).
function ns.DebuffsChanged()
    excludeDirty = true
    ns.Buttons.UpdateFilters()
    ns.RequestUpdate(0)
end

-- Footer Reset: settings only, the debuff list has its own Clear.
function ns.ResetSettings()
    ns.testMode = nil
    wipe(ns.db.buttons)
    wipe(ns.db.sound)
    for _, cfg in pairs(ns.db.unitFrames) do wipe(cfg) end
    ns.db.learn = nil
    Fill(ns.db, DEFAULTS)
    ns.Refresh()
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("ADDON_LOADED")
boot:SetScript("OnEvent", function(self, _, name)
    if name ~= ADDON then return end
    self:UnregisterAllEvents()
    DispelWatchDB = DispelWatchDB or {}
    Fill(DispelWatchDB, DEFAULTS)
    ns.db = DispelWatchDB
    ns.RegisterOptions()
    ns.Refresh()
end)

local function Status()
    local function P(...) print("|cff3fc7ebDispel Watch:|r", ...) end
    local S = ns.Sound
    local cures = {}
    for t, name in pairs(ns.Cures()) do cures[#cures + 1] = t .. "=" .. name end
    P("sound", ns.db.sound.enabled and "on" or "off", "key", tostring(ns.db.sound.key),
        "file", tostring(ns.db.sound.enabled and S.Path(ns.db.sound.key)))
    P("cures", #cures > 0 and table.concat(cures, ", ") or "none")
    P("units", table.concat(ns.GroupUnits(), " "))
    P("known debuffs", ns.DebuffCount(), "watched", S.watched, "registered", S.Count(),
        "failed", S.failed, S.lastError and ("(" .. S.lastError .. ")") or "")
    local r = {}
    if Enum.AddOnRestrictionType and C_RestrictedActions and C_RestrictedActions.IsAddOnRestrictionActive then
        for name, v in pairs(Enum.AddOnRestrictionType) do
            if C_RestrictedActions.IsAddOnRestrictionActive(v) then r[#r + 1] = name end
        end
    end
    P("in combat", tostring(InCombatLockdown()), "auras secret",
        tostring(C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret()),
        "restrictions", #r > 0 and table.concat(r, ", ") or "none")
end

SLASH_DISPELWATCH1 = "/dispelwatch"
SlashCmdList.DISPELWATCH = function(msg)
    msg = strtrim(msg or ""):lower()
    if msg == "status" then Status()
    elseif msg == "resync" then
        ns.Sound.resetAll = true
        ns.RequestUpdate(0)
        print("|cff3fc7ebDispel Watch:|r re-registering sounds")
    else MalicesTweakSuite.Open("DispelWatch") end
end
