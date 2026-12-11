local B = dofile(arg[1] .. "/blib.lua"); B.init()
local C = dofile("C:/workspace/PoB10-work/cand/core.lua")
B.new(90)
local tv = build.spec.treeVersion
for _, nm in ipairs({ "Bow Shot", "Boneshatter" }) do
  local raw = nm == "Bow Shot" and "Rarity: NORMAL\nDualstring Bow" or "Rarity: NORMAL\nMarauding Mace"
  local x = C.xml{ className="Witch", ascName="Infernalist", classId=1, ascId=1, treeVersion=tv, groups={ {gems={{name=nm}}, fullDPS=true} }, items={ {slot="Weapon 1", raw=raw} }, config={enemyIsBoss="Pinnacle"} }
  loadBuildFromXML(x, "t"); B.calc()
  local w = build.itemsTab.slots["Weapon 1"]
  print(nm, "metric", C.metric(), "weapon sel", w.selItemId, w.selItemId and build.itemsTab.items[w.selItemId] and build.itemsTab.items[w.selItemId].name)
  local sk = build.calcsTab.mainEnv.player.mainSkill; print(" main", sk and sk.activeEffect.grantedEffect.name, "disabled", sk and sk.disableReason)
end
local n=0 for name, b in pairs(data.itemBases) do if b.type == "Bow" then n=n+1 if n<4 then print("bow base", name, b.name, b.hidden, b.flags and b.flags.unique) end end end
