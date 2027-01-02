local _, ns = ...
local Logic, Skin = ns.Logic, ns.Skin
local db = ns.db

local SSD = SignedSealedDelivered.API
local W, ROW_H, MOST = 290, 20, 5

-- People with a reason to get this item: your auction character, your other characters, then who it was mailed to before, newest first.
-- Everyone else is typed in. Anyone mail cannot reach from here is left out.
local function suggestions(itemID)
    local out, seen = {}, {}
    local function add(name, why, disenchant)
        if not name or name == "" or SSD.IsSelf(name) or not SSD.CanMailTo(name) then
            return
        end
        local key = SSD.NameKey(name)
        if seen[key] then
            return
        end
        seen[key] = true
        out[#out + 1] = { name = name, why = why, disenchant = disenchant }
    end
    local classID = select(6, C_Item.GetItemInfoInstant(itemID))
    local quality = select(3, C_Item.GetItemInfo(itemID))
    if Logic.disenchantable(classID, quality) then
        local who, guessed = ns.disenchanterFor()
        if who then
            add(
                who,
                guessed and "to disenchant, your Enchanter" or "to disenchant, your Disenchanter",
                guessed and "enchanter" or "set"
            )
        end
    end
    if ns.postCharacter then
        add(ns.postCharacter(), "your auction character")
    end
    for _, name in ipairs(SSD.GetOwnRecipients() or {}) do
        add(name, "your character")
    end
    for i, c in ipairs(ns.bnetCharacters()) do
        if i > MOST then
            break
        end
        add(c.name, ns.bnetWhy(c.name))
    end
    local recent = 0
    for _, m in ipairs(SSD.GetSent({ itemId = itemID }) or {}) do
        if recent >= MOST then
            break
        end
        local before = #out
        add(m.recipientName, "mailed it before")
        if #out > before then
            recent = recent + 1
        end
    end
    return out
end

-- What this character can do, kept in its profile so the others can guess who uses an item
local told = {}

function ns.recordProfessions()
    if not (GetProfessions and GetProfessionInfo) then
        return
    end
    local got = {}
    -- a missing profession is a nil in the middle (no second profession, but fishing), so ipairs would stop there
    local list = { GetProfessions() }
    for i = 1, 5 do
        local index = list[i]
        if index then
            local _, _, level, _, _, _, skillLine = GetProfessionInfo(index)
            if skillLine then
                got[skillLine] = level or 1
            end
        end
    end
    local changed = Logic.encodeProfessions(got) ~= Logic.encodeProfessions(db().professions)
    db().professions = got
    -- friends already told hear again only when the professions themselves change
    if changed and next(told) then
        told = {}
        ns.tellFriends()
    end
end

function ns.disenchanterFor()
    return Logic.disenchanter(SaibaSelloutDB, SaibaSelloutDB.disenchanter, ns.me, function(name)
        return (SSD.CanMailTo(name))
    end)
end

function ns.mailGuess(e)
    local classID, subclassID = select(6, C_Item.GetItemInfoInstant(e.itemID))
    return Logic.professionGuess(SaibaSelloutDB, classID, subclassID, ns.me, function(name)
        return (SSD.CanMailTo(name))
    end)
end

-- Read-only, for checks outside the addon that need the same guess without keeping a copy of the rule
GoingForASongDebug = GoingForASongDebug or {}
function GoingForASongDebug.mailGuess(itemID)
    if type(itemID) ~= "number" then
        return nil
    end
    return ns.mailGuess({ itemID = itemID })
end

local PREFIX = "GFAS"

-- Battle.net friends playing this game now, by the name mail takes; online ones only, as only they can answer
function ns.bnetCharacters()
    local out = {}
    if not (C_BattleNet and BNGetNumFriends) then
        return out
    end
    for i = 1, BNGetNumFriends() or 0 do
        for j = 1, (C_BattleNet.GetFriendNumGameAccounts and C_BattleNet.GetFriendNumGameAccounts(i)) or 0 do
            local g = C_BattleNet.GetFriendGameAccountInfo(i, j)
            if
                g
                and g.isOnline
                and g.clientProgram == (BNET_CLIENT_WOW or "WoW")
                and g.characterName
                and (not WOW_PROJECT_ID or g.wowProjectID == WOW_PROJECT_ID)
            then
                local realm = g.realmName or ""
                out[#out + 1] = {
                    name = realm ~= "" and (g.characterName .. "-" .. realm) or g.characterName,
                    gameAccountID = g.gameAccountID,
                }
            end
        end
    end
    return out
end

function ns.bnetWhy(name)
    local profs = SaibaSelloutDB.friendProfessions and SaibaSelloutDB.friendProfessions[SSD.NameKey(name)]
    local known = profs and Logic.professionNames(profs.skills) or ""
    return known ~= "" and ("Battle.net friend, " .. known) or "Battle.net friend"
end

-- Each friend's game account hears this character's professions once a session, and answers once in turn. It is a
-- sync, so nothing goes out until the gamer says yes (shareProfessions nil is not asked yet).
local function tell(gameAccountID)
    if SaibaSelloutDB.shareProfessions ~= true then
        return
    end
    if told[gameAccountID] or not BNSendGameData then
        return
    end
    told[gameAccountID] = true
    BNSendGameData(gameAccountID, PREFIX, Logic.encodeProfessions(db().professions))
end

if StaticPopupDialogs then
    StaticPopupDialogs["GOINGFORASONG_SHARE_PROFESSIONS"] = {
        text = "Share your characters' professions with Battle.net friends who use Going for a Song?",
        -- Escape, or another popup taking its place, leaves it unanswered, to ask again next session; only No is a no
        button1 = YES,
        button2 = NO,
        timeout = 0,
        whileDead = 1,
        hideOnEscape = 1,
        noCancelOnEscape = 1,
        OnAccept = function()
            SaibaSelloutDB.shareProfessions = true
            ns.tellFriends()
        end,
        OnCancel = function(_, _, reason)
            if reason == nil or reason == "clicked" then
                SaibaSelloutDB.shareProfessions = false
            end
        end,
    }
end

function ns.tellFriends()
    local friends = ns.bnetCharacters()
    if #friends == 0 then
        return
    end
    if SaibaSelloutDB.shareProfessions == nil then
        -- once a session: an unanswered prompt closed with Escape should not come back on every friend update
        if not ns.shareAsked and StaticPopup_Show then
            StaticPopup_Show("GOINGFORASONG_SHARE_PROFESSIONS")
        end
        ns.shareAsked = true
        return
    end
    for _, c in ipairs(friends) do
        if c.gameAccountID then
            tell(c.gameAccountID)
        end
    end
end

function ns.heardFriend(prefix, text, senderID)
    if prefix ~= PREFIX then
        return
    end
    local skills = Logic.decodeProfessions(text)
    if not skills then
        return
    end
    local name
    for _, c in ipairs(ns.bnetCharacters()) do
        if c.gameAccountID == senderID then
            name = c.name
        end
    end
    if not name then
        return
    end
    SaibaSelloutDB.friendProfessions = SaibaSelloutDB.friendProfessions or {}
    SaibaSelloutDB.friendProfessions[SSD.NameKey(name)] = { skills = skills, at = time() }
    tell(senderID)
end

local prof = CreateFrame("Frame")
prof:RegisterEvent("PLAYER_LOGIN")
prof:RegisterEvent("SKILL_LINES_CHANGED")
prof:RegisterEvent("BN_CHAT_MSG_ADDON")
prof:RegisterEvent("BN_FRIEND_INFO_CHANGED")
prof:SetScript("OnEvent", function(_, event, ...)
    if event == "BN_CHAT_MSG_ADDON" then
        return ns.heardFriend(...)
    end
    if event == "BN_FRIEND_INFO_CHANGED" then
        return ns.tellFriends()
    end
    ns.recordProfessions()
    if event == "PLAYER_LOGIN" then
        if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then
            C_ChatInfo.RegisterAddonMessagePrefix(PREFIX)
        end
        C_Timer.After(10, ns.tellFriends)
    end
end)

local function box()
    if ns.mailPick then
        return ns.mailPick
    end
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
    f.search = Skin.textBox(f, W - 24, 48, 24)
    f.search.hint = Skin.fs(f.search, 11, "dim", "LEFT")
    f.search.hint:SetPoint("LEFT", 8, 0)
    f.search.hint:SetText("Type a name, then Enter...")
    f.search:SetScript("OnTextChanged", function(self)
        self.hint:SetShown(self:GetText() == "")
    end)
    f.search:SetScript("OnEnterPressed", function(self)
        local name = self:GetText():gsub("^%s+", ""):gsub("%s+$", "")
        if name ~= "" then
            f.pick(name)
        end
    end)
    f.search:SetScript("OnEscapePressed", function()
        f:Hide()
    end)
    f.howLabel = Skin.fs(f, 12, "text", "LEFT")
    f.howLabel:SetText("How many")
    f.how = Skin.editBox(f, 44, 4, 22)
    f.how:SetPoint("LEFT", f.howLabel, "RIGHT", 8, 0)
    local howUp = Skin.steps(f.how, function(d)
        if (f.e.count or 1) <= 1 then
            return
        end
        f.how:ClearFocus()
        f.how:SetText(tostring(math.max(1, math.min(f.free, f.how:GetNumber() + d))))
    end)
    f.of = Skin.fs(f, 12, "dim", "LEFT")
    f.of:SetPoint("LEFT", howUp, "RIGHT", 8, 0)
    f.remember = CreateFrame("CheckButton", nil, f, "UICheckButtonTemplate")
    f.remember:SetSize(24, 24)
    Skin.widget("check", f.remember)
    f.rememberLabel = Skin.fs(f, 12, "text", "LEFT")
    f.rememberLabel:SetPoint("LEFT", f.remember, "RIGHT", 4, 0)
    f.note = Skin.fs(f, 11, "dim", "LEFT")
    f.note:SetWidth(W - 24)
    f.done = Skin.button(f, "Done", 60, 22)
    f.done:SetPoint("BOTTOMRIGHT", -10, 10)
    f.done:SetScript("OnClick", function()
        f:Hide()
    end)
    f:Hide()
    ns.mailPick = f
    return f
end

local function row(f, i)
    local b = f.rows[i]
    if b then
        return b
    end
    b = Skin.button(f, "", W - 24, ROW_H, 11)
    b.text:ClearAllPoints()
    b.text:SetPoint("LEFT", 8, 0)
    b.why = Skin.fs(b, 11, "dim", "RIGHT")
    b.why:SetPoint("RIGHT", -8, 0)
    b:SetScript("OnClick", function(self)
        f.pick(self.name, self.disenchant)
    end)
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
        b.name, b.disenchant = p.name, p.disenchant or false
        b.text:SetText(p.name)
        b.why:SetText(p.why)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 12, y)
        b:Show()
        y = y - ROW_H - 2
    end
    for i = #people + 1, #f.rows do
        f.rows[i]:Hide()
    end
    f.search:ClearAllPoints()
    f.search:SetPoint("TOPLEFT", 12, y - 6)
    y = y - 36
    -- a single item has no amount to ask, so the row stays, faded, rather than moving what is under it
    f.howLabel:ClearAllPoints()
    f.howLabel:SetPoint("TOPLEFT", 12, y - 4)
    for _, w in ipairs({ f.how, f.how.up, f.how.down }) do
        w:SetEnabled(stack)
        w:SetAlpha(stack and 1 or 0.4)
    end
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
    f.note:SetText(
        f.always and "Picking queues it every visit (you right-clicked)."
            or "Picking queues it once (you left-clicked)."
    )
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
    f.pick = function(name, disenchant)
        local d = db()
        local stack = (e.count or 1) > 1
        local n = stack and f.how:GetNumber() or nil
        if n and (n <= 0 or n >= f.free) and #Logic.mailRecipients(d, e.itemID) == 0 then
            n = nil
        end
        Logic.addMailRecipient(d, e.itemID, name, n, f.remember:GetChecked(), nil, disenchant)
        if Logic.queueOf(d, e.itemID) ~= "mail" then
            Logic.setQueue(d, e.itemID, "mail", f.always)
        end
        if not stack then
            f:Hide()
        else
            f.search:SetText("")
            layout(f)
        end
        ns.bags.update()
    end
    layout(f)
    f:ClearAllPoints()
    f:SetPoint("LEFT", anchor or ns.bags.frame, "RIGHT", 4, 0)
    f:Show()
    f.search:SetFocus()
end
