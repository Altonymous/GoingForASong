local _, ns = ...
local Win, Api = ns.BagWin, ns.BagApi
local Skin = ns.Skin
local S = ns.BagShared
local RAIL_W, RESET_KEY, SIDE_W = S.RAIL_W, S.RESET_KEY, S.SIDE_W

local SIDE_ROW_H = 30
local VIEW_LIST = {
    [false] = true,
    ["gfas:recent"] = true,
    ["gfas:protected"] = true,
    ["gfas:cheapest"] = true,
    ["gfas:auction"] = true,
}
local RESET_ICON = "Interface\\Buttons\\UI-RefreshButton"
local VIEW_CHOICES = {
    { "all", "All Items" },
    { "gfas:recent", "Recent Items" },
    { "gfas:protected", "Protected" },
    { "gfas:cheapest", "Cheapest" },
    { "gfas:auction", "Auction" },
}

local function sideTextures(b)
    b.on = Skin.tex(b, "BACKGROUND", "hover")
    b.on:SetAllPoints()
    b.bar = b:CreateTexture(nil, "ARTWORK")
    b.bar:SetColorTexture(1, 0.82, 0, 1)
    b.bar:SetPoint("TOPLEFT")
    b.bar:SetPoint("BOTTOMLEFT")
    b.bar:SetWidth(2)
    b.hl = b:CreateTexture(nil, "HIGHLIGHT")
    b.hl:SetAllPoints()
    b.hl:SetColorTexture(1, 1, 1, 0.06)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetSize(24, 24)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.label = Skin.fs(b, 14, "text", "LEFT")
    b.label:SetWordWrap(false)
    b.count = Skin.fs(b, 13, "dim", "RIGHT")
    b.rule = Skin.tex(b, "BORDER", "border")
    b.rule:SetHeight(1)
    b.rule:SetPoint("BOTTOMLEFT", 8, 0)
    b.rule:SetPoint("BOTTOMRIGHT", -8, 0)
    b.rule:Hide()
end

local function sideFold(bags, b)
    b.fold = CreateFrame("Button", nil, b)
    b.fold:SetSize(16, SIDE_ROW_H)
    b.fold:SetPoint("RIGHT", b, "RIGHT", -4, 0)
    Win.chevron(b.fold, 10, function()
        GameTooltip:SetText(Win.state(bags).sideFold[b.key] and "Show its sub-categories" or "Hide its sub-categories")
    end)
    b.fold:SetScript("OnClick", function()
        local folds = Win.state(bags).sideFold
        folds[b.key] = not folds[b.key] or nil
        bags.drawSide()
    end)
    b.fold:SetScript("OnMouseWheel", function(_, delta)
        bags.scrollSide(-delta)
    end)
end

local function sideClick(bags, self)
    if self.isHeading then
        return
    end
    if bags.fileDropped(self) then
        return
    end
    local s = Win.state(bags)
    if self.isArea then
        if (s.area == self.key and not self.key) or not Win.db().opts.keepFilter then
            s.selected = nil
        end
        s.area = self.key
    else
        s.selected = s.selected ~= self.key and self.key or nil
    end
    bags.offset = 0
    bags.update()
end

local function railTip(bags, self)
    if not bags.isRail() then
        return
    end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:AddLine(self.name or "")
    GameTooltip:AddLine((self.total or 0) .. ((self.total or 0) == 1 and " item" or " items"), 0.6, 0.6, 0.6)
    GameTooltip:Show()
end

function Win.sideButton(bags)
    local b = CreateFrame("Button", nil, bags.side)
    b:SetHeight(SIDE_ROW_H)
    b:EnableMouseWheel(true)
    sideTextures(b)
    sideFold(bags, b)
    b:SetScript("OnReceiveDrag", function(self)
        bags.fileDropped(self)
    end)
    b:SetScript("OnClick", function(self)
        sideClick(bags, self)
    end)
    b:SetScript("OnEnter", function(self)
        railTip(bags, self)
    end)
    b:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    b:SetScript("OnMouseWheel", function(_, delta)
        bags.scrollSide(-delta)
    end)
    return b
end

function Api.isRail(bags)
    return Win.state(bags).rail and true or false
end

function Api.scrollSide(bags, step)
    bags.sideOffset = math.max(0, (bags.sideOffset or 0) + step)
    bags.drawSide()
end

local function paintChevron(bags, rail)
    local side, chev = bags.side, bags.chevronButton
    chev:ClearAllPoints()
    if not chev.arrow then
        bags.chevron:SetText(rail and ">" or "<")
        chev:SetPoint("TOPRIGHT", side, "TOPRIGHT", -8, -4)
        return
    end
    chev.arrow:SetRotation(rail and math.pi or 0)
    if rail then
        chev:SetPoint("TOP", side, "TOP", 0, -10)
    else
        chev:SetPoint("TOPRIGHT", side, "TOPRIGHT", -8, -8)
    end
end

local function shownKids(n, counts, hideEmpty)
    local kids = 0
    for _, c in ipairs(n.children) do
        if not (hideEmpty and (counts and counts[c.key] or 0) == 0) then
            kids = kids + 1
        end
    end
    return kids
end

local function nodeTotal(bags, n)
    local counts = n.pinned and bags.counts or bags.catCounts or bags.counts
    return counts and counts[n.key] or 0, counts
end

local function addNode(bags, walk, n, depth)
    local total, counts = nodeTotal(bags, n)
    if walk.hideEmpty and total == 0 and not n.pinned then
        return
    end
    local kids = shownKids(n, counts, walk.hideEmpty)
    if n.pinned and not bags.sideArea(n.key) then
        return
    end
    walk.items[#walk.items + 1] = {
        key = n.key,
        name = n.name,
        icon = n.icon,
        depth = depth,
        total = n.noCount and "" or total,
        kids = kids > 0,
        folded = walk.folds[n.key],
        isArea = n.pinned,
    }
    if kids > 0 and walk.folds[n.key] then
        return
    end
    for _, c in ipairs(n.children) do
        addNode(bags, walk, c, depth + 1)
    end
end

local function categoryHeads(list, rail, dragging)
    if list[#list] then
        list[#list].rule = true
    end
    if not rail then
        list[#list + 1] = { heading = "Categories", depth = 0, name = "Categories", total = "" }
    end
    if dragging then
        list[#list + 1] = { key = RESET_KEY, name = "Reset Category", icon = RESET_ICON, depth = 0, total = "" }
    end
end

local function sideItems(bags, rail)
    local items = {}
    if bags.sideArea(nil) then
        items[1] = {
            key = nil,
            name = "All Items",
            icon = "Interface\\Icons\\INV_Misc_Bag_10",
            total = bags.counts and bags.counts.all or 0,
            depth = 0,
            isArea = true,
        }
    end
    local dragging = bags.hasActs and Win.filingDrag()
    local s = Win.state(bags)
    s.sideFold = s.sideFold or {}
    local walk = { items = items, folds = s.sideFold, hideEmpty = Win.db().opts.bagsHideEmpty and not dragging }
    local ruled = false
    for _, n in ipairs(bags.tree or {}) do
        if not n.pinned and not ruled then
            categoryHeads(items, rail, dragging)
            ruled = true
        end
        addNode(bags, walk, n, 0)
    end
    return items
end

local function sideOn(it, selected, area)
    if it.heading then
        return false
    end
    if it.isArea then
        return it.key == area
    end
    return it.key == selected
end

local function paintSideIcon(b, it, rail)
    b.icon:SetTexture(it.icon or 134400)
    local framed = type(it.icon) ~= "string" or it.icon:find("Icons", 1, true)
    if framed then
        b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    else
        b.icon:SetTexCoord(0, 1, 0, 1)
    end
    b.icon:SetShown((rail or it.icon ~= nil) and not it.heading)
    b.icon:ClearAllPoints()
    b.icon:SetPoint("LEFT", b, "LEFT", rail and 11 or (10 + it.depth * 16), 0)
end

local function paintSideLabel(b, it, rail)
    b.label:SetShown(not rail)
    b.count:SetShown(not rail)
    b.label:ClearAllPoints()
    if it.icon then
        b.label:SetPoint("LEFT", b.icon, "RIGHT", 8, 0)
    else
        b.label:SetPoint("LEFT", b, "LEFT", 10 + it.depth * 16, 0)
    end
    b.label:SetPoint("RIGHT", b, "RIGHT", -34, 0)
    b.label:SetText(it.name)
    Skin.font(b.label, it.heading and 12 or 14, it.heading and "dim" or "text")
    b.hl:SetAlpha(it.heading and 0 or 1)
    b.count:ClearAllPoints()
    b.count:SetPoint("RIGHT", b, "RIGHT", -22, 0)
    b.count:SetText(it.total)
end

local function paintSideButton(bags, b, it, view)
    local rail = view.rail
    b.key, b.name, b.total, b.isArea, b.isHeading =
        it.key, it.name, it.total, it.isArea or false, it.heading and true or false
    local on = sideOn(it, view.selected, view.area)
    b.on:SetShown(on)
    b.bar:SetShown(on)
    paintSideIcon(b, it, rail)
    paintSideLabel(b, it, rail)
    b.fold:SetShown(it.kids and not rail or false)
    if it.kids then
        Win.paintFold(b.fold, not it.folded)
    end
    b.rule:SetShown(it.rule and not rail or false)
    if it.heading and view.picker then
        bags.paintFoldAll(b)
    end
    b:Show()
end

local function placeSideButtons(bags, items, fit, view)
    local side = bags.side
    for i = 1, math.max(fit, #bags.sideButtons) do
        local b = bags.sideButtons[i]
        local it = items[i + bags.sideOffset]
        if i <= fit and it then
            b = b or Win.sideButton(bags)
            bags.sideButtons[i] = b
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", side, "TOPLEFT", 0, -28 - view.lead - (i - 1) * SIDE_ROW_H)
            b:SetPoint("TOPRIGHT", side, "TOPRIGHT", 0, -28 - view.lead - (i - 1) * SIDE_ROW_H)
            paintSideButton(bags, b, it, view)
        elseif b then
            b:Hide()
        end
    end
end

local function foldAllStays(bags, picker)
    local row = bags.foldAll.row
    return picker and row and row:IsShown() and row.isHeading
end

function Api.drawSide(bags)
    local side = bags.side
    local rail = bags.isRail()
    side:SetWidth(rail and RAIL_W or SIDE_W)
    paintChevron(bags, rail)
    bags.sideTitle:SetShown(not rail)
    local picker = bags.hasActs and not rail
    function bags.sideArea(key)
        if not bags.hasActs then
            return true
        end
        return not picker and VIEW_LIST[key or false] or false
    end
    local items = sideItems(bags, rail)
    local lead = picker and SIDE_ROW_H or 0
    bags.paintViewPick(picker)
    local fit = math.floor((side:GetHeight() - 30 - lead) / SIDE_ROW_H)
    bags.sideOffset = math.max(0, math.min(bags.sideOffset or 0, #items - fit))
    bags.sideCount = #items
    bags.sideButtons = bags.sideButtons or {}
    local s = Win.state(bags)
    local view = { rail = rail, picker = picker, lead = lead, selected = s.selected, area = s.area }
    placeSideButtons(bags, items, fit, view)
    bags.sideUp:SetShown(bags.sideOffset > 0)
    bags.sideDown:SetShown(bags.sideOffset + fit < #items)
    if bags.foldAll and not foldAllStays(bags, picker) then
        bags.foldAll:Hide()
    end
end

function Api.paintViewPick(bags, on)
    if not on then
        if bags.viewPick then
            bags.viewPick:Hide()
        end
        return
    end
    if not bags.viewPick then
        bags.viewPick = Skin.dropdown(bags.side, SIDE_W - 16, VIEW_CHOICES, function(v)
            local s = Win.state(bags)
            s.area = v ~= "all" and v or nil
            if not Win.db().opts.keepFilter then
                s.selected = nil
            end
            bags.offset = 0
            bags.update()
        end)
        bags.viewPick:SetPoint("TOPLEFT", bags.side, "TOPLEFT", 8, -28 - 4)
        local vp = bags.viewPick
        vp.arrow:Hide()
        vp.chev = Skin.arrow(vp, 12)
        vp.chev.region:SetPoint("RIGHT", vp, "RIGHT", -6, 0)
        vp.menu:HookScript("OnShow", function()
            vp.chev.Point("up")
        end)
        vp.menu:HookScript("OnHide", function()
            vp.chev.Point("down")
        end)
    end
    local area = Win.state(bags).area
    bags.viewPick:SetValue(area or "all")
    local name
    for _, c in ipairs(VIEW_CHOICES) do
        if c[1] == (area or "all") then
            name = c[2]
        end
    end
    if not name then
        for _, n in ipairs(bags.tree or {}) do
            if n.key == area then
                name = n.name
            end
        end
    end
    bags.viewPick.text:SetText(name or "All Items")
    bags.viewPick.chev.Point(bags.viewPick.menu:IsShown() and "up" or "down")
    bags.viewPick:Show()
end

function Win.parents(bags)
    local out = {}
    local function walk(list)
        for _, n in ipairs(list or {}) do
            if not n.pinned and n.children and #n.children > 0 then
                out[#out + 1] = n.key
                walk(n.children)
            end
        end
    end
    walk(bags.tree)
    return out
end

function Api.paintFoldAll(bags, row)
    if not bags.foldAll then
        local b = CreateFrame("Button", nil, bags.side)
        b:SetSize(20, 20)
        b.chev = Skin.arrow(b, 12)
        b.chev.region:SetPoint("CENTER")
        b:SetScript("OnEnter", function(self)
            self.chev.Lit(true)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.chev.dir == "down" and "Fold all categories" or "Unfold all categories")
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function(self)
            self.chev.Lit(false)
            GameTooltip:Hide()
        end)
        b:SetScript("OnClick", function()
            local folds = Win.state(bags).sideFold
            local anyOpen = false
            for _, key in ipairs(Win.parents(bags)) do
                if not folds[key] then
                    anyOpen = true
                end
            end
            for _, key in ipairs(Win.parents(bags)) do
                folds[key] = anyOpen or nil
            end
            bags.drawSide()
        end)
        bags.foldAll = b
    end
    local b = bags.foldAll
    local folds = Win.state(bags).sideFold
    local anyOpen = false
    for _, key in ipairs(Win.parents(bags)) do
        if not folds[key] then
            anyOpen = true
        end
    end
    b.chev.Point(anyOpen and "down" or "right")
    b:ClearAllPoints()
    b:SetPoint("RIGHT", row, "RIGHT", -4, 0)
    b:SetFrameLevel((row:GetFrameLevel() or 1) + 2)
    b.row = row
    b:Show()
end
