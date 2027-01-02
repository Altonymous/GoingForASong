local _, ns = ...
local Skin, Icons = ns.Skin, ns.Icons

local L = ns.settingsLayout
local ARMED_FOR = 8
local DIM = "|cff8898a8"

function ns.settingsClearRow(parent, row, y)
    local wipe = ns.historyWipe[row.clear]
    local b = Icons.button(parent, "clearHistory")
    b:SetPoint("TOPLEFT", parent, "TOPLEFT", 6, y - 1)
    local l = Skin.fs(parent, 12, "text", "LEFT")
    l:SetPoint("LEFT", b, "RIGHT", 6, 0)
    l:SetText(row.label)
    local w = { clear = b, label = l, armedAt = false }
    b:SetScript("OnClick", function()
        if w.armedAt and GetTime() - w.armedAt < ARMED_FOR then
            w.armedAt = false
            wipe.run()
            l:SetText(row.label)
            ns.refresh()
            return
        end
        local mine = GetTime()
        w.armedAt = mine
        l:SetText("Clear " .. wipe.preview() .. "? Click again")
        C_Timer.After(ARMED_FOR, function()
            if w.armedAt == mine then
                w.armedAt = false
                l:SetText(row.label)
            end
        end)
    end)
    return function(_, on)
        Icons.dim(b, not on)
    end, w
end

local function headText(sec)
    local text = sec.title
    if sec.advanced then
        text = text .. "  " .. DIM .. "advanced|r"
    end
    return text
end

local function layout(view)
    local y = -L.PAD
    for _, sec in ipairs(view.sections) do
        local open = not sec.isFolded
        sec.head:ClearAllPoints()
        sec.head:SetPoint("TOPLEFT", view.frame, "TOPLEFT", L.PAD, y)
        sec.head:SetPoint("RIGHT", view.frame, "RIGHT", -L.PAD, 0)
        L.paintHead(sec.head, headText(sec), sec.foldable == true, open)
        y = y - L.HEAD
        sec.body:ClearAllPoints()
        sec.body:SetPoint("TOPLEFT", view.frame, "TOPLEFT", L.PAD, y)
        sec.body:SetPoint("RIGHT", view.frame, "RIGHT", -L.PAD, 0)
        sec.body:SetShown(open)
        if sec.summary then
            sec.summary:SetShown(not open)
        end
        y = y - (open and sec.body:GetHeight() or 14) - 8
    end
    view.all:ClearAllPoints()
    view.all:SetPoint("TOPLEFT", view.frame, "TOPLEFT", L.PAD + 6, y - 4)
    view.frame:SetHeight(-y + 40)
end

local function foldable(view, sec)
    sec.foldable, sec.isFolded = true, true
    local count = 0
    for _, row in ipairs(sec.rows) do
        count = count + (row.text and 0 or 1)
    end
    sec.summary = Skin.fs(sec.head, 11, "dim", "LEFT")
    sec.summary:SetPoint("TOPLEFT", sec.head, "BOTTOMLEFT", 16, -2)
    sec.summary:SetText(count .. " settings, folded")
    sec.head:SetScript("OnClick", function()
        sec.isFolded = not sec.isFolded
        layout(view)
    end)
end

local function allSettings(view)
    local b = Icons.button(view.frame, "allSettings")
    local l = Skin.fs(view.frame, 12, "dim", "LEFT")
    l:SetPoint("LEFT", b, "RIGHT", 6, 0)
    l:SetText("Tooltips, window and other settings")
    b:SetScript("OnClick", function()
        if ns.bags.frame and not ns.bags.frame:IsShown() then
            ns.toggleBags()
        end
        local p = ns.settingsPanelBuild()
        p:Show()
    end)
    view.all = b
end

function ns.settingsInto(parent, place)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    holder:SetPoint("TOPRIGHT", parent, "TOPRIGHT", 0, 0)
    holder:SetHeight(10)
    local view = { frame = holder, sections = {} }
    for _, sec in ipairs(ns.SETTINGS) do
        if sec.place == place then
            local mine = setmetatable({}, { __index = sec })
            ns.settingsBuildSection(holder, mine)
            if sec.folded then
                foldable(view, mine)
            end
            view.sections[#view.sections + 1] = mine
        end
    end
    allSettings(view)
    layout(view)
    function view.paint()
        local o = ns.db().opts
        for _, sec in ipairs(view.sections) do
            sec.paint(o)
        end
    end
    holder:SetScript("OnShow", view.paint)
    parent.need = function()
        local w = 0
        for _, sec in ipairs(view.sections) do
            for _, it in ipairs(sec.widgets) do
                local inset = it.box and select(4, it.box:GetPoint(1)) or 0
                w = math.max(w, L.rowNeed(it.w) + inset)
            end
        end
        return 2 * L.PAD + w, holder:GetHeight()
    end
    ns.placeSettings = ns.placeSettings or {}
    ns.placeSettings[#ns.placeSettings + 1] = view
    return view
end
