-- Sender.lua
-- Xal's AltiExpress - puts a letter together and sends it. One click, one letter.
--
-- Mail calls as Xal's Crafting Consortium and TradeSkillMaster use them on WoW: Forever:
-- C_Container.PickupContainerItem, ClickSendMailItemButton, GetSendMailItem,
-- ClearSendMail, SendMail(recipient, subject, body); the answer comes as MAIL_SEND_SUCCESS
-- or MAIL_FAILED. These calls work the same whichever mail window is showing.
--
-- Safety, checked before packing and again right before sending:
--   * not in combat, a mail window is up, the letter is empty to begin with
--   * the recipient is one of your own characters with a known full name (Forever)
--   * what is attached is exactly what the preview showed
--   * no gold and no cash on delivery in the letter (this addon never sets either)
-- If anything differs, nothing is sent and what was attached goes back to the bags.
local addonName, addonTable = ...
local Sender = addonTable.Sender
local Store = addonTable.Store
local Catalog = addonTable.Catalog
local Host = addonTable.Host

Sender.state = "ready" -- ready, packing, sending

local SEND_WAIT = 15      -- seconds until the game answers
local PACK_TRIES = 20     -- checks (0.1 s apart) that the items arrived in the letter
local POSTAGE = 30        -- copper per item, for the early money check only

local function Say(text)
    Sender.status = text
    if addonTable.Panel then addonTable.Panel:Refresh() end
end
Sender.Say = Say

local function Pending()
    local t, n = {}, 0
    for i = 1, Sender.MaxAttach() do
        local name, itemID, _, count = GetSendMailItem(i)
        if name or itemID then
            t[#t + 1] = { itemID = itemID, count = count or 1 }
            n = n + 1
        end
    end
    return t, n
end

function Sender.MaxAttach()
    return ATTACHMENTS_MAX_SEND or 12
end

function Sender:Busy()
    return self.state ~= "ready"
end

local function Matches(letter)
    local have, n = Pending()
    if n ~= #letter.items then return false end
    local want = {}
    for _, g in ipairs(letter.items) do
        local k = g.itemID .. ":" .. g.count
        want[k] = (want[k] or 0) + 1
    end
    for _, h in ipairs(have) do
        local k = h.itemID .. ":" .. h.count
        if not want[k] or want[k] == 0 then return false end
        want[k] = want[k] - 1
    end
    return true
end

local function Subject(letter)
    local names, seen = {}, {}
    for _, g in ipairs(letter.items) do
        local name = g.recipe and "Recipes" or (g.category and Catalog.BY_KEY[g.category].name or "Items")
        if not seen[name] then seen[name] = true names[#names + 1] = name end
    end
    if letter.gold and letter.gold > 0 then names[#names + 1] = "Gold" end
    local text = "AltiExpress: " .. table.concat(names, ", ")
    return string.sub(text, 1, 64) -- the game's subject box holds 64 characters
end

local function Log(letter, result, detail)
    local db = Store.GetDB()
    local content = {}
    for _, g in ipairs(letter.items) do content[#content + 1] = { id = g.itemID, name = g.name, count = g.count } end
    local me = Store:GetChar(Store:CurrentKey())
    table.insert(db.history, {
        time = date("%Y-%m-%d %H:%M:%S"), from = me and Store:FullName(me) or "?",
        to = Store:FullName(letter.c), result = result, detail = detail, items = content,
        gold = letter.gold,
    })
    while #db.history > 100 do table.remove(db.history, 1) end
end

-- stage "start": the letter must be empty, money included. stage "send": the money in it must be
-- exactly the gold this letter carries (this addon sets it, and only to your own characters).
-- Cash on delivery is never allowed.
local function Check(letter, stage)
    if InCombatLockdown and InCombatLockdown() then return false, "You are in combat." end
    if not Host.frame then return false, "No mail window is open." end
    if not Store:CanMail(letter.key) then return false, "That character can't get mail right now." end
    if C_Mail and C_Mail.IsCommandPending and C_Mail.IsCommandPending() then
        return false, "The mailbox is busy, try again in a moment."
    end
    local money = GetSendMailMoney and GetSendMailMoney() or 0
    local cod = GetSendMailCOD and GetSendMailCOD() or 0
    if cod > 0 then return false, "There is cash on delivery in the letter. Clear it first." end
    if stage == "start" and money > 0 then return false, "There is gold in the letter. Clear it first." end
    if stage == "send" and money ~= (letter.gold or 0) then return false, "The gold in the letter changed." end
    return true
end

-- TradeSkillMaster's Send tab takes every item attached to a letter into its own list and empties
-- the letter again, so our letter never held anything. While one of ours is being packed and sent
-- it stops hearing about attachments; it is listening again a moment after the letter is done.
local ATTACH_EVENT = "MAIL_SEND_INFO_UPDATE"
local quieted = {}

local function QuietTSM()
    if Host.kind ~= "tsm" or not GetFramesRegisteredForEvent then return end
    for _, f in ipairs({ GetFramesRegisteredForEvent(ATTACH_EVENT) }) do
        local name = f.GetName and f:GetName()
        -- the game's own mail frames keep listening
        if not (name and (name:find("^SendMail") or name:find("^MailFrame"))) then
            f:UnregisterEvent(ATTACH_EVENT)
            quieted[f] = true
        end
    end
end

local function RestoreTSM()
    if Sender.state ~= "ready" then return end -- another letter has started
    for f in pairs(quieted) do f:RegisterEvent(ATTACH_EVENT) end
    wipe(quieted)
end

function Sender:Finish(text)
    C_Timer.After(0.5, RestoreTSM)
    self.state = "ready"
    self.letter = nil
    Catalog.Dirty()
    Say(text)
end

function Sender:Abort(reason)
    if ClearCursor then ClearCursor() end
    if ClearSendMail then ClearSendMail() end
    self:Finish(reason)
end

-- The click. `letter` is the one the panel is showing; the plan is worked out again first and
-- must be the same, so you only send what you saw.
function Sender:Send(letter, current)
    if self.state ~= "ready" then return end
    local ok, why = Check(letter, "start")
    if not ok then return Say(why) end
    local _, n = Pending()
    if n > 0 then return Say("The letter already has items in it. Take them out or send it first.") end
    if #letter.items == 0 and not (letter.gold and letter.gold > 0) then return Say("There is nothing to send.") end

    -- The preview must still be today's plan: same items, same places.
    if not current or #current.items ~= #letter.items or current.key ~= letter.key then
        Catalog.Dirty()
        return Say("Your bags changed. Look at the letter again, then click.")
    end
    for i, g in ipairs(letter.items) do
        local o = current.items[i]
        if o.itemID ~= g.itemID or o.count ~= g.count or o.bag ~= g.bag or o.slot ~= g.slot then
            Catalog.Dirty()
            return Say("Your bags changed. Look at the letter again, then click.")
        end
    end
    if GetMoney() < math.max(1, #letter.items) * POSTAGE + (letter.gold or 0) then
        return Say("Not enough gold for that and the postage.")
    end

    self.state = "packing"
    self.letter = letter
    Say("Packing the letter...")
    if ClearCursor then ClearCursor() end
    QuietTSM()

    local slot = 0
    for _, g in ipairs(letter.items) do
        local info = C_Container.GetContainerItemInfo(g.bag, g.slot)
        if not info or info.itemID ~= g.itemID or (info.stackCount or 1) ~= g.count or info.isLocked then
            return self:Abort("Your bags changed while packing. Nothing was sent.")
        end
        slot = slot + 1
        C_Container.PickupContainerItem(g.bag, g.slot)
        ClickSendMailItemButton(slot)
        if CursorHasItem and CursorHasItem() then
            return self:Abort("The game would not take " .. (g.name or "an item") .. ". Nothing was sent.")
        end
    end
    self.tries = 0
    self:WaitForItems()
end

-- The game fills the letter a moment after each click; look until it matches, a few times.
function Sender:WaitForItems()
    if self.state ~= "packing" then return end
    if Matches(self.letter) then return self:Go() end
    self.tries = self.tries + 1
    if self.tries >= PACK_TRIES then
        return self:Abort("The letter did not match what was shown. Nothing was sent.")
    end
    C_Timer.After(0.1, function() Sender:WaitForItems() end)
end

function Sender:Go()
    local letter = self.letter
    local ok, why = Check(letter, "start")
    if not ok then return self:Abort(why) end
    if not Matches(letter) then return self:Abort("The letter changed. Nothing was sent.") end
    local address = Store:MailAddress(letter.c)
    if not address then return self:Abort("No full name known for that character yet.") end
    -- The gold goes in last, only to your own character, and is read back before sending.
    if letter.gold and letter.gold > 0 then
        SetSendMailMoney(letter.gold)
        ok, why = Check(letter, "send")
        if not ok then return self:Abort(why) end
    end
    if SendMailNameEditBox then SendMailNameEditBox:SetText(address) end
    self.state = "sending"
    self.reason = nil
    self.address = address
    self.nr = (self.nr or 0) + 1
    local nr = self.nr
    SendMail(address, Subject(letter), "")
    Say("Sending to " .. address .. "...")
    C_Timer.After(SEND_WAIT, function()
        if Sender.state == "sending" and Sender.nr == nr then
            Log(letter, "unclear")
            Sender:Finish("The game did not answer. Check your Sent mail.")
        end
    end)
end

function Sender:OnSuccess()
    if self.state ~= "sending" then return end
    local letter = self.letter
    Log(letter, "sent")
    local parts = {}
    if #letter.items > 0 then parts[#parts + 1] = #letter.items .. (#letter.items == 1 and " item" or " items") end
    if letter.gold and letter.gold > 0 then parts[#parts + 1] = GetCoinText and GetCoinText(letter.gold, " ") or "gold" end
    local text = "Sent " .. table.concat(parts, " and ") .. " to " .. (self.address or "?") .. "."
    print("|cffff9a3cXal's AltiExpress|r: " .. text)
    if addonTable.Panel and addonTable.Panel.LetterDone then addonTable.Panel:LetterDone() end
    self:Finish(text)
end

function Sender:OnFailed()
    if self.state ~= "sending" then return end
    Log(self.letter, "failed")
    if ClearSendMail then ClearSendMail() end
    local why = self.reason and (" The game says: " .. self.reason) or ""
    self:Finish("The game would not send it to " .. (self.address or "?") .. "." .. why)
end

-- The game's own error line while a letter is on its way (for example "unknown recipient").
local errors = CreateFrame("Frame")
errors:RegisterEvent("UI_ERROR_MESSAGE")
errors:SetScript("OnEvent", function(_, _, message)
    if Sender.state == "sending" and type(message) == "string" and not Store.IsSecret(message) then
        Sender.reason = message
    end
end)

function Sender:OnMailClosed()
    if self.state == "packing" then self:Abort("The mailbox closed. Nothing was sent.") end
    -- A letter already on its way gets its answer anyway.
end
