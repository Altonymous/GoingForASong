local _, ns = ...
local Logic = ns.Logic

local function myKey(db)
    return db.charKey or ("?" .. tostring(db.charName or ""))
end

Logic.myKey = myKey

function Logic.keyOfProfile(db, name)
    if name == db.charName then
        return myKey(db)
    end
    local p = db.profiles and db.profiles[name]
    return p and p.charKey or ("?" .. name)
end

local function nameOfKey(db, key)
    if key == myKey(db) then
        return db.charName
    end
    for name, p in pairs(db.profiles or {}) do
        if p.charKey == key or "?" .. name == key then
            return name
        end
    end
    return (tostring(key):gsub("^%?", ""):match("^[^%s%-]+")) or tostring(key)
end

local function records(db)
    db.protect = db.protect or {}
    return db.protect
end

function Logic.protection(db, id)
    return id and db.protect and db.protect[id] or nil
end

local function covers(rec, key)
    if not rec then
        return false
    end
    if rec.mode == "all" then
        return not rec.characters[key]
    end
    return rec.characters[key] == true
end

Logic.covers = covers

function Logic.protectValue(db, id)
    local rec = Logic.protection(db, id)
    if not covers(rec, myKey(db)) then
        return nil
    end
    if rec.untilAt then
        return { untilT = rec.untilAt }
    end
    if rec.untilLevel then
        return { untilLevel = rec.untilLevel }
    end
    return true
end

function Logic.protectView(db)
    return setmetatable({}, {
        __index = function(_, id)
            return Logic.protectValue(db, id)
        end,
        __newindex = function(_, id, v)
            if v == nil then
                return Logic.setIgnored(db, id, false)
            end
            Logic.setIgnored(db, id, true)
            local rec = Logic.protection(db, id)
            if rec and type(v) == "table" then
                rec.untilAt, rec.untilLevel = v.untilT, v.untilLevel
            end
        end,
    })
end

local function setUntil(rec, rule, now, level, key)
    rec.untilAt, rec.untilLevel, rec.levelOf = nil, nil, nil
    if rule and rule.days then
        rec.untilAt = (now or 0) + rule.days * 86400
    end
    if rule and rule.levels then
        rec.untilLevel, rec.levelOf = (level or 1) + rule.levels, key
    end
end

function Logic.settleProfiles(db, id)
    local rec = Logic.protection(db, id)
    for name, p in pairs(db.profiles or {}) do
        if covers(rec, Logic.keyOfProfile(db, name)) then
            Logic.unqueueRisky(p, id)
        else
            Logic.unpark(p, id)
        end
    end
end

local function drop(db, id)
    records(db)[id] = nil
    Logic.settleProfiles(db, id)
    if not (db.profiles and db.profiles[db.charName]) then
        Logic.unpark(db, id)
    end
end

function Logic.ignoreList(db)
    local ids, me = {}, myKey(db)
    for id, rec in pairs(db.protect or {}) do
        if covers(rec, me) then
            ids[#ids + 1] = id
        end
    end
    table.sort(ids)
    return ids
end

function Logic.setIgnored(db, itemID, on, rule, now, level)
    local me, rec = myKey(db), Logic.protection(db, itemID)
    if not on then
        if rec then
            if rec.mode == "all" then
                rec.characters[me] = true
            else
                rec.characters[me] = nil
            end
            if rec.mode == "only" and next(rec.characters) == nil then
                records(db)[itemID] = nil
            end
        end
        return Logic.unpark(db, itemID)
    end
    if covers(rec, me) then
        return
    end
    if rec then
        if rec.mode == "all" then
            rec.characters[me] = nil
        else
            rec.characters[me] = true
        end
    else
        rec = { mode = "only", characters = { [me] = true } }
        setUntil(rec, rule, now, level, me)
        records(db)[itemID] = rec
    end
    Logic.unqueueRisky(db, itemID)
end

function Logic.ignoreLeft(v, now)
    if type(v) ~= "table" then
        return nil
    end
    if v.untilLevel then
        return "until level " .. v.untilLevel
    end
    local secs = math.max(0, (v.untilT or now) - now)
    if secs >= 86400 then
        local days = math.ceil(secs / 86400)
        return days .. (days == 1 and " day" or " days")
    end
    local h = math.max(1, math.ceil(secs / 3600))
    return h .. (h == 1 and " hour" or " hours")
end

function Logic.expireIgnores(db, now, level)
    local me, gone = myKey(db), {}
    for id, rec in pairs(db.protect or {}) do
        if
            (rec.untilAt and now >= rec.untilAt) or (rec.untilLevel and rec.levelOf == me and level >= rec.untilLevel)
        then
            gone[#gone + 1] = id
        end
    end
    for _, id in ipairs(gone) do
        drop(db, id)
    end
end

function Logic.ignoreScope(db, id, me, most)
    local rec, mine = Logic.protection(db, id), myKey(db)
    if not rec then
        return "This character"
    end
    local names = {}
    for key in pairs(rec.characters) do
        names[#names + 1] = key == mine and (rec.mode == "all" and "this character" or "This character")
            or nameOfKey(db, key)
    end
    table.sort(names)
    if rec.mode == "all" then
        if #names == 0 then
            return "All characters"
        end
        return "All characters except " .. table.concat(names, ", ")
    end
    if #names == 0 or (#names == 1 and names[1] == "This character") then
        return "This character"
    end
    if most and #names > most then
        return #names .. " characters"
    end
    return table.concat(names, ", ")
end

local function keysOf(db, names)
    local keys = {}
    for name in pairs(names) do
        keys[Logic.keyOfProfile(db, name)] = true
    end
    return keys
end

function Logic.setIgnoreScope(db, id, scope, me)
    local old = Logic.protection(db, id)
    if scope == "none" or (type(scope) == "table" and next(scope) == nil) then
        return drop(db, id)
    end
    local rec = { untilAt = old and old.untilAt, untilLevel = old and old.untilLevel, levelOf = old and old.levelOf }
    if scope == "all" then
        rec.mode, rec.characters = "all", {}
    elseif scope == "me" then
        rec.mode, rec.characters = "only", { [myKey(db)] = true }
    else
        rec.mode, rec.characters = "only", keysOf(db, scope)
    end
    records(db)[id] = rec
    Logic.settleProfiles(db, id)
    if not (db.profiles and db.profiles[db.charName]) then
        if covers(rec, myKey(db)) then
            Logic.unqueueRisky(db, id)
        else
            Logic.unpark(db, id)
        end
    end
end

function Logic.protectWhole(db, id, where, rule, now, level)
    if type(where) == "table" and next(where) == nil then
        return
    end
    Logic.setIgnoreScope(db, id, where == "here" and "me" or where, db.charName)
    local rec = Logic.protection(db, id)
    if rec and rule ~= "keep" then
        setUntil(rec, rule, now, level, myKey(db))
    end
end

function Logic.protectedWhere(db, id)
    local rec = Logic.protection(db, id)
    if not rec then
        return "here"
    end
    if rec.mode == "all" then
        return "all"
    end
    local set, others, me = {}, false, myKey(db)
    for key in pairs(rec.characters) do
        set[nameOfKey(db, key)] = true
        if key ~= me then
            others = true
        end
    end
    return others and set or "here"
end

local function protectLimit(rec, v, name, key)
    if type(v) ~= "table" then
        rec.forever = true
        return
    end
    if v.untilT then
        rec.untilAt = math.max(rec.untilAt or 0, v.untilT)
    end
    if v.untilLevel then
        rec.untilLevel, rec.levelOf = v.untilLevel, key(name)
    end
end

local function migrateAll(acct, key)
    for id, v in pairs(acct.ignoreAll or {}) do
        local rec = { mode = "all", characters = {} }
        for name in pairs(acct.ignoreExcept and acct.ignoreExcept[id] or {}) do
            rec.characters[key(name)] = true
        end
        protectLimit(rec, v, nil, key)
        acct.protect[id] = rec
    end
end

local function migrateProfile(acct, name, p, key)
    for id, v in pairs(p.ignore or {}) do
        local rec = acct.protect[id]
        if rec and rec.mode == "all" then
            rec.characters[key(name)] = nil
        else
            rec = rec or { mode = "only", characters = {} }
            rec.characters[key(name)] = true
            protectLimit(rec, v, name, key)
            acct.protect[id] = rec
        end
    end
end

function Logic.migrateProtect(acct, keyFor)
    acct.protect = acct.protect or {}
    local function key(name)
        return keyFor(name) or ("?" .. name)
    end
    migrateAll(acct, key)
    for name, p in pairs(acct.profiles or {}) do
        migrateProfile(acct, name, p, key)
        p.ignore = nil
        if keyFor(name) then
            p.charKey = p.charKey or keyFor(name)
        end
    end
    for _, rec in pairs(acct.protect) do
        if rec.forever then
            rec.untilAt, rec.untilLevel, rec.levelOf, rec.forever = nil, nil, nil, nil
        end
    end
    acct.ignoreAll, acct.ignoreExcept = nil, nil
end

function Logic.claimKey(acct, name, key)
    local old = "?" .. name
    for _, rec in pairs(acct.protect or {}) do
        if rec.characters[old] then
            rec.characters[old], rec.characters[key] = nil, true
        end
        if rec.levelOf == old then
            rec.levelOf = key
        end
    end
    local p = acct.profiles and acct.profiles[name]
    if p then
        p.charKey = key
    end
end
