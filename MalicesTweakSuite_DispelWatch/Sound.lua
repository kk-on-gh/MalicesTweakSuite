-------------------------------------------------------------------------------
--  Dispel Watch: sound alerts
--  The engine plays a registered sound when a given spell lands on a given
--  unit, in combat too. Registrations are by exact spell ID, so the alert
--  covers the known debuffs list: one per group member and known debuff of a
--  type this character can cure, minus ignored ones. Rebuilt out of combat.
-------------------------------------------------------------------------------
local _, ns = ...

local S = {}
ns.Sound = S

local THROTTLE = 2
local DECURSIVE_FILE = "Interface\\AddOns\\Decursive\\Sounds\\AfflictionAlert.ogg"
local FALLBACK = "sonar"

-- Game sound files (FileDataIDs) listed after EUI's own sounds.
local GAME_SOUNDS = {
    { file = 1514328, name = "Chime" },
    { file = 5259954, name = "Shimmer" },
    { file = 569183, name = "Elemental Rain" },
}

local sounds

local function DecursiveInstalled()
    if C_AddOns.DoesAddOnExist then return C_AddOns.DoesAddOnExist("Decursive") end
    return C_AddOns.GetAddOnInfo("Decursive") ~= nil
end

-- paths, names, order for the dropdown; LibSharedMedia sounds are appended on
-- every call so ones registered after login still show.
function S.Sounds()
    if not sounds then
        local paths, names, order
        if EllesmereUI.BuildAlertSoundTables then
            paths, names, order = EllesmereUI.BuildAlertSoundTables()
        else
            paths, names, order = {}, { none = "None" }, { "none" }
        end
        if DecursiveInstalled() then
            paths.decursive = DECURSIVE_FILE
            names.decursive = "Decursive Alert"
            table.insert(order, 2, "decursive")
        end
        order[#order + 1] = "---game"
        for _, s in ipairs(GAME_SOUNDS) do
            local key = "file:" .. s.file
            paths[key] = s.file
            names[key] = s.name
            order[#order + 1] = key
        end
        sounds = { paths = paths, names = names, order = order }
    end
    if EllesmereUI.AppendSharedMediaSounds then
        EllesmereUI.AppendSharedMediaSounds(sounds.paths, sounds.names, sounds.order)
    end
    return sounds.paths, sounds.names, sounds.order
end

-- File path or FileDataID for a key; the Decursive sound falls back when Decursive is gone.
function S.Path(key)
    local paths = S.Sounds()
    if key == "none" then return nil end
    return paths[key] or paths[FALLBACK]
end

function S.PlayKey(key)
    local path = S.Path(key)
    if path then PlaySoundFile(path, "Master") end
end

function S.PlayTest()
    if ns.db.sound.enabled then S.PlayKey(ns.db.sound.key) end
end

-------------------------------------------------------------------------------
--  Registrations
-------------------------------------------------------------------------------
local handles = {}    -- "unit:spellID" -> handle
local handlePath      -- the sound the handles were made with
local wantUnit, wantSpell = {}, {}
S.watched = 0         -- spell IDs currently registered
S.failed = 0          -- registrations the engine refused last pass
S.lastError = nil
S.resetAll = false    -- set on zone-in and roster change: re-register everything

local function RemoveAll()
    for key, h in pairs(handles) do
        pcall(C_UnitAuras.RemoveAuraSound, h)
        handles[key] = nil
    end
end

function S.Count()
    local n = 0
    for _ in pairs(handles) do n = n + 1 end
    return n
end

function S.Rebuild()
    if not (C_UnitAuras and C_UnitAuras.AddAuraSound and Enum.UnitAuraSoundTrigger) then return end
    if InCombatLockdown() then ns.RequestUpdate() return end
    local db = ns.db
    local path = db.sound.enabled and S.Path(db.sound.key) or nil
    -- registrations are tied to whoever held a token when added
    if path ~= handlePath or S.resetAll then
        RemoveAll()
        handlePath = path
        S.resetAll = false
    end

    wipe(wantUnit)
    wipe(wantSpell)
    local spells = 0
    if path then
        local cures = ns.Cures()
        local units = ns.GroupUnits()
        for id, d in pairs(db.debuffs) do
            if cures[d.t] and not d.ignore and C_Spell.DoesSpellExist(id) then
                spells = spells + 1
                for _, unit in ipairs(units) do
                    local key = unit .. ":" .. id
                    wantUnit[key], wantSpell[key] = unit, id
                end
            end
        end
    end
    S.watched = spells

    for key, h in pairs(handles) do
        if not wantUnit[key] then
            pcall(C_UnitAuras.RemoveAuraSound, h)
            handles[key] = nil
        end
    end
    S.failed = 0
    if not path then return end
    local info = { outputChannel = "Master", throttleSeconds = THROTTLE }
    if type(path) == "number" then info.soundFileID = path else info.soundFileName = path end
    for key, unit in pairs(wantUnit) do
        if not handles[key] then
            info.unitToken, info.spellID = unit, wantSpell[key]
            local ok, h = pcall(C_UnitAuras.AddAuraSound, Enum.UnitAuraSoundTrigger.Added, info)
            if ok and h then
                handles[key] = h
            else
                S.failed = S.failed + 1
                S.lastError = ok and "no handle returned" or tostring(h)
            end
        end
    end
end
