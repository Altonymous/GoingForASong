local _, ns = ...
local Win, Api = ns.BagWin, ns.BagApi
local Logic, Skin = ns.Logic, ns.Skin
local S = ns.BagShared
local BB_PAD, BB_ROW = S.BB_PAD, S.BB_ROW

function Win.buybackPanel(bags)
    if bags.buybackPanel then
        return bags.buybackPanel
    end
    local p = CreateFrame("Frame", "GoingForASongBuybackPanel", bags.frame)
    p:SetWidth(260)
    Skin.panel(p)
    Skin.accentLine(p)
    p.title = Skin.fs(p, 13, "text", "LEFT")
    p.title:SetPoint("TOPLEFT", BB_PAD, -BB_PAD)
    p.title:SetText("Buyback")
    p.count = Skin.fs(p, 12, "dim", "RIGHT")
    p.count:SetPoint("TOPRIGHT", -BB_PAD, -BB_PAD)
    p.hint = Skin.fs(p, 11, "dim", "LEFT")
    p.hint:SetWidth(240)
    bags.buybackRows = {}
    bags.buybackPanel = p
    p:Hide()
    ns.activity.adopt(p, "vendor", "Buyback")
    return p
end

function Win.iconRow(p, top, right)
    local r = CreateFrame("Button", nil, p)
    r:SetHeight(BB_ROW)
    r:SetPoint("TOPLEFT", p, "TOPLEFT", 0, top)
    r:SetPoint("RIGHT", p, "RIGHT", right, 0)
    local hl = r:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.08)
    r.icon = r:CreateTexture(nil, "ARTWORK")
    r.icon:SetSize(26, 26)
    r.icon:SetPoint("LEFT", BB_PAD, 0)
    return r
end

function Win.buybackRow(bags, p, i)
    local r = bags.buybackRows[i]
    if r then
        return r
    end
    r = Win.iconRow(p, -(BB_PAD + 22 + (i - 1) * BB_ROW), 0)
    r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    r.price = Skin.fs(r, 12, "text", "RIGHT")
    r.price:SetPoint("RIGHT", -BB_PAD, 0)
    r.name = Skin.fs(r, 12, "text", "LEFT")
    r.name:SetPoint("LEFT", r.icon, "RIGHT", 8, 0)
    r.name:SetPoint("RIGHT", r.price, "LEFT", -8, 0)
    r.name:SetWordWrap(false)
    r:SetScript("OnClick", function(self)
        if not self.sale then
            return
        end
        if Win.linkClick() then
            return Win.linkToChat(self.sale.link)
        end
        ns.buyBack({ buyback = self.sale })
    end)
    r:SetScript("OnEnter", function(self)
        if not self.sale then
            return
        end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if self.sale.link then
            GameTooltip:SetHyperlink(self.sale.link)
        else
            GameTooltip:AddLine(self.sale.name or "?")
        end
        GameTooltip:AddLine("Click to buy it back for " .. Logic.money(self.sale.price or 0), 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    bags.buybackRows[i] = r
    return r
end

local function saleHex(link)
    local quality = link and select(3, C_Item.GetItemInfo(link))
    local c = quality and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[quality]
    return c and c.hex or "|cffffffff"
end

local function paintSale(r, b)
    r.sale = b
    r.icon:SetTexture(b.icon)
    r.name:SetText(
        saleHex(b.link) .. (b.name or "?") .. "|r" .. ((b.qty or 1) > 1 and ("  |cff8898a8x" .. b.qty .. "|r") or "")
    )
    r.price:SetText(Logic.money(b.price or 0))
    r:Show()
end

local function buybackOn(bags)
    return bags.hasActs and not bags.offline and ns.where() == "vendor" and bags.frame and bags.frame:IsShown()
end

function Api.paintBuyback(bags)
    if not buybackOn(bags) then
        if bags.buybackPanel then
            bags.buybackPanel:Hide()
        end
        return
    end
    local p = Win.buybackPanel(bags)
    local list = ns.readBuyback()
    p.count:SetText(#list == 1 and "1 item" or (#list .. " items"))
    local n = 0
    for i = #list, 1, -1 do
        n = n + 1
        paintSale(Win.buybackRow(bags, p, n), list[i])
    end
    for i = n + 1, #bags.buybackRows do
        bags.buybackRows[i].sale = nil
        bags.buybackRows[i]:Hide()
    end
    p.hint:ClearAllPoints()
    p.hint:SetPoint("TOPLEFT", p, "TOPLEFT", BB_PAD, -(BB_PAD + 22 + n * BB_ROW + 8))
    p.hint:SetText(n == 0 and "Nothing to buy back." or "Click a row to buy it back.")
    p:Show()
end
