local _, ns = ...
local Skin, Logic = ns.Skin, ns.Logic
local Activity = ns.activity
local Shared = ns.ActivityShared
local QUEUE_W, LISTS, ARRIVE = Shared.QUEUE_W, Shared.LISTS, Shared.ARRIVE

local hosts, panes = {}, {}

local function paneFor(key)
    if panes[key] then
        return panes[key]
    end
    local p = CreateFrame("Frame", nil, Activity.body)
    p:SetAllPoints(Activity.body)
    p:Hide()
    panes[key] = p
    return p
end

local function keyOf(view, section)
    return section and (view .. ":" .. section) or view
end

local function seat(h)
    if h.seated then
        return
    end
    h.seated = true
    local pane = paneFor(h.key)
    if h.win then
        pane.need = function()
            local f = h.win.frame
            return f.minW, f.minH - (h.win.merged and h.win.titleTop:GetHeight() or 0)
        end
        h.win.hostIn(pane)
        return Activity.mergeTitle(h.win, pane)
    end
    local f = h.frame
    f:SetParent(pane)
    f:ClearAllPoints()
    local edge = LISTS[h.key] and "RIGHT" or "LEFT"
    local x = edge == "RIGHT" and -8 or 8
    f:SetPoint("TOP" .. edge, pane, "TOP" .. edge, x, -8)
    f:SetPoint("BOTTOM" .. edge, pane, "BOTTOM" .. edge, x, 8)
end

local MERGED_SEARCH_W = 150

local function showMerged(win, pane)
    local top = win.titleTop
    top:SetShown(pane:IsShown())
    win.titleText:SetShown(win.viewing ~= nil)
end

function Activity.mergeTitle(win, pane)
    local top = win.titleTop
    if not (top and Activity.header and win.search) then
        return
    end
    top:SetParent(Activity.header)
    top:ClearAllPoints()
    top:SetPoint("LEFT", Activity.awaySlot, "RIGHT", 8, 0)
    top:SetPoint("RIGHT", Activity.gameButton, "LEFT", -8, 0)
    top:SetHeight(Activity.header:GetHeight())
    win.titleLine:Hide()
    win.closeButton:Hide()
    Skin.font(win.titleText, 14, "text")
    win.search:SetWidth(MERGED_SEARCH_W)
    win.search:ClearAllPoints()
    win.search:SetPoint("RIGHT", top, "RIGHT", 0, 0)
    if win.freeText and win.guildFoot then
        win.freeText:SetParent(win.guildFoot)
        win.freeText:ClearAllPoints()
        win.freeText:SetPoint("LEFT", win.guildFoot, "LEFT", 10, 0)
        Skin.font(win.freeText, 12, "dim")
        win.allowText:ClearAllPoints()
        win.allowText:SetPoint("LEFT", win.freeText, "RIGHT", 12, 0)
    end
    win.merged = true
    pane:HookScript("OnShow", function()
        showMerged(win, pane)
    end)
    pane:HookScript("OnHide", function()
        showMerged(win, pane)
    end)
    showMerged(win, pane)
end

Shared.showMerged = showMerged

local function anyShown()
    for _, h in pairs(hosts) do
        if h.seated and h.frame:IsShown() and not (h.win and h.win.offline) then
            return true
        end
    end
    return false
end

local function shownChanged(h)
    local now = h.frame:IsShown()
    if now == h.last then
        return
    end
    h.last = now
    if not h.seated or Activity.painting then
        return
    end
    local s = Activity.state()
    if now then
        if not ARRIVE[ns.where() or ""] then
            s.view = h.view
            if h.section then
                s.sections[h.view] = h.section
            end
        end
        if not s.open then
            s.open, Activity.autoOpened = true, true
        end
        Activity.sync()
    elseif Activity.autoOpened and not anyShown() then
        s.open, Activity.autoOpened = false, nil
        Activity.sync()
    end
end

function Activity.adopt(frame, view, section, win)
    if not frame or hosts[frame] then
        return
    end
    local h =
        { frame = frame, view = view, section = section, key = keyOf(view, section), win = win, last = frame:IsShown() }
    hosts[frame] = h
    for _, method in ipairs({ "Show", "Hide", "SetShown" }) do
        local original = frame[method]
        frame[method] = function(self, ...)
            original(self, ...)
            shownChanged(h)
        end
    end
    if Activity.frame then
        seat(h)
    end
end

function Activity.queuePanel(pane, spec, where)
    local p = CreateFrame("Frame", nil, pane)
    p:SetPoint("TOPRIGHT", pane, "TOPRIGHT", -8, -8)
    p:SetPoint("BOTTOMRIGHT", pane, "BOTTOMRIGHT", -8, 8)
    p:SetWidth(QUEUE_W - 16)
    p.bg = Skin.tex(p, "BACKGROUND", "bg")
    p.bg:SetAllPoints()
    Skin.border(p)
    p.title = Skin.fs(p, 14, "text", "LEFT")
    p.title:SetPoint("TOPLEFT", p, "TOPLEFT", 10, -10)
    p.title:SetText(spec.title or "Queue")
    local last = p.title
    for i, label in ipairs({ spec.action, spec.action2 }) do
        local b = Skin.button(p, label, QUEUE_W - 36, 30, 13)
        b:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, i == 1 and -10 or -6)
        b:SetAlpha(0.45)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
            GameTooltip:AddLine(label, 1, 1, 1)
            GameTooltip:AddLine(where .. ".", 0.8, 0.8, 0.8)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function()
            GameTooltip:Hide()
        end)
        if i == 1 then
            p.action = b
        end
        last = b
    end
    p.note = Skin.fs(p, 12, "dim", "LEFT")
    p.note:SetPoint("TOPLEFT", last, "BOTTOMLEFT", 0, -10)
    p.note:SetPoint("RIGHT", p, "RIGHT", -10, 0)
    p.note:SetText(spec.note)
    p:Hide()
    return p
end

function Activity.inboxSeen()
    local api = SignedSealedDelivered and SignedSealedDelivered.API
    if not api then
        return ""
    end
    local _, takenAt = api.GetInbox()
    if not takenAt then
        return "never seen on this character"
    end
    return "as last seen " .. Logic.ago(time() - takenAt)
end

Shared.hosts = hosts
Shared.panes = panes
Shared.seat = seat
Shared.paneFor = paneFor
Shared.keyOf = keyOf
Shared.anyShown = anyShown

local function adoptWindows()
    for _, w in ipairs({ { ns.bank, "bank" }, { ns.guild, "guild" } }) do
        local win, view = w[1], w[2]
        if win and win.build and win.hostIn then
            win.build()
            Activity.adopt(win.frame, view, nil, win)
        end
    end
end

local function seatAll()
    for _, h in pairs(hosts) do
        seat(h)
    end
end

Shared.adoptWindows = adoptWindows
Shared.seatAll = seatAll
