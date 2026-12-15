-- ChatCommands.lua
-- Xal's AltiExpress - slash command. Power-user fallback only; the real way in is the
-- panel at the mailbox and the settings window (or the minimap button).

local addonName, addonTable = ...

local ACCENT = "|cffff9a3c"
local WHITE  = "|cffffffff"
local RESET  = "|r"

local function Say(text) print(ACCENT .. "Xal's AltiExpress" .. RESET .. ": " .. text) end

local function PrintHelp()
    print(ACCENT .. "Xal's AltiExpress" .. RESET .. " commands:")
    print("  " .. WHITE .. "/xae" .. RESET .. " - open the settings window")
    print("  " .. WHITE .. "/xae panel" .. RESET .. " - show or hide the panel at the mailbox")
    print("  " .. WHITE .. "/xae mode" .. RESET .. " - switch between One character, Auto and Bank")
    print("  " .. WHITE .. "/xae profile [name]" .. RESET .. " - choose an Auto profile")
    print("  " .. WHITE .. "/xae remove [name]" .. RESET .. " - take a character off your list")
    print("  " .. WHITE .. "/xae log" .. RESET .. " - show the last letters")
    print("  " .. WHITE .. "/xae check" .. RESET .. " - list what is in your bags and how it was sorted")
    print("  " .. WHITE .. "/xae host" .. RESET .. " - at a mailbox: which mail window it found and attached to")
    print("  " .. WHITE .. "/xae news" .. RESET .. " - show what is new")
    print("  " .. WHITE .. "/xae help" .. RESET .. " - show this list")
end

-- A character by the start of its name.
local function FindChar(text)
    text = strlower(text or "")
    if text == "" then return nil end
    for _, e in ipairs(addonTable.Store:List()) do
        local full = strlower(addonTable.Store:FullName(e.c) or "")
        if full == text or strlower(e.c.name or "") == text or full:find("^" .. text:gsub("%p", "%%%0")) then
            return e.key, e.c
        end
    end
    return nil
end

SLASH_XALSALTIEXPRESS1 = "/xae"
SlashCmdList["XALSALTIEXPRESS"] = function(msg)
    local cmd, rest = strmatch(strtrim(msg or ""), "^(%S*)%s*(.-)$")
    cmd = strlower(cmd or "")
    local Store = addonTable.Store
    if cmd == "" or cmd == "options" or cmd == "settings" then
        addonTable.SettingsPanel:Open()
    elseif cmd == "panel" then
        Say("the panel at the mailbox is now " .. (addonTable.Panel:Toggle() and "shown." or "hidden."))
    elseif cmd == "mode" or cmd == "split" then
        local db = Store.GetDB()
        db.mode = (db.mode == "one" and "auto") or (db.mode == "auto" and "bank") or "one"
        addonTable.Panel:Refresh()
        Say("mode: " .. (db.mode == "auto" and "Auto" or db.mode == "bank" and "Bank" or "One character") .. ".")
    elseif cmd == "profile" then
        local db = Store.GetDB()
        if rest == "" then
            Say("profiles: " .. table.concat(Store:ProfileNames(), ", ") .. ". In use: " .. tostring(db.profile) .. ".")
        else
            for _, name in ipairs(Store:ProfileNames()) do
                if strlower(name) == strlower(rest) then
                    db.profile = name
                    addonTable.Panel:Refresh()
                    return Say("profile: " .. name .. ".")
                end
            end
            Say("no profile called " .. rest .. ".")
        end
    elseif cmd == "remove" then
        local key, c = FindChar(rest)
        if not key then return Say("no character like that. Type the name after /xae remove.") end
        if Store:Forget(key) then
            addonTable.Panel:Refresh()
            Say("removed " .. (Store:FullName(c) or rest) .. " from your list. It comes back when you log onto it again.")
        else
            Say("that is the character you are playing, so it stays.")
        end
    elseif cmd == "log" then
        local history = Store.GetDB().history
        if #history == 0 then return Say("no letters yet.") end
        Say("the last letters:")
        for i = math.max(1, #history - 9), #history do
            local h = history[i]
            print("  " .. h.time .. "  " .. tostring(h.from) .. " -> " .. tostring(h.to) .. "  "
                .. #h.items .. " item(s)" .. (h.gold and (" + " .. (GetCoinText and GetCoinText(h.gold, " ") or h.gold)) or "")
                .. "  " .. tostring(h.result))
        end
    elseif cmd == "check" then
        Say("your bags:")
        addonTable.Catalog.Check(function(t) print(t) end)
    elseif cmd == "host" then
        Say("mail windows:")
        for _, line in ipairs(addonTable.Host.Describe()) do print("  " .. line) end
    elseif cmd == "news" then
        Store.GetDB().lastSeenVersion = nil
        addonTable.WhatsNew:CheckAndShow()
    elseif cmd == "debug" then
        Say("ready: " .. tostring(addonTable.Engine:IsReady()) .. ", last error: " .. tostring(addonTable.Engine.lastError))
    else
        PrintHelp()
    end
end
