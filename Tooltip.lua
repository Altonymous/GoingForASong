local _, ns = ...
local Logic = ns.Logic

local Tooltip = {}
ns.Tooltip = Tooltip

local DAY = 86400
local GREY = "|cff9d9d9d"

local function usable(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end

local function on(opts, key) return not opts or opts[key] ~= false end

-- The game's own coin icons; zero parts are left out.
function Tooltip.coins(n)
    n = math.max(0, math.floor(n))
    if GetMoneyString then return GetMoneyString(n, true) end
    if GetCoinTextureString then return GetCoinTextureString(n) end
    return Logic.plainMoney(n)
end

local function range(r)
    if r.minQuantity == r.maxQuantity then return "x" .. r.minQuantity end
    return "x" .. r.minQuantity .. "-" .. r.maxQuantity
end

local function days(seconds)
    local d = math.floor(seconds / DAY)
    return d == 1 and "1 day old" or (d .. " days old")
end

-- One value per line: { label, value, style } where style is "unknown" (grey value) or "material" (indented, softer).
-- item: { link, itemID, count, vendor }; look: { price(link, itemID) -> unit, seenAt; disenchant(link, itemID) -> results; now; money }
function Tooltip.lines(item, opts, look)
    local out = {}
    local money = look.money or Tooltip.coins
    local count = math.max(1, item.count or 1)
    local function add(label, value, style) out[#out + 1] = { label, value, style } end
    -- the toggle alone decides whether a line shows; an unknown value reads plainly instead of hiding it
    if on(opts, "tipVendor") then
        if (item.vendor or 0) > 0 then
            add("Vendor", money(item.vendor))
            -- where the game's own Sell Price line still shows the stack total, a second total would show twice
            if count > 1 and not item.gameSellPrice then add("Vendor x" .. count, money(item.vendor * count)) end
        else
            add("Vendor", "does not buy it", "unknown")
        end
    end
    if on(opts, "tipAuction") and look.price then
        local unit, at = look.price(item.link, item.itemID)
        if unit and unit > 0 then
            local age = at and look.now and look.now - at
            add("Auction" .. (age and age > DAY and ("  " .. GREY .. days(age) .. "|r") or ""), money(unit))
            if count > 1 then add("Auction x" .. count, money(unit * count)) end
        else
            add("Auction", "no price seen", "unknown")
        end
    end
    local wantValue = on(opts, "tipDisenchant")
    local de = wantValue and look.disenchant and look.disenchant(item.link, item.itemID)
    if de and de.results and #de.results > 0 then
        local value, unpriced = 0, 0
        for _, r in ipairs(de.results) do
            local unit = look.price and look.price(nil, r.materialItemId)
            if unit and unit > 0 then value = value + (r.chancePercent / 100) * r.averageQuantity * unit
            else unpriced = unpriced + 1 end
        end
        if unpriced == #de.results then add("Disenchant", "no material prices seen", "unknown")
        elseif unpriced > 0 then add("Disenchant", GREY .. "at least|r " .. money(value))
        else add("Disenchant", money(value)) end
        if on(opts, "tipMaterials") then
            for _, r in ipairs(de.results) do
                add("   " .. (r.materialName or ("item " .. r.materialItemId)) .. " " .. range(r), r.chancePercent .. "%", "material")
            end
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
    local lines = Tooltip.lines({ link = link, itemID = data.id, count = countOf(tooltip), vendor = type(vendor) == "number" and vendor or 0,
        gameSellPrice = not Tooltip.sellPriceHidden },
        opts, { price = price, disenchant = disenchant, now = time() })
    if #lines == 0 then return end
    -- a gap first, so the block reads as one group under the game's lines
    tooltip:AddLine(" ")
    local label = NORMAL_FONT_COLOR or { r = 1, g = 0.82, b = 0 }
    for _, l in ipairs(lines) do
        local soft = l[3] == "material"
        local grey = l[3] == "unknown"
        tooltip:AddDoubleLine(l[1], l[2], soft and 0.8 or label.r, soft and 0.8 or label.g, soft and 0.8 or label.b,
            grey and 0.62 or 1, grey and 0.62 or 1, grey and 0.62 or 1)
    end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
-- With the Vendor lines on, the game's Sell Price line is skipped, as the Vendor lines carry the same number.
-- A line pre-call that returns true stops the game drawing that line, with no frame touched and no taint.
function Tooltip.skipSellPrice()
    local opts = ns.db and ns.db() and ns.db().opts
    return on(opts, "tipVendor")
end

f:SetScript("OnEvent", function()
    if not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType) then return end
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, Tooltip.onItem)
    Tooltip.hooked = true
    local lineType = Enum.TooltipDataLineType and Enum.TooltipDataLineType.SellPrice
    if lineType and TooltipDataProcessor.AddLinePreCall then
        TooltipDataProcessor.AddLinePreCall(lineType, Tooltip.skipSellPrice)
        Tooltip.sellPriceHidden = true
    end
end)
