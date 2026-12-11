local B = dofile(arg[1] .. "/blib.lua"); B.init()
local f = io.open(arg[2]); local x = f:read("*a"); f:close()
loadBuildFromXML(x, "b"); build.configTab.input.enemyIsBoss = "Pinnacle"; build.configTab:BuildModList(); build.buildFlag = true; runCallback("OnFrame")
local o = build.calcsTab.mainOutput
for _, k in ipairs({ "TotalDPS", "CombinedDPS", "FullDPS", "AverageHit", "AverageDamage", "Speed", "Cooldown", "HitTime", "Time", "DpsMultiplier", "SkillDPSMultiplier", "TotalDot", "WithDotDPS", "BleedDPS", "IgniteDPS", "PoisonDPS", "CullMultiplier", "ReservationDpsMultiplier", "ImpaleDPS", "MirageDPS", "TotemDPS" }) do print(k, o[k]) end
