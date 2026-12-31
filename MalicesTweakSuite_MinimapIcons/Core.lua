-------------------------------------------------------------------------------
--  Minimap Icons: core
--  EllesmereUI's minimap resizes an addon button and one texture in it. Art the
--  addon drew at a fixed size keeps that size and spills over. This scales such
--  art down to the size EllesmereUI gave the icon.
-------------------------------------------------------------------------------
local ADDON, ns = ...

local DEFAULTS = { enabled = false }

-- Wider art is an effect around the button, not its icon.
local MAX_ART = 44
-- Wider child frames are popups, not part of the button.
local MAX_CHILD = 80

local hooked = {}  -- [button] = true
local scaled = {}  -- [button] = { [region] = original scale }
local events = CreateFrame("Frame")
local pending

local function Restore(btn)
    local saved = scaled[btn]
    if not saved then return end
    for region, scale in pairs(saved) do region:SetScale(scale) end
    scaled[btn] = nil
end

-- The texture EllesmereUI fitted into the button: pinned to two corners with an even inset.
local function IsFitted(region, btn)
    if region:GetNumPoints() ~= 2 then return false end
    local p1, rel1, _, x1, y1 = region:GetPoint(1)
    local p2, rel2, _, x2, y2 = region:GetPoint(2)
    return p1 == "TOPLEFT" and p2 == "BOTTOMRIGHT" and rel1 == btn and rel2 == btn
        and x1 > 0 and x1 <= 4 and y1 == -x1 and x2 == -x1 and y2 == x1
end

local function Fit(btn)
    local target
    local art, largest = {}, 0
    local function Measure(region)
        if region:GetNumPoints() < 2 and region:IsShown() then
            local w = region:GetWidth()
            if w <= MAX_ART and w > largest then largest = w end
        end
    end
    for _, region in ipairs({ btn:GetRegions() }) do
        if region:IsObjectType("Texture") then
            if IsFitted(region, btn) then
                target = region:GetWidth()
            elseif region:GetNumPoints() < 2 then
                art[#art + 1] = region
                Measure(region)
            end
        end
    end
    for _, child in ipairs({ btn:GetChildren() }) do
        if not child:IsForbidden() and child:GetWidth() <= MAX_CHILD then
            art[#art + 1] = child
            Measure(child)
        end
    end
    if not target or target <= 0 or largest <= target + 1 then return end
    local saved = {}
    for _, region in ipairs(art) do
        local scale = region:GetScale()
        saved[region] = scale
        region:SetScale(scale * target / largest)
    end
    scaled[btn] = saved
end

local function Pass()
    pending = nil
    if not ns.db.enabled then return end
    for _, btn in ipairs(_G._EBS_CachedAddonButtons or {}) do
        if not hooked[btn] then
            hooked[btn] = true
            hooksecurefunc(btn, "SetSize", ns.Queue)
        end
        if InCombatLockdown() and btn:IsProtected() then
            events:RegisterEvent("PLAYER_REGEN_ENABLED")
        else
            Restore(btn)
            Fit(btn)
        end
    end
end

-- EllesmereUI places the icon after it sizes the button, so wait for the layout to finish.
function ns.Queue()
    if pending or not ns.db.enabled then return end
    pending = true
    C_Timer.After(0, Pass)
end

function ns.Apply()
    if ns.db.enabled then
        events:RegisterEvent("PLAYER_ENTERING_WORLD")
        events:RegisterEvent("ADDON_LOADED")
        ns.Queue()
    else
        events:UnregisterAllEvents()
        for btn in pairs(scaled) do Restore(btn) end
    end
end

events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, name)
    if not ns.db then
        if name ~= ADDON then return end
        self:UnregisterAllEvents()
        MinimapIconsDB = MinimapIconsDB or {}
        for k, v in pairs(DEFAULTS) do
            if MinimapIconsDB[k] == nil then MinimapIconsDB[k] = v end
        end
        ns.db = MinimapIconsDB
        ns.RegisterOptions()
        if ns.db.enabled then ns.Apply() end
    elseif event == "PLAYER_REGEN_ENABLED" then
        self:UnregisterEvent(event)
        ns.Queue()
    else
        -- EllesmereUI collects new buttons 0.1s after these events.
        C_Timer.After(0.5, ns.Queue)
    end
end)
