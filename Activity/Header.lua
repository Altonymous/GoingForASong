local _, ns = ...
local Skin, Icons = ns.Skin, ns.Icons
local GR = GoingRate.API
local Activity = ns.activity
local Shared = ns.ActivityShared

local PLACES = {
    { "auction", "Auction House" },
    { "mail", "Mailbox" },
    { "vendor", "Vendor" },
    { "bank", "Bank" },
    { "guild", "Guild Bank" },
}
Activity.PLACES = PLACES

local EXTRAS = { history = "History", settings = "Settings" }
Activity.EXTRAS = EXTRAS

local function selectedMark(b)
    local m = Skin.tex(b, "OVERLAY", "accent")
    m:SetPoint("BOTTOMLEFT", 1, 1)
    m:SetPoint("BOTTOMRIGHT", -1, 1)
    m:SetHeight(2)
    m:Hide()
    return m
end

local function markSelected(mark, label, on)
    mark:SetShown(on)
    if label then
        Skin.font(label, 13, on and "text" or "dim")
    end
end

local function tab(parent, onClick)
    local b = Skin.button(parent, "", 80, 26, 13)
    b.active = selectedMark(b)
    b:SetScript("OnClick", onClick)
    return b
end

local function pickTab(self)
    local s = Activity.state()
    s.sections[s.view] = self.name
    Activity.paintTabs()
end

local function buildTabs(top, after)
    Activity.secRow = CreateFrame("Frame", nil, top)
    Activity.secRow:SetAllPoints(top)
    Activity.secTabs = {}
    local prev = after
    for i = 1, 3 do
        local b = tab(Activity.secRow, pickTab)
        b.name = false
        b:SetPoint("LEFT", prev, "RIGHT", i == 1 and 10 or 4, 0)
        prev = b
        Activity.secTabs[i] = b
    end
end

local function buildPick(top)
    local pick = Skin.dropdown(top, 130, PLACES, function(key)
        Activity.state().view = key
        Activity.paintTabs()
    end)
    pick:SetHeight(26)
    pick:SetPoint("LEFT", top, "LEFT", 8, 0)
    Activity.placePick = pick
    return pick
end

function Activity.toggleExtra(which)
    local s = Activity.state()
    local name = EXTRAS[which]
    s.tabBack = s.tabBack or {}
    if s.sections[s.view] == name then
        s.sections[s.view] = s.tabBack[s.view]
    else
        local now = s.sections[s.view]
        if now ~= EXTRAS.history and now ~= EXTRAS.settings then
            s.tabBack[s.view] = now
        end
        s.sections[s.view] = name
    end
    Activity.paintTabs()
end

local function closePanel()
    Activity.state().open, Activity.autoOpened = false, nil
    Activity.sync()
end

local function scanClick(self)
    local ok, why = GR.StartScan("full")
    self.why = not ok and ("Not started: " .. tostring(why) .. ".") or false
    Activity.paintScan()
    if self.why and self:IsMouseOver() then
        Icons.showTip(self)
    else
        GameTooltip:Hide()
    end
end

local function litIcon(top, key, onClick)
    local b = Icons.button(top, key)
    b.lit = selectedMark(b)
    b:SetScript("OnClick", onClick)
    return b
end

local function buildIcons(top)
    local close = Icons.button(top, "close")
    close:SetPoint("RIGHT", top, "RIGHT", -8, 0)
    close:SetScript("OnClick", closePanel)
    local gear = litIcon(top, "settings", function()
        Activity.toggleExtra("settings")
    end)
    gear:SetPoint("RIGHT", close, "LEFT", -4, 0)
    local clock = litIcon(top, "history", function()
        Activity.toggleExtra("history")
    end)
    clock:SetPoint("RIGHT", gear, "LEFT", -4, 0)
    local game = Icons.button(top, "gameWindow")
    game:SetPoint("RIGHT", clock, "LEFT", -4, 0)
    game:SetScript("OnClick", function()
        Activity.showGame()
    end)
    local scan = Icons.button(top, "fullScan")
    scan:SetPoint("RIGHT", game, "LEFT", -4, 0)
    scan:SetScript("OnClick", scanClick)
    scan.progress = Skin.fs(scan, 10, "text", "CENTER")
    scan.progress:SetPoint("BOTTOM", 0, 2)
    scan:Hide()
    Activity.closeButton, Activity.gameButton = close, game
    Activity.settingsButton, Activity.historyButton, Activity.scanButton = gear, clock, scan
    for _, b in ipairs({ close, game, gear, clock, scan }) do
        b.tipSide = "below"
    end
end

local function buildAwaySlot(top, pick)
    local slot = CreateFrame("Frame", nil, top)
    slot:SetPoint("LEFT", pick, "RIGHT", 0, 0)
    slot:SetSize(1, 26)
    slot.tag = Skin.fs(slot, 12, "away", "LEFT")
    slot.tag:SetPoint("LEFT", slot, "LEFT", 8, 0)
    slot.tag:SetText("Away")
    slot.tag:Hide()
    Activity.awaySlot = slot
    return slot
end

function Activity.showAwayTag(on)
    local slot = Activity.awaySlot
    slot.tag:SetShown(on)
    slot:SetWidth(on and ((slot.tag:GetStringWidth() or 30) + 8) or 1)
end

function Activity.buildHeader(top)
    Activity.header = top
    local pick = buildPick(top)
    local slot = buildAwaySlot(top, pick)
    buildTabs(top, slot)
    buildIcons(top)
end

function Activity.paintHeader(s, view, pick)
    Activity.placePick:SetValue(view.key)
    local extras = view.tabs ~= nil
    local why = not extras and (view.name .. " has no History or Settings here yet.") or nil
    Icons.dim(Activity.historyButton, not extras, why)
    Icons.dim(Activity.settingsButton, not extras, why)
    markSelected(Activity.historyButton.lit, nil, extras and pick == EXTRAS.history)
    markSelected(Activity.settingsButton.lit, nil, extras and pick == EXTRAS.settings)
    local tabs = view.tabs
    for i, b in ipairs(Activity.secTabs) do
        local name = tabs and tabs[i]
        b.name = name or false
        b:SetShown(name ~= nil)
        if name then
            b.text:SetText(name)
            b:SetWidth(math.max(70, (b.text:GetStringWidth() or 40) + 24))
            markSelected(b.active, b.text, name == pick)
        end
    end
    return s
end

Shared.PLACES = PLACES
