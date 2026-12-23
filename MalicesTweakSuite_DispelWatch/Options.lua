-------------------------------------------------------------------------------
--  Dispel Watch: options (/dispelwatch opens it)
-------------------------------------------------------------------------------
local _, ns = ...

local POINTS = {
    TOPLEFT = "Top Left", TOP = "Top", TOPRIGHT = "Top Right",
    LEFT = "Left", CENTER = "Center", RIGHT = "Right",
    BOTTOMLEFT = "Bottom Left", BOTTOM = "Bottom", BOTTOMRIGHT = "Bottom Right",
}
local POINT_ORDER = { "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }

local FILTERS = { ALL = "All", IGNORED = "Ignored Only", Magic = "Magic", Curse = "Curse", Disease = "Disease", Poison = "Poison" }
local FILTER_ORDER = { "ALL", "IGNORED", "Magic", "Curse", "Disease", "Poison" }

local function Cfg(cfg, section, key, offText, offFn, repage)
    cfg.getValue = function() return ns.db[section][key] end
    cfg.setValue = function(v)
        ns.db[section][key] = v
        ns.Refresh()
        if repage then EllesmereUI:RefreshPage() end
    end
    if offFn then
        cfg.disabled = offFn
        cfg.disabledTooltip = offText
    end
    return cfg
end

local function Toggle(section, key, text, tooltip, offText, offFn, repage)
    return Cfg({ type = "toggle", text = text, tooltip = tooltip }, section, key, offText, offFn, repage)
end

local function Slider(section, key, text, min, max, step, offText, offFn)
    return Cfg({ type = "slider", text = text, min = min, max = max, step = step, isPercent = false },
        section, key, offText, offFn)
end

local function Dropdown(section, key, text, values, order, offText, offFn, tooltip)
    return Cfg({ type = "dropdown", text = text, values = values, order = order, tooltip = tooltip },
        section, key, offText, offFn)
end

-- Plain text line drawn on the page (no widget exists for one).
local function Note(parent, y, text)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont((EllesmereUI.GetFontPath and EllesmereUI.GetFontPath()) or "Fonts\\FRIZQT__.TTF", 12, "")
    fs:SetTextColor(0.8, 0.8, 0.8)
    fs:SetJustifyH("LEFT")
    fs:SetPoint("TOPLEFT", parent, "TOPLEFT", 46, y - 8)
    fs:SetPoint("RIGHT", parent, "RIGHT", -30, 0)
    fs:SetText(text)
    return (fs:GetStringHeight() or 14) + 18
end

-------------------------------------------------------------------------------
--  Cure Buttons
-------------------------------------------------------------------------------
local function NoButtons() return not ns.AnyButtons() end

local function Swatch(t)
    return { type = "colorpicker", text = ns.TYPE_LABEL[t] .. " Color",
        disabled = NoButtons, disabledTooltip = "a frame with cure buttons",
        getValue = function() local c = ns.db.buttons.colors[t]; return c.r, c.g, c.b end,
        setValue = function(r, g, b) ns.db.buttons.colors[t] = { r = r, g = g, b = b }; ns.Refresh() end }
end

local function ButtonsPage(parent, y)
    local W = EllesmereUI.Widgets
    local _, h
    local B = "buttons"

    -- getHeaderBuilder only restores a cached header; the page sets it itself.
    if not (EllesmereUI.IsSearchPrebuild and EllesmereUI.IsSearchPrebuild()) and EllesmereUI.SetContentHeader then
        EllesmereUI:SetContentHeader(ns.Preview.Build)
    end

    _, h = W:SectionHeader(parent, "CURE BUTTONS", y); y = y - h
    _, h = W:DualRow(parent, y,
        { type = "toggle", text = "Test Mode",
            tooltip = "Show sample buttons on every frame that has cure buttons turned on, so you can place and style them, and play the sound alert once if it's on. Not saved.",
            disabled = NoButtons, disabledTooltip = "a frame with cure buttons",
            getValue = function() return ns.testMode == true end,
            setValue = function(v)
                ns.testMode = v and true or nil
                local shown = ns.Test.Update()
                if v then
                    ns.Sound.PlayTest()
                    if shown == 0 then
                        print("|cffe0a060Malice's Tweak Suite|r: Test Mode found no EllesmereUI frames with cure buttons on screen. Playing solo? Turn on Show When Solo in EllesmereUI's party frame settings.")
                    end
                end
            end },
        EllesmereUI.BlankRowCfg())
    y = y - h

    -- One section per frame kind; its position rows show only while it's on.
    local function FrameSection(title, cfg, text, tip, maxSize, maxX, maxY)
        _, h = W:SectionHeader(parent, title, y); y = y - h
        local function Slide(key, label, min, max)
            return { type = "slider", text = label, min = min, max = max, step = 1, isPercent = false,
                getValue = function() return cfg()[key] end,
                setValue = function(v) cfg()[key] = v; ns.Refresh() end }
        end
        local toggle = { type = "toggle", text = text, tooltip = tip,
            getValue = function() return cfg().enabled end,
            setValue = function(v)
                cfg().enabled = v
                ns.Refresh()
                EllesmereUI:RefreshPage(true)
            end }
        if not cfg().enabled then
            _, h = W:DualRow(parent, y, toggle, EllesmereUI.BlankRowCfg())
            y = y - h
            return
        end
        _, h = W:DualRow(parent, y, toggle,
            { type = "dropdown", text = "Anchor", values = POINTS, order = POINT_ORDER,
                tooltip = "Where on the frame the button sits.",
                getValue = function() return cfg().point end,
                setValue = function(v) cfg().point = v; ns.Refresh() end })
        y = y - h
        _, h = W:DualRow(parent, y, Slide("size", "Size", 10, maxSize), Slide("x", "X Offset", -maxX, maxX))
        y = y - h
        _, h = W:DualRow(parent, y, Slide("y", "Y Offset", -maxY, maxY), EllesmereUI.BlankRowCfg())
        y = y - h
    end

    FrameSection("PARTY AND RAID FRAMES", function() return ns.db.buttons end, "Party and Raid Frames",
        "A small button on your EllesmereUI party and raid frames that appears while that player has a debuff you can remove. Click it with any mouse button to cast the right cure on them. Clicks on the rest of the frame still do what they always did.",
        40, 60, 40)
    FrameSection("PLAYER FRAME", function() return ns.db.unitFrames.player end, "Player Frame",
        "Cure buttons on your EllesmereUI player frame, for debuffs on you.", 48, 80, 60)
    FrameSection("FOCUS FRAME", function() return ns.db.unitFrames.focus end, "Focus Frame",
        "Cure buttons on your EllesmereUI focus frame, while your focus is friendly.", 48, 80, 60)

    _, h = W:SectionHeader(parent, "LOOK", y); y = y - h
    _, h = W:DualRow(parent, y,
        Slider(B, "alpha", "Opacity", 0.2, 1, 0.05, "a frame with cure buttons", NoButtons),
        Toggle(B, "showIcon", "Show Type Icon", "Draw the debuff type's icon on the button, so the type doesn't rely on color alone.",
            "a frame with cure buttons", NoButtons))
    y = y - h
    _, h = W:DualRow(parent, y, Swatch("Magic"), Swatch("Curse"))
    y = y - h
    _, h = W:DualRow(parent, y, Swatch("Disease"), Swatch("Poison"))
    y = y - h

    _, h = W:SectionHeader(parent, "BORDER AND GLOW", y); y = y - h
    local db = ns.db.buttons
    local bdValues, bdOrder = {}, {}
    if EllesmereUI.GetBorderTextureDropdown then bdValues, bdOrder = EllesmereUI.GetBorderTextureDropdown() end
    local size = { text = "Border Size", disabled = NoButtons, disabledTooltip = "a frame with cure buttons",
        getStep = function() return db.borderSize end,
        setStep = function(v) db.borderSize = v end,
        getTex = function() return db.borderStyle end,
        getPx = function() return db.borderSizePx end,
        setPx = function(v) db.borderSizePx = v or nil end,
        apply = ns.Refresh }
    _, h = W:DualRow(parent, y,
        { type = "dropdown", text = "Border Style", values = bdValues, order = bdOrder,
            disabled = NoButtons, disabledTooltip = "a frame with cure buttons",
            getValue = function() return db.borderStyle end,
            setValue = function(v)
                db.borderStyle = v
                db.borderColor = nil
                db.borderSizePx = nil
                ns.Refresh()
                EllesmereUI:RefreshPage()
            end },
        EllesmereUI.BorderPxSliderCfg and EllesmereUI.BorderPxSliderCfg(size)
            or Slider(B, "borderSize", "Border Size", 0, 4, 1, "a frame with cure buttons", NoButtons))
    y = y - h

    local G = EllesmereUI.Glows
    local glowValues, glowOrder = { ["0"] = "None" }, { "0" }
    for _, idx in ipairs({ 1, 2, 5, 6, 7 }) do
        local st = G and G.STYLES and G.STYLES[idx]
        if st then
            glowValues[tostring(idx)] = st.name
            glowOrder[#glowOrder + 1] = tostring(idx)
        end
    end
    _, h = W:DualRow(parent, y,
        { type = "colorpicker", text = "Border Color", hasAlpha = true,
            disabled = NoButtons, disabledTooltip = "a frame with cure buttons",
            getValue = function() return ns.BorderColor() end,
            setValue = function(r, g, b, a)
                db.borderColor = { r = r, g = g, b = b, a = a or 1 }
                ns.Refresh()
            end },
        Dropdown(B, "glow", "Glow", glowValues, glowOrder, "a frame with cure buttons", NoButtons,
            "An animated glow around the button while it shows, in the debuff type's color."))
    y = y - h
    return math.abs(y)
end

-------------------------------------------------------------------------------
--  Sound Alert
-------------------------------------------------------------------------------
local function CoveredCount()
    local cures, n = ns.Cures(), 0
    for _, d in pairs(ns.db.debuffs) do
        if cures[d.t] and not d.ignore then n = n + 1 end
    end
    return n
end

local function SoundPage(parent, y)
    local W = EllesmereUI.Widgets
    local _, h
    local off = function() return not ns.db.sound.enabled end

    local paths, names, order = ns.Sound.Sounds()
    local values
    if EllesmereUI.BuildSoundDropdownValues then
        values, order = EllesmereUI.BuildSoundDropdownValues(paths, names, order)
        if values._menuOpts then values._menuOpts.iconOnClick = ns.Sound.PlayKey end
    else
        values = {}
        for k, v in pairs(names) do values[k] = v end
    end

    _, h = W:SectionHeader(parent, "SOUND ALERT", y); y = y - h
    _, h = W:DualRow(parent, y,
        Toggle("sound", "enabled", "Sound Alert",
            "Play a sound when a debuff you can remove lands on you or anyone in your group, in combat too. It only knows the debuffs on the Debuffs page, so a debuff it hasn't learned yet stays silent.",
            nil, nil, true),
        Dropdown("sound", "key", "Sound", values, order, "Sound Alert", off, "The speaker icon previews a sound."))
    y = y - h
    _, h = W:DualRow(parent, y,
        { type = "labeledButton", text = "Debuffs Covered",
            tooltip = "Known debuffs of a type you can cure that aren't ignored. Click to see the list.",
            buttonText = function() return CoveredCount() .. " Debuffs" end,
            onClick = function() MalicesTweakSuite.Open("DispelWatch", "Debuffs") end },
        EllesmereUI.BlankRowCfg())
    y = y - h
    return math.abs(y)
end

-------------------------------------------------------------------------------
--  Debuffs
-------------------------------------------------------------------------------
local function SortedDebuffs(filter, search)
    search = search and search ~= "" and search:lower() or nil
    local rank = {}
    for i, t in ipairs(ns.ORDER) do rank[t] = i end
    local list = {}
    for id, d in pairs(ns.db.debuffs) do
        local keep = filter == "ALL" or (filter == "IGNORED" and d.ignore) or filter == d.t
        if keep then
            local name = C_Spell.GetSpellName(id) or ("Spell " .. id)
            if not search or name:lower():find(search, 1, true) or tostring(id):find(search, 1, true) then
                list[#list + 1] = { id = id, d = d, name = name }
            end
        end
    end
    table.sort(list, function(a, b)
        local ra, rb = rank[a.d.t] or 9, rank[b.d.t] or 9
        if ra ~= rb then return ra < rb end
        if a.name ~= b.name then return a.name < b.name end
        return a.id < b.id
    end)
    return list
end

local function DebuffCfg(item)
    local id, d = item.id, item.d
    local icon = C_Spell.GetSpellTexture(id)
    local label = (icon and ("|T" .. icon .. ":16:16:0:0:64:64:5:59:5:59|t ") or "") .. item.name
    local whereFrom = d.src == "decursive" and "Imported from Decursive" or "Learned"
    local offText = ns.CanHideButton(id) and "Switched off: no sound and no button."
        or "Switched off: no sound. The game doesn't let addons hide this one's button in combat, so the button still shows."
    return { type = "toggle", text = label,
        tooltip = string.format("%s debuff, spell ID %d. %s.\n%s", ns.TYPE_LABEL[d.t] or "?", id, whereFrom, offText),
        getValue = function() return not d.ignore end,
        setValue = function(v)
            d.ignore = (not v) or nil
            ns.DebuffsChanged()
        end }
end

local function DebuffsPage(parent, y)
    local W = EllesmereUI.Widgets
    local _, h
    local filter = ns.listFilter or "ALL"

    _, h = W:SectionHeader(parent, "LEARNING", y); y = y - h
    _, h = W:DualRow(parent, y,
        { type = "toggle", text = "Learn Debuffs",
            tooltip = "Out of combat, add any Magic, Curse, Disease or Poison debuff seen on you or your group to this list. Runs only while Cure Buttons or Sound Alert is on.",
            getValue = function() return ns.db.learn end,
            setValue = function(v) ns.db.learn = v; ns.Refresh() end },
        { type = "labeledButton", text = "Decursive", buttonText = "Import",
            tooltip = "Copy the debuffs Decursive has learned into this list. Ones you muted in Decursive come in switched off.",
            disabled = function() return not ns.Learn.DecursiveAvailable() end,
            disabledTooltip = "Decursive enabled",
            onClick = function()
                local n = ns.Learn.ImportDecursive()
                print(string.format("|cffe0a060Malice's Tweak Suite|r: imported %d new debuff%s from Decursive.", n, n == 1 and "" or "s"))
                EllesmereUI:RefreshPage(true)
            end })
    y = y - h

    _, h = W:SectionHeader(parent, "KNOWN DEBUFFS (" .. ns.DebuffCount() .. ")", y); y = y - h
    _, h = W:DualRow(parent, y,
        { type = "input", text = "Search", inputStyle = "popup", inputWidth = 170,
            placeholder = "Name or spell ID",
            tooltip = "Show only debuffs whose name or spell ID contains this. Press Enter to apply.",
            getValue = function() return ns.listSearch or "" end,
            setValue = function(v)
                v = strtrim(v or "")
                if v == (ns.listSearch or "") then return end
                ns.listSearch = v
                EllesmereUI:RefreshPage(true)
            end },
        { type = "dropdown", text = "Show", values = FILTERS, order = FILTER_ORDER,
            getValue = function() return filter end,
            setValue = function(v) ns.listFilter = v; EllesmereUI:RefreshPage(true) end })
    y = y - h
    _, h = W:DualRow(parent, y,
        { type = "labeledButton", text = "Clear List", buttonText = "Clear",
            tooltip = "Forget every debuff on this list, ignored ones included.",
            disabled = function() return ns.DebuffCount() == 0 end,
            disabledTooltip = "a debuff on the list",
            onClick = function()
                EllesmereUI:ShowConfirmPopup({
                    title = "Clear Debuff List?",
                    message = "Dispel Watch forgets every debuff it has learned or imported, ignored ones included. Sound alerts stop until it learns them again.",
                    confirmText = "Clear",
                    cancelText = "Cancel",
                    onConfirm = function()
                        ns.Learn.Clear()
                        EllesmereUI:RefreshPage(true)
                    end,
                })
            end },
        EllesmereUI.BlankRowCfg())
    y = y - h

    local list = SortedDebuffs(filter, ns.listSearch)
    if #list == 0 then
        y = y - Note(parent, y, (filter == "ALL" and (ns.listSearch or "") == "")
            and "No debuffs yet. They're learned as you play, or use Import to copy Decursive's."
            or "Nothing matches this filter.")
        return math.abs(y)
    end
    y = y - Note(parent, y, "Switch a debuff off to ignore it. Hover one for its spell ID and what ignoring it does.")
    for i = 1, #list, 2 do
        local right = list[i + 1] and DebuffCfg(list[i + 1]) or EllesmereUI.BlankRowCfg()
        _, h = W:DualRow(parent, y, DebuffCfg(list[i]), right)
        y = y - h
    end
    return math.abs(y)
end

-------------------------------------------------------------------------------
local PAGES = { ["Cure Buttons"] = ButtonsPage, ["Sound Alert"] = SoundPage, ["Debuffs"] = DebuffsPage }

function ns.RegisterOptions()
    if EllesmereUI.RegisterOnHide then EllesmereUI:RegisterOnHide(ns.Test.Stop) end
    MalicesTweakSuite.AddModule(50, {
        key = "DispelWatch",
        title = "Dispel Watch",
        description = "Click-to-cure buttons on EllesmereUI party and raid frames, and a sound when a debuff you can remove lands.",
        pages = { "Cure Buttons", "Sound Alert", "Debuffs" },
        buildPage = function(pageName, parent, yOffset)
            return PAGES[pageName](parent, yOffset)
        end,
        getHeaderBuilder = function(pageName)
            if pageName == "Cure Buttons" then return ns.Preview.Build end
        end,
        onModuleLeave = ns.Test.Stop,
        onPageCacheRestore = function() EllesmereUI:RefreshPage() end,
        onReset = ns.ResetSettings,
    })
end
