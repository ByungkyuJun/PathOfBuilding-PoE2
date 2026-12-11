package.path = "../runtime/lua/?.lua;../runtime/lua/?/init.lua;" .. package.path
package.cpath = "../runtime/?.dll;" .. package.cpath
dofile("HeadlessWrapper.lua")
local function recalc() build.configTab:BuildModList() runCallback("OnFrame") build.buildFlag = true runCallback("OnFrame") return build.calcsTab.mainOutput end
local ok, err = xpcall(function()
newBuild()
local o = recalc()
print("before: StunThreshold", o.StunThreshold, "AilmentThreshold", o.AilmentThreshold)
local raw = "Rarity: NORMAL\nFur Plate\nFur Plate\nSockets: S\nRune: Perfect Stone Rune\n"
build.itemsTab:CreateDisplayItemFromRaw(raw)
local it = build.itemsTab.displayItem
for _, l in ipairs(it.runeModLines or {}) do print("rune line:", l.line) end
build.itemsTab:AddDisplayItem()
o = recalc()
print("after:  StunThreshold", o.StunThreshold, "AilmentThreshold", o.AilmentThreshold)
end, debug.traceback)
print("ok", ok, err)
