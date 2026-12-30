-- Store.lua
-- Xal's AltiExpress - the saved data and the list of your characters.
--
-- One account-wide table, XalsAltiExpressDB:
--   chars     "Name-Realm" -> { name, surname, realm, class, level, faction, professions,
--                               known = { [professionName] = { [recipeName] = true } },
--                               scanned = { [professionName] = true }, seen }
--   bank      "Name-Realm" of the bank character (or nil)
--   crafters  professionName -> "Name-Realm"
--   routes    categoryKey -> "Name-Realm" or "keep"
--   never     itemID -> true   (never mailed)
--   history   the last 100 letters
--
-- Calls used (all confirmed in working WoW: Forever addons - Consortium's Roster.lua,
-- Gathercraft, SkillUpForever): GetProfessions / GetProfessionInfo, UnitName,
-- UnitNameUnmodified (second value is the last name on Forever), UnitClass, UnitLevel,
-- UnitFactionGroup, GetRealmName / GetNormalizedRealmName. Forever hides some values from
-- addons in combat ("secret values"), so everything read from the game goes through IsSecret.
local addonName, addonTable = ...
local Store = addonTable.Store

local function IsSecret(v)
    return issecretvalue ~= nil and issecretvalue(v) or false
end
Store.IsSecret = IsSecret

local CATEGORY_KEYS = { "herbs", "mining", "cloth", "leather", "enchanting", "cooking" }

-- Which professions use each kind of material (English profession names).
local KIND_PROFESSIONS = {
    herbs = { "Alchemy" },
    mining = { "Blacksmithing", "Engineering", "Jewelcrafting" },
    cloth = { "Tailoring" },
    leather = { "Leatherworking" },
    enchanting = { "Enchanting" },
    cooking = { "Cooking" },
}

Store.KIND_PROFESSIONS = KIND_PROFESSIONS

-- The professions that split, with the spell a character knows once it has taken each one
-- (the same spell numbers Xal's Tradesman checks). Order: the most specific last.
Store.SPECS = {
    Blacksmithing = {
        { key = "armorsmith",  name = "Armorsmith",         spell = 9788 },
        { key = "weaponsmith", name = "Weaponsmith",        spell = 9787 },
        { key = "swordsmith",  name = "Master Swordsmith",  spell = 17039 },
        { key = "hammersmith", name = "Master Hammersmith", spell = 17040 },
        { key = "axesmith",    name = "Master Axesmith",    spell = 17041 },
    },
    Engineering = {
        { key = "gnomish", name = "Gnomish", spell = 20219 },
        { key = "goblin",  name = "Goblin",  spell = 20222 },
    },
    Leatherworking = {
        { key = "dragonscale", name = "Dragonscale", spell = 10656 },
        { key = "elemental",   name = "Elemental",   spell = 10658 },
        { key = "tribal",      name = "Tribal",      spell = 10660 },
    },
}

local function NewProfile()
    return { rules = {} }
end

function Store.GetDB()
    if type(XalsAltiExpressDB) ~= "table" then XalsAltiExpressDB = {} end
    local db = XalsAltiExpressDB
    db.chars = db.chars or {}
    db.crafters = db.crafters or {} -- professionName -> list of character keys
    for prof, who in pairs(db.crafters) do
        if type(who) == "string" then db.crafters[prof] = { who } end -- one pick from an earlier build
    end
    db.specs = db.specs or {}       -- "key|professionName" -> spec key, or "none"
    db.never = db.never or {}       -- itemID -> true: not mailed by any character
    db.neverChar = db.neverChar or {} -- character key -> { itemID -> true }: not mailed by that one
    db.history = db.history or {}
    -- Auto mode: named profiles of where each kind goes. An older single set of routes becomes
    -- the first profile.
    db.profiles = db.profiles or {}
    if next(db.profiles) == nil then
        db.profiles["Default"] = NewProfile()
        db.routes = nil
    end
    if not db.profiles[db.profile or ""] then
        db.profile = db.profiles["Default"] and "Default" or next(db.profiles)
    end
    -- Nothing is ticked until you tick it. (An earlier test build ticked everything; that is reset once.)
    db.ticks = db.ticks or {}
    for _, k in ipairs(CATEGORY_KEYS) do
        if db.ticks[k] == nil then db.ticks[k] = false end
    end
    if db.mode ~= "auto" and db.mode ~= "bank" then db.mode = "one" end
    db.scrollNote = nil              -- a test note from an earlier build
    db.bankKeep = db.bankKeep or {}  -- Bank mode: kind -> true when it stays in your bags
    if not db.ticksReset then
        for _, k in ipairs(CATEGORY_KEYS) do db.ticks[k] = false end
        db.fullStacks = false
        db.ticksReset = true
    end
    if db.fullStacks == nil then db.fullStacks = false end
    if db.recipeRouting == nil then db.recipeRouting = true end
    if db.gearUpgrade == nil then db.gearUpgrade = true end
    -- Spare gold to the bank: off until switched on. Gold is worth far more on Forever than on
    -- Retail, so each starts at its own amount (the two games also save their settings apart).
    if db.keepGold == nil then
        local build = select(4, GetBuildInfo())
        db.keepGold = (type(build) == "number" and build >= 16000 and build < 20000) and 10 or 1000
    end
    if db.mailButton == nil then db.mailButton = true end
    if db.tooltipLine == nil then db.tooltipLine = true end
    return db
end
local GetDB = Store.GetDB

-- ── Auto profiles ─────────────────────────────────────────────────
function Store:Profile()
    local db = GetDB()
    return db.profiles[db.profile]
end

function Store:ProfileNames()
    local list = {}
    for name in pairs(GetDB().profiles) do list[#list + 1] = name end
    table.sort(list)
    return list
end

function Store:AddProfile(name)
    local db = GetDB()
    name = strtrim(name or "")
    if name == "" or db.profiles[name] then return false end
    db.profiles[name] = NewProfile()
    db.profile = name
    return true
end

function Store:RemoveProfile(name)
    local db = GetDB()
    if not db.profiles[name] or #self:ProfileNames() <= 1 then return false end
    db.profiles[name] = nil
    if db.profile == name then db.profile = self:ProfileNames()[1] end
    return true
end

-- The crafters you picked in the options for a profession. Nothing is ever chosen for you.
function Store:Crafters(prof)
    local db = GetDB()
    local list = {}
    for _, key in ipairs(db.crafters[prof] or {}) do
        if db.chars[key] then list[#list + 1] = key end
    end
    return list
end

-- Puts `new` where `old` is in a profession's list; no `old` adds it, no `new` takes it out.
function Store:SetCrafter(prof, old, new)
    local list, out, placed = self:Crafters(prof), {}, false
    for _, key in ipairs(list) do
        if key == old then
            if new then out[#out + 1] = new placed = true end
        elseif key ~= new then
            out[#out + 1] = key
        end
    end
    if new and not placed then out[#out + 1] = new end
    GetDB().crafters[prof] = #out > 0 and out or nil
end

-- The specialization the game reported when that character was played, or nil.
function Store:DetectedSpec(c, prof)
    local found
    for _, s in ipairs(Store.SPECS[prof] or {}) do
        if c and c.specs and c.specs[s.spell] then found = s.key end
    end
    return found
end

-- What the game reported, else what you answered: a spec key, "none", or nil (never asked).
function Store:SpecOf(key, prof)
    local db = GetDB()
    return self:DetectedSpec(db.chars[key], prof) or db.specs[key .. "|" .. prof]
end

function Store:SetSpec(key, prof, spec)
    GetDB().specs[key .. "|" .. prof] = spec
end

-- A character's skill in a profession, or nil when it has not been read.
function Store:SkillOf(c, prof)
    for _, p in ipairs(c and c.professions or {}) do
        if p.name == prof then return p.rank end
    end
    return nil
end

-- Can this character use this material yet? Items with no known skill need pass.
function Store:CanUse(c, prof, itemID)
    local data = addonTable.MaterialSkill and addonTable.MaterialSkill[itemID]
    local need = data and data[prof]
    local have = self:SkillOf(c, prof)
    if not (need and have) then return true end
    return have >= need
end

-- ── Who a One character letter goes to ──────────────────────────────────
-- The one picked in the panel, else the first character that can get mail.
function Store:Recipient()
    local db = GetDB()
    if db.recipient and self:CanMail(db.recipient) then return db.recipient end
    for _, e in ipairs(self:List()) do
        if self:CanMail(e.key) then return e.key end
    end
    return nil
end

local function RealmName()
    local realm = GetNormalizedRealmName and GetNormalizedRealmName()
    if type(realm) ~= "string" or realm == "" then
        realm = (GetRealmName() or ""):gsub("[%s%-]", "")
    end
    return realm
end

function Store:CurrentKey()
    local guid = UnitGUID("player")
    if type(guid) ~= "string" or guid == "" or IsSecret(guid) then return nil end
    return guid
end

function Store:GetChar(key)
    return key and GetDB().chars[key] or nil
end

-- Professions: name, skill, cap. GetProfessions leaves gaps for empty slots (primary 1,
-- primary 2, archaeology, fishing, cooking, first aid), so it walks all six. Returns nil,
-- keeping the last good list, when anything is hidden.
local function ReadProfessions()
    if not (GetProfessions and GetProfessionInfo) then return nil end
    local indexes = { GetProfessions() }
    local list = {}
    for i = 1, 6 do
        local index = indexes[i]
        if index then
            if IsSecret(index) then return nil end
            local name, _, rank, maxRank = GetProfessionInfo(index)
            if IsSecret(name) or IsSecret(rank) or IsSecret(maxRank) then return nil end
            if type(name) == "string" and name ~= "" then
                list[#list + 1] = { name = name, rank = tonumber(rank) or 0, maxRank = tonumber(maxRank) or 0 }
            end
        end
    end
    return list
end

-- WoW: Forever characters have a first and a last name; only both together are unique.
local function HasSurnames()
    if RegionalUniqueNamesEnabled and RegionalUniqueNamesEnabled() == true then return true end
    local build = select(4, GetBuildInfo())
    return type(build) == "number" and build >= 16000 and build < 20000
end

-- First name, last name and the whole name as the game writes it.
local function Names()
    local first, last
    if UnitNameUnmodified then first, last = UnitNameUnmodified("player") end
    first = first or UnitName("player")
    if type(last) ~= "string" or last == "" or IsSecret(last) then last = nil end
    local full = GetUnitName and GetUnitName("player", true)
    if type(full) ~= "string" or IsSecret(full) or full == "" or full == first then
        full = last and (first .. " " .. last) or first
    end
    return first, last, full
end

-- An earlier build filed characters as "Name-Server", some of them copied from elsewhere. When
-- the same character logs in, what you had set for the old entry moves to the new one, and every
-- old entry is dropped: a character is on the list only if you have logged onto it.
local function DropOldEntries(db, guid, c)
    local mine = (c.name or "") .. "-"
    local function moved(old) return type(old) == "string" and old:sub(1, #mine) == mine end
    if moved(db.bank) then db.bank = guid end
    if moved(db.recipient) then db.recipient = guid end
    for _, list in pairs(db.crafters) do
        for i, who in ipairs(list) do if moved(who) then list[i] = guid end end
    end
    for _, p in pairs(db.profiles) do
        for id, who in pairs(p.rules or {}) do if moved(who) then p.rules[id] = guid end end
    end
    local old = {}
    for key, other in pairs(db.chars) do
        if type(key) ~= "string" or key:sub(1, 7) ~= "Player-" then
            if moved(key) then
                for prof, set in pairs(other.known or {}) do c.known[prof] = c.known[prof] or set end
                for prof, v in pairs(other.scanned or {}) do c.scanned[prof] = c.scanned[prof] or v end
            end
            old[#old + 1] = key
        end
    end
    for _, key in ipairs(old) do db.chars[key] = nil end
end

-- Writes this character's record. Returns its key.
function Store:Record()
    local key = self:CurrentKey()
    if not key then return nil end
    local db = GetDB()
    local c = db.chars[key] or {}
    db.chars[key] = c -- on the list first, whatever else the game will or will not tell
    c.name, c.surname, c.full = Names()
    c.realm = GetRealmName()
    c.faction = UnitFactionGroup("player") or c.faction
    c.class = select(2, UnitClass("player")) or c.class
    local level = UnitLevel("player")
    if type(level) == "number" and not IsSecret(level) and level > 0 then c.level = level end
    c.known = c.known or {}
    c.scanned = c.scanned or {}
    c.seen = time()
    local ok, profs = pcall(ReadProfessions)
    -- an empty list right after login usually only means the game has not loaded them yet
    if ok and profs and (#profs > 0 or not c.professions) then c.professions = profs end
    if IsPlayerSpell then
        local specs = {}
        for _, list in pairs(Store.SPECS) do
            for _, s in ipairs(list) do
                local good, known = pcall(IsPlayerSpell, s.spell)
                if good and not IsSecret(known) and known then specs[s.spell] = true end
            end
        end
        c.specs = specs
    end
    -- worn armor, for offering upgrades from your other characters
    local read, worn = pcall(addonTable.Gear.ReadWorn)
    if read and worn then c.gear = worn end
    DropOldEntries(db, key, c)
    return key
end

local SURNAME_SEP = Constants and Constants.CharacterNameSeparatorConsts
    and Constants.CharacterNameSeparatorConsts.CHARACTERNAME_SURNAME_SEPARATOR or " "

function Store:FullName(c)
    if not c or not c.name then return nil end
    if type(c.surname) == "string" and c.surname ~= "" then return c.name .. SURNAME_SEP .. c.surname end
    return c.name
end

-- What a letter to this character is addressed to: the whole name as the game writes it. On
-- Forever nothing is sent without the last name, which could otherwise reach someone else.
function Store:MailAddress(c)
    if not c or not c.name then return nil end
    if HasSurnames() then
        if c.surname and c.full then return c.full end
        return nil
    end
    return c.full or c.name
end

local function ClassHex(classFile)
    local color = RAID_CLASS_COLORS and classFile and RAID_CLASS_COLORS[classFile]
    if not color then return "|cffffffff" end
    return string.format("|cff%02x%02x%02x", math.floor(color.r * 255 + 0.5),
        math.floor(color.g * 255 + 0.5), math.floor(color.b * 255 + 0.5))
end

function Store:ColoredName(c)
    return ClassHex(c and c.class) .. (self:FullName(c) or "?") .. "|r"
end

-- Can this character get a letter from the one playing now? Not the same character, same
-- faction (mail can't cross factions), and an address is known.
function Store:CanMail(key)
    local c = GetDB().chars[key]
    if not c or key == self:CurrentKey() then return false end
    local mine = UnitFactionGroup("player")
    if mine and c.faction and c.faction ~= mine then return false end
    if c.realm ~= GetRealmName() then return false end
    return self:MailAddress(c) ~= nil
end

-- Why not, for the settings window.
function Store:WhyNot(key)
    local c = GetDB().chars[key]
    if not c then return "unknown character" end
    if key == self:CurrentKey() then return "this is you" end
    local mine = UnitFactionGroup("player")
    if mine and c.faction and c.faction ~= mine then return "other faction" end
    if c.realm ~= GetRealmName() then return "other server" end
    if not self:MailAddress(c) then return "log on once to learn the last name" end
    return nil
end

-- All characters, current one first, then highest level, then name.
function Store:List()
    local list = {}
    local me = self:CurrentKey()
    for key, c in pairs(GetDB().chars) do list[#list + 1] = { key = key, c = c } end
    table.sort(list, function(a, b)
        if (a.key == me) ~= (b.key == me) then return a.key == me end
        if (a.c.level or 0) ~= (b.c.level or 0) then return (a.c.level or 0) > (b.c.level or 0) end
        return (a.c.name or "") < (b.c.name or "")
    end)
    return list
end

-- The "do not send" list of one character (the one being played when none is named).
function Store:NeverList(key)
    local db = Store.GetDB()
    key = key or Store:CurrentKey()
    if not key then return {} end
    db.neverChar[key] = db.neverChar[key] or {}
    return db.neverChar[key]
end

function Store:IsNever(itemID)
    return Store.GetDB().never[itemID] or Store:NeverList()[itemID] or false
end

function Store:Forget(key)
    local db = GetDB()
    if not db.chars[key] or key == self:CurrentKey() then return false end
    db.chars[key] = nil
    if db.bank == key then db.bank = nil end
    if db.recipient == key then db.recipient = nil end
    for prof, list in pairs(db.crafters) do
        for i = #list, 1, -1 do if list[i] == key then table.remove(list, i) end end
        if #list == 0 then db.crafters[prof] = nil end
    end
    for _, p in pairs(db.profiles) do
        for id, who in pairs(p.rules) do if who == key then p.rules[id] = nil end end
    end
    return true
end

-- Does this character have this profession?
function Store:HasProfession(c, professionName)
    for _, p in ipairs(c and c.professions or {}) do
        if p.name == professionName then return true end
    end
    return false
end


