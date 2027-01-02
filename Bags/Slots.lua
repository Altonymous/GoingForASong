local _, ns = ...
local Win, BagLogic, Skin = ns.BagWin, ns.BagLogic, ns.Skin

local ICON = 16

local function slotTip(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOPLEFT")
    local a = Skin.style.accent
    GameTooltip:AddLine(self.title, a[1], a[2], a[3])
    GameTooltip:AddLine(self.body, 1, 1, 1, true)
    GameTooltip:Show()
end

local function slotCell(bar)
    local c = CreateFrame("Frame", nil, bar)
    c:SetHeight(ICON + 4)
    c:EnableMouse(true)
    c.icon = c:CreateTexture(nil, "ARTWORK")
    c.icon:SetSize(ICON, ICON)
    c.icon:SetPoint("LEFT", 0, 0)
    c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    c.text = Skin.fs(c, 12, "text", "LEFT")
    c.text:SetPoint("LEFT", c.icon, "RIGHT", 4, 0)
    c:SetScript("OnEnter", slotTip)
    c:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    return c
end

function Win.slotBar(bags, foot)
    local bar = CreateFrame("Frame", nil, foot)
    bar:SetHeight(ICON + 4)
    bar:SetPoint("LEFT", foot, "LEFT", 10, 0)
    bar.cells = {}
    bar.note = Skin.fs(bar, 12, "dim", "LEFT")
    bar.note:SetPoint("LEFT", bar, "LEFT", 0, 0)
    bags.slotBar = bar
    return bar
end

function Win.paintSlots(bags, note)
    local bar = bags.slotBar
    if not bar then
        return
    end
    local list = note and {} or BagLogic.slotEntries(bags.freeCounts, bags.free or 0, bags.total or 0, bags.isBank)
    bar.note:SetText(note or "")
    local x = note and (bar.note:GetStringWidth() or 0) or 0
    for i, e in ipairs(list) do
        local c = bar.cells[i] or slotCell(bar)
        bar.cells[i] = c
        c.dumpName, c.title, c.body = "slots:" .. e.key, e.title, e.body
        c.icon:SetTexture(BagLogic.SLOT_ICONS[e.key])
        c.text:SetText(e.text)
        c:SetWidth(ICON + 4 + (c.text:GetStringWidth() or 0))
        c:ClearAllPoints()
        c:SetPoint("LEFT", bar, "LEFT", x, 0)
        c:Show()
        x = x + c:GetWidth() + 10
    end
    for i = #list + 1, #bar.cells do
        bar.cells[i]:Hide()
    end
    bar:SetWidth(math.max(1, x))
end
