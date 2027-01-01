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
    p.to:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    p.to:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    p.why = Skin.fs(p, 11, "dim", "LEFT")
    p.why:SetPoint("TOPLEFT", toLabel, "BOTTOMLEFT", 0, -14)
    p.why:SetWidth(W - PAD * 2)
    p.what = Skin.fs(p, 12, "text", "LEFT")
    p.what:SetPoint("TOPLEFT", p.why, "BOTTOMLEFT", 0, -12)
    p.what:SetWidth(W - PAD * 2)
    p.postage = Skin.fs(p, 12, "text", "LEFT")
    p.postage:SetPoint("TOPLEFT", p.what, "BOTTOMLEFT", 0, -10)
    p.status = Skin.fs(p, 11, "dim", "LEFT")
    p.status:SetPoint("TOPLEFT", p.postage, "BOTTOMLEFT", 0, -10)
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

local function whyFor(name)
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
    p.why:SetText(whyFor(g.name))
    p.what:SetText(g.count .. (g.count == 1 and " item" or " items") .. " in " .. stacks .. (stacks == 1 and " stack, " or " stacks, ")
        .. mails .. (mails == 1 and " mail" or " mails") .. "\n|cff8898a8" .. ns.mailSubject(g) .. "|r")
    p.postage:SetText("Postage  " .. Logic.money(POSTAGE * stacks))
    local after = list[(i % #list) + 1]
    p.next:SetText(#list > 1 and after and ("Next: " .. after.name .. ", " .. after.count .. " items") or "")
    local busy = ns.mailSending ~= nil
    p.send:SetEnabled(not busy)
    p.send:SetAlpha(busy and 0.4 or 1)
    p.status:SetText(busy and "Sending..." or (p.lastWhy or ""))
end

function ns.sendMailNow()
    local p = panel()
    local g = current()
    if not g or ns.mailSending then return end
    local to = p.to:GetText():gsub("^%s+", ""):gsub("%s+$", "")
    local id, why = ns.sendGroup(g, to)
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
