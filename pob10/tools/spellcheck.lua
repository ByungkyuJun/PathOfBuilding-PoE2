io.stdout:setvbuf("no")
package.path = arg[1] .. "/?.lua;" .. package.path
local B = require("blib"); B.init()
print("ENUM Damage", SkillType.Damage, "Hit", SkillType.Hit, "name", SkillTypeName and SkillTypeName[SkillType.Hit])
local xml = [[<?xml version="1.0" encoding="UTF-8"?>
<PathOfBuilding2><Build level="90" targetVersion="0_1" className="Sorceress" ascendClassName="Stormweaver" mainSocketGroup="1" viewMode="CALCS"></Build>
<Skills activeSkillSet="1"><SkillSet id="1"><Skill enabled="true" mainActiveSkill="1"><Gem nameSpec="%s" level="20" quality="0" enabled="true"/></Skill></SkillSet></Skills>
<Tree activeSpec="1"><Spec treeVersion="1_0" classId="0" ascendClassId="0" nodes=""/></Tree><Items activeItemSet="1"><ItemSet id="1"/></Items><Config/></PathOfBuilding2>]]
for _, n in ipairs({ arg[2] }) do
	local ok, err = pcall(function() loadBuildFromXML(xml:format(n), n); B.calc() end)
	local o = ok and B.o() or {}
	print("SPELL", n, ok and "" or tostring(err):sub(1, 120), "avg", o.AverageDamage and math.floor(o.AverageDamage), "dps", o.TotalDPS and math.floor(o.TotalDPS))
end
