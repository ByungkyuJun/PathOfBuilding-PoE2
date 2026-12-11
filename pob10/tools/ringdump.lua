local dir, src = arg[1], arg[2]
local B = dofile(dir .. "/blib.lua"); B.init()
local f = io.open(src, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, "fb"); B.calc()
for _, sn in ipairs({ "Ring 1", "Ring 2" }) do
	local it = build.itemsTab.items[build.itemsTab.slots[sn].selItemId]
	print("==== " .. sn); print(it and it:BuildRaw() or "none")
end
