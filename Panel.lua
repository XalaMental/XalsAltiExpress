-- Panel.lua
-- Xal's AltiExpress - the envelope at the mailbox and the panel it opens.
--
-- Both are anchored to the outer right edge of whichever mail window is actually in use
-- (see Host.lua) and move with it. Nothing floats on its own: when no mail window can be
-- found, nothing is drawn. The panel is closed every time a mailbox opens; the envelope opens it.
--
-- The panel wears the addon's gray look (Look.lua). Top to bottom:
--   title, Options
--   mode: One character | Auto
--   One character: Recipient, Send These (a tick per kind), Full stacks only
--   Auto:          one profession per letter, its crafters to click, Keep All when you can use it
--   Next Letter: the items going out (12 slots), "n of N", the items left
--   Gold, status line, the Send button
-- One click sends one letter; what is sent is exactly what the preview showed.
local addonName, addonTable = ...
local Panel = addonTable.Panel
local Store = addonTable.Store
local Catalog = addonTable.Catalog
local Router = addonTable.Router
local Host = addonTable.Host
local Sender = addonTable.Sender
local Look = addonTable.Look
local Brand = addonTable.BrandStyle

local ENVELOPE_ICON = "Interface\\AddOns\\XalsAltiExpress\\MailButton.png" -- the carved stone, mailbox button only
local W = 340 -- the panel stands level with the top of the mail window
local PAD = 20
local INNER = W - PAD * 2
local SLOT, SLOT_GAP, SLOT_COLS = 42, 9, 6
local TICK_ROW = 28
local TOP = 70 -- where the content starts under the header

local button, panel
local open = false
local skip = {}      -- items left out of this visit's letters: "bag:slot:itemID" -> true
local extras = {}    -- single items added by right-click in the bags (One character)
local index = 1      -- which letter of the plan is showing
local letters, summary = {}, {}
local gold = 0       -- copper typed into the Gold box
local done = 0       -- Auto letters sent or kept this visit

local function Db() return Store.GetDB() end

local function Text(parent, text, size, color, font)
    return Look.Text(parent, text, size, color, font)
end
local function ClassName(c)
    local names = LOCALIZED_CLASS_NAMES_MALE
    return (c and c.class and names and names[c.class]) or ""
end

-- How tall a wrapped text really is. The game's own height reading comes back too small while the
-- panel is hidden or just built, which is what stacked texts on top of each other. So the lines are
-- counted here, word by word, on an invisible ruler with the same font, and a little early so the
-- room is never too small.
local ruler
local function TextHeight(fs, text, width, spacing)
    if not ruler then
        ruler = UIParent:CreateFontString(nil, "BACKGROUND", "GameFontNormal")
        ruler:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -3000, 0)
        ruler:SetWordWrap(false)
        ruler:SetAlpha(0)
    end
    -- The ruler wears the font the text was made with (Look.Text noted it); the game's own reading
    -- of a font can come back as nonsense, so it is never asked.
    local size = tonumber(fs.fontSize)
    if not size or size < 1 then size = 12 end
    ruler:SetFont(fs.fontPath or Brand.BODY_FONT_PATH, size, "")
    ruler:SetText("Ag")
    local lineH = ruler:GetStringHeight()
    local lines = 0
    for para in ((text or "") .. "\n"):gmatch("(.-)\n") do
        lines = lines + 1
        local line = ""
        for word in para:gmatch("%S+") do
            local try = line == "" and word or (line .. " " .. word)
            ruler:SetText(try)
            if line ~= "" and ruler:GetStringWidth() > width - 6 then
                lines = lines + 1
                line = word
            else
                line = try
            end
        end
    end
    return lines * lineH + (lines - 1) * (spacing or 0) + 2
end

-- Sets a wrapped text and gives it exactly the height it needs; returns that height.
local function FitText(fs, text, width, spacing)
    fs:SetText(text)
    fs:SetJustifyV("TOP")
    local h = TextHeight(fs, text, width, spacing)
    fs:SetHeight(h)
    return h
end

local function MoneyText(copper)
    if GetCoinText then return GetCoinText(copper, " ") end
    return tostring(copper) .. "c"
end

-- ── Confirmation (first letter ever, and any gold) ────────────────
StaticPopupDialogs["XALTIEXPRESS_CONFIRM"] = {
    text = "%s",
    button1 = YES or "Yes",
    button2 = NO or "No",
    OnAccept = function(_, data) if type(data) == "function" then data() end end,
    timeout = 0,
    whileDead = false,
    hideOnEscape = true,
}

-- ── The envelope ──────────────────────────────────────────────────
local function BuildButton()
    local btn = CreateFrame("Button", "XalsAltiExpressMailButton", UIParent)
    btn:SetSize(52, 52)
    btn:SetFrameStrata("HIGH")
    btn:SetToplevel(true)
    local tex = btn:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints()
    tex:SetTexture(ENVELOPE_ICON)
    btn:SetHighlightTexture("Interface\\Buttons\\ButtonHilight-Square", "ADD")
    btn:SetPushedTexture("Interface\\Buttons\\UI-Quickslot-Depress")
    btn.badge = btn:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    btn.badge:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", -2, 2)
    btn:SetScript("OnClick", function()
        open = not open
        Panel:Refresh()
    end)
    btn:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine("Xal's AltiExpress", 1, 0.82, 0)
        GameTooltip:AddLine("Mail materials, recipes and gear to your other characters.", 1, 1, 1, true)
        GameTooltip:Show()
    end)
    btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return btn
end

-- ── The panel ─────────────────────────────────────────────────────
-- The other characters as a drop-down list, the ones that can't be mailed dimmed.
local function RecipientList()
    local list = {}
    for _, e in ipairs(Store:List()) do
        local why = Store:WhyNot(e.key)
        list[#list + 1] = {
            value = e.key,
            text = Store:ColoredName(e.c) .. "  |cff999999" .. (e.c.level and ("Level " .. e.c.level .. " ") or "")
                .. ClassName(e.c) .. (why and (" - " .. why) or "") .. "|r",
            disabled = not Store:CanMail(e.key),
        }
    end
    return list
end

local function BuildPanel()
    local f = CreateFrame("Frame", "XalsAltiExpressMailPanel", UIParent)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:EnableMouse(true)
    f:SetWidth(W)
    f.top = TOP
    local top = TOP
    panel = f
    Look.Round(f, "win", "brass")

    -- Header
    local envelope = f:CreateTexture(nil, "ARTWORK")
    envelope:SetTexture(Look.ART .. "Envelope")
    envelope:SetSize(50, 50)
    envelope:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -4)
    local title = Text(f, "Xal's AltiExpress", 16, "head", "title")
    title:SetPoint("TOPLEFT", f, "TOPLEFT", 62, -12)
    f.sub = Text(f, "Mail to your alts", 11, "dim")
    f.sub:SetPoint("TOPLEFT", f, "TOPLEFT", 62, -36)
    local close = Look.CloseButton(f, 24, function() open = false; Panel:Refresh() end)
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -9, -8)
    f.options = Look.Button(f, "Options", 66, 20, function() addonTable.SettingsPanel:Open() end)
    f.options:SetPoint("TOPRIGHT", f, "TOPRIGHT", -42, -30)
    local headLine = Look.Fill(f, "edge", "ARTWORK")
    headLine:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -58)
    headLine:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -58)
    headLine:SetHeight(1)

    -- Mode: two round buttons, one lit
    local function Radio(text, x, onClick)
        local b = Look.Radio(f, onClick)
        b:SetPoint("TOPLEFT", f, "TOPLEFT", x, -top)
        local fs = Text(f, text, 13)
        fs:SetPoint("LEFT", b, "RIGHT", 7, 0)
        return b
    end
    f.modeOne = Radio("One character", PAD, function() Db().mode = "one"; index = 1; done = 0; Panel:Refresh() end)
    f.modeAuto = Radio("Auto", PAD + 125, function() Db().mode = "auto"; index = 1; done = 0; Panel:Refresh() end)
    f.modeBank = Radio("Bank", PAD + 205, function() Db().mode = "bank"; index = 1; done = 0; Panel:Refresh() end)

    -- One character: recipient, kinds, full stacks
    local one = CreateFrame("Frame", nil, f)
    one:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(top + 34))
    one:SetSize(W, 10)
    f.one = one
    local rl = Text(one, "Recipient", 13, "head", "bold")
    rl:SetPoint("TOPLEFT", one, "TOPLEFT", PAD, 0)
    one.dd = Look.Pick(one, INNER, function(self)
        Look.PickList.Open(self, RecipientList(), Store:Recipient(), function(key)
            Db().recipient = key
            index = 1
            Panel:Refresh()
        end)
    end)
    one.dd:SetPoint("TOPLEFT", one, "TOPLEFT", PAD, -20)

    local sl = Text(one, "Send These", 13, "head", "bold")
    sl:SetPoint("TOPLEFT", one, "TOPLEFT", PAD, -60)
    one.ticks = {}
    local colW = math.floor(INNER / 2)
    for i, cat in ipairs(Catalog.CATEGORIES) do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local cb = Look.Check(one, function(self)
            Db().ticks[cat.key] = self:GetChecked() and true or false
            index = 1
            Panel:Refresh()
        end)
        cb:SetPoint("TOPLEFT", one, "TOPLEFT", PAD + col * colW, -82 - row * TICK_ROW)
        local t = Text(one, cat.name, 12)
        t:SetPoint("LEFT", cb, "RIGHT", 8, 0)
        t:SetWidth(colW - 36)
        t:SetWordWrap(false)
        one.ticks[cat.key] = cb
    end
    local tickBottom = 82 + math.ceil(#Catalog.CATEGORIES / 2) * TICK_ROW
    one.full = Look.Check(one, function(self)
        Db().fullStacks = self:GetChecked() and true or false
        index = 1
        Panel:Refresh()
    end)
    one.full:SetPoint("TOPLEFT", one, "TOPLEFT", PAD, -(tickBottom + 6))
    local ft = Text(one, "Full stacks only", 12)
    ft:SetPoint("LEFT", one.full, "RIGHT", 8, 0)
    one.height = tickBottom + 6 + 22

    -- Bank: the bank character, and the kinds that stay in your bags
    local bank = CreateFrame("Frame", nil, f)
    bank:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(top + 34))
    bank:SetSize(W, 10)
    f.bank = bank
    local bl = Text(bank, "Bank character", 13, "head", "bold")
    bl:SetPoint("TOPLEFT", bank, "TOPLEFT", PAD, 0)
    bank.dd = Look.Pick(bank, INNER, function(self)
        Look.PickList.Open(self, RecipientList(), Db().bank, function(key)
            Db().bank = key
            index = 1
            Panel:Refresh()
        end)
    end)
    bank.dd:SetPoint("TOPLEFT", bank, "TOPLEFT", PAD, -20)
    local kl = Text(bank, "Keep in your bags", 13, "head", "bold")
    kl:SetPoint("TOPLEFT", bank, "TOPLEFT", PAD, -60)
    bank.ticks = {}
    for i, kind in ipairs(Catalog.BANK_KINDS) do
        local col, row = (i - 1) % 2, math.floor((i - 1) / 2)
        local cb = Look.Check(bank, function(self)
            Db().bankKeep[kind.key] = self:GetChecked() and true or nil
            index = 1
            Panel:Refresh()
        end)
        cb:SetPoint("TOPLEFT", bank, "TOPLEFT", PAD + col * colW, -82 - row * TICK_ROW)
        local t = Text(bank, kind.name, 12)
        t:SetPoint("LEFT", cb, "RIGHT", 8, 0)
        t:SetWidth(colW - 36)
        t:SetWordWrap(false)
        bank.ticks[kind.key] = cb
    end
    bank.height = 82 + math.ceil(#Catalog.BANK_KINDS / 2) * TICK_ROW + 6

    -- Auto: one profession per letter, with the crafters you can click
    local auto = CreateFrame("Frame", nil, f)
    auto:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -(top + 34))
    auto:SetSize(W, 10)
    f.auto = auto
    auto.title = Text(auto, "", 15, "head", "title")
    auto.title:SetPoint("TOPLEFT", auto, "TOPLEFT", PAD, 0)
    auto.title:SetWidth(INNER - 90)
    auto.title:SetWordWrap(true)
    auto.count = Text(auto, "", 12, "dim")
    auto.count:SetPoint("TOPRIGHT", auto, "TOPRIGHT", -PAD, -1)
    auto.count:SetJustifyH("RIGHT")
    auto.names = {}
    -- Next Letter
    local nl = CreateFrame("Frame", nil, f)
    nl:SetWidth(W)
    f.nl = nl
    nl.title = Text(nl, "Next Letter", 13, "head", "bold")
    nl.title:SetPoint("TOPLEFT", nl, "TOPLEFT", PAD, 0)
    nl.next = Look.Button(nl, ">", 26, 22, function() index = index + 1; Panel:Refresh() end)
    nl.next:SetPoint("TOPRIGHT", nl, "TOPRIGHT", -PAD, 4)
    nl.count = Text(nl, "", 12, "dim")
    nl.count:SetPoint("RIGHT", nl.next, "LEFT", -8, 0)
    nl.count:SetJustifyH("RIGHT")
    nl.prev = Look.Button(nl, "<", 26, 22, function() index = math.max(1, index - 1); Panel:Refresh() end)
    nl.prev:SetPoint("RIGHT", nl.count, "LEFT", -8, 0)
    nl.slots = {}
    for i = 1, 12 do
        local s = CreateFrame("Button", nil, nl)
        s:SetSize(SLOT, SLOT)
        local col, row = (i - 1) % SLOT_COLS, math.floor((i - 1) / SLOT_COLS)
        s:SetPoint("TOPLEFT", nl, "TOPLEFT", PAD + col * (SLOT + SLOT_GAP), -26 - row * (SLOT + 8))
        Look.Round(s, "field", "edge")
        s.picture = s:CreateTexture(nil, "ARTWORK")
        s.picture:SetPoint("TOPLEFT", 3, -3)
        s.picture:SetPoint("BOTTOMRIGHT", -3, 3)
        s.picture:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        s.num = s:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
        s.num:SetPoint("BOTTOMRIGHT", s, "BOTTOMRIGHT", -4, 4)
        s:RegisterForClicks("RightButtonUp")
        -- Right-click: leave this one out this time. Shift + right-click: never send it.
        s:SetScript("OnClick", function(self)
            if not self.g or Sender:Busy() then return end
            if IsShiftKeyDown() then
                Store:NeverList()[self.g.itemID] = true
            else
                skip[Router.Key(self.g)] = true
            end
            Catalog.Dirty()
            Panel:Refresh()
        end)
        s:SetScript("OnEnter", function(self)
            if not self.g then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetItemByID(self.g.itemID)
            GameTooltip:AddLine(" ")
            if self.g.reason then GameTooltip:AddLine(self.g.reason, 1, 0.82, 0, true) end
            GameTooltip:AddLine("Right-click: leave it out this time.", 0.7, 0.7, 0.7, true)
            GameTooltip:AddLine("Shift + right-click: never send it from this character.", 0.7, 0.7, 0.7, true)
            GameTooltip:Show()
        end)
        s:SetScript("OnLeave", function() GameTooltip:Hide() end)
        nl.slots[i] = s
    end
    nl.info = Text(nl, "", 11, "dim")
    nl.info:SetWidth(INNER)
    nl.info:SetWordWrap(true)
    nl.info:SetSpacing(3)

    -- Gold: three boxes, each with its coin's color
    local gr = CreateFrame("Frame", nil, f)
    gr:SetSize(W, 24)
    f.gold = gr
    local glabel = Text(gr, "Gold", 13, "head", "bold")
    glabel:SetPoint("LEFT", gr, "LEFT", PAD, 0)
    local function Box(x, w, r, g, b)
        local box = Look.EditBox(gr, w, 24)
        box:SetNumeric(true)
        box:SetMaxLetters(w > 60 and 7 or 2)
        box:SetTextInsets(8, 20, 0, 0)
        box:SetPoint("LEFT", gr, "LEFT", x, 0)
        local coin = box:CreateTexture(nil, "OVERLAY")
        coin:SetTexture(Look.ART .. "Disc")
        coin:SetSize(10, 10)
        coin:SetPoint("RIGHT", box, "RIGHT", -7, 0)
        coin:SetVertexColor(r, g, b)
        box:SetScript("OnTextChanged", function(_, user)
            if not user then return end
            gold = math.max(0, (tonumber(gr.g:GetText()) or 0) * 10000 + (tonumber(gr.s:GetText()) or 0) * 100
                + (tonumber(gr.c:GetText()) or 0))
            Panel:RedrawSend()
        end)
        return box
    end
    gr.g = Box(PAD + 50, 90, 0.66, 0.54, 0.25)
    gr.s = Box(PAD + 147, 60, 0.55, 0.56, 0.58)
    gr.c = Box(PAD + 214, 60, 0.54, 0.35, 0.21)

    f.status = Text(f, "", 11, "head")
    f.status:SetWidth(INNER)
    f.status:SetWordWrap(true)

    f.send = Look.Button(f, "", INNER, 32, function() Panel:SendClick() end)
    f.send.label:SetFont(Brand.TITLE_FONT_PATH, 14, "")
    f.keep = Look.Button(f, "Keep All", INNER, 30, function() Panel:KeepClick() end, "plain")
    f.keep:Hide()
    return f
end

-- ── Drawing ───────────────────────────────────────────────────────
function Panel:RedrawSend()
    if not panel or not panel:IsShown() then return end
    local shown = letters[index]
    local can = shown ~= nil and not Sender:Busy()
    local text
    if not shown then
        text = "Nothing to send"
    else
        text = "Send to " .. (shown.c and (Db().mode ~= "one" and Store:FullName(shown.c) or shown.c.name) or "?")
        if gold > 0 or shown.spare then text = text .. " + gold" end
    end
    panel.send:SetText(text)
    if can then panel.send:Enable() else panel.send:Disable() end
end

local function Plan()
    letters, summary = Router.Plan(skip, extras)
    -- Gold alone is a letter too, to the picked character.
    if #letters == 0 and gold > 0 and Db().mode ~= "auto" then
        local key
        if Db().mode == "bank" then
            key = Db().bank and Store:CanMail(Db().bank) and Db().bank or nil
        else
            key = Store:Recipient()
        end
        if key then
            local c = Store:GetChar(key)
            letters[1] = { key = key, c = c, address = Store:MailAddress(c), items = {} }
        end
    end
    -- Bank mode: the gold above the amount you keep goes with the first letter (or a letter of its
    -- own). A number typed in the Gold boxes is used instead. Postage for every letter stays behind.
    local db = Db()
    if db.mode == "bank" and db.keepGoldOn and gold == 0 and db.bank and Store:CanMail(db.bank) then
        local items = 0
        for _, l in ipairs(letters) do items = items + #l.items end
        local spare = GetMoney() - (db.keepGold or 0) * 10000 - math.max(1, items) * 30
        if spare > 0 then
            if not letters[1] then
                local c = Store:GetChar(db.bank)
                letters[1] = { key = db.bank, c = c, address = Store:MailAddress(c), items = {} }
            end
            letters[1].spare = spare
        end
    end
    if index > #letters then index = math.max(1, #letters) end
end

local function DrawOne(f, db)
    local one = f.one
    local key = Store:Recipient()
    local c = key and Store:GetChar(key)
    one.dd:SetText(c and (Store:ColoredName(c) .. "  |cff999999" .. (c.level and ("Level " .. c.level .. " ") or "")
        .. ClassName(c) .. "|r") or "No other character yet")
    for k, cb in pairs(one.ticks) do cb:SetChecked(db.ticks[k] == true) end
    one.full:SetChecked(db.fullStacks == true)
end

local function DrawBank(f, db)
    local bank = f.bank
    local key = db.bank
    local c = key and Store:GetChar(key)
    bank.dd:SetText(c and (Store:ColoredName(c) .. "  |cff999999" .. (c.level and ("Level " .. c.level .. " ") or "")
        .. ClassName(c) .. "|r") or "Pick your bank character")
    for k, cb in pairs(bank.ticks) do cb:SetChecked(db.bankKeep[k] == true) end
end

-- A name button for the letter showing, lit when it is the one picked.
local function NameButton(auto, i)
    local b = auto.names[i]
    if b then return b end
    b = Look.Button(auto, "", 100, 26, function(self)
        if Sender:Busy() then return end
        Router.picked[self.sig] = self.key
        Panel:Refresh()
    end, "plain")
    auto.names[i] = b
    return b
end
local function DrawAuto(f, db)
    local auto = f.auto
    local shown = letters[index]
    auto.count:SetText(shown and ("Letter " .. (done + index) .. " of " .. (done + #letters)) or "")
    local top = FitText(auto.title, shown and shown.title or (done > 0 and "All done" or "Nothing to send"),
        INNER - 90) + 10
    local x, row, used = 0, 0, 0
    for i, key in ipairs(shown and shown.to or {}) do
        local b = NameButton(auto, i)
        b.key, b.sig = key, shown.sig
        b:SetText(Store:ColoredName(db.chars[key]))
        local w = math.min(INNER, math.max(90, b.label:GetStringWidth() + 24))
        if x > 0 and x + w > INNER then x, row = 0, row + 1 end
        b:SetWidth(w)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", auto, "TOPLEFT", PAD + x, -(top + row * 30))
        if key == shown.key then b.box:Set("on", "lit") else b.box:Set("card", "edge") end
        b:Show()
        x = x + w + 8
        used = i
    end
    for i = used + 1, #auto.names do auto.names[i]:Hide() end
    auto.height = top + (used > 0 and (row + 1) * 30 or 0)
end
function Panel:Redraw()
    local f = panel
    local db = Db()
    Plan()
    local auto = db.mode == "auto"
    local bank = db.mode == "bank"
    f.modeOne:SetChecked(not auto and not bank)
    f.modeAuto:SetChecked(auto)
    f.modeBank:SetChecked(bank)
    f.one:SetShown(not auto and not bank)
    f.auto:SetShown(auto)
    f.bank:SetShown(bank)
    if auto then DrawAuto(f, db) elseif bank then DrawBank(f, db) else DrawOne(f, db) end

    local y = f.top + 40 + (auto and f.auto.height or bank and f.bank.height or f.one.height) + 14
    local shown = letters[index]

    -- Next Letter
    local nl = f.nl
    nl:ClearAllPoints()
    nl:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
    for i = 1, 12 do
        local s, g = nl.slots[i], shown and shown.items[i]
        s.g = g
        if g then
            s.picture:SetTexture(g.icon)
            s.picture:Show()
            s.num:SetText(g.count > 1 and g.count or "")
        else
            s.picture:Hide()
            s.num:SetText("")
        end
    end
    nl.title:SetText(auto and "Items" or "Next Letter")
    nl.count:SetText(not auto and #letters > 0 and (index .. " of " .. #letters) or "")
    nl.prev:SetShown(not auto and #letters > 1)
    nl.next:SetShown(not auto and #letters > 1)
    local total = 0
    for _, l in ipairs(letters) do total = total + #l.items end
    local lines = {}
    if #letters > 0 then
        lines[#lines + 1] = total .. (total == 1 and " item" or " items") .. " in " .. #letters
            .. (#letters == 1 and " letter" or " letters") .. "  -  postage "
            .. MoneyText(math.max(1, shown and #shown.items or 0) * 30)
    elseif bank and not (db.bank and Store:GetChar(db.bank)) then
        lines[#lines + 1] = "Pick your bank character above, and everything you did not tick goes to them."
    elseif bank then
        lines[#lines + 1] = "Nothing to send to the bank."
    elseif not auto and not Store:Recipient() then
        lines[#lines + 1] = "No other character to mail yet. Log onto your alts once, then they appear here."
    else
        lines[#lines + 1] = "Nothing to send from this character."
    end
    if summary.stayFull and summary.stayFull > 0 then
        lines[#lines + 1] = summary.stayFull .. " part stack" .. (summary.stayFull == 1 and "" or "s")
            .. " stay in your bags (full stacks only)."
    end
    for text, n in pairs(summary.noTarget or {}) do lines[#lines + 1] = n .. " held back, " .. text .. "." end
    if shown then
        for _, g in ipairs(shown.items) do
            if g.reason and g.reason:find("^unconfirmed") then lines[#lines + 1] = g.reason .. "." break end
        end
    end
    if shown and shown.spare then
        lines[#lines + 1] = "Spare gold: " .. MoneyText(shown.spare) .. " goes with this letter."
    end
    local slotsH = 26 + 2 * SLOT + 8
    nl.info:ClearAllPoints()
    nl.info:SetPoint("TOPLEFT", nl, "TOPLEFT", PAD, -(slotsH + 8))
    local infoH = FitText(nl.info, table.concat(lines, "\n"), INNER, 3)
    nl:SetHeight(slotsH + 8 + infoH)
    y = y + nl:GetHeight() + 14

    -- Gold
    f.gold:ClearAllPoints()
    f.gold:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -y)
    y = y + 24 + 14

    -- Status and the Send button
    local status = Sender.status or ""
    f.status:ClearAllPoints()
    f.status:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
    if status ~= "" then
        y = y + FitText(f.status, status, INNER) + 10
    else
        f.status:SetText("")
    end
    f.send:ClearAllPoints()
    f.send:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -y)
    y = y + 32
    -- Keep All: only when the character you are playing can use what is in the letter
    local keep = auto and shown ~= nil and shown.keep
    f.keep:ClearAllPoints()
    f.keep:SetPoint("TOPLEFT", f, "TOPLEFT", PAD, -(y + 6))
    f.keep:SetShown(keep and true or false)
    if keep then y = y + 38 end
    y = y + 26

    f:SetHeight(y)
    Panel:RedrawSend()
end

-- Draws, moves or hides everything to match the mail window that is up right now.
function Panel:Refresh()
    local frame, kind = Host.frame, Host.kind
    -- The envelope belongs to the Send Mail tab only: not on the Inbox. (TradeSkillMaster's own
    -- window has its own tabs that the game does not report, so there it stays.)
    local onSend = kind ~= "blizzard" or (SendMailFrame and SendMailFrame:IsShown()) or false
    if not (Host.atMailbox and frame and onSend and Db().mailButton ~= false) then
        if button then button:Hide() end
        if panel then panel:Hide() end
        return
    end
    button = button or BuildButton()
    local outer = Host.OuterRight(frame, kind)
    button:ClearAllPoints()
    button:SetPoint("TOPLEFT", outer, "TOPRIGHT", 4, 0)
    button:Show()

    if not open then
        if panel then panel:Hide() end
        -- the badge shows how many letters are waiting
        letters, summary = Router.Plan(skip, extras)
        button.badge:SetText(#letters > 0 and #letters or "")
        return
    end
    panel = panel or BuildPanel()
    panel:ClearAllPoints()
    panel:SetPoint("TOPLEFT", button, "TOPRIGHT", 8, 0)
    panel:Show()
    Panel:Redraw()
    button.badge:SetText(#letters > 0 and #letters or "")
end

-- TradeSkillMaster's window has its own "Recipient" box: show who the next letter goes to there.
function Panel:SyncTSM()
    if not panel or not panel:IsShown() then return end
    local letter = letters[index]
    local address = letter and letter.address
    if not address and Db().mode ~= "auto" then
        local key = Db().mode == "bank" and Db().bank or Store:Recipient()
        address = key and Store:MailAddress(Store:GetChar(key))
    end
    Host.SetTSMRecipient(address)
end

-- ── The click ─────────────────────────────────────────────────────
function Panel:SendClick()
    local letter = letters[index]
    if not letter or Sender:Busy() then return end
    letter.gold = gold > 0 and gold or letter.spare
    -- The plan is worked out again at the moment of the click; Sender compares it with what was shown.
    Catalog.Dirty()
    local current = letter
    if #letter.items > 0 then
        local fresh = Router.Plan(skip, extras)
        current = fresh[index]
        if current and current.key ~= letter.key then current = nil end
        if current then current.gold = letter.gold end
    end

    local db = Db()
    local function go() Sender:Send(letter, current) end
    local asks = {}
    if not db.askedFirst then
        asks[#asks + 1] = "This is your first letter from Xal's AltiExpress. It sends only to your own characters, "
            .. "one letter per click, exactly what the preview shows, and never cash on delivery."
    end
    if letter.gold then
        asks[#asks + 1] = "Send " .. MoneyText(letter.gold) .. " to " .. Store:FullName(letter.c) .. "?"
    end
    if #asks == 0 then return go() end
    StaticPopup_Show("XALTIEXPRESS_CONFIRM", table.concat(asks, "\n\n") .. "\n\nGo ahead?", nil, function()
        db.askedFirst = true
        go()
    end)
end

-- Keep All: everything in this letter's group stays in your bags this visit, on to the next.
function Panel:KeepClick()
    local letter = letters[index]
    if not letter or not letter.group or Sender:Busy() then return end
    for _, g in ipairs(letter.group) do skip[Router.Key(g)] = true end
    done = done + 1
    Sender.status = "Kept. Nothing was sent."
    Catalog.Dirty()
    Panel:Refresh()
end

-- A letter finished: the gold box is emptied.
function Panel:LetterDone()
    gold = 0
    if Db().mode == "auto" then done = done + 1 end
    if panel then
        local gr = panel.gold
        gr.g:SetText(""); gr.s:SetText(""); gr.c:SetText("")
    end
    wipe(extras)
end

-- ── Right-click in the bags adds a single item ────────────────────
-- With the Send Mail tab showing, the game attaches a right-clicked item to the letter itself.
-- AltiExpress notes it as an extra for the next letter and gives the item back, so what goes out
-- is always the letter shown in the panel.
local function OnBagUse(bag, slot)
    local db = Db()
    if not (Host.atMailbox and open and panel and panel:IsShown() and db.mode == "one") then return end
    if Sender:Busy() or not (SendMailFrame and SendMailFrame:IsShown()) then return end
    if not Store:Recipient() then return end
    for _, g in ipairs(Catalog.Items()) do
        if g.bag == bag and g.slot == slot then
            if not Catalog.Mailable(g) then return end
            extras[Router.Key(g)] = true
            C_Timer.After(0, function()
                if not Sender:Busy() and ClearSendMail then ClearSendMail() end
                Catalog.Dirty()
                Panel:Refresh()
            end)
            return
        end
    end
end

-- ── Tooltip line: the AltiExpress kind of an item ─────────────────
local function TooltipLine(tip, data)
    if not Db().tooltipLine then return end
    local id = data and data.id
    if type(id) ~= "number" or Store.IsSecret(id) then return end
    local d = Catalog.Data(id)
    local text
    if Catalog.IsRecipe(d) then
        text = "Recipe"
    else
        local key = Catalog.CategoryOf(d)
        text = key and Catalog.BY_KEY[key].name
    end
    if text then tip:AddLine("Xal's AltiExpress: " .. text, 1, 0.82, 0) end
end

function Panel:Init()
    -- Switching between Inbox and Send Mail shows or hides the envelope.
    if SendMailFrame and SendMailFrame.HookScript then
        SendMailFrame:HookScript("OnShow", function() Panel:Refresh() end)
        SendMailFrame:HookScript("OnHide", function() Panel:Refresh() end)
    end
    if C_Container and C_Container.UseContainerItem then hooksecurefunc(C_Container, "UseContainerItem", OnBagUse) end
    if UseContainerItem then hooksecurefunc("UseContainerItem", OnBagUse) end
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        pcall(TooltipDataProcessor.AddTooltipPostCall, Enum.TooltipDataType.Item, TooltipLine)
    end
end

-- Show or hide the envelope at the mailbox (/xae panel).
function Panel:Toggle()
    local db = Db()
    db.mailButton = not (db.mailButton ~= false)
    Panel:Refresh()
    return db.mailButton
end

-- Bags changed or a letter finished: draw again if anything is on screen.
local bagsPending = false
function Panel:BagsChanged()
    Catalog.Dirty()
    -- The game sends BAG_UPDATE in bursts; one redraw covers the burst.
    if bagsPending then return end
    bagsPending = true
    C_Timer.After(0.2, function()
        bagsPending = false
        if Host.atMailbox then Panel:Refresh() end
    end)
end

function Panel:OnMailClosed()
    skip = {}
    done = 0
    wipe(Router.picked)
    wipe(extras)
    index = 1
    open = false
    Sender.status = nil
end

-- The family skin does not touch this panel; kept so a skin change in the settings still works.
function Panel:ResetSkin()
    self:Refresh()
end
