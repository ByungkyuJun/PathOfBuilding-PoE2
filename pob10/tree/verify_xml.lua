-- reload a saved result and report points by mode and the metric, independent of the search script
local dir, xmlPath, outDir, TAG = arg[1], arg[2], arg[3], arg[4]
local B = dofile(dir .. "/blib.lua"); B.init()
local f = io.open(xmlPath, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, TAG); B.calc()
local o = B.o()
local u, a, s, so, w1, w2, w3 = build.spec:CountAllocNodes()
print(string.format("VERIFY\t%s\ttree %s\tused %d asc %d ws %d/%d/%d main %d\tFullDPS %.0f Combined %.0f EHP %.0f res %d/%d/%d spiritFree %s str %d/%d dex %d/%d int %d/%d",
	TAG, tostring(build.spec.treeVersion), u, a, w1, w2, w3, u - w1 - w2 - w3, o.FullDPS or 0, o.CombinedDPS or 0, o.TotalEHP or 0, o.FireResist or 0, o.ColdResist or 0, o.LightningResist or 0, tostring(o.SpiritUnreserved), o.Str or 0, o.ReqStr or 0, o.Dex or 0, o.ReqDex or 0, o.Int or 0, o.ReqInt or 0))
