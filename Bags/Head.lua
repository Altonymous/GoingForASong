local _, ns = ...
local Win, Api = ns.BagWin, ns.BagApi
local Skin = ns.Skin
local S = ns.BagShared
local COL_FLOOR, COL_MAX, COL_MIN = S.COL_FLOOR, S.COL_MAX, S.COL_MIN

local HISTORY_HEAD = { name = "Item", count = "Count", vendor = "How", ah = "When", profit = "Gold", actions = "" }

local HEAD_H = 26

local function sortBy(bags, key)
    local s = Win.state(bags)
    local kf, df = "sortKey", "descending"
    if Win.inHistory(bags) then
        kf, df = "histSort", "histDesc"
    end
    local textCol = key == "name" or (kf == "histSort" and key == "vendor")
    if s[kf] ~= key then
        s[kf], s[df] = key, not textCol
    elseif s[df] == not textCol then
        s[df] = not s[df]
    else
        s[kf], s[df] = nil, nil
    end
    bags.update()
end

local function headButton(bags, key, text)
    local b = CreateFrame("Button", nil, bags.head)
    b:SetHeight(HEAD_H)
    b.key, b.text = key, text
    b.label = Skin.fs(b, 12, "dim", key == "name" and "LEFT" or "RIGHT")
    b.label:SetPoint("LEFT", 4, 0)
    b.label:SetPoint("RIGHT", -8, 0)
    b.sortMark = Skin.arrow(b, 10)
    b.sortMark.region:Hide()
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b:SetScript("OnClick", function(self, button)
        if button == "RightButton" then
            return bags.columnMenu(self)
        end
        sortBy(bags, self.key)
    end)
    bags.headButtons[#bags.headButtons + 1] = b
    return b
end

local function layoutHead(bags)
    local head = bags.head
    local x = 0
    local all = Win.inHistory(bags)
    bags.fitColumns(head:GetWidth(), all)
    for c = #bags.COLS, 1, -1 do
        local b = bags.colHeads[c]
        local w = Win.colW(bags, bags.COLS[c], all)
        b:ClearAllPoints()
        b:SetWidth(math.max(1, w))
        b:SetShown(w > 0)
        b:SetPoint("TOPRIGHT", head, "TOPRIGHT", -x, 0)
        x = x + w
    end
    bags.nameHead:ClearAllPoints()
    bags.nameHead:SetPoint("TOPLEFT", head, "TOPLEFT", 10, 0)
    bags.nameHead:SetPoint("TOPRIGHT", head, "TOPRIGHT", -x, 0)
end

local function gripLines(g)
    g.rule = g:CreateTexture(nil, "ARTWORK")
    g.rule:SetWidth(1)
    g.rule:SetPoint("TOP", 0, -5)
    g.rule:SetPoint("BOTTOM", 0, 5)
    g.rule:SetColorTexture(1, 1, 1, 0.18)
    g.line = g:CreateTexture(nil, "HIGHLIGHT")
    g.line:SetWidth(2)
    g.line:SetPoint("TOP")
    g.line:SetPoint("BOTTOM")
    g.line:SetColorTexture(1, 1, 1, 0.5)
end

local function dragWidth(bags, col, me)
    local at = GetCursorPosition() / (me:GetEffectiveScale() or 1)
    local w = math.floor(math.max(COL_FLOOR[col[1]] or COL_MIN, math.min(COL_MAX, me.start + me.from - at)) + 0.5)
    if w == Win.baseW(bags, col) then
        return
    end
    local s = Win.state(bags)
    s.colWidths = s.colWidths or {}
    s.colWidths[col[1]] = w
    layoutHead(bags)
    bags.drawList()
end

local function gripScripts(bags, g, col)
    g:SetScript("OnMouseDown", function(self)
        self.from = GetCursorPosition() / (self:GetEffectiveScale() or 1)
        self.start = Win.baseW(bags, col)
        self:SetScript("OnUpdate", function(me)
            dragWidth(bags, col, me)
        end)
    end)
    g:SetScript("OnMouseUp", function(self)
        self:SetScript("OnUpdate", nil)
    end)
    g:SetScript("OnDoubleClick", function()
        local s = Win.state(bags)
        if s.colWidths then
            s.colWidths[col[1]] = nil
        end
        layoutHead(bags)
        bags.drawList()
    end)
    g:SetScript("OnEnter", function(self)
        self.tipSide = "above"
        Skin.tip(self, "Drag To Resize", "Drags this column's edge. Double-click puts it back to its default width.")
    end)
    g:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

local function grip(bags, b, col)
    local g = CreateFrame("Button", nil, b)
    g:SetWidth(14)
    g:SetPoint("TOPLEFT", b, "TOPLEFT", -7, 0)
    g:SetPoint("BOTTOMLEFT", b, "BOTTOMLEFT", -7, 0)
    g:SetFrameLevel((b:GetFrameLevel() or 1) + 2)
    gripLines(g)
    gripScripts(bags, g, col)
    b.grip = g
end

function Win.columnHead(bags, main)
    local head = CreateFrame("Frame", nil, main)
    head:SetPoint("TOPLEFT")
    head:SetPoint("TOPRIGHT")
    head:SetHeight(HEAD_H)
    bags.head = head
    local headBg = Skin.tex(head, "BACKGROUND", "header")
    headBg:SetAllPoints()
    bags.headButtons, bags.colHeads = {}, {}
    bags.layoutHead = function()
        layoutHead(bags)
    end
    for c = #bags.COLS, 1, -1 do
        local col = bags.COLS[c]
        local b = headButton(bags, col[1], col[2])
        if col[1] == "actions" then
            bags.histTools = Win.historyTools(bags, b)
        end
        if Win.resizable(col) then
            grip(bags, b, col)
        end
        bags.colHeads[c] = b
    end
    bags.nameHead = headButton(bags, "name", "Name")
    layoutHead(bags)
    return head
end

function Api.columnMenu(bags, anchor)
    local m = bags.colMenu
    if not m then
        m = CreateFrame("Frame", nil, bags.frame)
        m:SetFrameStrata("DIALOG")
        m:SetSize(150, #bags.HIDEABLE * 22 + 44)
        m:EnableMouse(true)
        local bg = Skin.tex(m, "BACKGROUND", "bg")
        bg:SetAllPoints()
        Skin.border(m)
        m.checks = {}
        for i, h in ipairs(bags.HIDEABLE) do
            local c = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
            c:SetSize(22, 22)
            c:SetPoint("TOPLEFT", 6, -6 - (i - 1) * 22)
            Skin.widget("check", c)
            local l = Skin.fs(m, 12, "text", "LEFT")
            l:SetPoint("LEFT", c, "RIGHT", 4, 0)
            l:SetText(h[2])
            c:SetScript("OnClick", function(self)
                local s = Win.state(bags)
                s.hiddenCols = s.hiddenCols or {}
                s.hiddenCols[h[1]] = not self:GetChecked()
                if s.sortKey == h[1] and s.hiddenCols[h[1]] then
                    s.sortKey, s.descending = nil, nil
                end
                bags.update()
            end)
            m.checks[i] = c
        end
        m.reset = Skin.button(m, "Reset Columns", 138, 20, 11)
        m.reset:SetPoint("BOTTOMLEFT", 6, 8)
        m.reset:SetScript("OnClick", function()
            local s = Win.state(bags)
            s.hiddenCols, s.colWidths = nil, nil
            m:Hide()
            bags.update()
        end)
        m:SetScript("OnShow", function(self)
            for i, h in ipairs(bags.HIDEABLE) do
                self.checks[i]:SetChecked(not Win.colHidden(bags, h[1]))
            end
        end)
        m:Hide()
        bags.colMenu = m
    end
    if Win.inHistory(bags) then
        return
    end
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    if m:IsShown() then
        m:Hide()
    else
        m:Show()
    end
end

local function headSort(s, hist, key)
    if hist then
        return (s.histSort or "ah") == key, s.histSort == nil or s.histDesc
    end
    return s.sortKey == key, s.descending
end

local function paintSortMark(h, on, desc)
    local m = h.sortMark
    m.region:SetShown(on)
    h.label:ClearAllPoints()
    h.label:SetPoint("LEFT", 4, 0)
    h.label:SetPoint("RIGHT", on and h.key ~= "name" and -20 or -8, 0)
    if not on then
        return
    end
    m.Point(desc and "down" or "up")
    m.region:ClearAllPoints()
    if h.key == "name" then
        m.region:SetPoint("LEFT", h, "LEFT", 8 + (h.label:GetStringWidth() or 0), 0)
    else
        m.region:SetPoint("RIGHT", h, "RIGHT", -8, 0)
    end
end

function Win.paintHeader(bags)
    local s = Win.state(bags)
    local hist = Win.inHistory(bags)
    for _, h in ipairs(bags.headButtons) do
        local on, desc = headSort(s, hist, h.key)
        h.label:SetText(hist and HISTORY_HEAD[h.key] or h.text)
        Skin.font(h.label, 12, on and "text" or "dim")
        paintSortMark(h, on and true or false, desc)
        h:SetEnabled(not (hist and h.key == "actions"))
    end
    if bags.histTools then
        bags.histTools.paint()
    end
    if bags.layoutHead then
        bags.layoutHead()
    end
end
