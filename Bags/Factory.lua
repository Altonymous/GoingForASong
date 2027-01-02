local _, ns = ...
local Win, Api = ns.BagWin, ns.BagApi
local Logic, BagLogic = ns.Logic, ns.BagLogic

local SMALL_W = 1860

function Api.toggle(bags)
    bags.build()
    local f = bags.frame
    if f:IsShown() then
        f:Hide()
    else
        f:Show()
    end
    if bags.kind == "bags" then
        bags.toggles.count, bags.toggles.lastAt = bags.toggles.count + 1, time()
        bags.toggles.lastResult = f:IsShown() and "shown" or "hidden"
        bags.toggles.lastInCombat = InCombatLockdown() and true or false
    end
end

function Api.applyScale(bags)
    local f = bags.frame
    if not f or bags.hosted then
        return
    end
    local old, new = f:GetScale() or 1, Win.db().opts.bagScale or 1
    if old == new then
        return
    end
    local s = Win.state(bags)
    local pos = s.pos or Win.defaultPos(bags, old)
    s.pos = { left = pos.left * old / new, top = pos.top * old / new }
    Win.place(bags, f)
end

function Api.hostIn(bags, pane)
    local f = bags.frame
    if not f then
        return
    end
    bags.hosted = pane
    f:SetParent(pane)
    f:SetToplevel(false)
    if bags.sizer then
        bags.sizer:Hide()
    end
    f:SetScale(1)
    f:ClearAllPoints()
    f:SetAllPoints(pane)
    if bags.side then
        bags.side:ClearAllPoints()
        bags.side:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -1)
        bags.side:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, ns.BagShared.FOOT_H + 1)
    end
end

function Api.applyLayout(bags)
    local f = bags.frame
    if not (bags.hasActs and f) then
        return
    end
    local s = Win.state(bags)
    if not s.newDesignOpened then
        s.newDesignOpened = true
        local ratio = (UIParent:GetEffectiveScale() or 1) / (f:GetEffectiveScale() or 1)
        if not s.size and UIParent:GetWidth() * ratio < SMALL_W then
            s.size, s.rail = { w = 600, h = 560 }, true
            s.hiddenCols = s.hiddenCols or {}
            for _, key in ipairs({ "tags", "ilvl", "count", "profit" }) do
                s.hiddenCols[key] = true
            end
            Win.place(bags, f)
            bags.compactOpen = true
        end
    end
    if bags.historyBtn then
        bags.historyBtn:Show()
        bags.lockBtn:ClearAllPoints()
        bags.lockBtn:SetPoint("RIGHT", bags.historyBtn, "LEFT", -8, 0)
    end
    bags.update()
end

function Api.setShown(bags, shown)
    bags.build()
    bags.frame:SetShown(shown)
end

local function debugHooks(bags)
    GoingForASongDebug = GoingForASongDebug or {}
    if bags.kind ~= "bags" then
        return
    end
    function GoingForASongDebug.bagToggles()
        return {
            count = bags.toggles.count,
            lastAt = bags.toggles.lastAt,
            lastResult = bags.toggles.lastResult,
            lastInCombat = bags.toggles.lastInCombat,
        }
    end

    function GoingForASongDebug.worthOf(bag, slot)
        if type(bag) ~= "number" or type(slot) ~= "number" then
            return nil
        end
        local e = ns.readSlot(bag, slot)
        if not e then
            return nil
        end
        return BagLogic.worthLines(e, Win.db().opts, ns.ahAge(e), Logic.plainMoney)
    end
end

local function bind(bags, fn)
    return function(...)
        return fn(bags, ...)
    end
end

function ns.bagWindow(bags, kind)
    bags.kind, bags.isBank, bags.isGuild, bags.hasActs = kind, kind == "bank", kind == "guild", kind == "bags"
    if bags.hasActs then
        ns.onProtectedClick = function(r, act)
            if act == "auction" then
                return bags.postProtected(r)
            end
            bags.onAction(r, act, "LeftButton")
        end
    end
    bags.COLS, bags.HIDEABLE, bags.squeeze = Win.columns(bags), Win.hideable(bags), 1
    bags.amtOf = setmetatable({}, { __mode = "k" })
    bags.clickHooked = setmetatable({}, { __mode = "k" })
    bags.extras = setmetatable({}, { __mode = "k" })
    bags.toggles = { count = 0 }
    for name, fn in pairs(Api) do
        bags[name] = bind(bags, fn)
    end
    bags.colHidden, bags.colW = bind(bags, Win.colHidden), bind(bags, Win.colW)
    bags.logCell, bags.itemCell = Win.logCell, Win.cell
    debugHooks(bags)
end
