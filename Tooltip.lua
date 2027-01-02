local _, ns = ...
local Logic = ns.Logic

local Tooltip = {}
ns.Tooltip = Tooltip

local DAY = 86400
local GREY = "|cff9d9d9d"

local function usable(v)
    return v ~= nil and not (issecretvalue and issecretvalue(v))
end

local function on(opts, key)
    return not opts or opts[key] ~= false
end

-- The game's own coin icons; zero parts are left out.
function Tooltip.coins(n)
    n = math.max(0, math.floor(n))
    if GetMoneyString then
        return GetMoneyString(n, true)
    end
    if GetCoinTextureString then
        return GetCoinTextureString(n)
    end
    return Logic.plainMoney(n)
end

local BLANK = "Interface\\AddOns\\GoingForASong\\media\\blank"
local ICON = {
    "Interface\\MoneyFrame\\UI-GoldIcon",
    "Interface\\MoneyFrame\\UI-SilverIcon",
    "Interface\\MoneyFrame\\UI-CopperIcon",
}

-- An invisible texture as wide as n digits: tooltip fonts are proportional, so spaces cannot pad a number.
function Tooltip.gap(digits, digit)
    if digits <= 0 then
        return ""
    end
    return ("|T%s:1:%d|t"):format(BLANK, math.max(1, math.floor(digits * (digit or 7) + 0.5)))
end

-- Right-aligned money in fixed-width fields: every part two digits wide (the first padded, the rest zero-filled),
-- so 9c and 26c take the same room and gold, silver and copper line up down a column.
function Tooltip.column(n, digit)
    n = math.floor(n)
    local sign = n < 0 and "-" or ""
    local parts = { Logic.splitCopper(math.abs(n)) }
    local first = parts[1] > 0 and 1 or (parts[2] > 0 and 2 or 3)
    local out = {}
    for k = first, 3 do
        local text = k == first and tostring(parts[k]) or ("%02d"):format(parts[k])
        local pad = k == first and Tooltip.gap(2 - #text, digit) or ""
        out[#out + 1] = pad .. (k == first and sign or "") .. text .. "|T" .. ICON[k] .. ":0:0:2:0|t"
    end
    return table.concat(out, " ")
end

local function chance(percent, digit)
    local text = tostring(math.floor(percent + 0.5))
    return Tooltip.gap(3 - #text, digit) .. "(" .. text .. "%)"
end

local function range(r)
    if r.minQuantity == r.maxQuantity then
        return "x" .. r.minQuantity
    end
    return "x" .. r.minQuantity .. "-" .. r.maxQuantity
end

local function days(seconds)
    local d = math.floor(seconds / DAY)
    return d == 1 and "1 day old" or (d .. " days old")
end

-- One line per source: { label, value, style } where style holds "unknown" (grey value) and/or "material" (softer label).
-- Prices are each; with item.shift on a stack, the same lines show the stack total and the label gains the count.
-- item: { link, itemID, count, vendor, shift }; look: { price(link, itemID) -> unit, seenAt; disenchant(link, itemID) -> results; now; money; chance }
function Tooltip.lines(item, opts, look)
    local out = {}
    local money = look.money or Tooltip.coins
    local pct = look.chance or function(p)
        return "(" .. math.floor(p + 0.5) .. "%)"
    end
    local count = math.max(1, item.count or 1)
    local times = (item.shift and count > 1) and count or 1
    local suffix = times > 1 and (" x" .. times) or ""
    local function add(label, value, style)
        out[#out + 1] = { label, value, style }
    end
    -- the toggle alone decides whether a line shows; an unknown value reads plainly instead of hiding it
    if on(opts, "tipVendor") then
        if (item.vendor or 0) > 0 then
            add("Vendor" .. suffix, money(item.vendor * times))
        else
            add("Vendor", "does not buy it", "unknown")
        end
    end
    if on(opts, "tipAuction") and look.price then
        local unit, at = look.price(item.link, item.itemID)
        if unit and unit > 0 then
            local age = at and look.now and look.now - at
            add(
                "Auction" .. suffix .. (age and age > DAY and ("  " .. GREY .. days(age) .. "|r") or ""),
                money(unit * times)
            )
        else
            add("Auction", "no price seen", "unknown")
        end
    end
    -- a heading over the materials, each with the price of one: an expected total read as a sum that did not add up
    local de = on(opts, "tipDisenchant")
        and on(opts, "tipMaterials")
        and look.disenchant
        and look.disenchant(item.link, item.itemID)
    if de and de.results and #de.results > 0 then
        add("Disenchant", "")
        for _, r in ipairs(de.results) do
            local unit = look.price and look.price(nil, r.materialItemId)
            local label = "   "
                .. pct(r.chancePercent)
                .. " "
                .. (r.materialName or ("item " .. r.materialItemId))
                .. " "
                .. range(r)
            if unit and unit > 0 then
                add(label, money(unit), "material")
            else
                add(label, "no price seen", "material unknown")
            end
        end
    end
    return out
end

-- Static per item, so one lookup each; prices are not cached here as their own lookup already is.
local deCache = {}
local function disenchant(link, itemID)
    local api = _G.DustToDust and _G.DustToDust.API
    if not (api and itemID) then
        return nil
    end
    local hit = deCache[itemID]
    if hit == nil then
        local ok, got, why = pcall(api.GetResults, link or itemID)
        -- "loading" is asked again next time; every other answer sticks
        if ok and not got and why == "loading" then
            return nil
        end
        hit = ok and got or false
        deCache[itemID] = hit
    end
    return hit or nil
end
Tooltip.forget = function()
    deCache = {}
end

local function price(link, itemID)
    if not ns.marketPrice then
        return nil
    end
    local unit, _, at = ns.marketPrice(link, itemID)
    return unit, at
end

local function countOf(tooltip)
    local owner = tooltip.GetOwner and tooltip:GetOwner()
    if type(owner) ~= "table" then
        return 1
    end
    local e = type(owner.rec) == "table" and owner.rec.e
    if type(e) == "table" and type(e.count) == "number" then
        return e.count
    end
    if
        type(owner.GetBagID) == "function"
        and type(owner.GetID) == "function"
        and C_Container
        and C_Container.GetContainerItemInfo
    then
        local ok, bag = pcall(owner.GetBagID, owner)
        local info = ok and type(bag) == "number" and C_Container.GetContainerItemInfo(bag, owner:GetID())
        if type(info) == "table" and usable(info.stackCount) and type(info.stackCount) == "number" then
            return info.stackCount
        end
    end
    return 1
end

local measure
-- Widest digit in a fontstring's font, cached per font, so a padded field is exactly one digit wide.
local digitCache = {}
function Tooltip.digitWidthOf(fs)
    local font, size, flags
    if fs and fs.GetFont then
        font, size, flags = fs:GetFont()
    end
    if not font and GameTooltipText and GameTooltipText.GetFont then
        font, size, flags = GameTooltipText:GetFont()
    end
    if not font then
        return 7
    end
    local key = font .. ":" .. tostring(size) .. ":" .. tostring(flags)
    if digitCache[key] then
        return digitCache[key]
    end
    if not measure then
        measure = UIParent:CreateFontString(nil, "OVERLAY")
        measure:Hide()
    end
    measure:SetFont(font, size, flags)
    local widest = 0
    for d = 0, 9 do
        measure:SetText(tostring(d))
        widest = math.max(widest, measure:GetStringWidth() or 0)
    end
    if widest <= 0 then
        widest = (size or 12) * 0.6
    end
    digitCache[key] = widest
    return widest
end

local function digitWidth(tooltip)
    local name = tooltip.GetName and tooltip:GetName()
    return Tooltip.digitWidthOf(name and _G[name .. "TextRight2"])
end

function Tooltip.onItem(tooltip, data)
    if type(data) ~= "table" or not usable(data.id) or type(data.id) ~= "number" then
        return
    end
    if not (tooltip and tooltip.AddDoubleLine) then
        return
    end
    local link = usable(data.hyperlink) and type(data.hyperlink) == "string" and data.hyperlink or nil
    local vendor = select(11, C_Item.GetItemInfo(link or data.id))
    local opts = ns.db and ns.db() and ns.db().opts
    local count = countOf(tooltip)
    local digit = digitWidth(tooltip)
    local lines = Tooltip.lines(
        {
            link = link,
            itemID = data.id,
            count = count,
            vendor = type(vendor) == "number" and vendor or 0,
            shift = IsShiftKeyDown and IsShiftKeyDown() or false,
        },
        opts,
        {
            price = price,
            disenchant = disenchant,
            now = time(),
            money = function(n)
                return Tooltip.column(n, digit)
            end,
            chance = function(p)
                return chance(p, digit)
            end,
        }
    )
    if #lines == 0 then
        return
    end
    -- only a stack reacts to Shift, so only then is the tooltip redrawn when Shift changes
    Tooltip.stackTip = count > 1 and tooltip or nil
    -- a gap first, so the block reads as one group under the game's lines
    tooltip:AddLine(" ")
    local label = NORMAL_FONT_COLOR or { r = 1, g = 0.82, b = 0 }
    for _, l in ipairs(lines) do
        local soft = l[3] and l[3]:find("material")
        local grey = l[3] and l[3]:find("unknown")
        tooltip:AddDoubleLine(
            l[1],
            l[2],
            soft and 0.8 or label.r,
            soft and 0.8 or label.g,
            soft and 0.8 or label.b,
            grey and 0.62 or 1,
            grey and 0.62 or 1,
            grey and 0.62 or 1
        )
    end
end

function Tooltip.onModifier(key)
    if type(key) ~= "string" or not key:find("SHIFT") then
        return
    end
    local tip = Tooltip.stackTip
    if not (tip and tip.IsShown and tip:IsShown() and tip.RefreshData) then
        return
    end
    pcall(tip.RefreshData, tip)
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("MODIFIER_STATE_CHANGED")
-- With the Vendor lines on, the game's Sell Price line is skipped, as the Vendor lines carry the same number.
-- A line pre-call that returns true stops the game drawing that line, with no frame touched and no taint.
function Tooltip.skipSellPrice()
    local opts = ns.db and ns.db() and ns.db().opts
    return on(opts, "tipVendor")
end

f:SetScript("OnEvent", function(_, event, key)
    if event == "MODIFIER_STATE_CHANGED" then
        return Tooltip.onModifier(key)
    end
    if not (TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType) then
        return
    end
    TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, Tooltip.onItem)
    Tooltip.hooked = true
    local lineType = Enum.TooltipDataLineType and Enum.TooltipDataLineType.SellPrice
    if lineType and TooltipDataProcessor.AddLinePreCall then
        TooltipDataProcessor.AddLinePreCall(lineType, Tooltip.skipSellPrice)
        Tooltip.sellPriceHidden = true
    end
end)
