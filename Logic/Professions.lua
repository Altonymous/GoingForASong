local _, ns = ...
local Logic = ns.Logic

local SKILL = {
    alchemy = 171,
    blacksmithing = 164,
    enchanting = 333,
    engineering = 202,
    inscription = 773,
    jewelcrafting = 755,
    leatherworking = 165,
    tailoring = 197,
    cooking = 185,
    firstAid = 129,
    fishing = 356,
}

Logic.SKILL = SKILL

Logic.SKILL_NAME = {
    [171] = "Alchemy",
    [164] = "Blacksmithing",
    [333] = "Enchanting",
    [202] = "Engineering",
    [773] = "Inscription",
    [755] = "Jewelcrafting",
    [165] = "Leatherworking",
    [197] = "Tailoring",
    [185] = "Cooking",
    [129] = "First Aid",
    [356] = "Fishing",
    [186] = "Mining",
    [182] = "Herbalism",
    [393] = "Skinning",
}

function Logic.encodeProfessions(profs)
    local ids = {}
    for id in pairs(profs or {}) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    return "P1:" .. table.concat(ids, ",")
end

function Logic.decodeProfessions(text)
    local body = type(text) == "string" and text:match("^P1:([%d,]*)$")
    if not body then
        return nil
    end
    local out = {}
    for id in body:gmatch("%d+") do
        out[tonumber(id)] = true
    end
    return out
end

function Logic.professionNames(profs)
    local names = {}
    for id in pairs(profs or {}) do
        if Logic.SKILL_NAME[id] then
            names[#names + 1] = Logic.SKILL_NAME[id]
        end
    end
    table.sort(names)
    return table.concat(names, ", ")
end

local TRADE_GOODS = {
    [1] = { SKILL.engineering },
    [2] = { SKILL.engineering },
    [3] = { SKILL.engineering },
    [4] = { SKILL.jewelcrafting },
    [5] = { SKILL.tailoring },
    [6] = { SKILL.leatherworking },
    [7] = { SKILL.blacksmithing, SKILL.engineering, SKILL.jewelcrafting },
    [8] = { SKILL.cooking },
    [9] = { SKILL.alchemy, SKILL.inscription },
    [12] = { SKILL.enchanting },
    [16] = { SKILL.inscription },
}

local RECIPES = {
    [1] = SKILL.leatherworking,
    [2] = SKILL.tailoring,
    [3] = SKILL.engineering,
    [4] = SKILL.blacksmithing,
    [5] = SKILL.cooking,
    [6] = SKILL.alchemy,
    [7] = SKILL.firstAid,
    [8] = SKILL.enchanting,
    [9] = SKILL.fishing,
    [10] = SKILL.jewelcrafting,
    [11] = SKILL.inscription,
}

function Logic.professionsFor(classID, subclassID)
    if classID == 7 then
        return TRADE_GOODS[subclassID] or {}
    end
    if classID == 9 and RECIPES[subclassID] then
        return { RECIPES[subclassID] }
    end
    return {}
end

function Logic.professionGuess(db, classID, subclassID, me, canMail)
    local wanted = Logic.professionsFor(classID, subclassID)
    if #wanted == 0 then
        return nil
    end
    local found
    for name, p in pairs(db.profiles or {}) do
        local has = false
        for _, id in ipairs(wanted) do
            if p.professions and p.professions[id] then
                has = true
            end
        end
        if has and not Logic.sameName(name, me) and (not canMail or canMail(name)) then
            if found then
                return nil
            end
            found = name
        end
    end
    return found
end

function Logic.disenchantable(classID, quality)
    return (classID == 2 or classID == 4) and (quality or 0) >= 2 and (quality or 0) <= 4
end

function Logic.disenchanter(db, set, me, canMail)
    if set and set ~= "" and not Logic.sameName(set, me) then
        return set, false
    end
    local found
    for name, p in pairs(db.profiles or {}) do
        if
            p.professions
            and p.professions[SKILL.enchanting]
            and not Logic.sameName(name, me)
            and (not canMail or canMail(name))
        then
            if found then
                return nil
            end
            found = name
        end
    end
    return found, found ~= nil
end

function Logic.characterNames(db, me)
    local names, seen = {}, {}
    for name in pairs(db.profiles or {}) do
        names[#names + 1] = name
        seen[name] = true
    end
    if me and not seen[me] then
        names[#names + 1] = me
    end
    table.sort(names)
    return names
end

function Logic.setAuto(db, itemID, on)
    db.auto[itemID] = on or nil
    if on then
        db.ignore[itemID] = nil
    end
end
