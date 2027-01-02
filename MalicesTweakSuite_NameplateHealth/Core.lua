-------------------------------------------------------------------------------
--  Nameplate Health: core
--  Hides the health bar on friendly players' EllesmereUI nameplates at full
--  health, and lowers the name and guild line by the bar's height.
-------------------------------------------------------------------------------
local ADDON, ns = ...

local DEFAULTS = { enabled = false }

local painted = {}   -- [plate] = unit
local watchers = {}  -- [unit] = event frame
local events = CreateFrame("Frame")
local drops = {}     -- [plate] = invisible bar whose fill edge holds the name up
local curve, dropCurve, pending

local function FriendlyPlates()
    local npns = _G.EllesmereNameplates_NS
    local plates = type(npns) == "table" and npns.friendlyPlates
    return type(plates) == "table" and plates or nil
end

local function SetBarAlpha(plate, alpha)
    plate.health:SetAlpha(alpha)
    if plate.glowFrame then plate.glowFrame:SetAlpha(alpha) end
end

-- EllesmereUI's own layout: _subOff is the name's gap above the bar.
local function SeatText(plate, anchor)
    local off = plate._subOff or 4
    plate.name:SetPoint("BOTTOM", anchor, "TOP", 0, off)
    if plate.subText1 then
        plate.subText1:SetPoint("TOP", anchor, "TOP", 0, off - 1)
    end
end

local function GetDrop(plate)
    local drop = drops[plate]
    if not drop then
        drop = CreateFrame("StatusBar", nil, plate)
        drop:SetOrientation("VERTICAL")
        drop:SetStatusBarTexture("Interface\\Buttons\\WHITE8x8")
        drop:SetMinMaxValues(0, 2)
        drop.fill = drop:GetStatusBarTexture()
        drop.fill:SetAlpha(0)
        drop.fill:SetSnapToPixelGrid(false)
        drop.fill:SetTexelSnappingBias(0)
        drops[plate] = drop
    end
    return drop
end

-- Only the text moves: EllesmereUI measures the bar, and a secret position would break that.
local function DropText(plate, value)
    if not plate.name then return end
    local drop = GetDrop(plate)
    local height = _G.EllesmereNameplates_NS.GetFriendlyHealthBarHeight()
    if drop.height ~= height then
        drop.height = height
        drop:SetPoint("TOPLEFT", plate.health, "TOPLEFT", 0, 0)
        drop:SetPoint("BOTTOMRIGHT", plate.health, "TOPRIGHT", 0, -2 * height)
    end
    drop:SetValue(value)
    -- EllesmereUI re-anchors the text only when _subOff changes.
    local off = plate._subOff or 4
    if drop.seated ~= off then
        drop.seated = off
        SeatText(plate, drop.fill)
    end
end

local function Restore(plate)
    painted[plate] = nil
    local drop = drops[plate]
    if drop and drop.seated then
        drop.seated = nil
        SeatText(plate, plate.health)
    end
    SetBarAlpha(plate, 1)
end

local function Paint(unit)
    local plates = FriendlyPlates()
    local plate = plates and plates[unit]
    if not (plate and plate.health and UnitIsPlayer(unit)) then return end
    -- Health can be secret: the game compares it, and the result only goes to SetAlpha.
    local alpha = UnitHealthPercent(unit, true, curve)
    local drop = UnitHealthPercent(unit, true, dropCurve)
    if type(alpha) == "nil" or type(drop) == "nil" then alpha, drop = 1, 2 end
    painted[plate] = unit
    SetBarAlpha(plate, alpha)
    DropText(plate, drop)
end

local function OnUnitEvent(_, _, unit) Paint(unit) end

local function Watch(unit)
    local w = watchers[unit]
    if not w then
        w = CreateFrame("Frame")
        w:SetScript("OnEvent", OnUnitEvent)
        watchers[unit] = w
    end
    w:RegisterUnitEvent("UNIT_HEALTH", unit)
    w:RegisterUnitEvent("UNIT_MAXHEALTH", unit)
    w:RegisterUnitEvent("UNIT_NAME_UPDATE", unit)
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

local function StepCurve(hurt, full)
    local c = C_CurveUtil.CreateCurve()
    c:SetType(Enum.LuaCurveType.Step)
    c:AddPoint(0, hurt)
    c:AddPoint(1, full)
    return c
end

function ns.Apply()
    if ns.db.enabled then
        if not curve then
            curve = StepCurve(1, 0)
            dropCurve = StepCurve(2, 1)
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
