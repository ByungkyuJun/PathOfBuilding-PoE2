-- probe: is the fullDPSOnly fast path equal to the normal misc calculator, and how much faster?
-- luajit probe_fast.lua <toolsdir> <xml> <outdir> <tag> _ _ _ <target>
local dir, xmlPath, outDir, TAG = arg[1], arg[2], arg[3], arg[4]
local TARGET = arg[8] or "0_5"
local B = dofile(dir .. "/blib.lua"); B.init()
local f = io.open(xmlPath, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, TAG)
build.configTab.input.enemyIsBoss = "Pinnacle"
B.calc()
print("FullDPS", B.o().FullDPS)
build.treeTab:ConvertToVersion(TARGET, true, false)
local spec = build.spec
for id, node in pairs(spec.allocNodes) do
	if not node.ascendancyName and node.type ~= "ClassStart" and node.type ~= "AscendClassStart" then node.alloc = false; spec.allocNodes[id] = nil end
end
wipeTable(spec.hashOverrides); wipeTable(spec.jewels)
spec:BuildAllDependsAndPaths()
B.calc()
print("empty FullDPS", B.o().FullDPS)
local calcFunc = build.calcsTab:GetMiscCalculator()
local cands = {}
for id, n in pairs(spec.nodes) do
	if not n.alloc and n.path and n.pathDist and n.pathDist >= 1 and n.pathDist <= 6 and (n.type == "Notable" or n.type == "Normal") and not n.ascendancyName then cands[#cands + 1] = n end
end
table.sort(cands, function(a, b) return a.id < b.id end)
local N = math.min(#cands, 60)
local r1, r2 = {}, {}
local t = os.clock()
for i = 1, N do local add = {} for _, pn in ipairs(cands[i].path) do add[pn] = true end local o = calcFunc({ addNodes = add }, true, nil, true); r1[i] = o.FullDPS end
local tA = os.clock() - t
t = os.clock()
for i = 1, N do local add = {} for _, pn in ipairs(cands[i].path) do add[pn] = true end local o = calcFunc({ addNodes = add }, true, { fullDPSOnly = true }, true); r2[i] = o.FullDPS end
local tB = os.clock() - t
t = os.clock()
for i = 1, N do local add = {} for _, pn in ipairs(cands[i].path) do add[pn] = true end local o = calcFunc({ addNodes = add }, true, nil, false) end
local tC = os.clock() - t
local maxd = 0
for i = 1, N do local d = math.abs((r1[i] or 0) - (r2[i] or 0)) / math.max(r1[i] or 1, 1); if d > maxd then maxd = d end end
print(string.format("N %d normal(skipEHP) %.2fs fullDPSOnly %.2fs withEHP %.2fs maxRelDiff %.3g", N, tA, tB, tC, maxd))
for i = 1, 5 do print(cands[i].dn, r1[i], r2[i]) end
