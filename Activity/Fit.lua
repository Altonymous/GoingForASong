local _, ns = ...
local Activity = ns.activity
local Shared = ns.ActivityShared
local MIN_W, MIN_H, MAX_W, MAX_H, TOP_H, BAN_H =
    Shared.MIN_W, Shared.MIN_H, Shared.MAX_W, Shared.MAX_H, Shared.TOP_H, Shared.BAN_H
local panes, hosts, byKey, keyOf = Shared.panes, Shared.hosts, Shared.byKey, Shared.keyOf

local function span(last, root)
    local total, r = 0, last
    while r and r ~= root do
        local _, rel, _, x = r:GetPoint(1)
        local w = r:GetObjectType() == "FontString" and r:GetStringWidth() or r:GetWidth()
        total = total + (w or 0) + math.abs(x or 0)
        r = rel
    end
    return total
end
Shared.span = span

local function lastShown(list)
    local found
    for _, b in ipairs(list) do
        if b:IsShown() then
            found = b
        end
    end
    return found
end

local function gapOf(r, i)
    local _, _, _, x = r:GetPoint(i)
    return math.abs(x or 0)
end

local function mergedNeed(top)
    for _, h in pairs(hosts) do
        local win = h.win
        if win and win.merged and win.titleTop:IsShown() then
            local t = win.titleTop
            local text = win.titleText:IsShown() and span(win.titleText, t) + gapOf(Activity.closeButton, 1) or 0
            return span(Activity.awaySlot, top)
                + gapOf(t, 1)
                + text
                + span(win.search, t)
                + gapOf(t, 2)
                + span(Activity.gameButton, top)
        end
    end
    return 0
end

local function topNeed()
    local top = Activity.header
    local lead = lastShown(Activity.secRow:IsShown() and Activity.secTabs or {}) or Activity.awaySlot
    local icons = lastShown({
        Activity.closeButton,
        Activity.settingsButton,
        Activity.historyButton,
        Activity.gameButton,
        Activity.scanButton,
    })
    return math.max(span(lead, top) + gapOf(Activity.closeButton, 1) + span(icons, top), mergedNeed(top))
end

local function bannerNeed()
    local ban = Activity.banner
    if not ban:IsShown() then
        return 0
    end
    return span(ban.tag, ban) + span(ban.when, ban) + gapOf(ban.text, 1) + gapOf(ban.text, 2)
end

local function paneNeed()
    local s = Activity.state()
    local view = byKey[s.view]
    local pick = view and view.sections and (s.sections[view.key] or view.tabs[1])
    local p = view and panes[keyOf(view.key, pick)]
    if not (p and p.need) then
        return 0, 0
    end
    local w, h = p.need()
    return w or 0, h or 0
end

function Activity.minSize()
    if not Activity.header then
        return MIN_W, MIN_H
    end
    local pw, ph = paneNeed()
    local w = math.max(MIN_W, topNeed(), bannerNeed(), pw + 2)
    local h = math.max(MIN_H, TOP_H + (Activity.banner:IsShown() and BAN_H or 0) + ph + 2)
    return math.ceil(w), math.ceil(h)
end

function Activity.fitBounds(f)
    local w, h = Activity.minSize()
    if f.SetResizeBounds then
        f:SetResizeBounds(w, h, MAX_W, MAX_H)
    end
    return w, h
end
