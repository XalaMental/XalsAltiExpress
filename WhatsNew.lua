-- WhatsNew.lua
-- Xal's AltiExpress
--
-- Template regenerated 2026-10-06 from Xal's Welcome Wagon, which carries
-- the in-game-confirmed layout fix from Roster Roundup / Common Tongue
-- (relative place() chain instead of GetStringHeight math - the old
-- template stacked every bullet on top of itself) and the flush outer
-- border (DrawBorder(f, 1)).
--
-- Shows a "what's new" splash automatically the FIRST time a player logs in
-- after the addon has been updated to a new version - never during normal,
-- unchanged play. Compares the addon's real installed version (read from the
-- .toc at runtime) against the last version this player actually saw, and
-- only pops up when they differ.
--
-- CHANGELOG.md already gets written by hand before every release, in Dev,
-- before Jason ever commits/pushes anything - same moment, update WHATS_NEW
-- below (the "date" field and the intro/sections content) to match. The
-- version NUMBER shown on the splash does NOT need updating here - it's
-- read live from the real installed .toc version, same value used for the
-- update-check itself, so there's only ever one place that can go stale.
local addonName, addonTable = ...
addonTable.WhatsNew = {}
local W = addonTable.WhatsNew
local Brand = addonTable.BrandStyle

-- ── Update this block every release to match CHANGELOG.md ──────
-- (no "version" field here on purpose - see note above)
W.WHATS_NEW = {
    date = "December 14, 2026",
    intro = "Mail things to your other characters in one click, with a preview first. Recipes go to the crafter who still needs them, or to your bank character to sell.",
    sections = {
        { heading = "New", items = {
            "A button on the edge of your mail window opens the next letter: who it goes to and exactly what is in it. One click sends one letter.",
            "It attaches to whichever mail window you are using, the game's own or TradeSkillMaster's.",
            "Auto puts everything for one character in one letter. When more than one of your characters can take something, you click who gets it.",
            "Materials are only offered to crafters with the skill to use them.",
            "Recipes go to a crafter who doesn't know them yet, or to your bank character to sell.",
            "Right-click an item to leave it out of a letter. Shift + right-click to never send it.",
            "Your alts are listed with level, professions and class color.",
            "A minimap button and a settings window.",
        } },
    },
}

-- ── Version check ────────────────────────────────────────────
-- C_AddOns.GetAddOnMetadata is the current namespaced API (available on
-- Retail, MoP Classic, and Classic Era alike since Dragonflight); the bare
-- global is kept as a fallback only, same defensive pattern used elsewhere
-- in Jason's addons for other C_* namespaces.
local function GetInstalledVersion()
    local v
    if C_AddOns and C_AddOns.GetAddOnMetadata then
        v = C_AddOns.GetAddOnMetadata(addonName, "Version")
    elseif _G.GetAddOnMetadata then
        v = _G.GetAddOnMetadata(addonName, "Version")
    end
    -- The .toc's "@project-version@" token only gets replaced with a real
    -- number by the packager, which only runs on an actual tagged release.
    -- Testing straight from local files (no tag pushed) leaves it as this
    -- literal, unsubstituted text - show a friendly fallback instead of the
    -- broken-looking placeholder string.
    if v == "@project-version@" then
        return "dev"
    end
    return v
end

local function BuildFrame(installedVersion)
    local f = CreateFrame("Frame", "XalsAltiExpressWhatsNewFrame", UIParent)
    -- As wide as the text needs: the longest line decides, so bullets sit on one line
    -- where they can (never less than 520, never more than 70% of the screen, where
    -- they wrap), and never taller than most of the screen (a longer list scrolls).
    local scratch = f:CreateFontString(nil, "OVERLAY")
    scratch:SetFont(Brand.BODY_FONT_PATH, 12, "")
    local function TextWidth(text)
        scratch:SetText(text)
        return scratch:GetStringWidth() or 0
    end
    local wanted = 520
    local wd = W.WHATS_NEW or {}
    wanted = math.max(wanted, 60 + TextWidth(wd.intro or ""))
    for _, section in ipairs(wd.sections or {}) do
        for _, item in ipairs(section.items or {}) do
            wanted = math.max(wanted, 76 + TextWidth("-  " .. item))
        end
    end
    scratch:SetText("")
    local FW = math.ceil(math.min(wanted, math.floor((UIParent:GetWidth() or 1920) * 0.7)))
    local MAX_FH = math.floor((UIParent:GetHeight() or 1080) * 0.85)
    f:SetSize(FW, 360) -- placeholder height; set for real below once content is laid out
    -- Distinct default offset + SetToplevel + saved position, per the
    -- suite-wide window rule: a bare SetPoint("CENTER") makes this land on
    -- top of another Xal's addon's window whenever two are open at once.
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if type(XalsAltiExpressDB) == "table" then
            local point, _, relPoint, x, y = self:GetPoint()
            XalsAltiExpressDB.whatsNewPos = { point = point, relPoint = relPoint, x = x, y = y }
        end
    end)
    f:SetClampedToScreen(true)

    local pos = type(XalsAltiExpressDB) == "table" and XalsAltiExpressDB.whatsNewPos or nil
    if pos and pos.point then
        f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        -- Pick an offset no other Xal's addon window uses - check the
        -- registry table in project_addon_visual_brand.md, then add this one.
        f:SetPoint("CENTER", UIParent, "CENTER", -80, 200)
    end

    -- Outer border flush against the window's true edge (inset 1) - the
    -- current family standard, same as Roster Roundup's splash.
    Brand.ApplyBackground(f)
    Brand.DrawBorder(f, 1)

    local data = W.WHATS_NEW
    Brand.Title(f, "What's New", 26, "TOP", f, "TOP", 0, -24)

    local discord = Brand.MakeDiscordLogoLink(f, 84)
    discord:SetPoint("TOPRIGHT", f, "TOPRIGHT", -Brand.SAFE_MARGIN, -Brand.SAFE_MARGIN)

    -- "installedVersion" is the REAL live version (from CheckAndShow), not a
    -- hand-typed field - it always matches whatever actually got tagged.
    local verLine = Brand.FS(f, "Version " .. installedVersion .. (data.date and ("  ·  " .. data.date) or ""),
        Brand.BODY_FONT_PATH, 12, "", Brand.GOLD[1], Brand.GOLD[2], Brand.GOLD[3])
    verLine:SetPoint("TOP", f, "TOP", 0, -58)
    verLine:SetJustifyH("CENTER")

    Brand.DrawHeaderDivider(f, 30, 78, FW - 60)

    -- Same in-game-confirmed fix as Roster Roundup / Common Tongue: no
    -- GetStringHeight() math (it comes back a line short before the first
    -- draw and stacks bullets on top of each other). Each element anchors
    -- its TOPLEFT to the PREVIOUS element's real BOTTOMLEFT, so the game's
    -- own layout places every line under the true wrapped height.
    -- The text lives in a scroll area between the divider and the Close button: the
    -- window grows to fit it, up to MAX_FH, and a longer list scrolls with the wheel.
    local scroll = CreateFrame("ScrollFrame", nil, f)
    -- a styled window is taller by bodyDrop (its header divider and corners take room)
    local drop = Brand.StyleLayout().bodyDrop
    scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 30, -92 - drop)
    scroll:SetSize(FW - 60, 200)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(FW - 60, 1)
    scroll:SetScrollChild(content)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local max = self:GetVerticalScrollRange()
        self:SetVerticalScroll(math.min(max, math.max(0, self:GetVerticalScroll() - delta * 30)))
    end)

    local function WrappedFS(text, width, size, r, g, b)
        local fs = Brand.FS(content, "", Brand.BODY_FONT_PATH, size, "", r, g, b)
        fs:SetWidth(width)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(true)
        fs:SetText(text)
        return fs
    end

    local prev, prevIndent = nil, 30
    local function place(elem, indent, gap)
        if prev then
            elem:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", indent - prevIndent, -gap)
        else
            elem:SetPoint("TOPLEFT", content, "TOPLEFT", indent - 30, 0)
        end
        prev, prevIndent = elem, indent
    end

    if data.intro and data.intro ~= "" then
        place(WrappedFS(data.intro, FW - 60, 12, Brand.BODY_COLOR[1], Brand.BODY_COLOR[2], Brand.BODY_COLOR[3]), 30, 0)
    end

    for _, section in ipairs(data.sections or {}) do
        local head = Brand.FS(content, section.heading, Brand.BODY_FONT_PATH, 13, "OUTLINE",
            Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
        place(head, 30, 16)

        for _, item in ipairs(section.items or {}) do
            place(WrappedFS("-  " .. item, FW - 76, 12, Brand.GOLD[1], Brand.GOLD[2], Brand.GOLD[3]), 36, 8)
        end
    end

    local closeBtn = Brand.MakeCloseButton(f, function() f:Hide() end)
    closeBtn:SetPoint("BOTTOM", f, "BOTTOM", 0, 18)

    -- Relative anchors only resolve to real screen positions after the first
    -- draw - measure one frame after Show() and size the frame from the last
    -- element's TRUE bottom.
    local function FitHeight()
        local top = content:GetTop()
        local lastBottom = prev and prev:GetBottom()
        if top and lastBottom then
            local contentH = math.ceil(top - lastBottom) + 4
            content:SetHeight(contentH)
            -- 92 above the text (title and divider), 64 below it (the Close button)
            local viewH = math.min(contentH, math.max(MAX_FH - 92 - drop - 64, 100))
            scroll:SetHeight(viewH)
            f:SetHeight(math.max(92 + drop + viewH + 64, 180))
            f:SetScale(Brand.ScaleToFit(f, 1)) -- smaller only if this screen is too small for it
        end
    end
    f:SetScript("OnShow", function()
        C_Timer.After(0, FitHeight)
    end)

    return f
end

-- Call this from Engine's Init - checks the version and shows the splash
-- only when it's genuinely changed since this player last saw it.
function W:CheckAndShow()
    local installed = GetInstalledVersion()
    if not installed then return end -- metadata unavailable, don't error, just skip

    -- Uses the addon's account-wide DB - XalsAltiExpressDB - same table every
    -- other saved setting lives in, so no extra SavedVariables entry needs
    -- registering in the .toc.
    local db = _G["XalsAltiExpressDB"]
    if not db then return end

    if db.lastSeenVersion ~= installed then
        db.lastSeenVersion = installed
        -- pcall so a bad edit to WHATS_NEW (typo, missing field) can never
        -- break the rest of the addon's login - worst case, the splash just
        -- silently doesn't show that one time.
        local ok, frame = pcall(BuildFrame, installed)
        if ok and frame then frame:Show() end
    end
end
