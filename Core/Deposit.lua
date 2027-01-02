local _, ns = ...
local Logic = ns.Logic
local db = ns.db

local function depositStacks(stacks, done)
    local queue = {}
    for _, st in ipairs(stacks) do
        queue[#queue + 1] = st
    end
    if #queue == 0 then
        return
    end
    local ticker
    ticker = C_Timer.NewTicker(0.12, function()
        local st = table.remove(queue, 1)
        if st and ns.where() == "bank" and ns.stillThere(st) then
            C_Container.UseContainerItem(st.bag, st.slot)
        end
        if #queue == 0 then
            ticker:Cancel()
            if done then
                done()
            end
            ns.refresh()
        end
    end)
end

function ns.bankItem(row)
    depositStacks(row.stacks or { row }, function()
        if row.stacks then
            Logic.doneOnce(db(), row.itemID, "bank")
        else
            Logic.spendAmt(db(), row, "bank")
        end
    end)
end

function ns.bankQueued()
    ns.scan()
    local items = Logic.queuedFor(ns.entries, db(), "bank")
    depositStacks(items, function()
        for _, e in ipairs(items) do
            Logic.doneOnce(db(), e.itemID, "bank")
        end
    end)
end
