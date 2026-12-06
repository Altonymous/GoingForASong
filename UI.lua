local _, ns = ...
local Logic, Skin = ns.Logic, ns.Skin
local db = ns.db

local ui = {}
ns.ui = ui

local W, H = 580, 520
local ROW_H, NROWS = 44, 14
local GREEN, RED = "|cff7fd68a", "|cffff8a8a"

ui.tab = "sell"
ui.sub = "selling"
ui.offset = 0

local function qualityHex(q)
    local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q or 1]
    if not c then return "|cffffffff" end
    return ("|cff%02x%02x%02x"):format(math.floor(c.r * 255 + 0.5), math.floor(c.g * 255 + 0.5), math.floor(c.b * 255 + 0.5))
end

local function nameText(e, withCount)
    local t = qualityHex(e.quality) .. (e.name or ("Item " .. tostring(e.itemID))) .. "|r"
    if withCount and (e.count or 1) > 1 then t = t .. " |cff9d9d9dx" .. e.count .. "|r" end
    return t
end

-- an item that is not in the bags (auto-sell, ignored, warnings lists) shown like a bag entry
function ns.pseudo(itemID)
    local name, link, quality, _, _, _, _, _, _, icon, sellPrice = C_Item.GetItemInfo(itemID)
    if not name then ns.missingInfo = true end
    local ahUnit
    local api = Auctionator and Auctionator.API and Auctionator.API.v1
    if api and api.GetAuctionPriceByItemID then
        local ok, p = pcall(api.GetAuctionPriceByItemID, "GoingForASong", itemID)
        if ok and type(p) == "number" and p > 0 then ahUnit = p end
    end
    return { itemID = itemID, name = name, link = link, quality = quality or 1, icon = icon,
        count = 1, vendorUnit = sellPrice or 0, ahUnit = ahUnit, listOnly = true }
end

local function tagText(e, db_)
    local t = {}
    if e.inSet then t[#t + 1] = "|cff4cff6aSet|r" end
    if e.bound then t[#t + 1] = "|cffff8a1fBound|r" end
    if e.boe then t[#t + 1] = "|cff5cc8ffBoE|r" end
    if db_.auto[e.itemID] then t[#t + 1] = "|cffffe14dAuto|r" end
    return table.concat(t, " ")
end

------------------------------------------------------------------
-- column sets per view: { key, width }, left to right
------------------------------------------------------------------
local VIEWS = {
    sell = { { "flags", 66 }, { "vendor", 88 }, { "ah", 88 }, { "profit", 88 } },
    queue = { { "vendor", 72 }, { "ah", 72 }, { "profit", 92 }, { "sells", 60 }, { "needs", 54 } },
    sold = { { "time", 52 }, { "how", 60 }, { "recv", 108 } },
}
local HEAD = { flags = "Tags", vendor = "Vendor", ah = "AH", profit = "Profit", sells = "Sells", needs = "Needs",
    time = "Time", how = "How", recv = "Received" }
local HEAD_QUEUE = { vendor = "Vendor ea", ah = "AH ea", profit = "Profit ea" }

local function viewFor()
    if ui.tab == "queue" then
        local cols = {}
        for _, c in ipairs(VIEWS.queue) do
            if c[1] ~= "sells" or ns.hasForeverMail() then cols[#cols + 1] = c end
        end
        return cols, "queue"
    elseif ui.tab == "sold" then
        return VIEWS.sold, "sold"
    end
    return VIEWS.sell, "sell"
end

------------------------------------------------------------------
-- building blocks
------------------------------------------------------------------
local function setTip(frame, title, text)
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(title, 1, 0.82, 0)
        if text then GameTooltip:AddLine(text, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end
ui.setTip = setTip

function ui.button(parent, text, w, h, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(w, h or 22)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    Skin.widget("button", b)
    return b
end

function ui.check(parent, text, tipTitle, tipText, get, set)
    local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    c:SetSize(22, 22)
    c.label = Skin.fs(parent, 13, "text", "LEFT")
    c.label:SetPoint("LEFT", c, "RIGHT", 2, 0)
    c.label:SetText(text)
    c:SetScript("OnClick", function(self)
        set(self:GetChecked() and true or false)
        ns.updateUI()
    end)
    c.Refresh = function(self) self:SetChecked(get() and true or false) end
    Skin.widget("check", c)
    c.label:SetWordWrap(false)
    c.label:SetWidth(math.max(40, c.label:GetStringWidth() + 6))
    if tipTitle then setTip(c, tipTitle, tipText) end
    return c
end

function ui.edit(parent, w, get, set, maxLetters)
    local e = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    e:SetSize(w, 20)
    e:SetAutoFocus(false)
    e:SetNumeric(true)
    e:SetMaxLetters(maxLetters or 6)
    e:SetJustifyH("RIGHT")
    e:SetTextInsets(0, 4, 0, 0)
    local function apply(self)
        local v = tonumber(self:GetText())
        if v then set(v) end
        self:Refresh()
        ns.updateUI()
    end
    e:SetScript("OnEnterPressed", function(self) apply(self); self:ClearFocus() end)
    e:SetScript("OnEditFocusLost", apply)
    e:SetScript("OnEscapePressed", function(self) self:Refresh(); self:ClearFocus() end)
    e.Refresh = function(self) self:SetText(tostring(get())) end
    Skin.widget("edit", e)
    return e
end

-- one shared menu for every dropdown
local function ensureMenu()
    if ui.menu then return ui.menu end
    local m = CreateFrame("Frame", nil, UIParent)
    m:SetFrameStrata("FULLSCREEN_DIALOG")
    m:EnableMouse(true)
    m.bg = Skin.tex(m, "BACKGROUND", "field")
    m.bg:SetAllPoints()
    Skin.border(m)
    m.items = {}
    m:Hide()
    m:SetScript("OnHide", function(self) self.owner = nil end)
    ui.menu = m
    return m
end

function ui.dropdown(parent, w, choices, get, set)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 22)
    b.bg = Skin.tex(b, "BACKGROUND", "field")
    b.bg:SetAllPoints()
    Skin.border(b)
    b.label = Skin.fs(b, 13, "text", "LEFT")
    b.label:SetPoint("LEFT", 6, 0)
    b.label:SetPoint("RIGHT", -16, 0)
    b.label:SetWordWrap(false)
    b.label:SetMaxLines(1)
    b.arrow = Skin.fs(b, 11, "dim", "RIGHT")
    b.arrow:SetPoint("RIGHT", -5, 0)
    b.arrow:SetText("v")
    b.Refresh = function(self)
        local cur = get()
        for _, c in ipairs(choices()) do
            if c.value == cur then self.label:SetText(c.label) return end
        end
        self.label:SetText("")
    end
    b:SetScript("OnClick", function(self)
        local m = ensureMenu()
        if m:IsShown() and m.owner == self then m:Hide() return end
        local list = choices()
        for i, c in ipairs(list) do
            local it = m.items[i]
            if not it then
                it = CreateFrame("Button", nil, m)
                it:SetHeight(22)
                it.hl = it:CreateTexture(nil, "HIGHLIGHT")
                it.hl:SetAllPoints()
                it.hl:SetColorTexture(1, 1, 1, 0.1)
                it.text = Skin.fs(it, 13, "text", "LEFT")
                it.text:SetPoint("LEFT", 8, 0)
                m.items[i] = it
            end
            it:ClearAllPoints()
            it:SetPoint("TOPLEFT", m, "TOPLEFT", 1, -1 - (i - 1) * 22)
            it:SetPoint("TOPRIGHT", m, "TOPRIGHT", -1, -1 - (i - 1) * 22)
            it.text:SetText(c.label .. (c.value == get() and "  *" or ""))
            it.text:SetAlpha(c.disabled and 0.4 or 1)
            it:SetScript("OnClick", function()
                if c.disabled then return end
                set(c.value)
                m:Hide()
                self:Refresh()
                ns.updateUI()
            end)
            it:Show()
        end
        for i = #list + 1, #m.items do m.items[i]:Hide() end
        m:SetSize(w, #list * 22 + 2)
        m:ClearAllPoints()
        m:SetPoint("TOPLEFT", self, "BOTTOMLEFT", 0, 0)
        m.owner = self
        m:Show()
    end)
    return b
end

function ui.money(parent, get, set)
    local box = CreateFrame("Frame", nil, parent)
    box:SetSize(190, 22)
    local parts = {}
    local units = { { "g", 10000, 5 }, { "s", 100, 2 }, { "c", 1, 2 } }
    local x = 0
    for i, u in ipairs(units) do
        local e = ui.edit(box, i == 1 and 52 or 34, function()
            local g, s, c = Logic.splitCopper(get())
            return ({ g, s, c })[i]
        end, function(v)
            local g, s, c = Logic.splitCopper(get())
            local t = { g, s, c }
            t[i] = v
            set(Logic.toCopper(t[1], t[2], t[3]))
        end, u[3])
        e:SetPoint("LEFT", box, "LEFT", x, 0)
        local l = Skin.fs(box, 13, "dim", "LEFT")
        l:SetPoint("LEFT", e, "RIGHT", 3, 0)
        l:SetText(u[1])
        x = x + e:GetWidth() + 18
        parts[i] = e
    end
    box.Refresh = function() for _, e in ipairs(parts) do e:Refresh() end end
    box.parts = parts
    return box
end

------------------------------------------------------------------
-- the window
------------------------------------------------------------------
local TABS = { { "sell", "Sell" }, { "queue", "Queue" }, { "sold", "Sold" }, { "options", "Options" } }
local SUBS = { { "selling", "Selling" }, { "ignored", "Ignored" },
    { "queueopt", "Queue" }, { "warnings", "Warnings" }, { "display", "Display" } }

local function makeTab(parent, label, onClick)
    local b = CreateFrame("Button", nil, parent)
    b.minW, b.pad = 70, 30
    b.bgOff = Skin.tex(b, "BACKGROUND", "tabOff")
    b.bgOff:SetAllPoints()
    b.bgOn = Skin.tex(b, "BACKGROUND", "tabOn")
    b.bgOn:SetAllPoints()
    b.under = Skin.tex(b, "OVERLAY", "accent")
    b.under:SetPoint("BOTTOMLEFT")
    b.under:SetPoint("BOTTOMRIGHT")
    b.under:SetHeight(2)
    b.label = Skin.fs(b, 13, "text", "CENTER")
    b.label:SetPoint("CENTER")
    b:SetScript("OnClick", onClick)
    b.SetOn = function(self, on)
        self.bgOn:SetShown(on)
        self.under:SetShown(on)
        self.bgOff:SetShown(not on)
    end
    b.SetLabel = function(self, t)
        self.label:SetText(t)
        self:SetWidth(math.max(self.minW or 60, self.label:GetStringWidth() + (self.pad or 22)))
    end
    return b
end

local function layoutTabs(buttons, y, x0, fill)
    local total, gap = 0, 4
    local shown = {}
    for _, b in ipairs(buttons) do
        if b:IsShown() then shown[#shown + 1] = b; total = total + b:GetWidth() + gap end
    end
    local room = W - 2 * x0
    local scale = (total > room or fill) and room / total or 1
    local x = x0
    for _, b in ipairs(shown) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", ui.frame, "TOPLEFT", x, y)
        b:SetHeight(22)
        local w = math.floor(b:GetWidth() * scale)
        b:SetWidth(w)
        x = x + w + gap * scale
    end
end

-- icon look follows EllesmereUI Bags when it is loaded: its slot size, icon zoom and count font size
local function bagsProfile()
    local E = _G.EllesmereUI
    return E and E._bagsDB and E._bagsDB.profile
end

function ui.iconSize()
    local p = bagsProfile()
    local s = p and tonumber(p.bagSlotSize)
    if s then return math.min(math.max(s, 24), 56) end
    return 34
end

local function makeIconBox(row)
    local sz = ui.iconSize()
    local p = bagsProfile()
    local zoom = p and tonumber(p.bagItemIconZoom) or 0.08
    local box = CreateFrame("Frame", nil, row)
    box:SetSize(sz, sz)
    box:SetPoint("LEFT", row, "LEFT", 6, 0)
    box.edge = {}
    for i = 1, 4 do box.edge[i] = box:CreateTexture(nil, "OVERLAY") end
    box.edge[1]:SetPoint("TOPLEFT"); box.edge[1]:SetPoint("TOPRIGHT"); box.edge[1]:SetHeight(1)
    box.edge[2]:SetPoint("BOTTOMLEFT"); box.edge[2]:SetPoint("BOTTOMRIGHT"); box.edge[2]:SetHeight(1)
    box.edge[3]:SetPoint("TOPLEFT"); box.edge[3]:SetPoint("BOTTOMLEFT"); box.edge[3]:SetWidth(1)
    box.edge[4]:SetPoint("TOPRIGHT"); box.edge[4]:SetPoint("BOTTOMRIGHT"); box.edge[4]:SetWidth(1)
    box.tex = box:CreateTexture(nil, "ARTWORK")
    box.tex:SetPoint("TOPLEFT", 1, -1)
    box.tex:SetPoint("BOTTOMRIGHT", -1, 1)
    box.tex:SetTexCoord(zoom, 1 - zoom, zoom, 1 - zoom)
    box.count = box:CreateFontString(nil, "OVERLAY")
    box.count:SetPoint("BOTTOMRIGHT", -2, 2)
    box.count:SetTextColor(1, 1, 1)
    local E = _G.EllesmereUI
    local size = p and tonumber(p.bagCountFontSize) or 11
    if E and E.ApplyIconTextFont then
        E.ApplyIconTextFont(box.count, E.GetFontPath and E.GetFontPath("bags") or STANDARD_TEXT_FONT, size, "bags")
    else
        box.count:SetFont(STANDARD_TEXT_FONT, size, "OUTLINE")
    end
    function box:Set(icon, quality, count)
        self.tex:SetTexture(icon or 134400)
        local c = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality or 1]
        local r, g, b = 0.7, 0.7, 0.7
        if c and (quality or 1) >= 2 then r, g, b = c.r, c.g, c.b elseif (quality or 1) == 0 then r, g, b = 0.45, 0.45, 0.45 end
        for _, e in ipairs(self.edge) do e:SetColorTexture(r, g, b, 1) end
        self.count:SetText((count or 1) > 1 and count or "")
    end
    return box
end

local function makeRow(i)
    local r = CreateFrame("Button", nil, ui.rowArea)
    r:SetHeight(ROW_H)
    r:SetPoint("TOPLEFT", ui.rowArea, "TOPLEFT", 0, -(i - 1) * ROW_H)
    r:SetPoint("TOPRIGHT", ui.rowArea, "TOPRIGHT", 0, -(i - 1) * ROW_H)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
    r:EnableMouseWheel(true)
    r.bg = Skin.tex(r, "BACKGROUND", (i % 2 == 0) and "rowA" or "rowB")
    r.bg:SetAllPoints()
    r.setBg = Skin.tex(r, "BACKGROUND", "setrow")
    r.setBg:SetAllPoints()
    r.setBar = r:CreateTexture(nil, "ARTWORK")
    r.setBar:SetColorTexture(0.3, 1, 0.4, 1)
    r.setBar:SetPoint("TOPLEFT")
    r.setBar:SetPoint("BOTTOMLEFT")
    r.setBar:SetWidth(2)
    r.hdrBg = Skin.tex(r, "BACKGROUND", "header")
    r.hdrBg:SetAllPoints()
    r.hl = r:CreateTexture(nil, "HIGHLIGHT")
    r.hl:SetAllPoints()
    r.hl:SetColorTexture(1, 1, 1, 0.07)
    r.icon = makeIconBox(r)
    r.name = Skin.fs(r, 13, "text", "LEFT")
    r.name:SetWordWrap(false)
    r.cells = {}
    for c = 1, 6 do
        r.cells[c] = { main = Skin.fs(r, 12, "text", "RIGHT"), sub = Skin.fs(r, 10, "dim", "RIGHT") }
    end
    r:SetScript("OnClick", function(self, button) ui.onRowClick(self, button) end)
    r:SetScript("OnEnter", function(self) ui.rowTip(self) end)
    r:SetScript("OnLeave", function() GameTooltip:Hide() end)
    r:SetScript("OnMouseWheel", function(_, delta) ui.scroll(-delta) end)
    return r
end

function ui.build()
    if ui.frame then return end
    Skin.detect()
    ROW_H = ui.iconSize() + 10
    local f = CreateFrame("Frame", "GoingForASongFrame", UIParent)
    ui.frame = f
    f:SetSize(W, H)
    f:SetFrameStrata("HIGH")
    f:EnableMouse(true)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta) ui.scroll(-delta) end)
    f.bg = Skin.tex(f, "BACKGROUND", "bg")
    f.bg:SetAllPoints()
    Skin.border(f)
    f.title = Skin.fs(f, 14, "accent", "CENTER")
    f.title:SetPoint("TOP", 0, -6)
    f.title:SetText("Going for a Song")

    ui.tabButtons = {}
    for _, t in ipairs(TABS) do
        local key = t[1]
        local b = makeTab(f, t[2], function() ui.setTab(key) end)
        b:SetLabel(t[2])
        b.key = key
        ui.tabButtons[#ui.tabButtons + 1] = b
    end
    ui.subButtons = {}
    for _, s in ipairs(SUBS) do
        local key = s[1]
        local b = makeTab(f, s[2], function() ui.setSub(key) end)
        b.minW, b.pad = 0, 24
        b:SetLabel(s[2])
        b.key = key
        ui.subButtons[#ui.subButtons + 1] = b
    end

    ui.content = CreateFrame("Frame", nil, f)
    ui.content:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -56)
    ui.content:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 34)
    ui.content:EnableMouseWheel(true)
    ui.content:SetScript("OnMouseWheel", function(_, delta) ui.scroll(-delta) end)

    ui.colsBar = CreateFrame("Frame", nil, ui.content)
    ui.colsBar:SetHeight(18)
    ui.colsBar.bg = Skin.tex(ui.colsBar, "BACKGROUND", "header")
    ui.colsBar.bg:SetAllPoints()
    ui.colsBar.item = Skin.fs(ui.colsBar, 11, "dim", "LEFT")
    ui.colsBar.item:SetPoint("LEFT", 8, 0)
    ui.colsBar.item:SetText("Item")
    ui.colsBar.cells = {}
    for c = 1, 6 do ui.colsBar.cells[c] = Skin.fs(ui.colsBar, 11, "dim", "RIGHT") end

    ui.stripArea = CreateFrame("Frame", nil, ui.content)
    ui.rowArea = CreateFrame("Frame", nil, ui.content)
    ui.queueOffPanel = CreateFrame("Frame", nil, ui.content)
    ui.queueOffPanel:SetAllPoints()
    ui.queueOffPanel:Hide()
    local qMsg = Skin.fs(ui.queueOffPanel, 13, "text", "CENTER")
    qMsg:SetPoint("TOP", 0, -70)
    qMsg:SetWidth(W - 100)
    qMsg:SetText("The queue rule is off, so nothing is queued.\n\nWhen it is on, this tab lists the items that earn little extra on the AH, so you can sell them to the vendor in one click.")
    ui.queueOnBtn = ui.button(ui.queueOffPanel, "Turn on the queue rule", 200, 26, function()
        db().opts.queueOn = true
        ns.updateUI()
    end)
    ui.queueOnBtn:SetPoint("TOP", qMsg, "BOTTOM", 0, -24)
    setTip(ui.queueOnBtn, "Turn on the queue rule", "Turns on the same setting as Options, Queue. You can change the profit limit and other rules there.")
    ui.rows = {}
    for i = 1, NROWS do ui.rows[i] = makeRow(i) end

    -- footer
    ui.footer = CreateFrame("Frame", nil, f)
    ui.footer:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 1)
    ui.footer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
    ui.footer:SetHeight(32)
    ui.footer.bg = Skin.tex(ui.footer, "BACKGROUND", "header")
    ui.footer.bg:SetAllPoints()
    ui.footL = Skin.fs(ui.footer, 12, "text", "LEFT")
    ui.footL:SetPoint("LEFT", 8, 0)
    ui.footM = Skin.fs(ui.footer, 12, "text", "RIGHT")
    ui.footM:SetPoint("RIGHT", -8, 0)
    ui.sellAll = ui.button(ui.footer, "Sell All", 96, 22, function() ns.sellQueue() end)
    ui.sellAll:SetPoint("RIGHT", -6, 0)
    ui.sellAll.tipTitle = "Sell All"
    setTip(ui.sellAll, "Sell All", "Sells every item in the Queue. If some items need a check, a window lists them first.")
    ui.clearBtn = ui.button(ui.footer, "Clear history", 110, 22, function(self)
        if self.armed then
            db().sold = {}
            self.armed = false
            self:SetText("Clear history")
            ns.updateUI()
        else
            self.armed = true
            self:SetText("Click again")
            C_Timer.After(4, function() self.armed = false; self:SetText("Clear history") end)
        end
    end)
    ui.clearBtn:SetPoint("RIGHT", -6, 0)
    setTip(ui.clearBtn, "Clear history", "Removes every record from the Sold tab. Click twice to confirm.")

    f:SetScript("OnHide", function() if ui.menu then ui.menu:Hide() end end)
    f:Hide()
    if ns.buildOptions then ns.buildOptions(ui) end
    ui.setTab(ui.startTab and ui.startTab() or "sell", true)
end

function ui.startTab()
    local o = db().opts
    local pick = o.openOn == "last" and db().lastTab or o.openOn
    if pick ~= "sell" and pick ~= "queue" and pick ~= "sold" and pick ~= "options" then pick = "sell" end
    return pick
end

function ui.setTab(key, silent)
    ui.tab = key
    ui.offset = 0
    ui.manage = false
    if key ~= "options" then db().lastTab = key end
    if not silent then ns.updateUI() end
end

function ui.setSub(key)
    ui.sub = key
    ui.offset = 0
    ui.manage = false
    ns.updateUI()
end

function ui.scroll(step)
    ui.offset = math.max(0, ui.offset + step)
    ns.updateUI()
end

-- one scale for the whole window; the height is divided by it so the window keeps the vendor window's height
function ui.applyScale()
    local scale = tonumber(db().opts.windowScale) or 1
    ui.frame:SetScale(scale)
    local h = MerchantFrame:GetHeight()
    local base = (type(h) == "number" and h > 300) and math.min(math.max(h, 520), 600) or H
    ui.frame:SetHeight(base / scale)
    ui.appliedScale = scale
end

-- profession windows that would otherwise sit under this window
local CRAFT_FRAMES = { "ProfessionsFrame", "TradeSkillFrame", "CraftFrame" }
local SIDE_TABS = 64
local craftHooked = {}

local function inParentUnits(frame, edge)
    local v = frame[edge](frame)
    if not v then return nil end
    return v * frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
end

-- beside the vendor window, or past the end of an open profession window when there is room
function ui.anchor()
    if not ui.frame or not MerchantFrame then return end
    for _, name in ipairs(CRAFT_FRAMES) do
        local fr = _G[name]
        if fr and not craftHooked[name] then
            craftHooked[name] = true
            fr:HookScript("OnShow", function() ui.anchor() end)
            fr:HookScript("OnHide", function() ui.anchor() end)
        end
    end
    local left = inParentUnits(MerchantFrame, "GetRight")
    local top = inParentUnits(MerchantFrame, "GetTop")
    if not (left and top) then return end
    left = left + 4 * MerchantFrame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    for _, name in ipairs(CRAFT_FRAMES) do
        local fr = _G[name]
        if fr and fr:IsShown() then
            local right = inParentUnits(fr, "GetRight")
            if right and right > left then left = right + SIDE_TABS end
        end
    end
    local scale = ui.frame:GetScale() or 1
    local needed = ui.frame:GetWidth() * scale
    if left + needed > UIParent:GetWidth() then
        left = inParentUnits(MerchantFrame, "GetRight") + 4
    end
    ui.frame:ClearAllPoints()
    ui.frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left / scale, top / scale)
end

function ns.showUI()
    ui.build()
    ui.applyScale()
    ui.anchor()
    ui.setTab(ui.startTab(), true)
    ui.frame:Show()
    ns.updateUI()
end

function ns.hideUI()
    if ui.frame then ui.frame:Hide() end
    if ui.modal then ui.modal:Hide() end
end

------------------------------------------------------------------
-- data for each view
------------------------------------------------------------------
local function dayKey(t) return date("%Y-%m-%d", t) end
local function dayLabel(k) return k end

local function addGrouped(out, entries, kind)
    local mode = ns.groupMode()
    if mode == "eui" then
        local collapsed = db().collapsed
        for _, g in ipairs(Logic.groupByCategory(entries, ns.categoryNames(), db().opts.hideEmpty)) do
            local total = Logic.sum(g.items)
            out[#out + 1] = { kind = "header", title = g.name, key = g.name,
                right = ("%d %s - %s"):format(#g.items, #g.items == 1 and "item" or "items", Logic.money(total)), collapsed = collapsed[g.name] }
            if not collapsed[g.name] then
                for _, e in ipairs(g.items) do out[#out + 1] = { kind = kind, e = e } end
            end
        end
    else
        for _, e in ipairs(entries) do out[#out + 1] = { kind = kind, e = e } end
    end
end

local function listFrom(map)
    local ids = {}
    for id in pairs(map) do ids[#ids + 1] = id end
    table.sort(ids)
    local out = {}
    for _, id in ipairs(ids) do out[#out + 1] = { kind = "list", e = ns.pseudo(id) } end
    return out
end

function ui.listMode()
    if ui.tab ~= "options" then return nil end
    if ui.sub == "selling" then return "auto" end
    if ui.sub == "ignored" then return "ignored" end
    if ui.sub == "warnings" and ui.manage then return "noask" end
    return nil
end

function ui.buildData()
    local d = db()
    local out = {}
    if ui.tab == "sell" then
        addGrouped(out, Logic.sellList(ns.entries, d), "item")
    elseif ui.tab == "queue" then
        addGrouped(out, ns.queue(), "queueitem")
    elseif ui.tab == "sold" then
        for _, g in ipairs(Logic.soldGroups(d, ns.session, time(), dayKey, dayLabel)) do
            out[#out + 1] = { kind = "header", title = g.title, key = "sold:" .. g.key,
                right = ("%d %s - %s"):format(g.count, g.count == 1 and "item" or "items", Logic.money(g.total)) }
            for _, r in ipairs(g.items) do out[#out + 1] = { kind = "sold", r = r } end
        end
    else
        local lm = ui.listMode()
        if lm == "auto" then out = listFrom(d.auto)
        elseif lm == "ignored" then out = listFrom(d.ignore)
        elseif lm == "noask" then out = listFrom(d.noAsk) end
    end
    return out
end

------------------------------------------------------------------
-- filling the rows
------------------------------------------------------------------
local function setCell(cell, main, sub, x, w, twoLine)
    cell.main:ClearAllPoints()
    cell.sub:ClearAllPoints()
    cell.main:SetWidth(w)
    cell.sub:SetWidth(w)
    if sub and sub ~= "" then
        local top = math.floor(ROW_H / 2) - 15
        cell.main:SetPoint("TOPRIGHT", cell.row, "TOPRIGHT", x, -top)
        cell.sub:SetPoint("TOPRIGHT", cell.row, "TOPRIGHT", x, -top - 16)
    else
        cell.main:SetPoint("RIGHT", cell.row, "RIGHT", x, 0)
    end
    cell.main:SetText(main or "")
    cell.sub:SetText(sub or "")
end

local function signed(d)
    return (d >= 0 and GREEN .. "+" or RED) .. Logic.money(math.floor(d + 0.5)) .. "|r"
end

local function cellValues(key, e, kind)
    local d, o = db(), db().opts
    if key == "flags" then return tagText(e, d), "" end
    if key == "vendor" then
        if kind == "queueitem" then return Logic.money(e.vendorUnit), "" end
        return Logic.money(e.vendorUnit * e.count), e.count > 1 and (Logic.money(e.vendorUnit) .. " ea") or ""
    end
    if key == "ah" then
        if not e.ahUnit then return Logic.money(nil), "" end
        if kind == "queueitem" then return Logic.money(e.ahUnit), "" end
        return Logic.money(e.ahUnit * e.count), e.count > 1 and (Logic.money(e.ahUnit) .. " ea") or ""
    end
    if key == "profit" then
        local p = Logic.profitEa(e, o)
        if not p then return Logic.money(nil), "" end
        if kind == "queueitem" then
            return signed(p), e.count > 1 and (signed(p * e.count) .. " total") or ""
        end
        return signed(p * e.count), e.count > 1 and (signed(p) .. " ea") or ""
    end
    if key == "needs" then
        local n = Logic.needPct(e, o)
        return n and (n .. "%") or "|cff888888-|r", ""
    end
    if key == "sells" then
        local s = ns.sellsFor(e)
        if not (s and s.total > 0) then return "|cff888888-|r", "no sales yet" end
        local pct = math.floor(100 * s.sold / s.total + 0.5)
        local need = Logic.needPct(e, o)
        local color = need and (pct >= need and GREEN or RED) or ""
        return color .. pct .. "%|r", s.sold .. "/" .. s.total
    end
    return "", ""
end

local function fillItemRow(row, rec, cols, view)
    local e = rec.e
    row.hdrBg:Hide()
    row.icon:Show()
    row.icon:Set(e.icon, e.quality, e.count)
    row.name:SetText(nameText(e))
    row.setBg:SetShown(e.inSet and true or false)
    row.setBar:SetShown(e.inSet and true or false)
    row.bg:Show()
    for c, col in ipairs(cols) do
        local main, sub = cellValues(col[1], e, rec.kind == "list" and "item" or rec.kind)
        local cell = row.cells[c]
        cell.main:Show()
        cell.sub:Show()
        setCell(cell, main, sub, cell.x, col[2])
    end
    for c = #cols + 1, #row.cells do row.cells[c].main:Hide(); row.cells[c].sub:Hide() end
end

local function fillSoldRow(row, rec, cols)
    local r = rec.r
    row.bg:Show()
    row.hdrBg:Hide()
    row.icon:Show()
    row.icon:Set(r.icon, r.quality, r.count)
    row.setBg:Hide()
    row.setBar:Hide()
    local text = nameText({ name = r.name, quality = r.quality, itemID = r.itemID })
    if r.back then text = "|cff888888" .. (r.name or "Item") .. "|r" end
    row.name:SetText(text)
    for c, col in ipairs(cols) do
        local cell = row.cells[c]
        local k, main, sub = col[1], "", ""
        if k == "time" then main = date("%H:%M", r.t)
        elseif k == "how" then main = r.how or ""
        elseif k == "recv" then
            if r.back then
                main = "|cff888888" .. Logic.plainMoney(r.total) .. "|r"
                sub = "bought back " .. date("%H:%M", r.back)
            else
                main = Logic.money(r.total)
            end
        end
        cell.main:Show()
        cell.sub:Show()
        setCell(cell, main, sub, cell.x, col[2])
    end
    for c = #cols + 1, #row.cells do row.cells[c].main:Hide(); row.cells[c].sub:Hide() end
end

local function fillHeaderRow(row, rec)
    row.bg:Hide()
    row.hdrBg:ClearAllPoints()
    row.hdrBg:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.hdrBg:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    row.hdrBg:SetHeight(26)
    row.hdrBg:Show()
    row.setBg:Hide()
    row.setBar:Hide()
    row.icon:Hide()
    row.name:SetText("|cffffd100" .. (rec.collapsed and "+ " or "") .. rec.title .. "|r")
    for _, cell in ipairs(row.cells) do cell.main:Hide(); cell.sub:Hide() end
    local c1 = row.cells[1]
    c1.main:Show()
    c1.sub:Hide()
    c1.main:ClearAllPoints()
    c1.main:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    c1.main:SetWidth(240)
    c1.main:SetText("|cffb9a97f" .. (rec.right or "") .. "|r")
end

local function layoutCols(cols)
    local x = -8
    local total = 8
    for c = #cols, 1, -1 do
        local cell = ui.rows[1].cells[c]
        for _, row in ipairs(ui.rows) do
            row.cells[c].row = row
            row.cells[c].x = x
        end
        x = x - cols[c][2] - 4
        total = total + cols[c][2] + 4
    end
    for _, row in ipairs(ui.rows) do
        row.name:ClearAllPoints()
        row.name:SetPoint("LEFT", row, "LEFT", ui.iconSize() + 16, 0)
        row.name:SetWidth(W - ui.iconSize() - 22 - total - 6)
    end
    -- header labels over the same columns
    local hx = -8
    for c = #cols, 1, -1 do
        local fsx = ui.colsBar.cells[c]
        fsx:ClearAllPoints()
        fsx:SetPoint("RIGHT", ui.colsBar, "RIGHT", hx, 0)
        fsx:SetWidth(cols[c][2])
        fsx:SetText((ui.tab == "queue" and HEAD_QUEUE[cols[c][1]]) or HEAD[cols[c][1]] or "")
        fsx:Show()
        hx = hx - cols[c][2] - 4
    end
    for c = #cols + 1, #ui.colsBar.cells do ui.colsBar.cells[c]:Hide() end
end

local function scanText()
    local t = db().lastScan
    if not t then return "|cff999999Last AH scan: no scan seen yet|r" end
    local secs = time() - t
    local r, g, b = Logic.agoColor(secs)
    return ("Last AH scan: |cff%02x%02x%02x%s|r"):format(math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5), Logic.ago(secs))
end

function ui.updateTabs()
    local o = db().opts
    for _, b in ipairs(ui.tabButtons) do
        if b.key == "queue" then
            local n = o.queueOn and #ns.queue() or 0
            b:SetLabel("Queue" .. (o.queueOn and (" (" .. n .. ")") or ""))
        end
        b:SetOn(b.key == ui.tab)
    end
    layoutTabs(ui.tabButtons, -28, 8)
    local subShown = ui.tab == "options"
    for _, b in ipairs(ui.subButtons) do
        b:SetShown(subShown)
        b:SetOn(b.key == ui.sub)
        if b.key == "ignored" then b:SetLabel("Ignored (" .. Logic.count(db().ignore) .. ")") end
    end
    if subShown then layoutTabs(ui.subButtons, -56, 8, true) end
end

function ns.updateUI()
    if not (ui.frame and ui.frame:IsShown()) then return end
    if ui.appliedScale ~= (tonumber(db().opts.windowScale) or 1) then ui.applyScale() end
    ui.anchor()
    ui.updateTabs()
    local d = db()
    local isOptions = ui.tab == "options"
    local lm = ui.listMode()
    local queueOff = ui.tab == "queue" and not d.opts.queueOn
    local showList = ((not isOptions) or lm ~= nil) and not queueOff
    ui.queueOffPanel:SetShown(queueOff)
    ui.content:ClearAllPoints()
    ui.content:SetPoint("TOPLEFT", ui.frame, "TOPLEFT", 1, isOptions and -84 or -56)
    ui.content:SetPoint("BOTTOMRIGHT", ui.frame, "BOTTOMRIGHT", -1, 34)

    if ui.panels then
        for key, p in pairs(ui.panels) do p:SetShown(isOptions and ui.sub == key and (not lm or key == "selling")) end
        if ui.strips then
            for key, s in pairs(ui.strips) do s:SetShown(lm == "noask" and key == "manage") end
        end
        if ui.refreshOptions then ui.refreshOptions() end
    end

    ui.colsBar:SetShown(showList)
    for _, r in ipairs(ui.rows) do r:SetShown(false) end
    ui.footL:SetText("")
    ui.footM:SetText("")
    ui.sellAll:Hide()
    ui.clearBtn:Hide()

    if showList then
        local cols, view = viewFor()
        if lm then cols = VIEWS.sell end
        layoutCols(cols)
        local stripH = lm == "noask" and 30 or lm == "auto" and (ui.sellingHeight or 180) or 0
        ui.stripArea:ClearAllPoints()
        ui.stripArea:SetPoint("TOPLEFT", ui.content, "TOPLEFT", 0, 0)
        ui.stripArea:SetPoint("TOPRIGHT", ui.content, "TOPRIGHT", 0, 0)
        ui.stripArea:SetHeight(math.max(1, stripH))
        ui.colsBar:ClearAllPoints()
        ui.colsBar:SetPoint("TOPLEFT", ui.content, "TOPLEFT", 0, -stripH)
        ui.colsBar:SetPoint("TOPRIGHT", ui.content, "TOPRIGHT", 0, -stripH)
        ui.rowArea:ClearAllPoints()
        ui.rowArea:SetPoint("TOPLEFT", ui.content, "TOPLEFT", 0, -stripH - 18)
        ui.rowArea:SetPoint("TOPRIGHT", ui.content, "TOPRIGHT", 0, -stripH - 18)
        ui.rowArea:SetHeight(NROWS * ROW_H)

        local data = ui.buildData()
        local top = isOptions and 84 or 56
        local maxRows = math.min(NROWS, math.floor((ui.frame:GetHeight() - top - 34 - stripH - 18) / ROW_H))
        if maxRows < 1 then maxRows = 1 end
        ui.offset = math.min(ui.offset, math.max(0, #data - maxRows))
        for i = 1, NROWS do
            local row = ui.rows[i]
            local rec = data[ui.offset + i]
            if rec and i <= maxRows then
                row.rec = rec
                row:Show()
                if rec.kind == "header" then fillHeaderRow(row, rec)
                elseif rec.kind == "sold" then fillSoldRow(row, rec, cols)
                else fillItemRow(row, rec, cols, view) end
            else
                row.rec = nil
            end
        end

        -- footer
        if ui.tab == "sell" then
            local list = Logic.sellList(ns.entries, d)
            ui.footL:SetText(("Sellable: %d items, %s"):format(#list, Logic.money(Logic.sum(list))))
            ui.footM:SetText(scanText())
        elseif ui.tab == "queue" then
            local q = ns.queue()
            ui.footL:SetText(("%d items, %s"):format(#q, Logic.money(Logic.sum(q))))
            ui.footM:ClearAllPoints()
            ui.footM:SetPoint("RIGHT", ui.sellAll, "LEFT", -10, 0)
            ui.footM:SetText(scanText())
            ui.sellAll:SetText("Sell All (" .. #q .. ")")
            ui.sellAll:SetEnabled(#q > 0)
            ui.sellAll:Show()
        elseif ui.tab == "sold" then
            local n, total = 0, 0
            for _, r in ipairs(d.sold) do
                if r.session == ns.session and not r.back then n, total = n + 1, total + (r.total or 0) end
            end
            ui.footL:SetText(("Sold this session: %d items, %s"):format(n, Logic.money(total)))
            ui.clearBtn:Show()
        else
            local n = lm == "auto" and Logic.count(d.auto) or lm == "ignored" and Logic.count(d.ignore) or Logic.count(d.noAsk)
            ui.footL:SetText(n .. " items")
            ui.footM:SetText("|cff999999Click a row to remove it.|r")
        end
        if ui.tab ~= "queue" then
            ui.footM:ClearAllPoints()
            ui.footM:SetPoint("RIGHT", -8, 0)
        end
    end
end

------------------------------------------------------------------
-- clicks and tooltips
------------------------------------------------------------------
function ui.onRowClick(row, button)
    local rec = row.rec
    if not rec then return end
    local d = db()
    if rec.kind == "header" then
        if rec.key and not rec.key:find("^sold:") and button == "LeftButton" then
            d.collapsed[rec.key] = not d.collapsed[rec.key] or nil
            ns.updateUI()
        end
        return
    end
    if rec.kind == "list" then
        local lm = ui.listMode()
        if lm == "auto" then Logic.setAuto(d, rec.e.itemID, false)
        elseif lm == "ignored" then Logic.setIgnored(d, rec.e.itemID, false)
        elseif lm == "noask" then d.noAsk[rec.e.itemID] = nil end
        ns.updateUI()
        return
    end
    if rec.kind == "item" or rec.kind == "queueitem" then
        local e = rec.e
        local action = Logic.clickAction(d.opts, button)
        if action == "sell" then
            ns.requestSell(e, rec.kind == "queueitem" and "Queue" or "Click")
        elseif action == "ignore" then
            Logic.setIgnored(d, e.itemID, true)
            ns.updateUI()
        elseif action == "auto" then
            if e.inSet then
                print("Going for a Song: " .. (e.name or "That item") .. " is in an equipment set, so it cannot be added to the auto-sell list.")
            else
                Logic.setAuto(d, e.itemID, true)
                ns.updateUI()
            end
        end
    end
end

function ui.rowTip(row)
    local rec = row.rec
    if not rec or rec.kind == "header" then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    local e = rec.e
    if rec.kind == "sold" then
        local r = rec.r
        if r.link then GameTooltip:SetHyperlink(r.link) else GameTooltip:SetText(r.name or "Sold item") end
        GameTooltip:Show()
        return
    end
    if e.bag and e.slot then GameTooltip:SetBagItem(e.bag, e.slot)
    elseif e.link then GameTooltip:SetHyperlink(e.link)
    else GameTooltip:SetText(e.name or ("Item " .. e.itemID)) end
    GameTooltip:AddLine(" ")
    if rec.kind == "list" then
        GameTooltip:AddLine("|cffffd100Click|r remove from this list", 0.7, 0.85, 1)
    else
        for _, b in ipairs({ { "LeftButton", "Left-click" }, { "RightButton", "Right-click" }, { "MiddleButton", "Middle-click" } }) do
            local action = Logic.clickAction(db().opts, b[1])
            for _, a in ipairs(Logic.CLICK_ACTIONS) do
                if a.value == action and a.tip then
                    GameTooltip:AddLine("|cffffd100" .. b[2] .. "|r " .. a.tip, 0.7, 0.85, 1)
                end
            end
        end
        local w = Logic.warnings(e, db())
        if #w > 0 then GameTooltip:AddLine("Selling this item asks first.", 1, 0.6, 0.2) end
        local tags = {}
        if e.inSet then tags[#tags + 1] = "|cff4cff6aSet|r: in an equipment set" .. ((e.setNames and e.setNames ~= "") and (" (" .. e.setNames .. ")") or "") end
        if e.bound then tags[#tags + 1] = "|cffff8a1fBound|r: soulbound" end
        if e.boe then tags[#tags + 1] = "|cff5cc8ffBoE|r: bind on equip" end
        if db().auto[e.itemID] then tags[#tags + 1] = "|cffffe14dAuto|r: on the Auto-Sell list" end
        for _, t in ipairs(tags) do GameTooltip:AddLine(t, 0.8, 0.8, 0.8) end
    end
    GameTooltip:Show()
end

------------------------------------------------------------------
-- confirmation windows
------------------------------------------------------------------
local function buildModal()
    if ui.modal then return ui.modal end
    local m = CreateFrame("Frame", "GoingForASongConfirm", UIParent)
    m:SetSize(420, 200)
    m:SetFrameStrata("DIALOG")
    m:SetToplevel(true)
    m:EnableMouse(true)
    m.bg = Skin.tex(m, "BACKGROUND", "bg")
    m.bg:SetAllPoints()
    Skin.border(m, "accent")
    m.title = Skin.fs(m, 14, "accent", "LEFT")
    m.title:SetPoint("TOPLEFT", 14, -12)
    m.icon = m:CreateTexture(nil, "ARTWORK")
    m.icon:SetSize(22, 22)
    m.name = Skin.fs(m, 13, "text", "LEFT")
    m.value = Skin.fs(m, 13, "text", "RIGHT")
    m.warn = {}
    for i = 1, 6 do
        local w = Skin.fs(m, 13, "text", "LEFT")
        w:SetWidth(380)
        w:SetWordWrap(true)
        m.warn[i] = w
    end
    m.noAsk = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
    m.noAsk:SetSize(22, 22)
    Skin.widget("check", m.noAsk)
    m.noAskLabel = Skin.fs(m, 13, "dim", "LEFT")
    m.noAskLabel:SetPoint("LEFT", m.noAsk, "RIGHT", 2, 0)
    m.noAskLabel:SetText("Do not ask again for this item.")
    m.rows = {}
    for i = 1, 10 do
        local r = {}
        r.check = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        r.check:SetSize(22, 22)
        Skin.widget("check", r.check)
        r.icon = m:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(18, 18)
        r.name = Skin.fs(m, 13, "text", "LEFT")
        r.name:SetWidth(170)
        r.name:SetWordWrap(false)
        r.why = Skin.fs(m, 11, "dim", "LEFT")
        r.why:SetWidth(150)
        r.why:SetWordWrap(false)
        m.rows[i] = r
    end
    m.more = Skin.fs(m, 12, "dim", "LEFT")
    m.cancel = ui.button(m, "Cancel", 90, 24, function() m:Hide() end)
    m.ok = ui.button(m, "Sell", 90, 24, function() end)
    if UISpecialFrames then tinsert(UISpecialFrames, "GoingForASongConfirm") end
    m:Hide()
    ui.modal = m
    return m
end

local function hideAll(m)
    m.icon:Hide(); m.name:Hide(); m.value:Hide(); m.noAsk:Hide(); m.noAskLabel:Hide(); m.more:Hide()
    for _, w in ipairs(m.warn) do w:Hide() end
    for _, r in ipairs(m.rows) do r.check:Hide(); r.icon:Hide(); r.name:Hide(); r.why:Hide() end
end

local function place(m)
    m:ClearAllPoints()
    if ui.frame and ui.frame:IsShown() then m:SetPoint("CENTER", ui.frame, "CENTER", 0, 20) else m:SetPoint("CENTER") end
end

function ns.confirmOne(e, warnings, onConfirm)
    local m = buildModal()
    hideAll(m)
    m.title:SetText("Sell this item?")
    m.icon:SetPoint("TOPLEFT", 14, -38)
    m.icon:SetTexture(e.icon or 134400)
    m.icon:Show()
    m.name:ClearAllPoints()
    m.name:SetPoint("LEFT", m.icon, "RIGHT", 8, 0)
    m.name:SetText(nameText(e, true))
    m.name:Show()
    m.value:ClearAllPoints()
    m.value:SetPoint("TOPRIGHT", -14, -42)
    m.value:SetText(Logic.money(e.vendorUnit * e.count))
    m.value:Show()
    local y = -72
    for i, w in ipairs(warnings) do
        local line = m.warn[i]
        if not line then break end
        line:ClearAllPoints()
        line:SetPoint("TOPLEFT", 14, y)
        line:SetText("|cffffa500!|r " .. w.text)
        line:Show()
        y = y - line:GetStringHeight() - 6
    end
    m.noAsk:ClearAllPoints()
    m.noAsk:SetPoint("TOPLEFT", 12, y - 4)
    m.noAsk:SetChecked(false)
    m.noAsk:Show()
    m.noAskLabel:Show()
    m.cancel:ClearAllPoints()
    m.cancel:SetPoint("BOTTOMRIGHT", -14, 12)
    m.ok:ClearAllPoints()
    m.ok:SetPoint("RIGHT", m.cancel, "LEFT", -8, 0)
    m.ok:SetText("Sell")
    m.ok:SetScript("OnClick", function()
        local noAsk = m.noAsk:GetChecked() and true or false
        m:Hide()
        onConfirm(noAsk)
    end)
    m:SetHeight(-y + 62)
    place(m)
    m:Show()
end

function ns.confirmMany(flagged, onChosen)
    local m = buildModal()
    hideAll(m)
    m.title:SetText(("%d items need a check. Tick the ones to sell."):format(#flagged))
    local y = -40
    local shown = math.min(#flagged, #m.rows)
    for i = 1, shown do
        local f, r = flagged[i], m.rows[i]
        r.check:ClearAllPoints()
        r.check:SetPoint("TOPLEFT", 12, y)
        r.check:SetChecked(false)
        r.check:Show()
        r.icon:ClearAllPoints()
        r.icon:SetPoint("LEFT", r.check, "RIGHT", 4, 0)
        r.icon:SetTexture(f.e.icon or 134400)
        r.icon:Show()
        r.name:ClearAllPoints()
        r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
        r.name:SetText(nameText(f.e, true))
        r.name:Show()
        r.why:ClearAllPoints()
        r.why:SetPoint("LEFT", r.name, "RIGHT", 6, 0)
        r.why:SetText(f.warnings[1] and f.warnings[1].text or "")
        r.why:Show()
        y = y - 24
    end
    if #flagged > shown then
        m.more:ClearAllPoints()
        m.more:SetPoint("TOPLEFT", 14, y - 2)
        m.more:SetText(("And %d more that stay in your bags."):format(#flagged - shown))
        m.more:Show()
        y = y - 20
    end
    m.cancel:ClearAllPoints()
    m.cancel:SetPoint("BOTTOMRIGHT", -14, 12)
    m.ok:ClearAllPoints()
    m.ok:SetPoint("RIGHT", m.cancel, "LEFT", -8, 0)
    m.ok:SetText("Sell")
    m.ok:SetScript("OnClick", function()
        local chosen = {}
        for i = 1, shown do
            if m.rows[i].check:GetChecked() then chosen[#chosen + 1] = flagged[i].e end
        end
        m:Hide()
        onChosen(chosen)
    end)
    m:SetHeight(-y + 58)
    place(m)
    m:Show()
end
