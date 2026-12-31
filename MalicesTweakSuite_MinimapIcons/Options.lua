-------------------------------------------------------------------------------
--  Minimap Icons: options (a module in the Malice's Tweak Suite section)
-------------------------------------------------------------------------------
local _, ns = ...

local function Page(parent, y)
    local W = EllesmereUI.Widgets
    local _, h
    _, h = W:SectionHeader(parent, "MINIMAP ICONS", y); y = y - h
    _, h = W:DualRow(parent, y,
        { type = "toggle", text = "Force Icon Sizes",
            tooltip = "Shrink addon icons that are bigger than the rest in EllesmereUI's minimap button group and button row. Some addons draw their icon at a fixed size, so EllesmereUI's button size doesn't reach it.",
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
    MalicesTweakSuite.AddModule(35, {
        key = "MinimapIcons",
        title = "Minimap Icons",
        description = "Addon icons the same size in EllesmereUI's minimap button group.",
        pages = { "Minimap Icons" },
        buildPage = function(_, parent, yOffset) return Page(parent, yOffset) end,
    })
end
