-- Recipes.lua
-- Xal's AltiExpress - which of your characters still need a recipe.
--
-- Reading what a character knows: when a profession window opens, the whole recipe list is
-- read through C_TradeSkillUI (GetBaseProfessionInfo, GetAllRecipeIDs, GetRecipeInfo with its
-- "learned" flag) - the same calls Xal's Crafting Consortium uses, confirmed in working
-- WoW: Forever addons. Only recipe NAMES are kept, per profession, per character.
--
-- Deciding for a recipe item in your bags: the item's class says it is a recipe, its tooltip
-- says which profession ("Requires Blacksmithing", as Xal's Tradesman reads it), and its
-- name minus the "Plans:" / "Pattern:" / "Formula:" front is the recipe's name, which is
-- compared with what each crafter knows.
--
-- Answer for each recipe item:
--   { who = key, state = "missing" }  a crafter of that profession, scanned, lacks it
--   { who = key, state = "guess" }    a crafter of that profession, not scanned yet
--   { who = nil, state = "nobody" }   everyone of that profession knows it (goes to the bank)
--   { state = "unknown" }             the profession could not be told: stays in your bags
local addonName, addonTable = ...
local Recipes = addonTable.Recipes
local Store = addonTable.Store
local Catalog = addonTable.Catalog

-- ── Scanning ──────────────────────────────────────────────────────
local function Scan()
    local api = C_TradeSkillUI
    if not (api and api.GetAllRecipeIDs and api.GetRecipeInfo and api.GetBaseProfessionInfo) then return end
    if api.IsTradeSkillLinked and api.IsTradeSkillLinked() then return end
    if api.IsTradeSkillGuild and api.IsTradeSkillGuild() then return end
    local base = api.GetBaseProfessionInfo()
    local profession = base and base.professionName
    if type(profession) ~= "string" or profession == "" or Store.IsSecret(profession) then return end
    local ids = api.GetAllRecipeIDs()
    if type(ids) ~= "table" then return end
    local key = Store:Record()
    local c = Store:GetChar(key)
    if not c then return end
    local known = {}
    for _, id in ipairs(ids) do
        local info = api.GetRecipeInfo(id)
        if info and info.learned and type(info.name) == "string" and not Store.IsSecret(info.name) then
            known[info.name] = true
        end
    end
    c.known[profession] = known
    c.scanned[profession] = true
    if addonTable.Panel then addonTable.Panel:Refresh() end
end

-- The profession window fires its events in bursts; one scan covers the burst.
local scanning = false
function Recipes:ScheduleScan()
    if scanning then return end
    scanning = true
    C_Timer.After(0.5, function()
        scanning = false
        pcall(Scan)
    end)
end

-- ── Recipe items ──────────────────────────────────────────────────
local PROFESSIONS = {
    "Alchemy", "Blacksmithing", "Enchanting", "Engineering", "Leatherworking",
    "Tailoring", "Cooking", "First Aid", "Jewelcrafting", "Inscription", "Mining",
}

local function TooltipLines(itemID)
    if C_TooltipInfo and C_TooltipInfo.GetItemByID then
        local ok, d = pcall(C_TooltipInfo.GetItemByID, itemID)
        if ok and type(d) == "table" and type(d.lines) == "table" and #d.lines > 0 then return d.lines end
    end
    return nil
end

local profCache = {} -- itemID -> profession name, or false

-- The built-in list of recipes learned from an item (ForeverRecipeSources.lua), looked up by item.
local LINE_NAMES = {
    [129] = "First Aid", [164] = "Blacksmithing", [165] = "Leatherworking", [171] = "Alchemy",
    [185] = "Cooking", [186] = "Mining", [197] = "Tailoring", [202] = "Engineering", [333] = "Enchanting",
}
local byItem
local function Listed(itemID)
    if not byItem then
        byItem = {}
        for _, r in pairs(addonTable.RecipeSources or {}) do
            if r.i then byItem[r.i] = r end
        end
    end
    return byItem[itemID]
end

-- Which profession a recipe item belongs to: from the list, else from "Requires <Profession>" in
-- its tooltip.
function Recipes.ProfessionOf(itemID)
    local row = Listed(itemID)
    if row and LINE_NAMES[row.l] then return LINE_NAMES[row.l] end
    local cached = profCache[itemID]
    if cached ~= nil then return cached or nil end
    local lines = TooltipLines(itemID)
    if not lines then return nil end -- the game hasn't the item yet: look again next time
    local found
    for _, l in ipairs(lines) do
        for _, t in ipairs({ l.leftText, l.rightText }) do
            if type(t) == "string" and not Store.IsSecret(t) then
                for _, p in ipairs(PROFESSIONS) do
                    if t:find(p, 1, true) and (t:find("Requires", 1, true) or t == p) then found = found or p end
                end
            end
        end
    end
    profCache[itemID] = found or false
    return found
end

-- "Plans: Heavy Mithril Boots" -> "Heavy Mithril Boots"
function Recipes.RecipeNameOf(itemName)
    if type(itemName) ~= "string" then return nil end
    return (itemName:gsub("^[^:]+:%s*", ""))
end

local function KnowsRecipe(c, profession, recipeName)
    return c.known and c.known[profession] and c.known[profession][recipeName] == true
end

-- Which smith makes what a Blacksmithing recipe makes, read from the weapon or armor word in
-- its tooltip (the method Xal's Tradesman uses): a spec key, "weapon", or nil.
local WEAPON_SPEC = { Sword = "swordsmith", Mace = "hammersmith", Hammer = "hammersmith", Axe = "axesmith" }
local OTHER_WEAPON = { Dagger = true, ["Fist Weapon"] = true, Polearm = true, Staff = true }
local ARMOR_WORD = { Plate = true, Mail = true, Shield = true }

local function SmithKind(itemID)
    local lines = TooltipLines(itemID)
    local spec, other, armor
    for _, l in ipairs(lines or {}) do
        for _, t in ipairs({ l.leftText, l.rightText }) do
            if type(t) == "string" and not Store.IsSecret(t) then
                spec = spec or WEAPON_SPEC[t]
                other = other or OTHER_WEAPON[t]
                armor = armor or ARMOR_WORD[t]
            end
        end
    end
    return spec or (other and "weapon") or (armor and "armorsmith") or nil
end

-- Who should get this recipe item. See the header for the answers.
function Recipes.Decide(g)
    local profession = Recipes.ProfessionOf(g.itemID)
    if not profession then return { state = "unknown" } end
    local row = Listed(g.itemID)
    local recipeName = (row and row.n) or Recipes.RecipeNameOf(g.name)
    local me = Store:CurrentKey()
    local crafters = {}
    local db = Store.GetDB()
    -- Only the crafters you picked for this profession in the options. Nobody is chosen for you:
    -- with none picked, the item stays in your bags. For a Blacksmithing recipe the smith whose
    -- specialization makes that kind of thing is looked at first.
    local picked = Store:Crafters(profession)
    if #picked == 0 then return { state = "unpicked", profession = profession } end
    local kind = profession == "Blacksmithing" and SmithKind(g.itemID) or nil
    local matching, rest = {}, {}
    for _, key in ipairs(picked) do
        local spec = kind and Store:SpecOf(key, profession)
        local fits = spec and (spec == kind or (kind == "weapon" and spec ~= "armorsmith" and spec ~= "none"))
        local list = fits and matching or rest
        list[#list + 1] = key
    end
    for _, key in ipairs(matching) do crafters[#crafters + 1] = key end
    for _, key in ipairs(rest) do crafters[#crafters + 1] = key end
    local guess
    for _, key in ipairs(crafters) do
        local c = db.chars[key]
        if key == me or Store:CanMail(key) then
            if c.scanned and c.scanned[profession] and recipeName then
                if not KnowsRecipe(c, profession, recipeName) then
                    -- Missing on the character you are playing: learn it right here.
                    if key == me then return { who = me, state = "learn", profession = profession } end
                    return { who = key, state = "missing", profession = profession }
                end
            elseif not guess and key ~= me then
                guess = key
            end
        end
    end
    if guess then return { who = guess, state = "guess", profession = profession } end
    return { who = nil, state = "nobody", profession = profession }
end
