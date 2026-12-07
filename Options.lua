local _, ns = ...
local Logic, Skin = ns.Logic, ns.Skin
local db = ns.db

local function o() return db().opts end

local function setter(key)
    return function(v) o()[key] = v end
end

local function getter(key)
    return function() return o()[key] end
end

function ns.buildOptions(ui)
    ui.panels, ui.strips, ui.refreshers = {}, {}, {}
    local function track(w) ui.refreshers[#ui.refreshers + 1] = w return w end

    local function newForm(key)
        local p = CreateFrame("Frame", nil, ui.content)
        p:SetAllPoints()
        p:Hide()
        ui.panels[key] = p
        return { p = p, y = -10 }
    end

    local function check(form, indent, text, tipTitle, tipText, get, set)
        local c = ui.check(form.p, text, tipTitle, tipText, get, set)
        c:SetPoint("TOPLEFT", form.p, "TOPLEFT", 8 + indent * 24 + (form.ix or 0), form.y)
        track(c)
        form.y = form.y - 28
        return c
    end

    local function note(form, indent, text)
        local n = Skin.fs(form.p, 12, "dim", "LEFT")
        n:SetPoint("TOPLEFT", form.p, "TOPLEFT", 8 + indent * 24 + (form.ix or 0), form.y)
        n:SetWidth(500)
        n:SetWordWrap(true)
        n:SetText(text)
        form.y = form.y - n:GetStringHeight() - 8
        return n
    end

    local function line(form, indent, parts)
        local c = CreateFrame("Frame", nil, form.p)
        c:SetSize(490 - indent * 24, 24)
        local x = 0
        for _, part in ipairs(parts) do
            if type(part) == "string" then
                local fs = Skin.fs(c, 13, "text", "LEFT")
                fs:SetPoint("LEFT", c, "LEFT", x, 0)
                fs:SetText(part)
                x = x + fs:GetStringWidth() + 8
            else
                part:SetParent(c)
                part:ClearAllPoints()
                part:SetPoint("LEFT", c, "LEFT", x, 0)
                x = x + part:GetWidth() + 8
                if part.Refresh then track(part) end
            end
        end
        c:SetPoint("TOPLEFT", form.p, "TOPLEFT", 8 + indent * 24 + (form.ix or 0), form.y)
        form.y = form.y - 30
        return c
    end

    local function section(form, text)
        local s = Skin.fs(form.p, 13, "accent", "LEFT")
        s:SetPoint("TOPLEFT", form.p, "TOPLEFT", 10, form.y)
        s:SetText(text)
        form.y = form.y - 22
    end

    local function field(form, label, widget, indent)
        local fs = Skin.fs(form.p, 13, "text", "LEFT")
        fs:SetPoint("TOPLEFT", form.p, "TOPLEFT", 8 + (indent or 0) * 24 + (form.ix or 0), form.y - 3)
        fs:SetText(label)
        widget:SetParent(form.p)
        widget:ClearAllPoints()
        widget:SetPoint("TOPLEFT", form.p, "TOPLEFT", form.fx or 170, form.y)
        if widget.Refresh then track(widget) end
        form.y = form.y - 30
        return widget
    end

    -- the box title sits on the top border line, and the settings inside are indented under it
    local function legend(c, title)
        local t = Skin.fs(c, 13, "accent", "LEFT")
        t:SetText(title)
        local tf = CreateFrame("Frame", nil, c)
        tf:SetSize(t:GetStringWidth() + 12, 14)
        tf:SetPoint("TOPLEFT", c, "TOPLEFT", 10, 7)
        tf.mask = Skin.tex(tf, "BACKGROUND", "bg")
        tf.mask:SetPoint("LEFT", tf, "LEFT", 0, 0)
        tf.mask:SetPoint("RIGHT", tf, "RIGHT", 0, 0)
        tf.mask:SetHeight(3)
        t:SetParent(tf)
        t:ClearAllPoints()
        t:SetPoint("LEFT", tf, "LEFT", 6, 0)
    end

    -- settings that belong together sit in a bordered box; settings that depend on another are indented under it
    local function openBox(form, title)
        local c = CreateFrame("Frame", nil, form.p)
        c:SetPoint("TOPLEFT", form.p, "TOPLEFT", 6, form.y)
        c:SetPoint("TOPRIGHT", form.p, "TOPRIGHT", -6, form.y)
        c:SetHeight(60)
        c.bg = Skin.tex(c, "BACKGROUND", "rowA")
        c.bg:SetAllPoints()
        Skin.border(c)
        legend(c, title)
        return { p = c, y = -18, ix = 16, fx = 206, frame = c, outer = form, top = form.y }
    end
    local function closeBox(b)
        local h = -b.y + 4
        b.frame:SetHeight(h)
        b.outer.y = b.top - h - 12
    end

    local f = newForm("selling")
    f.y = -14
    local b = openBox(f, "When a vendor opens")
    check(b, 0, "Sell gray (poor quality) items.", "Sell gray items",
        "Sells poor quality (gray) items to the vendor every time you open one.\n\nExample: Ruined Pelt and Broken Fang sell without a click.",
        getter("grayOn"), setter("grayOn"))
    check(b, 0, "Sell the Auto-Sell List.", "Sell the Auto-Sell List on open",
        "Sells every item on the Auto-Sell List (the Rules tab) as soon as you open a vendor. Items in an equipment set are never sold this way.\n\nExample: add Linen Cloth to the list and it sells on every visit.",
        getter("autoOnOpen"), setter("autoOnOpen"))
    closeBox(b)
    b = openBox(f, "Ask before selling")
    check(b, 0, "Gear set items.", "Ask about gear set items",
        "Opens a confirmation window before an item that belongs to an equipment set is sold. Sets are read from the game's equipment manager.", getter("warnSet"), setter("warnSet"))
    check(b, 0, "Soulbound items.", "Ask about soulbound items",
        "Opens a confirmation window before a soulbound item is sold. A bound item cannot be bought again once the vendor's buyback list moves on.", getter("warnBound"), setter("warnBound"))
    check(b, 0, "Bind-on-equip items.", "Ask about bind-on-equip items",
        "Opens a confirmation window before an item that is bind on equip is sold. These can often be sold to other players.", getter("warnBoE"), setter("warnBoE"))
    local qualityCheck = check(b, 0, "Items of quality", "Ask about item quality",
        "Opens a confirmation window before an item of the chosen quality or better is sold. Untick it to skip this check.",
        getter("warnQualityOn"), setter("warnQualityOn"))
    local quality = ui.dropdown(b.p, 120, function()
        return { { value = 1, label = "Common" }, { value = 2, label = "Uncommon" }, { value = 3, label = "Rare" },
            { value = 4, label = "Epic" }, { value = 5, label = "Legendary" }, { value = 6, label = "Artifact" } }
    end, getter("warnQuality"), setter("warnQuality"))
    ui.setTip(quality, "Item quality", "Items of this quality or any better one ask first.")
    quality:SetPoint("LEFT", qualityCheck.label, "RIGHT", 8, 0)
    track(quality)
    local better = Skin.fs(b.p, 13, "text", "LEFT")
    better:SetPoint("LEFT", quality, "RIGHT", 8, 0)
    better:SetText("or better.")
    ui.qualityParts = { quality, better }
    local valueCheck = check(b, 0, "Stacks worth more than", "Ask about valuable stacks",
        "Opens a confirmation window when a stack would sell to the vendor for more than this amount.", getter("warnValueOn"), setter("warnValueOn"))
    local valueMoney = ui.money(b.p, getter("warnValueCopper"), setter("warnValueCopper"))
    valueMoney:SetPoint("LEFT", valueCheck.label, "RIGHT", 8, 0)
    for _, part in ipairs(valueMoney.parts) do
        ui.setTip(part, "Ask about valuable stacks", "Opens a confirmation window when a stack would sell to the vendor for more than this amount.")
    end
    track(valueMoney)
    closeBox(b)

    f = newForm("queueopt")
    f.y = -14
    b = openBox(f, "When the Advisor says Vendor")
    note(b, 0, "The Recommendation column says Vendor when the AH pays less than this limit more than the vendor.")
    local mode = ui.dropdown(b.p, 110, function()
        return { { value = "percent", label = "Percent" }, { value = "amount", label = "Amount" } }
    end, getter("limitMode"), setter("limitMode"))
    ui.setTip(mode, "Profit limit type", "Percent compares profit with the vendor price. Amount compares it with a fixed sum of gold, silver and copper.")
    local pct = ui.edit(b.p, 50, getter("limitPercent"), setter("limitPercent"), 3)
    ui.setTip(pct, "Percent of the vendor price", "The Recommendation says Vendor when the AH would pay less than this much more than the vendor, after the 5% AH cut.\n\nExample: at 20%, an item worth 100c to the vendor says Vendor unless the AH pays at least 120c after the cut.")
    local pctSign = Skin.fs(b.p, 13, "dim", "LEFT")
    pctSign:SetText("%")
    local amount = ui.money(b.p, getter("limitCopper"), setter("limitCopper"))
    for _, part in ipairs(amount.parts) do
        ui.setTip(part, "Profit amount", "The Recommendation says Vendor when the item's profit is below this amount.\n\nExample: 2s means the AH must pay at least 2 silver more than the vendor, per item or per stack as chosen below.")
    end
    local limitLine = line(b, 1, { "Profit limit", mode, pct, amount })
    pctSign:SetParent(limitLine)
    pct:ClearAllPoints()
    pct:SetPoint("LEFT", mode, "RIGHT", 8, 0)
    amount:ClearAllPoints()
    amount:SetPoint("LEFT", mode, "RIGHT", 8, 0)
    pctSign:SetPoint("LEFT", pct, "RIGHT", 3, 0)
    ui.limitParts = { pct = pct, pctSign = pctSign, amount = amount }
    local basis = ui.dropdown(b.p, 100, function()
        return { { value = "item", label = "Item" }, { value = "stack", label = "Stack" } }
    end, getter("basis"), setter("basis"))
    ui.setTip(basis, "Count profit per", "Item compares the profit of one item. Stack compares the profit of the whole stack.\n\nOnly used with an Amount limit. A percent limit gives the same answer either way, because the stack size cancels out.")
    ui.basisLine = line(b, 1, { "Count profit per", basis })
    ui.basisDD = basis
    closeBox(b)
    b = openBox(f, "How profit is worked out")
    check(b, 0, "Subtract the 5% AH cut.", "Subtract the 5% AH cut",
        "The AH keeps 5% of the price when an item sells. Leave this on to compare what you would really receive.",
        getter("cutOn"), setter("cutOn"))
    check(b, 0, "Count one failed listing as a cost.", "Count one failed listing as a cost",
        "Lowers the profit by one deposit before it is compared with your limit.\n\nA listing that does not sell costs you its deposit. This keeps items with a thin profit out of the AH.\n\nExample: profit 6c, deposit 2c, counted profit 4c.\n\nLeave this off if you are unsure.",
        getter("safety"), setter("safety"))
    closeBox(b)
    b = openBox(f, "Old AH prices")
    local staleCheck = check(b, 0, "Skip items with an AH price older than", "Skip items with old AH prices",
        "Items whose Auctionator price is older than this say Scan, because the price may no longer be right.",
        getter("staleOn"), setter("staleOn"))
    local days = ui.edit(b.p, 40, getter("staleNum"), setter("staleNum"), 3)
    days:SetPoint("LEFT", staleCheck.label, "RIGHT", 6, 0)
    ui.setTip(days, "How old", "How old an AH price may be before the item says Scan.")
    track(days)
    local staleUnit = ui.dropdown(b.p, 100, function()
        return { { value = "minutes", label = "minutes" }, { value = "hours", label = "hours" },
            { value = "days", label = "days" }, { value = "weeks", label = "weeks" } }
    end, getter("staleUnit"), setter("staleUnit"))
    staleUnit:SetPoint("LEFT", days, "RIGHT", 6, 0)
    ui.setTip(staleUnit, "Minutes, hours, days or weeks", "Choose the unit for the age. Auctionator only tracks whole days for each price, so minutes and hours use the time of your last AH scan.")
    track(staleUnit)
    staleCheck.label:SetWidth(262)
    note(b, 1, "Needs Auctionator prices. Items with no AH price say Scan. Soulbound items have no recommendation.")
    closeBox(b)

    f = newForm("auctionopt")
    f.y = -14
    b = openBox(f, "Mail to your auction character")
    f.mailBox = b

    local who = ui.picker(b.p, 230, function()
        local t = o().mailTo
        return (t and t ~= "") and t or "Choose..."
    end, function(btn) ui.recipientPopup(btn) end)
    ui.setTip(who, "Auction character", "Pick one of your characters, a guild member, a friend, or type a name. This is the character who posts your Auction items.")
    field(b, "Auction character", who)
    local clearWho = ui.button(b.p, "Clear", 56, 22, function() o().mailTo = ""; ns.updateUI() end)
    clearWho:SetPoint("LEFT", who, "RIGHT", 6, 0)
    ui.clearWho = clearWho
    check(b, 0, "Show my queue when I open a mailbox.", "Show my queue",
        "When you open a mailbox, this window opens on the Advisor, filtered to Queued, with the items you queued using Auction. Click one to open the Mail panel, or use Send all. Nothing is sent until you click Send. On the auction character itself nothing is mailed, because it cannot mail to itself.",
        getter("mailOffer"), setter("mailOffer"))
    closeBox(b)
    b = openBox(f, "At the auction house")
    check(b, 0, "Show my queue when I open the auction house.", "Show my queue",
        "When you open the auction house, this window opens on the Advisor, filtered to Queued, with the items you queued. Click one to see the live prices, then press Post in the panel. The game allows one post per click.",
        getter("postOffer"), setter("postOffer"))
    local rule = ui.dropdown(b.p, 230, function()
        return { { value = "lowest", label = "Lowest Found" }, { value = "undercut", label = "Undercut" } }
    end, getter("postRule"), setter("postRule"))
    ui.setTip(rule, "Price", "Lowest Found lists at the price Auctionator shows. Undercut lists a little below it, so your listing sells first.")
    field(b, "Price", rule, 1)
    local under = ui.edit(b.p, 60, getter("postUndercutNum"), setter("postUndercutNum"), 4)
    local underUnit = ui.dropdown(b.p, 110, function()
        return { { value = "copper", label = "copper" }, { value = "silver", label = "silver" },
            { value = "gold", label = "gold" }, { value = "percent", label = "percent" } }
    end, getter("postUndercutUnit"), setter("postUndercutUnit"))
    ui.setTip(under, "Undercut by", "How much to take off each item's price.")
    ui.setTip(underUnit, "Copper, silver, gold or percent", "What the amount is counted in. Percent takes that share off the price.")
    field(b, "Undercut by", under, 2)
    underUnit:SetParent(b.p)
    underUnit:SetPoint("LEFT", under, "RIGHT", 8, 0)
    track(underUnit)
    local hours = ui.dropdown(b.p, 110, function()
        return { { value = 2, label = "2 hours" }, { value = 8, label = "8 hours" }, { value = 24, label = "24 hours" } }
    end, getter("postHours"), setter("postHours"))
    ui.setTip(hours, "How long a listing lasts", "Shorter listings cost less deposit. A listing that does not sell comes back to you in the mail.")
    field(b, "Listings last", hours, 1)
    closeBox(b)
    ui.postParts = {}
    ui.postAmountParts = { under, underUnit }

    f = newForm("history")
    f.y = -14
    local function listGroup(b, key, hideKey, flatLabel, tipName, noun)
        local dd = ui.dropdown(b.p, 214, function()
            return { { value = "day", label = flatLabel },
                { value = "eui", label = "EllesmereUI categories", disabled = not ns.hasEUICategories() } }
        end, getter(key), setter(key))
        ui.setTip(dd, "Group " .. tipName .. " by", flatLabel .. " shows the list as it is. EllesmereUI categories groups it under the same headings as EllesmereUI Bags. Needs EllesmereUI Bags for categories.")
        field(b, "Group by", dd)
        check(b, 0, "Hide groups with no " .. noun .. ".", "Hide empty " .. tipName .. " groups",
            "When on, a category with nothing in it is not shown. When off, every category shows a header.",
            getter(hideKey), setter(hideKey))
    end
    ui.keepRows = {}
    local function keepRow(b, foreverKey, numKey, unitKey, noun)
        local n = ui.edit(b.p, 50, getter(numKey), setter(numKey), 4)
        local u = ui.dropdown(b.p, 120, function()
            return { { value = "hours", label = "hours" }, { value = "days", label = "days" },
                { value = "weeks", label = "weeks" }, { value = "months", label = "months" },
                { value = "forever", label = "Forever" } }
        end, function() return o()[foreverKey] and "forever" or o()[unitKey] end,
        function(v)
            if v == "forever" then o()[foreverKey] = true else o()[foreverKey] = false; o()[unitKey] = v end
        end)
        ui.setTip(n, "How long to keep " .. noun, "Records older than this are removed. Choose Forever in the box beside it to keep them all.")
        ui.setTip(u, "How long to keep " .. noun, "Choose hours, days, weeks or months, or Forever to keep every record.")
        field(b, "Keep for", n)
        u:SetParent(b.p)
        u:SetPoint("LEFT", n, "RIGHT", 8, 0)
        track(u)
        ui.keepRows[#ui.keepRows + 1] = { num = n, forever = foreverKey }
    end
    b = openBox(f, "Vendored")
    keepRow(b, "keepForever", "keepNum", "keepUnit", "sales")
    listGroup(b, "soldGroupBy", "soldHideEmpty", "Day", "the Vendored list", "sales")
    closeBox(b)
    b = openBox(f, "Mailed")
    keepRow(b, "mailHistForever", "mailHistNum", "mailHistUnit", "mail")
    listGroup(b, "mailGroupBy", "mailHideEmpty", "Day", "the Mailed list", "mail")
    closeBox(b)
    b = openBox(f, "Auctioned")
    keepRow(b, "auctionHistForever", "auctionHistNum", "auctionHistUnit", "auctions")
    listGroup(b, "auctionGroupBy", "auctionHideEmpty", "No groups", "the Auctioned list", "auctions")
    local pdd = ui.dropdown(b.p, 214, function()
        return { { value = "received", label = "Received after the cut" }, { value = "gain", label = "Above the vendor price" } }
    end, getter("auctionProfit"), setter("auctionProfit"))
    ui.setTip(pdd, "Profit in History, Auctioned", "Gold received is what the sale paid you after the AH cut. Gold above the vendor price subtracts what the vendor would have paid.")
    field(b, "Show profit as", pdd)
    closeBox(b)

    f = newForm("display")
    local displayPanel = f.p
    local function box(x, y, w, h, title, panel)
        panel = panel or displayPanel
        local c = CreateFrame("Frame", nil, panel)
        c:SetPoint("TOPLEFT", panel, "TOPLEFT", x, y)
        if w then c:SetSize(w, h) else
            c:SetPoint("TOPRIGHT", panel, "TOPRIGHT", -6, y)
            c:SetHeight(h)
        end
        c.bg = Skin.tex(c, "BACKGROUND", "rowA")
        c.bg:SetAllPoints()
        Skin.border(c)
        legend(c, title)
        return { p = c, y = -20, ix = 12, fx = 118 }
    end

    local win = box(6, -12, nil, 118, "Window")
    local openOn = ui.dropdown(win.p, 214, function()
        return { { value = "sell", label = "Advisor" },
            { value = "history", label = "History" }, { value = "last", label = "Last tab used" } }
    end, getter("openOn"), setter("openOn"))
    ui.setTip(openOn, "Open on", "Which tab shows first when you open a vendor. Last tab used reopens the tab you were on.")
    field(win, "Open on", openOn)
    local sizeDD = ui.dropdown(win.p, 214, function()
        return { { value = 0.75, label = "Small" }, { value = 0.9, label = "Medium" },
            { value = 1, label = "Large" }, { value = 1.15, label = "Extra large" } }
    end, getter("windowScale"), setter("windowScale"))
    ui.setTip(sizeDD, "Window size", "Scales the whole window: icons, text and rows together. Large matches the EllesmereUI bag icons. Smaller sizes fit more rows on screen.")
    field(win, "Window size", sizeDD)
    local mm = ui.check(win.p, "Show the minimap icon.", "Show the minimap icon",
        "Turn this off if you open the window with a key instead. Set the key in the game's Key Bindings, under AddOns, Going for a Song.",
        function() return not db().minimapHide end,
        function(v) db().minimapHide = not v; if ns.applyMinimap then ns.applyMinimap() end end)
    mm:SetPoint("TOPLEFT", win.p, "TOPLEFT", 8 + win.ix, win.y)
    win.y = win.y - 28
    track(mm)

    local adv = box(6, -140, nil, 206, "Advisor tab")
    local group = ui.dropdown(adv.p, 214, function()
        return { { value = "none", label = "None" },
            { value = "eui", label = "EllesmereUI categories", disabled = not ns.hasEUICategories() } }
    end, getter("groupBy"), setter("groupBy"))
    ui.setTip(group, "Group the Advisor by", "None shows one list sorted by value. EllesmereUI categories groups items under the same headings as EllesmereUI Bags, including your own categories. Needs EllesmereUI Bags.")
    field(adv, "Group by", group)
    check(adv, 0, "Hide groups with no items.", "Hide empty Advisor groups",
        "When on, a category with nothing to sell is not shown. When off, every category shows a header, even with zero items.",
        getter("hideEmpty"), setter("hideEmpty"))
    local colsLabel = Skin.fs(adv.p, 12, "dim", "LEFT")
    colsLabel:SetPoint("TOPLEFT", adv.p, "TOPLEFT", 20, adv.y - 4)
    colsLabel:SetText("Columns to show")
    adv.y = adv.y - 24
    local baseY = adv.y
    local cols = { { "colTags", "Tags", "Shows Set, Bound, BoE and Auto next to the item." },
        { "colVendor", "Vendor price", "What the vendor pays." },
        { "colAH", "AH price", "What Auctionator says the AH pays. Needs Auctionator." },
        { "colProfit", "Profit", "What the AH pays after the cut, minus what the vendor pays. Needs Auctionator." },
        { "colRec", "Recommendation", "Says Vendor, Auction or Scan. Needs Auctionator." } }
    for n, c in ipairs(cols) do
        local cb = check(adv, 0, c[2], "Show the " .. c[2] .. " column", c[3], getter(c[1]), setter(c[1]))
        cb:ClearAllPoints()
        cb:SetPoint("TOPLEFT", adv.p, "TOPLEFT", 20 + ((n - 1) % 2) * 150, baseY - math.floor((n - 1) / 2) * 28)
    end

    -- Keys for the actions on an item. They work over an item in this window only, so the game's own keys are left alone.
    local keysForm = newForm("keys")
    local keys = box(6, -12, nil, 182, "Keys over an item", keysForm.p)
    keys.fx = (ui.frame:GetWidth() or 780) - 174
    local MODIFIER_KEYS = { LSHIFT = 1, RSHIFT = 1, LCTRL = 1, RCTRL = 1, LALT = 1, RALT = 1 }
    local MOUSE = { MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }
    local function assign(id, key)
        local map = db().opts.keys
        if key then
            for other, k in pairs(map) do if k == key then map[other] = nil end end
        end
        map[id] = key
        ns.updateUI()
    end
    for _, a in ipairs(Logic.KEY_ACTIONS) do
        local b = ui.button(keys.p, "", 150, 22, function(self, button)
            if self.capturing then return end
            if button == "RightButton" then assign(a.id, nil) return end
            self.capturing = true
            self:SetText("Press a key...")
            self:EnableKeyboard(true)
        end)
        b:RegisterForClicks("AnyUp")
        local function finish(self) self.capturing = false; self:EnableKeyboard(false); self:Refresh() end
        b:SetScript("OnKeyDown", function(self, key)
            if not self.capturing then self:SetPropagateKeyboardInput(true) return end
            self:SetPropagateKeyboardInput(false)
            if MODIFIER_KEYS[key] then return end
            if key == "ESCAPE" then return finish(self) end
            local full = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "") .. key
            finish(self)
            assign(a.id, full)
        end)
        b:HookScript("OnMouseDown", function(self, button)
            if self.capturing and MOUSE[button] then
                finish(self)
                assign(a.id, MOUSE[button])
            end
        end)
        b:HookScript("OnHide", function(self) if self.capturing then finish(self) end end)
        b.Refresh = function(self)
            if not self.capturing then self:SetText(Logic.keyName(db().opts.keys[a.id])) end
        end
        ui.setTip(b, a.label, "Click, then press a key or a mouse button while you point at an item in this window. Right-click to clear it. Escape cancels. These work in this window only, so your game keys keep working as they do.")
        field(keys, a.label, b)
        ui.refreshers[#ui.refreshers + 1] = b
    end

    function ui.refreshOptions()
        for _, w in ipairs(ui.refreshers) do w:Refresh() end
        if ui.limitParts then
            local percent = o().limitMode ~= "amount"
            ui.limitParts.pct:SetShown(percent)
            ui.limitParts.pctSign:SetShown(percent)
            ui.limitParts.amount:SetShown(not percent)
            ui.basisLine:SetAlpha(percent and 0.4 or 1)
            if ui.basisDD.SetEnabled then ui.basisDD:SetEnabled(not percent) end
        end
        for _, r in ipairs(ui.keepRows or {}) do
            local forever = o()[r.forever]
            r.num:SetAlpha(forever and 0.4 or 1)
            r.num:SetEnabled(not forever)
        end
        local function gate(parts, on)
            for _, p in ipairs(parts) do
                p:SetAlpha(on and 1 or 0.4)
                if p.SetEnabled then p:SetEnabled(on) end
            end
        end
        gate(ui.postAmountParts, o().postRule == "undercut")
        ui.clearWho:SetEnabled((o().mailTo or "") ~= "")
        if ui.qualityParts then
            for _, p in ipairs(ui.qualityParts) do
                p:SetAlpha(o().warnQualityOn and 1 or 0.4)
                if p.SetEnabled then p:SetEnabled(o().warnQualityOn and true or false) end
            end
        end
    end
end
