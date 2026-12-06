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
        c:SetPoint("TOPLEFT", form.p, "TOPLEFT", 8 + indent * 24, form.y)
        track(c)
        form.y = form.y - 28
        return c
    end

    local function note(form, indent, text)
        local n = Skin.fs(form.p, 12, "dim", "LEFT")
        n:SetPoint("TOPLEFT", form.p, "TOPLEFT", 12 + indent * 24, form.y)
        n:SetWidth(530)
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
        c:SetPoint("TOPLEFT", form.p, "TOPLEFT", 12 + indent * 24, form.y)
        form.y = form.y - 30
        return c
    end

    local function section(form, text)
        local s = Skin.fs(form.p, 13, "accent", "LEFT")
        s:SetPoint("TOPLEFT", form.p, "TOPLEFT", 10, form.y)
        s:SetText(text)
        form.y = form.y - 22
    end

    ----------------------------------------------------------- Selling
    local f = newForm("selling")
    check(f, 0, "Sell gray (poor quality) items when a vendor opens.", "Sell gray items",
        "Sells poor quality (gray) items to the vendor every time you open one.\n\nOther addons can do this too, so use only one of them.\n\nExample: Ruined Pelt and Broken Fang sell without a click.",
        getter("grayOn"), setter("grayOn"))
    note(f, 1, "Fojji and Leatrix Plus can also do this. Use only one of them.")
    check(f, 0, "Sell the Auto-Sell list when a vendor opens.", "Sell the Auto-Sell list on open",
        "Sells every item on the list below as soon as you open a vendor. Items in an equipment set are never sold this way.\n\nExample: middle-click Linen Cloth on the Sell tab and it sells on every visit.",
        getter("autoOnOpen"), setter("autoOnOpen"))
    check(f, 0, "Keep the Sold history forever.", "Keep the history forever",
        "The Sold tab keeps every sale. Turn this off to remove older sales after the time set below.",
        getter("keepForever"), setter("keepForever"))
    local num = ui.edit(f.p, 50, getter("keepNum"), setter("keepNum"), 4)
    local unit = ui.dropdown(f.p, 90, function()
        return { { value = "hours", label = "hours" }, { value = "days", label = "days" },
            { value = "weeks", label = "weeks" }, { value = "months", label = "months" } }
    end, getter("keepUnit"), setter("keepUnit"))
    ui.setTip(num, "How long to keep sales", "Sales older than this are removed from the Sold tab. Used only when Keep forever is off.")
    ui.setTip(unit, "How long to keep sales", "Choose hours, days, weeks or months.")
    ui.keepParts = { num, unit }
    line(f, 1, { "Otherwise keep it for", num, unit })
    local clear = ui.button(f.p, "Clear history", 110, 22, function(self)
        db().sold = {}
        ns.updateUI()
    end)
    ui.setTip(clear, "Clear history", "Removes every record from the Sold tab right now.")
    line(f, 0, { clear })
    section(f, "Auto-Sell list")
    ui.sellingHeight = -f.y + 2

    ----------------------------------------------------------- Queue
    f = newForm("queueopt")
    check(f, 0, "Queue items that earn little extra on the AH.", "Queue items that earn little extra on the AH",
        "Builds the Queue tab: items where the vendor pays nearly as much as the AH would, so selling now is the safer choice.\n\nNeeds Auctionator prices. Items with no AH price, soulbound items and gear set items are never queued.",
        getter("queueOn"), setter("queueOn"))
    local mode = ui.dropdown(f.p, 100, function()
        return { { value = "percent", label = "Percent" }, { value = "amount", label = "Amount" } }
    end, getter("limitMode"), setter("limitMode"))
    ui.setTip(mode, "Profit limit type", "Percent compares profit with the vendor price. Amount compares it with a fixed sum of gold, silver and copper.")
    local pct = ui.edit(f.p, 50, getter("limitPercent"), setter("limitPercent"), 3)
    ui.setTip(pct, "Percent of the vendor price", "An item is queued when the AH would pay less than this much more than the vendor, after the 5% AH cut.\n\nExample: at 20%, an item worth 100c to the vendor is queued unless the AH pays at least 120c after the cut.")
    local pctSign = Skin.fs(f.p, 13, "dim", "LEFT")
    pctSign:SetText("%")
    local amount = ui.money(f.p, getter("limitCopper"), setter("limitCopper"))
    for _, part in ipairs(amount.parts) do
        ui.setTip(part, "Profit amount", "An item is queued when its profit is below this amount.\n\nExample: 2s means the AH must pay at least 2 silver more than the vendor, per item or per stack as chosen below.")
    end
    local limitLine = line(f, 1, { "Profit limit", mode, pct, amount })
    pctSign:SetParent(limitLine)
    pct:ClearAllPoints()
    pct:SetPoint("LEFT", mode, "RIGHT", 8, 0)
    amount:ClearAllPoints()
    amount:SetPoint("LEFT", mode, "RIGHT", 8, 0)
    pctSign:SetPoint("LEFT", pct, "RIGHT", 3, 0)
    ui.limitParts = { pct = pct, pctSign = pctSign, amount = amount }
    local basis = ui.dropdown(f.p, 90, function()
        return { { value = "item", label = "Item" }, { value = "stack", label = "Stack" } }
    end, getter("basis"), setter("basis"))
    ui.setTip(basis, "Count profit per", "Item compares the profit of one item. Stack compares the profit of the whole stack.\n\nOnly used with an Amount limit.")
    ui.basisLine = line(f, 1, { "Count profit per", basis })
    check(f, 1, "Subtract the 5% AH cut.", "Subtract the 5% AH cut",
        "The AH keeps 5% of the price when an item sells. Leave this on to compare what you would really receive.",
        getter("cutOn"), setter("cutOn"))
    check(f, 1, "Count one failed listing as a cost.", "Count one failed listing as a cost",
        "Lowers the profit by one deposit before the queue compares it with your limit.\n\nA listing that does not sell costs you its deposit. This keeps items with a thin profit out of the AH.\n\nExample: profit 6c, deposit 2c, counted profit 4c.\n\nLeave this off if you are unsure.",
        getter("safety"), setter("safety"))
    local staleCheck = check(f, 1, "Skip items whose AH price is older than", "Skip items with old AH prices",
        "Items whose Auctionator price is older than this many days are left out of the Queue, because the price may no longer be right.",
        getter("staleOn"), setter("staleOn"))
    local days = ui.edit(f.p, 40, getter("staleDays"), setter("staleDays"), 3)
    days:SetPoint("LEFT", staleCheck.label, "RIGHT", 6, 0)
    ui.setTip(days, "Days", "How many days old an AH price may be before the item is left out of the Queue.")
    track(days)
    local daysLabel = Skin.fs(f.p, 13, "text", "LEFT")
    daysLabel:SetPoint("LEFT", days, "RIGHT", 4, 0)
    daysLabel:SetText("days.")
    staleCheck.label:SetWidth(270)
    note(f, 1, "Needs Auctionator prices. Items with no AH price, soulbound items and gear set items are never queued.")

    ----------------------------------------------------------- Warnings
    f = newForm("warnings")
    note(f, 0, "Ask before selling:")
    check(f, 0, "Gear set items.", "Ask about gear set items",
        "Opens a confirmation window before an item that belongs to an equipment set is sold. Sets are read from the game's equipment manager.", getter("warnSet"), setter("warnSet"))
    check(f, 0, "Soulbound items.", "Ask about soulbound items",
        "Opens a confirmation window before a soulbound item is sold. A bound item cannot be bought again once the vendor's buyback list moves on.", getter("warnBound"), setter("warnBound"))
    local quality = ui.dropdown(f.p, 110, function()
        return { { value = 0, label = "Never" }, { value = 2, label = "Uncommon" }, { value = 3, label = "Rare" },
            { value = 4, label = "Epic" }, { value = 5, label = "Legendary" } }
    end, getter("warnQuality"), setter("warnQuality"))
    ui.setTip(quality, "Ask about item quality", "Opens a confirmation window before an item of this quality or better is sold. Choose Never to skip the check.")
    line(f, 0, { "Items of quality", quality, "or better." })
    check(f, 0, "Bind-on-equip items.", "Ask about bind-on-equip items",
        "Opens a confirmation window before an item that is bind on equip is sold. These can often be sold to other players.", getter("warnBoE"), setter("warnBoE"))
    local valueCheck = check(f, 0, "Stacks worth more than", "Ask about valuable stacks",
        "Opens a confirmation window when a stack would sell to the vendor for more than this amount.", getter("warnValueOn"), setter("warnValueOn"))
    local valueMoney = ui.money(f.p, getter("warnValueCopper"), setter("warnValueCopper"))
    valueMoney:SetPoint("LEFT", valueCheck.label, "RIGHT", 8, 0)
    for _, part in ipairs(valueMoney.parts) do
        ui.setTip(part, "Ask about valuable stacks", "Opens a confirmation window when a stack would sell to the vendor for more than this amount.")
    end
    track(valueMoney)
    local count = Skin.fs(f.p, 13, "text", "LEFT")
    ui.warnCount = count
    local manage = ui.button(f.p, "Manage", 80, 22, function() ui.manage = true; ui.offset = 0; ns.updateUI() end)
    ui.setTip(manage, "Warnings turned off", "Shows the items you chose not to be asked about again. Click an item there to be asked again.")
    local reset = ui.button(f.p, "Reset all", 80, 22, function() db().noAsk = {}; ns.updateUI() end)
    ui.setTip(reset, "Reset all", "Makes every item ask again.")
    local wl = line(f, 0, { count, manage, reset })
    count:SetParent(wl)
    count:ClearAllPoints()
    count:SetPoint("LEFT", wl, "LEFT", 0, 0)
    count:SetWidth(210)
    manage:ClearAllPoints()
    manage:SetPoint("LEFT", wl, "LEFT", 218, 0)
    reset:ClearAllPoints()
    reset:SetPoint("LEFT", manage, "RIGHT", 6, 0)

    local ms = CreateFrame("Frame", nil, ui.content)
    ms:SetPoint("TOPLEFT")
    ms:SetPoint("TOPRIGHT")
    ms:SetHeight(30)
    ms:Hide()
    ui.strips.manage = ms
    local back = ui.button(ms, "Back", 70, 22, function() ui.manage = false; ui.offset = 0; ns.updateUI() end)
    back:SetPoint("LEFT", 8, 0)
    local mt = Skin.fs(ms, 13, "text", "LEFT")
    mt:SetPoint("LEFT", back, "RIGHT", 10, 0)
    mt:SetText("Warnings turned off. Click an item to be asked about it again.")

    ----------------------------------------------------------- Display
    f = newForm("display")
    local openOn = ui.dropdown(f.p, 130, function()
        return { { value = "sell", label = "Sell" }, { value = "queue", label = "Queue" },
            { value = "sold", label = "Sold" }, { value = "last", label = "Last tab used" } }
    end, getter("openOn"), setter("openOn"))
    ui.setTip(openOn, "Open on", "Which tab shows first when you open a vendor. Last tab used reopens the tab you were on.")
    line(f, 0, { "Open on", openOn })
    local sizeDD = ui.dropdown(f.p, 130, function()
        return { { value = 0.75, label = "Small" }, { value = 0.9, label = "Medium" },
            { value = 1, label = "Large" }, { value = 1.15, label = "Extra large" } }
    end, getter("windowScale"), setter("windowScale"))
    ui.setTip(sizeDD, "Window size", "Scales the whole window: icons, text and rows together. Large matches the EllesmereUI bag icons. Smaller sizes fit more rows on screen.")
    line(f, 0, { "Window size", sizeDD })
    local group = ui.dropdown(f.p, 220, function()
        return { { value = "none", label = "None" },
            { value = "eui", label = "EllesmereUI categories", disabled = not ns.hasEUICategories() } }
    end, getter("groupBy"), setter("groupBy"))
    ui.setTip(group, "Group by", "None shows one list sorted by value. EllesmereUI categories groups items under the same headings as EllesmereUI Bags, including your own categories.\n\nApplies to the Sell and Queue tabs. Needs EllesmereUI Bags.")
    line(f, 0, { "Group by", group })
    note(f, 1, "Grouping applies to the Sell and Queue tabs.")
    check(f, 0, "Hide groups that have no items.", "Hide empty groups",
        "When on, a category with nothing to sell is not shown. When off, every category shows a header, even with zero items.",
        getter("hideEmpty"), setter("hideEmpty"))
    section(f, "Mouse buttons")
    local actionChoices = function()
        local list = {}
        for _, a in ipairs(Logic.CLICK_ACTIONS) do list[#list + 1] = { value = a.value, label = a.label } end
        return list
    end
    for _, b in ipairs({ { "clickLeft", "Left-click" }, { "clickRight", "Right-click" }, { "clickMiddle", "Middle-click" } }) do
        local dd = ui.dropdown(f.p, 200, actionChoices, getter(b[1]), setter(b[1]))
        ui.setTip(dd, b[2] .. " on an item", "Chooses what " .. b[2]:lower() .. " does to an item on the Sell and Queue tabs.\n\nSell sells it, and asks first when a warning applies. Hide this item moves it to the Ignored list. Sell it automatically adds it to the Auto-Sell list. Do nothing leaves the click free.\n\nThe item tooltip always shows the current choices.")
        line(f, 0, { b[2], dd })
    end

    function ui.refreshOptions()
        for _, w in ipairs(ui.refreshers) do w:Refresh() end
        if ui.limitParts then
            local percent = o().limitMode ~= "amount"
            ui.limitParts.pct:SetShown(percent)
            ui.limitParts.pctSign:SetShown(percent)
            ui.limitParts.amount:SetShown(not percent)
            ui.basisLine:SetShown(not percent)
        end
        if ui.keepParts then
            local forever = o().keepForever
            for _, p in ipairs(ui.keepParts) do
                p:SetAlpha(forever and 0.4 or 1)
                p:SetEnabled(not forever)
            end
        end
        if ui.warnCount then
            ui.warnCount:SetText(("Warnings turned off: %d items."):format(Logic.count(db().noAsk)))
        end
    end
end
