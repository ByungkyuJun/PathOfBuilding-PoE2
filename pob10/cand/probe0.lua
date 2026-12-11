local B = dofile(arg[1] .. "/blib.lua"); B.init()
local C = dofile("C:/workspace/PoB10-work/cand/core.lua")
print("SHIM Hit->Damage", C.shimHit()); B.new(90)
local tv = build.spec.treeVersion
for _, nm in ipairs({"Incinerate","Galvanic Field","Frostflame Nova","Crackling Palm","Gelid Palm","Elemental Expression","Volatile Dead","Frozen Locus","Wither"}) do
  local x = C.xml{ className="Witch", ascName="Infernalist", classId=1, ascId=1, treeVersion=tv, level=90, groups={ {gems={{name=nm, level=20}}, fullDPS=true} }, items={}, config={enemyIsBoss="Pinnacle"} }
  loadBuildFromXML(x, "t"); B.calc()
  local g = build.skillsTab.socketGroupList[1]
  local gem = g.gemList[1]
  local ms = build.calcsTab.mainEnv.player.mainSkill
  local o = build.calcsTab.mainOutput
  print(nm, "gemData", gem.gemData and gem.gemData.name, "nDisp", #(g.displaySkillList or {}), "ms", ms and ms.activeEffect.grantedEffect.id, "dps", C.metric(), "avg", o.AverageHit, "speed", o.Speed, "castTime", ms and ms.activeEffect.grantedEffect.castTime, "lvlreq", gem.gemData and gem.gemData.grantedEffect.levels[20] and gem.gemData.grantedEffect.levels[20].levelRequirement, "disable", ms and tostring(ms.disableReason), "manaCost", o.ManaCost, "mana", o.Mana)
end
