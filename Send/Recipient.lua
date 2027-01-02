local _, ns = ...
local Logic, Skin, Icons = ns.Logic, ns.Skin, ns.Icons
local Send, P = ns.send, ns.SendPlan

local W = 280

local function trim(s)
    return (s or ""):gsub("^%s+", ""):gsub("%s+$", "")
end

local function giveTo(needs, name)
    local d = ns.db()
    for _, it in ipairs(needs.items) do
        Logic.addMailRecipient(d, it.row.itemID, name, nil, true)
    end
    ns.bags.update()
end

local function newMail(name)
    ns.mailExtra[name] = ns.mailExtra[name] or {}
    ns.mailReply = name
    Send.editing = nil
    Send.edit(P.keyOf(name))
end

local function apply(f, name)
    name = trim(name)
    if name == "" then
        return
    end
    local why = ns.cannotGetMail(name)
    if why then
        f.status:SetText("|cffe06060" .. why .. "|r")
        return
    end
    f:Hide()
    if Send.run and Send.run.over then
        Send.run = nil
    end
    if f.forNeeds then
        giveTo(f.forNeeds, name)
    else
        newMail(name)
    end
end

local function choices()
    local out = {}
    for _, c in ipairs(ns.nameCandidates()) do
        out[#out + 1] = { c.name, c.name .. "  |cff8898a8" .. c.why .. "|r" }
    end
    return out
end

local function build(pane)
    local f = Skin.dialog(pane)
    f:SetWidth(W)
    f:SetHeight(120)
    f.namePick = false
    f.title:SetWidth(W - 60)
    f.close = Icons.button(f, "close")
    f.close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6, -6)
    f.close:SetScript("OnClick", function()
        f:Hide()
    end)
    f.name = Skin.textBox(f, W - 24, 48, 22)
    f.name:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -70)
    f.name.dumpName = "name"
    f.name.hint = Skin.fs(f.name, 11, "dim", "LEFT")
    f.name.hint:SetPoint("LEFT", f.name, "LEFT", 8, 0)
    f.name.hint:SetText("Or type a name, then Enter")
    f.name:SetScript("OnTextChanged", function(self)
        self.hint:SetShown((self:GetText() or "") == "")
    end)
    f.name:SetScript("OnEnterPressed", function(self)
        apply(f, self:GetText())
    end)
    f.status = Skin.fs(f, 11, "text", "LEFT")
    f.status:SetPoint("TOPLEFT", f.name, "BOTTOMLEFT", 0, -6)
    f.status:SetWidth(W - 24)
    f:Hide()
    Send.chooser = f
    return f
end

function Send.choose(anchor, needs)
    local f = Send.chooser or build(Send.pane)
    f.forNeeds = needs or false
    f.title:SetText(needs and "Who gets these items?" or "Who is the new mail for?")
    if f.namePick then
        f.namePick:Hide()
    end
    f.namePick = Skin.dropdown(f, W - 24, choices(), function(name)
        apply(f, name)
    end)
    f.namePick:SetPoint("TOPLEFT", f, "TOPLEFT", 12, -38)
    f.namePick.text:SetText("Choose")
    f.name:SetText("")
    f.status:SetText("")
    f:ClearAllPoints()
    f:SetPoint("TOPRIGHT", anchor or Send.pane, "BOTTOMRIGHT", 0, -4)
    f:Show()
end
