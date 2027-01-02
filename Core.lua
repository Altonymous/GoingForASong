local _, ns = ...
local Logic = ns.Logic

ns.entries = {}
ns.merchantOpen = false
ns.ahOpen = false
ns.sessionStart = time()
ns.session = tostring(time()) .. "-" .. tostring(math.random(1000, 9999))
ns.stat = { scans = 0, sold = 0 }

local PROFILE_KEYS = {
    opts = true,
    auto = true,
    queue = true,
    queueAmt = true,
    keep = true,
    sold = true,
    bought = true,
    bags = true,
    bank = true,
    guild = true,
    noGray = true,
    override = true,
    parked = true,
    mailFor = true,
    professions = true,
    makeRoomIgnore = true,
    activity = true,
}
local RULE_KEYS = { mailLog = true, auctionSeen = true, known = true, lastScan = true }

function ns.rulesetName()
    return SignedSealedDelivered.API.GetRuleset()
end

function ns.ruleKey()
    return ns.rulesetName() .. " " .. (UnitFactionGroup and UnitFactionGroup("player") or "")
end

local function rules()
    local key = ns.ruleKey()
    local r = SaibaSelloutDB.rulesets[key]
    if not r then
        local legacyKey = "Unknown " .. (UnitFactionGroup and UnitFactionGroup("player") or "")
        if legacyKey ~= key and SaibaSelloutDB.rulesets[legacyKey] then
            r = SaibaSelloutDB.rulesets[legacyKey]
            SaibaSelloutDB.rulesets[legacyKey] = nil
        else
            r = Logic.fillRule({})
        end
        SaibaSelloutDB.rulesets[key] = r
    end
    return r
end

local function profile()
    local name = ns.me or UnitName("player") or "Unknown"
    local p = SaibaSelloutDB.profiles[name]
    if not p then
        p = Logic.fillProfile({})
        SaibaSelloutDB.profiles[name] = p
    end
    return p
end

local view = setmetatable({}, {
    __index = function(_, k)
        if k == "ignore" then
            return ns.protectView
        end
        if k == "charKey" then
            return SignedSealedDelivered.API.GetCharacterKey()
        end
        if k == "charName" then
            return ns.me or UnitName("player") or "Unknown"
        end
        if PROFILE_KEYS[k] then
            return profile()[k]
        end
        if RULE_KEYS[k] then
            return rules()[k]
        end
        return SaibaSelloutDB[k]
    end,
    __newindex = function(_, k, v)
        if PROFILE_KEYS[k] then
            profile()[k] = v
        elseif RULE_KEYS[k] then
            rules()[k] = v
        else
            SaibaSelloutDB[k] = v
        end
    end,
})

local function db()
    return view
end
ns.db = db
ns.protectView = Logic.protectView(view)

local function keyForName(name)
    if name == ns.me then
        return SignedSealedDelivered.API.GetCharacterKey()
    end
    local sapi = _G.Syndicator and _G.Syndicator.API
    local all = sapi and sapi.GetAllCharacters and sapi.GetAllCharacters() or {}
    local found
    for _, key in ipairs(all) do
        if key:match("^[^%s%-]+") == name then
            if found then
                return nil
            end
            found = key
        end
    end
    return found
end

local ALERT_SECS, lastSound = 4, -10
function ns.alert(msg)
    if UIErrorsFrame then
        UIErrorsFrame:AddMessage(msg, 1, 0.1, 0.1, 1, ALERT_SECS)
    end
    local kit = SOUNDKIT and SOUNDKIT.IG_QUEST_FAILED
    if kit and PlaySound and GetTime() - lastSound > 1 then
        lastSound = GetTime()
        PlaySound(kit)
    end
end

function ns.notice(msg)
    if UIErrorsFrame then
        UIErrorsFrame:AddMessage(msg, 1, 0.82, 0, 1, ALERT_SECS)
    end
end

local function splitOldProfile(old)
    local p = {}
    for _, k in ipairs({ "opts", "auto", "collapsed", "lastTab", "clickVer" }) do
        p[k] = old[k]
        old[k] = nil
    end
    p.ignore = {}
    old.ignoreAll = old.ignoreAll or {}
    for id, v in pairs(old.ignore or {}) do
        old.ignoreAll[id] = v
    end
    old.ignore = nil
    old.profiles[ns.me] = Logic.fillProfile(p)
end

local function runOnceSteps(old)
    if not old.protectRecords then
        Logic.migrateProtect(old, keyForName)
        old.protectRecords = true
    end
    local me = profile()
    if not me.charKey then
        Logic.claimKey(old, ns.me, SignedSealedDelivered.API.GetCharacterKey())
    end
    if not old.rulesetWords then
        Logic.renameRulesets(old.rulesets)
        old.rulesetWords = true
    end
    if not old.friendKeys then
        old.friendProfessions = Logic.rekeyFriends(old.friendProfessions or {})
        old.friendKeys = true
    end
end

local function moveToRules(old)
    local mine, shared = profile(), rules()
    if old.sold then
        if #mine.sold == 0 then
            mine.sold = old.sold
        end
        old.sold = nil
    end
    for k in pairs(RULE_KEYS) do
        if old[k] then
            if k ~= "lastScan" and next(shared[k]) == nil then
                shared[k] = old[k]
            end
            old[k] = nil
        end
    end
end

local PLACE_AREAS = { ["gfas:vendor"] = true, ["gfas:inbox"] = true, ["gfas:mail"] = true }

local function dropOldFields()
    for _, r in pairs(SaibaSelloutDB.rulesets or {}) do
        r.priceHist, r.priceEach, r.auctionLog, r.ownedLogs = nil, nil, nil, nil
        if SaibaSelloutDB.mailImported then
            r.mailLog = nil
        end
    end
    for _, p in pairs(SaibaSelloutDB.profiles or {}) do
        if p.opts then
            p.opts.newDesign, p.opts.mailOffer = nil, nil
        end
        local b = p.bags
        if b then
            if PLACE_AREAS[b.area or ""] then
                b.area = nil
            end
            b.areaBefore = nil
        end
    end
end

local function migrate()
    local old = Logic.fillAccount(SaibaSelloutDB or {})
    SaibaSelloutDB = old
    if old.opts then
        splitOldProfile(old)
    end
    runOnceSteps(old)
    Logic.fillProfile(profile())
    Logic.fillRule(rules())
    moveToRules(old)
    old.priceHist, old.auctionLog = nil, nil
    dropOldFields()
end
ns.migrate = migrate

function ns.marketPrice(link, itemID)
    local l = ns.listings and ns.listings(link or itemID)
    if l and l.lowest then
        return l.lowest, l.source, l.at
    end
end

local function ahUnitPrice(link, itemID)
    return (ns.marketPrice(link, itemID))
end
ns.ahUnitPrice = ahUnitPrice

function ns.ahAge(e)
    local _, _, t = ns.marketPrice(e.link, e.itemID)
    return t and math.max(0, time() - t) or nil
end

local function songbook()
    return _G.Songbook and _G.Songbook.API
end

ns.songbook = songbook

function ns.gearSets()
    local E = _G.C_EquipmentSet
    if not (E and E.GetEquipmentSetIDs and E.GetEquipmentSetInfo and E.GetItemIDs) then
        return {}
    end
    local out = {}
    for _, id in ipairs(E.GetEquipmentSetIDs() or {}) do
        local name, icon = E.GetEquipmentSetInfo(id)
        local items = {}
        for _, itemID in pairs(E.GetItemIDs(id) or {}) do
            if type(itemID) == "number" and itemID > 0 then
                items[itemID] = true
            end
        end
        if name then
            out[#out + 1] = { id = id, name = name, icon = icon, items = items }
        end
    end
    table.sort(out, function(a, b)
        return a.name < b.name
    end)
    return out
end

function ns.allCategories()
    local api = songbook()
    if not api then
        return {}
    end
    local ok, cats = pcall(api.GetCategories)
    return ok and cats or {}
end

function ns.categoryOf(item, bag, slot)
    local api = songbook()
    if not (api and item) then
        return nil
    end
    local ok, key, name = pcall(api.GetItemCategory, item, bag, slot)
    if ok then
        return key, name
    end
end

function ns.classifyRecord(r)
    return (ns.categoryOf(r.link or r.itemID))
end

ns.classifyForSold = ns.classifyRecord

function ns.stackedRow(e)
    local row = setmetatable({ count = 0, stacks = {} }, { __index = e })
    for _, o in ipairs(ns.entries) do
        if o.itemID == e.itemID then
            row.count = row.count + o.count
            row.stacks[#row.stacks + 1] = o
        end
    end
    return row
end

function ns.refresh()
    ns.lastRescan = time()
    ns.scan()
    Logic.dropLosers(db(), ns.entries or {}, db().opts)
    ns.updateBags()
end

function ns.coinTexture(n)
    local get = C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString or _G.GetCoinTextureString
    return get and get(n)
end
