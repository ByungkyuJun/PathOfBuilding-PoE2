local dir, xmlPath = arg[1], arg[2]
local B = dofile(dir .. "/blib.lua"); B.init()
local f = io.open(xmlPath, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, "x"); build.configTab.input.enemyIsBoss = "Pinnacle"; B.calc()
print("main.defaultItemAffixQuality", main.defaultItemAffixQuality)
local slot = "Body Armour"
local cur = build.itemsTab.items[build.itemsTab.slots[slot].selItemId]
print("cur", cur and cur.name, cur and cur.base.type, cur and cur.base.subType)
local t = os.clock()
local calc = build.calcsTab:GetMiscCalculator()
print("getMisc", os.clock() - t)
local raw = "Rarity: Rare\nTest\n" .. cur.baseName .. "\nCrafted: true\nPrefix: {range:1}IncreasedLife7\nSuffix: {range:1}FireResist6\nQuality: 20\nItem Level: 82"
t = os.clock()
local it
for i = 1, 20 do it = new("Item"):Item(raw); it:Craft() end
print("item+craft x20", os.clock() - t)
for _, l in ipairs(it.explicitModLines) do print(" mod", l.line) end
print(it:BuildRaw())
t = os.clock()
local o
for i = 1, 20 do o = calc({ repSlotName = slot, repItem = it }) end
print("calc x20", os.clock() - t, o.Life, o.FireResist, o.TotalEHP, o.FullDPS, o.CombinedDPS)
t = os.clock()
for i = 1, 20 do o = calc({ repSlotName = slot, repItem = it }, false) end
print("calc nofull x20", os.clock() - t)
t = os.clock()
for i = 1, 20 do o = calc({ repSlotName = slot, repItem = it }, false, nil, true) end
print("calc noEHP x20", os.clock() - t)
local n = 0 for k, v in pairs(data.itemMods) do n = n + 1; io.write(k, " ") end print()
