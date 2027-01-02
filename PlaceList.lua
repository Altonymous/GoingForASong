local _, ns = ...
local Skin = ns.Skin

local PlaceList = {}
ns.PlaceList = PlaceList

local HEAD_H = 26

function PlaceList.new(pane, area, cols, right, left, quiet)
    local t = { area = area, cols = cols, offset = 0, right = right, left = left or 0 }
    local f = CreateFrame("Frame", nil, pane)
    f:SetPoint("TOPLEFT", pane, "TOPLEFT", t.left, 0)
    f:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", -(right or 0), 0)
    t.frame = f
    local head = CreateFrame("Frame", nil, f)
    head:SetPoint("TOPLEFT")
    head:SetPoint("TOPRIGHT")
    head:SetHeight(HEAD_H)
    head.bg = Skin.tex(head, "BACKGROUND", "header")
    head.bg:SetAllPoints()
    head.item = Skin.fs(head, 12, "dim", "LEFT")
    head.item:SetPoint("LEFT", head, "LEFT", 10, 0)
    head.item:SetText("Item")
    t.head = head
    local list = CreateFrame("Frame", nil, f)
    list:SetPoint("TOPLEFT", head, "BOTTOMLEFT", 0, 0)
    list:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    list:EnableMouseWheel(true)
    t.list = list
    if not quiet then
        t.empty = Skin.emptyState(list, "Nothing to list", "Nothing matches the filter.")
    end
    function t.scroll(step)
        t.offset = (t.offset or 0) + step
        ns.bags.drawInto(t)
    end
    list:SetScript("OnMouseWheel", function(_, delta)
        t.scroll(-delta)
    end)
    list:SetScript("OnShow", function()
        ns.bags.update()
    end)
    list:SetScript("OnSizeChanged", function()
        if t.data then
            ns.bags.drawInto(t)
        end
    end)
    ns.bags.addTarget(t)
    function t.need()
        return t.left + ns.bags.columnsNeed(t) + (t.right or 0)
    end
    return t
end

function PlaceList.setRight(t, right)
    if t.right == right then
        return
    end
    t.right = right
    t.frame:ClearAllPoints()
    t.frame:SetPoint("TOPLEFT", t.frame:GetParent(), "TOPLEFT", t.left, 0)
    t.frame:SetPoint("BOTTOMRIGHT", t.frame:GetParent(), "BOTTOMRIGHT", -(right or 0), 0)
end

function PlaceList.text(parent, size, role, anchor, y, fit)
    local t = Skin.fs(parent, size, role, "LEFT")
    t:SetPoint("TOPLEFT", anchor, anchor == parent and "TOPLEFT" or "BOTTOMLEFT", anchor == parent and 10 or 0, y)
    if fit then
        t:SetPoint("RIGHT", parent, "RIGHT", -10, 0)
        t:SetWordWrap(fit == "wrap")
    end
    return t
end

function PlaceList.top(pane, height, sums)
    local fs = PlaceList.text
    local top = CreateFrame("Frame", nil, pane)
    top:SetPoint("TOPLEFT", pane, "TOPLEFT", 0, 0)
    top:SetPoint("RIGHT", pane, "RIGHT")
    top:SetHeight(height)
    top.head = fs(top, 16, "accent", top, -10, "shorten")
    top.head.headline = true
    top.line = fs(top, 12, "text", top.head, -6, "wrap")
    top.sums = {}
    local prev = top.line
    for i = 1, sums do
        top.sums[i] = fs(top, 12, "dim", prev, i == 1 and -8 or -3, "shorten")
        prev = top.sums[i]
    end
    return top
end
