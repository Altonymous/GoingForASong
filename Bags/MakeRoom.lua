local _, ns = ...
local Win, Api = ns.BagWin, ns.BagApi
local Logic, BagLogic, Skin = ns.Logic, ns.BagLogic, ns.Skin
local S = ns.BagShared
local BB_PAD, BB_ROW = S.BB_PAD, S.BB_ROW

function Win.iconRow(p, top, right)
    local r = CreateFrame("Button", nil, p)
    r:SetHeight(BB_ROW)
    r:SetPoint("TOPLEFT", p, "TOPLEFT", 0, top)
    r:SetPoint("RIGHT", p, "RIGHT", right, 0)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(26, 26)
    r.icon:SetPoint("LEFT", BB_PAD, 0)
    return r
end
local qualityHex = Win.qualityHex

local MR_HEAD, MR_FOOT = 34, 34

function Win.plainStacks(bags)
    local plain = {}
    for bag = 0, NUM_BAG_SLOTS or 4 do
        local _, family = C_Container.GetContainerNumFreeSlots(bag)
        plain[bag] = (family or 0) == 0
    end
    local out = {}
    for _, e in ipairs(bags.entries or {}) do
        for _, st in ipairs(e.stacks or { e }) do
            if st.bag and plain[st.bag] then
                out[#out + 1] = st
            end
        end
    end
    return out
end

function Win.ignoredHere()
    local d = Win.db()
    d.makeRoomIgnore = d.makeRoomIgnore or {}
    return d.makeRoomIgnore
end

function Win.makeRoomList(bags)
    local d, ig = Win.db(), Win.ignoredHere()
    return BagLogic.makeRoom(Win.plainStacks(bags), d.opts, function(id)
        return d.ignore[id] ~= nil
    end, function(id)
        return ig[id] ~= nil
    end)
end

function Win.ignoredList()
    local out = {}
    for id, name in pairs(Win.ignoredHere()) do
        local n, _, q, _, _, _, _, _, _, icon = C_Item.GetItemInfo(id)
        out[#out + 1] =
            { id = id, name = n or (type(name) == "string" and name) or ("item " .. id), quality = q, icon = icon }
    end
    table.sort(out, function(a, b)
        return a.name < b.name
    end)
    return out
end

function Win.visibleRows(p)
    return math.max(1, math.floor((p:GetHeight() - MR_HEAD - MR_FOOT) / BB_ROW))
end

function Win.worthTip(r)
    local e = r.e
    GameTooltip:SetOwner(r, "ANCHOR_RIGHT")
    if e.link then
        GameTooltip:SetHyperlink(e.link)
    else
        GameTooltip:AddLine(e.name or "?")
    end
    GameTooltip:AddLine(" ")
    for _, line in ipairs(BagLogic.worthLines(e, Win.db().opts, ns.ahAge(e), Logic.money)) do
        GameTooltip:AddLine(line, 0.85, 0.82, 0.7, true)
    end
    GameTooltip:Show()
end

local function cheapRowTip(self)
    if self.e then
        return Win.worthTip(self)
    end
    if self.ignored then
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetItemByID(self.ignored.id)
        GameTooltip:Show()
    end
end

local function ignoreButton(bags, r)
    r.act:SetScript("OnClick", function()
        local ig = Win.ignoredHere()
        if r.e then
            ig[r.e.itemID] = r.e.name or true
        elseif r.ignored then
            ig[r.ignored.id] = nil
        end
        bags.paintMakeRoom()
    end)
    r.act:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(
            r.e and "Leave this item out of Cheapest on this character. It is not protected."
                or "Show this item in Cheapest again.",
            1,
            1,
            1,
            true
        )
        GameTooltip:Show()
    end)
    r.act:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

function Win.makeRoomRow(bags, p, i)
    local r = p.rows[i]
    if r then
        return r
    end
    r = Win.iconRow(p, -(MR_HEAD + (i - 1) * BB_ROW), -12)
    r.act = Skin.button(r, "Ignore", 62, 18, 10)
    r.act:SetPoint("RIGHT", -4, 0)
    r.worth = Skin.fs(r, 12, "text", "RIGHT")
    r.worth:SetPoint("TOPRIGHT", r.act, "TOPLEFT", -8, 4)
    r.won = Skin.fs(r, 11, "accent", "RIGHT")
    r.won:SetPoint("BOTTOMRIGHT", r.act, "BOTTOMLEFT", -8, -4)
    r.name = Skin.fs(r, 12, "text", "LEFT")
    r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
    r.name:SetPoint("RIGHT", r.act, "LEFT", -76, 0)
    r.name:SetWordWrap(false)
    r:SetScript("OnClick", function(self)
        if self.e and self.e.link and Win.linkClick() then
            Win.linkToChat(self.e.link)
        end
    end)
    r:SetScript("OnEnter", cheapRowTip)
    r:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    r:SetScript("OnMouseWheel", function(_, delta)
        bags.scrollMakeRoom(-delta)
    end)
    r.e, r.ignored = false, false
    ignoreButton(bags, r)
    p.rows[i] = r
    return r
end

local function panelBar(bags, p)
    p.bar = CreateFrame("Slider", nil, p)
    p.bar:SetOrientation("VERTICAL")
    p.bar:SetWidth(8)
    p.bar:SetPoint("TOPRIGHT", p, "TOPRIGHT", -3, -MR_HEAD)
    p.bar:SetPoint("BOTTOM", p, "BOTTOM", 0, MR_FOOT)
    local track = p.bar:CreateTexture(nil, "BACKGROUND")
    track:SetAllPoints()
    track:SetColorTexture(1, 1, 1, 0.05)
    local thumb = p.bar:CreateTexture(nil, "OVERLAY")
    thumb:SetSize(8, 30)
    thumb:SetColorTexture(0.8, 0.65, 0.2, 0.7)
    p.bar:SetThumbTexture(thumb)
    p.bar:SetValueStep(1)
    p.bar:SetObeyStepOnDrag(true)
    p.bar:SetScript("OnValueChanged", function(_, v)
        v = math.floor(v + 0.5)
        if v ~= (bags.makeRoomOffset or 0) then
            bags.makeRoomOffset = v
            bags.paintMakeRoom()
        end
    end)
end

local function panelButtons(bags, p)
    p.foot = Skin.fs(p, 11, "dim", "LEFT")
    p.foot:SetPoint("BOTTOMLEFT", BB_PAD, 12)
    p.foot:SetPoint("BOTTOMRIGHT", -(BB_PAD + 110), 12)
    p.ignoredBtn = Skin.button(p, "Ignored", 100, 20, 11)
    p.ignoredBtn:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -BB_PAD, 8)
    p.ignoredBtn:SetScript("OnClick", function()
        bags.makeRoomIgnored, bags.makeRoomOffset = true, 0
        bags.paintMakeRoom()
    end)
    p.backBtn = Skin.button(p, "Back To The List", 100, 20, 11)
    p.backBtn:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -BB_PAD, 8)
    p.backBtn:SetScript("OnClick", function()
        bags.makeRoomIgnored, bags.makeRoomOffset = false, 0
        bags.paintMakeRoom()
    end)
end

function Win.makeRoomPanel(bags)
    if bags.makeRoomPanel then
        return bags.makeRoomPanel
    end
    local p = CreateFrame("Frame", "GoingForASongCheapestPanel", bags.frame)
    p:SetAllPoints(bags.main)
    p:SetFrameLevel((bags.main:GetFrameLevel() or 1) + 10)
    p:SetClipsChildren(true)
    p:EnableMouse(true)
    p:Hide()
    Skin.tex(p, "BACKGROUND", "bg"):SetAllPoints()
    Skin.border(p)
    p.title = Skin.fs(p, 13, "text", "LEFT")
    p.title:SetPoint("TOPLEFT", p, "TOPLEFT", 10, -8)
    local rule = Skin.tex(p, "BORDER", "border")
    rule:SetPoint("TOPLEFT", 1, -30)
    rule:SetPoint("TOPRIGHT", -1, -30)
    rule:SetHeight(1)
    p:EnableMouseWheel(true)
    p:SetScript("OnMouseWheel", function(_, delta)
        bags.scrollMakeRoom(-delta)
    end)
    p.count = Skin.fs(p, 12, "dim", "RIGHT")
    p.count:SetPoint("TOPLEFT", BB_PAD + 150, -BB_PAD)
    p.count:SetPoint("TOPRIGHT", -(BB_PAD + 30), -BB_PAD)
    p.empty = Skin.fs(p, 11, "dim", "LEFT")
    p.empty:SetPoint("TOPLEFT", BB_PAD, -(MR_HEAD + 4))
    p.empty:SetPoint("TOPRIGHT", -BB_PAD, -(MR_HEAD + 4))
    panelBar(bags, p)
    panelButtons(bags, p)
    p.rows = {}
    bags.makeRoomPanel = p
    return p
end

function Api.scrollMakeRoom(bags, step)
    bags.makeRoomOffset = (bags.makeRoomOffset or 0) + step
    bags.paintMakeRoom()
end

function Win.cheapestOn(bags)
    return bags.hasActs
        and Win.state(bags).area == "gfas:cheapest"
        and not bags.offline
        and not bags.viewing
        and bags.frame
        and bags.frame:IsShown()
end

local function paintIgnoredRow(r, it)
    r.e, r.ignored = false, it
    r.icon:SetTexture(it.icon)
    r.name:SetText(qualityHex(it.quality) .. it.name .. "|r")
    r.worth:SetText("")
    r.won:SetText("")
    r.act.text:SetText("Unignore")
end

local function paintStackRow(r, it)
    local e = it.e
    r.e, r.ignored = e, false
    r.icon:SetTexture(e.icon)
    r.name:SetText(
        qualityHex(e.quality)
            .. (e.name or "?")
            .. "|r"
            .. ((e.count or 1) > 1 and ("  |cff8898a8x" .. e.count .. "|r") or "")
            .. (e.bound and "  |cff8898a8Soulbound|r" or "")
    )
    r.worth:SetText(it.worth and Logic.money(it.worth) or "|cff8898a8no price|r")
    r.won:SetText(it.worth and (it.won == "auction" and "auction" or "vendor") or "")
    r.act.text:SetText("Ignore")
end

local function paintScroll(p, maxOff, off)
    p.bar:SetShown(maxOff > 0)
    p.bar:SetMinMaxValues(0, maxOff)
    if math.floor((p.bar:GetValue() or 0) + 0.5) ~= off then
        p.bar:SetValue(off)
    end
end

local function panelNotes(p, showIgnored, list, here)
    if showIgnored then
        p.empty:SetText(#list == 0 and "Nothing is ignored on this character." or "")
        p.foot:SetText("Ignored items are left out of " .. here .. " on this character only.")
        return
    end
    p.empty:SetText(
        #list == 0 and "Nothing to offer: every stack is protected, ignored, a quest item or in a set." or ""
    )
    p.foot:SetText("Point at a row to see how its Worth is worked out.")
end

local function ignoredCount()
    local n = 0
    for _ in pairs(Win.ignoredHere()) do
        n = n + 1
    end
    return n
end

local function paintRows(bags, p, list, off, fits)
    local showIgnored = bags.makeRoomIgnored
    local n = 0
    for i = 1, math.min(fits, #list - off) do
        local it, r = list[off + i], Win.makeRoomRow(bags, p, i)
        n = i
        if showIgnored then
            paintIgnoredRow(r, it)
        else
            paintStackRow(r, it)
        end
        r:Show()
    end
    for i = n + 1, #p.rows do
        p.rows[i].e, p.rows[i].ignored = false, false
        p.rows[i]:Hide()
    end
end

function Api.paintMakeRoom(bags)
    if not Win.cheapestOn(bags) then
        if bags.makeRoomPanel then
            bags.makeRoomPanel:Hide()
        end
        return
    end
    local p = Win.makeRoomPanel(bags)
    p:Show()
    local here = "Cheapest"
    local showIgnored = bags.makeRoomIgnored
    local list = showIgnored and Win.ignoredList() or Win.makeRoomList(bags)
    local ignored = ignoredCount()
    local fits = Win.visibleRows(p)
    local maxOff = math.max(0, #list - fits)
    local off = math.max(0, math.min(bags.makeRoomOffset or 0, maxOff))
    bags.makeRoomOffset = off
    p.title:SetText(showIgnored and "Ignored here" or here)
    local noun = showIgnored and "item" or "stack"
    p.count:SetText(#list .. " " .. noun .. (#list == 1 and "" or "s"))
    paintRows(bags, p, list, off, fits)
    paintScroll(p, maxOff, off)
    panelNotes(p, showIgnored, list, here)
    p.ignoredBtn.text:SetText("Ignored (" .. ignored .. ")")
    p.ignoredBtn:SetShown(not showIgnored)
    p.backBtn:SetShown(showIgnored and true or false)
end
