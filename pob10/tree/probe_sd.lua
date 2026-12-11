local dir, xmlPath, outDir, TAG = arg[1], arg[2], arg[3], arg[4]
local PAT = arg[9] or "Spirit"
local B = dofile(dir .. "/blib.lua"); B.init()
local f = io.open(xmlPath, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, TAG); B.calc()
print("ORIG", B.o().Spirit, B.o().SpiritUnreserved, "mainGroup", build.mainSocketGroup)
for id, n in pairs(build.spec.allocNodes) do
	for _, l in ipairs(n.sd or {}) do if l:find(PAT) then print("ALLOC", n.dn, n.type, tostring(n.ascendancyName), l) end end
end
local db = build.calcsTab.mainEnv.player.modDB
for _, t in ipairs({ "BASE", "INC", "MORE" }) do
	for _, v in ipairs(db:Tabulate(t, nil, "Spirit")) do print("SPIRITMOD", t, v.value, v.mod.source, tostring(v.mod[1] and (v.mod[1].type .. ":" .. tostring(v.mod[1].stat or v.mod[1].var)))) end
end
