local _, ns = ...
local Logic = ns.Logic

local Tooltip = {}
ns.Tooltip = Tooltip

local DAY = 86400
local LABEL = { 0.8, 0.8, 0.8 }
local VALUE = { 1, 1, 1 }

local function usable(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end

local function on(opts, key) return not opts or opts[key] ~= false end

local function priced(unit, count)
    if count > 1 then return Logic.money(unit) .. " each, " .. Logic.money(unit * count) .. " for " .. count end
    return Logic.money(unit)
end

local function range(r)
    if r.minQuantity == r.maxQuantity then return "x" .. r.minQuantity end
    return "x" .. r.minQuantity .. "-" .. r.maxQuantity
end

-- item: { link, itemID, count, vendor }; look: { price(link, itemID) -> unit, seenAt; disenchant(link, itemID) -> results; now }
function Tooltip.lines(item, opts, look)
    local out = {}
    local count = math.max(1, item.count or 1)
    -- the toggle alone decides whether a line shows; an unknown value reads plainly instead of hiding it
    if on(opts, "tipVendor") then
        out[#out + 1] = { "Vendor", (item.vendor or 0) > 0 and priced(item.vendor, count) or "does not buy it" }
    end
    if on(opts, "tipAuction") and look.price then
        local unit, at = look.price(item.link, item.itemID)
        if unit and unit > 0 then
            local age = at and look.now and look.now - at
            local label = age and age > DAY and ("Auction, seen " .. Logic.ago(age)) or "Auction"
            out[#out + 1] = { label, priced(unit, count) }
        else
            out[#out + 1] = { "Auction", "no price seen" }
        end
    end
    local wantValue = on(opts, "tipDisenchant")
    local wantMats = wantValue and on(opts, "tipMaterials")
    local de = wantValue and look.disenchant and look.disenchant(item.link, item.itemID)
    if de and de.results and #de.results > 0 then
        local value, unpriced, mats = 0, 0, {}
        for _, r in ipairs(de.results) do
            local unit = look.price and look.price(nil, r.materialItemId)
            if unit and unit > 0 then
                value = value + (r.chancePercent / 100) * r.averageQuantity * unit
            else
                unpriced = unpriced + 1
            end
            mats[#mats + 1] = { "   " .. (r.materialName or ("item " .. r.materialItemId)) .. " " .. range(r) .. ", " .. r.chancePercent .. "%",
                unit and unit > 0 and (Logic.money(unit) .. " each") or "" }
        end
        do
            local right
            if unpriced == #de.results then right = "no material prices seen"
            elseif unpriced > 0 then right = "at least " .. Logic.money(math.floor(value))
            else right = Logic.money(math.floor(value)) end
            out[#out + 1] = { "Disenchant", right }
        end
        if wantMats then
            for _, m in ipairs(mats) do out[#out + 1] = m end
        end
    end
    return out
end

-- Static per item, so one lookup each; prices are not cached here as their own lookup already is.
local deCache = {}
local function disenchant(link, itemID)
    local api = _G.DustToDust and _G.DustToDust.API
    if not (api and itemID) then return nil end
    local hit = deCache[itemID]
    if hit == nil then
        local ok, got, why = pcall(api.GetResults, link or itemID)
        -- "loading" is asked again next time; every other answer sticks
        if ok and not got and why == "loading" then return nil end
        hit = ok and got or false
        deCache[itemID] = hit
    end
    return hit or nil
end
Tooltip.forget = function() deCache = {} end

local function price(link, itemID)
    if not ns.marketPrice then return nil end
    local unit, _, at = ns.marketPrice(link, itemID)
    return unit, at
end

local function countOf(tooltip)
    local owner = tooltip.GetOwner and tooltip:GetOwner()
    if type(owner) ~= "table" then return 1 end
    local e = type(owner.rec) == "table" and owner.rec.e
    if type(e) == "table" and type(e.count) == "number" then return e.count end
    if type(owner.GetBagID) == "function" and type(owner.GetID) == "function" and C_Container and C_Container.GetContainerItemInfo then
        local ok, bag = pcall(owner.GetBagID, owner)
        local info = ok and type(bag) == "number" and C_Container.GetContainerItemInfo(bag, owner:GetID())
        if type(info) == "table" and usable(info.stackCount) and type(info.stackCount) == "number" then return info.stackCount end
    end
    return 1
end

function Tooltip.onItem(tooltip, data)
    if type(data) ~= "table" or not usable(data.id) or type(data.id) ~= "number" then return end
    if not (tooltip and tooltip.AddDoubleLine) then return end
    local link = usable(data.hyperlink) and type(data.hyperlink) == "string" and data.hyperlink or nil
    local vendor = select(11, C_Item.GetItemInfo(link or data.id))
    local opts = ns.db and ns.db() and ns.db().opts
    local lines = Tooltip.lines({ link = link, itemID = data.id, count = countOf(tooltip), vendor = type(vendor) == "number" and vendor or 0 },
        opts, { price = price, disenchant = disenchant, now = time() })
    for _, l in ipairs(lines) do
        tooltip:AddDoubleLine(l[1], l[2], LABEL[1], LABEL[2], LABEL[3], VALUE[1], VALUE[2], VALUE[3])
    end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, Tooltip.onItem)
        Tooltip.hooked = true
    end
end)
