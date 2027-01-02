local _, ns = ...
local Skin = ns.Skin

local PAD, W, ROW, HEAD = 12, 340, 26, 24
local NUM_W, CHOICE_W = 52, 96

local TIME_UNITS = { { "minutes", "minutes" }, { "hours", "hours" }, { "days", "days" }, { "weeks", "weeks" } }
local KEEP_UNITS = { { "hours", "hours" }, { "days", "days" }, { "weeks", "weeks" }, { "months", "months" } }

-- A row may carry a check, a number box and a choice list; box rows sit indented in a border under the row before them,
-- faded while `when` is false so nothing moves.
local SECTIONS = {
    -- place: under the new design, the section lives in that Activity view's Settings tab instead of here
    {
        title = "Selling",
        place = "vendor",
        rows = {
            { check = "grayOn", label = "Sell grey items at a vendor" },
            { check = "autoOnOpen", label = "Sell the Auto-Sell List when a vendor opens" },
        },
    },
    {
        title = "Recommendations",
        rows = {
            { text = "Vendor wins when the auction house earns less than:" },
            {
                label = "More than vendor by",
                num = function(o)
                    return o.limitMode == "amount" and "limitCopper" or "limitPercent"
                end,
                max = function(o)
                    return o.limitMode == "amount" and 999999 or 1000
                end,
                choice = { key = "limitMode", { "percent", "percent" }, { "amount", "copper" } },
            },
            {
                box = function(o)
                    return o.limitMode == "amount"
                end,
                rows = {
                    {
                        label = "Count the amount per",
                        choice = { key = "basis", { "item", "item" }, { "stack", "stack" } },
                    },
                },
            },
            { check = "cutOn", label = "Subtract the 5% auction house cut" },
            {
                check = "safety",
                label = "Count one lost deposit as a cost",
                tip = "As if the listing fails once and the deposit is lost.",
            },
            { check = "staleOn", label = "Say Scan when the price is old" },
            {
                box = function(o)
                    return o.staleOn
                end,
                rows = {
                    {
                        label = "Older than",
                        num = "staleNum",
                        min = 1,
                        max = 99,
                        choice = { key = "staleUnit", unpack(TIME_UNITS) },
                    },
                },
            },
        },
    },
    {
        title = "Posting",
        place = "auction",
        rows = {
            {
                check = "hideGameAuction",
                label = "Hide the game's auction window",
                tip = "The auction house is used from the Activity panel's Auction tab. Turn off to see the game's own window too.",
            },
            {
                label = "Price",
                choice = { key = "postRule", wide = true, { "lowest", "Lowest found" }, { "undercut", "Undercut" } },
            },
            {
                box = function(o)
                    return o.postRule == "undercut"
                end,
                rows = {
                    {
                        label = "Undercut by",
                        num = "postUndercutNum",
                        min = 1,
                        max = 999,
                        choice = {
                            key = "postUndercutUnit",
                            { "copper", "copper" },
                            { "silver", "silver" },
                            { "gold", "gold" },
                            { "percent", "percent" },
                        },
                    },
                },
            },
            {
                label = "Listings last",
                choice = { key = "postHours", { 2, "2 hours" }, { 8, "8 hours" }, { 24, "24 hours" } },
            },
            { text = "A low listing is left out as bait when:" },
            { label = "Listings looked at", num = "baitListings", min = 1, max = 100 },
            { label = "Below the usual price, times", num = "baitOutlier", min = 1, max = 20 },
            { label = "Below the next price, percent", num = "baitJump", max = 100 },
            { label = "Price slope, percent", num = "baitSlope", max = 100 },
            { label = "Repair prices last, minutes", num = "repairFreshMins", min = 1, max = 120 },
        },
    },
    {
        title = "Mail",
        place = "mail",
        rows = {
            {
                label = "Auction character",
                name = "mailTo",
                tip = "The character who posts your auctions. At a mailbox on any other character, what you queued for Auction is ready to mail there. Leave empty for none.",
            },
            {
                check = "hideGameMail",
                label = "Hide the game's mail window",
                tip = "The mailbox is used from the Activity panel's Mailbox tab. Turn off to see the game's own window too.",
            },
            {
                check = "shareProfessions",
                account = true,
                label = "Share professions with Battle.net friends",
                onChange = function(on)
                    if on and ns.tellFriends then
                        ns.tellFriends()
                    end
                end,
                tip = "Tells Battle.net friends who use Going for a Song which professions your characters have, so their Mail to can suggest you. What friends share is shown either way.",
            },
            {
                label = "Disenchanter",
                name = "disenchanter",
                account = true,
                tip = "Who you mail gear to for disenchanting, for every character. Left empty, it is your one other character who is an Enchanter, if there is exactly one.",
            },
        },
    },
    {
        title = "History",
        rows = {
            { check = "keepForever", label = "Keep Vendored history forever" },
            {
                box = function(o)
                    return not o.keepForever
                end,
                rows = {
                    {
                        label = "Keep for",
                        num = "keepNum",
                        min = 1,
                        max = 999,
                        choice = { key = "keepUnit", unpack(KEEP_UNITS) },
                    },
                },
            },
            { check = "auctionHistForever", label = "Keep Auctioned history forever" },
            {
                box = function(o)
                    return not o.auctionHistForever
                end,
                rows = {
                    {
                        label = "Keep for",
                        num = "auctionHistNum",
                        min = 1,
                        max = 999,
                        choice = { key = "auctionHistUnit", unpack(KEEP_UNITS) },
                    },
                },
            },
            {
                label = "Auction sales show",
                choice = {
                    key = "auctionProfit",
                    wide = true,
                    { "received", "After the cut" },
                    { "gain", "Above vendor" },
                },
                tip = "After the cut: what the sale paid you. Above vendor: that less what the vendor would have paid.",
            },
            { text = "Mailed history is kept by the mail library." },
        },
    },
    {
        title = "Item tooltips",
        rows = {
            { check = "tipVendor", label = "Show the vendor price" },
            { check = "tipAuction", label = "Show the auction price" },
            { check = "tipDisenchant", label = "Show what disenchanting it is worth" },
            {
                box = function(o)
                    return o.tipDisenchant ~= false
                end,
                rows = {
                    { check = "tipMaterials", label = "List the materials it can give" },
                },
            },
        },
    },
    {
        title = "Professions window",
        rows = {
            {
                check = "craftCost",
                label = "Craft cost in the professions window",
                tip = "Under a recipe's reagents: what the reagents cost, what the result sells for and the profit after the cut.",
            },
        },
    },
    {
        title = "Window",
        rows = {
            -- the minimap setting is account-wide, outside the character's opts
            { check = "minimapHide", account = true, invert = true, label = "Show the minimap icon" },
            {
                label = "Window scale",
                choice = { key = "bagScale", { 0.9, "90%" }, { 1, "100%" }, { 1.15, "115%" }, { 1.3, "130%" } },
                tip = "The size of text and icons in the bag, bank and guild bank windows. Drag a window's corner to change its area.",
            },
            { check = "bagsHideEmpty", label = "Hide empty categories" },
            { check = "keepFilter", label = "Keep the category filter between views" },
            { check = "linkPreview", label = "Ctrl+Shift+click opens the chat box first" },
            {
                button = "Reset window layout",
                tip = "Docks the Activity panel beside Inventory again, at its first size.",
                onClick = function()
                    if ns.activity then
                        ns.activity.resetLayout()
                    end
                end,
            },
        },
    },
}
ns.SETTINGS = SECTIONS

local function opts()
    return ns.db().opts
end
local function store(row)
    return row.account and ns.db() or opts()
end

local function changed()
    if ns.applyMinimap then
        ns.applyMinimap()
    end
    if ns.applyScale then
        ns.applyScale()
    end
    if ns.activity then
        ns.activity.applyGames()
    end
    if ns.bags.frame and ns.bags.frame:IsShown() then
        ns.updateBags()
    end
    if ns.settingsPanel then
        ns.settingsPanel.paint()
    end
    for _, v in ipairs(ns.placeSettings or {}) do
        v.paint()
    end
end

local function tipOn(w, title, tip)
    w:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(title)
        if tip then
            GameTooltip:AddLine(tip, 1, 1, 1, true)
        end
        GameTooltip:Show()
    end)
    w:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
end

local function numKey(row, o)
    return type(row.num) == "function" and row.num(o) or row.num
end

local function numMax(row, o)
    return type(row.max) == "function" and row.max(o) or row.max
end

-- builds one row's widgets in parent at y; returns the painter for it
local function buildRow(parent, row, y, width)
    local w = {}
    if row.text then
        local t = Skin.fs(parent, 11, "dim", "LEFT")
        t:SetPoint("TOPLEFT", 8, y - 6)
        t:SetWidth(width - 16)
        t:SetText(row.text)
        return function() end, w
    end
    if row.button then
        local b = Skin.button(parent, row.button, 170, 22, 12)
        b:SetPoint("TOPLEFT", 8, y - 1)
        b:SetScript("OnClick", function()
            row.onClick()
        end)
        tipOn(b, row.button, row.tip)
        w.button = b
        return function(_, on)
            b:SetAlpha(on and 1 or 0.4)
            b:EnableMouse(on)
        end, w
    end
    local x = 8
    if row.check then
        local c = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
        c:SetSize(24, 24)
        c:SetPoint("TOPLEFT", x - 4, y)
        Skin.widget("check", c)
        c:SetScript("OnClick", function(self)
            local on = self:GetChecked() and true or false
            if row.invert then
                on = not on
            end
            store(row)[row.check] = on
            changed()
            if row.onChange then
                row.onChange(on)
            end
        end)
        tipOn(c, row.label, row.tip)
        w.check = c
        x = x + 22
    end
    local l = Skin.fs(parent, 12, "text", "LEFT")
    l:SetPoint("TOPLEFT", x, y - 6)
    l:SetText(row.label)
    w.label = l
    local right = -8
    if row.choice then
        local cw = row.choice.wide and 110 or CHOICE_W
        local d = Skin.dropdown(parent, cw, row.choice, function(v)
            store(row)[row.choice.key] = v
            changed()
        end)
        d:SetPoint("TOPRIGHT", parent, "TOPRIGHT", right, y - 1)
        tipOn(d, row.label, row.tip)
        w.choice = d
        right = right - cw - 6
    end
    if row.name then
        local eb = Skin.textBox(parent, 130, 40, 22)
        eb:SetPoint("TOPRIGHT", parent, "TOPRIGHT", right, y - 1)
        local function save(self)
            store(row)[row.name] = (self:GetText() or ""):match("^%s*(.-)%s*$")
            changed()
        end
        eb:SetScript("OnEnterPressed", function(self)
            save(self)
            self:ClearFocus()
        end)
        eb:SetScript("OnEditFocusLost", save)
        tipOn(eb, row.label, row.tip)
        w.name = eb
    end
    if row.num then
        local o = store(row)
        local st = Skin.stepper(parent, NUM_W, row.min or 0, numMax(row, o), function(n)
            local s2 = store(row)
            s2[numKey(row, s2)] = n
            changed()
        end)
        st:SetPoint("TOPRIGHT", parent, "TOPRIGHT", right, y - 1)
        w.num = st
    end
    local stop = w.num or w.name or w.choice
    l:SetPoint("RIGHT", stop or parent, stop and "LEFT" or "RIGHT", -6, 0)
    l:SetWordWrap(false)
    local function paint(o, on)
        local s = store(row)
        if w.check then
            local v = s[row.check] and true or false
            if row.invert then
                v = not v
            end
            w.check:SetChecked(v)
            w.check:SetEnabled(on)
        end
        if w.choice then
            w.choice:SetValue(s[row.choice.key])
            w.choice:SetOn(on)
        end
        if w.name and not (w.name.HasFocus and w.name:HasFocus()) then
            w.name:SetText(s[row.name] or "")
            w.name:EnableMouse(on)
        end
        if w.num then
            w.num:SetRange(row.min or 0, numMax(row, s))
            if not (w.num.eb.HasFocus and w.num.eb:HasFocus()) then
                w.num:SetValue(s[numKey(row, s)], true)
            end
            w.num:SetOn(on)
        end
        l:SetAlpha(on and 1 or 0.4)
    end
    return paint, w
end

local function buildSection(p, sec)
    local body = CreateFrame("Frame", nil, p)
    body:SetPoint("LEFT", p, "LEFT", PAD, 0)
    body:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)
    local width = W - 2 * PAD
    local painters, y = {}, 0
    sec.widgets = {}
    for _, row in ipairs(sec.rows) do
        if row.box then
            local box = CreateFrame("Frame", nil, body)
            box:SetPoint("TOPLEFT", body, "TOPLEFT", 16, y - 2)
            box:SetPoint("RIGHT", body, "RIGHT", 0, 0)
            box:SetHeight(#row.rows * ROW + 6)
            Skin.border(box)
            local inner = {}
            for i, r in ipairs(row.rows) do
                local paint, w = buildRow(box, r, -4 - (i - 1) * ROW, width - 16)
                inner[i] = paint
                sec.widgets[#sec.widgets + 1] = { row = r, w = w, box = box }
            end
            painters[#painters + 1] = function(o)
                local on = row.box(o) and true or false
                box:SetAlpha(on and 1 or 0.5)
                for _, paint in ipairs(inner) do
                    paint(o, on)
                end
            end
            y = y - #row.rows * ROW - 10
        else
            local paint, w = buildRow(body, row, y, width)
            painters[#painters + 1] = function(o)
                paint(o, true)
            end
            sec.widgets[#sec.widgets + 1] = { row = row, w = w }
            y = y - ROW
        end
    end
    body:SetHeight(-y + 4)
    sec.body, sec.paint = body, function(o)
        for _, f in ipairs(painters) do
            f(o)
        end
    end
    local head = CreateFrame("Button", nil, p)
    head:SetHeight(HEAD)
    head:SetPoint("LEFT", p, "LEFT", PAD, 0)
    head:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)
    head.text = Skin.fs(head, 13, "accent", "LEFT")
    head.text:SetPoint("LEFT", 0, 0)
    sec.head = head
end

local function panel()
    if ns.settingsPanel then
        return ns.settingsPanel
    end
    local bags = ns.bags
    local p = CreateFrame("Frame", "GoingForASongSettingsPanel", bags.frame)
    p:SetWidth(W)
    p:SetPoint("TOPLEFT", bags.frame, "TOPRIGHT", 4, 0)
    p:SetPoint("BOTTOMLEFT", bags.frame, "BOTTOMRIGHT", 4, 0)
    -- over the post, mail and buyback panels, which share this spot and come back when it closes
    p:SetFrameLevel((bags.frame:GetFrameLevel() or 1) + 30)
    p:EnableMouse(true)
    local bg = Skin.tex(p, "BACKGROUND", "bg")
    bg:SetAllPoints()
    Skin.border(p)
    local topLine = Skin.tex(p, "BORDER", "accent")
    topLine:SetPoint("TOPLEFT")
    topLine:SetPoint("TOPRIGHT")
    topLine:SetHeight(2)
    topLine:SetAlpha(0.6)
    p.title = Skin.fs(p, 15, "text", "LEFT")
    p.title:SetPoint("TOPLEFT", PAD, -PAD)
    p.title:SetText("Settings")
    p.close = Skin.button(p, "Close", 60, 22)
    p.close:SetPoint("TOPRIGHT", -PAD, -PAD + 4)
    p.close:SetScript("OnClick", function()
        p:Hide()
    end)
    p.open = 1
    for i, sec in ipairs(SECTIONS) do
        buildSection(p, sec)
        sec.head:SetScript("OnClick", function()
            p.open = (p.open == i) and 0 or i
            p.layout()
        end)
    end
    -- one section open at a time keeps the panel within the bag window's height
    function p.layout()
        local y = -PAD - 30
        -- a place's settings live in its Activity view's Settings tab
        for _, sec in ipairs(SECTIONS) do
            sec.head:SetShown(not sec.place)
            if sec.place then
                sec.body:Hide()
            end
        end
        for i, sec in ipairs(SECTIONS) do
            local open = p.open == i
            if not sec.place then
                sec.head:ClearAllPoints()
                sec.head:SetPoint("TOPLEFT", p, "TOPLEFT", PAD, y)
                sec.head:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)
                sec.head.text:SetText((open and "v  " or ">  ") .. sec.title)
                y = y - HEAD
                sec.body:ClearAllPoints()
                sec.body:SetPoint("TOPLEFT", p, "TOPLEFT", PAD, y)
                sec.body:SetPoint("RIGHT", p, "RIGHT", -PAD, 0)
                sec.body:SetShown(open)
                if open then
                    y = y - sec.body:GetHeight() - 4
                end
            end
        end
    end
    function p.paint()
        local o = opts()
        for _, sec in ipairs(SECTIONS) do
            sec.paint(o)
        end
    end
    p:SetScript("OnShow", function()
        p.layout()
        p.paint()
    end)
    p:Hide()
    ns.settingsPanel = p
    return p
end
ns.settingsPanelBuild = panel

-- One place's settings in its Activity view's Settings tab: the same rows as the cog's section, all open.
function ns.settingsInto(parent, place)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)
    holder:SetSize(W, 10)
    local view = { frame = holder, sections = {} }
    local y = -PAD
    for _, sec in ipairs(SECTIONS) do
        if sec.place == place then
            -- a copy, so the cog's own widgets for the section stay its own
            local mine = setmetatable({}, { __index = sec })
            buildSection(holder, mine)
            mine.head:SetPoint("TOPLEFT", holder, "TOPLEFT", PAD, y)
            mine.head.text:SetText(sec.title)
            y = y - HEAD
            mine.body:SetPoint("TOPLEFT", holder, "TOPLEFT", PAD, y)
            y = y - mine.body:GetHeight() - 8
            view.sections[#view.sections + 1] = mine
        end
    end
    function view.paint()
        local o = opts()
        for _, sec in ipairs(view.sections) do
            sec.paint(o)
        end
    end
    holder:SetScript("OnShow", view.paint)
    ns.placeSettings = ns.placeSettings or {}
    ns.placeSettings[#ns.placeSettings + 1] = view
    return view
end

function ns.toggleSettings()
    if not ns.bags.frame then
        return
    end
    local p = panel()
    p:SetShown(not p:IsShown())
end
