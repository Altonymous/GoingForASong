local _, ns = ...
local Buy, Skin, Icons = ns.buy, ns.Skin, ns.Icons

local ENTRY_H, ROW_H, GAP = 22, 22, 6
local FIRST_RECENT = "Type a name and press Enter. Your searches will show here to run again."
local FIRST_LISTS = "No lists yet. Save a search to keep it."

local function pooled(pool, i, parent, make)
    local b = pool[i]
    if not b then
        b = make(parent)
        pool[i] = b
    end
    b:Show()
    return b
end

local function entry(parent)
    local b = Skin.button(parent, "", 60, ENTRY_H, 12)
    b.dumpName = "entry"
    b.sub = Skin.fs(b, 11, "dim", "RIGHT")
    b.sub:SetPoint("RIGHT", b, "RIGHT", -8, 0)
    b:SetScript("OnClick", function(self)
        if self.onClick then
            self.onClick()
        end
    end)
    return b
end

local function hideFrom(pool, n)
    for i = n + 1, #pool do
        pool[i]:Hide()
    end
end

local function textWidth(t)
    return math.max(50, #t * 7 + 18)
end

local function paintRecent(s, top)
    local recent = Buy.recent()
    s.firstRecent:SetShown(#recent == 0)
    s.recentHead:SetShown(#recent > 0)
    local maxW = math.max(200, (s:GetWidth() or 600) - 20)
    local x, y = 0, top
    for i, search in ipairs(recent) do
        local b = pooled(s.chips, i, s, entry)
        local label = search.text ~= "" and search.text or Buy.describe(search)
        local w = textWidth(label)
        if x > 0 and x + w > maxW then
            x, y = 0, y - ENTRY_H - 4
        end
        b:SetSize(w, ENTRY_H)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", s, "TOPLEFT", 10 + x, y)
        b.text:SetText(label)
        b.sub:SetText("")
        b.onClick = function()
            Buy.apply(search)
            Buy.search()
        end
        x = x + w + GAP
    end
    hideFrom(s.chips, #recent)
    return #recent > 0 and (y - ENTRY_H - 14) or top
end

local function listRow(s, n, y, label, sub)
    local b = pooled(s.rows, n, s, entry)
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", s, "TOPLEFT", 10, y)
    b:SetPoint("RIGHT", s, "RIGHT", -50, 0)
    b:SetHeight(ROW_H)
    b.text:ClearAllPoints()
    b.text:SetPoint("LEFT", b, "LEFT", 8, 0)
    b.text:SetText(label)
    b.sub:SetText(sub)
    return b
end

local function paintOpenList(s, list, n, y)
    for _, search in ipairs(list.searches) do
        n, y = n + 1, y - ROW_H - 2
        local b = listRow(s, n, y, "    " .. (search.text ~= "" and search.text or "any name"), Buy.describe(search))
        b.onClick = function()
            Buy.apply(search)
            Buy.search()
        end
    end
    return n, y
end

local function paintLists(s, top)
    local lists = Buy.lists()
    s.firstLists:SetShown(#lists == 0 and not Buy.naming)
    s.listsHead:ClearAllPoints()
    s.listsHead:SetPoint("TOPLEFT", s, "TOPLEFT", 10, top)
    local n, y = 0, top - 24
    s.searchAll:Hide()
    for _, list in ipairs(lists) do
        n = n + 1
        local count = #list.searches
        local b = listRow(s, n, y, list.name, count .. (count == 1 and " search" or " searches"))
        b.onClick = function()
            Buy.openList = Buy.openList ~= list and list or nil
            Buy.paintStart()
        end
        if Buy.openList == list then
            s.searchAll:ClearAllPoints()
            s.searchAll:SetPoint("LEFT", b, "RIGHT", 8, 0)
            s.searchAll:Show()
            Icons.dim(s.searchAll, count == 0, count == 0 and "Save a search to this list first." or false)
            n, y = paintOpenList(s, list, n, y)
        end
        y = y - ROW_H - 2
    end
    hideFrom(s.rows, n)
    s.naming:ClearAllPoints()
    s.naming:SetPoint("TOPLEFT", s, "TOPLEFT", 10, y)
    s.naming:SetShown(Buy.naming and true or false)
end

function Buy.paintStart()
    local s = Buy.start
    if not (s and s:IsShown()) then
        return
    end
    local y = paintRecent(s, -60)
    s.listsTop = y
    paintLists(s, s.firstRecent:IsShown() and -70 or y)
end

local function buildNaming(s)
    local box = Skin.textBox(s, 220, 40, ROW_H)
    box.hint = Skin.fs(s, 11, "dim", "LEFT")
    box.hint:SetPoint("LEFT", box, "RIGHT", 8, 0)
    box.hint:SetText("Enter to save")
    box:SetScript("OnShow", function(self)
        self:SetText("")
        self:SetFocus()
        self.hint:Show()
    end)
    box:SetScript("OnHide", function(self)
        self.hint:Hide()
    end)
    box:SetScript("OnEnterPressed", function(self)
        local list = Buy.newList(self:GetText())
        Buy.naming = false
        self:ClearFocus()
        if list and Buy.pendingSave then
            Buy.addToList(list, Buy.pendingSave)
        end
        Buy.pendingSave = nil
        Buy.openList = list or Buy.openList
        Buy.paintStart()
    end)
    box:SetScript("OnEscapePressed", function(self)
        Buy.naming = false
        self:ClearFocus()
        Buy.paintStart()
    end)
    box.hint:Hide()
    box:Hide()
    s.naming = box
end

local function heading(s, size, role, y, text)
    local fs = Skin.fs(s, size, role, "LEFT")
    fs:SetPoint("TOPLEFT", s, "TOPLEFT", 10, y)
    fs:SetText(text)
    return fs
end

function Buy.buildStart(pane, top)
    local s = CreateFrame("Frame", nil, pane)
    s:SetPoint("TOPLEFT", top, "BOTTOMLEFT", -8, -8)
    s:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", -8, 8)
    s.chips, s.rows = {}, {}
    s.title = heading(s, 16, "accent", -4, "Search the auction house")
    s.title.headline = true
    s.firstRecent = heading(s, 12, "dim", -28, FIRST_RECENT)
    s.recentHead = heading(s, 12, "dim", -36, "Recent Searches")
    s.listsHead = Skin.fs(s, 12, "dim", "LEFT")
    s.listsHead:SetText("Saved Lists")
    s.firstLists = Skin.fs(s, 12, "dim", "LEFT")
    s.firstLists:SetPoint("TOPLEFT", s.listsHead, "BOTTOMLEFT", 0, -8)
    s.firstLists:SetText(FIRST_LISTS)
    s.newList = Icons.button(s, "newList")
    s.newList:SetPoint("LEFT", s.listsHead, "RIGHT", 10, 0)
    s.newList:SetScript("OnClick", function()
        Buy.naming = true
        Buy.paintStart()
    end)
    s.searchAll = Icons.button(s, "searchAll")
    s.searchAll:SetScript("OnClick", function()
        if Buy.openList then
            Buy.searchAll(Buy.openList)
        end
    end)
    buildNaming(s)
    s:SetScript("OnShow", Buy.paintStart)
    Buy.start = s
    return s
end
