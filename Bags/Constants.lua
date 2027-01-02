local _, ns = ...

ns.BagWin, ns.BagApi = {}, {}
ns.PROTECT_ICON = "Interface\\AddOns\\GoingForASong\\Media\\Protected.png"

ns.BagShared = {
    TOP_H = 44,
    FOOT_H = 30,
    SIDE_W = 184,
    RAIL_W = 46,
    ITEM_H = 44,
    ITEM_ICON = 34,
    GROUP_H = 28,
    ACT_SIZE = 30,
    ACT_GAP = 3,
    COL_MIN = 30,
    COL_MAX = 240,
    COL_FLOOR = { tags = 60, ilvl = 34, req = 34, count = 60, vendor = 64, ah = 72, profit = 72 },
    EUI_ARROW = "Interface\\AddOns\\EllesmereUI\\media\\icons\\eui-arrow-left.png",
    RESET_KEY = "gfas:reset",
    LOG_VIEWS = { ["gfas:history"] = true, ["gfas:guildlog"] = true, ["gfas:moneylog"] = true },
    BB_ROW = 34,
    BB_PAD = 10,
    rowOfButton = setmetatable({}, { __mode = "k" }),
}
