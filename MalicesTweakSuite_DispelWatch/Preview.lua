-------------------------------------------------------------------------------
--  Dispel Watch: live preview above the Cure Buttons page
--  One mock frame per type this character can cure, each with a cure button
--  drawn from the current settings. When one of your EllesmereUI party or
--  raid frames is on screen, the mock copies it: size, bar textures and
--  colors, and the name's font and place, measured from the live frame.
--  Read only; nothing is written to EUI's frames.
-------------------------------------------------------------------------------
local _, ns = ...

local P = {}
ns.Preview = P

local GAP, TOP, CAPTION, FOOT = 24, 14, 22, 22
local MAX_DEPTH = 4

local header, width
local cells = {}
local note

local function Secret(v) return issecretvalue and issecretvalue(v) end

local function DefaultFont(fs, size)
    local path = (EllesmereUI.GetFontPath and EllesmereUI.GetFontPath()) or "Fonts\\FRIZQT__.TTF"
    local flags = (EllesmereUI.GetFontOutlineFlag and EllesmereUI.GetFontOutlineFlag()) or "OUTLINE"
    fs:SetFont(path, size, flags)
end

-------------------------------------------------------------------------------
--  Reading the live frame
-------------------------------------------------------------------------------
-- obj's rect in ref's units, from ref's top-left
local function Rect(obj, ref)
    local ok, l, t, r, b = pcall(function() return obj:GetLeft(), obj:GetTop(), obj:GetRight(), obj:GetBottom() end)
    local L, T = ref:GetLeft(), ref:GetTop()
    if not (ok and l and t and r and b and L and T) then return nil end
    if Secret(l) or Secret(t) or Secret(r) or Secret(b) then return nil end
    local os, rs = obj:GetEffectiveScale(), ref:GetEffectiveScale()
    return (l * os - L * rs) / rs, (T * rs - t * os) / rs, (r - l) * os / rs, (t - b) * os / rs
end

local function Usable(o)
    if not o or Secret(o) then return false end
    if o.IsForbidden and o:IsForbidden() then return false end
    local ok, shown = pcall(o.IsVisible, o)
    if not ok or Secret(shown) then return false end
    return shown == true
end

local function Walk(f, depth, out, name)
    if depth > MAX_DEPTH then return end
    local okR, regions = pcall(function() return { f:GetRegions() } end)
    if okR then
        for _, r in ipairs(regions) do
            local okT, kind = pcall(r.GetObjectType, r)
            if not out.name and okT and kind == "FontString" and Usable(r) then
                local ok, text = pcall(r.GetText, r)
                if ok and text and not Secret(text) and name and text:find(name, 1, true) then out.name = r end
            end
        end
    end
    local okC, kids = pcall(function() return { f:GetChildren() } end)
    if not okC then return end
    for _, c in ipairs(kids) do
        if Usable(c) then
            local okT, kind = pcall(c.GetObjectType, c)
            if okT and kind == "StatusBar" then out.bars[#out.bars + 1] = c end
            Walk(c, depth + 1, out, name)
        end
    end
end

local function BarLook(bar, frame)
    local x, y, w, h = Rect(bar, frame)
    if not x or w <= 0 or h <= 0 then return nil end
    local tex = bar:GetStatusBarTexture()
    local look = { x = x, y = y, w = w, h = h }
    if tex then
        local okA, atlas = pcall(tex.GetAtlas, tex)
        if okA and atlas and not Secret(atlas) then look.atlas = atlas end
        local okT, file = pcall(tex.GetTexture, tex)
        if okT and file and not Secret(file) then look.file = file end
    end
    local okC, r, g, b = pcall(bar.GetStatusBarColor, bar)
    if not (okC and r) or Secret(r) or Secret(g) or Secret(b) then
        if tex then okC, r, g, b = pcall(tex.GetVertexColor, tex) end
    end
    if okC and r and not (Secret(r) or Secret(g) or Secret(b)) then look.r, look.g, look.b = r, g, b end
    return look
end

-- The look of the first EUI group frame on screen, or nil.
local function ReadFrame()
    if not EllesmereUI.GetUnitFrame then return nil end
    local frame, unit
    for _, u in ipairs(ns.GroupUnits()) do
        frame = EllesmereUI.GetUnitFrame(u)
        if frame then unit = u break end
    end
    if not frame then return nil end
    local okS, fw, fh = pcall(frame.GetSize, frame)
    if not (okS and fw and fh) or Secret(fw) or Secret(fh) or fw <= 0 or fh <= 0 then return nil end
    local name = UnitName(unit)
    if Secret(name) then name = nil end
    local out = { bars = {} }
    Walk(frame, 1, out, name)

    local look = { w = fw, h = fh, scale = frame:GetEffectiveScale(), name = name, unit = unit, bars = {} }
    local area = {}
    for _, bar in ipairs(out.bars) do
        local ok, w, h = pcall(bar.GetSize, bar)
        area[bar] = (ok and w and h and not Secret(w) and not Secret(h)) and w * h or 0
    end
    table.sort(out.bars, function(a, b) return area[a] > area[b] end)
    -- Health is the largest bar; any other bar at least half the frame wide is drawn too (power).
    for i, bar in ipairs(out.bars) do
        local bl = BarLook(bar, frame)
        if bl and (i == 1 or bl.w >= fw * 0.5) then look.bars[#look.bars + 1] = bl end
        if #look.bars >= 2 then break end
    end
    if out.name then
        local fs = out.name
        local x, y, w, h = Rect(fs, frame)
        local okF, path, size, flags = pcall(fs.GetFont, fs)
        local okC, r, g, b = pcall(fs.GetTextColor, fs)
        if x and okF and path then
            look.text = { x = x, y = y, w = w, h = h, font = path, size = size, flags = flags,
                justify = select(2, pcall(fs.GetJustifyH, fs)) }
            if okC and r and not (Secret(r) or Secret(g) or Secret(b)) then
                look.text.r, look.text.g, look.text.b = r, g, b
            end
        end
    end
    return look
end

-------------------------------------------------------------------------------
--  Drawing
-------------------------------------------------------------------------------
local function NewCell()
    local cell = CreateFrame("Frame", nil, header)
    cell.edge = cell:CreateTexture(nil, "BACKGROUND", nil, 0)
    cell.edge:SetAllPoints()
    cell.edge:SetColorTexture(0, 0, 0, 1)
    cell.bg = cell:CreateTexture(nil, "BACKGROUND", nil, 1)
    cell.bg:SetColorTexture(0.1, 0.1, 0.1, 1)
    cell.bars = { cell:CreateTexture(nil, "BORDER"), cell:CreateTexture(nil, "BORDER") }
    cell.name = cell:CreateFontString(nil, "OVERLAY")
    cell.caption = header:CreateFontString(nil, "OVERLAY")
    DefaultFont(cell.caption, 10)
    cell.button = CreateFrame("Frame", nil, cell)
    ns.Style.Build(cell.button)
    return cell
end

local function DrawCell(cell, look, t)
    local px = ns.Pixel(cell)
    cell:SetSize(look.w, look.h)
    cell.bg:ClearAllPoints()
    cell.bg:SetPoint("TOPLEFT", px, -px)
    cell.bg:SetPoint("BOTTOMRIGHT", -px, px)

    for i, tex in ipairs(cell.bars) do
        local bl = look.bars[i]
        if bl then
            tex:ClearAllPoints()
            tex:SetPoint("TOPLEFT", cell, "TOPLEFT", bl.x, -bl.y)
            tex:SetSize(bl.w, bl.h)
            if bl.atlas then tex:SetAtlas(bl.atlas)
            elseif bl.file then tex:SetTexture(bl.file)
            else tex:SetColorTexture(1, 1, 1, 1) end
            tex:SetVertexColor(bl.r or 0.4, bl.g or 0.7, bl.b or 0.4, 1)
            tex:Show()
        else
            tex:Hide()
        end
    end

    local fs, tx = cell.name, look.text
    fs:ClearAllPoints()
    if tx then
        fs:SetFont(tx.font, tx.size, tx.flags)
        fs:SetPoint("TOPLEFT", cell, "TOPLEFT", tx.x, -tx.y)
        fs:SetSize(tx.w, tx.h)
        local j = tx.justify
        if Secret(j) or (j ~= "LEFT" and j ~= "RIGHT") then j = "CENTER" end
        fs:SetJustifyH(j)
        fs:SetTextColor(tx.r or 1, tx.g or 1, tx.b or 1)
    else
        DefaultFont(fs, 11)
        fs:SetPoint("CENTER")
        fs:SetTextColor(1, 1, 1)
    end
    fs:SetText(look.name or UnitName("player") or "Party Member")

    -- The real button lives in UIParent units; convert to the cell's.
    local db = ns.db.buttons
    local k = UIParent:GetEffectiveScale() / cell:GetEffectiveScale()
    local upx = ns.Pixel(UIParent)
    local size = ns.Snap(db.size, upx) * k
    local b = cell.button
    b:ClearAllPoints()
    b:SetSize(size, size)
    b:SetPoint(db.point, cell, db.point, ns.Snap(db.x, upx) * k, ns.Snap(db.y, upx) * k)
    b:SetFrameLevel(cell:GetFrameLevel() + 5)
    ns.Style.Apply(b, t, px, size)
    b:SetAlpha(db.alpha)
end

local PLAIN = { w = 125, h = 50, bars = { { x = 1, y = 1, w = 123, h = 48 } } }

function P.Update()
    if not (header and ns.db) then return end
    if EllesmereUI.IsSearchPrebuild and EllesmereUI.IsSearchPrebuild() then return end
    local cures = ns.Cures()
    local list = {}
    for _, t in ipairs(ns.ORDER) do
        if cures[t] then list[#list + 1] = t end
    end
    local noCures = #list == 0
    if noCures then list = { "Magic", "Curse" } end

    local look = ReadFrame()
    local live = look ~= nil
    if not look then
        look = PLAIN
        look.scale = UIParent:GetEffectiveScale()
        local _, class = UnitClass("player")
        local cc = RAID_CLASS_COLORS[class]
        if cc then look.bars[1].r, look.bars[1].g, look.bars[1].b = cc.r, cc.g, cc.b end
    end

    -- Same on-screen size as the real frame, shrunk only if three would not fit.
    local k = look.scale / header:GetEffectiveScale()
    local total = (#list * look.w + (#list - 1) * GAP) * k
    if total > (width or 600) - 40 then k = k * ((width or 600) - 40) / total end
    local x0 = ((width or 600) - (#list * look.w + (#list - 1) * GAP) * k) / 2
    for i, t in ipairs(list) do
        local cell = cells[i]
        if not cell then cell = NewCell(); cells[i] = cell end
        cell:SetScale(k)
        cell:ClearAllPoints()
        cell:SetPoint("TOPLEFT", header, "TOPLEFT", (x0 + (i - 1) * (look.w + GAP) * k) / k, -TOP / k)
        DrawCell(cell, look, t)
        cell.caption:ClearAllPoints()
        cell.caption:SetPoint("TOP", header, "TOPLEFT", x0 + ((i - 1) * (look.w + GAP) + look.w / 2) * k, -(TOP + look.h * k + 5))
        cell.caption:SetText(cures[t] and (ns.TYPE_LABEL[t] .. ": " .. cures[t]) or ns.TYPE_LABEL[t])
        cell:Show()
        cell.caption:Show()
    end
    for i = #list + 1, #cells do cells[i]:Hide(); cells[i].caption:Hide() end

    if not note then
        note = header:CreateFontString(nil, "OVERLAY")
        DefaultFont(note, 10)
        note:SetPoint("BOTTOM", header, "BOTTOM", 0, 6)
        note:SetTextColor(0.75, 0.75, 0.75)
    end
    local text
    if noCures then
        text = "This character has no cure spells, so no buttons will show on it. Showing an example."
    elseif live then
        text = "Copied from your frame. Test Mode shows the buttons on your real frames."
    else
        text = "No party or raid frame on screen to copy. Playing solo? Turn on Show When Solo in EllesmereUI's party frame settings."
    end
    note:SetText(text)
    local h = TOP + look.h * k + CAPTION + FOOT
    if P.height and P.height ~= h and header:IsVisible() and EllesmereUI.SetContentHeaderHeightSilent then
        EllesmereUI:SetContentHeaderHeightSilent(h)
    end
    P.height = h
end

-- EUI detaches a plugin header's parts whenever it clears it, so build fresh.
function P.Build(frame, w)
    header = frame
    wipe(cells)
    note = nil
    width = w
    P.height = nil
    P.Update()
    return P.height or 110
end
