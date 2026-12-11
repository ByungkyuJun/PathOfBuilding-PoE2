-- probe a named node on the target tree after emptying it: path distance, parse state, solo gain
local dir, xmlPath, outDir, TAG = arg[1], arg[2], arg[3], arg[4]
local TARGET = arg[8] or "0_5"
local NAMES = {}
for i = 9, #arg do NAMES[arg[i]] = true end
local B = dofile(dir .. "/blib.lua"); B.init()
local f = io.open(xmlPath, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, TAG)
build.configTab.input.enemyIsBoss = "Pinnacle"
B.calc()
local spec0 = build.spec
for id, n in pairs(spec0.allocNodes) do
	if NAMES[n.dn or n.name] then print("ORIGALLOC", n.dn, n.type, "mode", n.allocMode) end
end
if not os.getenv("NOEMPTY") then build.treeTab:ConvertToVersion(TARGET, true, false) end
local spec = build.spec
for id, node in pairs(spec.allocNodes) do
	if not os.getenv("NOEMPTY") and not node.ascendancyName and node.type ~= "ClassStart" and node.type ~= "AscendClassStart" then node.alloc = false; spec.allocNodes[id] = nil end
end
if not os.getenv("NOEMPTY") then wipeTable(spec.hashOverrides); wipeTable(spec.jewels) end
spec:BuildAllDependsAndPaths()
B.calc()
local useFull = (B.o().FullDPS or 0) > 0
local base = useFull and B.o().FullDPS or B.o().CombinedDPS
local calcFunc = build.calcsTab:GetMiscCalculator()
for id, n in pairs(spec.nodes) do
	if NAMES[n.dn or n.name] then
		local un = {}
		for i, line in ipairs(n.sd or {}) do
			local m = n.mods and n.mods[i]
			un[#un + 1] = string.format("[%s|list %s extra %s]", line, tostring(m and m.list and #m.list), tostring(m and m.extra))
		end
		local add = {}
		for _, pn in ipairs(n.path or {}) do add[pn] = true end
		local o = calcFunc({ addNodes = add }, useFull, nil, false)
		local addOnly = calcFunc({ addNodes = { [n] = true } }, useFull, nil, false)
		print(string.format("NODE\t%s\t%s\tpathDist %s\tgain path %.1f%% / node-only %.1f%%", n.dn, n.type, tostring(n.pathDist), ((useFull and o.FullDPS or o.CombinedDPS) / base - 1) * 100, ((useFull and addOnly.FullDPS or addOnly.CombinedDPS) / base - 1) * 100))
		print("  SD", table.concat(un, " "))
	end
end
