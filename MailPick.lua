local _, ns = ...
local Logic, Skin = ns.Logic, ns.Skin
local db = ns.db

local SSD = SignedSealedDelivered.API
local W, ROW_H, MOST = 290, 20, 5

-- People with a reason to get this item: your auction character, your other characters, then who it was mailed to before, newest first.
-- Everyone else is typed in.
local function suggestions(itemID)
    local out, seen = {}, {}
    local function add(name, why)
        if not name or name == "" or SSD.IsSelf(name) then return end
        local key = (name:gsub("%-.*$", "")):lower()
        if seen[key] then return end
        seen[key] = true
        out[#out + 1] = { name = name, why = why }
    end
    if ns.postCharacter then add(ns.postCharacter(), "your auction character") end
    for _, name in ipairs(SSD.GetOwnRecipients() or {}) do add(name, "your character") end
    local recent = 0
    for _, m in ipairs(SSD.GetSent({ itemId = itemID }) or {}) do
        if recent >= MOST then break end
        local before = #out
        add(m.recipientName, "mailed it before")
        if #out > before then recent = recent + 1 end
    end
    return out
end

-- What this character can do, kept in its profile so the others can guess who uses an item
function ns.recordProfessions()
    if not (GetProfessions and GetProfessionInfo) then return end
    local got = {}
    -- a missing profession is a nil in the middle (no second profession, but fishing), so ipairs would stop there
    local list = { GetProfessions() }
    for i = 1, 5 do
        local index = list[i]
        if index then
            local _, _, level, _, _, _, skillLine = GetProfessionInfo(index)
            if skillLine then got[skillLine] = level or 1 end
        end
    end
    db().professions = got
end

function ns.mailGuess(e)
    local classID, subclassID = select(6, C_Item.GetItemInfoInstant(e.itemID))
    return Logic.professionGuess(SaibaSelloutDB, classID, subclassID, ns.me, function(name)
        return (SSD.CanMailTo(name))
    end)
end

local prof = CreateFrame("Frame")
prof:RegisterEvent("PLAYER_LOGIN")
prof:RegisterEvent("SKILL_LINES_CHANGED")
prof:SetScript("OnEvent", function() ns.recordProfessions() end)

local function box()
    if ns.mailPick then return ns.mailPick end
    local f = CreateFrame("Frame", nil, ns.bags.frame)
    f:SetWidth(W)
    f:SetFrameStrata("DIALOG")
    f:EnableMouse(true)
    local bg = Skin.tex(f, "BACKGROUND", "bg")
    bg:SetAllPoints()
    Skin.border(f)
    f.title = Skin.fs(f, 13, "text", "LEFT")
    f.title:SetPoint("TOPLEFT", 12, -10)
    f.title:SetWidth(W - 24)
    f.picked = Skin.fs(f, 11, "accent", "LEFT")
    f.picked:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -6)
    f.picked:SetWidth(W - 24)
    f.rows = {}
    f.search = Skin.editBox(f, W - 24, 48, 24)
    f.search.hint = Skin.fs(f.search, 11, "dim", "LEFT")
    f.search.hint:SetPoint("LEFT", 8, 0)
    f.search.hint:SetText("Type a name, then Enter...")
    f.search:SetScript("OnTextChanged", function(self) self.hint:SetShown(self:GetText() == "") end)
    f.search:SetScript("OnEnterPressed", function(self)
        local name = self:GetText():gsub("^%s+", ""):gsub("%s+$", "")
        if name ~= "" then f.pick(name) end
    end)
    f.search:SetScript("OnEscapePressed", function() f:Hide() end)
    f.howLabel = Skin.fs(f, 12, "text", "LEFT")
    f.howLabel:SetText("How many")
    f.how = Skin.editBox(f, 44, 4, 22)
    f.how:SetPoint("LEFT", f.howLabel, "RIGHT", 8, 0)
    f.of = Skin.fs(f, 12, "dim", "LEFT")
    f.of:SetPoint("LEFT", f.how, "RIGHT", 8, 0)
    f.remember = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    f.remember:SetSize(24, 24)
    Skin.widget("check", f.remember)
    f.rememberLabel = Skin.fs(f, 12, "text", "LEFT")
    f.rememberLabel:SetPoint("LEFT", f.remember, "RIGHT", 4, 0)
    f.note = Skin.fs(f, 11, "dim", "LEFT")
    f.note:SetWidth(W - 24)
    f.done = Skin.button(f, "Done", 60, 22)
    f.done:SetPoint("BOTTOMRIGHT", -10, 10)
    f.done:SetScript("OnClick", function() f:Hide() end)
    f:Hide()
    ns.mailPick = f
    return f
end

local function row(f, i)
    local b = f.rows[i]
    if b then return b end
    b = Skin.button(f, "", W - 24, ROW_H, 11)
    b.text:ClearAllPoints()
    b.text:SetPoint("LEFT", 8, 0)
    b.why = Skin.fs(b, 11, "dim", "RIGHT")
    b.why:SetPoint("RIGHT", -8, 0)
    b:SetScript("OnClick", function(self) f.pick(self.name) end)
    f.rows[i] = b
    return b
end

local function layout(f)
    local e = f.e
    local list = Logic.mailRecipients(db(), e.itemID)
    f.title:SetText("Mail " .. (e.name or "this item") .. " to")
    local stack = (e.count or 1) > 1
    f.picked:SetText(stack and Logic.mailLine(list, f.free) or "")
    local y = -34 - (f.picked:GetText() ~= "" and 16 or 0)
    local people = suggestions(e.itemID)
    for i, p in ipairs(people) do
        local b = row(f, i)
        b.name = p.name
        b.text:SetText(p.name)
        b.why:SetText(p.why)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 12, y)
        b:Show()
        y = y - ROW_H - 2
    end
    for i = #people + 1, #f.rows do f.rows[i]:Hide() end
    f.search:ClearAllPoints()
    f.search:SetPoint("TOPLEFT", 12, y - 6)
    y = y - 36
    -- a single item has no amount to ask, so the row stays, faded, rather than moving what is under it
    f.howLabel:ClearAllPoints()
    f.howLabel:SetPoint("TOPLEFT", 12, y - 4)
    f.how:SetEnabled(stack)
    f.how:SetAlpha(stack and 1 or 0.4)
    f.howLabel:SetAlpha(stack and 1 or 0.4)
    f.of:SetText("of " .. f.free)
    f.of:SetAlpha(stack and 1 or 0.4)
    y = y - 30
    f.remember:ClearAllPoints()
    f.remember:SetPoint("TOPLEFT", 8, y)
    f.rememberLabel:SetText("Remember for " .. (e.name or "this item"))
    y = y - 28
    f.note:ClearAllPoints()
    f.note:SetPoint("TOPLEFT", 12, y)
    f.note:SetText(f.always and "Picking queues it every visit (you right-clicked)." or "Picking queues it once (you left-clicked).")
    f:SetHeight(-y + 52)
end

-- Opens beside the Mail button: picking someone queues the item for Mail the way the click that opened it does,
-- and for a stack asks how many first, then stays open for the next person.
function ns.openMailPick(e, anchor, always, free)
    local f = box()
    f.e, f.always, f.free = e, always, free or e.count or 1
    f.remember:SetChecked(true)
    f.search:SetText("")
    f.how:SetText(tostring(f.free))
    f.pick = function(name)
        local d = db()
        local stack = (e.count or 1) > 1
        local n = stack and f.how:GetNumber() or nil
        if n and (n <= 0 or n >= f.free) and #Logic.mailRecipients(d, e.itemID) == 0 then n = nil end
        Logic.addMailRecipient(d, e.itemID, name, n, f.remember:GetChecked())
        if Logic.queueOf(d, e.itemID) ~= "mail" then Logic.setQueue(d, e.itemID, "mail", f.always) end
        if not stack then f:Hide() else f.search:SetText(""); layout(f) end
        ns.bags.update()
    end
    layout(f)
    f:ClearAllPoints()
    f:SetPoint("LEFT", anchor or ns.bags.frame, "RIGHT", 4, 0)
    f:Show()
    f.search:SetFocus()
end
