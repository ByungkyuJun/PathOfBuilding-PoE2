io.stdout:setvbuf("no")
package.path = arg[1] .. "/?.lua;" .. package.path
local B = require("blib"); B.init()
local skill, withShield = arg[2], arg[3] == "1"
local shield = withShield and '<Item id="2">Rarity: Rare\nTest Shield\n' .. arg[4] .. '\n</Item>' or ""
local slot = withShield and '<Slot name="Weapon 2" itemId="2"/>' or ""
local xml = [[<?xml version="1.0" encoding="UTF-8"?>
<PathOfBuilding2><Build level="90" targetVersion="0_1" className="Warrior" ascendClassName="Titan" mainSocketGroup="1" viewMode="CALCS"></Build>
<Skills activeSkillSet="1"><SkillSet id="1"><Skill enabled="true" mainActiveSkill="1"><Gem nameSpec="]] .. skill .. [[" level="20" quality="0" enabled="true"/></Skill></SkillSet></Skills>
<Tree activeSpec="1"><Spec treeVersion="1_0" classId="0" ascendClassId="0" nodes=""/></Tree>
<Items activeItemSet="1"><Item id="1">Rarity: Rare
Test Mace
]] .. arg[5] .. [[

Adds 40 to 70 Physical Damage
</Item>]] .. shield .. [[<ItemSet id="1"><Slot name="Weapon 1" itemId="1"/>]] .. slot .. [[</ItemSet></Items><Config/></PathOfBuilding2>]]
loadBuildFromXML(xml, "t"); B.calc()
local as = build.calcsTab.mainEnv.player.mainSkill
local w2 = build.itemsTab.items[2]
local fl = as and as.skillFlags or {}
print("SHIELD", skill, "shield=" .. tostring(withShield), "w2type=" .. tostring(w2 and w2.type), "main=" .. tostring(as and as.activeEffect and as.activeEffect.grantedEffect.name), "disabled=" .. tostring(fl.disable), "reason=" .. tostring(as and as.disableReason), "avg=" .. tostring(B.o().AverageDamage and math.floor(B.o().AverageDamage)), "dps=" .. tostring(B.o().TotalDPS and math.floor(B.o().TotalDPS)))
