local _, ns = ...
local Skin = ns.Skin

local PlaceList = {}
ns.PlaceList = PlaceList

local HEAD_H = 26

function PlaceList.new(pane, area, cols, right, left)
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
    t.empty = Skin.fs(list, 13, "dim", "CENTER")
    t.empty:SetPoint("TOPLEFT", list, "TOPLEFT", 20, -30)
    t.empty:SetPoint("TOPRIGHT", list, "TOPRIGHT", -20, -30)
    t.empty:SetText("Nothing here.")
    t.empty:Hide()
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
