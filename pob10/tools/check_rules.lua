-- Headless check of the 1.0 common-rule changes. Run from <worktree>/src with luajit.
package.path = "../runtime/lua/?.lua;../runtime/lua/?/init.lua;" .. package.path
package.cpath = "../runtime/?.dll;" .. package.cpath
dofile("HeadlessWrapper.lua")

local failed = 0
local function check(name, ok, detail)
	if not ok then failed = failed + 1 end
	print((ok and "[ok]   " or "[FAIL] ") .. name .. (detail and ("  -> " .. tostring(detail)) or ""))
end

local function recalc()
	build.configTab:BuildModList()
	runCallback("OnFrame")
	build.buildFlag = true
	runCallback("OnFrame")
	return build.calcsTab.mainOutput, build.calcsTab.mainEnv
end

newBuild()
check("poison base duration", data.misc.PoisonDurationBase == 3, data.misc.PoisonDurationBase)
check("impale maximum stacks constant", data.gameConstants["ImpaleMaximumStacks"] == 20, data.gameConstants["ImpaleMaximumStacks"])
check("companion revive time", data.misc.CompanionRevivalTimeBase == 15 and data.misc.MinionRevivalTimeBase == 7.5,
	tostring(data.misc.CompanionRevivalTimeBase) .. " / " .. tostring(data.misc.MinionRevivalTimeBase))

-- Charm limit: 5 extra charm slots asked for; the cap decides
build.configTab.input.customMods = "+9 Charm Slots"
local output, env = recalc()
local limit = math.min(env.modDB:Sum("BASE", nil, "CharmLimit"), 99)
check("charm slots are capped at 6", output.EmptyCharms == 6, "modSum=" .. tostring(limit) .. " EmptyCharms=" .. tostring(output.EmptyCharms))

-- Critical Weakness: +1% per stack after increases, at most 10
build.configTab.input.customMods = "Inflicts Critical Weakness on Hit\n100% increased Critical Hit Chance"
build.configTab.input.conditionEnemyCriticalWeakness = false
output = recalc()
local before = output.PreEffectiveCritChance
build.configTab.input.conditionEnemyCriticalWeakness = true
build.configTab.input.enemyCriticalWeaknessStacks = 4
output = recalc()
local four = output.PreEffectiveCritChance
build.configTab.input.enemyCriticalWeaknessStacks = 25
output = recalc()
local capped = output.PreEffectiveCritChance
check("critical weakness: 4 stacks add 4 (not scaled by 100% increased)", math.abs((four - before) - 4) < 0.011,
	string.format("before=%.2f four=%.2f", before, four))
check("critical weakness: capped at 10 stacks", math.abs((capped - before) - 10) < 0.011, string.format("before=%.2f capped=%.2f", before, capped))

-- Fully Broken Armour: 25% increased physical damage taken from hits
build.configTab.input.customMods = "Break Armour equal to 10% of Hit Damage dealt"
build.configTab.input.conditionEnemyCriticalWeakness = false
build.configTab.input.conditionEnemyArmourBroken = true
output, env = recalc()
local taken = env.enemyDB:Sum("INC", { flags = ModFlag.Hit }, "PhysicalDamageTaken")
check("fully broken armour: 25% increased physical damage taken", taken == 25, taken)

-- Withered: damage over time taken instead of chaos damage taken
build.configTab.input.conditionEnemyArmourBroken = false
build.configTab.input.customMods = ""
output, env = recalc()
env.modDB:NewMod("WitherEffectStack", "MAX", 5, "check")
print("[info] wither is applied in calcs.perform; checked through the source text below")
local source = io.open("Modules/CalcPerform.lua"):read("*a")
check("withered writes DamageTakenOverTime for the enemy and for the player", select(2, source:gsub('"DamageTakenOverTime", "INC", effect, "Withered"', "")) == 2
	and not source:find('"ChaosDamageTaken", "INC", effect, "Withered"', 1, true))

print(failed == 0 and "[result] ALL OK" or ("[result] FAILED " .. failed))
