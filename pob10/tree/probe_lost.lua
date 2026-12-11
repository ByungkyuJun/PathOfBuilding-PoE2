local dir, xmlPath, outDir, TAG = arg[1], arg[2], arg[3], arg[4]
local B = dofile(dir .. "/blib.lua"); B.init()
for x in (arg[9] or ""):gmatch("[^,]+") do
	local f = io.open("C:/workspace/PoB10-work/tpl_xml/" .. x .. ".xml", "rb"); local xml = f:read("*a"); f:close()
	loadBuildFromXML(xml, x); B.calc()
	local before = {}
	for name, slot in pairs(build.itemsTab.slots) do if name:match("^Weapon") and (slot.selItemId or 0) > 0 then before[name] = slot.selItemId end end
	build.treeTab:ConvertToVersion("0_5", true, false)
	local spec = build.spec
	for id, node in pairs(spec.allocNodes) do if not node.ascendancyName and node.type ~= "ClassStart" and node.type ~= "AscendClassStart" then node.alloc = false; spec.allocNodes[id] = nil end end
	wipeTable(spec.jewels); spec:BuildAllDependsAndPaths()
	for _, slot in pairs(build.itemsTab.sockets) do slot:SetSelItemId(0) end
	build.itemsTab:PopulateSlots(); B.calc()
	local lost = {}
	for name, id in pairs(before) do if (build.itemsTab.slots[name].selItemId or 0) ~= id then lost[#lost + 1] = name end end
	print("LOSTCHK", x, #lost, table.concat(lost, ","))
end
