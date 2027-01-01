-------------------------------------------------------------------------------
--  Nameplate Health: core
--  Hides the health bar on friendly players' EllesmereUI nameplates at full
--  health. The name sits on the plate, not the bar, so it stays.
-------------------------------------------------------------------------------
local ADDON, ns = ...

local DEFAULTS = { enabled = false }

local painted = {}   -- [plate] = unit
local watchers = {}  -- [unit] = event frame
local events = CreateFrame("Frame")
local curve, pending

local function FriendlyPlates()
    local npns = _G.EllesmereNameplates_NS
    local plates = type(npns) == "table" and npns.friendlyPlates
    return type(plates) == "table" and plates or nil
end

local function SetBarAlpha(plate, alpha)
    plate.health:SetAlpha(alpha)
    if plate.glowFrame then plate.glowFrame:SetAlpha(alpha) end
end

local function Restore(plate)
    painted[plate] = nil
    SetBarAlpha(plate, 1)
end

local function Paint(unit)
    local plates = FriendlyPlates()
    local plate = plates and plates[unit]
    if not (plate and plate.health and UnitIsPlayer(unit)) then return end
    -- Health can be secret: the game compares it, and the result only goes to SetAlpha.
    local alpha = UnitHealthPercent(unit, true, curve)
    if type(alpha) == "nil" then alpha = 1 end
    painted[plate] = unit
    SetBarAlpha(plate, alpha)
end

local function OnHealth(_, _, unit) Paint(unit) end

local function Watch(unit)
    local w = watchers[unit]
    if not w then
        w = CreateFrame("Frame")
        w:SetScript("OnEvent", OnHealth)
        watchers[unit] = w
    end
    w:RegisterUnitEvent("UNIT_HEALTH", unit)
    w:RegisterUnitEvent("UNIT_MAXHEALTH", unit)
end

local function Unwatch(unit)
    if watchers[unit] then watchers[unit]:UnregisterAllEvents() end
end

-- EllesmereUI reuses plates, so a bar must be visible again before its next unit.
local function Sync()
    pending = nil
    if not ns.db.enabled then return end
    local plates = FriendlyPlates()
    if not plates then return end
    for plate, unit in pairs(painted) do
        if plates[unit] ~= plate then Restore(plate) end
    end
    for unit in pairs(plates) do
        if UnitIsPlayer(unit) then
            Watch(unit)
            Paint(unit)
        end
    end
end

local function QueueSync()
    if pending then return end
    pending = true
    C_Timer.After(0, Sync)
end

local function Removed(unit)
    Unwatch(unit)
    for plate, u in pairs(painted) do
        if u == unit then Restore(plate) end
    end
end

function ns.Apply()
    if ns.db.enabled then
        if not curve then
            curve = C_CurveUtil.CreateCurve()
            curve:SetType(Enum.LuaCurveType.Step)
            curve:AddPoint(0, 1)
            curve:AddPoint(1, 0)
        end
        events:RegisterEvent("NAME_PLATE_UNIT_ADDED")
        events:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
        events:RegisterEvent("PLAYER_ENTERING_WORLD")
        events:RegisterEvent("GROUP_ROSTER_UPDATE")
        events:RegisterEvent("UNIT_FACTION")
        QueueSync()
    else
        events:UnregisterAllEvents()
        for unit in pairs(watchers) do Unwatch(unit) end
        for plate in pairs(painted) do Restore(plate) end
    end
end

events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, arg)
    if event == "ADDON_LOADED" then
        if arg ~= ADDON then return end
        self:UnregisterEvent(event)
        NameplateHealthDB = NameplateHealthDB or {}
        for k, v in pairs(DEFAULTS) do
            if NameplateHealthDB[k] == nil then NameplateHealthDB[k] = v end
        end
        ns.db = NameplateHealthDB
        ns.RegisterOptions()
        if ns.db.enabled then ns.Apply() end
    elseif event == "NAME_PLATE_UNIT_ADDED" then
        if UnitIsPlayer(arg) then
            Watch(arg)
            Paint(arg)
            QueueSync()
        end
    elseif event == "NAME_PLATE_UNIT_REMOVED" then
        Removed(arg)
    else
        QueueSync()
    end
end)
