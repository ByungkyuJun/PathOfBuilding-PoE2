package.path = "../runtime/lua/?.lua;../runtime/lua/?/init.lua;" .. package.path
package.cpath = "../runtime/?.dll;" .. package.cpath
dofile("HeadlessWrapper.lua")
local function recalc() build.configTab:BuildModList() runCallback("OnFrame") build.buildFlag = true runCallback("OnFrame") return build.calcsTab.mainOutput end
local ok, err = xpcall(function()
newBuild()
build.skillsTab:PasteSocketGroup("Fireball 20/0  1")
build.configTab.input.customMods = "100% chance to Ignite\n100% chance to Poison on Hit\nAttacks have 100% chance to cause Bleeding\nBleeding you inflict is Aggravated"
local o = recalc()
print("IgniteDuration", o.IgniteDuration, "PoisonDuration", o.PoisonDuration)
newBuild()
build.skillsTab:PasteSocketGroup("Rake 20/0  1")
build.itemsTab:CreateDisplayItemFromRaw("Rarity: NORMAL\nHardwood Spear\nHardwood Spear") build.itemsTab:AddDisplayItem()
build.configTab.input.customMods = "100% chance to inflict Bleeding on Hit"
o = recalc()
print("BleedDuration", o.BleedDuration, "BleedDPS", o.BleedDPS, "BleedChance", o.BleedChance)
end, debug.traceback)
print("ok", ok, err)
