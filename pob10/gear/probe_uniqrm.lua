-- probe_uniqrm.lua <toolsdir> <xml>...: for each equipped unique, DPS and EHP with that slot emptied (ratio to full)
local toolsDir = arg[1]
local B = dofile(toolsDir .. "/blib.lua"); B.init()
for i = 2, #arg do
	local f = io.open(arg[i], "rb"); local xml = f:read("*a"); f:close()
	loadBuildFromXML(xml, "p")
	B.calc()
	local useFull = (build.calcsTab.mainOutput.FullDPS or 0) > 0
	local calc = build.calcsTab:GetMiscCalculator()
	local function M(o) if useFull and o.FullDPS ~= nil then return o.FullDPS end local mo = build.calcsTab.mainEnv.minion and build.calcsTab.mainEnv.minion.output return math.max(o.CombinedDPS or 0, mo and mo.CombinedDPS or 0) end
	local o0 = calc({}, useFull)
	local m0, e0 = M(o0), o0.TotalEHP or 0
	local tag = arg[i]:match("([^/\\]+)%.xml$")
	for _, slot in pairs(build.itemsTab.slots) do
		local it = slot.selItemId and build.itemsTab.items[slot.selItemId]
		if it and it.rarity == "UNIQUE" and not slot.nodeId then
			local o = calc({ repSlotName = slot.slotName, repItem = nil }, useFull)
			print(string.format("RM\t%s\t%s\t%s\t%s\t%.3f\t%.3f", tag, slot.slotName, it.title, tostring(it.variantList and it.variantList[it.variant] or ""), m0 > 0 and M(o) / m0 or 0, e0 > 0 and (o.TotalEHP or 0) / e0 or 0))
		end
	end
end
