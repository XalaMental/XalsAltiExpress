-- Look.lua
-- Xal's AltiExpress - the gray look: its colors, its rounded boxes, and the buttons, check boxes,
-- pick lists and pop-ups that the settings window and the mailbox panel are built from.
local addonName, addonTable = ...
local Brand = addonTable.BrandStyle
local Look = {}
addonTable.Look = Look

local ART = "Interface\\AddOns\\" .. addonName .. "\\Textures\\Look\\"
Look.ART = ART

local HEX = {
    win = "232326", side = "1e1e21", page = "27272b", card = "303035", edge = "57554f", brass = "8c8062",
    text = "b4b4b8", dim = "85858b", head = "c3bba6", wax = "68302d", field = "1d1d20", line = "45454b",
    on = "43403a", lit = "b3a680", quiet = "35353a",
}

function Look.RGB(key)
    local hex = HEX[key]
    return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end
local RGB = Look.RGB

function Look.Fill(parent, color, layer, alpha)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    local r, g, b = RGB(color)
    t:SetColorTexture(r, g, b, alpha or 1)
    return t
end

local FONTS = { body = "BODY_FONT_PATH", bold = "BODY_FONT_PATH_SEMIBOLD", title = "TITLE_FONT_PATH" }

function Look.Text(parent, str, size, color, font)
    local r, g, b = RGB(color or "text")
    local fs = Brand.FS(parent, str or "", Brand[FONTS[font or "body"]], size or 13, "", r, g, b)
    fs:SetJustifyH("LEFT")
    -- remembered here because the game's own reading of a text's font can come back as nonsense
    fs.fontPath, fs.fontSize = Brand[FONTS[font or "body"]], size or 13
    return fs
end

function Look.Color(fs, color)
    local r, g, b = RGB(color)
    fs:SetTextColor(r, g, b, 1)
end

-- ── Rounded boxes: one white 64 px shape cut in nine, tinted ─────
local CORNER = 8
local CUT = { 0, 0.25, 0.75, 1 }

local function Nine(frame, file, layer, sub)
    local parts = {}
    for row = 1, 3 do
        for col = 1, 3 do
            local t = frame:CreateTexture(nil, layer, nil, sub)
            t:SetTexture(ART .. file)
            t:SetTexCoord(CUT[col], CUT[col + 1], CUT[row], CUT[row + 1])
            parts[(row - 1) * 3 + col] = t
        end
    end
    local tl, top, tr, left, mid, right, bl, bottom, br = unpack(parts)
    for _, t in ipairs({ tl, tr, bl, br }) do t:SetSize(CORNER, CORNER) end
    tl:SetPoint("TOPLEFT", frame, "TOPLEFT")
    tr:SetPoint("TOPRIGHT", frame, "TOPRIGHT")
    bl:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT")
    br:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT")
    top:SetPoint("TOPLEFT", tl, "TOPRIGHT"); top:SetPoint("BOTTOMRIGHT", tr, "BOTTOMLEFT")
    bottom:SetPoint("TOPLEFT", bl, "TOPRIGHT"); bottom:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT")
    left:SetPoint("TOPLEFT", tl, "BOTTOMLEFT"); left:SetPoint("BOTTOMRIGHT", bl, "TOPRIGHT")
    right:SetPoint("TOPLEFT", tr, "BOTTOMLEFT"); right:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT")
    mid:SetPoint("TOPLEFT", tl, "BOTTOMRIGHT"); mid:SetPoint("BOTTOMRIGHT", br, "TOPLEFT")
    return parts
end

local function Tint(parts, color)
    local r, g, b = RGB(color)
    for _, t in ipairs(parts) do t:SetVertexColor(r, g, b, 1) end
end

-- Gives a frame a rounded fill and a thin rounded edge; box:Set(fill, edge) recolors it.
function Look.Round(frame, fill, edge)
    local box = { fill = Nine(frame, "Fill", "BACKGROUND", -6), edge = Nine(frame, "Edge", "BORDER", 1) }
    function box:Set(f, e)
        if f then Tint(self.fill, f) end
        if e then Tint(self.edge, e) end
    end
    box:Set(fill, edge)
    return box
end

-- ── Buttons ──────────────────────────────────────────────────────
-- kind: "wax" (the red ones, the default) or "plain". No width: as wide as its words.
function Look.Button(parent, label, width, height, onClick, kind)
    local b = CreateFrame("Button", nil, parent)
    local fill = kind == "plain" and "quiet" or "wax"
    b.box = Look.Round(b, fill, "brass")
    local shine = b:CreateTexture(nil, "HIGHLIGHT")
    shine:SetPoint("TOPLEFT", 3, -3)
    shine:SetPoint("BOTTOMRIGHT", -3, 3)
    shine:SetColorTexture(1, 1, 1, 0.08)
    b.label = Look.Text(b, "", 12, "head", "bold")
    b.label:SetPoint("CENTER")
    b.label:SetShadowOffset(1, -1)
    b:SetFontString(b.label)
    b:SetText(label)
    b:SetSize(width or math.ceil(b.label:GetStringWidth()) + 30, height or 26)
    b:SetScript("OnDisable", function(self)
        self.box:Set("quiet", "edge")
        Look.Color(self.label, "dim")
    end)
    b:SetScript("OnEnable", function(self)
        self.box:Set(fill, "brass")
        Look.Color(self.label, "head")
    end)
    if onClick then b:SetScript("OnClick", onClick) end
    return b
end

function Look.CloseButton(parent, size, onClick)
    local b = Look.Button(parent, "X", size, size, onClick)
    b.label:ClearAllPoints()
    b.label:SetPoint("CENTER", 0.5, 0)
    return b
end

-- A wide dark button that opens a list: words on the left, an arrow on the right.
function Look.Pick(parent, width, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(width, 28)
    Look.Round(b, "field", "edge")
    b.label = Look.Text(b, "", 13)
    b.label:SetPoint("LEFT", b, "LEFT", 12, 0)
    b.label:SetPoint("RIGHT", b, "RIGHT", -26, 0)
    b.label:SetWordWrap(false)
    b:SetFontString(b.label)
    local arrow = b:CreateTexture(nil, "ARTWORK")
    arrow:SetTexture(ART .. "Arrow")
    arrow:SetSize(10, 10)
    arrow:SetPoint("RIGHT", b, "RIGHT", -10, -1)
    arrow:SetVertexColor(RGB("brass"))
    if onClick then b:SetScript("OnClick", onClick) end
    return b
end

-- ── Check boxes and round buttons ────────────────────────────────
function Look.Check(parent, onClick)
    local b = CreateFrame("CheckButton", nil, parent)
    b:SetSize(20, 20)
    Look.Round(b, "field", "brass")
    b:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
    local tick = b:GetCheckedTexture()
    tick:ClearAllPoints()
    tick:SetPoint("TOPLEFT", -2, 2)
    tick:SetPoint("BOTTOMRIGHT", 2, -2)
    tick:SetDesaturated(true)
    tick:SetVertexColor(RGB("head"))
    if onClick then b:SetScript("OnClick", onClick) end
    return b
end

function Look.Radio(parent, onClick)
    local b = CreateFrame("CheckButton", nil, parent)
    b:SetSize(18, 18)
    local back = b:CreateTexture(nil, "BACKGROUND")
    back:SetTexture(ART .. "Disc")
    back:SetAllPoints()
    back:SetVertexColor(RGB("field"))
    local ring = b:CreateTexture(nil, "BORDER")
    ring:SetTexture(ART .. "Ring")
    ring:SetAllPoints()
    ring:SetVertexColor(RGB("brass"))
    b:SetCheckedTexture(ART .. "Disc")
    local dot = b:GetCheckedTexture()
    dot:ClearAllPoints()
    dot:SetPoint("CENTER")
    dot:SetSize(9, 9)
    dot:SetVertexColor(RGB("head"))
    if onClick then b:SetScript("OnClick", onClick) end
    return b
end

function Look.EditBox(parent, width, height)
    local b = CreateFrame("EditBox", nil, parent)
    b:SetSize(width, height or 28)
    b.box = Look.Round(b, "field", "edge")
    b:SetAutoFocus(false)
    b:SetFont(Brand.BODY_FONT_PATH, 12, "")
    b:SetTextColor(RGB("text"))
    b:SetTextInsets(10, 10, 0, 0)
    b:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    b:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    return b
end

-- A small window in the middle of the screen, for questions. Esc closes it.
function Look.Popup(name, width, height)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetSize(width, height)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetPoint("CENTER")
    f:EnableMouse(true)
    Look.Round(f, "card", "brass")
    f.text = Look.Text(f, "", 15, "head", "title")
    f.text:SetPoint("TOP", f, "TOP", 0, -20)
    f.text:SetWidth(width - 40)
    f.text:SetJustifyH("CENTER")
    f.text:SetWordWrap(true)
    f.text:SetSpacing(4)
    if UIMenus then table.insert(UIMenus, name) end
    f:Hide()
    return f
end

-- ── The drop-down list ──────────────────────────────────────────
-- At most ten lines, the mouse wheel for the rest; it closes on a pick, on a second click of
-- its button, on Esc, or when its button goes away. list: { value =, text =, disabled = }
local PickList = {}
Look.PickList = PickList
local ROW, MAX = 22, 10

function PickList.Open(anchor, list, current, onPick)
    local f = PickList.frame
    if not f then
        f = CreateFrame("Frame", "XalsAltiExpressPickList", UIParent)
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:SetClampedToScreen(true)
        f:EnableMouse(true)
        f:EnableMouseWheel(true)
        Look.Round(f, "field", "brass")
        f.rows = {}
        f.Fill = function()
            for i, row in ipairs(f.rows) do
                local o = i <= MAX and f.list[i + f.offset]
                row.entry = o
                if o then
                    row.text:SetText(o.text)
                    row.mark:SetShown(o.value == f.current)
                    row:SetAlpha(o.disabled and 0.45 or 1)
                end
                row:SetShown(o and true or false)
            end
        end
        f:SetScript("OnMouseWheel", function(_, delta)
            f.offset = math.max(0, math.min(math.max(0, #f.list - MAX), f.offset - delta))
            f.Fill()
        end)
        if UIMenus then table.insert(UIMenus, "XalsAltiExpressPickList") end
        f:Hide()
        PickList.frame = f
    end
    if f:IsShown() and f.anchor == anchor then f:Hide() return end
    f.anchor, f.list, f.current, f.onPick, f.offset = anchor, list, current, onPick, 0
    local shown = math.min(#list, MAX)
    for i = 1, shown do
        if not f.rows[i] then
            local row = CreateFrame("Button", nil, f)
            row:SetHeight(ROW)
            row:SetPoint("TOPLEFT", f, "TOPLEFT", 3, -4 - (i - 1) * ROW)
            row:SetPoint("TOPRIGHT", f, "TOPRIGHT", -3, -4 - (i - 1) * ROW)
            row.text = Look.Text(row, "", 13)
            row.text:SetPoint("LEFT", row, "LEFT", 9, 0)
            local hi = row:CreateTexture(nil, "HIGHLIGHT")
            hi:SetAllPoints()
            hi:SetColorTexture(1, 1, 1, 0.08)
            row.mark = Look.Fill(row, "on")
            row.mark:SetAllPoints()
            row:SetScript("OnClick", function(self)
                if not self.entry or self.entry.disabled then return end
                f:Hide()
                f.onPick(self.entry.value)
            end)
            f.rows[i] = row
        end
    end
    f:SetSize(anchor:GetWidth(), math.max(1, shown) * ROW + 8)
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    f.Fill()
    f:Show()
    local top = anchor:GetTop()
    f:SetScript("OnUpdate", function(self)
        if not anchor:IsVisible() or anchor:GetTop() ~= top then self:Hide() end
    end)
end
