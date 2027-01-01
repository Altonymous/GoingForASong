local _, ns = ...
local Logic, Skin = ns.Logic, ns.Skin

local SSD = SignedSealedDelivered.API
local PAD, W = 12, 280
-- the game's postage is 30 copper for each item attached
local POSTAGE = 30

local function panel()
    if ns.mailPanel then return ns.mailPanel end
    local bags = ns.bags
    local p = CreateFrame("Frame", "GoingForASongMailPanel", bags.frame)
    p:SetWidth(W)
    p:SetPoint("TOPLEFT", bags.frame, "TOPRIGHT", 4, 0)
    p:SetPoint("BOTTOMLEFT", bags.frame, "BOTTOMRIGHT", 4, 0)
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
    p.title:SetText("Send mail")
    local toLabel = Skin.fs(p, 12, "dim", "LEFT")
    toLabel:SetPoint("TOPLEFT", p.title, "BOTTOMLEFT", 0, -14)
    toLabel:SetText("To")
    p.to = Skin.editBox(p, W - PAD * 2 - 40, 48, 24)
    p.to:SetPoint("LEFT", toLabel, "LEFT", 40, 0)
    p.to:SetScript("OnEscapePressed", function(self) self:ClearFocus(); p.suggest:Hide() end)
    p.to:SetScript("OnEnterPressed", function(self) self:ClearFocus(); p.suggest:Hide() end)
    p.to:SetScript("OnTextChanged", function(self, typed)
        if typed then ns.suggestNames(p, self:GetText()) end
        ns.paintMailPanel()
    end)
    -- suggestions drop over what is below, so nothing moves as they come and go
    p.suggest = CreateFrame("Frame", nil, p)
    p.suggest:SetFrameStrata("FULLSCREEN_DIALOG")
    p.suggest:SetPoint("TOPLEFT", p.to, "BOTTOMLEFT", 0, -2)
    p.suggest:SetWidth(W - PAD * 2 - 40)
    local sbg = Skin.tex(p.suggest, "BACKGROUND", "field")
    sbg:SetAllPoints()
    Skin.border(p.suggest)
    p.suggest.rows = {}
    p.suggest:Hide()
    p.why = Skin.fs(p, 11, "dim", "LEFT")
    p.why:SetPoint("TOPLEFT", toLabel, "BOTTOMLEFT", 0, -14)
    p.why:SetWidth(W - PAD * 2)
    p.what = Skin.fs(p, 12, "text", "LEFT")
    p.what:SetPoint("TOPLEFT", p.why, "BOTTOMLEFT", 0, -12)
    p.what:SetWidth(W - PAD * 2)
    p.postage = Skin.fs(p, 12, "text", "LEFT")
    p.postage:SetPoint("TOPLEFT", p.what, "BOTTOMLEFT", 0, -10)
    -- money or cash on delivery, one at a time, in boxes typed in at once
    p.moneyBtn = Skin.button(p, "Send money", 110, 20, 11)
    p.moneyBtn:SetPoint("TOPLEFT", p.postage, "BOTTOMLEFT", 0, -12)
    p.codBtn = Skin.button(p, "COD", 60, 20, 11)
    p.codBtn:SetPoint("LEFT", p.moneyBtn, "RIGHT", 6, 0)
    p.moneyBtn:SetScript("OnClick", function() p.cod = false; ns.paintMailPanel() end)
    p.codBtn:SetScript("OnClick", function() if p.codAllowed then p.cod = true; ns.paintMailPanel() end end)
    p.coins = {}
    for i, unit in ipairs({ "g", "s", "c" }) do
        local eb = Skin.editBox(p, i == 1 and 60 or 44, i == 1 and 6 or 2, 22)
        eb:SetPoint("TOPLEFT", p.moneyBtn, "BOTTOMLEFT", (i - 1) * 76, -8)
        eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
        eb:SetScript("OnTextChanged", function() ns.paintMailPanel() end)
        local u = Skin.fs(p, 12, "dim", "LEFT")
        u:SetPoint("LEFT", eb, "RIGHT", 4, 0)
        u:SetText(unit)
        p.coins[i] = eb
    end
    p.moneyNote = Skin.fs(p, 11, "dim", "LEFT")
    p.moneyNote:SetPoint("TOPLEFT", p.coins[1], "BOTTOMLEFT", 0, -6)
    p.moneyNote:SetWidth(W - PAD * 2)
    p.status = Skin.fs(p, 11, "dim", "LEFT")
    p.status:SetPoint("TOPLEFT", p.moneyNote, "BOTTOMLEFT", 0, -10)
    p.status:SetWidth(W - PAD * 2)
    p.skip = Skin.button(p, "Skip", W - PAD * 2, 22)
    p.skip:SetPoint("BOTTOMLEFT", PAD, PAD + 16)
    p.next = Skin.fs(p, 11, "dim", "CENTER")
    p.next:SetPoint("TOPLEFT", p.skip, "BOTTOMLEFT", 0, -4)
    p.next:SetPoint("TOPRIGHT", p.skip, "BOTTOMRIGHT", 0, -4)
    p.send = Skin.button(p, "Send", W - PAD * 2, 36, 15)
    p.send:SetPoint("BOTTOMLEFT", p.skip, "TOPLEFT", 0, 6)
    p.send:SetScript("OnClick", function() ns.sendMailNow() end)
    p.skip:SetScript("OnClick", function()
        ns.mailSkip = (ns.mailSkip or 0) + 1
        ns.paintMailPanel()
    end)
    p:Hide()
    ns.mailPanel = p
    return p
end

-- the groups that can be sent now, in order, after the ones skipped this visit
local function sendable()
    local out = {}
    for _, g in ipairs(ns.bags.mailGroups or {}) do
        if g.name and g.count > 0 then out[#out + 1] = g end
    end
    return out
end

local function current()
    local list = sendable()
    if #list == 0 then return nil, list end
    local i = ((ns.mailSkip or 0) % #list) + 1
    return list[i], list, i
end

local function whyFor(name, forPost)
    if forPost then return "Your auction character, to post what you queued for Auction." end
    for _, own in ipairs(SSD.GetOwnRecipients() or {}) do
        if Logic.sameName(own, name) then return name .. ", your character." end
    end
    return "Picked for these items. Change it here for this mail only."
end

function ns.paintMailPanel()
    local bags = ns.bags
    local show = bags.frame and bags.frame:IsShown() and ns.where() == "mail" and bags.state and bags.state().area == "gfas:mail"
    if not show then
        if ns.mailPanel then ns.mailPanel:Hide() end
        return
    end
    local p = panel()
    p:Show()
    local g, list, i = current()
    if not g then
        p.title:SetText("Send mail")
        p.to:SetText("")
        p.why:SetText("Nothing queued for Mail has someone picked. Mail on an item asks who.")
        p.what:SetText("")
        p.postage:SetText("")
        p.next:SetText("")
        p.send:SetEnabled(false)
        p.send:SetAlpha(0.4)
        return
    end
    if p.group ~= g.name then
        p.group = g.name
        p.to:SetText(g.name)
    end
    local stacks = 0
    for _, it in ipairs(g.items) do
        if it.give > 0 then stacks = stacks + #ns.mailPlan(it.row, it.give) end
    end
    local mails = math.max(1, math.ceil(stacks / 12))
    p.title:SetText("Send mail" .. (#list > 1 and ("  |cff8898a8" .. i .. " of " .. #list .. "|r") or ""))
    p.why:SetText(whyFor(g.name, g.forPost))
    p.what:SetText(g.count .. (g.count == 1 and " item" or " items") .. " in " .. stacks .. (stacks == 1 and " stack, " or " stacks, ")
        .. mails .. (mails == 1 and " mail" or " mails") .. "\n|cff8898a8" .. ns.mailSubject(g) .. "|r")
    p.postage:SetText("Postage  " .. Logic.money(POSTAGE * stacks))
    local after = list[(i % #list) + 1]
    p.next:SetText(#list > 1 and after and ("Next: " .. after.name .. ", " .. after.count .. " items") or "")
    local to = p.to:GetText():gsub("^%s+", ""):gsub("%s+$", "")
    p.codAllowed = not ns.isOwnCharacter(to)
    if not p.codAllowed then p.cod = false end
    p.moneyBtn:SetAlpha(p.cod and 0.6 or 1)
    p.codBtn:SetAlpha(not p.codAllowed and 0.3 or (p.cod and 1 or 0.6))
    p.moneyNote:SetText(p.cod and "COD: they pay this to open it." or (p.codAllowed and "Sent with the mail. COD: they pay to open it instead."
        or "Sent with the mail. COD is off for your own characters."))
    local cant = ns.cannotGetMail(to)
    local busy = ns.mailSending ~= nil
    local ok = not busy and not cant
    p.send:SetEnabled(ok)
    p.send:SetAlpha(ok and 1 or 0.4)
    p.status:SetText(cant and ("|cffff6060" .. cant .. "|r") or busy and "Sending..." or (p.lastWhy or ""))
end

function ns.sendMailNow()
    local p = panel()
    local g = current()
    if not g or ns.mailSending then return end
    local to = p.to:GetText():gsub("^%s+", ""):gsub("%s+$", "")
    local copper = ns.mailCoins(p)
    local id, why = ns.sendGroup(g, to, p.cod and copper or 0)
    -- the mail library sends items and money apart, so money goes in a mail of its own right after
    if id and not p.cod and copper > 0 then SSD.SendMoney(to, copper, { subject = "Money", requestedByAddon = "GoingForASong" }) end
    if id then for _, eb in ipairs(p.coins) do eb:SetText("") end end
    p.lastWhy = why
    if id then ns.mailSending = id end
    if not id and why then ns.alert(why) end
    ns.paintMailPanel()
end

SSD.RegisterCallback("RunFinished", function(sendRunId, how, reason)
    if ns.mailSending ~= sendRunId then return end
    ns.mailSending = nil
    if ns.mailPanel then
        ns.mailPanel.lastWhy = how == "done" and "Sent." or (reason or "Stopped.")
        ns.mailPanel.group = nil
    end
    ns.refresh()
end)

SSD.RegisterCallback("MailboxClosed", function()
    ns.mailSkip, ns.mailSending = nil, nil
    if ns.mailPanel then ns.mailPanel.lastWhy, ns.mailPanel.group = nil, nil end
end)

function ns.mailCoins(p)
    local g, sv, c = p.coins[1]:GetNumber(), p.coins[2]:GetNumber(), p.coins[3]:GetNumber()
    return (g or 0) * 10000 + (sv or 0) * 100 + (c or 0)
end

function ns.isOwnCharacter(name)
    if name == "" then return false end
    for _, own in ipairs(SSD.GetOwnRecipients() or {}) do if Logic.sameName(own, name) then return true end end
    return false
end

-- Your characters this one cannot mail (another ruleset or faction) are known by name; anyone else is the game's
-- to refuse, as nothing tells an addon where another player is.
function ns.cannotGetMail(name)
    if name == "" then return nil end
    local ok, why = SSD.CanSend(name)
    if not ok and why ~= "Another send is still going." then return why end
    if ns.isOwnCharacter(name) then return nil end
    for known in pairs(SaibaSelloutDB.profiles or {}) do
        if Logic.sameName(known, name) and not SSD.IsSelf(known) then
            return name .. " is your character on another ruleset or faction: it cannot get mail from you."
        end
    end
end

-- who to offer as a name is typed: your characters, people mailed before, friends and guild, each saying why
local function candidates()
    local out, seen = {}, {}
    local function add(name, why)
        if not name or name == "" or SSD.IsSelf(name) then return end
        local key = (name:gsub("%-.*$", "")):lower()
        if seen[key] then return end
        seen[key] = true
        out[#out + 1] = { name = name, why = why }
    end
    for _, n in ipairs(SSD.GetOwnRecipients() or {}) do add(n, "your character") end
    for _, m in ipairs(SSD.GetSent({}) or {}) do add(m.recipientName, "mailed before") end
    if C_FriendList and C_FriendList.GetNumFriends then
        for i = 1, C_FriendList.GetNumFriends() or 0 do
            local f = C_FriendList.GetFriendInfoByIndex(i)
            if f and f.name then add(f.name, "friend") end
        end
    end
    if IsInGuild and IsInGuild() and GetNumGuildMembers then
        for i = 1, GetNumGuildMembers() or 0 do add((GetGuildRosterInfo(i)), "guild") end
    end
    return out
end

function ns.suggestNames(p, typed)
    local box = p.suggest
    typed = (typed or ""):lower()
    if typed == "" then return box:Hide() end
    local shown = 0
    for _, c in ipairs(candidates()) do
        if shown >= 5 then break end
        if c.name:lower():sub(1, #typed) == typed then
            shown = shown + 1
            local b = box.rows[shown]
            if not b then
                b = Skin.button(box, "", W - PAD * 2 - 44, 20, 11)
                b.text:ClearAllPoints()
                b.text:SetPoint("LEFT", 6, 0)
                b.why = Skin.fs(b, 11, "dim", "RIGHT")
                b.why:SetPoint("RIGHT", -6, 0)
                b:SetPoint("TOPLEFT", 2, -2 - (shown - 1) * 22)
                b:SetScript("OnClick", function(self)
                    p.to:SetText(self.name)
                    box:Hide()
                    ns.paintMailPanel()
                end)
                box.rows[shown] = b
            end
            b.name = c.name
            b.text:SetText(c.name)
            local cant = ns.cannotGetMail(c.name)
            b.why:SetText(cant and "|cffff6060cannot get mail|r" or c.why)
            b:Show()
        end
    end
    for i = shown + 1, #box.rows do box.rows[i]:Hide() end
    box:SetHeight(4 + shown * 22)
    box:SetShown(shown > 0)
end
