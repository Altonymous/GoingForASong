local _, ns = ...
local Win, Api = ns.BagWin, ns.BagApi
local Skin = ns.Skin

local MIN_W, MIN_H, MAX_W, MAX_H = 640, 360, 1800, 1200
local TOP_H, FOOT_H = ns.BagShared.TOP_H, ns.BagShared.FOOT_H
local EMPTY_HEAD, EMPTY_LINE = "Nothing to show", "Nothing in this view matches. Pick All Items or clear the search."
local EMPTY_W = 360

local function dragStart(bags, f, button)
    if Win.state(bags).locked or bags.hosted then
        return
    end
    local act = bags.hasActs and ns.activity
    if act and not act.invDragStart(button) then
        return
    end
    if not act and button == "RightButton" then
        return
    end
    f:StartMoving()
    bags.moving = true
end

local function titleBar(bags, f)
    local top = Skin.titleBar(f, TOP_H)
    top:SetScript("OnDragStart", function(_, button)
        dragStart(bags, f, button)
    end)
    top:SetScript("OnDragStop", function()
        if not bags.moving then
            return
        end
        bags.moving = nil
        f:StopMovingOrSizing()
        Win.savePlace(bags, f)
        if bags.hasActs and ns.activity then
            ns.activity.invDragStop()
        end
    end)
    local line = Skin.tex(top, "BORDER", "border")
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetHeight(1)
    bags.titleTop, bags.titleLine = top, line
    bags.titleText = Skin.fs(top, 20, "text", "LEFT")
    bags.titleText:SetPoint("LEFT", top, "LEFT", 10, 0)
    if bags.isGuild then
        bags.freeText = Skin.fs(top, 16, "dim", "LEFT")
        bags.freeText:SetPoint("LEFT", bags.titleText, "RIGHT", 10, 0)
    end
    return top
end

local function closeButton(f, top)
    local close = Skin.closeButton(top, function()
        f:Hide()
    end)
    close:SetPoint("RIGHT", top, "RIGHT", close.eui and -8 or -12, 0)
    return close
end

local function itemList(bags, main, head)
    local list = CreateFrame("Frame", nil, main)
    list:SetPoint("TOPLEFT", head, "BOTTOMLEFT")
    list:SetPoint("BOTTOMRIGHT", main, "BOTTOMRIGHT")
    list:EnableMouseWheel(true)
    list:SetScript("OnMouseWheel", function(_, delta)
        bags.scroll(-delta)
    end)
    bags.list = list
    bags.empty = Skin.emptyState(list, EMPTY_HEAD, EMPTY_LINE)
    bags.empty:ClearAllPoints()
    bags.empty:SetPoint("CENTER")
    bags.empty:SetWidth(EMPTY_W)
    list:SetScript("OnSizeChanged", function(_, w)
        bags.empty:SetWidth(math.min(EMPTY_W, math.max(1, (w or EMPTY_W) - 24)))
    end)
    bags.empty.head:SetJustifyH("CENTER")
    bags.empty.line:SetJustifyH("CENTER")
end

local function sizer(bags, f)
    local grip = Skin.sizeGrip(f)
    bags.sizer = grip
    grip:SetScript("OnMouseDown", function()
        if not Win.state(bags).locked then
            f:StartSizing("BOTTOMRIGHT")
        end
    end)
    grip:SetScript("OnMouseUp", function()
        f:StopMovingOrSizing()
        Win.state(bags).size = { w = f:GetWidth(), h = f:GetHeight() }
        Win.savePlace(bags, f)
        bags.update()
    end)
    grip:SetScript("OnDoubleClick", function()
        Win.state(bags).size = nil
        Win.place(bags, f)
        bags.update()
    end)
end

local function onHide(bags)
    bags.viewing = nil
    if bags.protectBox then
        bags.protectBox:Hide()
    end
    if bags.isGuild then
        if ns.guildClosedByWindow then
            ns.guildClosedByWindow()
        end
        return
    end
    if bags.isBank then
        if ns.bankClosedByWindow then
            ns.bankClosedByWindow()
        end
        return
    end
    if ns.updateDrop then
        ns.updateDrop()
    end
    if ns.endSplits then
        ns.endSplits()
    end
end

local function frameScripts(bags, f)
    f:SetScript("OnSizeChanged", function()
        if bags.resizePending then
            return
        end
        bags.resizePending = true
        C_Timer.After(0.05, function()
            bags.resizePending = nil
            bags.update()
        end)
    end)
    f:SetScript("OnShow", function()
        bags.update()
        if bags.hasActs and ns.activity then
            ns.activity.sync()
        end
        if not bags.isBank and ns.updateDrop then
            ns.updateDrop()
        end
    end)
    f:SetScript("OnHide", function()
        onHide(bags)
    end)
    f:SetScript("OnMouseWheel", function(_, delta)
        bags.scroll(-delta)
    end)
end

function Api.build(bags)
    if bags.frame then
        return
    end
    Skin.detect()
    local name = bags.isGuild and "GoingForASongGuildBank" or bags.isBank and "GoingForASongBank" or "GoingForASongBags"
    local f = CreateFrame("Frame", name, UIParent)
    bags.frame = f
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    Skin.window(f, MIN_W, MIN_H, MAX_W, MAX_H)
    if UISpecialFrames then
        tinsert(UISpecialFrames, name)
    end
    f:Hide()
    local top = titleBar(bags, f)
    local close = closeButton(f, top)
    bags.closeButton = close
    Win.searchBox(bags, top, close)
    local side = Win.sidePanel(bags, f)
    local main = CreateFrame("Frame", nil, f)
    bags.main = main
    main:SetPoint("TOPLEFT", side, "TOPRIGHT", 0, 0)
    main:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, FOOT_H + 1)
    itemList(bags, main, Win.columnHead(bags, main))
    Win.footBar(bags, f)
    sizer(bags, f)
    frameScripts(bags, f)
    Win.frameEvents(bags, f)
    Win.place(bags, f)
end
