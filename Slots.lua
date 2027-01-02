local _, ns = ...

local function slotKey(e)
    return e.bag .. ":" .. e.slot
end

function ns.slotIndex(entries)
    local index = {}
    for _, e in ipairs(entries or {}) do
        index[slotKey(e)] = e
    end
    return index
end

function ns.lastComplete(index, e)
    local old = index[slotKey(e)]
    if not (old and old.itemID == e.itemID) then
        return nil
    end
    local kept = {}
    for k, v in pairs(old) do
        kept[k] = v
    end
    kept.count = e.count
    return kept
end
