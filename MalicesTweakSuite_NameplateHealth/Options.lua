-------------------------------------------------------------------------------
--  Nameplate Health: options (a module in the Malice's Tweak Suite section)
-------------------------------------------------------------------------------
local _, ns = ...

local function Page(parent, y)
    local W = EllesmereUI.Widgets
    local _, h
    _, h = W:SectionHeader(parent, "NAMEPLATE HEALTH", y); y = y - h
    _, h = W:DualRow(parent, y,
        { type = "toggle", text = "Hide Full Health Bars",
            tooltip = "Hide the health bar on friendly players' nameplates while they're at full health. Their name drops into the bar's place, and the bar comes back as soon as they're hurt. Needs EllesmereUI's friendly nameplates set to show health bars, not names only.",
            getValue = function() return ns.db.enabled end,
            setValue = function(v)
                ns.db.enabled = v
                ns.Apply()
            end },
        EllesmereUI.BlankRowCfg())
    y = y - h
    return math.abs(y)
end

function ns.RegisterOptions()
    MalicesTweakSuite.AddModule(36, {
        key = "NameplateHealth",
        title = "Nameplate Health",
        description = "Hides friendly players' nameplate health bars while they're at full health.",
        pages = { "Nameplate Health" },
        buildPage = function(_, parent, yOffset) return Page(parent, yOffset) end,
    })
end
