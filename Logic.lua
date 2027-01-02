local _, ns = ...
ns = ns or {}
local Logic = {}
ns.Logic = Logic

Logic.AH_CUT = 0.05
Logic.DEPOSIT_RATE = 0.2

function Logic.accountDefaults()
    return { chars = {}, profiles = {}, protect = {}, rulesets = {}, friendProfessions = {} }
end

-- shared by the characters of one ruleset and faction, such as PvE and Horde: they share an auction house and mail
function Logic.ruleDefaults()
    return { auctionSeen = {}, known = {} }
end

function Logic.fillRule(r)
    for k, v in pairs(Logic.ruleDefaults()) do
        if r[k] == nil then
            r[k] = v
        end
    end
    return r
end

-- Rulesets were once filed under this addon's own words; the mail library's words are the ones now, so the keys
-- match what Going Rate and the mail library call each market.
local OLD_RULESET_WORD = { ["RP PvP"] = "RPPvP", ["RP PvE"] = "RP", Hardcore = "HC" }
function Logic.renameRulesets(rulesets)
    local keys = {}
    for key in pairs(rulesets) do
        keys[#keys + 1] = key
    end
    for _, key in ipairs(keys) do
        local old = rulesets[key]
        local name, faction = key:match("^(.-) (%a*)$")
        local word = name and OLD_RULESET_WORD[name]
        if word then
            local newKey = word .. " " .. faction
            local kept = rulesets[newKey]
            if kept then
                for _, log in ipairs({ "mailLog" }) do
                    kept[log] = kept[log] or {}
                    for _, rec in ipairs(old[log] or {}) do
                        kept[log][#kept[log] + 1] = rec
                    end
                end
            else
                rulesets[newKey] = old
            end
            rulesets[key] = nil
        end
    end
end

-- Friends' shared professions were keyed with the spaces of a two-word name left in; the mail library's form has none.
function Logic.rekeyFriends(friends)
    local out = {}
    for name, v in pairs(friends) do
        local key = SignedSealedDelivered.API.NameKey(name)
        local had = out[key]
        if not had or (v.at or 0) > (had.at or 0) then
            out[key] = v
        end
    end
    return out
end

-- Mail and auction lines from before they named their character cannot be shown per character, so they go.
function Logic.profileDefaults()
    return {
        auto = {},
        queue = {},
        queueAmt = {},
        keep = {},
        sold = {},
        bought = {},
        bags = {},
        bank = {},
        guild = {},
        noGray = {},
        override = {},
        parked = {},
        mailFor = {},
        professions = {},
        opts = {
            grayOn = true,
            autoOnOpen = true,
            keepForever = true,
            keepNum = 30,
            keepUnit = "days",
            limitMode = "percent",
            limitPercent = 20,
            limitCopper = 200,
            basis = "item",
            cutOn = true,
            safety = false,
            staleOn = true,
            staleNum = 3,
            staleUnit = "days",
            mailTo = "",
            hideGameMail = true,
            hideGameAuction = true,
            postRule = "undercut",
            postUndercutNum = 1,
            postUndercutUnit = "copper",
            postHours = 8,
            mailHistForever = true,
            mailHistNum = 90,
            mailHistUnit = "days",
            auctionHistForever = true,
            auctionHistNum = 90,
            auctionHistUnit = "days",
            auctionProfit = "received",
            bagsHideEmpty = true,
            keepFilter = false,
            baitListings = 15,
            baitOutlier = 3,
            baitJump = 5,
            baitSlope = 50,
            repairFreshMins = 15,
            linkPreview = false,
            bagScale = 1,
            tipVendor = true,
            tipAuction = true,
            tipDisenchant = true,
            tipMaterials = true,
            craftCost = true,
        },
    }
end

-- Settings of the Advisor window, which the bag window replaced.
local ADVISOR_OPTS = {
    "openOn",
    "groupBy",
    "hideEmpty",
    "soldGroupBy",
    "soldHideEmpty",
    "mailGroupBy",
    "mailHideEmpty",
    "auctionGroupBy",
    "auctionHideEmpty",
    "postOffer",
    "mailAsk",
    "postSource",
    "windowScale",
    "keys",
    "colTags",
    "colVendor",
    "colAH",
    "colProfit",
    "colRec",
}

local function fillMissing(into, from)
    for k, v in pairs(from) do
        if into[k] == nil then
            into[k] = v
        end
    end
end

function Logic.fillAccount(db)
    fillMissing(db, Logic.accountDefaults())
    return db
end

function Logic.fillProfile(p)
    local d = Logic.profileDefaults()
    if p.opts then
        p.opts.clickLeft, p.opts.clickRight, p.opts.clickMiddle = nil, nil, nil
    end
    p.opts = p.opts or {}
    if p.opts.staleDays and not p.opts.staleNum then
        p.opts.staleNum, p.opts.staleUnit = p.opts.staleDays, "days"
    end
    p.opts.staleDays = nil
    if p.opts.postRule == "same" then
        p.opts.postRule = "lowest"
    elseif p.opts.postRule == "copper" then
        p.opts.postRule = "undercut"
    end
    if p.opts.postRule == "percent" then
        p.opts.postRule, p.opts.postUndercutUnit, p.opts.postUndercutNum =
            "undercut", "percent", p.opts.postPercent or 5
    end
    p.opts.postPercent = nil
    p.opts.postAsk = nil
    local o2 = p.opts
    o2.auctionMode, o2.mailOn, o2.postOn = nil, nil, nil
    if o2.histForever ~= nil then
        for _, who in ipairs({ "mail", "auction" }) do
            if o2[who .. "HistForever"] == nil then
                o2[who .. "HistForever"], o2[who .. "HistNum"], o2[who .. "HistUnit"] =
                    o2.histForever, o2.histNum, o2.histUnit
            end
        end
        o2.histForever, o2.histNum, o2.histUnit = nil, nil, nil
    end
    for _, k in ipairs(ADVISOR_OPTS) do
        o2[k] = nil
    end
    p.collapsed, p.lastTab = nil, nil
    -- the Disenchant action was removed; its queued items would otherwise wait for nothing
    for id, q in pairs(p.queue or {}) do
        if tostring(q):match("^disenchant") then
            p.queue[id] = nil
        end
    end
    for _, amt in pairs(p.queueAmt or {}) do
        amt.disenchant = nil
    end
    -- bank and guild bank copies were kept here before Syndicator became the one source
    if p.bank then
        p.bank.saved = nil
    end
    if p.guild then
        p.guild.saved = nil
    end
    local o = d.opts
    d.opts = nil
    fillMissing(p, d)
    fillMissing(p.opts, o)
    return p
end

-- everything in one table, as the tests use it
function Logic.fillDefaults(db)
    Logic.fillRule(Logic.fillProfile(Logic.fillAccount(db)))
    if db.ignore == nil then
        db.ignore = Logic.protectView(db)
    end
    return db
end

function Logic.matches(query, ...)
    query = (query or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if query == "" then
        return true
    end
    local fields = { ... }
    for word in query:gmatch("%S+") do
        local found = false
        for _, f in ipairs(fields) do
            if tostring(f or ""):lower():find(word, 1, true) then
                found = true
                break
            end
        end
        if not found then
            return false
        end
    end
    return true
end

function Logic.toCopper(g, s, c)
    return (tonumber(g) or 0) * 10000 + (tonumber(s) or 0) * 100 + (tonumber(c) or 0)
end

function Logic.splitCopper(n)
    n = math.max(0, math.floor(tonumber(n) or 0))
    return math.floor(n / 10000), math.floor(n % 10000 / 100), n % 100
end

function Logic.money(n)
    if n == nil then
        return "|cff888888-|r"
    end
    local sign = n < 0 and "-" or ""
    local g, s, c = Logic.splitCopper(math.abs(n))
    local parts = {}
    if g > 0 then
        parts[#parts + 1] = "|cffffd700" .. g .. "g|r"
    end
    if s > 0 or g > 0 then
        parts[#parts + 1] = "|cffc0c0c0" .. s .. "s|r"
    end
    parts[#parts + 1] = "|cffc87533" .. c .. "c|r"
    return sign .. table.concat(parts, " ")
end

function Logic.plainMoney(n)
    local g, s, c = Logic.splitCopper(n)
    if g > 0 then
        return ("%dg %ds %dc"):format(g, s, c)
    end
    if s > 0 then
        return ("%ds %dc"):format(s, c)
    end
    return c .. "c"
end

-- every loss reads the same, in the item list and History alike
function Logic.loss(n)
    return "|cffe06060-" .. Logic.plainMoney(math.abs(n)) .. "|r"
end

function Logic.ago(seconds)
    seconds = math.max(0, math.floor(seconds or 0))
    if seconds < 60 then
        return "just now"
    end
    local d = math.floor(seconds / 86400)
    local h = math.floor(seconds % 86400 / 3600)
    local m = math.floor(seconds % 3600 / 60)
    if d > 0 then
        return ("%dd %dh ago"):format(d, h)
    end
    if h > 0 then
        return ("%dh %dm ago"):format(h, m)
    end
    return ("%dm ago"):format(m)
end

function Logic.agoColor(seconds)
    if seconds == nil then
        return 0.6, 0.6, 0.6
    end
    if seconds < 12 * 3600 then
        return 0.5, 0.84, 0.54
    end
    if seconds < 3 * 86400 then
        return 1, 0.75, 0.3
    end
    return 1, 0.45, 0.45
end

-- Protection is one record per item for the whole account: { mode = "all" | "only", characters = set of character
-- keys, untilAt = time, untilLevel = level, levelOf = key }. For "all" the set holds the characters it was lifted on,
-- so characters made later are covered; for "only" it holds the characters it covers. A level limit counts on the
-- character that set it.
local function myKey(db)
    return db.charKey or ("?" .. tostring(db.charName or ""))
end
Logic.myKey = myKey

-- a character known only by its profile name until it logs in is keyed "?Name"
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

-- what this character sees for an item: true for good, { untilT } or { untilLevel } for a limit, nil when free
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

-- db.ignore as the rest of the addon reads it: this character's protection, one item at a time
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

-- rule: nil protects for good, { days = n } until then, { levels = n } until this character gains n levels.
-- On protects this character; off lifts it on this character only.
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

-- how long an ignored item stays hidden, in words; nil when it is hidden for good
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

-- most: past that many names, a count stands in for them, as a tooltip line has no room for a long list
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

function Logic.ignoreSet(db, id, names)
    local set, rec = {}, Logic.protection(db, id)
    for _, n in ipairs(names) do
        if covers(rec, Logic.keyOfProfile(db, n)) then
            set[n] = true
        end
    end
    return set
end

local function keysOf(db, names)
    local keys = {}
    for name in pairs(names) do
        keys[Logic.keyOfProfile(db, name)] = true
    end
    return keys
end

-- scope: "me", "all", "none" (unprotected on every character), or a set of character names; a running limit stays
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
    -- settling reaches this character through its own profile, when it has one yet
    if not (db.profiles and db.profiles[db.charName]) then
        if covers(rec, myKey(db)) then
            Logic.unqueueRisky(db, id)
        else
            Logic.unpark(db, id)
        end
    end
end

-- The Protect box's whole-item protection: where is "here", "all" or a set of character names; rule "keep" leaves
-- a running limit as it is, nil protects until unprotected, { days } or { levels } sets a limit.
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

-- Where the Protect box should open for an item: "all", a set of names when it covers others, else "here".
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

-- One record per item from the old per-character lists, the all-characters list and its exceptions. keyFor turns a
-- profile name into a character key; a name it cannot place is kept as "?Name" until that character logs in.
function Logic.migrateProtect(acct, keyFor)
    acct.protect = acct.protect or {}
    local function key(name)
        return keyFor(name) or ("?" .. name)
    end
    local function limit(rec, v, name)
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
    for id, v in pairs(acct.ignoreAll or {}) do
        local rec = { mode = "all", characters = {} }
        for name in pairs(acct.ignoreExcept and acct.ignoreExcept[id] or {}) do
            rec.characters[key(name)] = true
        end
        limit(rec, v)
        acct.protect[id] = rec
    end
    for name, p in pairs(acct.profiles or {}) do
        for id, v in pairs(p.ignore or {}) do
            local rec = acct.protect[id]
            if rec and rec.mode == "all" then
                rec.characters[key(name)] = nil
            else
                rec = rec or { mode = "only", characters = {} }
                rec.characters[key(name)] = true
                limit(rec, v, name)
                acct.protect[id] = rec
            end
        end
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

-- A character placed as "?Name" by the migration takes its real key the first time it logs in.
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

-- Trade goods and recipes by the professions that use them, as skill line IDs. Metal and herbs serve more than one,
-- so a guess needs exactly one character with any of them. Elemental serves nearly all and is left out.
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

-- Professions shared between Battle.net friends: "P1:" and the skill line IDs, comma separated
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

-- The one other character of yours with a profession that uses the item, or nil when none or several have one.
-- canMail(name) leaves out characters on another ruleset or faction.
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

-- Green to epic weapons and armour can be disenchanted
function Logic.disenchantable(classID, quality)
    return (classID == 2 or classID == 4) and (quality or 0) >= 2 and (quality or 0) <= 4
end

-- The account's Disenchanter: the one set in Settings, else the one other character of yours who is an Enchanter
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

-- What disenchanting an item is worth on average, from the generated table and a price for each material.
-- nil when no bracket covers it or a material has no price.
function Logic.disenchantValue(data, classID, quality, itemLevel, priceOf)
    for _, b in ipairs(data or {}) do
        if b.class == classID and b.quality == quality and itemLevel >= b.minLevel and itemLevel <= b.maxLevel then
            local value = 0
            for _, r in ipairs(b.results) do
                local price = priceOf(r.itemID)
                if not price then
                    return nil
                end
                value = value + r.chance / 100 * (r.minQuantity + r.maxQuantity) / 2 * price
            end
            return math.floor(value + 0.5), b.skill
        end
    end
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

function Logic.count(t)
    local n = 0
    for _ in pairs(t) do
        n = n + 1
    end
    return n
end

function Logic.netAH(ahUnit, opts)
    return ahUnit * (opts.cutOn and (1 - Logic.AH_CUT) or 1)
end

-- the 8-hour deposit, per item; lost when a listing does not sell
function Logic.depositEa(vendorUnit)
    return vendorUnit * Logic.DEPOSIT_RATE
end

-- The one auction price everything reads: what posting it now would list at, once the live auction house has been
-- checked for it (or a price typed or picked), else the last price seen.
function Logic.unitPrice(e)
    return e.liveUnit or e.ahUnit
end

-- a repair is paid before posting, so it comes off what the auction house pays; the vendor buys it as it is
function Logic.profitEa(e, opts)
    local unit = Logic.unitPrice(e)
    if not unit then
        return nil
    end
    local p = Logic.netAH(unit, opts) - e.vendorUnit - (e.repair or 0) / math.max(1, e.count or 1)
    if opts.safety then
        p = p - Logic.depositEa(e.vendorUnit)
    end
    return p
end

-- share of listings that must sell for the AH to beat the vendor
function Logic.needPct(e, opts)
    local unit = Logic.unitPrice(e)
    if not unit then
        return nil
    end
    local p = Logic.netAH(unit, opts) - e.vendorUnit
    if p <= 0 then
        return nil
    end
    local d = Logic.depositEa(e.vendorUnit)
    if d <= 0 then
        return nil
    end
    return math.floor(100 * d / (p + d) + 0.5)
end

-- "vendor", "auction", "scan" (it can be listed but there is no usable price) or "" (it cannot be sold on the AH).
Logic.STALE_UNITS = { minutes = 60, hours = 3600, days = 86400, weeks = 604800 }

function Logic.staleSeconds(o)
    return (o.staleNum or 3) * (Logic.STALE_UNITS[o.staleUnit] or 86400)
end

local totalsCache = {}

-- Per item name: how many listings sold and expired, the gold the sales paid, and the items in each.
function Logic.listingTotals(log)
    if not log then
        return {}
    end
    if totalsCache.log == log and totalsCache.n == #log then
        return totalsCache.by
    end
    local by = {}
    for _, r in ipairs(log) do
        local t = by[r.name]
        if not t then
            t = { sold = 0, expired = 0, received = 0, soldItems = 0, expiredItems = 0 }
            by[r.name] = t
        end
        local n = r.count or 1
        if r.kind == "sold" then
            t.sold, t.received, t.soldItems = t.sold + 1, t.received + (r.received or 0), t.soldItems + n
        elseif r.kind == "expired" then
            t.expired, t.expiredItems = t.expired + 1, t.expiredItems + n
        end
    end
    totalsCache.log, totalsCache.n, totalsCache.by = log, #log, by
    return by
end

-- Share of listings that sell, leaning toward 50% until the item has a record.
local function sellRate(t)
    return (t.sold + 1) / (t.sold + t.expired + 2)
end

-- The share of listings that must sell for the auction house to beat the vendor, 0 to 1; nil when it never does.
local function breakEven(e, opts)
    local p = Logic.netAH(Logic.unitPrice(e), opts) - e.vendorUnit
    local d = Logic.depositEa(e.vendorUnit)
    if p <= 0 or d <= 0 then
        return nil
    end
    return d / (p + d)
end

-- What every auction listing did, in the old log's shape; the addon swaps in Going Rate's record
function Logic.auctionRecord(db)
    return db.auctionLog
end

-- True when the item has failed before and its record says it sells less often than it needs to
-- to beat the vendor at today's prices.
function Logic.losesOnAuction(e, db)
    if not e.name or not Logic.unitPrice(e) or (e.vendorUnit or 0) <= 0 then
        return false
    end
    local t = Logic.listingTotals(Logic.auctionRecord(db))[e.name]
    if not t or t.expired == 0 then
        return false
    end
    local need = breakEven(e, db.opts)
    return need ~= nil and sellRate(t) < need
end

-- Tooltip lines about the item's failed listings; nil when it has never failed.
function Logic.failLines(e, db)
    local t = e.name and Logic.listingTotals(Logic.auctionRecord(db))[e.name]
    if not t or t.expired == 0 then
        return nil
    end
    local lines = { ("Auction record: sold %d, failed %d."):format(t.sold, t.expired) }
    if Logic.losesOnAuction(e, db) then
        lines[2] = ("At this price it has to sell %d%% of the time to beat the vendor, and it has sold %d%%."):format(
            math.floor(breakEven(e, db.opts) * 100 + 0.5),
            math.floor(100 * t.sold / (t.sold + t.expired) + 0.5)
        )
    end
    return lines
end

-- ageSecs: how long ago this item's price was seen (nil when unknown)
-- ignoreRecord: leave out what the item's past listings did
function Logic.recommend(e, db, ageSecs, ignoreRecord)
    local o = db.opts
    if e.bound then
        return ""
    end
    local unit = Logic.unitPrice(e)
    if not (unit and unit > 0) then
        return "scan"
    end
    -- another character's item has no sell price until the client has loaded it
    if e.vendorUnit == nil then
        return "scan"
    end
    if not e.liveUnit and o.staleOn and ageSecs and ageSecs > Logic.staleSeconds(o) then
        return "scan"
    end
    if e.vendorUnit == 0 then
        return "auction"
    end
    local profit = Logic.profitEa(e, o)
    local belowLimit
    if o.limitMode == "percent" then
        belowLimit = profit < e.vendorUnit * (o.limitPercent or 0) / 100
    else
        local scale = (o.basis == "stack") and (e.count or 1) or 1
        belowLimit = profit * scale < (o.limitCopper or 0)
    end
    if belowLimit then
        return "vendor"
    end
    if not ignoreRecord and Logic.losesOnAuction(e, db) then
        return "vendor"
    end
    return "auction"
end

-- Stacks to sell so that `keep` items stay: the biggest stacks go first and the last one may be a part of a stack.
-- Returns { { e = stack, take = n }, ... }; an empty list when nothing is above the keep amount.
function Logic.sellPlan(stacks, keep)
    local total = 0
    for _, s in ipairs(stacks) do
        total = total + s.count
    end
    local left = total - (keep or 0)
    local sorted = {}
    for _, s in ipairs(stacks) do
        sorted[#sorted + 1] = s
    end
    table.sort(sorted, function(a, b)
        return a.count > b.count
    end)
    local plan = {}
    for _, s in ipairs(sorted) do
        if left <= 0 then
            break
        end
        local take = math.min(s.count, left)
        plan[#plan + 1] = { e = s, take = take }
        left = left - take
    end
    return plan
end

local function stacksOf(entries, itemID, usable)
    local out = {}
    for _, e in ipairs(entries) do
        if e.itemID == itemID and usable(e) then
            out[#out + 1] = e
        end
    end
    return out
end

function Logic.autoTargets(entries, db)
    local out, planned = {}, {}
    local map = Logic.stackActMap(entries, db)
    local function info(e)
        return map[e] or {}
    end
    -- stacks queued by amount for something else, or held back, stay out of the whole-item selling
    local function sellable(e)
        local i = info(e)
        return not e.inSet and e.vendorUnit > 0 and i.act == "vendor" and not i.amount
    end
    for _, e in ipairs(entries) do
        if db.auto[e.itemID] and sellable(e) then
            local keep = Logic.partProtect(db, e.itemID)
            if not keep then
                out[#out + 1] = { e = e, how = "Auto" }
            elseif not planned[e.itemID] then
                planned[e.itemID] = true
                for _, t in ipairs(Logic.sellPlan(stacksOf(entries, e.itemID, sellable), keep)) do
                    out[#out + 1] = { e = t.e, how = "Auto", take = t.take < t.e.count and t.take or nil }
                end
            end
        end
    end
    for _, e in ipairs(entries) do
        local i = info(e)
        local queued = i.act == "vendor" and (i.amount or (db.queue[e.itemID] == "vendor" and not db.auto[e.itemID]))
        if queued and not e.inSet and e.vendorUnit > 0 then
            out[#out + 1] = { e = e, how = "Queue" }
        end
    end
    for _, e in ipairs(entries) do
        if Logic.graySells(db, e) and sellable(e) then
            out[#out + 1] = { e = e, how = "Gray" }
        end
    end
    return out
end

-- most valuable item first; stacks of the same item stay together, biggest stack first
function Logic.sortByValue(list)
    local best = {}
    for _, e in ipairs(list) do
        local v = e.vendorUnit * e.count
        if v > (best[e.itemID] or -1) then
            best[e.itemID] = v
        end
    end
    table.sort(list, function(a, b)
        if a.itemID ~= b.itemID then
            local av, bv = best[a.itemID], best[b.itemID]
            if av ~= bv then
                return av > bv
            end
            local an, bn = a.name or "", b.name or ""
            if an ~= bn then
                return an < bn
            end
            return a.itemID < b.itemID
        end
        if a.count ~= b.count then
            return a.count > b.count
        end
        if a.bag ~= b.bag then
            return (a.bag or 0) < (b.bag or 0)
        end
        return (a.slot or 0) < (b.slot or 0)
    end)
    return list
end

function Logic.sum(list)
    local total = 0
    for _, e in ipairs(list) do
        total = total + e.vendorUnit * e.count
    end
    return total
end

-- Categories that only hold other categories take no items themselves, so they get no header.
function Logic.leafCategories(categories)
    local isParent = {}
    for _, c in ipairs(categories) do
        if c.parent then
            isParent[c.parent] = true
        end
    end
    local out = {}
    for _, c in ipairs(categories) do
        if not isParent[c.key] then
            out[#out + 1] = c
        end
    end
    return out
end

local UNIT_SECONDS = { hours = 3600, days = 86400, weeks = 604800, months = 2592000 }
Logic.UNIT_SECONDS = UNIT_SECONDS

function Logic.addSold(db, rec)
    db.sold[#db.sold + 1] = rec
end

function Logic.addBought(db, rec)
    db.bought = db.bought or {}
    db.bought[#db.bought + 1] = rec
end

-- what was bought from a vendor is kept as long as what was sold to one
function Logic.pruneSold(db, now)
    local o = db.opts
    if o.keepForever then
        return 0
    end
    local limit = (o.keepNum or 30) * (UNIT_SECONDS[o.keepUnit] or 86400)
    local removed = 0
    for _, key in ipairs({ "sold", "bought" }) do
        local kept = {}
        for _, r in ipairs(db[key] or {}) do
            if now - r.t <= limit then
                kept[#kept + 1] = r
            else
                removed = removed + 1
            end
        end
        db[key] = kept
    end
    return removed
end

-- newest first: this session, then earlier today, then one group per day.
-- dayKey(t) returns a sortable day string; label(dayKey) its heading. amount(r) is what each record adds to the group total.
function Logic.dayGroups(list, sessionID, now, dayKey, label, amount)
    local groups, byKey = {}, {}
    local today, yesterday = dayKey(now), dayKey(now - 86400)
    local function add(key, title, order, r)
        local g = byKey[key]
        if not g then
            g = { key = key, title = title, order = order, items = {}, total = 0, count = 0 }
            byKey[key] = g
            groups[#groups + 1] = g
        end
        g.items[#g.items + 1] = r
        if not r.back then
            g.total = g.total + (amount(r) or 0)
            g.count = g.count + 1
        end
    end
    for i = #list, 1, -1 do
        local r = list[i]
        local dk = dayKey(r.t)
        if sessionID and r.session == sessionID then
            add("session", "This session", 0, r)
        elseif dk == today then
            add("today", sessionID and "Earlier today" or "Today", 1, r)
        elseif dk == yesterday then
            add("yesterday", "Yesterday", 2, r)
        else
            add(dk, label(dk), 3, r)
        end
    end
    table.sort(groups, function(a, b)
        if a.order ~= b.order then
            return a.order < b.order
        end
        return a.key > b.key
    end)
    return groups
end

function Logic.soldGroups(db, sessionID, now, dayKey, label)
    return Logic.dayGroups(db.sold, sessionID, now, dayKey, label, function(r)
        return r.total
    end)
end

-- one entry per item from records listed newest first: sales and items counted, money added, latest time.
-- Bought back sales are not counted; they are tallied in back.
function Logic.perItem(records)
    local by, out = {}, {}
    for _, r in ipairs(records) do
        local k = r.itemID or r.name
        local a = by[k]
        if not a then
            a = {
                itemID = r.itemID,
                name = r.name,
                icon = r.icon,
                quality = r.quality,
                link = r.link,
                to = r.to,
                category = r.category,
                sales = 0,
                count = 0,
                total = 0,
                back = 0,
                last = r.t,
            }
            by[k] = a
            out[#out + 1] = a
        end
        if r.back then
            a.back = a.back + 1
        else
            a.sales = a.sales + 1
            a.count = a.count + (r.count or 1)
            a.total = a.total + (r.total or 0)
        end
        if r.t > a.last then
            a.last = r.t
        end
    end
    return out
end

-- entries in the new vendor buyback list that the old list did not have (matched by item and quantity)
function Logic.newBuybacks(old, new)
    local left = {}
    for _, o in ipairs(old or {}) do
        local k = tostring(o.itemID) .. ":" .. tostring(o.qty)
        left[k] = (left[k] or 0) + 1
    end
    local out = {}
    for _, n in ipairs(new or {}) do
        local k = tostring(n.itemID) .. ":" .. tostring(n.qty)
        if (left[k] or 0) > 0 then
            left[k] = left[k] - 1
        else
            out[#out + 1] = n
        end
    end
    return out
end

-- a sale already recorded by this addon in the last few seconds, not yet claimed by a buyback entry
function Logic.findOwnSale(db, itemID, qty, now)
    for i = #db.sold, 1, -1 do
        local r = db.sold[i]
        if now - r.t > 10 then
            return nil
        end
        if r.itemID == itemID and r.count == qty and not r.claimed then
            return r
        end
    end
end

-- the newest matching sale that was not already bought back
-- Where a Ctrl+Shift+clicked link goes: the group first, then whoever a whisper was last swapped with in the
-- last minute, then Trade where it exists, else Say. at: { raid, instance, party, whisper = { name, t }, now, trade }.
Logic.WHISPER_SECS = 60

function Logic.linkTarget(at)
    if at.raid then
        return "RAID"
    end
    if at.instance then
        return "INSTANCE_CHAT"
    end
    if at.party then
        return "PARTY"
    end
    local w = at.whisper
    if w and w.name and at.now - w.t <= Logic.WHISPER_SECS then
        return "WHISPER", w.name
    end
    if at.trade then
        return "CHANNEL", at.trade
    end
    return "SAY"
end

-- 0 or nothing clears it, so an item keeps none unless asked.
function Logic.setKeep(db, itemID, n)
    n = tonumber(n)
    db.keep[itemID] = n and n >= 1 and math.floor(n) or nil
end

-- How many of an item are held back by Protect an amount; nil when none are, or when all of it is protected.
-- A one-time pass through protection for one action, said yes to in the confirm box; it ends with that action.
function Logic.overridden(db, itemID, act)
    local o = db.override
    return act ~= nil and o ~= nil and o[itemID] == act
end

function Logic.dropOverrides(db, act)
    for id, a in pairs(db.override or {}) do
        if a == act then
            db.override[id] = nil
        end
    end
end

function Logic.setOverride(db, itemID, act)
    if not db.override then
        db.override = {}
    end
    db.override[itemID] = act
end

-- act: the action asking; one passed through protection holds nothing back
function Logic.partProtect(db, itemID, act)
    if Logic.overridden(db, itemID, act) then
        return nil
    end
    if db.ignore and db.ignore[itemID] ~= nil then
        return nil
    end
    return db.keep and db.keep[itemID] or nil
end

function Logic.markBuyback(db, itemID, qty, now)
    for i = #db.sold, 1, -1 do
        local r = db.sold[i]
        if r.itemID == itemID and not r.back and (qty == nil or r.count == qty) then
            r.back = now
            return r
        end
    end
end

-- One queue entry per item: which action it waits for, once or every visit. Vendor every visit is the
-- Auto-Sell List; auction keeps its older "once" and "always" values, which saved data already holds.
Logic.QUEUE_ACTIONS = { "auction", "vendor", "mail", "bank" }

function Logic.grayItem(db, e)
    return db.opts.grayOn
        and e.category == "junk"
        and (e.vendorUnit or 0) > 0
        and not e.inSet
        and not db.ignore[e.itemID]
end

-- A gray sells every visit unless it is queued for something else or was taken off by hand.
function Logic.graySells(db, e)
    return Logic.grayItem(db, e) and not db.auto[e.itemID] and db.queue[e.itemID] == nil and not db.noGray[e.itemID]
end

-- Pass the entry to count a gray that sells on its own as queued for the vendor every visit.
function Logic.queueOf(db, itemID, e)
    if db.auto[itemID] then
        return "vendor", true
    end
    local q = db.queue[itemID]
    if q == nil then
        if e and Logic.graySells(db, e) then
            return "vendor", true
        end
        return nil
    end
    if q == "vendor" then
        return "vendor", false
    end
    if q == "once" or q == true then
        return "auction", false
    end
    if q == "always" then
        return "auction", true
    end
    local act, rest = tostring(q):match("^(%a+)(.*)$")
    return act, rest == ":always"
end

local ACT_NAME = { vendor = "Vendor", auction = "Auction", mail = "Mail", bank = "Bank" }

-- The Tags column: what rules and queues hold an item, most binding first.
function Logic.tags(db, e)
    local id, out = e.itemID, {}
    if db.ignore[id] ~= nil then
        out[#out + 1] = "Protected"
    elseif db.keep and (db.keep[id] or 0) > 0 then
        out[#out + 1] = "Keep " .. db.keep[id]
    end
    if db.auto[id] then
        out[#out + 1] = "Auto-Sell"
    else
        local act, always = Logic.queueOf(db, id, e)
        if act then
            out[#out + 1] = (ACT_NAME[act] or act) .. (always and " always" or " once")
        end
    end
    if db.override and db.override[id] then
        out[#out + 1] = "Pass"
    end
    return out
end

function Logic.mailAlways(db, itemID)
    local act, always = Logic.queueOf(db, itemID)
    return act == "mail" and always == true
end

-- Protecting an item takes it off every queue but the bank's, which cannot lose it. What it was queued for and its
-- Auto-Sell entry are kept aside, not lost, and come back on Unprotect; a one-time pass is simply dropped.
function Logic.unqueueRisky(db, itemID)
    if db.override then
        db.override[itemID] = nil
    end
    db.parked = db.parked or {}
    local saved = db.parked[itemID] or {}
    if db.auto[itemID] then
        saved.auto = db.auto[itemID]
    end
    if db.queue[itemID] ~= nil and Logic.queueOf(db, itemID) ~= "bank" then
        saved.queue = db.queue[itemID]
    end
    if Logic.queueOf(db, itemID) ~= "bank" then
        Logic.setQueue(db, itemID, nil)
    end
    db.auto[itemID] = nil
    local amt = db.queueAmt[itemID]
    if amt then
        for k, v in pairs(amt) do
            if k ~= "bank" then
                saved.queueAmt = saved.queueAmt or {}
                saved.queueAmt[k] = v
            end
        end
        local bank = amt.bank
        db.queueAmt[itemID] = bank and { bank = bank } or nil
    end
    db.parked[itemID] = next(saved) and saved or nil
end

-- Puts back what protecting the item kept aside, where nothing newer has taken its place.
function Logic.unpark(db, itemID)
    local saved = db.parked and db.parked[itemID]
    if not saved then
        return
    end
    db.parked[itemID] = nil
    if saved.queue ~= nil and db.queue[itemID] == nil then
        db.queue[itemID] = saved.queue
    end
    if saved.auto and db.queue[itemID] == nil then
        db.auto[itemID] = saved.auto
    end
    if saved.queueAmt then
        local amt = db.queueAmt[itemID] or {}
        for k, v in pairs(saved.queueAmt) do
            if amt[k] == nil then
                amt[k] = v
            end
        end
        db.queueAmt[itemID] = amt
    end
end

function Logic.setQueue(db, itemID, act, always)
    db.queue[itemID], db.auto[itemID] = nil, nil
    -- a pass through protection is for the queue it was given for; leaving that queue ends it
    if db.override and db.override[itemID] and db.override[itemID] ~= act then
        db.override[itemID] = nil
    end
    if not act then
        return
    end
    if act == "vendor" then
        if always then
            db.auto[itemID] = true
        else
            db.queue[itemID] = "vendor"
        end
    elseif act == "auction" then
        db.queue[itemID] = always and "always" or "once"
    else
        db.queue[itemID] = always and (act .. ":always") or act
    end
end

-- Left-click turns "once" on or off, right-click "every visit".
function Logic.cycleQueue(db, itemID, act, button, e)
    local cur, always = Logic.queueOf(db, itemID, e)
    local want = button == "RightButton"
    local grayRepeat = e and act == "vendor" and want and Logic.grayItem(db, e)
    if cur == act and always == want then
        Logic.setQueue(db, itemID, nil)
        if grayRepeat then
            db.noGray[itemID] = true
        end
    elseif grayRepeat then
        Logic.setQueue(db, itemID, nil)
        db.noGray[itemID] = nil
    else
        Logic.setQueue(db, itemID, act, want)
    end
end

-- An item queued for auction that now earns less there than from a vendor (a repair, a fallen price) leaves the
-- auction queue, so its recommendation (Vendor) shows again. Returns the names taken off.
function Logic.dropLosers(db, entries, opts)
    local out = {}
    for _, e in ipairs(entries) do
        local amt = db.queueAmt and db.queueAmt[e.itemID]
        local queued = Logic.queueOf(db, e.itemID) == "auction" or (amt and amt.auction)
        -- a price being typed or picked is the gamer's call, not a reason to take the item off
        local p = queued and not e.bound and not e.handPriced and e.vendorUnit and Logic.profitEa(e, opts)
        if p and p < 0 then
            if Logic.queueOf(db, e.itemID) == "auction" then
                Logic.setQueue(db, e.itemID, nil)
            end
            if amt then
                amt.auction = nil
                if next(amt) == nil then
                    db.queueAmt[e.itemID] = nil
                end
            end
            out[#out + 1] = e.name or ("item " .. e.itemID)
        end
    end
    return out
end

-- the mail library owns name matching, so a surname, a -Ruleset suffix or a no-break space reads the same everywhere
local function sameName(a, b)
    return SignedSealedDelivered.API.SameName(a, b)
end
Logic.sameName = sameName

-- Who an item is mailed to, in the order they were picked: { name, amount (nil is all of it), once }. A once pick
-- is a one-off favor and goes after it is sent; a remembered one stays, so the next Mail click does not ask.
function Logic.mailRecipients(db, itemID)
    return db.mailFor and db.mailFor[itemID] or {}
end

-- guessed: picked from professions, not by the gamer; any pick of theirs replaces it. disenchant: sent to be disenchanted
function Logic.addMailRecipient(db, itemID, name, amount, remember, guessed, disenchant)
    db.mailFor = db.mailFor or {}
    local list = db.mailFor[itemID] or {}
    for i = #list, 1, -1 do
        if sameName(list[i].name, name) or list[i].guessed then
            table.remove(list, i)
        end
    end
    list[#list + 1] = {
        name = name,
        amount = amount,
        once = not remember or nil,
        guessed = guessed or nil,
        disenchant = disenchant or nil,
    }
    db.mailFor[itemID] = list
end

function Logic.removeMailRecipient(db, itemID, name)
    local list = db.mailFor and db.mailFor[itemID]
    if not list then
        return
    end
    for i = #list, 1, -1 do
        if name == nil or sameName(list[i].name, name) then
            table.remove(list, i)
        end
    end
    if #list == 0 then
        db.mailFor[itemID] = nil
    end
end

-- How free (what can be mailed, above any protected amount) is shared out: the first picked gets theirs in full,
-- the next what is left; an amount of nil takes all that is left. short is what is missing for that person.
function Logic.mailShares(list, free)
    local out, left = {}, free or 0
    for _, r in ipairs(list) do
        local want = r.amount or left
        local give = math.min(want, left)
        left = left - give
        out[#out + 1] = { name = r.name, give = give, want = r.amount, short = r.amount and (want - give) or 0 }
    end
    return out
end

function Logic.mailLine(list, free, guessed)
    if #list == 0 then
        return nil
    end
    guessed = guessed or (#list == 1 and list[1].guessed)
    local shares = Logic.mailShares(list, free)
    if #shares == 1 and not shares[1].want then
        -- "set" is the Disenchanter named in Settings; any other is an Enchanter found by profession
        if list[1].disenchant then
            return "Disenchant: mail to "
                .. shares[1].name
                .. (list[1].disenchant == "set" and " (Disenchanter)" or " (Enchanter)")
        end
        return "Mail to " .. shares[1].name .. (guessed and ", guessed" or "")
    end
    local parts, short = {}, 0
    for _, s in ipairs(shares) do
        parts[#parts + 1] = s.name .. " " .. (s.want or s.give)
        short = short + s.short
    end
    return "Mail to " .. table.concat(parts, ", ") .. (short > 0 and (" |cffff8a1f(" .. short .. " short)|r") or "")
end

-- After n went to name: a once pick is done when it got all it asked for (or everything, with no amount), and a
-- shortfall stays queued for them as a smaller amount.
function Logic.mailSent(db, itemID, name, n)
    local list = db.mailFor and db.mailFor[itemID]
    for _, r in ipairs(list or {}) do
        if sameName(r.name, name) and r.once then
            if r.amount and n < r.amount then
                r.amount = r.amount - n
            else
                Logic.removeMailRecipient(db, itemID, r.name)
            end
            return
        end
    end
end

-- What the Mail view and Send panel work from: every item queued for Mail, one group per recipient in the order
-- they first appear, each entry with how many that person gets now and what is short. rows are one per item
-- ({ itemID, count, ... }); freeOf(row) is what can be mailed of it. Items with nobody picked share a group of
-- their own (name nil), as Mail on them still has to ask.
-- postTo: the auction character, when it is not this one; what is queued for Auction is mailed there to be posted
function Logic.mailGroups(db, rows, freeOf, postTo)
    local groups, byName = {}, {}
    local function group(name, forPost)
        local key = name and ((forPost and "post:" or "") .. SignedSealedDelivered.API.NameKey(name)) or false
        if not byName[key] then
            byName[key] = { name = name, items = {}, count = 0, forPost = forPost or nil }
            groups[#groups + 1] = byName[key]
        end
        return byName[key]
    end
    if postTo and postTo ~= "" then
        for _, row in ipairs(rows) do
            local amt = db.queueAmt and db.queueAmt[row.itemID] and db.queueAmt[row.itemID].auction
            if not row.bound and (Logic.queueOf(db, row.itemID) == "auction" or amt) then
                local give = freeOf(row)
                if amt and amt.n then
                    give = math.min(give, amt.n)
                end
                if give > 0 then
                    local g = group(postTo, true)
                    g.items[#g.items + 1] = { row = row, give = give, short = 0 }
                    g.count = g.count + give
                end
            end
        end
    end
    for _, row in ipairs(rows) do
        if Logic.queueOf(db, row.itemID) == "mail" then
            local list = Logic.mailRecipients(db, row.itemID)
            if #list == 0 then
                local g = group(nil)
                g.items[#g.items + 1] = { row = row, give = freeOf(row), short = 0 }
            else
                for _, share in ipairs(Logic.mailShares(list, freeOf(row))) do
                    local g = group(share.name)
                    g.items[#g.items + 1] = { row = row, give = share.give, short = share.short }
                    g.count = g.count + share.give
                end
            end
        end
    end
    return groups
end

-- The Inbox's groups, in the order they show. A game mail's sender is a title with spaces (Customer Support, The
-- Postmaster); a player's name never has one.
Logic.INBOX_KINDS = {
    { "sold", "Auctions sold" },
    { "expired", "Auctions expired" },
    { "cancelled", "Auctions cancelled" },
    { "won", "Auctions won" },
    { "outbid", "Outbid" },
    { "players", "From players" },
    { "cod", "COD" },
    { "game", "From the game" },
}

local function attachmentsLeft(mail)
    local n = 0
    for _, a in pairs(mail.attachments or {}) do
        if not a.takenAt then
            n = n + 1
        end
    end
    return n
end
Logic.attachmentsLeft = attachmentsLeft

-- The mail library types each mail; its own-character mail sits under From players, as the Inbox groups by who can
-- answer it.
function Logic.inboxKind(mail)
    if mail.auction and mail.auction.kind then
        return mail.auction.kind
    end
    if mail.kind == "cod" or mail.kind == "game" then
        return mail.kind
    end
    return "players"
end

-- The library kinds Open All (filter nil) or Take Matching takes; nil for a filter it cannot take, as COD is paid.
local AUCTION_KINDS = { sold = true, expired = true, cancelled = true, won = true, outbid = true }
function Logic.collectKinds(filter)
    if filter == nil then
        return { "auction", "own", "player", "game" }
    end
    if AUCTION_KINDS[filter] then
        return { "auction:" .. filter }
    end
    if filter == "players" then
        return { "player", "own" }
    end
    if filter == "game" then
        return { "game" }
    end
end

function Logic.inboxSummary(mails, now)
    local soon, money = 0, 0
    for _, m in ipairs(mails) do
        if m.expiresAt and m.expiresAt - now < 3 * 86400 then
            soon = soon + 1
        end
        money = money + (m.moneyLeftCopper or m.moneyCopper or 0)
    end
    return #mails, soon, money
end

-- An item queued once for act leaves the queue; every visit stays.
function Logic.clearOnce(db, itemID, act)
    local cur, always = Logic.queueOf(db, itemID)
    if cur == act and not always then
        Logic.setQueue(db, itemID, nil)
    end
    if db.override and db.override[itemID] == act then
        db.override[itemID] = nil
    end
end

-- Mail and bank entries that are done once leave the queue; every-visit entries stay.
function Logic.doneOnce(db, itemID, act)
    Logic.clearOnce(db, itemID, act)
    local amt = db.queueAmt and db.queueAmt[itemID]
    if amt then
        amt[act] = nil
        if next(amt) == nil then
            db.queueAmt[itemID] = nil
        end
    end
end

-- Part of an item queued by amount: queueAmt[itemID][act] = { n = count, at = { [slot key] = true } }, where
-- "keep" holds stacks back from the whole-item queue. The game keeps no lasting id for a stack and a sort
-- moves them, so the amount is what counts; at only says which stacks to mark first.
local AMT_ORDER = { "auction", "vendor", "mail", "bank", "keep" }

function Logic.slotKey(e)
    return (e.bag or 0) * 1000 + (e.slot or 0)
end

-- For each stack of one item, in order: { act, always, amount } (amount: queued by amount, not whole).
function Logic.stackActs(db, itemID, stacks, e)
    local left = {}
    for k, a in pairs(db.queueAmt and db.queueAmt[itemID] or {}) do
        left[k] = a
    end
    local whole, always = Logic.queueOf(db, itemID, e)
    local out, used = {}, {}
    local function take(i, k)
        local n = stacks[i].count or 1
        local a = left[k]
        out[i] = { act = k ~= "keep" and k or nil, amount = true }
        left[k] = { n = a.n - n, at = a.at }
    end
    for i, st in ipairs(stacks) do
        for _, k in ipairs(AMT_ORDER) do
            local a = left[k]
            if a and a.at[Logic.slotKey(st)] and a.n >= (st.count or 1) then
                take(i, k)
                break
            end
        end
    end
    for i, st in ipairs(stacks) do
        if not out[i] then
            for _, k in ipairs(AMT_ORDER) do
                local a = left[k]
                if a and a.n >= (st.count or 1) then
                    take(i, k)
                    break
                end
            end
        end
        out[i] = out[i] or { act = whole, always = always }
    end
    return out
end

-- A stack row's button: that stack goes to act, or back out of it when it already goes there.
function Logic.toggleStack(db, itemID, stacks, i, act, e)
    local cur = Logic.stackActs(db, itemID, stacks, e)[i]
    local st = stacks[i]
    local n, key = st.count or 1, Logic.slotKey(st)
    local amt = db.queueAmt[itemID] or {}
    db.queueAmt[itemID] = amt
    local function add(k, d)
        local a = amt[k] or { n = 0, at = {} }
        a.n = a.n + d
        a.at[key] = d > 0 or nil
        amt[k] = a.n > 0 and a or nil
    end
    if cur.amount then
        add(cur.act or "keep", -n)
    end
    local want = cur.act ~= act and act or nil
    local whole = Logic.queueOf(db, itemID, e)
    if want == nil then
        if whole then
            add("keep", n)
        end
    elseif want ~= whole then
        add(want, n)
    end
    if next(amt) == nil then
        db.queueAmt[itemID] = nil
    end
end

-- What one stack queued by amount took from that amount once it is done.
function Logic.spendAmt(db, e, act)
    local amt = db.queueAmt and db.queueAmt[e.itemID]
    local a = amt and amt[act]
    if not a then
        return
    end
    a.n = a.n - (e.count or 1)
    a.at[Logic.slotKey(e)] = nil
    if a.n <= 0 then
        amt[act] = nil
    end
    if next(amt) == nil then
        db.queueAmt[e.itemID] = nil
    end
end

-- Every stack's queue, by entry, for a flat list of bag entries.
function Logic.stackActMap(entries, db)
    local groups, order = {}, {}
    for _, e in ipairs(entries) do
        local g = groups[e.itemID]
        if not g then
            g = {}
            groups[e.itemID] = g
            order[#order + 1] = e.itemID
        end
        g[#g + 1] = e
    end
    local map = {}
    for _, id in ipairs(order) do
        local g = groups[id]
        for i, info in ipairs(Logic.stackActs(db, id, g, g[1])) do
            map[g[i]] = info
        end
    end
    return map
end

function Logic.queuedFor(entries, db, act)
    local out = {}
    local map = Logic.stackActMap(entries, db)
    for _, e in ipairs(entries) do
        if map[e].act == act and (act == "bank" or not db.ignore[e.itemID] or Logic.overridden(db, e.itemID, act)) then
            out[#out + 1] = e
        end
    end
    return out
end

-- The items the gamer queued for the Auction event. "once" leaves the queue after one mail or post; "always" stays.
function Logic.auctionItems(entries, db)
    local out, totals = {}, {}
    for _, e in ipairs(entries) do
        totals[e.itemID] = (totals[e.itemID] or 0) + e.count
    end
    local map = Logic.stackActMap(entries, db)
    for _, e in ipairs(entries) do
        local info = map[e]
        local keep = info.always and Logic.partProtect(db, e.itemID, "auction")
        local held = keep and totals[e.itemID] <= keep
        if not e.bound and info.act == "auction" and (info.amount or not held) then
            out[#out + 1] = e
        end
    end
    return out
end

-- Queued auction gear worth repairing: profitEa already takes the repair off, so above zero it still beats the vendor.
-- Spending gold on a repair is only trusted on a recent price; the rest comes back as stale to ask for a scan.
function Logic.toRepair(entries, db, opts, ageOf)
    local fresh, stale = {}, {}
    local limit = (opts.repairFreshMins or 15) * 60
    for _, e in ipairs(Logic.auctionItems(entries, db)) do
        if e.damaged and (e.repair or 0) > 0 and e.vendorUnit and Logic.profitEa(e, opts) > 0 then
            local age = ageOf(e)
            if age and age <= limit then
                fresh[#fresh + 1] = e
            else
                stale[#stale + 1] = e
            end
        end
    end
    return fresh, stale
end

function Logic.batches(list, size)
    local out = {}
    for i, v in ipairs(list) do
        local b = math.ceil(i / size)
        out[b] = out[b] or {}
        out[b][#out[b] + 1] = v
    end
    return out
end

Logic.COIN_COPPER = { copper = 1, silver = 100, gold = 10000 }

function Logic.listingPrice(ahUnit, opts)
    if not ahUnit or ahUnit <= 0 then
        return nil
    end
    local price = ahUnit
    if opts.postRule == "undercut" then
        local n = opts.postUndercutNum or 1
        if opts.postUndercutUnit == "percent" then
            price = math.floor(ahUnit * (100 - n) / 100)
        else
            price = ahUnit - n * (Logic.COIN_COPPER[opts.postUndercutUnit] or 1)
        end
    end
    return math.max(1, price)
end

-- which is "mail" or "auction": each history has its own keep-time setting
function Logic.pruneLog(list, now, opts, which)
    if opts[which .. "HistForever"] ~= false then
        return list
    end
    local limit = (opts[which .. "HistNum"] or 90) * (UNIT_SECONDS[opts[which .. "HistUnit"]] or 86400)
    local kept = {}
    for _, r in ipairs(list) do
        if now - r.t <= limit then
            kept[#kept + 1] = r
        end
    end
    return kept
end

function Logic.median(v)
    table.sort(v)
    local n = #v
    if n == 0 then
        return nil
    end
    if n % 2 == 1 then
        return v[(n + 1) / 2]
    end
    return math.floor((v[n / 2] + v[n / 2 + 1]) / 2)
end

-- one row per item: posted, sold and expired counts and the low, median and high gold per item.
-- vendorFor(name) is the vendor price per item or nil; mode "gain" subtracts it from what was received.
function Logic.auctionStats(log, vendorFor, mode)
    local by, order = {}, {}
    for _, r in ipairs(log) do
        local s = by[r.name]
        if not s then
            s = { name = r.name, posted = 0, sold = 0, expired = 0, values = {} }
            by[r.name] = s
            order[#order + 1] = s
        end
        s.itemID = s.itemID or r.itemID
        if r.kind == "posted" then
            s.posted = s.posted + 1
        elseif r.kind == "expired" then
            s.expired = s.expired + 1
        elseif r.kind == "sold" then
            s.sold = s.sold + 1
            local each = (r.received or 0) / math.max(1, r.count or 1)
            if mode == "gain" then
                local v = vendorFor and vendorFor(r.name, r.itemID)
                each = v and (each - v) or nil
            end
            if each then
                s.values[#s.values + 1] = math.floor(each)
            end
        end
    end
    for _, s in ipairs(order) do
        local v = s.values
        s.low, s.high, s.median = nil, nil, Logic.median(v)
        for _, x in ipairs(v) do
            if not s.low or x < s.low then
                s.low = x
            end
            if not s.high or x > s.high then
                s.high = x
            end
        end
    end
    table.sort(order, function(a, b)
        local at, bt = a.posted + a.sold + a.expired, b.posted + b.sold + b.expired
        if at ~= bt then
            return at > bt
        end
        return a.name < b.name
    end)
    return order, by
end

function Logic.explain(e, db, ageSecs)
    local o, lines = db.opts, {}
    local rec = Logic.recommend(e, db, ageSecs)
    local byRecord = rec == "vendor" and Logic.recommend(e, db, ageSecs, true) == "auction"
    if rec == "" then
        lines[1] = "Soulbound items cannot be sold on the AH."
    elseif rec == "scan" then
        lines[1] = (e.ahUnit and e.ahUnit > 0) and "The AH price is old. Scan the AH to refresh it."
            or "No auction house price for this item yet. Scan the AH to get one."
    else
        local p = Logic.profitEa(e, o)
        local cut = o.cutOn and " after the 5% cut" or ""
        if byRecord then
            lines[1] =
                "Vendor is the safer choice. This item has not sold often enough at the auction house to beat the vendor."
        elseif rec == "vendor" then
            lines[1] = ("Vendor is better. The AH pays %s more each%s, which is under your limit."):format(
                Logic.plainMoney(math.max(0, math.floor(p))),
                cut
            )
            local need = Logic.needPct(e, o)
            if need then
                lines[2] = ("It would have to sell %d%% of the time to beat the vendor."):format(need)
            end
        elseif e.vendorUnit == 0 then
            lines[1] = ("The vendor will not buy this. The AH pays %s each."):format(
                Logic.plainMoney(math.floor(Logic.netAH(Logic.unitPrice(e), o)))
            )
        else
            lines[1] = ("Auction is better. The AH pays %s more each than the vendor%s."):format(
                Logic.plainMoney(math.floor(p)),
                cut
            )
        end
    end
    return lines
end
