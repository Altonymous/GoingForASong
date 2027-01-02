local _, ns = ...
local Win, Api = ns.BagWin, ns.BagApi

local W, H = 1020, 600

function Win.savePlace(bags, f)
    local left, top = f:GetLeft(), f:GetTop()
    if left and top then
        Win.state(bags).pos = { left = left, top = top }
    end
end

function Win.defaultPos(bags, scale)
    local size = Win.state(bags).size
    if not bags.hasActs then
        return { left = 40 / scale, top = (UIParent:GetHeight() - 110) / scale }
    end
    return {
        left = (UIParent:GetWidth() - 40) / scale - (size and size.w or W),
        top = 90 / scale + (size and size.h or H),
    }
end

function Api.savePlace(bags)
    if bags.frame then
        Win.savePlace(bags, bags.frame)
    end
end

function Api.resizeTo(bags, w, h)
    local f = bags.frame
    if not f then
        return
    end
    Win.state(bags).size = { w = w, h = h }
    f:SetSize(w, h)
    Win.savePlace(bags, f)
    bags.update()
end

function Api.moveTo(bags, left, top)
    local f = bags.frame
    if not f then
        return
    end
    Win.state(bags).pos = { left = left, top = top }
    f:ClearAllPoints()
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
end

function Win.place(bags, f)
    local s = Win.state(bags)
    local scale = Win.db().opts.bagScale or 1
    f:SetScale(scale)
    f:ClearAllPoints()
    local pos = s.pos or Win.defaultPos(bags, scale)
    f:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", pos.left, pos.top)
    local size = s.size
    f:SetSize(size and size.w or W, size and size.h or H)
end
