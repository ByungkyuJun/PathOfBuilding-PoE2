-- houndcheck.lua <toolsDir> <minionSkillIndex> [support gem names...]
io.stdout:setvbuf("no")
package.path = arg[1] .. "/?.lua;" .. package.path
local B = require("blib")
local realPrint = print
B.init()
local idx = tonumber(arg[2]) or 1
local gems = '<Gem nameSpec="Summon Infernal Hound" skillId="SummonInfernalHoundPlayer" level="20" quality="0" enabled="true" skillMinionSkill="' .. idx .. '" skillMinionSkillCalcs="' .. idx .. '"/>'
for i = 3, #arg do gems = gems .. '<Gem nameSpec="' .. arg[i] .. '" level="20" quality="0" enabled="true"/>' end
local xml = [[<?xml version="1.0" encoding="UTF-8"?>
<PathOfBuilding2><Build level="90" targetVersion="0_1" className="Witch" ascendClassName="Infernalist" mainSocketGroup="1" viewMode="CALCS"></Build>
<Skills activeSkillSet="1"><SkillSet id="1"><Skill enabled="true" includeInFullDPS="true" mainActiveSkill="1">]] .. gems .. [[</Skill></SkillSet></Skills>
<Tree activeSpec="1"><Spec treeVersion="1_0" classId="0" ascendClassId="0" nodes=""/></Tree><Items activeItemSet="1"><ItemSet id="1"/></Items><Config/></PathOfBuilding2>]]
loadBuildFromXML(xml, "t"); B.calc()
local env = build.calcsTab.mainEnv
for i, s in ipairs(env.player.activeSkillList) do
	realPrint("SKILL", i, s.activeEffect.grantedEffect.name, "minion=" .. tostring(s.minion and s.minion.type))
	if s.minion then for j, ms in ipairs(s.minion.activeSkillList or {}) do realPrint("  MINIONSKILL", j, ms.activeEffect.grantedEffect.id, "lvl", ms.activeEffect.level) end end
end
local o = B.o()
local m = o.Minion or {}
realPrint("MAIN", env.minion and env.minion.mainSkill and env.minion.mainSkill.activeEffect.grantedEffect.id)
for _, k in ipairs({ "Life", "TotalDPS", "AverageDamage", "AverageHit", "Speed", "IgniteDPS", "IgniteDamage", "IgniteDuration", "TotalDot", "CombinedDPS", "CritChance", "AreaOfEffectRadius" }) do realPrint("MINION", k, m[k]) end
realPrint("PLAYER FullDPS", o.FullDPS, "CombinedDPS", o.CombinedDPS)
if o.SkillDPS then for _, r in ipairs(o.SkillDPS) do realPrint("FULLROW", r.name, r.dps, r.count, r.trigger) end end
