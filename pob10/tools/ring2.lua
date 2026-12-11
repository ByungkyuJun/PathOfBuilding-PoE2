-- Facebreaker build: Loreweave full + Gloam amulet + two Breach Rings. Prints each step, saves xml.
local dir, src, amuf, ringf, dst = arg[1], arg[2], arg[3], arg[4], arg[5]
local B = dofile(dir .. "/blib.lua"); B.init()
local function rd(p) local f = io.open(p, "rb"); local s = f:read("*a"); f:close(); return s end
loadBuildFromXML(rd(src), "fb"); B.calc()
build.configTab.input.enemyIsBoss = "Pinnacle"; B.calc()
local function line(tag)
	local o = B.o()
	print(string.format("%s dps %.0f life %d str %d dex %d int %d fire %s cold %s light %s", tag, o.TotalDPS or 0, o.Life or 0, o.Str or 0, o.Dex or 0, o.Int or 0,
		tostring(o.FireResist), tostring(o.ColdResist), tostring(o.LightningResist)))
end
local function put(slot, raw)
	build.itemsTab:CreateDisplayItemFromRaw(raw)
	local it = build.itemsTab.displayItem
	build.itemsTab:AddDisplayItem()
	build.itemsTab.slots[slot]:SetSelItemId(it.id); build.itemsTab:PopulateSlots(); B.calc()
	return it
end
line("LOREWEAVE_FULL")
put("Amulet", rd(amuf)); line("+AMULET")
local r1 = put("Ring 1", rd(ringf)); line("+RING1")
local r2 = put("Ring 2", rd(ringf)); line("+RING2")
for _, ml in ipairs(r1.explicitModLines) do print("  MODLINE", ml.line, "scalar=" .. tostring(ml.valueScalar)) end
print(r1:BuildRaw())
local out = build:SaveDB("code")
local o = io.open(dst, "wb"); o:write(out); o:close()
print("SAVED", #out)
