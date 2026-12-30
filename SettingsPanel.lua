-- SettingsPanel.lua
-- Xal's AltiExpress - settings.
--
-- The gray look: a header with the winged envelope, the name and a search box, a sidebar of
-- painted icons, and one page per section with its settings in cards. The window keeps one size;
-- a taller page scrolls. Colors and widgets come from Look.lua, the pictures from Textures\Look.
--
-- Two ways in, per the standard: a standalone floating window (the PRIMARY one, opened by /xae)
-- and an entry in Blizzard's own AddOns list (secondary, so it's findable where people expect it).

local addonName, addonTable = ...
local SettingsPanel = addonTable.SettingsPanel
local Brand         = addonTable.BrandStyle
local Look          = addonTable.Look
local PickList      = Look.PickList

-- The addon's account-wide SavedVariables table.
local function GetDB()
    if type(_G["XalsAltiExpressDB"]) ~= "table" then _G["XalsAltiExpressDB"] = {} end
    return _G["XalsAltiExpressDB"]
end

local PANEL_NAME = "Xal's AltiExpress"
local WINDOW_NAME = "XalsAltiExpressOptionsWindow"
local ART = Look.ART

local WIN_W, TOP_H, BODY_H = 720, 92, 540
local NAV_W = 164
local PAGE_W = WIN_W - NAV_W - 3
local CARD_INSET = 17
local CARD_W = PAGE_W - CARD_INSET * 2
local CARD_PAD, CARD_GAP = 16, 12
local INNER = CARD_W - CARD_PAD * 2

local window, rootPanel
local content, scrollFrame, thumb
local sectionButtons = {}
local activeSection = "Home"
local pageCards = {}

local ShowSection -- defined below; the Home cards open pages with it

-- ── Cards ────────────────────────────────────────────────────────
-- Every setting lives in its own card: a title, a thin line under it, then the controls.
-- Everything inside chains off `card.anchor` (the last element added), so FitCard can size the
-- card from that element's real bottom once the page has drawn.
local function NewCard(parent, title)
    local card = CreateFrame("Frame", nil, parent)
    local prev = pageCards[#pageCards]
    if prev then
        card:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -CARD_GAP)
    else
        card:SetPoint("TOPLEFT", parent, "TOPLEFT", CARD_INSET, -16)
    end
    card:SetWidth(CARD_W)
    card:SetHeight(60) -- placeholder; FitCard sets the real height
    Look.Round(card, "card", "edge")

    local t = Look.Text(card, title, 15, "head", "title")
    t:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_PAD, -13)
    local line = Look.Fill(card, "line", "ARTWORK")
    line:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_PAD, -36)
    line:SetSize(INNER, 1)
    card.anchor = line

    pageCards[#pageCards + 1] = card
    return card
end

-- Places `elem` under the card's last element, flush with the card's left padding.
local function Place(card, elem, gap)
    elem:SetPoint("TOPLEFT", card.anchor, "BOTTOMLEFT", 0, -gap)
    card.anchor = elem
end

local function FitCard(card)
    local top, bottom = card:GetTop(), card.anchor and card.anchor:GetBottom()
    if top and bottom then card:SetHeight(math.max(40, (top - bottom) + CARD_PAD)) end
end

-- Wrapped description text.
local function CardDesc(card, text, gap)
    local desc = Look.Text(card, "", 12, "dim")
    desc:SetWidth(INNER)
    desc:SetWordWrap(true)
    desc:SetSpacing(3)
    desc:SetText(text)
    Place(card, desc, gap)
    return desc
end

-- A check box, its words, and a line of explanation under them.
local function CardToggle(card, label, description, getFn, setFn)
    local cb = Look.Check(card, function(self) setFn(self:GetChecked() and true or false) end)
    cb:SetChecked(getFn() and true or false)
    Place(card, cb, 10)
    local text = Look.Text(card, label, 13)
    text:SetPoint("LEFT", cb, "RIGHT", 10, 0)
    text:SetWidth(INNER - 32)
    CardDesc(card, description, 6)
end

-- A button that needs a second click within three seconds, for things that can't be undone.
local function CardConfirmButton(card, label, confirmLabel, onConfirm)
    local btn = Look.Button(card, confirmLabel, nil, 26)
    btn:SetText(label)
    local armed = false
    btn:SetScript("OnClick", function(self)
        if not armed then
            armed = true
            self:SetText(confirmLabel)
            C_Timer.After(3, function()
                armed = false
                self:SetText(label)
            end)
            return
        end
        armed = false
        self:SetText(label)
        onConfirm()
    end)
    Place(card, btn, 10)
end

-- ── A card with a button that drops down a list of choices ─────
-- label: the line above; options(): list of { value =, text = }; get/set read and write the value.
local function CardPick(card, label, options, getFn, setFn)
    local lbl = Look.Text(card, label, 13)
    Place(card, lbl, 10)
    local btn = Look.Pick(card, INNER)
    local function Show()
        local list, current = options(), getFn()
        for _, o in ipairs(list) do
            if o.value == current then btn:SetText(o.text) return end
        end
        btn:SetText(list[1] and list[1].text or "")
    end
    btn:SetScript("OnClick", function(self)
        PickList.Open(self, options(), getFn(), function(v) setFn(v); Show() end)
    end)
    Place(card, btn, 5)
    Show()
end

local function CharOptions(none, filter)
    return function()
        local list = { { value = none.value, text = none.text } }
        for _, e in ipairs(addonTable.Store:List()) do
            if not filter or filter(e) then
                local c = e.c
                local why = addonTable.Store:WhyNot(e.key)
                local text = addonTable.Store:ColoredName(c)
                if why and why ~= "this is you" then text = text .. "  |cff999999(" .. why .. ")|r" end
                list[#list + 1] = { value = e.key, text = text }
            end
        end
        return list
    end
end

local function Refresh()
    addonTable.Panel:Refresh()
end

-- ── Home ─────────────────────────────────────────────────────────
local TILES = {
    { icon = "Crafters", name = "Crafters",       words = "Who makes each profession",    page = "Crafters" },
    { icon = "Bank",     name = "Bank character", words = "Where unneeded recipes go",    page = "Crafters" },
    { icon = "Letters",  name = "Last letters",   words = "What you mailed, and to whom", page = "Letters" },
}

local function BuildHome(parent)
    local page = CreateFrame("Frame", nil, parent)
    page:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    page:SetSize(PAGE_W, 500)

    local hero = page:CreateTexture(nil, "ARTWORK")
    hero:SetTexture(ART .. "Banner")
    hero:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    hero:SetSize(PAGE_W, 270)

    local tag = page:CreateTexture(nil, "OVERLAY")
    tag:SetTexture(ART .. "Tagline")
    tag:SetSize(296, 24)
    tag:SetPoint("TOP", page, "TOP", 0, -232)

    local gap = 12
    local w = math.floor((PAGE_W - 36 - gap * 2) / 3)
    for i, tile in ipairs(TILES) do
        local b = CreateFrame("Button", nil, page)
        b:SetSize(w, 148)
        b:SetPoint("TOPLEFT", page, "TOPLEFT", 18 + (i - 1) * (w + gap), -274)
        local box = Look.Round(b, "card", "edge")
        local icon = b:CreateTexture(nil, "ARTWORK")
        icon:SetTexture(ART .. tile.icon)
        icon:SetSize(68, 68)
        icon:SetPoint("TOP", b, "TOP", 0, -10)
        local name = Look.Text(b, tile.name, 14, "head", "title")
        name:SetPoint("TOP", b, "TOP", 0, -82)
        name:SetJustifyH("CENTER")
        local words = Look.Text(b, tile.words, 11, "dim")
        words:SetPoint("TOP", b, "TOP", 0, -104)
        words:SetWidth(w - 14)
        words:SetJustifyH("CENTER")
        words:SetWordWrap(true)
        b:SetScript("OnEnter", function() box:Set("quiet", "brass") end)
        b:SetScript("OnLeave", function() box:Set("card", "edge") end)
        b:SetScript("OnClick", function() ShowSection(tile.page) end)
    end

    local intro = Look.Text(page, "AltiExpress puts a panel on your mail window. You see the next letter first, "
        .. "and one click sends one letter.", 12, "dim")
    intro:SetPoint("TOP", page, "TOP", 0, -440)
    intro:SetWidth(PAGE_W - 70)
    intro:SetJustifyH("CENTER")
    intro:SetWordWrap(true)
    intro:SetSpacing(3)
end

-- The mailable items in your bags as a drop-down list, narrowed by the search text.
local function BagOptions(text, leaveOut)
    text = (text or ""):lower()
    local byID, found = {}, {}
    for _, g in ipairs(addonTable.Catalog.ReadFresh()) do
        if g.name and addonTable.Catalog.Mailable(g) and not leaveOut[g.itemID]
            and (text == "" or g.name:lower():find(text, 1, true)) then
            local e = byID[g.itemID]
            if not e then
                e = { itemID = g.itemID, name = g.name, icon = g.icon, count = 0 }
                byID[g.itemID] = e
                found[#found + 1] = e
            end
            e.count = e.count + g.count
        end
    end
    table.sort(found, function(a, b) return a.name < b.name end)
    local options = {}
    for _, e in ipairs(found) do
        options[#options + 1] = {
            value = e.itemID,
            text = (e.icon and ("|T" .. e.icon .. ":16|t ") or "") .. e.name .. "  |cff999999x" .. e.count .. "|r",
        }
    end
    if #options == 0 then
        options[1] = { value = false, text = "No matching item in your bags", disabled = true }
    end
    return options
end

-- ── Do not send ──────────────────────────────────────────────────
local neverKey -- whose list the card is showing

local function BuildNever(card)
    local db = GetDB()
    local store = addonTable.Store
    if not (neverKey and db.chars[neverKey]) then neverKey = store:CurrentKey() end
    local list = store:NeverList(neverKey)

    CardDesc(card, "What a character never mails, in any mode. Each character has its own list. "
        .. "At the mailbox, Shift + right-click an item in the letter does the same.", 10)
    CardPick(card, "Character",
        function()
            local chars = {}
            for key, c in pairs(db.chars) do chars[#chars + 1] = { value = key, text = store:ColoredName(c), name = c.name } end
            table.sort(chars, function(a, b) return (a.name or "") < (b.name or "") end)
            return chars
        end,
        function() return neverKey end,
        function(key) neverKey = key; SettingsPanel:Reshow() end)

    local searchLabel = Look.Text(card, "Search your bags", 13)
    Place(card, searchLabel, 10)
    local search = Look.EditBox(card, INNER, 28)
    Place(card, search, 5)
    local add = Look.Pick(card, INNER)
    add:SetText("Add an item from your bags")
    Place(card, add, 8)
    add:SetScript("OnClick", function(self)
        PickList.Open(self, BagOptions(search:GetText(), list), nil, function(id)
            if not id then return end
            list[id] = true
            Refresh()
            SettingsPanel:Reshow()
        end)
    end)

    local function Name(id)
        return (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or ("item " .. id)
    end
    -- one line per item, with the button that lets it be mailed again
    local function Rows(from, note)
        local ids = {}
        for id in pairs(from) do ids[#ids + 1] = id end
        table.sort(ids)
        for _, id in ipairs(ids) do
            local label = Look.Text(card, Name(id) .. note, 13)
            label:SetWidth(INNER - 100)
            Place(card, label, 14)
            local remove = Look.Button(card, "Remove", 80, 22, function()
                from[id] = nil
                Refresh()
                SettingsPanel:Reshow()
            end)
            remove:SetPoint("RIGHT", label, "LEFT", INNER, 0)
        end
    end
    Rows(list, "")
    Rows(db.never, "  |cff999999(every character)|r")
    if not next(list) and not next(db.never) then CardDesc(card, "Nothing on this list.", 10) end
end

-- ── Auto ─────────────────────────────────────────────────────────
-- Auto mode plans every letter from the active profile: item rules first, then recipes, then
-- each kind going to the crafter set for it.
local function BuildRouting(parent)
    local db = GetDB()
    local store = addonTable.Store

    local p = store:Profile()

    local rules = NewCard(parent, "Single items")
    CardDesc(rules, "Give one item its own place, whatever kind it is. Type part of its name to narrow the list, "
        .. "then pick it from the items in your bags.", 10)
    local searchLabel = Look.Text(rules, "Search your bags", 13)
    Place(rules, searchLabel, 10)
    local search = Look.EditBox(rules, INNER, 28)
    Place(rules, search, 5)
    local pickItem = Look.Pick(rules, INNER)
    pickItem:SetText("Pick an item from your bags")
    Place(rules, pickItem, 8)
    pickItem:SetScript("OnClick", function(self)
        local text = (search:GetText() or ""):lower()
        local byID, found = {}, {}
        for _, g in ipairs(addonTable.Catalog.ReadFresh()) do
            if g.name and addonTable.Catalog.Mailable(g) and not p.rules[g.itemID]
                and (text == "" or g.name:lower():find(text, 1, true)) then
                local e = byID[g.itemID]
                if not e then
                    e = { itemID = g.itemID, name = g.name, icon = g.icon, count = 0 }
                    byID[g.itemID] = e
                    found[#found + 1] = e
                end
                e.count = e.count + g.count
            end
        end
        table.sort(found, function(a, b) return a.name < b.name end)
        local options = {}
        for _, e in ipairs(found) do
            options[#options + 1] = {
                value = e.itemID,
                text = (e.icon and ("|T" .. e.icon .. ":16|t ") or "") .. e.name .. "  |cff999999x" .. e.count .. "|r",
            }
        end
        if #options == 0 then
            options[1] = { value = false, text = "No matching item in your bags", disabled = true }
        end
        PickList.Open(self, options, nil, function(id)
            if not id then return end
            p.rules[id] = "keep"
            Refresh()
            SettingsPanel:Reshow()
        end)
    end)
    local ids = {}
    for id in pairs(p.rules) do ids[#ids + 1] = id end
    table.sort(ids)
    local base = CharOptions({ value = "keep", text = "Stays in my bags" })
    for _, id in ipairs(ids) do
        local name = (C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id)) or ("item " .. id)
        CardPick(rules, name,
            function()
                local list = base()
                list[#list + 1] = { value = "remove", text = "Remove this rule" }
                return list
            end,
            function() return p.rules[id] or "keep" end,
            function(v)
                if v == "remove" then p.rules[id] = nil; Refresh(); SettingsPanel:Reshow()
                else p.rules[id] = v; Refresh() end
            end)
    end

    BuildNever(NewCard(parent, "Do not send"))

    local bank = NewCard(parent, "Bank character")
    CardDesc(bank, "Recipes nobody needs go here, to sell on the auction house. It is also who Bank mode mails everything to. Click to change.", 10)
    CardPick(bank, "Bank character",
        CharOptions({ value = false, text = "None" }),
        function() return db.bank or false end,
        function(v) db.bank = v or nil; Refresh() end)

    local opts = NewCard(parent, "Rules")
    CardToggle(opts, "Full stacks only",
        "Part stacks stay in your bags, so you don't mail a handful of leftovers. Recipes ignore this.",
        function() return db.fullStacks ~= false end,
        function(on) db.fullStacks = on; Refresh() end)
    CardToggle(opts, "Send recipes to the right crafter",
        "A recipe in your bags goes to a character who has that profession and doesn't know it yet. "
        .. "If that character hasn't been scanned yet it goes there anyway and the letter says so. "
        .. "If everyone with the profession knows it, it goes to your bank character.",
        function() return db.recipeRouting ~= false end,
        function(on) db.recipeRouting = on; Refresh() end)
    CardToggle(opts, "Offer better gear to your characters",
        "In Auto, armor in your bags that beats what one of your characters is wearing is offered to them. "
        .. "Their gear is noted when you log onto them. Armor and cloaks only.",
        function() return db.gearUpgrade ~= false end,
        function(on) db.gearUpgrade = on; Refresh() end)
    CardToggle(opts, "Send spare gold to your bank",
        "In Bank mode, the gold above the amount below goes to your bank character with the next letter. "
        .. "It asks before it sends.",
        function() return db.keepGoldOn == true end,
        function(on) db.keepGoldOn = on; Refresh() end)
    local keepLabel = Look.Text(opts, "Each character keeps this much gold", 13)
    Place(opts, keepLabel, 10)
    local keepBox = Look.EditBox(opts, 120, 28)
    keepBox:SetNumeric(true)
    keepBox:SetMaxLetters(7)
    keepBox:SetText(tostring(db.keepGold or 0))
    keepBox:SetScript("OnTextChanged", function(self, user)
        local n = user and tonumber(self:GetText())
        if n then db.keepGold = n; Refresh() end
    end)
    Place(opts, keepBox, 5)
end

-- ── "Does this crafter have a specialization yet?" ───────────────
local specPopup
local function AskSpec(key, prof)
    local store = addonTable.Store
    local c = store:GetChar(key)
    local list = store.SPECS[prof]
    -- nothing to ask when the game has already said, or you already answered
    if not (c and list) or store:SpecOf(key, prof) then return end
    local f = specPopup
    if not f then
        f = Look.Popup("XalsAltiExpressSpecPopup", 320, 200)
        f.buttons = {}
        specPopup = f
    end
    f.text:SetText("Does " .. store:ColoredName(c) .. " have a " .. prof .. " specialization yet?")
    local choices = {}
    for _, s in ipairs(list) do choices[#choices + 1] = { key = s.key, name = s.name } end
    choices[#choices + 1] = { key = "none", name = "Not yet" }
    -- the game's height reading is a line short before the first draw, so leave room for three lines
    local y = 20 + math.max(f.text:GetStringHeight() or 0, 54) + 14
    for i, choice in ipairs(choices) do
        local b = f.buttons[i]
        if not b then
            b = Look.Button(f, choice.name, 220, 28)
            f.buttons[i] = b
        end
        b:SetText(choice.name)
        b:ClearAllPoints()
        b:SetPoint("TOP", f, "TOP", 0, -y)
        b:SetScript("OnClick", function()
            store:SetSpec(key, prof, choice.key)
            f:Hide()
            addonTable.Panel:Refresh()
            SettingsPanel:Reshow()
        end)
        b:Show()
        y = y + 33
    end
    for i = #choices + 1, #f.buttons do f.buttons[i]:Hide() end
    f:SetHeight(y + 14)
    f:Show()
end

-- ── Removing an alt: three "are you sure" steps ─────────────────
local FORGET_QUESTIONS = { "Are you sure?", "Really sure?", "Now are you positive?" }
local forgetPopup
local function AskForget(key)
    local store = addonTable.Store
    local c = store:GetChar(key)
    if not c then return end
    local f = forgetPopup
    if not f then
        f = Look.Popup("XalsAltiExpressForgetPopup", 320, 150)
        f.yes = Look.Button(f, "Yes", 130, 28)
        f.yes:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 18)
        f.no = Look.Button(f, "No", 130, 28, function() f:Hide() end)
        f.no:SetPoint("BOTTOMLEFT", f, "BOTTOM", 6, 18)
        forgetPopup = f
    end
    local step = 1
    local function Show()
        f.text:SetText(FORGET_QUESTIONS[step] .. "\n\nRemove " .. store:ColoredName(c))
    end
    f.yes:SetScript("OnClick", function()
        step = step + 1
        if step <= #FORGET_QUESTIONS then return Show() end
        f:Hide()
        store:Forget(key)
        addonTable.Panel:Refresh()
        SettingsPanel:Reshow()
    end)
    Show()
    f:Show()
end

-- ── Crafters ─────────────────────────────────────────────────────
local function BuildCrafters(parent)
    local db = GetDB()
    local store = addonTable.Store
    local professions, seen = {}, {}
    for _, e in ipairs(store:List()) do
        for _, p in ipairs(e.c.professions or {}) do
            if not seen[p.name] then seen[p.name] = true professions[#professions + 1] = p.name end
        end
    end
    table.sort(professions)

    local intro = NewCard(parent, "Crafters")
    if #professions == 0 then
        CardDesc(intro, "No professions are recorded yet. Log onto your crafters once and they appear here.", 10)
        BuildRouting(parent)
        return
    end
    CardDesc(intro, "Pick who makes each profession; a profession can have more than one. In Auto mode, its letter at "
        .. "the mailbox names them and you click who gets it.", 10)
    for _, prof in ipairs(professions) do
        local card = NewCard(parent, prof)
        local picked = store:Crafters(prof)
        local taken = {}
        for _, key in ipairs(picked) do taken[key] = true end
        for i, key in ipairs(picked) do
            local chars = CharOptions({ value = false, text = "Remove this crafter" },
                function(e) return e.key == key or not taken[e.key] end)
            CardPick(card, #picked > 1 and ("Crafter " .. i) or "Crafter", chars,
                function() return key end,
                function(v)
                    store:SetCrafter(prof, key, v or nil)
                    Refresh()
                    SettingsPanel:Reshow()
                    if v and v ~= key then AskSpec(v, prof) end
                end)
            if store.SPECS[prof] then
                local c = db.chars[key]
                if store:DetectedSpec(c, prof) then
                    for _, s in ipairs(store.SPECS[prof]) do
                        if s.key == store:DetectedSpec(c, prof) then CardDesc(card, "Specialization: " .. s.name, 6) end
                    end
                else
                    CardPick(card, "Specialization",
                        function()
                            local list = { { value = "none", text = "Not yet" } }
                            for _, s in ipairs(store.SPECS[prof]) do list[#list + 1] = { value = s.key, text = s.name } end
                            return list
                        end,
                        function() return store:SpecOf(key, prof) or "none" end,
                        function(v) store:SetSpec(key, prof, v); Refresh() end)
                end
            end
        end
        CardPick(card, #picked == 0 and "Crafter" or "Add another",
            CharOptions({ value = false, text = #picked == 0 and "Not picked" or "Add another crafter" },
                function(e) return not taken[e.key] end),
            function() return false end,
            function(v)
                if not v then return end
                store:SetCrafter(prof, nil, v)
                Refresh()
                SettingsPanel:Reshow()
                AskSpec(v, prof)
            end)
    end
    local chars = NewCard(parent, "Your characters")
    local lines = {}
    for _, e in ipairs(store:List()) do
        local c = e.c
        local profs = {}
        for _, p in ipairs(c.professions or {}) do
            profs[#profs + 1] = p.name .. (c.scanned and c.scanned[p.name] and "" or " |cff999999(not scanned)|r")
        end
        local why = store:WhyNot(e.key)
        lines[#lines + 1] = store:ColoredName(c) .. "  " .. (c.level and ("level " .. c.level) or "")
            .. (#profs > 0 and ("  " .. table.concat(profs, ", ")) or "")
            .. (why and why ~= "this is you" and ("  |cffc98a55" .. why .. "|r") or "")
    end
    CardDesc(chars, #lines > 0 and table.concat(lines, "\n") or "No characters yet.", 10)
    CardDesc(chars, "A profession is scanned when you open its window once on that character.", 8)
    BuildRouting(parent)
end

-- ── Letters ──────────────────────────────────────────────────────
local function BuildLetters(parent)
    local history = GetDB().history or {}
    local card = NewCard(parent, "Last letters")
    if #history == 0 then
        CardDesc(card, "No letters yet.", 10)
        return
    end
    local lines = {}
    for i = #history, math.max(1, #history - 14), -1 do
        local h = history[i]
        local what = #h.items .. (#h.items == 1 and " item" or " items")
        if h.gold and h.gold > 0 then what = what .. " + " .. (GetCoinText and GetCoinText(h.gold, " ") or h.gold) end
        lines[#lines + 1] = h.time .. "  " .. tostring(h.from) .. " to " .. tostring(h.to) .. "  " .. what
            .. "  " .. tostring(h.result)
    end
    CardDesc(card, table.concat(lines, "\n"), 10)
end

-- ── Minimap ──────────────────────────────────────────────────────
local function BuildMinimap(parent)
    local card = NewCard(parent, "Minimap button")
    CardToggle(card, "Show the minimap button",
        "Adds a button to the minimap that opens these settings.",
        function() return addonTable.MinimapButton:IsShown() end,
        function(shown) addonTable.MinimapButton:SetShown(shown) end)
end

-- ── General ──────────────────────────────────────────────────────
local function BuildGeneral(parent)
    local db = GetDB()
    local card = NewCard(parent, "What's New")
    CardToggle(card, "Show What's New after an update",
        "The window that lists what changed appears once, the first time you log in after the addon updates.",
        function() return db.whatsNew ~= false end,
        function(on) db.whatsNew = on end)
    local tip = NewCard(parent, "Tooltips")
    CardToggle(tip, "Show the AltiExpress kind in item tooltips",
        "Adds a line to an item's tooltip saying which kind it is, for example Herbs or Recipe.",
        function() return db.tooltipLine ~= false end,
        function(on) db.tooltipLine = on end)
    local exp = NewCard(parent, "Mail running out")
    CardToggle(exp, "Warn me about mail running out",
        "A line in chat when you log in, naming any character with items or money in the mail that is about "
        .. "to run out. A character is noted each time you open the mailbox on it.",
        function() return db.expiryWarn ~= false end,
        function(on) db.expiryWarn = on end)
    CardPick(exp, "Warn when this much time is left",
        function()
            return { { value = 1, text = "1 day" }, { value = 3, text = "3 days" }, { value = 7, text = "7 days" } }
        end,
        function() return db.expiryDays or 3 end,
        function(v) db.expiryDays = v end)
end

-- ── Data ─────────────────────────────────────────────────────────
local SETTING_KEYS = { "whatsNew", "fullStacks", "recipeRouting", "tooltipLine", "mode", "bankKeep", "expiryWarn", "expiryDays", "gearUpgrade", "keepGoldOn", "keepGold" }

local function BuildData(parent)
    local db = GetDB()
    local store = addonTable.Store
    local pc = NewCard(parent, "Profile")
    CardDesc(pc, "A profile holds your single-item rules (one item always goes to one character). "
        .. "Click the line to pick a profile; Auto uses the one shown here.", 10)
    CardPick(pc, "Profile in use",
        function()
            local list = {}
            for _, name in ipairs(store:ProfileNames()) do list[#list + 1] = { value = name, text = name } end
            return list
        end,
        function() return db.profile end,
        function(v) db.profile = v; Refresh(); SettingsPanel:Reshow() end)
    local nameBox = Look.EditBox(pc, INNER - 130, 28)
    nameBox:SetMaxLetters(24)
    Place(pc, nameBox, 10)
    local add = Look.Button(pc, "Add profile", 122, 28, function()
        if store:AddProfile(nameBox:GetText()) then Refresh(); SettingsPanel:Reshow() end
    end)
    add:SetPoint("LEFT", nameBox, "RIGHT", 8, 0)
    CardConfirmButton(pc, "Delete this profile", "Click again to delete it", function()
        if store:RemoveProfile(db.profile) then Refresh(); SettingsPanel:Reshow() end
    end)

    local alts = NewCard(parent, "Your alts")
    CardDesc(alts, "Remove one you have deleted or no longer use, along with its professions, recipes and "
        .. "where things were set to go to it. It comes back if you log onto it again.", 10)
    local here, any = store:CurrentKey(), false
    for _, e in ipairs(store:List()) do
        local key, c = e.key, e.c
        if key ~= here then
            any = true
            local row = CreateFrame("Frame", nil, alts)
            row:SetSize(INNER, 40)
            -- ColoredName puts the name in its class color
            local name = Look.Text(row, store:ColoredName(c), 14, "text", "bold")
            name:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -4)
            local profs = {}
            for _, p in ipairs(c.professions or {}) do profs[#profs + 1] = p.name end
            local about = Look.Text(row, (c.level and ("Level " .. c.level .. "  -  ") or "")
                .. (#profs > 0 and table.concat(profs, ", ") or "No professions recorded"), 12, "dim")
            about:SetPoint("BOTTOMLEFT", row, "BOTTOMLEFT", 0, 4)
            about:SetWidth(INNER - 104)
            about:SetWordWrap(false)
            local remove = Look.Button(row, "Remove", 90, 26, function() AskForget(key) end)
            remove:SetPoint("RIGHT", row, "RIGHT", 0, 0)
            local rule = Look.Fill(row, "line", "ARTWORK")
            rule:SetPoint("BOTTOMLEFT")
            rule:SetPoint("BOTTOMRIGHT")
            rule:SetHeight(1)
            Place(alts, row, 6)
        end
    end
    if not any then CardDesc(alts, "No other characters yet.", 8) end

    local reset = NewCard(parent, "Settings")
    CardDesc(reset, "Puts the switches on these pages back to how they came. Your characters and crafters are not touched.", 10)
    CardConfirmButton(reset, "Reset settings", "Click again to reset", function()
        for _, key in ipairs(SETTING_KEYS) do db[key] = nil end
        addonTable.Store.GetDB()
        addonTable.Panel:Refresh()
        SettingsPanel:Reshow()
    end)
end

-- words: what the search box can find on that page
local SECTIONS = {
    { name = "Home",     build = BuildHome,     words = "home" },
    { name = "Crafters", build = BuildCrafters, words = "crafters profession specialization your characters single items rules do not never send bank character full stacks recipes" },
    { name = "Letters",  build = BuildLetters,  words = "last letters history sent" },
    { name = "General",  build = BuildGeneral,  words = "general what's new update tooltips item kind mail expire running out warning" },
    { name = "Minimap",  build = BuildMinimap,  words = "minimap button" },
    { name = "Data",     build = BuildData,     words = "data profile your alts remove delete forget reset settings" },
}

-- ── Showing a page ───────────────────────────────────────────────
local function ClearContent()
    wipe(pageCards)
    for _, child in ipairs({ content:GetChildren() }) do
        child:Hide()
        child:SetParent(nil)
    end
end

-- The thin bar at the page's right edge, only when there is more than fits.
local function DrawThumb()
    local range = scrollFrame.range or 0
    if range <= 0 then thumb:Hide() return end
    local view = scrollFrame:GetHeight()
    local size = math.max(30, view * view / (view + range))
    thumb:SetHeight(size)
    thumb:ClearAllPoints()
    thumb:SetPoint("TOPRIGHT", scrollFrame, "TOPRIGHT", -5,
        -(view - size) * (scrollFrame:GetVerticalScroll() / range))
    thumb:Show()
end

-- Cards are sized to their contents, then the page to its lowest card.
local function Measure()
    if not window or not content then return end
    for _, card in ipairs(pageCards) do FitCard(card) end
    C_Timer.After(0, function()
        local top = content:GetTop()
        if not top then return end
        local lowest
        for _, child in ipairs({ content:GetChildren() }) do
            if child:IsShown() and child:GetBottom() then
                lowest = math.min(lowest or child:GetBottom(), child:GetBottom())
            end
        end
        if not lowest then return end
        local total = (top - lowest) + (activeSection == "Home" and 0 or 16)
        local view = scrollFrame:GetHeight()
        content:SetHeight(math.max(1, total))
        scrollFrame.range = math.max(0, total - view)
        if scrollFrame:GetVerticalScroll() > scrollFrame.range then scrollFrame:SetVerticalScroll(scrollFrame.range) end
        DrawThumb()
    end)
end

local function SetTabSelected(btn, selected)
    btn.selected = selected
    btn.back:SetShown(selected)
    btn.mark:SetShown(selected)
    Look.Color(btn.label, selected and "head" or "dim")
end

ShowSection = function(name)
    activeSection = name
    for key, btn in pairs(sectionButtons) do
        SetTabSelected(btn, key == name)
    end
    if PickList.frame then PickList.frame:Hide() end
    ClearContent()
    scrollFrame:SetVerticalScroll(0)
    scrollFrame.range = 0
    thumb:Hide()
    for _, section in ipairs(SECTIONS) do
        if section.name == name then
            section.build(content)
            C_Timer.After(0, Measure)
            return
        end
    end
end

-- ── The window ───────────────────────────────────────────────────
local function Line(f, color)
    return Look.Fill(f, color, "ARTWORK")
end

local function BuildHeader(f)
    local envelope = f:CreateTexture(nil, "ARTWORK", nil, 2)
    envelope:SetTexture(ART .. "Envelope")
    envelope:SetSize(76, 76)
    envelope:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -8)

    local title = f:CreateTexture(nil, "ARTWORK", nil, 2)
    title:SetTexture(ART .. "Title")
    title:SetSize(285, 30)
    title:SetPoint("TOPLEFT", f, "TOPLEFT", 98, -21)

    local wings = f:CreateTexture(nil, "ARTWORK", nil, 2)
    wings:SetTexture(ART .. "Wings")
    wings:SetSize(320, 20)
    wings:SetPoint("TOPLEFT", f, "TOPLEFT", 100, -60)

    local line = Line(f, "edge")
    line:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -TOP_H)
    line:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -TOP_H)
    line:SetHeight(1)

    local close = Look.CloseButton(f, 30, function() f:Hide() end)
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -30)

    local box = Look.EditBox(f, 180, 28)
    box:SetPoint("TOPRIGHT", f, "TOPRIGHT", -54, -31)
    local hint = Look.Text(box, "Search settings", 12, "dim")
    hint:SetPoint("LEFT", box, "LEFT", 10, 0)
    box:SetScript("OnTextChanged", function(self, byUser)
        local word = (self:GetText() or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
        hint:SetShown(self:GetText() == "")
        if not byUser or word == "" then return end
        for _, section in ipairs(SECTIONS) do
            if section.words:find(word, 1, true) then
                if section.name ~= activeSection then ShowSection(section.name) end
                return
            end
        end
    end)
end

local function BuildTab(f, i, section)
    local tab = CreateFrame("Button", nil, f)
    tab:SetSize(NAV_W - 4, 56)
    tab:SetPoint("TOPLEFT", f, "TOPLEFT", 3, -(TOP_H + 12) - (i - 1) * 56)

    tab.back = Look.Fill(tab, "quiet", "BORDER")
    tab.back:SetAllPoints()
    tab.mark = Look.Fill(tab, "brass", "ARTWORK")
    tab.mark:SetPoint("TOPLEFT")
    tab.mark:SetPoint("BOTTOMLEFT")
    tab.mark:SetWidth(3)

    local icon = tab:CreateTexture(nil, "OVERLAY")
    icon:SetTexture(ART .. section.name)
    icon:SetSize(42, 42)
    icon:SetPoint("LEFT", tab, "LEFT", 9, 0)

    tab.label = Look.Text(tab, section.name, 14, "dim", "title")
    tab.label:SetPoint("LEFT", tab, "LEFT", 60, 0)

    tab:SetScript("OnEnter", function(self)
        if not self.selected then Look.Color(self.label, "head") end
    end)
    tab:SetScript("OnLeave", function(self)
        if not self.selected then Look.Color(self.label, "dim") end
    end)
    tab:SetScript("OnClick", function() ShowSection(section.name) end)
    return tab
end

local function BuildWindow()
    if window then return window end

    local f = CreateFrame("Frame", WINDOW_NAME, UIParent)
    tinsert(UISpecialFrames, WINDOW_NAME)
    f:SetSize(WIN_W, TOP_H + BODY_H)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        GetDB().optionsPos = { point = point, relPoint = relPoint, x = x, y = y }
    end)
    f:SetScript("OnHide", function()
        if PickList.frame then PickList.frame:Hide() end
    end)
    f:SetClampedToScreen(true)

    -- Distinct default offset so this can't land on top of another Xal's addon's window.
    local pos = GetDB().optionsPos
    if pos and pos.point then
        f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 80, 0)
    end

    Look.Round(f, "win", "brass")

    local side = Look.Fill(f, "side", "BORDER", 1)
    side:SetPoint("TOPLEFT", f, "TOPLEFT", 3, -TOP_H)
    side:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 3, 3)
    side:SetWidth(NAV_W - 3)
    local back = Look.Fill(f, "page", "BORDER", 1)
    back:SetPoint("TOPLEFT", f, "TOPLEFT", NAV_W, -TOP_H)
    back:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -3, 3)
    local split = Line(f, "edge")
    split:SetPoint("TOPLEFT", f, "TOPLEFT", NAV_W - 1, -TOP_H)
    split:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", NAV_W - 1, 2)
    split:SetWidth(1)

    BuildHeader(f)

    for i, section in ipairs(SECTIONS) do
        sectionButtons[section.name] = BuildTab(f, i, section)
    end

    local discordLogo = Brand.MakeDiscordLogoLink(f, 110)
    discordLogo:SetPoint("BOTTOM", f, "BOTTOMLEFT", NAV_W / 2, 18)

    scrollFrame = CreateFrame("ScrollFrame", nil, f)
    scrollFrame:SetPoint("TOPLEFT", f, "TOPLEFT", NAV_W, -(TOP_H + 1))
    scrollFrame:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -3, 4)
    scrollFrame.range = 0
    scrollFrame:EnableMouseWheel(true)
    scrollFrame:SetScript("OnMouseWheel", function(self, delta)
        self:SetVerticalScroll(math.min(self.range, math.max(0, self:GetVerticalScroll() - delta * 48)))
        DrawThumb()
    end)
    content = CreateFrame("Frame", nil, scrollFrame)
    content:SetWidth(PAGE_W)
    content:SetHeight(1)
    scrollFrame:SetScrollChild(content)

    local bar = CreateFrame("Frame", nil, f)
    bar:SetAllPoints(scrollFrame)
    bar:SetFrameLevel(scrollFrame:GetFrameLevel() + 20)
    thumb = Look.Fill(bar, "edge", "OVERLAY")
    thumb:SetWidth(3)
    thumb:Hide()

    f:Hide()
    window = f
    ShowSection(activeSection)
    f:SetScale(Brand.ScaleToFit(f, 1)) -- smaller only if this screen is too small for it
    return f
end

-- The AddOns-list entry. Points people at the standalone window rather than
-- duplicating controls in two places.
local function BuildCanvasPanel()
    if rootPanel then return rootPanel end

    local panel = CreateFrame("Frame")
    panel.name = PANEL_NAME

    local title = Look.Text(panel, PANEL_NAME, 22, "head", "title")
    title:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)

    local blurb = Look.Text(panel, "Adds a panel to your mail window that mails herbs, ore, cloth, recipes and gear to your other characters, one click per letter, with a preview first.", 13)
    blurb:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
    blurb:SetPoint("RIGHT", panel, "RIGHT", -16, 0)
    blurb:SetWordWrap(true)

    local open = Look.Button(panel, "Open Xal's AltiExpress options", 260, 28, function()
        SettingsPanel:Open()
    end)
    open:SetPoint("TOPLEFT", blurb, "BOTTOMLEFT", 0, -20)

    rootPanel = panel
    return panel
end

function SettingsPanel:Init()
    BuildCanvasPanel()

    if Settings and Settings.RegisterCanvasLayoutCategory then
        local category = Settings.RegisterCanvasLayoutCategory(rootPanel, rootPanel.name)
        category.ID = rootPanel.name
        Settings.RegisterAddOnCategory(category)
        SettingsPanel.category = category
    end
end

-- Redraws the open settings page (after a choice was picked).
function SettingsPanel:Reshow()
    if window and window:IsShown() then ShowSection(activeSection) end
end

function SettingsPanel:Open()
    local f = BuildWindow()
    if f:IsShown() then
        f:Hide()
    else
        f:Show()
        ShowSection(activeSection)
    end
end
