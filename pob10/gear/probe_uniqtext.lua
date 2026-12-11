-- probe_uniqtext.lua <toolsdir> <xml> <title>...: active mod lines of the equipped uniques with these titles
local toolsDir, xmlPath = arg[1], arg[2]
local want = {}
for i = 3, #arg do want[arg[i]] = true end
local B = dofile(toolsDir .. "/blib.lua"); B.init()
local f = io.open(xmlPath, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, "p")
for _, slot in pairs(build.itemsTab.slots) do
	local it = slot.selItemId and build.itemsTab.items[slot.selItemId]
	if it and it.rarity == "UNIQUE" and want[it.title] then
		local t = {}
		for _, kind in ipairs({ "implicitModLines", "explicitModLines" }) do
			for _, l in ipairs(it[kind] or {}) do
				if not l.variantList or (it.variant and l.variantList[it.variant]) then t[#t + 1] = l.line end
			end
		end
		print(string.format("U\t%s\t%s\t%s", it.title, tostring(it.variantList and it.variantList[it.variant] or ""), table.concat(t, " / ")))
	end
end
