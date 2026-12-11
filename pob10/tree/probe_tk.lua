local dir, xmlPath = arg[1], arg[2]
local B = dofile(dir .. "/blib.lua"); B.init()
local f = io.open(xmlPath, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, "x"); B.calc()
for id, n in pairs(build.spec.nodes) do
  if n.dn == "Trusted Kinship" or n.dn == "Easy Going" then
    for i, line in ipairs(n.sd or {}) do local m = n.mods and n.mods[i]; print(n.dn, i, line, m and m.list and #m.list, m and tostring(m.extra)) end
  end
end
