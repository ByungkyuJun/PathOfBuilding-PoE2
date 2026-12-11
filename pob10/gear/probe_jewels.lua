-- probe_jewels.lua <toolsdir> <result.xml>: player vs minion DPS, and jewels in the item list (equipped or not)
local toolsDir, xmlPath = arg[1], arg[2]
local B = dofile(toolsDir .. "/blib.lua"); B.init()
local f = io.open(xmlPath, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, "p")
B.calc()
local o = build.calcsTab.mainOutput
local env = build.calcsTab.mainEnv
local mo = env.minion and env.minion.output
print(string.format("MAIN %s  player CombinedDPS %.0f  minion CombinedDPS %s  FullDPS %s",
	env.player.mainSkill and env.player.mainSkill.activeEffect.grantedEffect.name or "?", o.CombinedDPS or 0,
	mo and string.format("%.0f", mo.CombinedDPS or 0) or "-", tostring(o.FullDPS)))
local equipped = {}
for _, slot in pairs(build.itemsTab.slots) do if slot.selItemId and slot.selItemId ~= 0 then equipped[slot.selItemId] = slot.slotName end end
for _, slot in pairs(build.itemsTab.sockets) do if slot.selItemId and slot.selItemId ~= 0 then equipped[slot.selItemId] = slot.slotName end end
local ids = {}
for id, it in pairs(build.itemsTab.items) do if it.base and it.base.type == "Jewel" then ids[#ids + 1] = id end end
table.sort(ids)
for _, id in ipairs(ids) do
	local it = build.itemsTab.items[id]
	local mods = {}
	for _, l in ipairs(it.explicitModLines or {}) do mods[#mods + 1] = l.line end
	print(string.format("JEWEL #%d %s [%s] %s  slot=%s  | %s", id, it.rarity, it.baseName, it.title or it.name, equipped[id] or "none", table.concat(mods, " / ")))
end
local n = 0
for id in pairs(build.spec.allocNodes) do if build.itemsTab.sockets[id] then n = n + 1 end end
print("allocated jewel sockets in saved tree:", n)
