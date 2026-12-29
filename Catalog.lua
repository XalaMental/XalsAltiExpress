-- Catalog.lua
-- Xal's AltiExpress - what kind of thing each item in your bags is, and the bag scan.
--
-- Sorting comes from the game's own item data, not from lists of item numbers:
-- C_Item.GetItemInfoInstant gives the item class and subclass at once, C_Item.GetItemInfo
-- the name, quality and stack size once the game has loaded the item (confirmed in working
-- WoW: Forever addons, Mastercraft's TradeWatch.lua and Baganator). Trade goods subclasses
-- come from Enum.ItemTradeGoodsSubclass, with the classic numbers as a fallback.
-- Whether Forever fills in every subclass is checked in game with /xae check, which lists
-- anything it could not sort.
--
-- The bags are read once, then again only after the game says they changed (BAG_UPDATE),
-- instead of on every redraw.
local addonName, addonTable = ...
local Catalog = addonTable.Catalog
local Store = addonTable.Store

local ItemClass = Enum and Enum.ItemClass or {}
local CLASS_GEM = ItemClass.Gem or 3
local CLASS_WEAPON = ItemClass.Weapon or 2
local CLASS_ARMOR = ItemClass.Armor or 4
local CLASS_TRADE = ItemClass.Tradegoods or 7
local CLASS_RECIPE = ItemClass.Recipe or 9
local TG = Enum and Enum.ItemTradeGoodsSubclass or {}
local SUB = {
    herbs = TG.Herb or 9,
    mining = TG.MetalStone or 7,
    cloth = TG.Cloth or 5,
    leather = TG.Leather or 6,
    enchanting = TG.Enchanting or 12,
    cooking = TG.MeatAndFish or 8,
}

-- Order = order in the window and in the letter.
Catalog.CATEGORIES = {
    { key = "herbs",      name = "Herbs",         help = "Every herb." },
    { key = "mining",     name = "Ore and stone", help = "Ore, bars, stone and gems." },
    { key = "cloth",      name = "Cloth",         help = "Cloth." },
    { key = "leather",    name = "Leather",       help = "Leather and hides." },
    { key = "enchanting", name = "Enchanting",    help = "Dusts, essences, shards, rods and green gear to disenchant." },
    { key = "cooking",    name = "Cooking",       help = "Meat, eggs, fish and spices." },
}
Catalog.BY_KEY = {}
for i, cat in ipairs(Catalog.CATEGORIES) do
    cat.nr = i
    Catalog.BY_KEY[cat.key] = cat
end

-- Items only one class can use (item number): Auto mails them to your characters of that class.
Catalog.CLASS_ITEMS = {
    [215257] = { class = "MAGE", title = "Mage scrolls", reason = "Scroll of Comprehension: Mages only" },
}

-- ...and by a word in the item's name (so a differently numbered copy is still found).
Catalog.CLASS_WORDS = {
    { word = "comprehension", info = Catalog.CLASS_ITEMS[215257] },
    -- the untranslated scrolls, "Scroll: WUBBA WUBBA": a Mage deciphers them with Comprehension
    { prefix = "scroll: ", info = { class = "MAGE", title = "Mage scrolls", reason = "Untranslated scroll: Mages only" } },
}
-- The name rules are for WoW: Forever's scrolls only: elsewhere other items share those words.
local build = select(4, GetBuildInfo())
local IS_FOREVER = type(build) == "number" and build >= 16000 and build < 20000

function Catalog.ClassItem(g)
    if Catalog.CLASS_ITEMS[g.itemID] then return Catalog.CLASS_ITEMS[g.itemID] end
    local name = IS_FOREVER and g.name and g.name:lower()
    if name then
        for _, w in ipairs(Catalog.CLASS_WORDS) do
            if w.word and name:find(w.word, 1, true) then return w.info end
            if w.prefix and name:sub(1, #w.prefix) == w.prefix then return w.info end
        end
    end
    return nil
end

-- Bank mode: what you can keep in your bags. Everything else you can mail goes to the bank character.
Catalog.BANK_KINDS = {}
Catalog.BANK_BY_KEY = {}
for _, cat in ipairs(Catalog.CATEGORIES) do
    Catalog.BANK_KINDS[#Catalog.BANK_KINDS + 1] = { key = cat.key, name = cat.name, nr = cat.nr }
end
Catalog.BANK_KINDS[#Catalog.BANK_KINDS + 1] = { key = "recipes", name = "Recipes", nr = 7 }
Catalog.BANK_KINDS[#Catalog.BANK_KINDS + 1] = { key = "other", name = "Everything else", nr = 8 }
for _, kind in ipairs(Catalog.BANK_KINDS) do Catalog.BANK_BY_KEY[kind.key] = kind end
function Catalog.BankKind(g)
    return Catalog.BANK_BY_KEY[g.recipe and "recipes" or g.category or "other"]
end

-- Waylaid Crates: which item is which (item numbers, so the game's language does not matter) and
-- the profession whose crafter gets it. Textiles and Fabrics take cloth or leather: the tailor,
-- or the leatherworker when no tailor is picked.
Catalog.CRATE_KINDS = {
    { key = "Herbs",       profs = { "Herbalism" },   ids = { 248682, 248686, 248690, 248691, 248695, 248696 } },
    { key = "Ore",         profs = { "Mining" },      ids = { 248683, 248687, 248692, 248697 } },
    { key = "Textiles",    profs = { "Tailoring", "Leatherworking" }, ids = { 248684, 248688, 248693, 248698 } },
    { key = "Curiosities", profs = { "Enchanting" },  ids = { 248685, 248689, 248694, 248699 } },
    { key = "Fabrics",     profs = { "Tailoring", "Leatherworking" }, ids = { 248702, 248705, 248708, 248711 } },
    { key = "Ingots",      profs = { "Mining" },      ids = { 248703, 248706, 248709, 248712 } },
    { key = "Parts",       profs = { "Engineering" }, ids = { 248704, 248707, 248710, 248713 } },
}
local CRATE_BY_ID = {}
for _, kind in ipairs(Catalog.CRATE_KINDS) do
    for _, id in ipairs(kind.ids) do CRATE_BY_ID[id] = kind end
end

local GetInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local GetFull = (C_Item and C_Item.GetItemInfo) or GetItemInfo

-- Item data never changes: once read in full it stays.
local cache = {}

function Catalog.Data(itemID)
    local d = cache[itemID]
    if d then return d end
    d = {}
    if GetInstant then
        local _, _, _, equipLoc, icon, class, subclass = GetInstant(itemID)
        d.equipLoc, d.icon, d.class, d.subclass = equipLoc, icon, class, subclass
    end
    if GetFull then
        local name, _, quality, _, minLevel, _, _, stack, _, icon, _, class, subclass = GetFull(itemID)
        d.name, d.quality, d.stack, d.minLevel = name, quality, stack, minLevel
        d.icon = d.icon or icon
        d.class = d.class or class
        d.subclass = d.subclass or subclass
    end
    if d.name and d.stack then
        cache[itemID] = d
    elseif C_Item and C_Item.RequestLoadItemDataByID then
        pcall(C_Item.RequestLoadItemDataByID, itemID)
    end
    return d
end

-- The category key for an item's data, or nil.
function Catalog.CategoryOf(d)
    if d.class == CLASS_TRADE then
        for key, sub in pairs(SUB) do
            if d.subclass == sub then return key end
        end
    elseif d.class == CLASS_GEM then
        return "mining"
    elseif (d.class == CLASS_WEAPON or d.class == CLASS_ARMOR) and d.quality == 2 then
        return "enchanting"
    end
    return nil
end

function Catalog.IsRecipe(d)
    return d.class == CLASS_RECIPE
end

-- ── The bags ──────────────────────────────────────────────────────
local items = nil -- nil = read the bags again
function Catalog.Dirty() items = nil end

local function ReadBags()
    local list = {}
    local getSlots = C_Container and C_Container.GetContainerNumSlots
    local getInfo = C_Container and C_Container.GetContainerItemInfo
    if not (getSlots and getInfo) then return list end
    -- Backpack, the four bags, and the reagent bag when Forever has one.
    local last = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4
    for bag = 0, last do
        for slot = 1, getSlots(bag) or 0 do
            local info = getInfo(bag, slot)
            if info and info.itemID and not Store.IsSecret(info.itemID) then
                local d = Catalog.Data(info.itemID)
                list[#list + 1] = {
                    bag = bag, slot = slot, itemID = info.itemID,
                    count = info.stackCount or 1, bound = info.isBound, locked = info.isLocked,
                    name = d.name, icon = info.iconFileID or d.icon, quality = info.quality or d.quality,
                    stack = d.stack, class = d.class, subclass = d.subclass,
                    link = info.hyperlink, equipLoc = d.equipLoc, minLevel = d.minLevel,
                    category = Catalog.CategoryOf({ class = d.class, subclass = d.subclass,
                        quality = info.quality or d.quality }),
                    recipe = Catalog.IsRecipe(d),
                    crate = CRATE_BY_ID[info.itemID],
                }
            end
        end
    end
    return list
end

function Catalog.Items()
    if not items then items = ReadBags() end
    return items
end

-- Can this stack go into a letter at all: not soulbound, not locked, not a quest item or a bag,
-- not on the never-send list.
local CLASS_QUEST = ItemClass.Questitem or 12
local CLASS_CONTAINER = ItemClass.Container or 1
function Catalog.Mailable(g)
    if g.bound or g.locked or Store:IsNever(g.itemID) then return false end
    return g.crate ~= nil or Catalog.ClassItem(g) ~= nil or (g.class ~= CLASS_QUEST and g.class ~= CLASS_CONTAINER)
end

-- /xae check: what AltiExpress made of the trade goods, gems, recipes and green gear in the bags.
function Catalog.Check(say)
    local unsorted, sorted, recipes = 0, 0, 0
    for _, g in ipairs(Catalog.ReadFresh()) do
        local isTrade = g.class == CLASS_TRADE or g.class == CLASS_GEM
        if Catalog.ClassItem(g) then
            say("  class item: " .. (g.name or "?") .. " -> " .. Catalog.ClassItem(g).title
                .. (g.bound and " (soulbound)" or ""))
        elseif g.recipe then
            recipes = recipes + 1
            say("  recipe: " .. (g.name or g.itemID) .. (g.bound and " (soulbound)" or ""))
        elseif g.category then
            sorted = sorted + 1
            say("  " .. (g.name or g.itemID) .. " -> " .. Catalog.BY_KEY[g.category].name
                .. (g.bound and " (soulbound)" or ""))
        elseif isTrade then
            unsorted = unsorted + 1
            say("  NOT SORTED: " .. (g.name or g.itemID) .. " (item class " .. tostring(g.class)
                .. ", subclass " .. tostring(g.subclass) .. ")")
        end
    end
    say(sorted .. " sorted, " .. recipes .. " recipes, " .. unsorted .. " trade goods it could not sort.")
end

function Catalog.ReadFresh()
    items = ReadBags()
    return items
end
