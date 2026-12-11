local B = dofile(arg[1] .. "/blib.lua"); B.init()
local C = dofile("C:/workspace/PoB10-work/cand/core.lua")
B.new(90)
local tv = build.spec.treeVersion
local function show(tag)
  local g = build.skillsTab.socketGroupList[1]
  for i, sk in ipairs(g.displaySkillList or {}) do
    g.mainActiveSkill = i; g.mainActiveSkillCalcs = i; build.buildFlag = true; runCallback("OnFrame")
    local ms = build.calcsTab.mainEnv.player.mainSkill
    local fl = {}; for k, v in pairs(ms.skillFlags or {}) do if v then fl[#fl+1] = k end end; table.sort(fl)
    local o = build.calcsTab.mainOutput
    local ef = {}; for _, e in ipairs(ms.effectList or {}) do ef[#ef+1] = e.grantedEffect.id .. (e.srcInstance and e.srcInstance.gemData and ("<" .. e.srcInstance.gemData.name .. ">") or "") end
    print(" effects", table.concat(ef, ","), "flagsN", ms.skillFlags and (function() local n=0 for k in pairs(ms.skillFlags) do n=n+1 end return n end)())
    print(tag, i, ms.activeEffect.grantedEffect.name, "dps", C.metric(), "flags", table.concat(fl, ","), "trig", tostring(ms.triggeredBy and ms.triggeredBy.grantedEffect and ms.triggeredBy.grantedEffect.name), "rate", tostring(o.TriggerRate or o.SkillTriggerRate), "src", tostring(ms.skillData and ms.skillData.triggerSource))
  end
end
for _, combo in ipairs({ {"Cast on Critical", "Comet", nil}, {"Spellslinger", "Spark", nil}, {"Mortar Cannon", "Explosive Grenade", "Crossbow"}, {"Spell Totem", "Fireball", nil}, {"Cast on Elemental Ailment", "Arc", nil} }) do
  local items = {}
  if combo[3] then items[1] = { slot = "Weapon 1", raw = "Rarity: NORMAL\nTwin Crossbow" } end
  local x = C.xml{ className="Witch", ascName="Infernalist", classId=1, ascId=1, treeVersion=tv, groups={ {gems={{name=combo[1]},{name=combo[2]}}, fullDPS=true} }, items=items, config={enemyIsBoss="Pinnacle"} }
  loadBuildFromXML(x, "t"); B.calc()
  show(combo[1])
end
