package.path = "../runtime/lua/?.lua;../runtime/lua/?/init.lua;" .. package.path
package.cpath = "../runtime/?.dll;" .. package.cpath
dofile("HeadlessWrapper.lua")
newBuild()
local function recalc() build.configTab:BuildModList() runCallback("OnFrame") build.buildFlag = true runCallback("OnFrame") end
local items = build.itemsTab
print("slots exist", items.slots["Charm 4"] ~= nil, items.slots["Charm 6"] ~= nil, "activeItemSet entry", items.activeItemSet["Charm 6"] ~= nil)
recalc()
print("no charm slots: shown 4/6 =", items.slots["Charm 4"].shown(), items.slots["Charm 6"].shown())
build.configTab.input.customMods = "+5 Charm Slots"
recalc()
print("5 charm slots: shown 4/5/6 =", items.slots["Charm 4"].shown(), items.slots["Charm 5"].shown(), items.slots["Charm 6"].shown())
local ok, err = xpcall(function()
-- put a charm in slot 5 and see that it is used
local item = new("Item"):Item("Rarity: MAGIC\nThawing Charm\nThawing Charm")
items:AddItem(item, true)
items.slots["Charm 5"]:SetSelItemId(item.id)
items.activeItemSet["Charm 5"].active = true
items.slots["Charm 5"].active = true
recalc()
print("charm in slot 5: EmptyCharms =", build.calcsTab.mainOutput.EmptyCharms, "in env.charms =", build.calcsTab.mainEnv.charms[item] == true)
local xml = build:SaveDB("x")
print("saved xml has Charm 5 slot:", xml:find('name="Charm 5"', 1, true) ~= nil)
loadBuildFromXML(xml, "x")
print("reloaded: Charm 5 item =", build.itemsTab.slots["Charm 5"].selItemId ~= 0)
end, debug.traceback)
print('rest ok', ok, err)
