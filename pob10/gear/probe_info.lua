local dir = arg[1]
local B = dofile(dir .. "/blib.lua"); B.init()
for i = 2, #arg do
  local f = io.open(arg[i], "rb"); local xml = f:read("*a"); f:close()
  local ok, err = pcall(function()
  loadBuildFromXML(xml, "x"); build.configTab.input.enemyIsBoss = "Pinnacle"; B.calc()
  local o = B.o()
  local sk = build.calcsTab.mainEnv.player.mainSkill
  local w1 = build.itemsTab.items[build.itemsTab.slots["Weapon 1"].selItemId or 0]
  local w2 = build.itemsTab.items[build.itemsTab.slots["Weapon 2"].selItemId or 0]
  local mo = build.calcsTab.mainEnv.minion and build.calcsTab.mainEnv.minion.output
  print(string.format("%s\t%s/%s\tlv%d\t%s\tW1=%s\tW2=%s\tfull %.0f comb %.0f minion %.0f\tlife %d es %d ehp %.0f", arg[i]:match("([^/]+)%.xml$"), tostring(build.spec.curClassName), tostring(build.spec.curAscendClassName), build.characterLevel, sk and sk.activeEffect.grantedEffect.name or "?", w1 and w1.base.type or "-", w2 and w2.base.type or "-", o.FullDPS or 0, o.CombinedDPS or 0, mo and mo.CombinedDPS or 0, o.Life or 0, o.EnergyShield or 0, o.TotalEHP or 0))
  end)
  if not ok then print(arg[i], "ERR", err) end
end
