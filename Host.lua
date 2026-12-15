-- Host.lua
-- Xal's AltiExpress - which mail window is really in use, and where it is.
--
-- AltiExpress attaches to whichever mail window is ACTIVE, never to one that is merely
-- installed. Each check asks the window itself:
--   1. TradeSkillMaster's mail window: TSM_API.IsUIVisible("MAILING") says whether it is up.
--      TSM moves the game's own mail window off the screen while its own is showing and gives
--      its own no public name or handle, so the live frame list is walked for it: every TSM
--      widget carries a `__debug` table and its main window is at least 575x400 (the same
--      method Xal's Crafting Consortium uses; Deal.lua FindTSMMailFrame).
--   2. The game's own mail window (MailFrame), including when another addon only reskins it
--      (EllesmereUI, Baganator and the like keep MailFrame): it counts as active only when it
--      is actually on screen.
--   3. Neither: if the game says a mailbox is open but no window can be found, the player is
--      told once in chat and nothing is drawn.
-- The result is a frame to anchor to, plus a name for it ("tsm" or "blizzard").
local addonName, addonTable = ...
local Host = addonTable.Host
local Store = addonTable.Store

Host.atMailbox = false

local function OnScreen(f)
    if not (f and f.IsShown and f:IsShown()) then return false end
    local ok, l, r, t, b = pcall(function() return f:GetLeft(), f:GetRight(), f:GetTop(), f:GetBottom() end)
    if not ok or type(l) ~= "number" or type(r) ~= "number" or type(t) ~= "number" or type(b) ~= "number" then
        return false
    end
    local w, h = UIParent:GetWidth(), UIParent:GetHeight()
    local scale = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    l, r, t, b = l * scale, r * scale, t * scale, b * scale
    -- At least part of the window is inside the screen.
    return r > 0 and l < w and t > 0 and b < h
end

local function TSMMailingUp()
    if not (TSM_API and TSM_API.IsUIVisible) then return false end
    local ok, vis = pcall(TSM_API.IsUIVisible, "MAILING")
    return ok and vis == true
end

local function FindTSMMailFrame()
    local function IsMain(frame)
        if not frame:IsVisible() or frame:GetParent() ~= UIParent then return false end
        local name = frame:GetName()
        if type(frame.__debug) == "table" or (name and name:find("^TSM_FRAME")) then
            local w, h = frame:GetWidth(), frame:GetHeight()
            return (w and h and w >= 575 and h >= 400) and true or false
        end
        return false
    end
    local frame = EnumerateFrames()
    while frame do
        local ok, found = pcall(IsMain, frame)
        if ok and found then return frame end
        frame = EnumerateFrames(frame)
    end
    return nil
end

local tsmFrame -- remembered while it stays visible, so the frame list is not walked every tick

-- The active mail window: frame, kind. Nil when none can be found.
function Host.Find()
    if TSMMailingUp() then
        if not (tsmFrame and tsmFrame:IsVisible()) then tsmFrame = FindTSMMailFrame() end
        if tsmFrame then return tsmFrame, "tsm" end
        -- TSM says its window is up but it can't be found yet (it appears a frame later).
        return nil, "waiting"
    end
    tsmFrame = nil
    if OnScreen(MailFrame) then return MailFrame, "blizzard" end
    if MailFrame and MailFrame:IsShown() then return nil, "offscreen" end
    return nil, nil
end

-- The frame the panel opens beside: the right-most of the mail window and the letter window
-- the game opens next to it (OpenMailFrame), so neither is covered.
function Host.OuterRight(host, kind)
    if kind == "blizzard" and OpenMailFrame and OpenMailFrame:IsShown() and OnScreen(OpenMailFrame) then
        local a, b = host:GetRight(), OpenMailFrame:GetRight()
        if type(a) == "number" and type(b) == "number" and b > a then return OpenMailFrame end
    end
    return host
end

-- A readout for /xae host: what is showing and what was picked.
function Host.Describe()
    local lines = {}
    lines[#lines + 1] = "mailbox open: " .. tostring(Host.atMailbox)
    lines[#lines + 1] = "TSM installed: " .. tostring(TSM_API ~= nil)
    lines[#lines + 1] = "TSM mail window up: " .. tostring(TSMMailingUp())
    lines[#lines + 1] = "game mail window shown: " .. tostring(MailFrame and MailFrame:IsShown() or false)
        .. ", on screen: " .. tostring(OnScreen(MailFrame))
    local frame, kind = Host.Find()
    lines[#lines + 1] = "attached to: " .. tostring(kind) .. (frame and (" (" .. math.floor(frame:GetWidth() or 0)
        .. "x" .. math.floor(frame:GetHeight() or 0) .. ")") or "")
    return lines
end

-- ── TradeSkillMaster's "Recipient" box ────────────────────────────
-- TSM offers no call for setting who a letter goes to, so the box itself is found (the only
-- 300 by 24 edit box in a 300 wide holder, on its Send tab) and given the name the same way
-- typing does: TSM only takes a change it is told came from the player.
local function Near(a, b) return type(a) == "number" and math.abs(a - b) < 2 end

local function FindRecipientBox(parent)
    for _, child in ipairs({ parent:GetChildren() }) do
        if child:IsVisible() then
            if child:GetObjectType() == "EditBox" and Near(child:GetWidth(), 300) and Near(child:GetHeight(), 24)
                and Near(parent:GetWidth(), 300) then
                return child
            end
            local found = FindRecipientBox(child)
            if found then return found end
        end
    end
    return nil
end

local box, lastAddress

-- Puts the name in TSM's box when its Send tab appears, when the name changes, and when TSM has
-- emptied the box. A name you type there yourself is left alone until then.
function Host.SetTSMRecipient(address)
    if Host.kind ~= "tsm" or not Host.frame or not address then return end
    local shown = box and box:IsVisible()
    if not shown then
        local ok, found = pcall(FindRecipientBox, Host.frame)
        box = ok and found or nil
    end
    if not box or box:HasFocus() then return end
    local text = box:GetText()
    if shown and address == lastAddress and text ~= "" then return end
    lastAddress = address
    if text == address then return end
    box:SetText(address)
    local typed = box:GetScript("OnTextChanged")
    if typed then typed(box, true) end
end

-- ── Following the window ──────────────────────────────────────────
-- The game's window announces itself. TSM's doesn't reliably (closing it fires no event the
-- game sends), so while a mailbox is open the window itself is asked every fifth of a second.
local told = false
local ticker = CreateFrame("Frame")
ticker:Hide()
ticker:SetScript("OnUpdate", function(self, elapsed)
    self.t = (self.t or 0) + elapsed
    if self.t < 0.2 then return end
    self.t = 0
    local frame, kind = Host.Find()
    if frame ~= Host.frame or kind ~= Host.kind then
        Host.frame, Host.kind = frame, kind
        if addonTable.Panel then addonTable.Panel:Refresh() end
    end
    if kind == "tsm" and addonTable.Panel then addonTable.Panel:SyncTSM() end
    if kind == "offscreen" and not told and (GetTime() - (Host.openedAt or 0)) > 2 then
        told = true
        print("|cffff9a3cXal's AltiExpress|r: a mailbox is open but I can't tell which mail window is showing, "
            .. "so there is nothing to attach to. Type /xae host and tell me what it says.")
    end
end)

function Host:OnMailShow()
    Host.atMailbox = true
    Host.openedAt = GetTime()
    told = false
    ticker:Show()
    local frame, kind = Host.Find()
    Host.frame, Host.kind = frame, kind
    if addonTable.Panel then addonTable.Panel:Refresh() end
end

function Host:OnMailClosed()
    Host.atMailbox = false
    Host.frame, Host.kind = nil, nil
    ticker:Hide()
    if addonTable.Panel then addonTable.Panel:Refresh() end
end
