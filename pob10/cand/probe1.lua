local B = dofile(arg[1] .. "/blib.lua"); B.init()
local C = dofile("C:/workspace/PoB10-work/cand/core.lua"); C.shimHit()
B.new(90)
local tv = build.spec.treeVersion
for _, nm in ipairs({"Incinerate","Galvanic Field","Frostflame Nova","Crackling Palm","Gelid Palm","Elemental Expression","Volatile Dead","Frozen Locus","Wither","Mana Tempest","Barrage"}) do
  local x = C.xml{ className="Witch", ascName="Infernalist", classId=1, ascId=1, treeVersion=tv, level=90, groups={ {gems={{name=nm, level=20}}, fullDPS=true} }, items={}, config={enemyIsBoss="Pinnacle"} }
  loadBuildFromXML(x, "t"); B.calc()
  local g = build.skillsTab.socketGroupList[1]
  local res = {}
  for i, s in ipairs(g.displaySkillList or {}) do
    g.mainActiveSkill = i; g.mainActiveSkillCalcs = i
    local ge = s.activeEffect.grantedEffect
    for si, ss in ipairs(ge.statSets or {}) do
      local gm = g.gemList[1]; gm.statSet = gm.statSet or {}; gm.statSetCalcs = gm.statSetCalcs or {}
      gm.statSet[ge.id] = si; gm.statSetCalcs[ge.id] = si; build.buildFlag = true; runCallback("OnFrame")
      res[#res+1] = string.format("%d.%s[%d:%s]=%.0f", i, ge.id, si, ss.label or "", C.metric())
    end
  end
  print(nm, table.concat(res, "  "))
end
