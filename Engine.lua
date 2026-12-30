-- Engine.lua
-- Xal's AltiExpress - startup, saved variables, and the events that keep the
-- character list, the recipe lists and the mailbox panel current while you play.

local addonName, addonTable = ...
local Engine = addonTable.Engine

local frame = CreateFrame("Frame")
local ready = false

-- Runs one step under pcall: a step that fails is said once in chat (with its error)
-- and never stops the steps after it, above all the one that saves this character.
local told = {}
local function Step(label, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        Engine.lastError = label .. ": " .. tostring(err)
        if not told[label] then
            told[label] = true
            print("|cffff9a3cXal's AltiExpress|r: " .. label .. " failed: " .. tostring(err))
        end
    end
    return ok
end

local function EnsureDB()
    local db = addonTable.Store.GetDB()
    -- Skin (colors for every window; see XalsSkins.lua). Applied here, before any window is built.
    if db.skin == nil then db.skin = "indigo" end
    db.skin = addonTable.BrandStyle.ApplySkin(db.skin)
    -- Style (the shape of every window; see XalsStyles.lua). Glow is the default.
    db.style = addonTable.BrandStyle.ApplyStyle(db.style)
end

local function SaveThisCharacter()
    Step("saving this character", addonTable.Store.Record, addonTable.Store)
end

-- Skill and level events come in bursts; one write covers the burst.
local recordPending = false
local function ScheduleRecord()
    if recordPending then return end
    recordPending = true
    C_Timer.After(1, function()
        recordPending = false
        SaveThisCharacter()
        Step("refreshing", addonTable.Panel.Refresh, addonTable.Panel)
    end)
end

function Engine:Init()
    Step("starting", EnsureDB)


    -- This character goes in first, before anything that could fail. The game often hasn't
    -- finished loading professions the instant it logs in, so it is written again a bit later.
    SaveThisCharacter()
    C_Timer.After(5, function()
        SaveThisCharacter()
        Step("refreshing", addonTable.Panel.Refresh, addonTable.Panel)
    end)

    Step("mailbox panel", addonTable.Panel.Init, addonTable.Panel)
    Step("settings", addonTable.SettingsPanel.Init, addonTable.SettingsPanel)
    Step("minimap button", addonTable.MinimapButton.Register, addonTable.MinimapButton)

    if addonTable.Store.GetDB().whatsNew ~= false then
        Step("What's New", addonTable.WhatsNew.CheckAndShow, addonTable.WhatsNew)
    end
    -- a little after login, so the lines aren't lost among everything else the game prints
    C_Timer.After(8, function() Step("mail warning", addonTable.Expiry.Warn, addonTable.Expiry) end)
    ready = true
end

function Engine:IsReady()
    return ready
end

frame:RegisterEvent("PLAYER_LOGIN")
-- Real events in WoW: Forever (and Retail); registered one by one so a client that
-- lacks one still loads the rest.
for _, event in ipairs({
    "SKILL_LINES_CHANGED",
    "PLAYER_LEVEL_UP",
    "PLAYER_EQUIPMENT_CHANGED",
    "PLAYER_LOGOUT",
    "PLAYER_MONEY",
    "TRADE_SKILL_SHOW",
    "TRADE_SKILL_LIST_UPDATE",
    "TRADE_SKILL_DATA_SOURCE_CHANGED",
    "NEW_RECIPE_LEARNED",
    "MAIL_SHOW",
    "MAIL_CLOSED",
    "MAIL_INBOX_UPDATE",
    "MAIL_SEND_SUCCESS",
    "MAIL_FAILED",
    "BAG_UPDATE",
    "GET_ITEM_INFO_RECEIVED",
}) do
    pcall(frame.RegisterEvent, frame, event)
end

frame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        Engine:Init()
    elseif not ready then
        return
    elseif event == "PLAYER_LOGOUT" then
        SaveThisCharacter()
    elseif event == "PLAYER_MONEY" then
        -- the spare gold in the preview follows what you are carrying
        if addonTable.Host.atMailbox then Step("refreshing", addonTable.Panel.Refresh, addonTable.Panel) end
    elseif event == "MAIL_SHOW" then
        addonTable.Catalog.Dirty()
        addonTable.Host:OnMailShow()
    elseif event == "MAIL_CLOSED" then
        addonTable.Sender:OnMailClosed()
        addonTable.Panel:OnMailClosed()
        addonTable.Host:OnMailClosed()
    elseif event == "MAIL_INBOX_UPDATE" then
        if addonTable.Host.atMailbox then Step("reading the inbox", addonTable.Expiry.ReadInbox, addonTable.Expiry) end
    elseif event == "MAIL_SEND_SUCCESS" then
        addonTable.Sender:OnSuccess()
    elseif event == "MAIL_FAILED" then
        addonTable.Sender:OnFailed()
    elseif event == "BAG_UPDATE" or event == "GET_ITEM_INFO_RECEIVED" then
        -- (an item's name and kind arriving late reads the bags again, so nothing is missed)
        -- Only matters while a mail window is up: ignore bag churn everywhere else.
        if addonTable.Host.atMailbox then addonTable.Panel:BagsChanged() else addonTable.Catalog.Dirty() end
    elseif event == "SKILL_LINES_CHANGED" or event == "PLAYER_LEVEL_UP" or event == "PLAYER_EQUIPMENT_CHANGED" then
        ScheduleRecord()
    else
        -- Profession window events: read what this character knows.
        addonTable.Recipes:ScheduleScan()
    end
end)
