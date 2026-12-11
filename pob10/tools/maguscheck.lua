io.stdout:setvbuf("no")
package.path = arg[1] .. "/?.lua;" .. package.path
local B = require("blib")
local realPrint = print
B.init()
local gems = ""
for i = 2, #arg do gems = gems .. '<Gem nameSpec="' .. arg[i] .. '" level="20" quality="0" enabled="true"/>' end
local xml = [[<?xml version="1.0" encoding="UTF-8"?>
<PathOfBuilding2><Build level="90" targetVersion="0_1" className="Witch" ascendClassName="Infernalist" mainSocketGroup="1" viewMode="CALCS"></Build>
<Skills activeSkillSet="1"><SkillSet id="1"><Skill enabled="true" mainActiveSkill="1">]] .. gems .. [[</Skill></SkillSet></Skills>
<Tree activeSpec="1"><Spec treeVersion="1_0" classId="0" ascendClassId="0" nodes=""/></Tree><Items activeItemSet="1"><ItemSet id="1"/></Items><Config/></PathOfBuilding2>]]
loadBuildFromXML(xml, "t"); B.calc()
local env = build.calcsTab.mainEnv
for i, s in ipairs(env.player.activeSkillList) do
	realPrint("SKILL", i, s.activeEffect.grantedEffect.name, "magusType=" .. tostring(s.skillTypes[SkillType.SupportedByDemonMagus]), "minion=" .. tostring(s.minion and s.minion.type), "supports=" .. #s.supportList)
	if s.minion then for j, ms in ipairs(s.minion.activeSkillList or {}) do realPrint("  MINIONSKILL", j, ms.activeEffect.grantedEffect.name, "lvl", ms.activeEffect.level) end end
end
local o = B.o()
realPrint("OUT main", env.player.mainSkill.activeEffect.grantedEffect.name, "TotalDPS", o.TotalDPS, "Minion", o.Minion and o.Minion.TotalDPS, "MinionAvg", o.Minion and o.Minion.AverageDamage, "MinionSpeed", o.Minion and o.Minion.Speed, "Combined", o.CombinedDPS)
