local B = dofile(arg[1] .. "/blib.lua"); B.init()
local C = dofile("C:/workspace/PoB10-work/cand/core.lua")
B.new(90)
local tv = build.spec.treeVersion or latestTreeVersion
print("treeVersion", tv, latestTreeVersion)
local x = C.xml{ className="Witch", ascName="Infernalist", classId=1, ascId=1, treeVersion=tv, groups={ {gems={{name="Fireball"}}, fullDPS=true} } }
local t0 = os.clock()
loadBuildFromXML(x, "t"); build.configTab.input.enemyIsBoss = "Pinnacle"; B.calc()
print("load+calc", os.clock()-t0, C.metric(), build.spec.curClassName, build.spec.curAscendClassName)
local g = build.skillsTab.socketGroupList[1]
for i, gm in ipairs(g.gemList) do print("gem", i, gm.nameSpec, gm.level, gm.gemData and gm.gemData.name) end
t0 = os.clock()
for i = 1, 20 do build.buildFlag = true; runCallback("OnFrame") end
print("20 recalc", os.clock() - t0, C.metric())
local o = B.o(); print("spirit", o.Spirit, o.SpiritUnreserved, "life", o.Life, "str/dex/int", o.Str, o.Dex, o.Int)
