local _, ns = ...
local Buy, Skin, Icons = ns.buy, ns.Skin, ns.Icons

local TOP_H = 28

function Buy.setExact(on)
    Buy.exactTick:SetChecked(on and true or false)
end

local function buildBox(top)
    local box = Skin.searchBox(top, 240, "Search by item name")
    box:SetPoint("LEFT", Buy.listsBtn, "RIGHT", 6, 0)
    box.dumpName = "search"
    function box.onEnter()
        Buy.search()
    end
    function box.onChange(self, byUser)
        if byUser and (self:GetText() or "") == "" then
            Buy.showStart()
        end
    end
    Buy.box = box
    local c = CreateFrame("CheckButton", nil, top, "UICheckButtonTemplate")
    c:SetSize(22, 22)
    c:SetPoint("LEFT", box, "RIGHT", 8, 0)
    Skin.widget("check", c)
    c.dumpName = "tick"
    local l = Skin.fs(top, 12, "text", "LEFT")
    l:SetPoint("LEFT", c, "RIGHT", 2, 0)
    l:SetText("Exact Name")
    Buy.exactTick, Buy.exactLabel = c, l
end

local function saveMenu(top)
    local m = CreateFrame("Frame", nil, top)
    m:SetFrameStrata("DIALOG")
    m:SetPoint("TOPRIGHT", Buy.saveBtn, "BOTTOMRIGHT", 0, -2)
    m:SetSize(220, 24)
    Skin.tex(m, "BACKGROUND", "bg"):SetAllPoints()
    Skin.border(m)
    m.items = {}
    m:Hide()
    Buy.saveMenu = m
end

local function saveTo(list)
    Buy.saveMenu:Hide()
    local added = Buy.addToList(list, Buy.current())
    ns.notice(added and ("Saved to " .. list.name .. ".") or ("Already in " .. list.name .. "."))
end

local function openSaveMenu()
    local m, lists = Buy.saveMenu, Buy.lists()
    if m:IsShown() then
        return m:Hide()
    end
    if #lists == 0 then
        Buy.pendingSave = Buy.current()
        Buy.naming = true
        return Buy.showStart()
    end
    for i, list in ipairs(lists) do
        local b = m.items[i] or Skin.button(m, "", 218, 20, 12)
        b.dumpName = "entry"
        m.items[i] = b
        b:SetPoint("TOPLEFT", m, "TOPLEFT", 1, -1 - (i - 1) * 20)
        b.text:SetText(list.name)
        b:SetScript("OnClick", function()
            saveTo(list)
        end)
        b:Show()
    end
    for i = #lists + 1, #m.items do
        m.items[i]:Hide()
    end
    m:SetHeight(#lists * 20 + 2)
    m:Show()
end

local function buildTop(pane)
    local top = CreateFrame("Frame", nil, pane)
    top:SetPoint("TOPLEFT", pane, "TOPLEFT", 8, -8)
    top:SetPoint("RIGHT", pane, "RIGHT", -8, 0)
    top:SetHeight(TOP_H)
    Buy.listsBtn = Icons.button(top, "lists")
    Buy.listsBtn:SetPoint("LEFT")
    Buy.listsBtn:SetScript("OnClick", function()
        Buy.box:SetText("")
        Buy.showStart()
    end)
    buildBox(top)
    Buy.stopBtn = Icons.button(top, "stop")
    Buy.stopBtn:SetPoint("RIGHT")
    Buy.stopBtn:SetScript("OnClick", Buy.stop)
    Buy.saveBtn = Icons.button(top, "saveToList")
    Buy.saveBtn:SetPoint("RIGHT", Buy.stopBtn, "LEFT", -4, 0)
    Buy.saveBtn:SetScript("OnClick", openSaveMenu)
    saveMenu(top)
    Buy.top = top
    return top
end

function Buy.paintTop()
    local results = Buy.mode == "results"
    Buy.listsBtn:SetShown(results)
    Buy.box:ClearAllPoints()
    if results then
        Buy.box:SetPoint("LEFT", Buy.listsBtn, "RIGHT", 6, 0)
    else
        Buy.box:SetPoint("LEFT", Buy.top, "LEFT", 0, 0)
    end
    Buy.stopBtn:SetShown(Buy.running and true or false)
    Buy.saveBtn:SetShown(results and not Buy.groupTitle)
    if not results then
        Buy.saveMenu:Hide()
    end
end

function Buy.showStart()
    Buy.mode, Buy.groupTitle = "start", nil
    if Buy.running then
        Buy.stop()
    end
    Buy.results, Buy.picked, Buy.searched = {}, nil, nil
    Buy.filters:Hide()
    Buy.body:Hide()
    Buy.start:Show()
    Buy.paintTop()
    Buy.paintStart()
end

function Buy.showResults(groupTitle)
    Buy.mode, Buy.groupTitle = "results", groupTitle
    Buy.naming = false
    Buy.start:Hide()
    Buy.filters:Show()
    Buy.body:Show()
    Buy.listTitle:SetText(groupTitle or "")
    Buy.paintTop()
end

local function emptyText()
    if Buy.status and Buy.status:GetText() == "Searching..." then
        return "Searching", "Asking for prices now."
    end
    if Buy.atAH() then
        return "Nothing listed for that now", "Try a shorter name, or clear Exact Name."
    end
    return "Nothing in the last scan", "A full scan adds what it has not seen yet."
end

local function buildBody(pane, filters)
    local body = CreateFrame("Frame", nil, pane)
    body:SetPoint("TOPLEFT", filters, "BOTTOMLEFT", -8, -4)
    body:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", 0, 0)
    Buy.listTitle = Skin.fs(body, 13, "accent", "LEFT")
    Buy.listTitle:SetPoint("TOPLEFT", body, "TOPLEFT", 8, 0)
    Buy.status = Skin.fs(body, 11, "dim", "LEFT")
    Buy.status:SetPoint("TOPLEFT", body, "TOPLEFT", 8, -16)
    Buy.status:SetPoint("RIGHT", body, "RIGHT", -Buy.COLUMN_W, 0)
    local holder = CreateFrame("Frame", nil, body)
    holder:SetPoint("TOPLEFT", body, "TOPLEFT", 0, -34)
    holder:SetPoint("BOTTOMRIGHT", body, "BOTTOMRIGHT", 0, 8)
    Buy.list = ns.PlaceList.new(holder, "gfas:buy", { count = true, ah = true }, Buy.COLUMN_W, 8)
    Buy.list.labels = { count = "Count", ah = "Price Each" }
    Buy.list.widths = { count = 76 }
    Buy.list.emptyText = emptyText
    Buy.list.source = function()
        return Buy.results or {}
    end
    Buy.buildColumn(body, 0)
    Buy.body = body
end

function Buy.build(pane)
    if Buy.top then
        return
    end
    local top = buildTop(pane)
    local filters = Buy.buildFilters(pane, top)
    buildBody(pane, filters)
    Buy.buildStart(pane, top)
    pane.need = function()
        local _, _, _, inset = top:GetPoint(1)
        return math.max(Buy.list.need(), ns.ActivityShared.span(Buy.exactLabel, top) + 2 * inset)
    end
    Buy.showStart()
    Buy.paintPanel()
end

local function startState()
    if Buy.openList or Buy.naming then
        return "list"
    end
    return (#Buy.recent() == 0 and #Buy.lists() == 0) and "empty" or "start"
end

ns.Readout.STATES["auction:Buy"] = function()
    if Buy.mode == "start" then
        return startState()
    end
    return Buy.groupTitle and "list" or "results"
end
