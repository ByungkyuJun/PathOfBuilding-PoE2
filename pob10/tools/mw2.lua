local dir, xmlp = arg[1], arg[2]
local B = dofile(dir .. "/blib.lua"); B.init()
local f = io.open(xmlp, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, "mw"); B.calc()
local gi, grp
for i, g in ipairs(build.skillsTab.socketGroupList) do if g.enabled and g.gemList[1] and g.gemList[1].nameSpec == "Manifest Weapon" and #g.gemList > 1 then gi, grp = i, g end end
build.mainSocketGroup = gi
local function show(tag)
	B.calc()
	local env = build.calcsTab.mainEnv
	env.player.mainSkill.activeEffect.srcInstance.skillMinionSkill = 1; B.calc(); env = build.calcsTab.mainEnv
	local mo = env.minion.output
	print(string.format("%-34s DPS=%.0f  phys=%.0f-%.0f fire=%.0f-%.0f cold=%.0f-%.0f light=%.0f-%.0f chaos=%.0f-%.0f  playerStr=%d", tag, mo.TotalDPS or 0,
		mo.PhysicalMin or 0, mo.PhysicalMax or 0, mo.FireMin or 0, mo.FireMax or 0, mo.ColdMin or 0, mo.ColdMax or 0, mo.LightningMin or 0, mo.LightningMax or 0, mo.ChaosMin or 0, mo.ChaosMax or 0, B.o().Str or 0))
end
show("baseline")
for _, name in ipairs({ "Muster", "Hulking Minions", "Embitter", "Elemental Armament II", "Xoph's Pyre" }) do
	for _, g in ipairs(grp.gemList) do if g.nameSpec == name then g.enabled = false end end
	show("without " .. name)
	for _, g in ipairs(grp.gemList) do if g.nameSpec == name then g.enabled = true end end
end
-- disable other minion groups (Muster types)
local off = {}
for i, g in ipairs(build.skillsTab.socketGroupList) do local n = g.gemList[1] and g.gemList[1].nameSpec or "" if g.enabled and (n:match("^Skeletal") or n:match("^Spectre")) then g.enabled = false; off[#off+1] = g end end
show("without " .. #off .. " other minion groups")
for _, g in ipairs(off) do g.enabled = true end
-- strength check: take off amulet
local sl = build.itemsTab.slots["Amulet"]; local old = sl.selItemId; sl:SetSelItemId(0); build.itemsTab:PopulateSlots()
show("without amulet (Astramentis)")
sl:SetSelItemId(old); build.itemsTab:PopulateSlots()
show("baseline again")
