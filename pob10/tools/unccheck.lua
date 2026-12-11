-- unccheck.lua <toolsDir> <class> <ascend> <weaponBase|-> <stageCount|-> <statSetIndex|-> gem1 [gem2...]   (first gem = main)
io.stdout:setvbuf("no")
package.path = arg[1] .. "/?.lua;" .. package.path
local B = require("blib")
local realPrint = print
B.init()
local class, asc, weapon, stages, setIdx = arg[2], arg[3], arg[4], arg[5], arg[6]
local groups = ""
for i = 7, #arg do
	local extra = ""
	if i == 7 and stages ~= "-" then extra = extra .. ' skillStageCount="' .. stages .. '" skillStageCountCalcs="' .. stages .. '"' end
	local inner = ""
	if i == 7 and setIdx ~= "-" then local id, n = setIdx:match("^(.-):(%d+)$"); inner = '<StatSetIndex grantedEffect="' .. id .. '" index="' .. n .. '"/><StatSetCalcsIndex grantedEffect="' .. id .. '" index="' .. n .. '"/>' end
	groups = groups .. '<Skill enabled="true" includeInFullDPS="true" mainActiveSkill="1"><Gem nameSpec="' .. arg[i] .. '" level="20" quality="0" enabled="true"' .. extra .. '>' .. inner .. '</Gem></Skill>'
end
local items, slot = "", ""
if weapon ~= "-" then
	items = '<Item id="1">Rarity: NORMAL\n' .. weapon .. '\n' .. weapon .. '\n</Item>'
	slot = '<Slot name="Weapon 1" itemId="1"/>'
end
local xml = [[<?xml version="1.0" encoding="UTF-8"?>
<PathOfBuilding2><Build level="90" targetVersion="0_1" className="]] .. class .. [[" ascendClassName="]] .. asc .. [[" mainSocketGroup="1" viewMode="CALCS"></Build>
<Skills activeSkillSet="1"><SkillSet id="1">]] .. groups .. [[</SkillSet></Skills>
<Tree activeSpec="1"><Spec treeVersion="1_0" classId="0" ascendClassId="0" nodes=""/></Tree><Items activeItemSet="1">]] .. items .. [[<ItemSet id="1">]] .. slot .. [[</ItemSet></Items><Config/></PathOfBuilding2>]]
loadBuildFromXML(xml, "t"); B.calc()
local env = build.calcsTab.mainEnv
local o = B.o()
local ms = env.player.mainSkill
realPrint("MAIN", ms.activeEffect.grantedEffect.id, "statSet", ms.activeEffect.statSet and ms.activeEffect.statSet.label, "info", tostring(ms.infoMessage), tostring(ms.infoMessage2))
for _, k in ipairs({ "AverageDamage", "AverageHit", "Speed", "HitTime", "ChannelTime", "TotalDPS", "TotalDot", "DecayDPS", "PoisonDPS", "CombinedDPS", "SkillTriggerRate", "Cooldown", "FullDPS" }) do realPrint("OUT", k, o[k]) end
realPrint("STAGE", ms.skillModList:Sum("BASE", ms.skillCfg, "Multiplier:WorldcutterMaxStages"), ms.skillModList:Sum("BASE", ms.skillCfg, "Multiplier:WorldcutterStage"), ms.skillModList:Sum("BASE", ms.skillCfg, "Multiplier:WorldcutterStageAfterFirst"))
