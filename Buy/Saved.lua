local _, ns = ...
local Buy, Icons = ns.buy, ns.Icons

Buy.RECENT_MAX = 30
Buy.RARITY = { "Poor", "Common", "Uncommon", "Rare", "Epic", "Legendary", "Artifact" }

local function store()
    SaibaSelloutDB.buyRecent = SaibaSelloutDB.buyRecent or {}
    SaibaSelloutDB.buyLists = SaibaSelloutDB.buyLists or {}
    return SaibaSelloutDB
end

function Buy.recent()
    return store().buyRecent
end

function Buy.lists()
    return store().buyLists
end

local FIELDS = { "text", "exact", "typeKey", "usable", "levelsAbove", "minReq", "maxReq", "minIlvl", "maxIlvl" }

function Buy.searchKey(search)
    local parts = {}
    for _, f in ipairs(FIELDS) do
        parts[#parts + 1] = tostring(search[f] or "")
    end
    parts[#parts + 1] = tostring(search.maxPrice or "")
    parts[#parts + 1] = tostring(search.rarity or "")
    return table.concat(parts, "|"):lower()
end

function Buy.copy(search)
    local out = {}
    for k, v in pairs(search) do
        out[k] = v
    end
    return out
end

function Buy.remember(search)
    local list, key = Buy.recent(), Buy.searchKey(search)
    for i = #list, 1, -1 do
        if Buy.searchKey(list[i]) == key then
            table.remove(list, i)
        end
    end
    table.insert(list, 1, Buy.copy(search))
    while #list > Buy.RECENT_MAX do
        table.remove(list)
    end
end

function Buy.newList(name)
    name = (name or ""):match("^%s*(.-)%s*$")
    if name == "" then
        return nil
    end
    local list = { name = name, searches = {} }
    table.insert(Buy.lists(), list)
    return list
end

function Buy.addToList(list, search)
    local key = Buy.searchKey(search)
    for _, s in ipairs(list.searches) do
        if Buy.searchKey(s) == key then
            return false
        end
    end
    list.searches[#list.searches + 1] = Buy.copy(search)
    return true
end

local function range(label, lo, hi)
    if lo and hi then
        return label .. " " .. lo .. "-" .. hi
    end
    if lo or hi then
        return label .. (lo and (" " .. lo .. "+") or (" up to " .. hi))
    end
end

function Buy.describe(search)
    local parts = {}
    local function add(p)
        if p then
            parts[#parts + 1] = p
        end
    end
    add(search.exact and "exact" or nil)
    add(search.typeKey and Buy.typeLabel(search.typeKey) or nil)
    if search.usable then
        add((search.levelsAbove or 0) > 0 and ("usable within " .. search.levelsAbove .. " levels") or "usable")
    end
    add(range("req", search.minReq, search.maxReq))
    add(range("item level", search.minIlvl, search.maxIlvl))
    add(search.maxPrice and ("up to " .. Icons.coins(search.maxPrice)) or nil)
    add(search.rarity and (Buy.RARITY[search.rarity + 1] .. " and up") or nil)
    return table.concat(parts, ", ")
end

local function qualitiesFrom(rarity)
    if not rarity then
        return nil
    end
    local out = {}
    for q = rarity, 6 do
        out[#out + 1] = q
    end
    return out
end

local function liveLevels(query, search)
    query.minLevel = search.minReq or nil
    query.maxLevel = search.maxReq or nil
    if not search.usable then
        return
    end
    local above = search.levelsAbove or 0
    if above == 0 then
        query.usableOnly = true
        return
    end
    local cap = (UnitLevel("player") or 1) + above
    query.maxLevel = query.maxLevel and math.min(query.maxLevel, cap) or cap
end

local function storedLevels(query, search)
    query.usableOnly = search.usable or nil
    query.levelsAbove = search.usable and (search.levelsAbove or 0) > 0 and search.levelsAbove or nil
    query.minRequiredLevel, query.maxRequiredLevel = search.minReq or nil, search.maxReq or nil
    query.minItemLevel, query.maxItemLevel = search.minIlvl or nil, search.maxIlvl or nil
    query.maxUnitPrice = search.maxPrice or nil
end

function Buy.queryOf(search, live)
    local query = { text = search.text or "", exactMatch = search.exact or nil }
    local t = search.typeKey and Buy.typeOf(search.typeKey)
    if t then
        query.categories = { { classId = t[2], subClassId = t[3] } }
    end
    query.qualities = qualitiesFrom(search.rarity)
    if live then
        liveLevels(query, search)
        return query
    end
    storedLevels(query, search)
    return query
end
