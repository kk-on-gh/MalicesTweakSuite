-------------------------------------------------------------------------------
--  Dispel Watch: known debuffs list
--  Learning: whenever auras are readable (out of combat), a Magic, Curse,
--  Disease or Poison debuff seen on a group member is added to the list.
--  Runs only while a feature is on and learning is on.
--  Import: copies the debuffs Decursive has learned (DecursiveDB, GPL v3).
-------------------------------------------------------------------------------
local _, ns = ...

local L = {}
ns.Learn = L

local TYPES = { Magic = true, Curse = true, Disease = true, Poison = true }
local DECURSIVE_TYPES = { [1] = "Magic", [4] = "Curse", [8] = "Poison", [16] = "Disease" }

local active = false
local added = false

local function Readable()
    if InCombatLockdown() then return false end
    if C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() then return false end
    return true
end

local function Note(a)
    if not a or ns.Secret(a) then return end
    local id, t = a.spellId, a.dispelName
    if not id or ns.Secret(id) or ns.Secret(t) or not TYPES[t] then return end
    if ns.db.debuffs[id] then return end
    ns.db.debuffs[id] = { t = t, src = "learned" }
    added = true
end

local function ScanUnit(unit)
    for i = 1, 40 do
        local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HARMFUL")
        if not ok or not a then break end
        Note(a)
    end
end

local function Flush()
    if added then
        added = false
        ns.DebuffsChanged()
    end
end

local function OnAura(unit, info)
    if not Readable() then return end
    if info and not ns.Secret(info) and not info.isFullUpdate then
        local list = info.addedAuras
        if not list or ns.Secret(list) then return end
        for i = 1, #list do
            local a = list[i]
            if a and not ns.Secret(a) and a.isHarmful then Note(a) end
        end
    else
        ScanUnit(unit)
    end
    Flush()
end

-- UNIT_AURA for the 45 group tokens, two per frame (RegisterUnitEvent's limit)
local trackers = {}
local function Trackers()
    if #trackers > 0 then return trackers end
    local tokens = { "player" }
    for i = 1, 4 do tokens[#tokens + 1] = "party" .. i end
    for i = 1, 40 do tokens[#tokens + 1] = "raid" .. i end
    for i = 1, #tokens, 2 do
        local f = CreateFrame("Frame")
        f.u1, f.u2 = tokens[i], tokens[i + 1]
        f:SetScript("OnEvent", function(_, _, unit, info) OnAura(unit, info) end)
        trackers[#trackers + 1] = f
    end
    return trackers
end

function L.SetActive(on)
    on = on and true or false
    if on == active then return end
    active = on
    if on then
        for _, f in ipairs(Trackers()) do f:RegisterUnitEvent("UNIT_AURA", f.u1, f.u2) end
        L.ScanGroup()
    else
        for _, f in ipairs(trackers) do f:UnregisterAllEvents() end
    end
end

-- Debuffs often outlast the fight: read everyone once auras open up again.
function L.ScanGroup()
    if not active then return end
    C_Timer.After(0.3, function()
        if not (active and Readable()) then return end
        for _, unit in ipairs(ns.GroupUnits()) do ScanUnit(unit) end
        Flush()
    end)
end

-------------------------------------------------------------------------------
--  Decursive import
-------------------------------------------------------------------------------
local function DecursiveList()
    local g = type(DecursiveDB) == "table" and DecursiveDB.global
    local list = type(g) == "table" and g.t_SpellIDsSoundReg
    return type(list) == "table" and list or nil
end

function L.DecursiveAvailable() return DecursiveList() ~= nil end

-- Returns how many debuffs were new. Ones Decursive has muted come in ignored.
function L.ImportDecursive()
    local list = DecursiveList()
    if not list then return 0 end
    local n = 0
    for id, info in pairs(list) do
        local t = type(id) == "number" and type(info) == "table" and DECURSIVE_TYPES[info.spellType]
        if t and not ns.db.debuffs[id] then
            ns.db.debuffs[id] = { t = t, src = "decursive", ignore = (info.enabled == false) or nil }
            n = n + 1
        end
    end
    if n > 0 then ns.DebuffsChanged() end
    return n
end

function L.Clear()
    wipe(ns.db.debuffs)
    ns.DebuffsChanged()
end
