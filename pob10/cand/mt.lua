local B = dofile(arg[1] .. "/blib.lua"); B.init()
local C = dofile("C:/workspace/PoB10-work/cand/core.lua")
for i = 2, #arg do local f = io.open(arg[i]); local x = f:read("*a"); f:close()
loadBuildFromXML(x, "b"); build.configTab.input.enemyIsBoss = "Pinnacle"; C.recalc()
local d, o = C.metric(); print(arg[i]:match("[^/]+$"), "metric", d, "FullDPS", o.FullDPS, "Combined", o.CombinedDPS) end
