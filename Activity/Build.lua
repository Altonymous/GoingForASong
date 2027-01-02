local _, ns = ...
local Skin, Dock = ns.Skin, ns.Dock
local GR = GoingRate.API
local Activity = ns.activity
local Shared = ns.ActivityShared
local W, H, MIN_W, MIN_H, MAX_W, MAX_H, TOP_H, SEC_H, BAN_H, LISTS, inv, locked, rect, separate, startPreview, finish, paneFor, keyOf =
    Shared.W,
    Shared.H,
    Shared.MIN_W,
    Shared.MIN_H,
    Shared.MAX_W,
    Shared.MAX_H,
    Shared.TOP_H,
    Shared.SEC_H,
    Shared.BAN_H,
    Shared.LISTS,
    Shared.inv,
    Shared.locked,
    Shared.rect,
    Shared.separate,
    Shared.startPreview,
    Shared.finish,
    Shared.paneFor,
    Shared.keyOf

local WHERE_LABEL = {
    vendor = "At a vendor",
    auction = "At the auction house",
    mail = "At a mailbox",
    bank = "At a banker",
    guild = "At a guild vault",
}

local function titleDragStart(_, button)
    if locked() then
        return
    end
    local s, f, host = Activity.state(), Activity.frame, inv()
    if s.docked and button ~= "RightButton" then
        Activity.moving = "pair"
        host:StartMoving()
        return
    end
    if s.docked then
        separate()
    end
    Activity.moving = "activity"
    f:StartMoving()
    startPreview()
end

local function titleDragStop()
    local f, host = Activity.frame, inv()
    if Activity.moving == "pair" then
        host:StopMovingOrSizing()
        if ns.bags.savePlace then
            ns.bags.savePlace()
        end
        Activity.moving = nil
        return
    end
    if Activity.moving ~= "activity" then
        return
    end
    f:StopMovingOrSizing()
    finish()
end

local function tab(parent, label, onClick)
    local b = Skin.button(parent, label, 100, 30, 13)
    b.active = Skin.tex(b, "BORDER", "tabOn")
    b.active:SetAllPoints()
    b.active:Hide()
    b:SetWidth(math.max(80, (b.text:GetStringWidth() or 50) + 28))
    b:SetScript("OnClick", onClick)
    return b
end

local function buildViewTabs(top)
    Activity.tabs = {}
    local prev
    for _, v in ipairs(Activity.VIEWS) do
        local b = tab(top, v.name, function()
            Activity.state().view = v.key
            Activity.paintTabs()
        end)
        b.key = v.key
        if prev then
            b:SetPoint("LEFT", prev, "RIGHT", 4, 0)
        else
            b:SetPoint("LEFT", top, "LEFT", 8, 0)
        end
        prev = b
        Activity.tabs[#Activity.tabs + 1] = b
    end
end

local function showGameTip(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
    GameTooltip:AddLine("Show the game's window", 1, 1, 1)
    GameTooltip:AddLine(
        "Uses the game's own window here and hides this panel until you leave. The Activity tab brings it back.",
        0.8,
        0.8,
        0.8,
        true
    )
    GameTooltip:Show()
end

local function buildGameButton(top)
    local game = Skin.button(top, "Show the game's window", 170, 26, 12)
    game:SetPoint("RIGHT", top, "RIGHT", -8, 0)
    game:SetScript("OnClick", function()
        Activity.showGame()
    end)
    game:SetScript("OnEnter", showGameTip)
    game:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    Activity.gameButton = game
end

local function buildTitle(f)
    local top = Skin.titleBar(f, TOP_H)
    top:SetScript("OnDragStart", titleDragStart)
    top:SetScript("OnDragStop", titleDragStop)
    local rule = Skin.tex(top, "BORDER", "border")
    rule:SetPoint("BOTTOMLEFT")
    rule:SetPoint("BOTTOMRIGHT")
    rule:SetHeight(1)

    buildViewTabs(top)
    buildGameButton(top)
    return top
end

local function buildSections(f, top)
    local sec = CreateFrame("Frame", nil, f)
    sec:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, 0)
    sec:SetPoint("TOPRIGHT", top, "BOTTOMRIGHT", 0, 0)
    sec:SetHeight(SEC_H)
    Activity.secRow = sec
    Activity.secTabs = {}
    local prev
    for i = 1, 5 do
        local b = tab(sec, "", function(self)
            local s = Activity.state()
            s.sections[s.view] = self.name
            Activity.paintTabs()
        end)
        b:SetHeight(24)
        b.name = false
        if prev then
            b:SetPoint("LEFT", prev, "RIGHT", 4, 0)
        else
            b:SetPoint("LEFT", sec, "LEFT", 8, 0)
        end
        prev = b
        Activity.secTabs[i] = b
    end
    return sec
end

local function scanTip(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOPRIGHT")
    GameTooltip:AddLine("Full scan", 1, 1, 1)
    GameTooltip:AddLine(
        "Reads every auction on the auction house at once, for prices. The game allows one every 15 minutes.",
        0.8,
        0.8,
        0.8,
        true
    )
    local at = GR.GetLastScan and GR.GetLastScan().fullAt
    GameTooltip:AddLine(
        at and ("Last full scan: " .. date("%b ", at) .. tonumber(date("%d", at)) .. date(", %H:%M", at))
            or "Last full scan: none yet",
        0.8,
        0.8,
        0.8
    )
    if self.why then
        GameTooltip:AddLine("Not started: " .. self.why .. ".", 1, 0.4, 0.4, true)
    end
    GameTooltip:Show()
end

local function buildScan(sec)
    local scan = Skin.button(sec, "Full scan", 130, 24, 12)
    scan:SetPoint("RIGHT", sec, "RIGHT", -8, 0)
    scan:SetScript("OnClick", function(self)
        local ok, why = GR.StartScan("full")
        self.why = not ok and why or nil
        Activity.paintScan()
        self:GetScript(self.why and self:IsMouseOver() and "OnEnter" or "OnLeave")(self)
    end)
    scan:SetScript("OnEnter", scanTip)
    scan:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    scan:Hide()
    Activity.scanButton = scan
end

local function buildBody(f)
    local body = CreateFrame("Frame", nil, f)
    Activity.body = body
    Activity.bodyTitle = Skin.fs(body, 16, "text", "LEFT")
    Activity.bodyTitle:SetPoint("TOPLEFT", body, "TOPLEFT", 12, -12)
    Activity.bodyNote = Skin.fs(body, 13, "dim", "LEFT")
    Activity.bodyNote:SetPoint("TOPLEFT", Activity.bodyTitle, "BOTTOMLEFT", 0, -6)
    Activity.bodyNote:SetPoint("RIGHT", body, "RIGHT", -12, 0)
    local open = Skin.button(body, "Open Inventory: Auction view", 220, 26, 12)
    open:SetPoint("TOPLEFT", Activity.bodyNote, "BOTTOMLEFT", 0, -10)
    open:SetScript("OnClick", function()
        local B = ns.bags
        B.setShown(true)
        if B.state().area ~= "gfas:auction" then
            B.state().area = "gfas:auction"
            B.offset = 0
        end
        B.update()
    end)
    open:Hide()
    Activity.pickButton = open
end

local function buildLists()
    for key, l in pairs(LISTS) do
        local view, section = key:match("^(.-):(.+)$")
        local pane = paneFor(keyOf(view, section))
        l.t = ns.PlaceList.new(pane, l.area, l.cols, l.right)
        l.t.labels, l.t.widths = l.labels, l.widths
        if l.history then
            l.t.source = function()
                return ns.bags.eventHistory(l.history, "")
            end
        end
        if l.away then
            l.queue = Activity.queuePanel(pane, l.away, WHERE_LABEL[view])
        end
    end
    for _, view in ipairs({ "vendor", "auction", "mail" }) do
        Activity.settings = Activity.settings or {}
        Activity.settings[view] = ns.settingsInto(paneFor(view .. ":Settings"), view)
    end
    ns.buy.build(paneFor("auction:Buy"))
    ns.auctions.build(paneFor("auction:Auctions"))
end

local function buildBanner(f)
    local ban = CreateFrame("Frame", nil, f)
    ban:SetHeight(BAN_H)
    ban.bg = Skin.tex(ban, "BACKGROUND", "awayBg")
    ban.bg:SetAllPoints()
    ban.tag = Skin.fs(ban, 12, "away", "LEFT")
    ban.tag:SetPoint("LEFT", ban, "LEFT", 10, 0)
    ban.tag:SetText("Away")
    ban.text = Skin.fs(ban, 13, "text", "LEFT")
    ban.text:SetPoint("LEFT", ban.tag, "RIGHT", 10, 0)
    ban.when = Skin.fs(ban, 12, "dim", "RIGHT")
    ban.when:SetPoint("RIGHT", ban, "RIGHT", -10, 0)
    ban:Hide()
    Activity.banner = ban
    local edge = CreateFrame("Frame", nil, f)
    edge:SetAllPoints(f)
    edge:SetFrameLevel((f:GetFrameLevel() or 1) + 15)
    Skin.border(edge, "away")
    edge:Hide()
    Activity.awayEdge = edge
end

local function saveSize(f)
    f:StopMovingOrSizing()
    local s = Activity.state()
    local w, h = f:GetWidth(), f:GetHeight()
    if s.docked and ns.bags.resizeTo then
        local host = inv()
        if Dock.beside(s.side) then
            ns.bags.resizeTo(host:GetWidth(), h)
        else
            ns.bags.resizeTo(w, host:GetHeight())
        end
    end
    local old = s.size or {}
    s.size = {
        w = (s.docked and not Dock.beside(s.side)) and (old.w or W) or w,
        h = (s.docked and Dock.beside(s.side)) and (old.h or H) or h,
    }
    if not s.docked then
        local r = rect(f)
        if r then
            s.pos = { left = r.left, top = r.top }
        end
    end
    Activity.apply()
end

local function buildSizer(f)
    local sizer = Skin.sizeGrip(f)
    sizer:SetScript("OnMouseDown", function()
        if not locked() then
            f:StartSizing("BOTTOMRIGHT")
        end
    end)
    sizer:SetScript("OnMouseUp", function()
        saveSize(f)
    end)
    sizer:SetScript("OnDoubleClick", function()
        Activity.state().size = nil
        Activity.apply()
    end)
end

local function buildPreview(f, host)
    local p = CreateFrame("Frame", nil, host)
    p:SetFrameLevel((f:GetFrameLevel() or 1) + 30)
    Skin.border(p, "accent")
    p.label = Skin.fs(p, 13, "accent", "RIGHT")
    p.label:SetPoint("BOTTOMRIGHT", p, "BOTTOMRIGHT", -10, 8)
    p.label:SetText("Release to dock")
    p:Hide()
    Activity.preview = p
end

function Activity.build()
    if Activity.frame or not inv() then
        return
    end
    local host = inv()
    local f = CreateFrame("Frame", "GoingForASongActivity", host)
    Activity.frame = f
    f:SetFrameLevel((host:GetFrameLevel() or 1) + 5)
    Skin.window(f, MIN_W, MIN_H, MAX_W, MAX_H)
    f:Hide()
    local top = buildTitle(f)
    local sec = buildSections(f, top)
    buildScan(sec)
    buildBody(f)
    buildLists()
    buildBanner(f)
    buildSizer(f)
    buildPreview(f, host)
    Activity.paintTabs()
end
