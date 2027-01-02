local _, ns = ...
local Win, Api = ns.BagWin, ns.BagApi
local Skin = ns.Skin

local W, H = 1020, 600
local MIN_W, MIN_H, MAX_W, MAX_H = 640, 360, 1800, 1200
local TOP_H, FOOT_H = ns.BagShared.TOP_H, ns.BagShared.FOOT_H

function Win.savePlace(bags, f)
    local left, top = f:GetLeft(), f:GetTop()
    if left and top then
        Win.state(bags).pos = { left = left, top = top }
    end
end

function Win.defaultPos(bags, scale)
    local size = Win.state(bags).size
    if not bags.hasActs then
        return { left = 40 / scale, top = (UIParent:GetHeight() - 110) / scale }
    end
    return {
        left = (UIParent:GetWidth() - 40) / scale - (size and size.w or W),
        top = 90 / scale + (size and size.h or H),
    }
end

function Api.savePlace(bags)
    if bags.frame then
        Win.savePlace(bags, bags.frame)
    end
end

function Api.resizeTo(bags, w, h)
    local f = bags.frame
    if not f then
        return
    end
    Win.state(bags).size = { w = w, h = h }
    f:SetSize(w, h)
    Win.savePlace(bags, f)
    bags.update()
end

function Api.moveTo(bags, left, top)
    local f = bags.frame
    if not f then
        return
    end
    Win.state(bags).pos = { left = left, top = top }
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
end

function Win.place(bags, f)
    local s = Win.state(bags)
    local scale = Win.db().opts.bagScale or 1
    f:SetScale(scale)
    f:ClearAllPoints()
    local pos = s.pos or Win.defaultPos(bags, scale)
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.left, pos.top)
    local size = s.size
    f:SetSize(size and size.w or W, size and size.h or H)
end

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
    bags.titleText = Skin.fs(top, 20, "text", "LEFT")
    bags.titleText:SetPoint("LEFT", top, "LEFT", 10, 0)
    bags.freeText = Skin.fs(top, 16, "dim", "LEFT")
    bags.freeText:SetPoint("LEFT", bags.titleText, "RIGHT", 10, 0)
    return top
end

local function closeLook(close, euiClose)
    if not euiClose then
        close:SetSize(24, 24)
        close.label = Skin.fs(close, 22, "dim", "CENTER")
        close.label:SetAllPoints()
        close.label:SetText("\195\151")
        return
    end
    close:SetSize(16, 16)
    close.icon = close:CreateTexture(nil, "OVERLAY")
    close.icon:SetAllPoints()
    close.icon:SetTexture("Interface\\AddOns\\EllesmereUI\\media\\icons\\eui-close.png")
    close.icon:SetAlpha(0.7)
    close:SetScript("OnEnter", function()
        close.icon:SetAlpha(0.9)
    end)
    close:SetScript("OnLeave", function()
        close.icon:SetAlpha(0.7)
    end)
end

local function closeButton(f, top)
    local close = CreateFrame("Button", nil, top)
    close:SetPoint("RIGHT", top, "RIGHT", -12, 0)
    local euiClose = C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded("EllesmereUI")
    closeLook(close, euiClose)
    close:SetScript("OnClick", function()
        f:Hide()
    end)
    return close, euiClose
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
    bags.empty = Skin.fs(list, 13, "dim", "CENTER")
    bags.empty:SetPoint("CENTER")
    bags.empty:SetText("Nothing here.")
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
    local close, euiClose = closeButton(f, top)
    Win.searchBox(bags, top, close, euiClose)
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
