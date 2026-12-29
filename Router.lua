-- Router.lua
-- Xal's AltiExpress - works out the letters: what goes to whom.
--
-- Three modes, picked at the top of the mailbox panel:
--
--   Bank      Everything you can mail goes to the bank character, except the kinds you ticked to
--             keep in your bags (to quest light, say). 12 items to a letter.
--
--   One character   Everything goes to the one character picked in the panel: the kinds that
--             are ticked, plus any single item you right-clicked in your bags.
--
--   Auto      The active profile plans every letter. Rules, in this order:
--               1. An item rule (one item, one character).
--               2. A recipe goes to a crafter who still needs it (confirmed, or a guess when
--                  that crafter has not been scanned yet), else to the bank character. A recipe
--                  the character you are playing still needs stays in your bags: learn it here.
--               3. A material goes into the letter for the professions that use it. The letter
--                  lists the picked crafters of those professions; you click one of them.
--                  When you are playing a crafter who can use it, you can also keep it all.
--             A Waylaid Crate goes the same way, by its kind (see Catalog.CRATE_KINDS).
--
-- In both: soulbound, locked, quest items, bags and the Never send list are never mailed;
-- with "full stacks only" a part stack stays in your bags; anything bound for the character
-- you are playing stays in your bags. A letter holds up to 12 items. The plan is worked out
-- fresh from the bags every time.
local addonName, addonTable = ...
local Router = addonTable.Router
local Store = addonTable.Store
local Catalog = addonTable.Catalog
local Recipes = addonTable.Recipes

function Router.MaxAttach()
    return ATTACHMENTS_MAX_SEND or 12
end

function Router.Key(g)
    return g.bag .. ":" .. g.slot .. ":" .. g.itemID
end

local function Sort(list)
    table.sort(list, function(a, b)
        local ka = a.category and Catalog.BY_KEY[a.category].nr or 50
        local kb = b.category and Catalog.BY_KEY[b.category].nr or 50
        if ka ~= kb then return ka < kb end
        if a.itemID ~= b.itemID then return a.itemID < b.itemID end
        if a.count ~= b.count then return a.count > b.count end
        if a.bag ~= b.bag then return a.bag < b.bag end
        return a.slot < b.slot
    end)
end

Router.picked = {} -- letter group -> the crafter you clicked for it this visit

local function Joined(titles)
    if #titles < 2 then return titles[1] or "" end
    return table.concat(titles, ", ", 1, #titles - 1) .. " and " .. titles[#titles]
end

-- Postage costs money: every group that can only go to one character (nobody else to
-- click, and nothing you could keep) is combined into one group for that character.
local function Combine(order)
    table.sort(order, function(a, b)
        if a.nr ~= b.nr then return a.nr < b.nr end
        return a.sig < b.sig
    end)
    local out, byKey = {}, {}
    for _, group in ipairs(order) do
        local key = #group.to == 1 and not group.keep and group.to[1]
        local into = key and byKey[key]
        if into then
            for _, g in ipairs(group.items) do into.items[#into.items + 1] = g end
            if group.title ~= "" and not into.seen[group.title] then
                into.seen[group.title] = true
                into.titles[#into.titles + 1] = group.title
                into.title = Joined(into.titles)
            end
        else
            if key then
                byKey[key] = group
                group.sig = "to:" .. key
                group.titles, group.seen = { group.title }, { [group.title] = true }
            end
            out[#out + 1] = group
        end
    end
    return out
end

-- Returns letters (in sending order), summary.
--   letter  { key, c, address, items = { g... } }   g.reason = text shown in the preview
--           Auto also: title, to = { keys to pick from }, keep = you can use it yourself,
--           sig (the group), group = every item of the group (for Keep All)
--   summary { stayFull = n part stacks that stay, noTarget = { ["why"] = n }, recipes = n }
-- skip: items left out of this visit's letters. extras: single items added by right-click.
function Router.Plan(skip, extras)
    local db = Store.GetDB()
    local me = Store:CurrentKey()
    local mine = Store:GetChar(me)
    local groups, order = {}, {}
    local summary = { stayFull = 0, noTarget = {}, recipes = 0 }

    local function held(text)
        summary.noTarget[text] = (summary.noTarget[text] or 0) + 1
    end

    local function nameOf(key)
        return db.chars[key] and Store:FullName(db.chars[key]) or "?"
    end

    local function reachable(key)
        if Store:CanMail(key) then return true end
        held(nameOf(key) .. ": " .. tostring(Store:WhyNot(key)))
        return false
    end

    local function put(sig, nr, title, to, keep, g, reason, ignoreStacks)
        if not ignoreStacks and db.fullStacks and not g.recipe and g.stack and g.count < g.stack then
            summary.stayFull = summary.stayFull + 1
            return
        end
        local group = groups[sig]
        if not group then
            group = { sig = sig, nr = nr, title = title, to = to, keep = keep, items = {} }
            groups[sig] = group
            order[#order + 1] = group
        end
        group.nr = math.min(group.nr, nr)
        local copy = {}
        for k, v in pairs(g) do copy[k] = v end
        copy.reason = reason
        table.insert(group.items, copy)
    end

    -- One character to one letter.
    local function direct(sig, nr, title, key, g, reason, ignoreStacks)
        if key == me or not reachable(key) then return end
        put(sig .. key, nr, title, { key }, false, g, reason, ignoreStacks)
    end

    -- A material: every picked crafter of these professions. Their skill level does not matter:
    -- they may be a short while from the skill the material needs.
    local function material(g, profs, nr, reason, ignoreStacks)
        local to, seen, titles, keep = {}, {}, {}, false
        for _, prof in ipairs(profs) do
            local used = false
            local crafters = Store:Crafters(prof)
            for _, key in ipairs(crafters) do
                if key ~= me and (seen[key] or reachable(key)) then
                    used = true
                    if not seen[key] then seen[key] = true to[#to + 1] = key end
                end
            end
            local own = false
            for _, key in ipairs(crafters) do if key == me then own = true end end
            if own or (#crafters > 0 and Store:HasProfession(mine, prof)) then
                keep = true
            end
            if used then titles[#titles + 1] = prof end
        end
        if #to == 0 then return end
        local title = table.concat(titles, " and ")
        local sig = title .. ":" .. table.concat(to, ",") .. (keep and "+keep" or "")
        put(sig, nr, title, to, keep, g, reason, ignoreStacks)
    end

    -- Better armor for one of your characters: they are offered first (biggest gain first), and
    -- green gear still lists the enchanters, so you can click one of them instead.
    local function upgrade(g)
        if not db.gearUpgrade then return false end
        local to, keep, first = {}, false, nil
        for _, u in ipairs(addonTable.Gear.UpgradesFor(g)) do
            if u.key == me then
                keep = true
            elseif Store:CanMail(u.key) then
                to[#to + 1] = u.key
                first = first or u
            end
        end
        if not first then return false end
        if g.category == "enchanting" then
            local seen = {}
            for _, key in ipairs(to) do seen[key] = true end
            for _, key in ipairs(Store:Crafters("Enchanting")) do
                if key == me then keep = true
                elseif not seen[key] and reachable(key) then to[#to + 1] = key end
            end
        end
        put("gear:" .. table.concat(to, ",") .. (keep and "+keep" or ""), 6, "Gear upgrades", to, keep, g,
            "upgrade for " .. nameOf(first.key) .. " (+" .. first.gain .. " item levels)", true)
        return true
    end

    local auto = db.mode == "auto"
    local profile = Store:Profile()
    local bank = db.mode == "bank"
    local one = (not auto and not bank) and Store:Recipient() or nil

    for _, g in ipairs(Catalog.Items()) do
        local classInfo = auto and Catalog.ClassItem(g)
        if classInfo and g.bound then
            held((g.name or "A scroll") .. " is soulbound, the game will not mail it")
        end
        if Catalog.Mailable(g) and not (skip and skip[Router.Key(g)]) then
            if auto then
                local rule = profile and profile.rules[g.itemID]
                if rule and rule ~= "keep" then
                    direct("rule:", 8, "Your item rules", rule, g, "your rule for this item", true)
                elseif classInfo then
                    -- a class-only item: every one of your characters of that class, you click who
                    local to, keep = {}, false
                    for _, e in ipairs(Store:List()) do
                        if e.c.class == classInfo.class then
                            if e.key == me then keep = true
                            elseif reachable(e.key) then to[#to + 1] = e.key end
                        end
                    end
                    if #to > 0 then
                        put("class:" .. classInfo.class .. ":" .. table.concat(to, ","), 6, classInfo.title, to,
                            keep, g, classInfo.reason, true)
                    elseif not keep then
                        held((g.name or "A scroll") .. ": no " .. classInfo.class:lower() .. " character to mail it to")
                    end
                elseif g.crate then
                    for _, prof in ipairs(g.crate.profs) do
                        if #Store:Crafters(prof) > 0 then
                            material(g, { prof }, 7, "Waylaid Crate: " .. g.crate.key, true)
                            break
                        end
                    end
                elseif g.recipe then
                    if db.recipeRouting then
                        local d = Recipes.Decide(g)
                        if d.state == "missing" then
                            summary.recipes = summary.recipes + 1
                            direct("recipe:", 9, "Recipes", d.who, g, "recipe needed by " .. nameOf(d.who))
                        elseif d.state == "guess" then
                            summary.recipes = summary.recipes + 1
                            direct("recipe:", 9, "Recipes", d.who, g, "unconfirmed: " .. nameOf(d.who) .. " is not scanned yet")
                        elseif d.state == "nobody" and db.bank then
                            summary.recipes = summary.recipes + 1
                            direct("sell:", 10, "Recipes to sell", db.bank, g, "nobody needs it: for sale")
                        end
                        -- "learn" and "unknown" stay in the bags
                    end
                elseif upgrade(g) then -- luacheck: ignore 542
                    -- handled: it is in the gear upgrade letter
                elseif g.category then
                    material(g, Store.KIND_PROFESSIONS[g.category] or {}, Catalog.BY_KEY[g.category].nr,
                        Catalog.BY_KEY[g.category].name)
                end
            elseif bank then
                -- Bank: whatever you did not choose to keep goes to the bank character
                local kind = Catalog.BankKind(g)
                if db.bank and not db.bankKeep[kind.key] then
                    direct("bank:", kind.nr, "", db.bank, g, kind.name, true)
                end
            elseif one then
                if extras and extras[Router.Key(g)] then
                    direct("one:", 1, "", one, g, "added by you", true)
                elseif g.category and db.ticks[g.category] ~= false then
                    direct("one:", 1, "", one, g, Catalog.BY_KEY[g.category].name)
                end
            end
        end
    end

    order = Combine(order)

    table.sort(order, function(a, b)
        if a.nr ~= b.nr then return a.nr < b.nr end
        return a.sig < b.sig
    end)

    local letters = {}
    local max = Router.MaxAttach()
    for _, group in ipairs(order) do
        local key = group.to[1]
        for _, k in ipairs(group.to) do
            if k == Router.picked[group.sig] then key = k end
        end
        local c = db.chars[key]
        Sort(group.items)
        for first = 1, #group.items, max do
            local items = {}
            for i = first, math.min(first + max - 1, #group.items) do items[#items + 1] = group.items[i] end
            letters[#letters + 1] = { key = key, c = c, address = Store:MailAddress(c), items = items,
                title = group.title, to = group.to, keep = group.keep, sig = group.sig, group = group.items }
        end
    end
    return letters, summary
end
