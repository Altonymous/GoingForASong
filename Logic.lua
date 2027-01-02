local _, ns = ...
ns = ns or {}
local Logic = {}
ns.Logic = Logic

Logic.AH_CUT = 0.05

Logic.DEPOSIT_RATE = 0.2

function Logic.accountDefaults()
    return { chars = {}, profiles = {}, protect = {}, rulesets = {}, friendProfessions = {} }
end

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

local function optionDefaults()
    return {
        grayOn = true,
        autoOnOpen = true,
        vendorRefillOnOpen = false,
        vendorRefillLimit = 10,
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
        mailAutoSend = false,
        hideGameAuction = true,
        hideGameVendor = true,
        postRule = "undercut",
        postUndercutNum = 1,
        postUndercutUnit = "copper",
        postHours = 8,
        ahClick = "follow",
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
    }
end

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
        opts = optionDefaults(),
    }
end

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

local function migrateOpts(o)
    o.clickLeft, o.clickRight, o.clickMiddle = nil, nil, nil
    if o.staleDays and not o.staleNum then
        o.staleNum, o.staleUnit = o.staleDays, "days"
    end
    o.staleDays = nil
    if o.postRule == "same" then
        o.postRule = "lowest"
    elseif o.postRule == "copper" then
        o.postRule = "undercut"
    end
    if o.postRule == "percent" then
        o.postRule, o.postUndercutUnit, o.postUndercutNum = "undercut", "percent", o.postPercent or 5
    end
    o.postPercent = nil
    o.postAsk = nil
    o.auctionMode, o.mailOn, o.postOn = nil, nil, nil
end

local function migrateHistory(o)
    if o.histForever == nil then
        return
    end
    for _, who in ipairs({ "mail", "auction" }) do
        if o[who .. "HistForever"] == nil then
            o[who .. "HistForever"], o[who .. "HistNum"], o[who .. "HistUnit"] = o.histForever, o.histNum, o.histUnit
        end
    end
    o.histForever, o.histNum, o.histUnit = nil, nil, nil
end

local function dropOldQueues(p)
    for id, q in pairs(p.queue or {}) do
        if tostring(q):match("^disenchant") then
            p.queue[id] = nil
        end
    end
    for _, amt in pairs(p.queueAmt or {}) do
        amt.disenchant = nil
    end
    if p.bank then
        p.bank.saved = nil
    end
    if p.guild then
        p.guild.saved = nil
    end
end

function Logic.fillProfile(p)
    local d = Logic.profileDefaults()
    p.opts = p.opts or {}
    migrateOpts(p.opts)
    migrateHistory(p.opts)
    for _, k in ipairs(ADVISOR_OPTS) do
        p.opts[k] = nil
    end
    p.collapsed, p.lastTab = nil, nil
    dropOldQueues(p)
    local o = d.opts
    d.opts = nil
    fillMissing(p, d)
    fillMissing(p.opts, o)
    return p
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
