local dir, xmlPath, outDir, TAG = arg[1], arg[2], arg[3], arg[4]
local B = dofile(dir .. "/blib.lua"); B.init()
local f = io.open(xmlPath, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, TAG); B.calc()
local function show(t)
	local o = B.o()
	local w = {}
	for _, sn in ipairs({ "Weapon 1", "Weapon 2", "Weapon 1 Swap", "Weapon 2 Swap" }) do
		local s = build.itemsTab.slots[sn]; local it = s and build.itemsTab.items[s.selItemId]
		w[#w + 1] = sn .. "=" .. tostring(it and it.name) .. (s and s.active == false and "(inactive)" or "")
	end
	print(string.format("%s\tspirit %s free %s Combined %.0f minion %.0f\t%s", t, tostring(o.Spirit), tostring(o.SpiritUnreserved), o.CombinedDPS or 0, o.Minion and o.Minion.CombinedDPS or 0, table.concat(w, "; ")))
end
show("load")
local spec = build.spec
local saved = {}
for id, node in pairs(spec.allocNodes) do saved[id] = true end
for id, node in pairs(spec.allocNodes) do
	if not node.ascendancyName and node.type ~= "ClassStart" and node.type ~= "AscendClassStart" then node.alloc = false; spec.allocNodes[id] = nil end
end
spec:BuildAllDependsAndPaths(); B.calc(); show("empty(no convert)")
-- which single node restores it? try each originally allocated non-asc node alone with its path
local calcFunc = build.calcsTab:GetMiscCalculator()
for id in pairs(saved) do
	local n = spec.nodes[id]
	if n and not n.ascendancyName and n.path and n.type ~= "ClassStart" then
		local add = {}
		for _, pn in ipairs(n.path) do add[pn] = true end
		local o = calcFunc({ addNodes = add }, false, nil, true)
		if (o.Spirit or 0) > 150 then print("RESTORES", n.dn, n.type, "pathDist", n.pathDist, "spirit", o.Spirit) end
	end
end
