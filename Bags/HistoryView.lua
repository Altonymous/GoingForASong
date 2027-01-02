local _, ns = ...
local Win, Api = ns.BagWin, ns.BagApi
local Logic, BagLogic = ns.Logic, ns.BagLogic
local Skin = ns.Skin
local LOG_VIEWS = ns.BagShared.LOG_VIEWS

local HIST_GROUPS = { { "day", "Group: Day" }, { "category", "Group: Category" }, { "none", "Group: None" } }

function Win.inHistory(bags)
    return LOG_VIEWS[Win.state(bags).area] or false
end

function Win.historyGroupOf(mode)
    if mode == "category" then
        return function(rec)
            local key, name = ns.categoryOf(rec.link or rec.itemID)
            return key or "other", name or "Other"
        end
    end
    local today, yesterday = date("%Y-%m-%d", time()), date("%Y-%m-%d", time() - 86400)
    return function(rec)
        local key = date("%Y-%m-%d", rec.t or 0)
        return key, key == today and "Today" or key == yesterday and "Yesterday" or date("%A %d %B", rec.t or 0)
    end
end

function Api.eventHistory(bags, place, query)
    local s = Win.state(bags)
    local rows = BagLogic.eventRows(ns.historyEvents(), ns.itemInfo, place, query, Logic.matches)
    BagLogic.sortHistory(rows, s.histSort, s.histDesc)
    return BagLogic.historyGroups(rows, s.histGroup or "day", s.collapsed, Win.historyGroupOf(s.histGroup or "day"))
end

function Api.clearHistory()
    local d = Win.db()
    for i = #d.sold, 1, -1 do
        d.sold[i] = nil
    end
    d.bought = {}
end

function Win.historyTools(bags, head)
    local t = CreateFrame("Frame", nil, head)
    t:SetAllPoints()
    t.group = Skin.dropdown(t, 100, HIST_GROUPS, function(v)
        Win.state(bags).histGroup = v
        bags.offset = 0
        bags.update()
    end)
    t.group:SetHeight(18)
    t.group:SetPoint("LEFT", 4, 0)
    t.clear = Skin.button(t, "Clear History", 96, 18, 11)
    t.clear:SetPoint("LEFT", t.group, "RIGHT", 4, 0)
    local armedAt
    t.clear:SetScript("OnClick", function(self)
        if armedAt and GetTime() - armedAt < 3 then
            armedAt = nil
            self.text:SetText("Clear History")
            bags.clearHistory()
            bags.update()
        else
            local mine = GetTime()
            armedAt = mine
            self.text:SetText("Click Again")
            C_Timer.After(3, function()
                if armedAt == mine then
                    armedAt = nil
                    self.text:SetText("Clear History")
                end
            end)
        end
    end)
    t.clear:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Clear History")
        GameTooltip:AddLine(
            "Clears what you sold to vendors on this character. Auctioned and Mailed history stay: their libraries keep them.",
            1,
            1,
            1,
            true
        )
        GameTooltip:Show()
    end)
    t.clear:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    function t.paint()
        local on = Win.state(bags).area == "gfas:history"
        t:SetShown(on)
        if on then
            t.group:SetValue(Win.state(bags).histGroup or "day")
        end
    end
    t:Hide()
    return t
end

function ns.itemInfo(item)
    local name, _, quality, _, _, _, _, _, _, icon = C_Item.GetItemInfo(item)
    ns.missingInfo = ns.missingInfo or name == nil
    return name, icon, quality
end
