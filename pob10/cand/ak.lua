local B = dofile(arg[1] .. "/blib.lua"); B.init()
for i = 2, #arg do local f = io.open(arg[i]); local x = f:read("*a"); f:close()
loadBuildFromXML(x, "b"); build.buildFlag = true; runCallback("OnFrame")
local o = build.calcsTab.mainOutput; local ks = {}
for k, v in pairs(o) do if (k:match("Area") or k:match("Radius")) and type(v) ~= "table" then ks[#ks + 1] = k .. "=" .. tostring(v) end end
table.sort(ks); print(arg[i]:match("[^/]+$"), table.concat(ks, " ")) end
