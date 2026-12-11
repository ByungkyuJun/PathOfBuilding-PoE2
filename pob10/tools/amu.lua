-- Parse check + DPS effect of the Gloam Amulet on the Facebreaker Loreweave build.
local dir, src, itemf = arg[1], arg[2], arg[3]
local B = dofile(dir .. "/blib.lua"); B.init()
local f = io.open(src, "rb"); local xml = f:read("*a"); f:close()
local g = io.open(itemf, "rb"); local raw = g:read("*a"); g:close()
loadBuildFromXML(xml, "fb"); B.calc()
build.configTab.input.enemyIsBoss = "Pinnacle"; B.calc()
local function line(tag)
	local o = B.o()
	local s = build.itemsTab.slots["Amulet"]
	local it = build.itemsTab.items[s.selItemId]
	print(string.format("%s dps %.0f life %d str %d amulet=%s", tag, o.TotalDPS or 0, o.Life or 0, o.Str or 0, tostring(it and it.name)))
end
line("BEFORE")
local old = build.itemsTab.items[build.itemsTab.slots["Amulet"].selItemId]
if old then print("OLDRAW"); print(old.raw) end
build.itemsTab:CreateDisplayItemFromRaw(raw)
local it = build.itemsTab.displayItem
build.itemsTab:AddDisplayItem()
build.itemsTab.slots["Amulet"]:SetSelItemId(it.id); build.itemsTab:PopulateSlots(); B.calc()
line("NEWAMULET")
for _, ml in ipairs(it.implicitModLines) do print("  IMPL", ml.line, "extra=" .. tostring(ml.extra)) end
for _, ml in ipairs(it.explicitModLines) do print("  MODLINE", ml.line, "extra=" .. tostring(ml.extra)) end
