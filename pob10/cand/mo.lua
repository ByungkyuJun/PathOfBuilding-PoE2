local B = dofile(arg[1] .. "/blib.lua"); B.init()
local fh = io.open(arg[2], "rb"); local x = fh:read("*a"); fh:close()
loadBuildFromXML(x, "g"); B.calc()
local mo = build.calcsTab.mainEnv.minion and build.calcsTab.mainEnv.minion.output
local t = {}
for k, v in pairs(mo or {}) do if type(v) == "number" and (k:match("Average") or k:match("Hit") or k:match("Speed") or k:match("DPS") or k:match("Area")) then t[#t + 1] = k .. "=" .. string.format("%.1f", v) end end
table.sort(t); print(table.concat(t, " "))
local o = build.calcsTab.mainOutput
print("player Minion keys:", o.Minion and "yes" or "no", "ActiveMinionLimit", o.ActiveMinionLimit)
