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
