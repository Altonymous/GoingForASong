local _, ns = ...
local Win = ns.BagWin
local Logic, BagLogic = ns.Logic, ns.BagLogic

function Win.qualityHex(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if c and c.hex then
        return c.hex
    end
    if c and c.r then
        return ("|cff%02x%02x%02x"):format(c.r * 255, c.g * 255, c.b * 255)
    end
    return "|cffffffff"
end

function Win.signed(n)
    if n >= 0 then
        return "|cff78d088+|r" .. Logic.money(n)
    end
    return Logic.loss(n)
end

local NONE = "|cff8898a8-|r"

local CELLS = {}

function CELLS.count(e, count)
    local stacks = e.stacks and #e.stacks or 1
    return count > 1 and tostring(count) or "", stacks > 1 and (stacks .. " stacks") or ""
end

function CELLS.tags(e)
    local t = Logic.tags(Win.db(), e)
    return t[1] and ("|cffc8c0a8" .. t[1] .. "|r") or "", t[2] and table.concat(t, ", ", 2) or ""
end

function CELLS.ilvl(e)
    return tostring(BagLogic.gearLevel(e) or ""), ""
end

function CELLS.req(e)
    return (e.reqLevel or 0) > 1 and tostring(e.reqLevel) or "", ""
end

function CELLS.vendor(e, count)
    local repair = e.damaged and e.repair and not e.bound and ("|cffff9933repair|r " .. Logic.money(e.repair)) or nil
    if not e.vendorUnit or e.vendorUnit == 0 then
        return NONE, repair or ""
    end
    return Logic.money(e.vendorUnit * count),
        repair or (count > 1 and e.vendorUnit >= 1 and (Logic.money(e.vendorUnit) .. " ea")) or ""
end

local function staleNote(e, unit, o)
    if not unit then
        return "|cff8898a8no recent price|r"
    end
    local age = not e.liveUnit and ns.ahAge and ns.ahAge(e)
    return (o.staleOn and age and age > Logic.staleSeconds(o)) and "|cff8898a8no recent price|r"
end

function CELLS.ah(e, count)
    if e.bound then
        return NONE, ""
    end
    local unit = Logic.unitPrice(e)
    local old = staleNote(e, unit, Win.db().opts)
    if not unit then
        return NONE, old
    end
    return Logic.money(unit * count), old or count > 1 and unit >= 1 and (Logic.money(unit) .. " ea") or ""
end

function CELLS.profit(e, count)
    local p = (not e.bound and e.vendorUnit) and Logic.profitEa(e, Win.db().opts)
    if not p then
        return NONE, ""
    end
    return Win.signed(p * count), count > 1 and math.abs(p) >= 1 and (Win.signed(p) .. " ea") or ""
end

function Win.cell(e, key)
    local fill = CELLS[key]
    if not fill then
        return "", ""
    end
    return fill(e, e.count or 1)
end
