local Layout = {}

local TEXT_W_PER_PX = 0.55

local function parts(point)
    point = point or "CENTER"
    local h = point:find("LEFT") and 0 or point:find("RIGHT") and 1 or 0.5
    local v = point:find("TOP") and 0 or point:find("BOTTOM") and 1 or 0.5
    return h, v, point:find("LEFT") or point:find("RIGHT"), point:find("TOP") or point:find("BOTTOM")
end
Layout.parts = parts

local function parentOf(r)
    return rawget(r, "owner") or rawget(r, "parent")
end

function Layout.textWidth(r)
    local size = rawget(r, "fontSize") or 13
    return #tostring(rawget(r, "text") or "") * size * TEXT_W_PER_PX
end

local function isText(r)
    return rawget(r, "objType") == "FontString"
end

local function ownSize(r, axis)
    local v = rawget(r, axis == "x" and "w" or "h")
    if v then
        return v
    end
    if isText(r) then
        if axis == "x" then
            return Layout.textWidth(r)
        end
        return (rawget(r, "fontSize") or 13) + 2
    end
    return nil
end

function Layout.new(root, rootRect)
    local self = { cache = { [root] = rootRect }, root = root }
    local function rectOf(r, depth)
        if self.cache[r] ~= nil then
            return self.cache[r] or nil
        end
        if depth > 60 then
            return nil
        end
        self.cache[r] = false
        local anchors = rawget(r, "anchors")
        local all = rawget(r, "allPoints")
        if (not anchors or #anchors == 0) and all then
            local to = all == true and parentOf(r) or all
            local pr = to and rectOf(to, depth + 1)
            self.cache[r] = pr and { left = pr.left, right = pr.right, top = pr.top, bottom = pr.bottom } or false
            return self.cache[r] or nil
        end
        if not anchors or #anchors == 0 then
            return nil
        end
        local xs, ys = {}, {}
        for _, raw in ipairs(anchors) do
            local a = raw
            if type(raw.rel) == "number" then
                a = { point = raw.point, x = raw.rel, y = raw.relPoint }
            end
            local rel = a.rel
            if type(rel) == "string" then
                rel = _G[rel]
            end
            rel = rel or parentOf(r)
            local rr = rel and rectOf(rel, depth + 1)
            if not rr then
                self.cache[r] = false
                return nil
            end
            local ph, pv, hasH, hasV = parts(a.point)
            local rh, rv = parts(a.relPoint or a.point)
            local x = rr.left + (rr.right - rr.left) * rh + (a.x or 0)
            local y = rr.top + (rr.bottom - rr.top) * rv - (a.y or 0)
            xs[#xs + 1] = { part = ph, at = x, edge = hasH }
            ys[#ys + 1] = { part = pv, at = y, edge = hasV }
        end
        local out = {}
        for _, axis in ipairs({ { "x", xs, "left", "right" }, { "y", ys, "top", "bottom" } }) do
            local list, lo, hi = axis[2], axis[3], axis[4]
            local low, high
            for _, c in ipairs(list) do
                if c.part == 0 then
                    low = c.at
                elseif c.part == 1 then
                    high = c.at
                end
            end
            local size = ownSize(r, axis[1])
            if low and high then
                out[lo], out[hi] = low, high
            elseif size then
                local c = list[1]
                for _, x in ipairs(list) do
                    if x.part ~= 0.5 then
                        c = x
                    end
                end
                out[lo] = c.at - size * c.part
                out[hi] = out[lo] + size
            else
                out[lo], out[hi] = list[1].at, list[1].at
            end
        end
        self.cache[r] = out
        return out
    end
    function self.rect(r)
        return rectOf(r, 0)
    end
    return self
end

function Layout.shownUnder(frames, root)
    local out = {}
    for _, r in ipairs(frames) do
        local p, ok = r, true
        while p and p ~= root do
            if rawget(p, "shown") == false then
                ok = false
                break
            end
            p = parentOf(p)
        end
        if ok and p == root and r ~= root then
            out[#out + 1] = r
        end
    end
    return out
end

function Layout.overlap(a, b)
    return a.left < b.right - 0.5 and b.left < a.right - 0.5 and a.top < b.bottom - 0.5 and b.top < a.bottom - 0.5
end

return Layout
