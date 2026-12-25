-- Expiry.lua
-- Xal's AltiExpress - mail about to run out.
--
-- The game only shows a mailbox to the character standing at it, so each time one is opened the
-- soonest-ending letter with something in it (items or money) is noted on that character:
--   chars[key].mail = { expires = time, count = letters with something in them }
-- At login every character's note is checked, and the ones close to running out are named in chat.
local addonName, addonTable = ...
local Expiry = addonTable.Expiry
local Store = addonTable.Store

local DAY = 86400

local function Db() return Store.GetDB() end

function Expiry:Days()
    return tonumber(Db().expiryDays) or 3
end

-- Reads the open inbox and notes it on the character being played.
function Expiry:ReadInbox()
    if not (GetInboxNumItems and GetInboxHeaderInfo) then return end
    local key = Store:CurrentKey()
    local c = key and Store:GetChar(key)
    if not c then return end
    local count, soonest = 0, nil
    for i = 1, (GetInboxNumItems() or 0) do
        local _, _, _, _, money, _, daysLeft, itemCount = GetInboxHeaderInfo(i)
        if not Store.IsSecret(daysLeft) and type(daysLeft) == "number"
            and ((tonumber(itemCount) or 0) > 0 or (tonumber(money) or 0) > 0) then
            count = count + 1
            if not soonest or daysLeft < soonest then soonest = daysLeft end
        end
    end
    if soonest then
        c.mail = { expires = time() + math.floor(soonest * DAY), count = count }
    else
        c.mail = nil
    end
end

-- One chat line per character whose mail is close to running out.
function Expiry:Warn()
    local db = Db()
    if db.expiryWarn == false then return end
    local now, limit = time(), self:Days() * DAY
    local due = {}
    for _, c in pairs(db.chars) do
        if c.mail and c.mail.expires and c.mail.expires - now <= limit then due[#due + 1] = c end
    end
    table.sort(due, function(a, b) return a.mail.expires < b.mail.expires end)
    for _, c in ipairs(due) do
        local left = c.mail.expires - now
        local when
        if left <= 0 then
            when = "had mail that has run out by now"
        elseif left < DAY then
            when = "has mail running out in less than a day"
        else
            local days = math.floor(left / DAY)
            when = "has mail running out in " .. days .. (days == 1 and " day" or " days")
        end
        print("|cffff9a3cXal's AltiExpress|r: " .. Store:ColoredName(c) .. " " .. when .. ".")
        -- what has already run out is said once
        if left <= 0 then c.mail = nil end
    end
end
