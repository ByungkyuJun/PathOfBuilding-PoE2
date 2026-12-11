local B = dofile(arg[1] .. "/blib.lua"); B.init()
B.new(90)
local TV = build.spec.treeVersion
local function run(gems)
	local g = {}
	for _, n in ipairs(gems) do g[#g + 1] = string.format('<Gem nameSpec="%s" level="20" quality="0" enabled="true" count="1"/>', n) end
	local x = string.format([[<?xml version="1.0" encoding="UTF-8"?><PathOfBuilding2><Build level="90" className="Witch" ascendClassName="Infernalist" mainSocketGroup="1" targetVersion="0_1"></Build><Skills activeSkillSet="1"><SkillSet id="1"><Skill enabled="true" includeInFullDPS="true" mainActiveSkill="1" mainActiveSkillCalcs="1">%s</Skill></SkillSet></Skills><Tree activeSpec="1"><Spec treeVersion="%s" classId="3" ascendClassId="1" nodes=""/></Tree><Items activeItemSet="1"><ItemSet id="1"/></Items><Config activeConfigSet="1"><ConfigSet id="1"><Input name="enemyIsBoss" string="Pinnacle"/></ConfigSet></Config></PathOfBuilding2>]], table.concat(g), TV)
	loadBuildFromXML(x, "m")
	local gr = build.skillsTab.socketGroupList[1]
	for i, sk in ipairs(gr.displaySkillList) do if sk.activeEffect.grantedEffect.id == "DemonMagusPlayer" then gr.mainActiveSkill = i; gr.mainActiveSkillCalcs = i end end
	build.buildFlag = true; runCallback("OnFrame")
	local mn = build.calcsTab.mainEnv.minion
	local mo = mn and mn.output or {}
	local effs = {}
	for _, e in ipairs(mn and mn.mainSkill and mn.mainSkill.effectList or {}) do effs[#effs + 1] = e.grantedEffect.name or e.grantedEffect.id end
	print(table.concat(gems, "+"), "minionDPS", mo.CombinedDPS, "avg", mo.AverageHit, "skill", mn and mn.mainSkill and mn.mainSkill.activeEffect.grantedEffect.name, "effects", table.concat(effs, ","))
end
print("class check", build.spec.curClassName)
run({ "Demon Magus", "Fireball" })
run({ "Demon Magus", "Fireball", "Fire Penetration II" })
run({ "Demon Magus", "Fireball", "Controlled Destruction" })
run({ "Demon Magus", "Arc" })
run({ "Demon Magus", "Arc", "Elemental Penetration" })
run({ "Demon Magus", "Arc", "Minion Instability" })
