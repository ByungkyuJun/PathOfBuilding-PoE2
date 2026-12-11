local dir = arg[1]
local B = dofile(dir .. "/blib.lua"); B.init()
B.new(90)
local spec = build.spec
print("treeVersion", spec.treeVersion, "latest", latestTreeVersion)
for id, c in pairs(spec.tree.classes) do
	local a = {}
	for aid, asc in pairs(c.classes or {}) do a[#a + 1] = aid .. "=" .. tostring(asc.name) end
	print("class", id, c.name, table.concat(a, ", "))
end
local types = {}
for id, n in pairs(spec.nodes) do types[n.type or "?"] = (types[n.type or "?"] or 0) + 1 end
for k, v in pairs(types) do print("type", k, v) end
for k, v in pairs(data.uniqueMods or {}) do end
local um = LoadModule("Data/ModItemExclusive")
print("lw base phys:", um["UniqueAddedPhysicalDamage1BigRange"] and um["UniqueAddedPhysicalDamage1BigRange"][1])
print("lw base phys1:", um["UniqueAddedPhysicalDamage1"] and um["UniqueAddedPhysicalDamage1"][1])
for _, raw in ipairs(data.uniques.generated) do if raw:match("^Loreweave") then print(raw:sub(1, 400)) end end
print("extra points", build.calcsTab.mainOutput.ExtraPoints, spec:CountAllocNodes())
