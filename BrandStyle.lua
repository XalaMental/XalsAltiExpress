-- BrandStyle.lua
-- Xal's AltiExpress
--
-- Xal's shared visual brand, current as of 2026-09-28: dark indigo solid
-- background + dark brick red as the ONE accent color everywhere - titles,
-- section headers, checkbox/link text, every button label - no separate
-- orange anymore (confirmed 2026-09-25, "everything the same dark red, no
-- exceptions" - a direct correction of an earlier, narrower reading that
-- kept some buttons/headers orange). Borders/dividers use a subtle
-- near-black indigo instead of standing out in the accent color. Buttons
-- are borderless text links, not boxed (confirmed 2026-08-17/18 - "I don't
-- like the blocky look"). Every border/divider line is at least 2px - a 1px
-- line can fail to render reliably depending on UI scale.
--
-- Use these helpers for splash screens, settings panels, and any other
-- custom-drawn frame. Standard interactive controls that AREN'T part of this
-- brand spec (sliders, edit boxes) should still use Blizzard's native
-- templates unless MakeEditBox below is a better fit - only buttons/borders/
-- titles/checkboxes get the custom treatment.
local addonName, addonTable = ...
addonTable.BrandStyle = {}
local Brand = addonTable.BrandStyle

-- ── Colours (r, g, b) ─────────────────────────────────────────
-- Old bronze-gold and the 2026-09-02 burnt-orange default are both kept
-- defined (not deleted or repointed) only in case an addon ever grows an
-- explicit "Classic" style option - neither is used as a default color
-- anywhere below anymore.
Brand.ACCENT = { 0.72, 0.55, 0.22 }   -- warm bronze-gold (Classic only, unused by default)
Brand.ACCENT_ORANGE = { 0.72, 0.30, 0.0 } -- 2026-09-02 default, superseded (unused by default)
Brand.GOLD   = { 0.60, 0.47, 0.30 }   -- secondary/body text tone (still used for muted body copy like item lists)
Brand.BG     = { 0.03, 0.028, 0.06, 1 } -- dark indigo leaning purple (#08070f), fully opaque - solid color, no background image by default

-- Family-wide rollout, confirmed 2026-09-20 (worked out on Xal's Roster
-- Roundup), corrected 2026-09-25 to be the ONE accent color with no
-- exceptions - see project_addon_visual_brand.md:
Brand.HEADER_COLOR = { 0.4078, 0.0784, 0.0902 } -- #681417, dark brick red.
    -- Titles, the header divider, selected sidebar-style links, section
    -- headers, checkbox/slider label text, and every button/link label -
    -- literally everywhere Brand.ACCENT/ACCENT_ORANGE used to be the
    -- default. Do not reach for ACCENT/ACCENT_ORANGE for a new default call
    -- site - only an explicit Classic-flagged one re-tints to those.
Brand.DIVIDER_COLOR = { 0.0627, 0.0627, 0.1255 } -- #101020, near-black indigo.
    -- Every OTHER divider (section/list dividers), plus panel/card edges
    -- (DrawBorder()'s default color) and the outer window border.
Brand.SIDEBAR_UNSELECTED = { 0.196, 0.196, 0.392 } -- #323264, muted blue-gray.
    -- An UNselected link in a standalone window's own sidebar. Selected
    -- uses Brand.HEADER_COLOR above, not white and not accent-orange.
Brand.LINE_THICKNESS = 2 -- minimum for ANY border/divider - never go below this
-- Minimum gap between a panel's true outer edge and the nearest button/text
-- (close buttons especially). DrawBorder()'s line occupies out to 8px in
-- (6px inset + 2px thick) - the FIRST version of this constant was set to
-- exactly 8, which technically cleared the border but left ZERO actual
-- visual gap (content started precisely where the border line ended), so
-- it still read as crammed/touching. Bumped to 14 (a real ~6px of clear
-- space beyond the border) after seeing this live in-game - confirmed
-- 2026-08-09.
Brand.SAFE_MARGIN = 14

-- ── Skin colors ───────────────────────────────────────────────
-- Every color the UI uses comes from one of these tables, and every one is
-- filled IN PLACE by the chosen skin (XalsSkins.lua, the shared family file,
-- via Brand.ApplySkin below). The values written here are only starting
-- points. Anything that needs a color reads it from here when it is built -
-- never hardcode one in a window.
Brand.WINDOW_BG          = Brand.BG                    -- the skin file names it this; same table
Brand.PANEL_COLOR        = { 0.03, 0.028, 0.06 }       -- content area
Brand.TEXT_COLOR         = { 0.4078, 0.0784, 0.0902 }  -- checkbox / slider labels
Brand.BODY_COLOR         = { 0.85, 0.85, 0.85 }        -- plain reading text
Brand.DESC_COLOR         = { 0.62, 0.62, 0.62 }        -- dim description text
Brand.TAB_COLOR          = { 0.588, 0.588, 0.824 }     -- tabs that are not selected
Brand.TAB_SELECTED_COLOR = { 0.8, 0.188, 0.212 }       -- the selected tab
Brand.HOVER_COLOR        = { 1, 1, 1 }                 -- what a link turns under the mouse
Brand.IS_LIGHT           = false                       -- true on a light skin
Brand.INPUT_BG           = { 0.1, 0.1, 0.1, 0.6 }      -- checkbox / text box fill
Brand.INPUT_BG_HOVER     = { 0.18, 0.18, 0.18, 0.75 }
Brand.GOLD               = Brand.BODY_COLOR            -- older name for body text; same table
Brand.SIDEBAR_UNSELECTED = Brand.TAB_COLOR             -- older name for the unselected tab color; same table

-- Brand.ApplySkin(key) copies a skin's palette into the color tables above (that
-- part is XalsSkins.lua's Skins.Apply) and then works out the few colors that
-- are not in the palette but depend on it. It is called once at the end of this
-- file and again at login with the saved choice (Engine.lua). A live change
-- re-applies it and rebuilds the windows (SettingsPanel:ApplySkinLive).
function Brand.ApplySkin(key)
    local Skins = addonTable.Skins
    if Skins and Skins.Apply then
        key = Skins.Apply(Brand, key)
    else
        key = "current"
    end

    -- A card is a raised box: the skin's panel color when that differs from the
    -- window, otherwise the window lightened a little.
    local W, P, card = Brand.BG, Brand.PANEL_COLOR, Brand.CARD_BG
    if math.abs(W[1] - P[1]) + math.abs(W[2] - P[2]) + math.abs(W[3] - P[3]) > 0.01 then
        card[1], card[2], card[3] = P[1], P[2], P[3]
    else
        card[1], card[2], card[3] = W[1] + (1 - W[1]) * 0.07, W[2] + (1 - W[2]) * 0.07, W[3] + (1 - W[3]) * 0.07
    end
    card[4] = 1

    local a, h = Brand.INPUT_BG, Brand.INPUT_BG_HOVER
    if Brand.IS_LIGHT then
        a[1], a[2], a[3], a[4] = 0.78, 0.72, 0.58, 0.7
        h[1], h[2], h[3], h[4] = 0.70, 0.63, 0.48, 0.85
    else
        a[1], a[2], a[3], a[4] = 0.1, 0.1, 0.1, 0.6
        h[1], h[2], h[3], h[4] = 0.18, 0.18, 0.18, 0.75
    end
    return key
end

-- ── T()  ─ solid-colour texture rectangle.
-- x, y measured from the parent's TOP-LEFT corner (y increases downward).
-- Uses PixelUtil so every edge snaps to a whole physical screen pixel -
-- at a non-integer UI Scale (e.g. 71%), a plain SetPoint/SetSize can land
-- a 2px line on a fractional pixel, which the renderer then blurs/dims.
-- Confirmed 2026-08-09: this was making some sidebar tab borders look
-- randomly "less pronounced" than others, reproducibly, at 71% scale.
function Brand.T(parent, x, y, w, h, r, g, b, a, layer)
    local tex = parent:CreateTexture(nil, layer or "ARTWORK")
    PixelUtil.SetPoint(tex, "TOPLEFT", parent, "TOPLEFT", x, -y)
    PixelUtil.SetSize(tex, w, h)
    tex:SetColorTexture(r, g, b, a or 1)
    return tex
end

-- ── FS()  ─ a FontString with a specific font/size/colour.
function Brand.FS(parent, text, fontPath, size, flags, r, g, b)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(fontPath, size, flags or "")
    fs:SetText(text)
    fs:SetTextColor(r, g, b, 1)
    -- Real, confirmed bug (2026-09-22, Roster Roundup): a plain FontString's
    -- own default justification is CENTER, not LEFT. Nearly everything built
    -- with this helper is meant to read left-aligned under its own heading,
    -- so that default gets overridden here once instead of by hand at every
    -- call site (several already forgot to). Brand.Title() below still
    -- explicitly re-sets CENTER afterward for its own use, unaffected.
    fs:SetJustifyH("LEFT")
    return fs
end

-- ── BodyFS()  ─ Brand.FS pre-wired to the body font, with a subtle drop
-- shadow so small body text stays legible over busy backgrounds - added
-- 2026-09-22 (previously reinvented separately, with two different
-- signatures, on Xpedited Routes and Roster Roundup and never ported back
-- into this template).
function Brand.BodyFS(parent, text, size, r, g, b)
    local fs = Brand.FS(parent, text, Brand.BODY_FONT_PATH, size, "", r or 0.85, g or 0.85, b or 0.85)
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 1)
    return fs
end

-- ── Font paths ────────────────────────────────────────────────
-- Header/title font: Cinzel Bold (bundled, SIL OFL). Body/label font: Inter
-- Regular/SemiBold (bundled, SIL OFL) - current go-forward pairing,
-- confirmed 2026-09-19 (Xals Guild Council), matching Quest Compass's
-- floating tracker window. Must ship in this addon's own Fonts/ folder
-- (Fonts/Cinzel-Bold.ttf, Fonts/Inter-Regular.ttf, Fonts/Inter-SemiBold.ttf,
-- plus their LICENSE.txt files) - copy them from an existing addon that
-- already has them (e.g. XalsQuestCompass/Fonts/ or XalsGuildCouncil/Fonts/).
-- NOT Fonts\CustomFont.ttf/FiraSans-Medium.ttf (Simply Sans/Fira Sans) -
-- that was this template's default until 2026-09-19, superseded but still
-- fine to see in older addons that haven't been touched since.
Brand.TITLE_FONT_PATH = "Interface\\AddOns\\XalsAltiExpress\\Fonts\\Cinzel-Bold.ttf"
Brand.BODY_FONT_PATH = "Interface\\AddOns\\XalsAltiExpress\\Fonts\\Inter-Regular.ttf"
Brand.BODY_FONT_PATH_SEMIBOLD = "Interface\\AddOns\\XalsAltiExpress\\Fonts\\Inter-SemiBold.ttf"

-- ── Title()  ─ the branded Simply-Sans-Bold title treatment, with its
-- drop-shadow layer, in one call. Returns the visible (front) fontstring.
function Brand.Title(parent, text, size, anchorPoint, relTo, relPoint, x, y)
    -- Shadow stays pure black regardless of front-layer color (unchanged by
    -- the 2026-09-20 rollout). Front layer uses Brand.HEADER_COLOR now, not
    -- Brand.ACCENT - confirmed as the new default for every window's main
    -- title text. A caller that needs a differently-colored title (e.g. one
    -- explicitly staying "Classic") re-tints the returned fontstring with
    -- :SetTextColor() afterward rather than this function taking a color arg.
    local shadow = Brand.FS(parent, text, Brand.TITLE_FONT_PATH, size, "OUTLINE", 0, 0, 0)
    -- A solid black drop-shadow is heavy on a light skin; fade it there.
    if Brand.IS_LIGHT then shadow:SetAlpha(0.25) end
    PixelUtil.SetPoint(shadow, anchorPoint, relTo, relPoint, x + 4, y - 4)
    shadow:SetJustifyH("CENTER")

    local title = Brand.FS(parent, text, Brand.TITLE_FONT_PATH, size, "OUTLINE",
        Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
    PixelUtil.SetPoint(title, anchorPoint, relTo, relPoint, x, y)
    title:SetJustifyH("CENTER")
    return title
end

-- Unselected label color - Brand.HEADER_COLOR, the one accent color
-- everywhere now (confirmed 2026-09-25), not a separate orange.
local BTN_LABEL_UNSELECTED = Brand.HEADER_COLOR

-- ── MakeButton()  ─ text-link style (confirmed 2026-08-17/18, originated on
-- Xal's Xpedited Routes - "I don't like the blocky look... the link style
-- looks better"). Supersedes the earlier boxed/bordered version entirely -
-- plain text, no fill, no border. Selected vs. normal state is carried
-- entirely by label color/brightness. Call btn:SetSelected(true/false) to
-- toggle white (selected) vs. the unselected dark red.
function Brand.MakeButton(parent, text, w, h, onClick)
    local btn = CreateFrame("Button", nil, parent)
    PixelUtil.SetSize(btn, w, h)

    local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetPoint("CENTER")
    label:SetText(text)
    label:SetTextColor(BTN_LABEL_UNSELECTED[1], BTN_LABEL_UNSELECTED[2], BTN_LABEL_UNSELECTED[3], 1)
    btn.label = label

    -- Default selected/unselected colors are the standard white/orange pair.
    -- A standalone window's own SIDEBAR nav buttons override both to the
    -- family-wide sidebar link colors instead (confirmed 2026-09-20, see
    -- project_addon_visual_brand.md - narrowly scoped to sidebar links only):
    --   btn:SetSelectedColor(unpack(Brand.HEADER_COLOR))
    --   btn:SetUnselectedColor(unpack(Brand.SIDEBAR_UNSELECTED))
    btn.selectedColor = Brand.HOVER_COLOR
    btn.unselectedColor = BTN_LABEL_UNSELECTED

    btn:SetScript("OnEnter", function(self)
        if not self.selected then label:SetTextColor(Brand.HOVER_COLOR[1], Brand.HOVER_COLOR[2], Brand.HOVER_COLOR[3], 1) end
    end)
    btn:SetScript("OnLeave", function(self)
        if not self.selected then
            local c = self.unselectedColor
            label:SetTextColor(c[1], c[2], c[3], 1)
        end
    end)
    if onClick then btn:SetScript("OnClick", onClick) end

    function btn:SetSelected(selected)
        self.selected = selected
        local c = selected and self.selectedColor or self.unselectedColor
        label:SetTextColor(c[1], c[2], c[3], 1)
    end

    function btn:SetSelectedColor(r, g, b)
        self.selectedColor = { r, g, b }
        if self.selected then label:SetTextColor(r, g, b, 1) end
    end

    function btn:SetUnselectedColor(r, g, b)
        self.unselectedColor = { r, g, b }
        if not self.selected then label:SetTextColor(r, g, b, 1) end
    end

    -- Was a border-color hook before the box existed - kept as the same
    -- method name/signature so call sites don't need touching, just now
    -- tints the label itself instead of a border that no longer exists.
    function btn:SetBorderColor(r, g, bC, a)
        label:SetTextColor(r, g, bC, a)
    end

    return btn
end

-- ── MakeTextLink()  ─ a plain text link sized to its own label (sidebar
-- section links, inline "Edit ..." links). Same helper as Xal's Warchest's
-- BrandStyle.lua; `bold` uses the bundled Inter SemiBold, not an OUTLINE flag.
function Brand.MakeTextLink(parent, text, onClick, fontSize, bold)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetHeight(fontSize and (fontSize + 10) or 20)

    local label
    if fontSize then
        label = Brand.FS(btn, text, bold and Brand.BODY_FONT_PATH_SEMIBOLD or Brand.BODY_FONT_PATH,
            fontSize, nil, Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
    else
        label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
        label:SetText(text)
        label:SetTextColor(Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3], 1)
    end
    -- Anchored at its left edge (not its centre): the text can never spill out past the
    -- left of where the link was placed, even before the box has been measured.
    label:SetPoint("LEFT", btn, "LEFT", 4, 0)
    btn.label = label
    btn:SetWidth(math.max(40, label:GetStringWidth() + 8))
    function btn:Remeasure()
        self:SetWidth(math.max(40, label:GetStringWidth() + 8))
    end
    -- The text's width is not known until the font has drawn once, so the box (the
    -- clickable area) is measured again a moment after it is created.
    C_Timer.After(0, function() btn:Remeasure() end)

    btn:SetScript("OnEnter", function() label:SetTextColor(Brand.HOVER_COLOR[1], Brand.HOVER_COLOR[2], Brand.HOVER_COLOR[3], 1) end)
    btn:SetScript("OnLeave", function()
        label:SetTextColor(Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3], 1)
    end)
    btn:SetScript("OnClick", onClick)

    return btn
end

-- ── MakeCloseButton()  ─ text-link style close ("Close" in dark red,
-- brightens to white on hover) - replaces the boxed "X" button. Doesn't set
-- its own anchor point; call sites position it themselves.
-- The scale a window needs so it fits on THIS screen: the player's own scale, brought
-- down only if the window would be bigger than 95% of the screen (a small monitor, or
-- a large UI scale). Never scales a window up, so a wide monitor just has room to spare.
function Brand.ScaleToFit(frame, wanted)
    wanted = wanted or 1
    local sw, sh = UIParent:GetWidth(), UIParent:GetHeight()
    local w, h = frame:GetWidth(), frame:GetHeight()
    if not (sw and sh and w and h) or w <= 0 or h <= 0 then return wanted end
    return math.min(wanted, (sw * 0.95) / w, (sh * 0.95) / h)
end

function Brand.MakeCloseButton(parent, onClick)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(50, 20)

    local label = btn:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    label:SetPoint("CENTER")
    label:SetText("Close")
    label:SetTextColor(Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3], 1)
    btn.label = label

    btn:SetScript("OnEnter", function() label:SetTextColor(Brand.HOVER_COLOR[1], Brand.HOVER_COLOR[2], Brand.HOVER_COLOR[3], 1) end)
    btn:SetScript("OnLeave", function()
        label:SetTextColor(Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3], 1)
    end)
    btn:SetScript("OnClick", onClick or function() parent:Hide() end)

    return btn
end

-- ── MakeLinkButton()  ─ a second, deliberately plain button style for
-- inline quick-toggles (no border/fill). Hover feedback is wired via
-- HookScript, not SetScript, so a call site can still add its own
-- OnEnter/OnLeave (e.g. a tooltip) without one silently overwriting the
-- other.
function Brand.MakeLinkButton(parent)
    local btn = CreateFrame("Button", nil, parent)
    local label = btn:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    label:SetFont(Brand.BODY_FONT_PATH, 12, "")
    label:SetPoint("CENTER")
    btn.label = label

    function btn:SetLabel(text, r, g, b)
        label:SetText(text)
        if r then label:SetTextColor(r, g, b, 1) end
        btn.baseColor = { r or Brand.HEADER_COLOR[1], g or Brand.HEADER_COLOR[2], b or Brand.HEADER_COLOR[3] }
    end

    btn:HookScript("OnEnter", function() label:SetTextColor(Brand.HOVER_COLOR[1], Brand.HOVER_COLOR[2], Brand.HOVER_COLOR[3], 1) end)
    btn:HookScript("OnLeave", function()
        local c = btn.baseColor or Brand.HEADER_COLOR
        label:SetTextColor(c[1], c[2], c[3], 1)
    end)

    return btn
end

-- ── Discord link ──────────────────────────────────────────────
-- The real Discord wordmark logo as the clickable element itself - no
-- separate text label at all (confirmed 2026-09-20, Roster Roundup: "just
-- the logo, no separate text" - a direct correction of the earlier
-- icon+text MakeDiscordLink version, which is retired entirely). Lua can't
-- open a browser directly, so clicking it pops our own copy-a-URL box
-- (Brand.ShowCopyBox below) instead.
Brand.DISCORD_URL = "https://discord.gg/9SwrQDJeCe"

-- Real Discord blurple wordmark art (Discord's own official logo file, not
-- hand-drawn), shipped pre-resized (not a huge original relying on the GPU
-- to minify it at render time - same lesson as the minimap icon technique).
-- Ship Textures/DiscordLogo.png in every new addon's own folder, copied
-- from D:\WoW_Addons\Dev\Assets\Icons\DiscordLogo.png - do NOT re-source or
-- re-download the logo, and do not recolor/distort it per Discord's brand
-- guidelines.
Brand.DISCORD_LOGO_ICON = "Interface\\AddOns\\XalsAltiExpress\\Textures\\DiscordLogo.png"
local DISCORD_LOGO_ASPECT = 42 / 280

function Brand.MakeDiscordLogoLink(parent, width)
    width = width or 140
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(width, width * DISCORD_LOGO_ASPECT)

    local logo = btn:CreateTexture(nil, "ARTWORK")
    logo:SetAllPoints()
    logo:SetTexture(Brand.DISCORD_LOGO_ICON)
    logo:SetAlpha(0.9)
    btn.logo = logo

    btn:SetScript("OnEnter", function() logo:SetAlpha(1) end)
    btn:SetScript("OnLeave", function() logo:SetAlpha(0.9) end)
    btn:SetScript("OnClick", function()
        Brand.ShowCopyBox("Join us on Discord", Brand.DISCORD_URL)
    end)

    return btn
end

-- ── DrawBorder()  ─ single clean line around a frame, in Brand.DIVIDER_COLOR
-- (was Brand.ACCENT/bright orange before the 2026-09-20 rollout - a border
-- that loud read as the wrong kind of emphasis once seen next to the new
-- subtler mockup). Deliberately simple - no corner ornaments or tick marks.
-- Each side is anchored to BOTH ends of that edge (not a fixed x/y/w/h), so
-- it auto-stretches if the frame resizes later - important for anything
-- that grows or shrinks at runtime (a list that adds/removes rows, etc.),
-- not just fixed-size splash screens. Use inset 1 for a standalone window's
-- true outer edge, inset 0 (or the default 6) for a panel/card edge within
-- a page - see project_addon_visual_brand.md for which inset an existing
-- addon's specific border already uses.
function Brand.DrawBorder(f, inset)
    inset = inset or 6
    local thick = Brand.LINE_THICKNESS
    local r, g, b = Brand.DIVIDER_COLOR[1], Brand.DIVIDER_COLOR[2], Brand.DIVIDER_COLOR[3]

    local top = f:CreateTexture(nil, "ARTWORK")
    PixelUtil.SetPoint(top, "TOPLEFT", f, "TOPLEFT", inset, -inset)
    PixelUtil.SetPoint(top, "TOPRIGHT", f, "TOPRIGHT", -inset, -inset)
    PixelUtil.SetHeight(top, thick)
    top:SetColorTexture(r, g, b, 1)

    local bottom = f:CreateTexture(nil, "ARTWORK")
    PixelUtil.SetPoint(bottom, "BOTTOMLEFT", f, "BOTTOMLEFT", inset, inset)
    PixelUtil.SetPoint(bottom, "BOTTOMRIGHT", f, "BOTTOMRIGHT", -inset, inset)
    PixelUtil.SetHeight(bottom, thick)
    bottom:SetColorTexture(r, g, b, 1)

    local left = f:CreateTexture(nil, "ARTWORK")
    PixelUtil.SetPoint(left, "TOPLEFT", f, "TOPLEFT", inset, -inset)
    PixelUtil.SetPoint(left, "BOTTOMLEFT", f, "BOTTOMLEFT", inset, inset)
    PixelUtil.SetWidth(left, thick)
    left:SetColorTexture(r, g, b, 1)

    local right = f:CreateTexture(nil, "ARTWORK")
    PixelUtil.SetPoint(right, "TOPRIGHT", f, "TOPRIGHT", -inset, -inset)
    PixelUtil.SetPoint(right, "BOTTOMRIGHT", f, "BOTTOMRIGHT", -inset, inset)
    PixelUtil.SetWidth(right, thick)
    right:SetColorTexture(r, g, b, 1)

    return top, bottom, left, right
end

-- ── DrawDivider()  ─ the thin section-separator line used between content
-- blocks (feature lists, header bars, etc.) - Brand.DIVIDER_COLOR (was a
-- hardcoded muted brown before the 2026-09-20 rollout).
function Brand.DrawDivider(parent, x, y, width)
    return Brand.T(parent, x, y, width, Brand.LINE_THICKNESS,
        Brand.DIVIDER_COLOR[1], Brand.DIVIDER_COLOR[2], Brand.DIVIDER_COLOR[3], 1)
end

-- ── DrawHeaderDivider()  ─ the ONE divider directly under a window's main
-- title, in Brand.HEADER_COLOR - confirmed 2026-09-20 as its own distinct
-- color, separate from every other divider (which uses DrawDivider above).
-- Do not spread HEADER_COLOR to any other divider without asking first.
function Brand.DrawHeaderDivider(parent, x, y, width)
    return Brand.T(parent, x, y, width, Brand.LINE_THICKNESS,
        Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3], 1)
end

-- ── ApplyCardBackground()  ─ the fill behind a bordered card, a few shades
-- lighter than the window's own background (#08070f -> #151426) so a card
-- reads as a raised box instead of just an outline. Same value and helper
-- as Xal's Reins / Roster Roundup. Sits one sublevel below the default
-- BACKGROUND layer so anything drawn at the default sublevel lands on top.
Brand.CARD_BG = { 0.082, 0.078, 0.149, 1 }

function Brand.ApplyCardBackground(f)
    local bg = f:CreateTexture(nil, "BACKGROUND", nil, -1)
    bg:SetAllPoints()
    bg:SetColorTexture(Brand.CARD_BG[1], Brand.CARD_BG[2], Brand.CARD_BG[3], Brand.CARD_BG[4])
    return bg
end

-- ── ApplyBackground()  ─ the standard opaque near-black frame background.
function Brand.ApplyBackground(f)
    local bg = f:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(Brand.BG[1], Brand.BG[2], Brand.BG[3], Brand.BG[4])
    return bg
end

-- ── ApplyBackgroundImage()  ─ the OLD shared dark-swirl texture art. NOT
-- called by default anymore (2026-09-02) - the new default look is
-- ApplyBackground()'s flat indigo color alone, no image layered on top.
-- Kept here only for an addon that deliberately wants a "Classic" style
-- option matching the old look, or another explicit exception - not for new
-- panels by default. If actually used, copy Textures/PanelBackground.jpg
-- from an existing addon that has it (e.g. XalsXpeditedRoutes/Textures/)
-- into this addon's own Textures/ folder, and call AFTER ApplyBackground so
-- the flat color shows through anywhere the image doesn't cover.
function Brand.ApplyBackgroundImage(f)
    local img = f:CreateTexture(nil, "BORDER")
    img:SetAllPoints(f)
    img:SetTexture("Interface\\AddOns\\XalsAltiExpress\\Textures\\PanelBackground.jpg")
    return img
end

-- ── MakeCheckbox()  ─ hand-drawn checkbox, same reason/technique as
-- MakeButton's hand-drawn border: Blizzard's native UICheckButtonTemplate
-- was found rendering incomplete (missing its bottom edge entirely, not
-- just uneven thickness) in a real in-game screenshot - confirmed
-- 2026-08-12 on Roster Roundup's Options window. Rather than chase why the
-- native template's art is unreliable, this uses the exact same
-- pixel-snapped 4-texture border technique already proven reliable for
-- Brand.MakeButton/DrawBorder, so it can't have a side silently fail to
-- render. This is now the brand standard for checkboxes - stop using
-- UICheckButtonTemplate in new code.
--
-- Usage differs slightly from a native CheckButton: set `cb.OnToggle =
-- function(self) ... end` instead of `cb:SetScript("OnClick", ...)`, since
-- OnClick is used internally to flip the checked state before your handler
-- runs (matching the native behavior where GetChecked() already reflects
-- the NEW state inside OnClick).
-- ── MakeEditBox()  ─ hand-drawn text input, same 4-texture border technique
-- as MakeButton/MakeCheckbox -- no Blizzard InputBoxTemplate art, whose
-- endcap textures render wider than its SetSize (bled fields past the
-- panel's safe margin on Xal's AutoMac, 2026-08-23). Exact, predictable
-- width instead.
function Brand.MakeEditBox(parent, w, h)
    h = h or 22
    local box = CreateFrame("EditBox", nil, parent)
    PixelUtil.SetSize(box, w, h)

    local bg = box:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(unpack(Brand.INPUT_BG))

    local thick = Brand.LINE_THICKNESS
    local r, g, b = Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3]

    local borderTop = box:CreateTexture(nil, "ARTWORK")
    PixelUtil.SetPoint(borderTop, "TOPLEFT", box, "TOPLEFT", 0, 0)
    PixelUtil.SetPoint(borderTop, "TOPRIGHT", box, "TOPRIGHT", 0, 0)
    PixelUtil.SetHeight(borderTop, thick)
    borderTop:SetColorTexture(r, g, b, 1)

    local borderBottom = box:CreateTexture(nil, "ARTWORK")
    PixelUtil.SetPoint(borderBottom, "BOTTOMLEFT", box, "BOTTOMLEFT", 0, 0)
    PixelUtil.SetPoint(borderBottom, "BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
    PixelUtil.SetHeight(borderBottom, thick)
    borderBottom:SetColorTexture(r, g, b, 1)

    local borderLeft = box:CreateTexture(nil, "ARTWORK")
    PixelUtil.SetPoint(borderLeft, "TOPLEFT", box, "TOPLEFT", 0, 0)
    PixelUtil.SetPoint(borderLeft, "BOTTOMLEFT", box, "BOTTOMLEFT", 0, 0)
    PixelUtil.SetWidth(borderLeft, thick)
    borderLeft:SetColorTexture(r, g, b, 1)

    local borderRight = box:CreateTexture(nil, "ARTWORK")
    PixelUtil.SetPoint(borderRight, "TOPRIGHT", box, "TOPRIGHT", 0, 0)
    PixelUtil.SetPoint(borderRight, "BOTTOMRIGHT", box, "BOTTOMRIGHT", 0, 0)
    PixelUtil.SetWidth(borderRight, thick)
    borderRight:SetColorTexture(r, g, b, 1)

    box:SetFont(Brand.BODY_FONT_PATH, 13, "")
    box:SetTextColor(Brand.BODY_COLOR[1], Brand.BODY_COLOR[2], Brand.BODY_COLOR[3], 1)
    box:SetTextInsets(6, 6, 0, 0)
    box:SetAutoFocus(false)

    return box
end

function Brand.MakeCheckbox(parent, size)
    size = size or 22
    local cb = CreateFrame("Button", nil, parent)
    PixelUtil.SetSize(cb, size, size)

    local bg = cb:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(unpack(Brand.INPUT_BG))

    local thick = Brand.LINE_THICKNESS
    local r, g, b = Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3]

    local borderTop = cb:CreateTexture(nil, "ARTWORK")
    PixelUtil.SetPoint(borderTop, "TOPLEFT", cb, "TOPLEFT", 0, 0)
    PixelUtil.SetPoint(borderTop, "TOPRIGHT", cb, "TOPRIGHT", 0, 0)
    PixelUtil.SetHeight(borderTop, thick)
    borderTop:SetColorTexture(r, g, b, 1)

    local borderBottom = cb:CreateTexture(nil, "ARTWORK")
    PixelUtil.SetPoint(borderBottom, "BOTTOMLEFT", cb, "BOTTOMLEFT", 0, 0)
    PixelUtil.SetPoint(borderBottom, "BOTTOMRIGHT", cb, "BOTTOMRIGHT", 0, 0)
    PixelUtil.SetHeight(borderBottom, thick)
    borderBottom:SetColorTexture(r, g, b, 1)

    local borderLeft = cb:CreateTexture(nil, "ARTWORK")
    PixelUtil.SetPoint(borderLeft, "TOPLEFT", cb, "TOPLEFT", 0, 0)
    PixelUtil.SetPoint(borderLeft, "BOTTOMLEFT", cb, "BOTTOMLEFT", 0, 0)
    PixelUtil.SetWidth(borderLeft, thick)
    borderLeft:SetColorTexture(r, g, b, 1)

    local borderRight = cb:CreateTexture(nil, "ARTWORK")
    PixelUtil.SetPoint(borderRight, "TOPRIGHT", cb, "TOPRIGHT", 0, 0)
    PixelUtil.SetPoint(borderRight, "BOTTOMRIGHT", cb, "BOTTOMRIGHT", 0, 0)
    PixelUtil.SetWidth(borderRight, thick)
    borderRight:SetColorTexture(r, g, b, 1)

    -- Texture, not a FontString "X" - a font glyph's CENTER anchor centers
    -- against the font's full line-height box (ascender/descender padding
    -- included), not the glyph's actual ink, so it visually drifts off-true-
    -- center. Blizzard's own checkmark texture centers exactly where told,
    -- no font-metrics guesswork. This superseded the FontString "X" version
    -- 2026-08-13; this template still had the old version until 2026-08-14.
    local check = cb:CreateTexture(nil, "OVERLAY")
    check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    check:SetVertexColor(r, g, b, 1)
    PixelUtil.SetSize(check, size - 4, size - 4)
    check:SetPoint("CENTER", cb, "CENTER", 0, 0)
    check:Hide()

    cb.checked = false
    function cb:SetChecked(state)
        self.checked = state and true or false
        if self.checked then check:Show() else check:Hide() end
    end
    function cb:GetChecked()
        return self.checked
    end

    cb:SetScript("OnEnter", function() bg:SetColorTexture(unpack(Brand.INPUT_BG_HOVER)) end)
    cb:SetScript("OnLeave", function() bg:SetColorTexture(unpack(Brand.INPUT_BG)) end)
    cb:SetScript("OnClick", function(self)
        self:SetChecked(not self.checked)
        if self.OnToggle then self.OnToggle(self) end
    end)

    return cb
end

-- ── MakeSwitch()  ─ a rounded slide switch, used for on/off settings instead of a
-- checkbox (Jason, 2026-11-13: "I don't like checkboxes... toggles look more
-- professional", then "rounded toggles instead of square"). Modeled on the switch
-- in Xal's Xpedited Routes' settings, without its glow art. Same small API as
-- MakeCheckbox - SetChecked, GetChecked and an OnToggle handler (called with the NEW
-- state already applied) - so a call site only swaps the function.
--
-- Rounded the way EllesmereUIMinimap rounds shapes on WoW: Forever: a mask texture
-- (CreateMaskTexture, SetTexture(130937), AddMaskTexture) clips a plain colored
-- texture to a circle. A pill is two such circles for the ends with a rectangle
-- between them; the thumb is one more circle. On, it lights up in the skin's accent.
-- Colors are read from the skin tables each time it is drawn.
local ROUND_MASK = 130937

-- A pill (rounded ends) made of two masked circles and a rectangle, at x, y from the
-- frame's top-left. :SetColor(r, g, b, a) and :SetShown(bool) act on all three parts.
local function NewPill(frame, layer, sub, x, y, w, h)
    local pill = { parts = {} }
    local function Cap(px)
        local t = frame:CreateTexture(nil, layer, nil, sub)
        t:SetSize(h, h)
        t:SetPoint("TOPLEFT", frame, "TOPLEFT", px, -y)
        local m = frame:CreateMaskTexture()
        m:SetTexture(ROUND_MASK)
        m:SetAllPoints(t)
        t:AddMaskTexture(m)
        pill.parts[#pill.parts + 1] = t
    end
    Cap(x)
    Cap(x + w - h)
    local mid = frame:CreateTexture(nil, layer, nil, sub)
    mid:SetPoint("TOPLEFT", frame, "TOPLEFT", x + h / 2, -y)
    mid:SetSize(w - h, h)
    pill.parts[#pill.parts + 1] = mid
    function pill:SetColor(r, g, b, a)
        for _, t in ipairs(self.parts) do t:SetColorTexture(r, g, b, a) end
    end
    function pill:SetShown(shown)
        for _, t in ipairs(self.parts) do t:SetShown(shown) end
    end
    return pill
end

function Brand.MakeSwitch(parent)
    local W, H = 38, 20
    local sw = CreateFrame("Button", nil, parent)
    PixelUtil.SetSize(sw, W, H)

    local edge = NewPill(sw, "BACKGROUND", 0, 0, 0, W, H)
    local inner = NewPill(sw, "BACKGROUND", 1, 2, 2, W - 4, H - 4)
    local lit = NewPill(sw, "ARTWORK", 0, 2, 2, W - 4, H - 4)
    local thumb = sw:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(H - 8, H - 8)
    local thumbMask = sw:CreateMaskTexture()
    thumbMask:SetTexture(ROUND_MASK)
    thumbMask:SetAllPoints(thumb)
    thumb:AddMaskTexture(thumbMask)

    sw.checked = false
    local hover = false
    local function Draw()
        local A, D, B, HV = Brand.HEADER_COLOR, Brand.DESC_COLOR, Brand.BG, Brand.HOVER_COLOR
        local on = sw.checked
        local e = on and A or (hover and HV or D)
        edge:SetColor(e[1], e[2], e[3], 1)
        inner:SetColor(B[1], B[2], B[3], 1)
        thumb:ClearAllPoints()
        if on then
            lit:SetColor(A[1], A[2], A[3], 0.35)
            lit:SetShown(true)
            thumb:SetPoint("RIGHT", sw, "RIGHT", -4, 0)
            thumb:SetColorTexture(A[1], A[2], A[3], 1)
        else
            lit:SetShown(false)
            thumb:SetPoint("LEFT", sw, "LEFT", 4, 0)
            thumb:SetColorTexture(D[1], D[2], D[3], 1)
        end
    end
    Draw()

    function sw:SetChecked(state)
        self.checked = state and true or false
        Draw()
    end
    function sw:GetChecked()
        return self.checked
    end
    sw:SetScript("OnEnter", function() hover = true; Draw() end)
    sw:SetScript("OnLeave", function() hover = false; Draw() end)
    sw:SetScript("OnClick", function(self)
        self:SetChecked(not self.checked)
        if self.OnToggle then self.OnToggle(self) end
    end)
    return sw
end

-- ── ShowContextMenu()  ─ a right-click menu built entirely from brand
-- widgets (bordered background, text-link entries) - NOT Blizzard's
-- UIDropDownMenu/EasyMenu. Confirmed 2026-09-19 (Xals Guild Council): never
-- default to Blizzard's own menu chrome for a context menu - build it
-- ourselves like everything else in this brand.
--
-- options is an array of { label, r, g, b, onClick } - r/g/b optional
-- (defaults to Brand.HEADER_COLOR).
local contextMenu, clickCatcher

function Brand.ShowContextMenu(options)
    if not clickCatcher then
        clickCatcher = CreateFrame("Button", nil, UIParent)
        clickCatcher:SetAllPoints(UIParent)
        clickCatcher:SetFrameStrata("FULLSCREEN")
        clickCatcher:Hide()
    end

    if not contextMenu then
        contextMenu = CreateFrame("Frame", nil, UIParent)
        contextMenu:SetFrameStrata("FULLSCREEN_DIALOG")
        Brand.ApplyBackground(contextMenu)
        Brand.DrawBorder(contextMenu, 4)
        contextMenu.buttons = {}
        contextMenu:Hide()
    end

    local ROW_H, PAD = 22, 10
    local width = 90
    for i, opt in ipairs(options) do
        local btn = contextMenu.buttons[i]
        if not btn then
            btn = Brand.MakeLinkButton(contextMenu)
            btn:SetHeight(ROW_H)
            contextMenu.buttons[i] = btn
        end
        btn:SetLabel(opt.label, opt.r or Brand.HEADER_COLOR[1], opt.g or Brand.HEADER_COLOR[2], opt.b or Brand.HEADER_COLOR[3])
        btn:SetPoint("TOPLEFT", contextMenu, "TOPLEFT", PAD, -PAD - (i - 1) * ROW_H)
        btn:SetScript("OnClick", function()
            clickCatcher:Hide()
            contextMenu:Hide()
            if opt.onClick then opt.onClick() end
        end)
        btn:Show()
        local w = btn.label:GetStringWidth() + 4
        if w > width then width = w end
    end
    for i = #options + 1, #contextMenu.buttons do
        contextMenu.buttons[i]:Hide()
    end
    for _, btn in ipairs(contextMenu.buttons) do btn:SetWidth(width) end

    contextMenu:SetSize(width + PAD * 2, #options * ROW_H + PAD * 2)

    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    contextMenu:ClearAllPoints()
    contextMenu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale, y / scale)

    clickCatcher:Show()
    clickCatcher:SetScript("OnClick", function()
        clickCatcher:Hide()
        contextMenu:Hide()
    end)
    contextMenu:Show()
end

-- ── ShowCopyBox() ────────────────────────────────────────────────
-- Our own copy-a-URL window (used by MakeDiscordLogoLink above, and any
-- other "here's a link, go copy it" need), replacing Blizzard's
-- StaticPopup so it carries the addon's background, border and fonts like
-- every other frame here instead of Blizzard's own dialog chrome.
local copyFrame

function Brand.ShowCopyBox(caption, url)
    if not url or url == "" then return end

    if not copyFrame then
        local f = CreateFrame("Frame", "XalsAltiExpressCopyBox", UIParent)
        f:SetSize(360, 130)
        f:SetPoint("CENTER", UIParent, "CENTER", 0, 220)
        f:SetFrameStrata("FULLSCREEN_DIALOG")
        f:SetToplevel(true)
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f:SetClampedToScreen(true)
        tinsert(UISpecialFrames, "XalsAltiExpressCopyBox")

        Brand.ApplyBackground(f)
        Brand.DrawBorder(f, 1)

        f.caption = Brand.FS(f, "", Brand.TITLE_FONT_PATH, 15, nil,
            Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
        f.caption:SetPoint("TOP", f, "TOP", 0, -Brand.SAFE_MARGIN)
        f.caption:SetJustifyH("CENTER")

        local box = CreateFrame("EditBox", nil, f, "InputBoxTemplate")
        box:SetHeight(22)
        box:SetPoint("TOPLEFT", f, "TOPLEFT", Brand.SAFE_MARGIN + 10, -46)
        box:SetPoint("TOPRIGHT", f, "TOPRIGHT", -Brand.SAFE_MARGIN, -46)
        box:SetAutoFocus(true)
        box:SetFontObject("GameFontHighlightSmall")
        -- Reselect rather than allow edits: this is for copying, not typing.
        box:SetScript("OnTextChanged", function(self)
            if self.locked then return end
            self.locked = true
            self:SetText(f.url or "")
            self:HighlightText()
            self.locked = false
        end)
        box:SetScript("OnEscapePressed", function() f:Hide() end)

        -- Close once the link has actually been copied. There is no
        -- "copied" event, but the EditBox has focus and receives key
        -- events, so Ctrl+C is detectable directly. Checked on key UP so
        -- the copy itself has already happened before the box disappears.
        box:SetScript("OnKeyUp", function(_, key)
            if key == "C" and IsControlKeyDown() then
                f:Hide()
            end
        end)

        f.box = box

        local hint = Brand.FS(f, "Ctrl+C to copy - this closes when you do",
            Brand.BODY_FONT_PATH, 11, nil, Brand.DESC_COLOR[1], Brand.DESC_COLOR[2], Brand.DESC_COLOR[3])
        hint:SetPoint("TOPLEFT", box, "BOTTOMLEFT", 2, -6)

        local close = Brand.MakeCloseButton(f, function() f:Hide() end)
        close:SetPoint("BOTTOM", f, "BOTTOM", 0, Brand.SAFE_MARGIN)

        copyFrame = f
    end

    copyFrame.url = url
    copyFrame.caption:SetText(caption or "Copy this link")
    copyFrame.box.locked = true
    copyFrame.box:SetText(url)
    copyFrame.box.locked = false
    copyFrame:Show()
    copyFrame.box:SetFocus()
    copyFrame.box:HighlightText()
end

-- Drops the two cached popups so they are rebuilt in the new colors the next
-- time they are used (called when the skin changes live).
function Brand.ResetSkinCaches()
    if copyFrame then copyFrame:Hide(); copyFrame = nil end
    if contextMenu then contextMenu:Hide(); contextMenu = nil end
end

-- The load-time default. The saved choice is applied again at login (Engine.lua).
Brand.ApplySkin("indigo")
