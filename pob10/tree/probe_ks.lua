local dir, xmlPath, tag = arg[1], arg[2], arg[3]
local B = dofile(dir .. "/blib.lua"); B.init()
local f = io.open(xmlPath, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, "x"); B.calc()
for id, n in pairs(build.spec.allocNodes) do
  if n.type == "Keystone" and not n.ascendancyName then
    local un = false
    for i, line in ipairs(n.sd or {}) do local m = n.mods and n.mods[i]; if not m or not m.list or m.extra then un = true end end
    print("KS", tag, n.dn, un and "UNPARSED" or "ok")
  end
end
