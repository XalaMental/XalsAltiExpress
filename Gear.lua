-- Gear.lua
-- Xal's AltiExpress - armor that beats what one of your other characters is wearing.
--
-- Each character's worn armor is noted while you play it (item level per slot). In Auto, a piece
-- in your bags that is not soulbound is offered to the characters it would be an upgrade for.
-- Armor only: the class's own armor type, and cloaks. No weapons, shields, rings or trinkets.
local addonName, addonTable = ...
local Gear = addonTable.Gear
local Store = addonTable.Store

local ARMOR = (Enum and Enum.ItemClass and Enum.ItemClass.Armor) or 4
local CLOAK_SLOT = 15
local SLOT_FOR = {
    INVTYPE_HEAD = 1, INVTYPE_SHOULDER = 3, INVTYPE_CHEST = 5, INVTYPE_ROBE = 5,
    INVTYPE_WAIST = 6, INVTYPE_LEGS = 7, INVTYPE_FEET = 8, INVTYPE_WRIST = 9,
    INVTYPE_HAND = 10, INVTYPE_CLOAK = CLOAK_SLOT,
}

-- Armor subclass: 1 cloth, 2 leather, 3 mail, 4 plate.
local TYPE = {
    MAGE = 1, PRIEST = 1, WARLOCK = 1,
    ROGUE = 2, DRUID = 2, MONK = 2, DEMONHUNTER = 2,
    HUNTER = 3, SHAMAN = 3, EVOKER = 3,
    WARRIOR = 4, PALADIN = 4, DEATHKNIGHT = 4,
}
-- On WoW: Forever these wear one step lighter until level 40.
local LATE = { HUNTER = true, SHAMAN = true, WARRIOR = true, PALADIN = true }
local build = select(4, GetBuildInfo())
local IS_FOREVER = type(build) == "number" and build >= 16000 and build < 20000

local function ArmorType(class, level)
    local t = TYPE[class]
    if t and IS_FOREVER and LATE[class] and level < 40 then return t - 1 end
    return t
end

local function ItemLevel(link)
    local get = (C_Item and C_Item.GetDetailedItemLevelInfo) or GetDetailedItemLevelInfo
    local level = get and get(link)
    if type(level) == "number" and not Store.IsSecret(level) then return level end
    return nil
end

-- What the character being played wears: slot -> item level. Returns nil (keep the last good
-- list) when the game has not loaded one of the worn items yet.
function Gear.ReadWorn()
    if not (GetInventoryItemID and GetInventoryItemLink) then return nil end
    local worn = {}
    for _, slot in pairs(SLOT_FOR) do
        local id = GetInventoryItemID("player", slot)
        if id then
            if Store.IsSecret(id) then return nil end
            local link = GetInventoryItemLink("player", slot)
            local level = link and ItemLevel(link)
            if not level then return nil end
            worn[slot] = level
        end
    end
    return worn
end

-- The characters a bag item would be an upgrade for, biggest gain first:
-- { { key = key, gain = item levels } }. Includes the one being played.
function Gear.UpgradesFor(g)
    local list = {}
    local slot = g.equipLoc and SLOT_FOR[g.equipLoc]
    if not (slot and g.link and g.class == ARMOR) or g.bound then return list end
    if not g.quality or g.quality < 2 or g.quality > 4 then return list end
    local level = ItemLevel(g.link)
    if not level then return list end
    for key, c in pairs(Store.GetDB().chars) do
        if c.gear and c.level and c.level >= (g.minLevel or 0)
            and (slot == CLOAK_SLOT or g.subclass == ArmorType(c.class, c.level)) then
            local gain = level - (c.gear[slot] or 0)
            if gain > 0 then list[#list + 1] = { key = key, gain = gain } end
        end
    end
    table.sort(list, function(a, b)
        if a.gain ~= b.gain then return a.gain > b.gain end
        return a.key < b.key
    end)
    return list
end
