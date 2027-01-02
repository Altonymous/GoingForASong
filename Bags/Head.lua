local _, ns = ...
local Win = ns.BagWin
local Skin = ns.Skin
local S = ns.BagShared
local COL_FLOOR, COL_MAX, COL_MIN = S.COL_FLOOR, S.COL_MAX, S.COL_MIN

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
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Drag to resize")
        GameTooltip:AddLine("Double-click: back to its default width", 0.6, 0.6, 0.6)
        GameTooltip:Show()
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
