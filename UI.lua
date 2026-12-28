local _, ns = ...
local Logic, Skin = ns.Logic, ns.Skin
local db = ns.db

local ui = {}
ns.ui = ui

local W, H = 780, 520
local MIN_W, MIN_H, MAX_W, MAX_H = 640, 420, 1400, 1000
-- EllesmereUI's own arrow, so the indicator matches its lists; plain text arrows without it
local SORT_ARROW = "Interface\\AddOns\\EllesmereUI\\media\\icons\\eui-arrow-left.png"
local ROW_H, NROWS = 44, 30
local GREEN, RED = "|cff7fd68a", "|cffff8a8a"

ui.tab = "sell"
ui.search = {}
local marks = {}
ui.sub = "selling"
ui.top = "sell"
ui.lastHistory = "sold"
ui.lastRules = "auto"
ui.filter = "all"

local FILTERS = {
    { "all", "All Items" }, { "auction", "Auction" }, { "vendor", "Vendor" }, { "scan", "Scan" },
}
ui.queuedOnly = { all = false, auction = false, vendor = false }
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

-- an item that is not in the bags (auto-sell and ignored lists) shown like a bag entry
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

local MODE_QUEUED, MODE_ALWAYS = "|cff7ab8ff", "|cff62e28a"
local PLACE_VENDOR, PLACE_AUCTION = "|cffffd24d", "|cffb48cff"

local function forPlace(place)
    local color = place == "vendor" and PLACE_VENDOR or PLACE_AUCTION
    return "   |cff9a9a9afor|r " .. color .. (place == "vendor" and "Vendor" or "Auction") .. "|r"
end

local function tagText(e, db_)
    local t = {}
    if e.inSet then t[#t + 1] = "|cff4cff6aSet|r" end
    local q = db_.queue[e.itemID]
    local queuedFor
    if db_.auto[e.itemID] then
        t[#t + 1] = MODE_ALWAYS .. "Always|r"
        queuedFor = forPlace("vendor")
    elseif q then
        t[#t + 1] = (q == "always" and MODE_ALWAYS .. "Always|r" or MODE_QUEUED .. "Queued|r")
        queuedFor = forPlace(q == "vendor" and "vendor" or "auction")
    end
    return table.concat(t, " "), queuedFor
end

local VIEWS = {
    sold = { { "sales", 52 }, { "items", 52 }, { "last", 62 }, { "recv", 112 } },
    mail = { { "items", 52 }, { "from", 120 }, { "to", 120 }, { "last", 62 } },
    auction = { { "posted", 58 }, { "sold", 46 }, { "expired", 60 }, { "low", 92 }, { "median", 92 }, { "high", 92 } },
}
local HEAD = { flags = "Tags", vendor = "Vendor", ah = "AH", profit = "Profit", rec = "Recommendation",
    recv = "Received", from = "From", to = "To", scope = "Applies to", left = "Hidden for", sales = "Sales", mails = "Mails", items = "Items", last = "Last",
    mode = "Queued", listp = "List price each", act = "", posted = "Posted", sold = "Sold", expired = "Expired", low = "Low", median = "Median", high = "High" }

-- the Advisor columns the gamer has switched on; the AH ones need Auctionator
local ADVISOR_COLS = {
    { "flags", 84, "colTags" }, { "vendor", 84, "colVendor" }, { "ah", 84, "colAH", true },
    { "profit", 84, "colProfit", true }, { "rec", 124, "colRec", true },
}
function ui.advisorCols()
    local o, cols = db().opts, {}
    for _, c in ipairs(ADVISOR_COLS) do
        if o[c[3]] ~= false and (not c[4] or ns.hasAuctionator()) then cols[#cols + 1] = { c[1], c[2] } end
    end
    return cols
end

-- queued for the auction house (Once or Always), or for a vendor (once, or on the Auto-Sell List)
local function queuedFor(e, place)
    local q = db().queue[e.itemID]
    if place == "vendor" then return q == "vendor" or db().auto[e.itemID] ~= nil end
    return q ~= nil and q ~= "vendor"
end

-- an Auction or Vendor sub-tab holds what the recommendation points there, plus anything queued there
local function belongsTo(e, place)
    return queuedFor(e, place) or ns.recommendation(e) == place
end

local function passesFilter(e)
    if ui.filter == "all" then
        return not ui.queuedOnly.all or queuedFor(e, "auction") or queuedFor(e, "vendor")
    end
    if ui.filter == "scan" then return ns.recommendation(e) == "scan" end
    if ui.queuedOnly[ui.filter] then return queuedFor(e, ui.filter) end
    return belongsTo(e, ui.filter)
end

local function viewFor()
    if VIEWS[ui.tab] then return VIEWS[ui.tab], ui.tab end
    return ui.advisorCols(), "sell"
end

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
    c:SetSize(20, 20)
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
    Skin.font(e, 12, "text")
    return e
end

function ui.picker(parent, w, getLabel, onClick)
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
    b.Refresh = function(self) self.label:SetText(getLabel()) end
    b:SetScript("OnClick", function(self) onClick(self) end)
    return b
end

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

local TABS = { { "sell", "Advisor" }, { "history", "History" }, { "rules", "Rules" }, { "options", "Options" } }
local RSUBS = { { "auto", "Auto-Sell" }, { "ignored", "Ignored" } }
local HSUBS = { { "sold", "Vendored" }, { "mail", "Mailed" }, { "auction", "Auctioned" } }
local SUBS = { { "selling", "Selling" },
    { "queueopt", "Recommendations" }, { "auctionopt", "Auction" }, { "history", "History" }, { "display", "Display" }, { "keys", "Keys" } }

-- mode "folder": an outlined main tab that joins the list below when chosen; "pill": a small outlined button for a second level
local function makeTab(parent, label, onClick, mode)
    local b = CreateFrame("Button", nil, parent)
    b.mode = mode
    b.minW, b.pad = 70, 30
    b.bgOff = Skin.tex(b, "BACKGROUND", "tabOff")
    b.bgOff:SetAllPoints()
    b.bgOn = Skin.tex(b, "BACKGROUND", mode == "folder" and "bg" or "tabOn")
    b.bgOn:SetAllPoints()
    b.under = Skin.tex(b, "OVERLAY", "accent")
    b.label = Skin.fs(b, mode == "pill" and 12 or 13, "text", "CENTER")
    b.label:SetPoint("CENTER", 0, mode == "folder" and 1 or 0)
    if mode == "folder" then
        b.edge = {}
        for i = 1, 4 do b.edge[i] = Skin.tex(b, "BORDER", "border") end
        b.edge[1]:SetPoint("TOPLEFT"); b.edge[1]:SetPoint("TOPRIGHT"); b.edge[1]:SetHeight(1)
        b.edge[2]:SetPoint("BOTTOMLEFT"); b.edge[2]:SetPoint("BOTTOMRIGHT"); b.edge[2]:SetHeight(1)
        b.edge[3]:SetPoint("TOPLEFT"); b.edge[3]:SetPoint("BOTTOMLEFT"); b.edge[3]:SetWidth(1)
        b.edge[4]:SetPoint("TOPRIGHT"); b.edge[4]:SetPoint("BOTTOMRIGHT"); b.edge[4]:SetWidth(1)
        b.hl = b:CreateTexture(nil, "HIGHLIGHT")
        b.hl:SetAllPoints()
        b.hl:SetColorTexture(1, 1, 1, 0.08)
    end
    if mode == "folder" then
        b.under:SetPoint("TOPLEFT")
        b.under:SetPoint("TOPRIGHT")
        b.under:SetHeight(2)
    elseif mode == "pill" then
        b.bgOff:Hide()
        b.bgOn:Hide()
        b.under:SetPoint("BOTTOMLEFT")
        b.under:SetPoint("BOTTOMRIGHT")
        b.under:SetHeight(2)
        b.hl = b:CreateTexture(nil, "HIGHLIGHT")
        b.hl:SetAllPoints()
        b.hl:SetColorTexture(1, 1, 1, 0.06)
    else
        b.under:SetPoint("BOTTOMLEFT")
        b.under:SetPoint("BOTTOMRIGHT")
        b.under:SetHeight(2)
    end
    b:SetScript("OnClick", onClick)
    b.SetOn = function(self, on)
        self.on = on and true or false
        if mode ~= "pill" then
            self.bgOn:SetShown(on)
            self.bgOff:SetShown(not on)
        end
        self.under:SetShown(on and true or false)
        if mode == "folder" then
            self.edge[2]:Hide()
            self.label:SetAlpha(on and 1 or 0.7)
        elseif mode == "pill" then
            self.label:SetAlpha(on and 1 or 0.6)
        end
    end
    b.SetLabel = function(self, t)
        self.label:SetText(t)
        self:SetWidth(math.max(self.minW or 60, self.label:GetStringWidth() + (self.pad or 22)))
    end
    return b
end

local TAB_LINE_Y = -50

-- main tabs rest on a line across the window; the chosen one is taller and covers the line
local function layoutFolderTabs(buttons, x0)
    local x = x0
    for _, b in ipairs(buttons) do
        b:ClearAllPoints()
        local active = b.on
        b:SetPoint("BOTTOMLEFT", ui.frame, "TOPLEFT", x, TAB_LINE_Y - (active and 1 or 0))
        b:SetHeight(active and 26 or 23)
        x = x + b:GetWidth() + 3
    end
end

local function layoutTabs(buttons, y, x0, fill, height)
    local total, gap = 0, 4
    local shown = {}
    for _, b in ipairs(buttons) do
        if b:IsShown() then shown[#shown + 1] = b; total = total + b:GetWidth() + gap end
    end
    local room = ui.frame:GetWidth() - 2 * x0
    local scale = (total > room or fill) and room / total or 1
    local x = x0
    for _, b in ipairs(shown) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", ui.frame, "TOPLEFT", x, y)
        b:SetHeight(height or 22)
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
    box.flag = box:CreateFontString(nil, "OVERLAY")
    box.flag:SetPoint("BOTTOMLEFT", 2, 2)
    box.flag:SetFont(STANDARD_TEXT_FONT, 9, "OUTLINE")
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
        self.flag:SetText("")
    end
    function box:SetFlag(kind)
        if kind == "bound" then self.flag:SetText("|cffff8a1fBound|r")
        elseif kind == "boe" then self.flag:SetText("|cff5cc8ffBoE|r")
        else self.flag:SetText("") end
    end
    return box
end

local function makeRow(i)
    local r = CreateFrame("Button", nil, ui.rowArea)
    r:SetHeight(ROW_H)
    r:SetPoint("TOPLEFT", ui.rowArea, "TOPLEFT", 0, -(i - 1) * ROW_H)
    r:SetPoint("TOPRIGHT", ui.rowArea, "TOPRIGHT", 0, -(i - 1) * ROW_H)
    r:RegisterForClicks("AnyUp")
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
    r.failBg = r:CreateTexture(nil, "BACKGROUND", nil, 1)
    r.failBg:SetAllPoints()
    r.failBg:SetColorTexture(1, 0.82, 0, 0.13)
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
        r.cells[c].main:SetWordWrap(false)
        r.cells[c].sub:SetWordWrap(false)
    end
    r:SetScript("OnClick", function(self, button)
        if ui.dropItem() then return end
        ui.onRowClick(self, button)
    end)
    r:SetScript("OnReceiveDrag", function() ui.dropItem() end)
    r:SetScript("OnEnter", function(self)
        ui.rowTip(self)
        -- the game forbids SetPropagateKeyboardInput in combat, and a row that cannot pass keys on would eat them
        if InCombatLockdown() then return end
        self:EnableKeyboard(true)
        self:SetPropagateKeyboardInput(true)
    end)
    r:SetScript("OnLeave", function(self)
        GameTooltip:Hide()
        self:EnableKeyboard(false)
    end)
    r:SetScript("OnKeyDown", function(self, key) ui.rowKey(self, key) end)
    r:SetScript("OnMouseWheel", function(_, delta) ui.scroll(-delta) end)
    return r
end

local function inParentUnits(frame, edge)
    local v = frame[edge](frame)
    if not v then return nil end
    return v * frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
end

local function paintCross(button, iconSize, glyphSize, restAlpha, hoverAlpha)
    if _G.EllesmereUI then
        button.icon = button:CreateTexture(nil, "OVERLAY")
        button.icon:SetSize(iconSize, iconSize)
        button.icon:SetPoint("CENTER")
        button.icon:SetTexture("Interface\\AddOns\\EllesmereUI\\media\\icons\\eui-close.png")
        button.icon:SetAlpha(restAlpha)
        button:HookScript("OnEnter", function(self) self.icon:SetAlpha(hoverAlpha) end)
        button:HookScript("OnLeave", function(self) self.icon:SetAlpha(restAlpha) end)
    else
        button.label = Skin.fs(button, glyphSize, "dim", "CENTER")
        button.label:SetAllPoints()
        button.label:SetText("\195\151")
        button:HookScript("OnEnter", function(self) self.label:SetTextColor(1, 1, 1) end)
        button:HookScript("OnLeave", function(self) self.label:SetTextColor(0.6, 0.6, 0.6) end)
    end
end

function ui.build()
    if ui.frame then return end
    Skin.detect()
    ROW_H = ui.iconSize() + 10
    local f = CreateFrame("Frame", "GoingForASongFrame", UIParent)
    ui.frame = f
    f:SetSize(W, H)
    f:SetFrameStrata("DIALOG")
    f:SetToplevel(true)
    if UISpecialFrames then tinsert(UISpecialFrames, "GoingForASongFrame") end
    f:EnableMouse(true)
    f:EnableMouseWheel(true)
    f:SetScript("OnMouseWheel", function(_, delta) ui.scroll(-delta) end)
    f.bg = Skin.tex(f, "BACKGROUND", "bg")
    f.bg:SetAllPoints()
    Skin.border(f)
    f.title = Skin.fs(f, 14, "accent", "CENTER")
    f.title:SetPoint("TOP", 0, -6)
    f.title:SetText("Going for a Song")

    f:SetMovable(true)
    f:SetResizable(true)
    if f.SetResizeBounds then f:SetResizeBounds(MIN_W, MIN_H, MAX_W, MAX_H) elseif f.SetMinResize then f:SetMinResize(MIN_W, MIN_H) end
    f:SetClampedToScreen(true)
    local sizer = CreateFrame("Button", nil, f)
    sizer:SetSize(16, 16)
    sizer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -2, 2)
    sizer:SetFrameLevel((f:GetFrameLevel() or 1) + 20)
    sizer:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    sizer:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    sizer:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    sizer:SetScript("OnMouseDown", function() ui.sizing = true; f:StartSizing("BOTTOMRIGHT") end)
    sizer:SetScript("OnMouseUp", function()
        f:StopMovingOrSizing()
        ui.sizing = nil
        db().size = { w = f:GetWidth(), h = f:GetHeight() }
        ns.updateUI()
    end)
    sizer:SetScript("OnDoubleClick", function()
        db().size = nil
        ui.applyScale()
        ns.updateUI()
    end)
    ui.setTip(sizer, "Resize", "Drag to resize the window. Double-click to go back to the usual size.")
    f:SetScript("OnSizeChanged", function()
        if not ui.sizing or ui.resizePending then return end
        ui.resizePending = true
        C_Timer.After(0.05, function()
            ui.resizePending = nil
            ns.updateUI()
        end)
    end)
    local grip = CreateFrame("Frame", nil, f)
    grip:SetPoint("TOPLEFT", f, "TOPLEFT", 0, 0)
    grip:SetPoint("TOPRIGHT", f, "TOPRIGHT", -28, 0)
    grip:SetHeight(26)
    grip:EnableMouse(true)
    grip:RegisterForDrag("LeftButton")
    grip:SetScript("OnDragStart", function() f:StartMoving() end)
    grip:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        local left, top = inParentUnits(f, "GetLeft"), inParentUnits(f, "GetTop")
        if left and top then db().pos = { left = left, top = top } end
    end)
    local close = CreateFrame("Button", nil, f)
    close:SetSize(20, 18)
    close:SetScript("OnClick", function() f:Hide() end)
    if _G.EllesmereUI then close:SetSize(12, 12) end
    paintCross(close, 12, 18, 0.7, 0.9)
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", _G.EllesmereUI and -9 or -4, _G.EllesmereUI and -8 or -4)
    ui.setTip(close, "Close", "Closes this window until the next vendor, mailbox or auction house visit. Click the minimap icon to open it again. Drag the title to move the window.")

    ui.tabLine = Skin.tex(f, "BORDER", "border")
    ui.tabLine:SetPoint("TOPLEFT", f, "TOPLEFT", 1, TAB_LINE_Y)
    ui.tabLine:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, TAB_LINE_Y)
    ui.tabLine:SetHeight(1)
    ui.subLine = Skin.tex(f, "BORDER", "border")
    ui.subLine:SetPoint("TOPLEFT", f, "TOPLEFT", 1, -79)
    ui.subLine:SetPoint("TOPRIGHT", f, "TOPRIGHT", -1, -79)
    ui.subLine:SetHeight(1)
    ui.subLine:SetAlpha(0.6)

    ui.tabButtons = {}
    for _, t in ipairs(TABS) do
        local key = t[1]
        local b = makeTab(f, t[2], function() ui.setTop(key) end, "folder")
        b:SetLabel(t[2])
        b.key = key
        ui.tabButtons[#ui.tabButtons + 1] = b
    end
    ui.subButtons = {}
    for _, s in ipairs(SUBS) do
        local key = s[1]
        local b = makeTab(f, s[2], function() ui.setSub(key) end, "pill")
        b.minW, b.pad = 0, 24
        b:SetLabel(s[2])
        b.key = key
        ui.subButtons[#ui.subButtons + 1] = b
    end

    ui.historyButtons = {}
    for _, h in ipairs(HSUBS) do
        local key = h[1]
        local b = makeTab(f, h[2], function() ui.setTab(key) end, "pill")
        b.minW, b.pad = 0, 24
        b:SetLabel(h[2])
        b.key = key
        ui.historyButtons[#ui.historyButtons + 1] = b
    end

    ui.filterButtons = {}
    for _, choice in ipairs(FILTERS) do
        local key = choice[1]
        local b = makeTab(f, choice[2], function() ui.filter = key; ui.offset = 0; ns.updateUI() end, "pill")
        b.minW, b.pad = 0, 24
        b:SetLabel(choice[2])
        b.key = key
        b.base = choice[2]
        ui.filterButtons[#ui.filterButtons + 1] = b
    end

    ui.rulesButtons = {}
    for _, r in ipairs(RSUBS) do
        local key = r[1]
        local b = makeTab(f, r[2], function() ui.setTab(key) end, "pill")
        b.minW, b.pad = 0, 24
        b:SetLabel(r[2])
        b.key = key
        b.base = r[2]
        ui.rulesButtons[#ui.rulesButtons + 1] = b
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
    ui.colsBar.btns = {}
    for c = 1, 6 do
        ui.colsBar.cells[c] = Skin.fs(ui.colsBar, 11, "dim", "RIGHT")
        local b = CreateFrame("Button", nil, ui.colsBar)
        b:SetScript("OnClick", function(self) ui.clickColumn(self.key) end)
        b.arrow = b:CreateTexture(nil, "OVERLAY")
        b.arrow:SetSize(8, 8)
        b.arrow:SetTexture(SORT_ARROW)
        b.arrow:Hide()
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
            GameTooltip:SetText("Sort by " .. (HEAD[self.key] or ""), 1, 0.82, 0)
            local money = self.key == "vendor" or self.key == "ah" or self.key == "profit"
            GameTooltip:AddLine(money and "Sorts by the whole stack's total, not the price of one item. Click again to reverse, a third time to go back." or "Click again to reverse, a third time to go back.", 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:Hide()
        ui.colsBar.btns[c] = b
    end
    ui.colsBar.itemBtn = CreateFrame("Button", nil, ui.colsBar)
    ui.colsBar.itemBtn:SetPoint("LEFT", ui.colsBar, "LEFT", 4, 0)
    ui.colsBar.itemBtn:SetSize(60, 18)
    ui.colsBar.itemBtn.key = "name"
    ui.colsBar.itemBtn:SetScript("OnClick", function(self) ui.clickColumn(self.key) end)
    ui.colsBar.itemBtn.arrow = ui.colsBar.itemBtn:CreateTexture(nil, "OVERLAY")
    ui.colsBar.itemBtn.arrow:SetSize(8, 8)
    ui.colsBar.itemBtn.arrow:SetTexture(SORT_ARROW)
    ui.colsBar.itemBtn.arrow:Hide()

    ui.searchBar = CreateFrame("Frame", nil, ui.content)
    ui.searchBar:SetPoint("TOPLEFT", ui.content, "TOPLEFT", 0, 0)
    ui.searchBar:SetPoint("TOPRIGHT", ui.content, "TOPRIGHT", 0, 0)
    ui.searchBar:SetHeight(28)
    ui.searchBar:Hide()
    local searchLabel = Skin.fs(ui.searchBar, 12, "dim", "LEFT")
    searchLabel:SetPoint("LEFT", 8, 0)
    searchLabel:SetText("Search")
    local box = CreateFrame("EditBox", nil, ui.searchBar, "InputBoxTemplate")
    box:SetSize(240, 20)
    box:SetPoint("LEFT", searchLabel, "RIGHT", 12, 0)
    box:SetAutoFocus(false)
    box:SetMaxLetters(40)
    box:SetTextInsets(4, 22, 0, 0)
    local clear = CreateFrame("Button", nil, box)
    clear:SetSize(16, 16)
    clear:SetPoint("RIGHT", box, "RIGHT", -4, 0)
    paintCross(clear, 10, 16, 0.6, 1)
    clear:Hide()
    ui.searchClear = clear
    clear:SetScript("OnClick", function()
        box:SetText("")
        ui.search[ui.tab] = ""
        box:ClearFocus()
        ui.offset = 0
        ns.updateUI()
    end)
    box:SetScript("OnTextChanged", function(self, byUser)
        clear:SetShown(self:GetText() ~= "")
        if byUser then
            ui.search[ui.tab] = self:GetText()
            ui.offset = 0
            ns.updateUI()
        end
    end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEscapePressed", function(self) self:SetText(""); ui.search[ui.tab] = ""; self:ClearFocus(); ns.updateUI() end)
    Skin.widget("edit", box)
    Skin.font(box, 12, "text")
    ui.searchBox = box
    ui.queuedCheck = ui.check(ui.searchBar, "Queued only", "Queued only", "Shows only the items you have queued.",
        function() return ui.queuedOnly[ui.filter] end,
        function(v) ui.queuedOnly[ui.filter] = v and true or false; ui.offset = 0 end)
    Skin.font(ui.queuedCheck.label, 12, "dim")
    ui.queuedCheck:SetPoint("LEFT", box, "RIGHT", 14, 0)
    setTip(box, "Search", "Shows only the rows that match. Type part of an item name. In History, Mailed you can also type a character name to see what went to or came from them. Press Escape to clear.")

    ui.stripArea = CreateFrame("Frame", nil, ui.content)
    ui.rowArea = CreateFrame("Frame", nil, ui.content)
    ui.rowArea:EnableMouse(true)
    ui.rowArea:SetScript("OnReceiveDrag", function() ui.dropItem() end)
    ui.rows = {}
    for i = 1, NROWS do ui.rows[i] = makeRow(i) end
    -- a hovered row that last ate a key would go on eating keys all fight, as that cannot be undone in combat
    local combatWatch = CreateFrame("Frame")
    combatWatch:RegisterEvent("PLAYER_REGEN_DISABLED")
    combatWatch:SetScript("OnEvent", function()
        for _, r in ipairs(ui.rows) do r:EnableKeyboard(false) end
    end)

    ui.footer = CreateFrame("Frame", nil, f)
    ui.footer:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 1, 1)
    ui.footer:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -1, 1)
    ui.footer:SetHeight(32)
    ui.footer.bg = Skin.tex(ui.footer, "BACKGROUND", "bg")
    ui.footer.bg:SetAllPoints()
    ui.footer.line = Skin.tex(ui.footer, "BORDER", "border")
    ui.footer.line:SetPoint("TOPLEFT")
    ui.footer.line:SetPoint("TOPRIGHT")
    ui.footer.line:SetHeight(1)
    ui.footer.line:SetAlpha(0.6)
    ui.footL = Skin.fs(ui.footer, 12, "text", "LEFT")
    ui.footL:SetPoint("LEFT", 8, 0)
    ui.footM = Skin.fs(ui.footer, 12, "text", "RIGHT")
    ui.footM:SetPoint("RIGHT", -8, 0)
    ui.clearBtn = ui.button(ui.footer, "Clear history", 110, 22, function(self)
        if self.armed then
            local key = ({ sold = "sold", mail = "mailLog", auction = "auctionLog" })[ui.tab]
            if key then db()[key] = {} end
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
    setTip(ui.clearBtn, "Clear history", "Removes every record from this tab. Click twice to confirm.")
    ui.actionBtn = ui.button(ui.footer, "", 210, 22, function()
        if ui.tab ~= "sell" or ns.where() ~= "mail" then return end
        local list = ns.mailCandidates()
        if #list == 0 then return end
        ns.mailItems(list)
    end)
    ui.actionBtn:SetPoint("RIGHT", -6, 0)
    ui.actionBtn:Hide()

    f:SetScript("OnHide", function() ui.closeMenus() end)
    f:Hide()
    if ns.buildOptions then ns.buildOptions(ui) end
    ui.setTab(ui.startTab and ui.startTab() or "sell", true)
end

function ui.startTab()
    local o = db().opts
    local pick = o.openOn == "last" and db().lastTab or o.openOn
    if not ({ sell = 1, sold = 1, mail = 1, auction = 1, auto = 1, ignored = 1, options = 1 })[pick] then pick = "sell" end
    if pick == "history" then pick = ui.lastHistory end
    return pick
end

function ui.closeMenus()
    for _, m in ipairs({ ui.choiceMenu, ui.rowMenu, ui.menu }) do
        if m and m:IsShown() then m:Hide() end
    end
end

function ui.setTop(key)
    ui.setTab(key == "history" and ui.lastHistory or key == "rules" and ui.lastRules or key)
end

function ui.setTab(key, silent)
    ui.closeMenus()
    ui.tab = key
    local isRules = key == "auto" or key == "ignored"
    ui.top = (key == "sell" or key == "options") and key or isRules and "rules" or "history"
    if ui.top == "history" then ui.lastHistory = key end
    if isRules then ui.lastRules = key end
    if ui.clearBtn then ui.clearBtn.armed = false; ui.clearBtn:SetText("Clear history") end
    ui.offset = 0
    ui.manage = false
    if key ~= "options" then db().lastTab = key end
    if not silent then ns.updateUI() end
end

function ui.setSub(key)
    ui.closeMenus()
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
local function anchorFrame()
    local w = ns.where()
    if w == "auction" then return _G.AuctionHouseFrame or _G.AuctionFrame end
    if w == "mail" then
        local replacement = _G.ForeverMailMainFrame
        return (replacement and replacement:IsShown()) and replacement or _G.MailFrame
    end
    if w == "vendor" then return _G.MerchantFrame end
end

function ui.applyScale()
    local scale = tonumber(db().opts.windowScale) or 1
    ui.frame:SetScale(scale)
    local af = anchorFrame()
    local h = af and af:GetHeight()
    local base = (type(h) == "number" and h > 300) and math.min(math.max(h, 520), 600) or H
    local size = db().size
    if size and size.w and size.h then
        ui.frame:SetSize(math.min(math.max(size.w, MIN_W), MAX_W), math.min(math.max(size.h, MIN_H), MAX_H))
    else
        ui.frame:SetSize(W, base / scale)
    end
    ui.appliedScale = scale
end

-- profession windows that would otherwise sit under this window
local CRAFT_FRAMES = { "ProfessionsFrame", "TradeSkillFrame", "CraftFrame", "CharacterFrame", "PlayerSpellsFrame", "SpellBookFrame", "CollectionsJournal", "FriendsFrame" }
local SIDE_TABS = 64
local craftHooked = {}

-- beside the vendor window, or past the end of an open profession window when there is room
-- Profession windows load on demand, so they may not exist when the vendor opens.
function ns.hookCraftFrames()
    for _, name in ipairs(CRAFT_FRAMES) do
        local fr = _G[name]
        if fr and not craftHooked[name] then
            craftHooked[name] = true
            fr:HookScript("OnShow", function() ui.anchor() end)
            fr:HookScript("OnHide", function() ui.anchor() end)
        end
    end
end

function ui.anchor()
    if not ui.frame then return end
    ns.hookCraftFrames()
    local saved = db().pos
    if saved then
        local s = ui.frame:GetScale() or 1
        ui.frame:ClearAllPoints()
        ui.frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", saved.left / s, saved.top / s)
        return
    end
    local af = anchorFrame()
    if not af then
        ui.frame:ClearAllPoints()
        ui.frame:SetPoint("CENTER", UIParent, "CENTER")
        return
    end
    local left = inParentUnits(af, "GetRight")
    local top = inParentUnits(af, "GetTop")
    if not (left and top) then return end
    left = left + 4 * af:GetEffectiveScale() / UIParent:GetEffectiveScale()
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
        left = inParentUnits(af, "GetRight") + 4
    end
    ui.frame:ClearAllPoints()
    ui.frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left / scale, top / scale)
end

function ns.showUI()
    ui.build()
    if not ui.frame:IsShown() then ns.resetLayout() end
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

local function dayKey(t) return date("%Y-%m-%d", t) end
local function dayLabel(k) return k end

local SORTABLE = { name = true, flags = true, vendor = true, ah = true, profit = true, rec = true }

-- Sorts the Advisor list by the clicked column. The category groups stay; the order inside each changes.
local function sortAdvisor(list)
    local s = db().sort
    if not (s and SORTABLE[s.key]) then return list end
    local o = db().opts
    return Logic.sortEntries(list, s.desc, function(e)
        return Logic.sortValue(s.key, e, o, s.key == "rec" and ns.recommendation(e) or nil)
    end)
end

function ui.clickColumn(key)
    if ui.tab ~= "sell" or not SORTABLE[key] then return end
    db().sort = Logic.nextSort(db().sort, key)
    ns.updateUI()
end

local function addGrouped(out, entries, kind)
    local mode = ns.groupMode()
    if mode == "category" then
        local collapsed = db().collapsed
        for _, g in ipairs(Logic.groupByCategory(entries, ns.categoryList(true), db().opts.hideEmpty)) do
            local total = Logic.sum(g.items)
            out[#out + 1] = { kind = "header", title = g.name, key = g.key,
                collapsed = collapsed[g.key] }
            if not collapsed[g.key] then
                for _, e in ipairs(g.items) do out[#out + 1] = { kind = kind, e = e } end
            end
        end
    else
        for _, e in ipairs(entries) do out[#out + 1] = { kind = kind, e = e } end
    end
end

local function listFrom(map)
    local ids = map
    if #map == 0 then
        ids = {}
        for id in pairs(map) do ids[#ids + 1] = id end
        table.sort(ids)
    end
    local out = {}
    for _, id in ipairs(ids) do
        local e = ns.pseudo(id)
        if Logic.matches(ui.search[ui.tab], e.name) then out[#out + 1] = { kind = "list", e = e } end
    end
    return out
end

function ui.listCols(lm)
    if lm == "ignored" then return { { "scope", 250 }, { "left", 100 } } end
    if lm == "auto" then return { { "vendor", 96 } } end
    return {}
end

function ui.listMode()
    return ui.top == "rules" and ui.tab or nil
end

function ui.buildData()
    local d = db()
    local out = {}
    if ui.tab == "sell" then
        local list = {}
        for _, e in ipairs(Logic.sellList(ns.entries, d)) do
            if Logic.matches(ui.search.sell, e.name, e.categoryName) and passesFilter(e) then list[#list + 1] = e end
        end
        addGrouped(out, sortAdvisor(list), "item")
    elseif ui.tab == "mail" then
        local list = {}
        for i = #d.mailLog, 1, -1 do
            local r = d.mailLog[i]
            if Logic.matches(ui.search.mail, r.name, r.from, r.to) then list[#list + 1] = r end
        end
        if ns.groupModeFor("mail") == "category" then
            for _, r in ipairs(list) do
                if not r.category then r.category = ns.classifyRecord(r) end
            end
            for _, g in ipairs(Logic.groupByCategory(list, ns.categoryList(false), d.opts.mailHideEmpty)) do
                local key = "mailcat:" .. g.key
                out[#out + 1] = { kind = "header", title = g.name, key = key, collapsed = d.collapsed[key] }
                if not d.collapsed[key] then
                    for _, r in ipairs(g.items) do out[#out + 1] = { kind = "mail", r = r } end
                end
            end
        else
            for _, g in ipairs(Logic.dayGroups(list, nil, time(), dayKey, dayLabel, function(r) return r.count end)) do
                out[#out + 1] = { kind = "header", title = g.title, key = "sold:" .. g.key }
                for _, r in ipairs(g.items) do out[#out + 1] = { kind = "mail", r = r } end
            end
        end
    elseif ui.tab == "auction" then
        local list = {}
        for _, st in ipairs(Logic.auctionStats(d.auctionLog, ns.vendorPriceFor, d.opts.auctionProfit)) do
            if Logic.matches(ui.search.auction, st.name) then list[#list + 1] = st end
        end
        if ns.groupModeFor("auction") == "category" then
            for _, st in ipairs(list) do
                local known = d.known[st.name] or {}
                st.category = ns.classifyRecord({ itemID = st.itemID or known.itemID })
            end
            for _, g in ipairs(Logic.groupByCategory(list, ns.categoryList(false), d.opts.auctionHideEmpty)) do
                local key = "auccat:" .. g.key
                out[#out + 1] = { kind = "header", title = g.name, key = key, collapsed = d.collapsed[key] }
                if not d.collapsed[key] then
                    for _, st in ipairs(g.items) do out[#out + 1] = { kind = "auction", s = st } end
                end
            end
        else
            for _, st in ipairs(list) do out[#out + 1] = { kind = "auction", s = st } end
        end
    elseif ui.tab == "sold" and ns.soldGroupMode() == "category" then
        local newest = {}
        for i = #d.sold, 1, -1 do
            local r = d.sold[i]
            if not r.category then r.category = ns.classifyForSold(r) end
            if Logic.matches(ui.search.sold, r.name) then newest[#newest + 1] = r end
        end
        for _, g in ipairs(Logic.groupByCategory(newest, ns.categoryList(false), d.opts.soldHideEmpty)) do
            local key = "soldcat:" .. g.key
            out[#out + 1] = { kind = "header", title = g.name, key = key, collapsed = d.collapsed[key] }
            if not d.collapsed[key] then
                for _, r in ipairs(Logic.perItem(g.items)) do out[#out + 1] = { kind = "sold", r = r } end
            end
        end
    elseif ui.tab == "sold" then
        local list = {}
        for _, r in ipairs(d.sold) do
            if Logic.matches(ui.search.sold, r.name) then list[#list + 1] = r end
        end
        for _, g in ipairs(Logic.dayGroups(list, ns.session, time(), dayKey, dayLabel, function(r) return r.total end)) do
            out[#out + 1] = { kind = "header", title = g.title, key = "sold:" .. g.key }
            for _, r in ipairs(Logic.perItem(g.items)) do out[#out + 1] = { kind = "sold", r = r } end
        end
    else
        local lm = ui.listMode()
        if lm == "auto" then out = listFrom(d.auto)
        elseif lm == "ignored" then out = listFrom(Logic.ignoreList(d)) end
    end
    return out
end

local function setCell(cell, main, sub, x, w, left)
    local justify = left and "LEFT" or "RIGHT"
    cell.main:SetJustifyH(justify)
    cell.sub:SetJustifyH(justify)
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
    if key == "flags" then return tagText(e, d) end
    if key == "act" or key == "pick" then return "", "" end
    if key == "mode" then return d.queue[e.itemID] == "always" and "Always" or "Once", "" end
    if key == "listp" then
        local p = ns.listingFor(e)
        if p then return Logic.money(p), ns.usingHistory(e) and "|cff999999from history|r" or "" end
        if not ns.ahOpen then return "|cff999999Checked at the AH|r", "" end
        local state = ns.priceState(e)
        if state == "checking" or state == nil then
            local n = ns.priceAttempt(e)
            return "|cff999999" .. ((n and n > 1) and ("Checking " .. n .. " of 3...") or "Checking...") .. "|r", ""
        end
        return state == "none" and "|cffff8080Nobody selling|r" or "|cffff8080No answer|r", ""
    end
    if key == "scope" then return Logic.ignoreScope(d, e.itemID, ns.me), "" end
    if key == "left" then return Logic.ignoreLeft(d.ignore[e.itemID], time()) or "Always", "" end
    if key == "vendor" then
        return Logic.money(e.vendorUnit * e.count), e.count > 1 and (Logic.money(e.vendorUnit) .. " ea") or ""
    end
    if key == "ah" then
        if not e.ahUnit then return Logic.money(nil), "" end
        return Logic.money(e.ahUnit * e.count), e.count > 1 and (Logic.money(e.ahUnit) .. " ea") or ""
    end
    if key == "profit" then
        local p = Logic.profitEa(e, o)
        if not p then return Logic.money(nil), "" end
        return signed(p * e.count), e.count > 1 and (signed(p) .. " ea") or ""
    end
    if key == "rec" then
        -- at the auction house a queued item shows how its live price check is going
        if ns.where() == "auction" and d.queue[e.itemID] and d.queue[e.itemID] ~= "vendor" and not e.bound then
            local state = ns.priceState(e)
            if state == "checking" or state == nil then
                local n = ns.priceAttempt(e)
                return "|cff999999" .. ((n and n > 1) and ("Checking " .. n .. " of 3") or "Checking...") .. "|r", ""
            elseif state == "none" then
                return ns.usingHistory(e) and "|cffffd100No listings|r" or "|cffff8080Nobody selling|r", ""
            elseif state == "failed" then return "|cffff8080No answer|r", "" end
        end
        local r = ns.recommendation(e)
        if r == "vendor" then return "Vendor", "" end
        if r == "auction" then return "Auction", "" end
        if r == "scan" then return "|cff999999Scan|r", "" end
        return "", ""
    end
    return "", ""
end

local function fillItemRow(row, rec, cols, view)
    local e = rec.e
    row:SetAlpha(e.gone and 0.4 or 1)
    if marks[row] then marks[row]:Hide() end
    row.hdrBg:Hide()
    row.icon:Show()
    row.icon:Set(e.icon, e.quality, e.count)
    row.icon:SetFlag(e.bound and "bound" or e.boe and "boe" or nil)
    row.name:SetText(nameText(e))
    row.setBg:SetShown(e.inSet and true or false)
    row.setBar:SetShown(e.inSet and true or false)
    row.failBg:SetShown(not e.gone and ns.failWarn(e))
    row.bg:Show()
    for c, col in ipairs(cols) do
        local main, sub = cellValues(col[1], e, rec.kind == "list" and "item" or rec.kind)
        local cell = row.cells[c]
        cell.main:Show()
        cell.sub:Show()
        setCell(cell, main, sub, cell.x, col[2], col[1] == "flags")
    end
    for c = #cols + 1, #row.cells do row.cells[c].main:Hide(); row.cells[c].sub:Hide() end
end

local function lastCell(t)
    if dayKey(t) == dayKey(time()) then return date("%H:%M", t), "" end
    return date("%m/%d", t), date("%H:%M", t)
end

local function fillSoldRow(row, rec, cols)
    row:SetAlpha(1)
    if marks[row] then marks[row]:Hide() end
    local r = rec.r
    row.bg:Show()
    row.hdrBg:Hide()
    row.icon:Show()
    row.icon:Set(r.icon, r.quality, r.count)
    row.setBg:Hide()
    row.setBar:Hide()
    row.failBg:Hide()
    row.name:SetText(nameText({ name = r.name, quality = r.quality, itemID = r.itemID }))
    for c, col in ipairs(cols) do
        local cell = row.cells[c]
        local k, main, sub = col[1], "", ""
        if k == "sales" or k == "mails" then main = tostring(r.sales)
        elseif k == "items" then main = tostring(r.count)
        elseif k == "last" then main, sub = lastCell(r.last)
        elseif k == "recv" then
            main = Logic.money(r.total)
            if r.back > 0 then sub = "|cff888888" .. r.back .. " bought back|r"
            elseif r.count > 1 then sub = Logic.money(math.floor(r.total / r.count)) .. " ea" end
        end
        cell.main:Show()
        cell.sub:Show()
        setCell(cell, main, sub, cell.x, col[2])
    end
    for c = #cols + 1, #row.cells do row.cells[c].main:Hide(); row.cells[c].sub:Hide() end
end

local function medianCell(v) return v and Logic.money(v) or Logic.money(nil) end

local function fillLogRow(row, rec, cols)
    row:SetAlpha(1)
    if marks[row] then marks[row]:Hide() end
    local r, s = rec.r, rec.s
    local info = s and (db().known[s.name] or {}) or r
    row.bg:Show()
    row.hdrBg:Hide()
    row.icon:Show()
    row.icon:Set(info.icon, info.quality, r and r.count or 1)
    row.setBg:Hide()
    row.setBar:Hide()
    row.failBg:Hide()
    row.name:SetText(nameText({ name = r and r.name or s.name, quality = info.quality }))
    for c, col in ipairs(cols) do
        local cell, k, main, sub = row.cells[c], col[1], "", ""
        if r then
            if k == "items" then main = tostring(r.count)
            elseif k == "from" then main = r.from or ""
            elseif k == "to" then main = r.to or ""
            elseif k == "last" then main, sub = lastCell(r.t) end
        else
            if k == "posted" or k == "sold" or k == "expired" then main = tostring(s[k])
            elseif k == "low" or k == "median" or k == "high" then main = medianCell(s[k]) end
        end
        cell.main:Show()
        cell.sub:Show()
        setCell(cell, main, sub, cell.x, col[2])
    end
    for c = #cols + 1, #row.cells do row.cells[c].main:Hide(); row.cells[c].sub:Hide() end
end

local function fillHeaderRow(row, rec)
    row:SetAlpha(1)
    row.bg:Hide()
    row.hdrBg:ClearAllPoints()
    row.hdrBg:SetPoint("LEFT", row, "LEFT", 0, 0)
    row.hdrBg:SetPoint("RIGHT", row, "RIGHT", 0, 0)
    row.hdrBg:SetHeight(26)
    row.hdrBg:Show()
    row.setBg:Hide()
    row.setBar:Hide()
    row.failBg:Hide()
    row.icon:Hide()
    row.name:ClearAllPoints()
    if not marks[row] then marks[row] = Skin.fs(row, 13, "text", "LEFT"); marks[row]:SetWidth(14) end
    local mark = marks[row]
    mark:ClearAllPoints()
    mark:SetPoint("LEFT", row, "LEFT", 6, 0)
    mark:SetText("|cffffd100" .. (rec.collapsed and "+" or (rec.key and not rec.key:find("^sold:") and "-" or "")) .. "|r")
    mark:Show()
    row.name:SetPoint("LEFT", row, "LEFT", 20, 0)
    row.name:SetWidth(ui.frame:GetWidth() - 40)
    row.name:SetText("|cffffd100" .. rec.title .. "|r")
    for _, cell in ipairs(row.cells) do cell.main:Hide(); cell.sub:Hide() end
    local c1 = row.cells[1]
    c1.main:Show()
    c1.sub:Hide()
    c1.main:ClearAllPoints()
    c1.main:SetPoint("RIGHT", row, "RIGHT", -8, 0)
    c1.main:SetWidth(240)
    c1.main:SetText("|cffb9a97f" .. (rec.right or "") .. "|r")
end

local function sortState(key)
    local sort = db().sort
    if ui.tab == "sell" and sort and sort.key == key then return sort end
end

-- The arrow sits beside the header text, on the side away from the text's edge, pointing down for a
-- descending sort and up for an ascending one.
local function paintArrow(btn, text, key, leftAligned)
    local sort = sortState(key)
    local arrow = btn.arrow
    if not sort then
        arrow:Hide()
        return
    end
    if not _G.EllesmereUI then
        text:SetText((text:GetText() or "") .. (sort.desc and " v" or " ^"))
        arrow:Hide()
        return
    end
    local width = text:GetStringWidth() or 0
    arrow:ClearAllPoints()
    if leftAligned then
        arrow:SetPoint("LEFT", text, "LEFT", width + 3, 0)
    else
        arrow:SetPoint("RIGHT", btn, "RIGHT", -(width + 3), 0)
    end
    arrow:SetRotation(sort.desc and math.pi / 2 or -math.pi / 2)
    arrow:Show()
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
        row.icon:ClearAllPoints()
        row.icon:SetPoint("LEFT", row, "LEFT", 6 + (ui.indent or 0), 0)
        row.name:SetPoint("LEFT", row, "LEFT", ui.iconSize() + 16 + (ui.indent or 0), 0)
        row.name:SetWidth(ui.frame:GetWidth() - ui.iconSize() - 22 - (ui.indent or 0) - total - 6)
    end
    local hx = -8
    for c = #cols, 1, -1 do
        local fsx = ui.colsBar.cells[c]
        fsx:ClearAllPoints()
        fsx:SetPoint("RIGHT", ui.colsBar, "RIGHT", hx, 0)
        fsx:SetWidth(cols[c][2])
        fsx:SetJustifyH(cols[c][1] == "flags" and "LEFT" or "RIGHT")
        local key = cols[c][1]
        fsx:SetText(HEAD[key] or "")
        fsx:Show()
        local b = ui.colsBar.btns[c]
        b.key = key
        b:ClearAllPoints()
        b:SetAllPoints(fsx)
        b:SetShown(ui.tab == "sell" and SORTABLE[key] and true or false)
        paintArrow(b, fsx, key, key == "flags")
        hx = hx - cols[c][2] - 4
    end
    for c = #cols + 1, #ui.colsBar.cells do
        ui.colsBar.cells[c]:Hide()
        ui.colsBar.btns[c]:Hide()
        ui.colsBar.btns[c].arrow:Hide()
    end
    ui.colsBar.item:SetText("Item")
    ui.colsBar.itemBtn:SetShown(ui.tab == "sell")
    paintArrow(ui.colsBar.itemBtn, ui.colsBar.item, "name", true)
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
        b:SetOn(b.key == ui.top)
    end
    layoutFolderTabs(ui.tabButtons, 8)
    local subShown = ui.tab == "options"
    for _, b in ipairs(ui.subButtons) do
        b:SetShown(subShown)
        b:SetOn(b.key == ui.sub)
    end
    if subShown then layoutTabs(ui.subButtons, -58, 8, true, 20) end
    local historyShown = ui.top == "history"
    for _, b in ipairs(ui.historyButtons) do
        b:SetShown(historyShown)
        b:SetOn(historyShown and b.key == ui.tab)
    end
    if historyShown then layoutTabs(ui.historyButtons, -58, 8, false, 20) end
    local advisorShown = ui.top == "sell"
    local prices = ns.hasAuctionator()
    local counts = { all = 0, auction = 0, vendor = 0, scan = 0 }
    if advisorShown then
        for _, e in ipairs(Logic.sellList(ns.entries or {}, db())) do
            counts.all = counts.all + 1
            if prices then
                if belongsTo(e, "auction") then counts.auction = counts.auction + 1 end
                if belongsTo(e, "vendor") then counts.vendor = counts.vendor + 1 end
                if ns.recommendation(e) == "scan" then counts.scan = counts.scan + 1 end
            end
        end
        if not prices and ui.filter ~= "all" then ui.filter = "all" end
    end
    for _, b in ipairs(ui.filterButtons) do
        b:SetShown(advisorShown and (prices or b.key == "all"))
        b:SetOn(advisorShown and b.key == ui.filter)
        b:SetLabel(b.base .. " (" .. counts[b.key] .. ")")
    end
    if advisorShown then layoutTabs(ui.filterButtons, -58, 8, false, 20) end
    local rulesShown = ui.top == "rules"
    local ruleCounts = { auto = Logic.count(db().auto), ignored = #Logic.ignoreList(db()) }
    for _, b in ipairs(ui.rulesButtons) do
        b:SetShown(rulesShown)
        b:SetOn(rulesShown and b.key == ui.tab)
        b:SetLabel(b.base .. " (" .. ruleCounts[b.key] .. ")")
    end
    if rulesShown then layoutTabs(ui.rulesButtons, -58, 8, false, 20) end
    ui.subLine:SetShown(subShown or historyShown or rulesShown or advisorShown)
end

function ns.updateUI()
    if not (ui.frame and ui.frame:IsShown()) then return end
    if ui.appliedScale ~= (tonumber(db().opts.windowScale) or 1) then ui.applyScale() end
    ui.anchor()
    ui.updateTabs()
    local d = db()
    local isOptions = ui.tab == "options"
    local lm = ui.listMode()
    local showList = not isOptions
    ui.content:ClearAllPoints()
    ui.content:SetPoint("TOPLEFT", ui.frame, "TOPLEFT", 1, -84)
    ui.footer:SetHeight(32)
    ui.content:SetPoint("BOTTOMRIGHT", ui.frame, "BOTTOMRIGHT", -1, 34)

    if ui.panels then
        for key, p in pairs(ui.panels) do p:SetShown(isOptions and ui.sub == key) end
        if ui.refreshOptions then ui.refreshOptions() end
    end

    ui.colsBar:SetShown(showList)
    if not showList then
        ui.searchBar:Hide()
        ui.actionBtn:Hide()
    end
    for _, r in ipairs(ui.rows) do r:SetShown(false) end
    ui.footL:SetText("")
    ui.footM:SetText("")
    ui.clearBtn:Hide()

    if showList then
        local cols, view = viewFor()
        if lm then cols = ui.listCols(lm) end
        ui.indent = ((ui.tab == "sell" and ns.groupMode() == "category") or ui.tab == "sold" or ui.tab == "mail" or (ui.tab == "auction" and ns.groupModeFor("auction") == "category")) and 17 or 0
        layoutCols(cols)
        local searchable = ui.tab == "sell" or ui.tab == "sold" or ui.tab == "mail" or ui.tab == "auction" or lm ~= nil
        local stripH = searchable and 28 or 0
        ui.searchBar:SetShown(searchable)
        local onAdvisor = ui.tab == "sell"
        local showQueued = onAdvisor and ui.filter ~= "scan"
        ui.queuedCheck:SetShown(showQueued)
        ui.queuedCheck.label:SetShown(showQueued)
        if onAdvisor then ui.queuedCheck:Refresh() end
        if searchable then
            local want = ui.search[ui.tab] or ""
            if ui.searchBox:GetText() ~= want then ui.searchBox:SetText(want) end
        end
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
        ui.rowArea:SetPoint("BOTTOMLEFT", ui.content, "BOTTOMLEFT", 0, 0)
        ui.rowArea:SetPoint("BOTTOMRIGHT", ui.content, "BOTTOMRIGHT", 0, 0)

        local data = ui.buildData()
        local top = 84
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
                elseif rec.kind == "mail" or rec.kind == "auction" then fillLogRow(row, rec, cols)
                else fillItemRow(row, rec, cols, view) end
            else
                row.rec = nil
            end
        end

        local where = ns.where()
        if ui.wantPrices and ns.ahOpen then
            for _, e in ipairs(ns.entries) do
                if e.itemID == ui.wantPrices and not e.gone then
                    local row = ns.sellRow(e)
                    local state = ns.priceState(row)
                    -- a check that found no listings still opens the panel: the last known price is offered there
                    if ns.priceTiers(row) or state == "none" or state == "failed" then ui.wantPrices = nil; ui.showPrices(row)
                    elseif state == nil then ns.checkPrice(row) end
                    break
                end
            end
        end
        if ui.priceFrame and ui.priceFrame:IsShown() then ui.drawPrices() end
        if ui.mailPanel and ui.mailPanel:IsShown() then ui.drawMail() end
        ui.actionBtn:Hide()
        if ui.tab == "sell" then
            local list = Logic.sellList(ns.entries, d)
            local sellable = {}
            for _, e in ipairs(list) do
                if e.vendorUnit > 0 and Logic.matches(ui.search.sell, e.name, e.categoryName) and passesFilter(e) then sellable[#sellable + 1] = e end
            end
            ui.footL:SetText(("Sellable: %d items, %s"):format(#sellable, Logic.money(Logic.sum(sellable))))
            ui.footM:SetText(scanText())
            if where == "mail" and ui.filter == "auction" then
                local ready = #ns.mailCandidates()
                ui.actionBtn:SetText(("Send all (%d)"):format(ready))
                ui.actionBtn:SetEnabled(ready > 0)
                ui.actionBtn:Show()
                ui.footM:SetText("|cff999999Everything goes to " .. (ns.mailTarget() or "nobody yet") .. ".|r")
            end
        elseif ui.tab == "sold" then
            local n, total = 0, 0
            for _, r in ipairs(d.sold) do
                if r.session == ns.session and not r.back then n, total = n + 1, total + (r.total or 0) end
            end
            ui.footL:SetText(("Sold this session: %d items, %s"):format(n, Logic.money(total)))
            ui.clearBtn:Show()
        elseif ui.tab == "mail" then
            local n = 0
            for _, r in ipairs(d.mailLog) do if r.session == ns.session then n = n + r.count end end
            ui.footL:SetText(("Mailed this session: %d items"):format(n))
            ui.clearBtn:Show()
        elseif ui.tab == "auction" then
            ui.footL:SetText(scanText())
            ui.footM:SetText("|cff999999" .. (d.opts.auctionProfit == "gain" and "Gold shown is the profit over the vendor price." or "Gold shown is what you received after the AH cut.") .. "|r")
            ui.clearBtn:Show()
        else
            local n = lm == "auto" and Logic.count(d.auto) or #Logic.ignoreList(d)
            ui.footL:SetText(n .. " items")
            ui.footM:SetText("|cff999999" .. (lm == "ignored" and "Click a row to remove it. Right-click to change who it applies to. Drag an item here to add it." or "Click a row to remove it. Drag an item here to add it.") .. "|r")
        end
        ui.footM:ClearAllPoints()
        if ui.actionBtn:IsShown() then
            ui.footM:SetPoint("RIGHT", ui.actionBtn, "LEFT", -8, 0)
        elseif ui.clearBtn:IsShown() then
            ui.footM:SetPoint("RIGHT", ui.clearBtn, "LEFT", -8, 0)
        else
            ui.footM:SetPoint("RIGHT", ui.footer, "RIGHT", -8, 0)
        end
    end
end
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
        if lm == "ignored" then
            if button == "RightButton" then ui.ignoreChoices(rec.e)
            else Logic.setIgnored(d, rec.e.itemID, false); ns.updateUI() end
            return
        end
        if lm == "auto" then Logic.setAuto(d, rec.e.itemID, false) end
        ns.updateUI()
        return
    end
    if rec.kind == "item" and not rec.e.gone then
        local action, rule = Logic.clickAction(d.opts, button)
        ui.runAction(rec.e, action, rule)
    end
end

-- A box being typed in keeps its text until it loses focus, and clicking a button does not take focus away.
local function commitEdits(boxes)
    for _, box in ipairs(boxes) do
        local apply = box:HasFocus() and box:GetScript("OnEditFocusLost")
        if apply then apply(box) end
    end
end

function ui.drawMail()
    local p = ui.mailPanel
    if not (p and p:IsShown() and p.e) then return end
    if ui.tab ~= "sell" or ns.where() ~= "mail" then p:Hide() return end
    ui.mailBase = ui.mailBase or (p.e.stacks and p.e.stacks[1]) or p.e
    p.e = ns.stackedRow(ui.mailBase)
    if p.e.count == 0 then p:Hide() return end
    local e = p.e
    p.icon:Set(e.icon, e.quality, ns.mailQtyFor(e))
    p.title:SetText(e.name or "Item")
    p.availText:SetText("of " .. e.count)
    if not p.qty:HasFocus() then p.qty:Refresh() end
    p.to:Refresh()
    local first = (e.stacks and e.stacks[1]) or e
    local why = ns.mailBlock(first)
    p.why:SetText(why and ("|cffff8080" .. why .. "|r") or "")
    p.send:SetEnabled(why == nil)
end

function ui.showMail(e)
    local p = ui.mailPanel
    if not p then
        p = CreateFrame("Frame", nil, ui.frame)
        ui.mailPanel = p
        p:SetFrameStrata("DIALOG")
        p:EnableMouse(true)
        p:SetSize(360, 210)
        p:SetPoint("TOPLEFT", ui.frame, "TOPRIGHT", 6, 0)
        p.bg = Skin.tex(p, "BACKGROUND", "bg")
        p.bg:SetAllPoints()
        Skin.border(p)

        p.icon = makeIconBox(p)
        p.icon:ClearAllPoints()
        p.icon:SetPoint("TOPLEFT", 10, -10)
        p.title = Skin.fs(p, 14, "accent", "LEFT")
        p.title:SetPoint("TOPLEFT", ui.iconSize() + 20, -14)
        p.title:SetWidth(300 - ui.iconSize())
        p.title:SetWordWrap(false)

        local function label(text, y)
            local l = Skin.fs(p, 12, "dim", "LEFT")
            l:SetPoint("TOPLEFT", 10, y)
            l:SetText(text)
        end
        label("Quantity", -64)
        p.qty = ui.edit(p, 58, function() return ns.mailQtyFor(p.e) end, function(v) ns.setMailQty(p.e, v) end, 6)
        p.qty:SetPoint("TOPLEFT", 86, -60)
        p.max = ui.button(p, "Max", 46, 22, function() ns.setMailQty(p.e, nil); ns.updateUI() end)
        p.max:SetPoint("LEFT", p.qty, "RIGHT", 6, 0)
        p.availText = Skin.fs(p, 12, "dim", "LEFT")
        p.availText:SetPoint("LEFT", p.max, "RIGHT", 8, 0)

        label("Send to", -98)
        p.to = ui.picker(p, 190, function()
            return ns.mailTarget() or "Choose..."
        end, function(btn) ui.recipientPopup(btn, function(name) ns.mailOverride = name; ns.updateUI() end) end)
        p.to:SetPoint("TOPLEFT", 86, -94)
        p.why = Skin.fs(p, 12, "text", "LEFT")
        p.why:SetPoint("TOPLEFT", 10, -128)
        p.why:SetWidth(340)
        p.why:SetJustifyH("LEFT")

        p.send = ui.button(p, "Send", 100, 26, function()
            commitEdits({ p.qty })
            local item = p.e
            local qty = ns.mailQtyFor(item)
            ns.mailItems(ns.mailPlan(item, qty))
        end)
        p.send:SetPoint("BOTTOMRIGHT", -10, 10)
        p.close = ui.button(p, "Close", 100, 26, function() p:Hide() end)
        p.close:SetPoint("BOTTOMLEFT", 10, 10)
    end
    if ui.priceFrame then ui.priceFrame:Hide() end
    p.e = e
    ui.mailBase = nil
    p:Show()
    ui.drawMail()
end

-- Only one duration is chosen at a time. It uses the same skinned tick box as the rest of the addon.
local function radioButton(parent, text, onClick)
    local b = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    b:SetSize(20, 20)
    b.label = Skin.fs(parent, 13, "text", "LEFT")
    b.label:SetPoint("LEFT", b, "RIGHT", 2, 0)
    b.label:SetText(text)
    b:SetScript("OnClick", onClick)
    Skin.widget("check", b)
    function b:SetOn(v) self:SetChecked(v and true or false) end
    return b
end

local PRICE_ROW_H = 22
local PRICE_TOP = 214

function ui.drawPrices()
    local p = ui.priceFrame
    if not (p and p:IsShown() and p.e) then return end
    local e = p.e
    if not ns.priceChecked(e) or ui.tab ~= "sell" or not ns.ahOpen then p:Hide() return end
    local tiers = ns.priceTiers(e) or {}
    if #tiers > 0 or ns.priceState(e) == "checking" then
        p.note:SetText("Click a listing to price at it, less your undercut. Or type a price.")
    elseif ns.listingFor(e) then
        p.note:SetText("No listings found. The price is the last one seen for this item. Post at it, or type a price.")
    else
        p.note:SetText("No listings found and no earlier price is known. Type a price to post.")
    end
    p.icon:Set(e.icon, e.quality, ns.saleQty(e))
    p.title:SetText(e.name or "Item")
    local avail = ns.available(e)
    p.availText:SetText("of " .. avail)
    for _, box in ipairs({ p.qty, p.gold, p.silver, p.copper }) do
        if not box:HasFocus() then box:Refresh() end
    end
    for h, btn in pairs(p.hours) do btn:SetOn(ns.saleHours(e) == h) end
    local unit = ns.listingFor(e)
    local qty = ns.saleQty(e)
    local dep = ns.deposit(e)
    p.deposit:SetText(dep and Logic.money(dep) or "-")
    p.total:SetText(unit and Logic.money(unit * qty) or "-")
    p.post:SetEnabled(ns.postBlock(e) == nil)
    local checking = ns.priceState(e) == "checking"
    p.refresh:SetText(checking and "Checking" or "Refresh")
    p.refresh:SetEnabled(not checking)

    local chosen = ns.pickedPrice(e)
    local lowest
    for _, t in ipairs(tiers) do if not t.mine then lowest = t.price break end end
    local fit = math.max(1, math.min(#p.rows, math.floor((p:GetHeight() - PRICE_TOP - 96) / PRICE_ROW_H)))
    p.offset = math.max(0, math.min(p.offset, #tiers - fit))
    local custom = ns.sale(e).price ~= nil
    for i, row in ipairs(p.rows) do
        local t = i <= fit and tiers[p.offset + i]
        if t then
            row.t = t
            row.price:SetText(Logic.money(t.price))
            row.qty:SetText(tostring(t.qty))
            row.mine:SetText(t.mine and "Yours" or "")
            row.sel:SetShown(not custom and (chosen or lowest) == t.price and not t.mine)
            row:Show()
        else
            row:Hide()
        end
    end
end

function ui.showPrices(e)
    local p = ui.priceFrame
    if not p then
        p = CreateFrame("Frame", nil, ui.frame)
        ui.priceFrame = p
        p:SetFrameStrata("DIALOG")
        p:EnableMouse(true)
        p:SetWidth(360)
        p:SetPoint("TOPLEFT", ui.frame, "TOPRIGHT", 6, 0)
        p:SetPoint("BOTTOMLEFT", ui.frame, "BOTTOMRIGHT", 6, 0)
        p.bg = Skin.tex(p, "BACKGROUND", "bg")
        p.bg:SetAllPoints()
        Skin.border(p)

        p.icon = makeIconBox(p)
        p.icon:ClearAllPoints()
        p.icon:SetPoint("TOPLEFT", 10, -10)
        p.title = Skin.fs(p, 14, "accent", "LEFT")
        p.title:SetPoint("TOPLEFT", ui.iconSize() + 20, -14)
        p.title:SetWidth(230 - ui.iconSize())
        p.title:SetWordWrap(false)

        local function label(text, y)
            local l = Skin.fs(p, 12, "dim", "LEFT")
            l:SetPoint("TOPLEFT", 10, y)
            l:SetText(text)
            return l
        end
        local function current() return ns.listingFor(p.e) or 0 end
        local function coin(part) return select(part, Logic.splitCopper(current())) end
        local function setCoin(part)
            return function(v)
                local parts = { Logic.splitCopper(current()) }
                parts[part] = v
                ns.sale(p.e).price = math.max(1, Logic.toCopper(parts[1], parts[2], parts[3]))
            end
        end

        p.refresh = ui.button(p, "Refresh", 76, 22, function()
            ns.checkPrice(p.e, true)
            ns.updateUI()
        end)
        p.refresh:SetPoint("TOPRIGHT", -10, -12)
        ui.setTip(p.refresh, "Refresh prices", "Reads the listings on the auction house again.")

        label("Quantity", -64)
        p.qty = ui.edit(p, 58, function() return ns.saleQty(p.e) end, function(v) ns.sale(p.e).qty = math.max(1, v) end, 6)
        p.qty:SetPoint("TOPLEFT", 86, -60)
        p.max = ui.button(p, "Max", 46, 22, function() ns.sale(p.e).qty = nil; ns.updateUI() end)
        p.max:SetPoint("LEFT", p.qty, "RIGHT", 6, 0)
        p.availText = Skin.fs(p, 12, "dim", "LEFT")
        p.availText:SetPoint("LEFT", p.max, "RIGHT", 8, 0)

        label("Duration", -92)
        p.hours = {}
        for i, h in ipairs({ 2, 8, 24 }) do
            local b = radioButton(p, h .. "h", function() ns.sale(p.e).hours = h; ns.updateUI() end)
            b:SetPoint("TOPLEFT", 86 + (i - 1) * 58, -90)
            p.hours[h] = b
        end

        label("Price each", -120)
        p.gold = ui.edit(p, 58, function() return coin(1) end, setCoin(1), 6)
        p.gold:SetPoint("TOPLEFT", 86, -116)
        local gl = Skin.fs(p, 12, "dim", "LEFT"); gl:SetPoint("LEFT", p.gold, "RIGHT", 3, 0); gl:SetText("g")
        p.silver = ui.edit(p, 34, function() return coin(2) end, setCoin(2), 2)
        p.silver:SetPoint("LEFT", gl, "RIGHT", 8, 0)
        local sl = Skin.fs(p, 12, "dim", "LEFT"); sl:SetPoint("LEFT", p.silver, "RIGHT", 3, 0); sl:SetText("s")
        p.copper = ui.edit(p, 34, function() return coin(3) end, setCoin(3), 2)
        p.copper:SetPoint("LEFT", sl, "RIGHT", 8, 0)
        local cl = Skin.fs(p, 12, "dim", "LEFT"); cl:SetPoint("LEFT", p.copper, "RIGHT", 3, 0); cl:SetText("c")

        label("Deposit", -150)
        p.deposit = Skin.fs(p, 12, "text", "LEFT")
        p.deposit:SetPoint("TOPLEFT", 86, -150)
        label("Total", -172)
        p.total = Skin.fs(p, 12, "text", "LEFT")
        p.total:SetPoint("TOPLEFT", 86, -172)

        p.post = ui.button(p, "Post", 100, 26, function()
            commitEdits({ p.qty, p.gold, p.silver, p.copper })
            local item = p.e
            if ns.postBlock(item) then return end
            if ns.postOne(item) then ns.dequeue(item) end
            ns.refresh()
        end)
        p.post:SetPoint("TOPRIGHT", -10, -150)

        local rule = Skin.tex(p, "ARTWORK", "accent")
        rule:SetHeight(1)
        rule:SetPoint("TOPLEFT", 6, -(PRICE_TOP - 22))
        rule:SetPoint("TOPRIGHT", -6, -(PRICE_TOP - 22))
        rule:SetAlpha(0.5)
        local head = Skin.fs(p, 12, "dim", "LEFT")
        head:SetPoint("TOPLEFT", 12, -(PRICE_TOP - 16))
        head:SetText("Price each")
        local headQty = Skin.fs(p, 12, "dim", "RIGHT")
        headQty:SetPoint("TOPRIGHT", -16, -(PRICE_TOP - 16))
        headQty:SetText("Available")

        p.rows = {}
        for i = 1, 16 do
            local r = CreateFrame("Button", nil, p)
            r:SetHeight(PRICE_ROW_H)
            r:SetPoint("TOPLEFT", p, "TOPLEFT", 4, -PRICE_TOP - (i - 1) * PRICE_ROW_H)
            r:SetPoint("TOPRIGHT", p, "TOPRIGHT", -4, -PRICE_TOP - (i - 1) * PRICE_ROW_H)
            r.sel = Skin.tex(r, "BACKGROUND", "tabOn")
            r.sel:SetAllPoints()
            r.hl = r:CreateTexture(nil, "HIGHLIGHT")
            r.hl:SetAllPoints()
            r.hl:SetColorTexture(1, 1, 1, 0.07)
            r.price = Skin.fs(r, 12, "text", "LEFT")
            r.price:SetPoint("LEFT", 8, 0)
            r.mine = Skin.fs(r, 12, "accent", "LEFT")
            r.mine:SetPoint("LEFT", 150, 0)
            r.qty = Skin.fs(r, 12, "text", "RIGHT")
            r.qty:SetPoint("RIGHT", -12, 0)
            r:EnableMouseWheel(true)
            r:SetScript("OnMouseWheel", function(_, delta) p.offset = p.offset - delta * 3; ui.drawPrices() end)
            r:SetScript("OnClick", function(self)
                if self.t and not self.t.mine then
                    ns.pickPrice(p.e, self.t.price)
                    ns.updateUI()
                end
            end)
            p.rows[i] = r
        end
        p:EnableMouseWheel(true)
        p:SetScript("OnMouseWheel", function(_, delta) p.offset = p.offset - delta * 3; ui.drawPrices() end)

        p.note = Skin.fs(p, 12, "dim", "LEFT")
        p.note:SetPoint("BOTTOMLEFT", 10, 40)
        p.note:SetWidth(340)
        p.note:SetJustifyH("LEFT")
        p.close = ui.button(p, "Close", 100, 26, function() p:Hide() end)
        p.close:SetPoint("BOTTOMRIGHT", -8, 10)
    end
    p.e = e
    p.offset = 0
    p:Show()
    ui.drawPrices()
end

function ui.shownEntries()
    local out = {}
    for _, e in ipairs(Logic.sellList(ns.entries or {}, db())) do
        if Logic.matches(ui.search.sell, e.name, e.categoryName) and passesFilter(e) then out[#out + 1] = e end
    end
    return out
end

-- Queue All: each item not already queued goes where its recommendation points. What cannot go there is counted, not forced.
function ui.bulkQueue(list)
    local d, seen = db(), {}
    for _, e in ipairs(list) do
        if not seen[e.itemID] then
            seen[e.itemID] = true
            if not (queuedFor(e, "auction") or queuedFor(e, "vendor")) then
                local rec = ns.recommendation(e)
                if rec == "auction" and not e.bound then
                    d.queue[e.itemID] = "once"
                elseif rec == "vendor" and not e.inSet and e.vendorUnit > 0 then
                    d.queue[e.itemID] = "vendor"
                end
            end
        end
    end
    ns.updateUI()
end

-- Remove All: takes the shown items out of the queue. The Auto-Sell List is a standing list and is left alone.
function ui.bulkRemove(list)
    local d, seen = db(), {}
    for _, e in ipairs(list) do
        if not seen[e.itemID] then
            seen[e.itemID] = true
            d.queue[e.itemID] = nil
        end
    end
    ns.updateUI()
end

function ns.resetFilter()
    ui.filter = "all"
    ui.queuedOnly.all, ui.queuedOnly.auction, ui.queuedOnly.vendor = false, false, false
    ui.offset = 0
end

function ns.showQueue()
    ui.filter = "auction"
    ui.queuedOnly.auction = true
    ui.search.sell = ""
    if ns.showUI then ns.showUI() end
    ui.setTab("sell")
end

local function mainAction()
    local w = ns.where()
    if w == "vendor" then return "sell" end
    if w == "mail" or w == "auction" then return "now" end
    return "later"
end

-- why an action cannot be done to this item right now, or nil
function ui.blockReason(e, action)
    if action == "sell" then
        return nil
    elseif action == "auction" then
        if e.bound then return "This item is soulbound, so it cannot be mailed or posted." end
    elseif action == "auto" then
        if e.inSet and not db().auto[e.itemID] then return "Items in an equipment set cannot be sold automatically." end
    end
end

function ui.runAction(e, action, rule)
    if action == "main" then action = mainAction() end
    if action == "auto" then action, rule = "sell", "always" end
    if action == "auctionalways" then action, rule = "auction", "always" end
    if action == "menu" then ui.openMenu(e) return end
    if action == "keep" then ui.askKeep(e) return end
    if action == "none" then return end
    local d = db()
    if action == "unqueue" then
        d.queue[e.itemID] = nil
        Logic.setAuto(d, e.itemID, false)
        ns.updateUI()
        return
    end
    local forceQueue = action == "queue"
    if action == "now" then
        local w = ns.where()
        if w == "mail" and not e.bound then
            ui.showMail(ns.stackedRow(e))
            return
        end
        if w == "auction" and not e.bound then
            ui.wantPrices = e.itemID
            ns.checkPrice(ns.sellRow(e))
            ns.updateUI()
            return
        end
        action = "auction"
    end
    if action == "later" or forceQueue then
        local rec = ns.recommendation(e)
        if rec == "auction" or rec == "scan" then action = "auction"
        elseif e.vendorUnit > 0 then action = "sell"
        else return end
    end
    if ui.blockReason(e, action) then return end
    if action == "sell" and rule == "always" then
        if e.inSet then return end
        Logic.setAuto(d, e.itemID, true)
        d.queue[e.itemID] = nil
        if ns.merchantOpen then ns.sellOne(e, "Click") end
        ns.updateUI()
        return
    end
    if action == "sell" and rule == "remove" then
        d.queue[e.itemID] = nil
        Logic.setAuto(d, e.itemID, false)
        ns.updateUI()
        return
    end
    if action == "sell" and rule == "once" and d.auto[e.itemID] then
        Logic.setAuto(d, e.itemID, false)
    end
    if action == "sell" and (forceQueue or not ns.merchantOpen) then
        if d.queue[e.itemID] == "vendor" and rule == nil then
            d.queue[e.itemID] = nil
        elseif not e.inSet and e.vendorUnit ~= 0 then
            d.queue[e.itemID] = "vendor"
        end
        ns.updateUI()
        return
    end
    if ui.blockReason(e, action) then return end
    if action == "sell" then
        ns.sellOne(e, "Click")
    elseif action == "auction" then
        local w = ns.where()
        local queue = d.queue
        if rule == "remove" or (rule == nil and queue[e.itemID] and w ~= "mail" and w ~= "auction") then
            queue[e.itemID] = nil
            ns.updateUI()
            return
        end
        local mode = rule or "once"
        local kept = rule == nil and (queue[e.itemID] == "once" or queue[e.itemID] == "always") and queue[e.itemID]
        queue[e.itemID] = kept or mode
        if d.auto[e.itemID] then Logic.setAuto(d, e.itemID, false) end
        ns.updateUI()
    elseif action == "auto" then
        Logic.setAuto(d, e.itemID, not d.auto[e.itemID])
        ns.updateUI()
    elseif action == "ignore" then
        Logic.setIgnored(d, e.itemID, true, rule, time(), UnitLevel("player"))
        ns.updateUI()
    end
end

local IGNORE_FOR = {
    { "Always", nil }, { "For 1 day", { days = 1 } }, { "For 3 days", { days = 3 } }, { "For 7 days", { days = 7 } },
    { "For 14 days", { days = 14 } }, { "For 30 days", { days = 30 } },
    { "Until I gain 1 level", { levels = 1 } }, { "Until I gain 3 levels", { levels = 3 } },
    { "Until I gain 5 levels", { levels = 5 } }, { "Until I gain 10 levels", { levels = 10 } },
    { "Until I gain 15 levels", { levels = 15 } },
}

local FLY_ROWS = 14

local function buildFlyout(m)
    local fly = CreateFrame("Frame", nil, m)
    fly:SetFrameStrata("FULLSCREEN_DIALOG")
    fly:EnableMouse(true)
    fly:EnableMouseWheel(true)
    fly:SetSize(230, 100)
    fly.bg = Skin.tex(fly, "BACKGROUND", "field")
    fly.bg:SetAllPoints()
    Skin.border(fly)
    fly.rows = {}
    fly.more = Skin.fs(fly, 11, "dim", "LEFT")
    fly.offset = 0
    function fly:draw()
        local list = self.list or {}
        self.offset = math.max(0, math.min(self.offset, #list - FLY_ROWS))
        for i = 1, FLY_ROWS do
            local b = self.rows[i]
            if not b then
                b = CreateFrame("Button", nil, self)
                b:SetHeight(24)
                b:SetPoint("TOPLEFT", self, "TOPLEFT", 1, -2 - (i - 1) * 24)
                b:SetPoint("TOPRIGHT", self, "TOPRIGHT", -1, -2 - (i - 1) * 24)
                b.hl = b:CreateTexture(nil, "HIGHLIGHT")
                b.hl:SetAllPoints()
                b.hl:SetColorTexture(1, 1, 1, 0.1)
                b.text = Skin.fs(b, 13, "text", "LEFT")
                b.text:SetPoint("LEFT", 10, 0)
                b.text:SetPoint("RIGHT", -6, 0)
                b.text:SetWordWrap(false)
                self.rows[i] = b
            end
            local item = list[self.offset + i]
            if item then
                b.text:SetText(item.label)
                b.text:SetAlpha(item.off and 0.4 or 1)
                b.hl:SetShown(not item.off)
                b:SetScript("OnClick", function()
                    if item.off then return end
                    item.fn()
                    if item.keepOpen and self.source then
                        self.list = self.source()
                        self:draw()
                    else
                        m:Hide()
                    end
                end)
                b:Show()
            else
                b:Hide()
            end
        end
        local shown = math.min(#list, FLY_ROWS)
        self:SetHeight(4 + shown * 24 + (#list > FLY_ROWS and 16 or 0))
        self.more:ClearAllPoints()
        self.more:SetPoint("BOTTOMLEFT", self, "BOTTOMLEFT", 10, 3)
        self.more:SetText(#list > FLY_ROWS and "Scroll for more." or "")
    end
    fly:SetScript("OnMouseWheel", function(self, delta) self.offset = self.offset - delta; self:draw() end)
    fly:Hide()
    return fly
end

-- Choices: { label, fn } or { label, sub = function() return { { label, fn, keepOpen, off }, ... } end } for a flyout.
-- The title is a header, so it reads apart from the choices. anchor places the popup under a button instead of at the cursor.
function ui.popup(title, choices, anchor)
    local m = ui.choiceMenu
    if not m then
        m = CreateFrame("Frame", nil, UIParent)
        m:SetFrameStrata("FULLSCREEN_DIALOG")
        m:EnableMouse(true)
        m:SetSize(230, 200)
        m.bg = Skin.tex(m, "BACKGROUND", "field")
        m.bg:SetAllPoints()
        Skin.border(m)
        m.title = Skin.fs(m, 13, "accent", "LEFT")
        m.title:SetPoint("TOPLEFT", 10, -7)
        m.title:SetWidth(210)
        m.title:SetWordWrap(false)
        m.rule = Skin.tex(m, "ARTWORK", "accent")
        m.rule:SetHeight(1)
        m.rule:SetPoint("TOPLEFT", 6, -26)
        m.rule:SetPoint("TOPRIGHT", -6, -26)
        m.rule:SetAlpha(0.5)
        m.items = {}
        m.fly = buildFlyout(m)
        local catcher = CreateFrame("Button", nil, UIParent)
        catcher:SetAllPoints(UIParent)
        catcher:SetFrameStrata("FULLSCREEN")
        catcher:RegisterForClicks("AnyUp", "AnyDown")
        catcher:SetScript("OnClick", function() m:Hide() end)
        catcher:Hide()
        m:Hide()
        m:SetScript("OnShow", function() catcher:Show() end)
        m:SetScript("OnHide", function() catcher:Hide(); m.fly:Hide() end)
        ui.choiceMenu = m
    end
    m.fly:Hide()
    m.title:SetText(title)
    for i, c in ipairs(choices) do
        local b = m.items[i]
        if not b then
            b = CreateFrame("Button", nil, m)
            b:SetHeight(24)
            b.hl = b:CreateTexture(nil, "HIGHLIGHT")
            b.hl:SetAllPoints()
            b.hl:SetColorTexture(1, 1, 1, 0.1)
            b.text = Skin.fs(b, 13, "text", "LEFT")
            b.text:SetPoint("LEFT", 10, 0)
            b.arrow = Skin.fs(b, 13, "dim", "RIGHT")
            b.arrow:SetPoint("RIGHT", -8, 0)
            m.items[i] = b
        end
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", m, "TOPLEFT", 1, -30 - (i - 1) * 24)
        b:SetPoint("TOPRIGHT", m, "TOPRIGHT", -1, -30 - (i - 1) * 24)
        b.text:SetText(c[1])
        b.arrow:SetText(c.sub and ">" or "")
        b:SetScript("OnEnter", function(self)
            if c.sub then
                local fly = m.fly
                fly.source = c.sub
                fly.list = c.sub()
                if #fly.list == 0 then fly.list = { { label = "No one to show.", off = true, fn = function() end } } end
                fly.offset = 0
                fly:draw()
                fly:ClearAllPoints()
                fly:SetPoint("TOPLEFT", self, "TOPRIGHT", 0, 2)
                fly:Show()
            else
                m.fly:Hide()
            end
        end)
        b:SetScript("OnClick", function()
            if c.sub then return end
            m:Hide()
            c[2]()
        end)
        b:Show()
    end
    for i = #choices + 1, #m.items do m.items[i]:Hide() end
    m:SetHeight(34 + #choices * 24)
    m:ClearAllPoints()
    if anchor then
        m:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, 0)
    else
        local x, y = GetCursorPosition()
        local scale = UIParent:GetEffectiveScale()
        m:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale + 6, y / scale - 6)
    end
    m:Show()
end

local function knownCharacters()
    local d, names, seen = db(), {}, {}
    for name in pairs(d.chars or {}) do names[#names + 1] = name; seen[name] = true end
    if ns.me and not seen[ns.me] then names[#names + 1] = ns.me end
    table.sort(names)
    return names
end

function ui.ignoreChoices(e)
    local d = db()
    local id = e.itemID
    ui.popup(nameText(e, true), {
        { "All Characters", function() Logic.setIgnoreScope(d, id, "all", ns.me); ns.updateUI() end },
        { "Choose Characters", sub = function()
            local names = knownCharacters()
            local on = Logic.ignoreSet(d, id, names)
            local list = {}
            for _, name in ipairs(names) do
                list[#list + 1] = { label = (on[name] and "|cff7fd68a+|r  " or "    ") .. name, keepOpen = true, fn = function()
                    local set = Logic.ignoreSet(d, id, names)
                    if set[name] then set[name] = nil else set[name] = true end
                    if next(set) then Logic.setIgnoreScope(d, id, set, ns.me) else Logic.setIgnored(d, id, false) end
                    ns.updateUI()
                end }
            end
            return list
        end },
        { "Stop Ignoring", function() Logic.setIgnored(d, id, false); ns.updateUI() end },
    })
end

if StaticPopupDialogs then
    StaticPopupDialogs["GOINGFORASONG_NAME"] = {
        text = "Who should get the mail? Type a character name.",
        button1 = ACCEPT, button2 = CANCEL,
        hasEditBox = 1, maxLetters = 40,
        OnAccept = function(self)
            local box = self.editBox or self.EditBox
            local name = ((box and box:GetText()) or ""):gsub("^%s+", ""):gsub("%s+$", "")
            if name ~= "" then (ui.nameSetter or function(n) db().opts.mailTo = n; ns.updateUI() end)(name) end
        end,
        EditBoxOnEnterPressed = function(self)
            local parent = self:GetParent()
            StaticPopupDialogs["GOINGFORASONG_NAME"].OnAccept(parent)
            parent:Hide()
        end,
        EditBoxOnEscapePressed = function(self) self:GetParent():Hide() end,
        timeout = 0, whileDead = true, hideOnEscape = true,
    }
end

function ui.recipientPopup(anchor, set)
    set = set or function(name) db().opts.mailTo = name; ns.updateUI() end
    ui.nameSetter = set
    local function pick(name) return function() set(name) end end
    if C_GuildInfo and C_GuildInfo.GuildRoster then C_GuildInfo.GuildRoster() end
    ui.popup("Send mail to", {
        { "My Characters", sub = function()
            local list = {}
            for _, name in ipairs(ns.mailCharacters()) do list[#list + 1] = { label = name, fn = pick(name) } end
            return list
        end },
        { "Guild Members", sub = function()
            local online, offline = {}, {}
            if IsInGuild and IsInGuild() and GetNumGuildMembers then
                for i = 1, GetNumGuildMembers() do
                    local name, _, _, _, _, _, _, _, isOnline = GetGuildRosterInfo(i)
                    if name then
                        name = Ambiguate and Ambiguate(name, "mail") or name
                        if ns.isSelf(name) then name = nil end
                    end
                    if name then
                        if isOnline then online[#online + 1] = name else offline[#offline + 1] = name end
                    end
                end
            end
            table.sort(online); table.sort(offline)
            local list = {}
            for _, name in ipairs(online) do list[#list + 1] = { label = name, fn = pick(name) } end
            for _, name in ipairs(offline) do list[#list + 1] = { label = "|cff999999" .. name .. "|r", fn = pick(name) } end
            return list
        end },
        { "Friends", sub = function()
            local online, offline = {}, {}
            if C_FriendList and C_FriendList.GetNumFriends then
                for i = 1, C_FriendList.GetNumFriends() do
                    local info = C_FriendList.GetFriendInfoByIndex(i)
                    if info and info.name and not ns.isSelf(info.name) then
                        if info.connected then online[#online + 1] = info.name else offline[#offline + 1] = info.name end
                    end
                end
            end
            table.sort(online); table.sort(offline)
            local list = {}
            for _, name in ipairs(online) do list[#list + 1] = { label = name, fn = pick(name) } end
            for _, name in ipairs(offline) do list[#list + 1] = { label = "|cff999999" .. name .. "|r", fn = pick(name) } end
            return list
        end },
        { "Type a name...", function() if StaticPopup_Show then StaticPopup_Show("GOINGFORASONG_NAME") end end },
    }, anchor)
end

function ui.dropItem()
    local mode = ui.listMode()
    if mode ~= "auto" and mode ~= "ignored" then return false end
    local kind, id = GetCursorInfo()
    if kind ~= "item" then return false end
    ClearCursor()
    if mode == "auto" then
        ns.addAuto(id)
    else
        Logic.setIgnored(db(), id, true, nil, time(), UnitLevel("player"))
        ns.updateUI()
    end
    return true
end

local MENU_ITEMS = { { "sell", "Sell to vendor", true }, { "auction", "Auction", true }, { "keep", "Keep an amount..." }, { "unqueue", "Remove from Queue" }, { "ignore", "Ignore Item", true } }

local function buildChoiceFlyout(menu, anchor, width, choices, action)
    local fly = CreateFrame("Frame", nil, menu)
    fly:SetFrameStrata("FULLSCREEN_DIALOG")
    fly:EnableMouse(true)
    fly:SetSize(width, 4 + #choices * 24)
    fly.bg = Skin.tex(fly, "BACKGROUND", "field")
    fly.bg:SetAllPoints()
    Skin.border(fly)
    fly.rows = {}
    for i, choice in ipairs(choices) do
        local b = CreateFrame("Button", nil, fly)
        b:SetHeight(24)
        b:SetPoint("TOPLEFT", fly, "TOPLEFT", 1, -2 - (i - 1) * 24)
        b:SetPoint("TOPRIGHT", fly, "TOPRIGHT", -1, -2 - (i - 1) * 24)
        b.hl = b:CreateTexture(nil, "HIGHLIGHT")
        b.hl:SetAllPoints()
        b.hl:SetColorTexture(1, 1, 1, 0.1)
        b.text = Skin.fs(b, 13, "text", "LEFT")
        b.text:SetPoint("LEFT", 10, 0)
        b.text:SetText(choice[1])
        b:SetScript("OnClick", function()
            menu:Hide()
            ui.runAction(menu.e, action, choice[2])
        end)
        fly.rows[i] = b
    end
    fly:SetPoint("TOPLEFT", anchor, "TOPRIGHT", 0, 0)
    fly:Hide()
    return fly
end

local function buildMenu()
    local m = CreateFrame("Frame", nil, UIParent)
    m:SetFrameStrata("FULLSCREEN_DIALOG")
    m:EnableMouse(true)
    m:SetSize(210, 30 + #MENU_ITEMS * 24)
    m.bg = Skin.tex(m, "BACKGROUND", "field")
    m.bg:SetAllPoints()
    Skin.border(m)
    m.titleIcon = m:CreateTexture(nil, "ARTWORK")
    m.titleIcon:SetSize(16, 16)
    m.titleIcon:SetPoint("TOPLEFT", 8, -6)
    m.titleIcon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    m.title = Skin.fs(m, 12, "dim", "LEFT")
    m.title:SetPoint("LEFT", m.titleIcon, "RIGHT", 6, 0)
    m.title:SetWidth(172)
    m.title:SetWordWrap(false)
    m.items = {}
    for i, it in ipairs(MENU_ITEMS) do
        local b = CreateFrame("Button", nil, m)
        b:SetHeight(24)
        b:SetPoint("TOPLEFT", m, "TOPLEFT", 1, -26 - (i - 1) * 24)
        b:SetPoint("TOPRIGHT", m, "TOPRIGHT", -1, -26 - (i - 1) * 24)
        b.hl = b:CreateTexture(nil, "HIGHLIGHT")
        b.hl:SetAllPoints()
        b.hl:SetColorTexture(1, 1, 1, 0.1)
        b.text = Skin.fs(b, 13, "text", "LEFT")
        b.text:SetPoint("LEFT", 10, 0)
        b.arrow = Skin.fs(b, 13, "dim", "RIGHT")
        b.arrow:SetPoint("RIGHT", -8, 0)
        b.arrow:SetText(it[3] and ">" or "")
        b:SetScript("OnClick", function()
            if b.reason then return end
            if it[1] == "sell" or it[1] == "auction" or it[1] == "ignore" then return end
            m:Hide()
            ui.runAction(m.e, it[1])
        end)
        b:SetScript("OnEnter", function(self)
            m.fly:SetShown(it[1] == "ignore")
            m.fly2:SetShown(it[1] == "auction" and not self.reason)
            m.fly3:SetShown(it[1] == "sell" and not self.reason)
            if not self.reason then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetText(self.shortLabel .. " is not available.", 1, 0.82, 0)
            GameTooltip:AddLine(self.reason, 1, 1, 1, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        m.items[i] = b
    end
    m.fly = buildChoiceFlyout(m, m.items[#MENU_ITEMS], 190, IGNORE_FOR, "ignore")
    m.fly2 = buildChoiceFlyout(m, m.items[2], 230, { { "Once", "once" }, { "Always", "always" } }, "auction")
    m.fly3 = buildChoiceFlyout(m, m.items[1], 250, { { "Once", "once" }, { "Always", "always" } }, "sell")
    local catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN")
    catcher:RegisterForClicks("AnyUp", "AnyDown")
    catcher:SetScript("OnClick", function() m:Hide() end)
    catcher:Hide()
    m:Hide()
    m:SetScript("OnShow", function() catcher:Show() end)
    m:SetScript("OnHide", function() catcher:Hide(); GameTooltip:Hide() end)
    m:Hide()
    return m
end

function ui.openMenu(e)
    ui.rowMenu = ui.rowMenu or buildMenu()
    local m = ui.rowMenu
    m.e = e
    m.fly:Hide()
    m.fly2:Hide()
    m.fly3:Hide()
    m.titleIcon:SetTexture(e.icon or 134400)
    m.title:SetText(nameText(e))
    for i, it in ipairs(MENU_ITEMS) do
        local b = m.items[i]
        local label = it[2]
        if it[1] == "unqueue" then
            local always = db().auto[e.itemID] ~= nil or db().queue[e.itemID] == "always"
            label = always and "Remove from Always" or "Remove from Queue"
        end
        if it[1] == "keep" then
            local n = db().keep[e.itemID]
            label = n and ("Keep an amount (" .. n .. ")...") or it[2]
        end
        if it[1] == "auction" then
            local q = db().queue[e.itemID]
            m.fly2.rows[1].text:SetText("Once" .. ((q == "once" or q == true) and "  *" or ""))
            m.fly2.rows[2].text:SetText("Always" .. (q == "always" and "  *" or ""))
            m.fly2:SetHeight(4 + 2 * 24)
        end
        if it[1] == "sell" then
            local q, auto = db().queue[e.itemID], db().auto[e.itemID]
            m.fly3.rows[1].text:SetText("Once" .. (q == "vendor" and "  *" or ""))
            m.fly3.rows[2].text:SetText("Always" .. (auto and "  *" or ""))
            m.fly3:SetHeight(4 + 2 * 24)
        end
        b.shortLabel = it[2]
        b.reason = ui.blockReason(e, it[1])
        b.text:SetText(label)
        b.text:SetAlpha(b.reason and 0.4 or 1)
    end
    local row = 0
    for i, it in ipairs(MENU_ITEMS) do
        local b = m.items[i]
        local show = it[1] ~= "unqueue" or db().queue[e.itemID] ~= nil or db().auto[e.itemID] ~= nil
        b:SetShown(show)
        if show then
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", m, "TOPLEFT", 1, -26 - row * 24)
            b:SetPoint("TOPRIGHT", m, "TOPRIGHT", -1, -26 - row * 24)
            row = row + 1
        end
    end
    m:SetHeight(30 + row * 24)
    local x, y = GetCursorPosition()
    local scale = UIParent:GetEffectiveScale()
    m:ClearAllPoints()
    m:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / scale + 6, y / scale - 6)
    m:Show()
end

local MODIFIER_KEYS = { LSHIFT = 1, RSHIFT = 1, LCTRL = 1, RCTRL = 1, LALT = 1, RALT = 1 }

-- A key the gamer gave to an action works while the mouse is over an item here; any other key goes on to the game.
function ui.rowKey(row, key)
    if InCombatLockdown() then return end
    local rec = row.rec
    local action, rule
    if rec and rec.kind == "item" and not rec.e.gone and not MODIFIER_KEYS[key] then
        local full = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "") .. key
        action, rule = Logic.keyAction(db().opts, full)
    end
    row:SetPropagateKeyboardInput(action == nil)
    if action then ui.runAction(rec.e, action, rule) end
end

function ui.rowTip(row)
    local rec = row.rec
    if not rec or rec.kind == "header" then return end
    GameTooltip:SetOwner(row, "ANCHOR_RIGHT")
    local e = rec.e
    if rec.kind == "sold" or rec.kind == "mail" then
        local r = rec.r
        if r.link then GameTooltip:SetHyperlink(r.link) else GameTooltip:SetText(r.name or "Item") end
        GameTooltip:Show()
        return
    end
    if e and e.gone then
        GameTooltip:SetText(e.name or "Item", 1, 1, 1)
        GameTooltip:AddLine("This item has left your bags. The row stays so the list does not move.", 0.7, 0.7, 0.7, true)
        GameTooltip:Show()
        return
    end
    if rec.kind == "auction" then
        GameTooltip:SetText(rec.s.name or "Item", 1, 1, 1)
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
        local w = ns.where()
        local tips = { vendor = "sell to the vendor", mail = "open the Mail panel", auction = "open the Prices panel" }
        GameTooltip:AddLine("|cffffd100Left-click|r " .. (tips[w] or "queue it for your next vendor, mailbox or auction house visit"), 0.7, 0.85, 1)
        GameTooltip:AddLine("|cffffd100Right-click|r open the menu", 0.7, 0.85, 1)
        for _, a in ipairs(Logic.KEY_ACTIONS) do
            local key = db().opts.keys and db().opts.keys[a.id]
            if key and key ~= "" then GameTooltip:AddLine("|cffffd100" .. Logic.keyName(key) .. "|r " .. a.label:lower(), 0.7, 0.85, 1) end
        end
        if ns.hasAuctionator() and db().opts.colRec ~= false then
            local lines = Logic.explain(e, db(), ns.ahAge(e))
            GameTooltip:AddLine(" ")
            for _, l in ipairs(lines) do GameTooltip:AddLine(l, 1, 1, 1, true) end
        end
        local failed = Logic.failLines(e, db())
        if failed then
            GameTooltip:AddLine(" ")
            for _, l in ipairs(failed) do GameTooltip:AddLine(l, 1, 0.82, 0, true) end
        end
        local tags = {}
        if e.inSet then tags[#tags + 1] = "|cff4cff6aSet|r: in an equipment set" .. ((e.setNames and e.setNames ~= "") and (" (" .. e.setNames .. ")") or "") end
        if e.bound then tags[#tags + 1] = "|cffff8a1fBound|r: soulbound" end
        if e.boe then tags[#tags + 1] = "|cff5cc8ffBoE|r: bind on equip" end
        if db().auto[e.itemID] then tags[#tags + 1] = MODE_ALWAYS .. "Always|r: sells to the vendor every visit (on the Auto-Sell List)" end
        local q = db().queue[e.itemID]
        if q == "vendor" then tags[#tags + 1] = MODE_QUEUED .. "Queued|r for " .. PLACE_VENDOR .. "Vendor|r: sells the next time you open a vendor"
        elseif q == "always" then tags[#tags + 1] = MODE_ALWAYS .. "Always|r for " .. PLACE_AUCTION .. "Auction|r: queued every time you visit a mailbox or auction house"
        elseif q then tags[#tags + 1] = MODE_QUEUED .. "Queued|r for " .. PLACE_AUCTION .. "Auction|r: waits for your next mailbox or auction house visit" end
        for _, t in ipairs(tags) do GameTooltip:AddLine(t, 0.8, 0.8, 0.8) end
    end
    GameTooltip:Show()
end

local function buildModal()
    if ui.modal then return ui.modal end
    local m = CreateFrame("Frame", "GoingForASongConfirm", UIParent)
    m:SetSize(420, 200)
    m:SetFrameStrata("DIALOG")
    m:SetClampedToScreen(true)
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
    m.lead = Skin.fs(m, 12, "dim", "LEFT")
    m.lead:SetWordWrap(true)
    m.foot = Skin.fs(m, 11, "dim", "LEFT")
    m.foot:SetWordWrap(true)
    m.rows = {}
    for i = 1, 10 do
        local r = {}
        r.check = CreateFrame("CheckButton", nil, m, "UICheckButtonTemplate")
        r.check:SetSize(20, 20)
        Skin.widget("check", r.check)
        r.icon = m:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(18, 18)
        r.name = Skin.fs(m, 13, "text", "LEFT")
        r.name:SetWidth(170)
        r.name:SetWordWrap(false)
        r.why = Skin.fs(m, 11, "dim", "RIGHT")
        r.why:SetWidth(120)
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
    m.icon:Hide(); m.name:Hide(); m.value:Hide(); m.more:Hide(); m.lead:Hide(); m.foot:Hide()
    for _, r in ipairs(m.rows) do r.check:Hide(); r.icon:Hide(); r.name:Hide(); r.why:Hide() end
end

local function place(m)
    m:ClearAllPoints()
    if ui.frame and ui.frame:IsShown() then m:SetPoint("CENTER", ui.frame, "CENTER", 0, 20) else m:SetPoint("CENTER") end
end

-- Asks how many of an item to keep; selling, posting and mailing then deal only with the amount above it.
local function buildKeep()
    local m = CreateFrame("Frame", "GoingForASongKeep", UIParent)
    m:SetSize(380, 190)
    m:SetFrameStrata("DIALOG")
    m:SetClampedToScreen(true)
    m:SetToplevel(true)
    m:EnableMouse(true)
    m.bg = Skin.tex(m, "BACKGROUND", "bg")
    m.bg:SetAllPoints()
    Skin.border(m, "accent")
    m.title = Skin.fs(m, 14, "accent", "LEFT")
    m.title:SetPoint("TOPLEFT", 14, -12)
    m.title:SetText("Keep an amount")
    m.icon = m:CreateTexture(nil, "ARTWORK")
    m.icon:SetSize(22, 22)
    m.icon:SetPoint("TOPLEFT", 14, -38)
    m.name = Skin.fs(m, 13, "text", "LEFT")
    m.name:SetPoint("LEFT", m.icon, "RIGHT", 8, 0)
    m.name:SetWidth(330)
    m.name:SetWordWrap(false)
    m.lead = Skin.fs(m, 12, "dim", "LEFT")
    m.lead:SetPoint("TOPLEFT", 14, -70)
    m.lead:SetWidth(352)
    m.lead:SetWordWrap(true)
    m.label = Skin.fs(m, 13, "text", "LEFT")
    m.label:SetPoint("BOTTOMLEFT", 14, 56)
    m.label:SetText("Keep")
    m.edit = ui.edit(m, 60, function() return m.start or 0 end, function() end, 5)
    m.edit:SetPoint("LEFT", m.label, "RIGHT", 10, 0)
    m.status = Skin.fs(m, 11, "dim", "LEFT")
    m.status:SetPoint("LEFT", m.edit, "RIGHT", 12, 0)
    m.status:SetWidth(220)
    m.status:SetWordWrap(false)
    m.cancel = ui.button(m, "Cancel", 90, 24, function() m:Hide() end)
    m.cancel:SetPoint("BOTTOMRIGHT", -14, 12)
    m.ok = ui.button(m, "Save", 90, 24, function()
        local n = tonumber(m.edit:GetText())
        db().keep[m.e.itemID] = (n and n > 0) and n or nil
        m:Hide()
        ns.refresh()
    end)
    m.ok:SetPoint("RIGHT", m.cancel, "LEFT", -8, 0)
    if UISpecialFrames then tinsert(UISpecialFrames, "GoingForASongKeep") end
    m:Hide()
    return m
end

function ui.askKeep(e)
    ui.keepDialog = ui.keepDialog or buildKeep()
    local m = ui.keepDialog
    local d = db()
    m.e = e
    m.start = d.keep[e.itemID] or 0
    m.icon:SetTexture(e.icon or 134400)
    m.name:SetText(nameText(e))
    m.lead:SetText("Anything above this amount is sold when you use Always for this item, to the vendor or at the auction house. Leave it at 0 to sell everything.")
    m.edit:Refresh()
    local on = d.auto[e.itemID] and "Always sell to vendor" or d.queue[e.itemID] == "always" and "Always auction"
    m.status:SetText(on and ("|cff999999" .. on .. "|r") or "|cffff8080Not on an Always list yet|r")
    m:ClearAllPoints()
    if ui.frame and ui.frame:IsShown() then m:SetPoint("CENTER", ui.frame, "CENTER", 0, 20) else m:SetPoint("CENTER") end
    m:Show()
end

-- A list with a tick box per item. cfg: title, lead, items { e, on, note }, okText(n), foot(n), onOk(chosen), stepwise.
-- A stepwise list stays open after each click, so the game sees one click per listing.
function ns.checklist(cfg)
    local m = buildModal()
    hideAll(m)
    m:SetWidth(470)
    m.offset = 0
    m.title:SetText(cfg.title)
    m.lead:ClearAllPoints()
    m.lead:SetPoint("TOPLEFT", 14, -36)
    m.lead:SetWidth(440)
    m.lead:SetText(cfg.lead or "")
    m.lead:Show()
    -- the window keeps the height it opened with, however short the list gets
    local fixedRows = math.min(#cfg.items, #m.rows)
    local roomForMore = #cfg.items > #m.rows
    local footH = 0

    local function draw()
        local list = {}
        for _, t in ipairs(cfg.items) do if not t.done then list[#list + 1] = t end end
        if #list == 0 then m:Hide() return end
        m.offset = math.max(0, math.min(m.offset, #list - #m.rows))
        local y = -40 - m.lead:GetStringHeight() - 8
        local top, shown = y, 0
        for i, r in ipairs(m.rows) do
            local t = list[m.offset + i]
            if t then
                shown = shown + 1
                r.check:ClearAllPoints()
                r.check:SetPoint("TOPLEFT", 12, y)
                r.check:SetChecked(t.on)
                r.check:SetEnabled(not t.blocked)
                r.check:SetScript("OnClick", function(self) t.on = self:GetChecked() and true or false; m.draw() end)
                r.check:Show()
                r.icon:ClearAllPoints()
                r.icon:SetPoint("LEFT", r.check, "RIGHT", 4, 0)
                r.icon:SetTexture(t.e.icon or 134400)
                r.icon:Show()
                r.name:ClearAllPoints()
                r.name:SetPoint("LEFT", r.icon, "RIGHT", 6, 0)
                r.name:SetWidth(250)
                r.name:SetText(nameText(t.e, true))
                r.name:Show()
                r.why:ClearAllPoints()
                r.why:SetPoint("RIGHT", m, "TOPRIGHT", -14, y - 11)
                r.why:SetText(t.note or "")
                r.why:Show()
                y = y - 24
            else
                r.check:Hide(); r.icon:Hide(); r.name:Hide(); r.why:Hide()
            end
        end
        y = top - fixedRows * 24
        local ticked = 0
        for _, t in ipairs(list) do if t.on then ticked = ticked + 1 end end
        m.more:Hide()
        if #list > shown + m.offset or m.offset > 0 then
            m.more:ClearAllPoints()
            m.more:SetPoint("TOPLEFT", 14, y - 2)
            m.more:SetText(("%d items in all. Scroll to see the rest."):format(#list))
            m.more:Show()
        end
        if roomForMore then y = y - 20 end
        m.foot:ClearAllPoints()
        m.foot:SetPoint("TOPLEFT", 14, y - 4)
        m.foot:SetWidth(440)
        m.foot:SetText(cfg.foot and cfg.foot(ticked) or "")
        m.foot:Show()
        footH = math.max(footH, m.foot:GetStringHeight())
        y = y - footH - 8
        m.ok:SetText(cfg.okText(ticked))
        m.ok:SetEnabled(ticked > 0)
        m:SetHeight(-y + 50)
        -- beside the panel, so the Advisor stays in view and can still be used
        m:ClearAllPoints()
        if ui.frame and ui.frame:IsShown() then
            m:SetPoint("TOPLEFT", ui.frame, "TOPRIGHT", 6, 0)
        else
            m:SetPoint("CENTER")
        end
    end
    m.draw = draw
    m:EnableMouseWheel(true)
    m:SetScript("OnMouseWheel", function(_, delta) m.offset = m.offset - delta; draw() end)
    m.cancel:ClearAllPoints()
    m.cancel:SetPoint("BOTTOMRIGHT", -14, 12)
    m.cancel:SetText(cfg.stepwise and "Close" or "Cancel")
    m.ok:ClearAllPoints()
    m.ok:SetPoint("RIGHT", m.cancel, "LEFT", -8, 0)
    m.ok:SetScript("OnClick", function()
        local chosen = {}
        for _, t in ipairs(cfg.items) do
            if t.on and not t.done then chosen[#chosen + 1] = t end
        end
        if cfg.stepwise then
            cfg.onOk(chosen, draw)
            draw()
        else
            m:Hide()
            cfg.onOk(chosen)
        end
    end)
    draw()
    m:Show()
end
