local B = dofile(arg[1] .. "/blib.lua"); B.init()
B.new(90)
local TV = build.spec.treeVersion
local function run(gems, magus)
	local g = {}
	for _, n in ipairs(gems) do g[#g + 1] = string.format('<Gem nameSpec="%s" level="20" quality="0" enabled="true" count="1"/>', n) end
	local x = string.format([[<?xml version="1.0" encoding="UTF-8"?><PathOfBuilding2><Build level="90" className="Witch" ascendClassName="Infernalist" mainSocketGroup="1" targetVersion="0_1"></Build><Skills activeSkillSet="1"><SkillSet id="1"><Skill enabled="true" includeInFullDPS="true" mainActiveSkill="1" mainActiveSkillCalcs="1">%s</Skill></SkillSet></Skills><Tree activeSpec="1"><Spec treeVersion="%s" classId="3" ascendClassId="1" nodes=""/></Tree><Items activeItemSet="1"><ItemSet id="1"/></Items><Config activeConfigSet="1"><ConfigSet id="1"><Input name="enemyIsBoss" string="Pinnacle"/></ConfigSet></Config></PathOfBuilding2>]], table.concat(g), TV)
	loadBuildFromXML(x, "m")
	local gr = build.skillsTab.socketGroupList[1]
	for i, sk in ipairs(gr.displaySkillList) do local id = sk.activeEffect.grantedEffect.id
		if (magus and id == "DemonMagusPlayer") or (not magus and sk.activeEffect.grantedEffect.name == "Fireball") then gr.mainActiveSkill = i; gr.mainActiveSkillCalcs = i end end
	build.configTab.input.enemyIsBoss = "Pinnacle"; build.configTab:BuildModList(); build.buildFlag = true; runCallback("OnFrame")
	local env = build.calcsTab.mainEnv
	local act = magus and env.minion or env.player
	local o = act.output
	local er = env.enemyDB:Sum("BASE", nil, "FireResist")
	return o.AverageHit or o.AverageDamage, o.FireEffMult, er
end
local a1, e1, r = run({ "Fireball" }, false); local a2, e2 = run({ "Fireball", "Fire Penetration II" }, false)
local b1, f1 = run({ "Demon Magus", "Fireball" }, true); local b2, f2 = run({ "Demon Magus", "Fireball", "Fire Penetration II" }, true)
print(string.format("enemy fire res %s | player Fireball %.1f -> %.1f (x%.3f) effMult %s->%s | Magus Fireball %.1f -> %.1f (x%.3f) effMult %s->%s", tostring(r), a1, a2, a2 / a1, tostring(e1), tostring(e2), b1, b2, b2 / b1, tostring(f1), tostring(f2)))
