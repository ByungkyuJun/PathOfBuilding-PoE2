local dir, xmlPath = arg[1], arg[2]
local B = dofile(dir .. "/blib.lua"); B.init()
local f = io.open(xmlPath, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, "verify")
B.calc()
local o = B.o()
print(string.format("RELOADED avg %.0f spd %.3f hitDPS %.0f str %s faces-cfg %s", o.AverageDamage or 0, o.Speed or 0, o.TotalDPS or 0, tostring(o.Str), tostring(build.configTab.input.configBossFaceBroken)))
local g = build.skillsTab.socketGroupList[1]; local names = {}
for _, gi in ipairs(g.gemList) do names[#names + 1] = gi.nameSpec end
print("gems: " .. table.concat(names, ", "))
