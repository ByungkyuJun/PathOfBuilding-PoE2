local B = dofile(arg[1] .. "/blib.lua"); B.init()
for i = 2, #arg do local f = io.open(arg[i]); local x = f:read("*a"); f:close()
loadBuildFromXML(x, "b"); build.configTab.input.enemyIsBoss = "Pinnacle"; build.configTab:BuildModList(); build.buildFlag = true; runCallback("OnFrame")
local env = build.calcsTab.mainEnv; local o = build.calcsTab.mainOutput; local ms = env.player.mainSkill; local ge = ms.activeEffect.grantedEffect
local mo = env.minion and env.minion.output
print("==", arg[i]:match("[^/]+$"), ge.name, "FullDPS", o.FullDPS, "Total", o.TotalDPS, "Dot", o.TotalDot, "Speed", o.Speed, "Avg", o.AverageDamage, "Trap", o.TrapThrowingSpeed, "TrapCD", o.TrapCooldown, "minion", mo and mo.CombinedDPS, mo and mo.Speed, mo and mo.AverageDamage, "limit", o.ActiveMinionLimit)
local um = {}
for si, ss in ipairs(ge.statSets or {}) do for _, s in ipairs(ss.stats or {}) do
  if not ((ss.statMap and ss.statMap[s]) or (ge.statMap and ge.statMap[s]) or data.skillStatMap[s]) then um[#um + 1] = si .. ":" .. s end end end
print("unmapped", table.concat(um, ", "))
if env.minion then local mg = env.minion.mainSkill.activeEffect.grantedEffect; print("minion skill", mg.name) end
end
