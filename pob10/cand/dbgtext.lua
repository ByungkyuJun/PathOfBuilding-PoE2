local B = dofile(arg[1] .. "/blib.lua"); B.init()
local f = io.open(arg[2], "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, "x"); B.calc()
local pat = arg[3]
for _, node in pairs(build.spec.allocNodes) do for _, s in ipairs(node.sd or {}) do if s:lower():find(pat) then print("NODE", node.dn, s) end end end
for name, slot in pairs(build.itemsTab.slots) do
  local id = slot.selItemId; local it = id and id > 0 and build.itemsTab.items[id]
  if it then for _, k in ipairs({"implicitModLines","explicitModLines","enchantModLines","runeModLines"}) do for _, ml in ipairs(it[k] or {}) do if ml.line:lower():find(pat) then print("ITEM", name, it.name, ml.line) end end end end
end
for gi, g in ipairs(build.skillsTab.socketGroupList) do local t = {} for _, gm in ipairs(g.gemList) do t[#t+1] = tostring(gm.nameSpec) .. (gm.enabled == false and "(off)" or "") end print("GROUP", gi, g.enabled, table.concat(t, ", ")) end
print("LifeUnreservedPercent", build.calcsTab.mainOutput.LifeUnreservedPercent, "PowerChargesMax", build.calcsTab.mainOutput.PowerChargesMax)
