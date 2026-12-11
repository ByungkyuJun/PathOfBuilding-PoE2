p = 'C:/workspace/PoB10-work/tree/rebuild11i.lua'
s = open(p, encoding='utf-8').read()
BS = chr(92)
def rep(a, b):
    global s
    a = a.replace('<T>', BS + 't'); b = b.replace('<T>', BS + 't')
    assert s.count(a) == 1, a
    s = s.replace(a, b)

rep('local keystones = {}', '''local keystones = {}
EVALS = 0
local function CNT(tag)
	local a = { spec:CountAllocNodes() }
	local modes = { [0] = 0, 0, 0, 0 }
	for id, n in pairs(spec.allocNodes) do if not n.ascendancyName and n.type ~= "ClassStart" then modes[n.allocMode or 0] = (modes[n.allocMode or 0] or 0) + 1 end end
	W(string.format("CNT<T>%s<T>used %d asc %d sasc %d sock %d ws %d/%d/%d<T>mode0 %d mode1 %d mode2 %d<T>spec.allocMode %d<T>evals %d", tag, a[1], a[2], a[3], a[4], a[5] or 0, a[6] or 0, a[7] or 0, modes[0], modes[1], modes[2], spec.allocMode or 0, EVALS), NL)
	return a[1]
end''')
rep('''				if okPath then
					nc = nc + 1''', '''				if okPath then
					nc = nc + 1; EVALS = EVALS + 1''')
rep('''		local dist, name, typ = best.pathDist, best.dn or best.name, best.type
		if typ == "Keystone" then keystones[#keystones + 1] = tostring(name) end
		allocate(best)''', '''		local dist, name, typ = best.pathDist, best.dn or best.name, best.type
		if typ == "Keystone" then keystones[#keystones + 1] = tostring(name) end
		local cBefore = select(1, spec:CountAllocNodes())
		local predM = base + bestScore * dist
		local pathTypes = {}
		for _, pn in ipairs(best.path) do pathTypes[#pathTypes + 1] = (pn.isAttribute and "A" or pn.type:sub(1,1)) .. tostring(pn.alloc and "*" or "") end
		allocate(best)''')
rep('''		W(string.format("%s +%d (%d/%d) %s [%s] -> M %.0f ehp %.0f t=%.0fs", label, dist, used, budget, tostring(name), typ, curM(), B.o().TotalEHP or 0, os.clock() - t0), NL)''',
'''		W(string.format("%s +%d (%d/%d) %s [%s] -> M %.0f ehp %.0f t=%.0fs", label, dist, used, budget, tostring(name), typ, curM(), B.o().TotalEHP or 0, os.clock() - t0), NL)
		local cAfter = select(1, spec:CountAllocNodes())
		W(string.format("  STEP<T>dist %d cntDelta %d<T>pred %.0f act %.0f<T>cands %d<T>path %s", dist, cAfter - cBefore, predM, metric(B.o(), true), nc, table.concat(pathTypes, ",")), NL)''')
rep('B.calc(); W("REQ\tused ", used, "\t", desc(), NL)', 'B.calc(); W("REQ\tused ", used, "\t", desc(), NL); CNT("afterREQ")')
rep('W("REFINE done ok ", refineOK, " tries ", refineTry, NL)', 'W("REFINE done ok ", refineOK, " tries ", refineTry, NL); CNT("afterREFINE")')
rep('''	local name = tostring(pick.node.dn or pick.node.name)
	spec:DeallocNode(pick.node)''', '''	local name = tostring(pick.node.dn or pick.node.name)
	local cb = select(1, spec:CountAllocNodes())
	spec:DeallocNode(pick.node)
	W(string.format("  DEALLOC %s k %d removed %d", name, pick.k, cb - select(1, spec:CountAllocNodes())), NL)''')
rep('		W("WS", ws, " used ", u, "/", budget, NL)', '		W("WS", ws, " used ", u, "/", budget, NL); CNT("afterWS" .. ws)')
rep('''B.calc()
FIXSPIRIT(''', '''B.calc()
do local o = B.o(); W(string.format("PRESPIRIT<T>M %.0f Spirit %s unreserved %s mainWS %s", curM(), tostring(o.Spirit), tostring(o.SpiritUnreserved), tostring(build.skillsTab:GetSocketGroupWeaponSet(build.skillsTab.socketGroupList[build.mainSocketGroup]))), NL) end
for gi, g in ipairs(build.skillsTab.socketGroupList) do local names = {} for _, gm in ipairs(g.gemList) do names[#names+1] = tostring(gm.nameSpec) end W("GROUP<T>", gi, "<T>en ", tostring(g.enabled), "<T>set ", tostring(g.usingSkillSet), "<T>", table.concat(names, "+"), NL) end
FIXSPIRIT(''')
rep('W("SPIRIT: disabled group ", tostring(bestG.label or bestG.displayLabel or "?")', 'W("SPIRIT: disabled group ", tostring(bestG.gemList[1] and bestG.gemList[1].nameSpec), " M ", string.format("%.0f", curM())')
rep('W("EMPTY10<T>asc kept ", a1, "<T>", desc(), NL)', 'W("EMPTY10<T>asc kept ", a1, "<T>", desc(), "<T>spirit ", tostring(B.o().Spirit), " unres ", tostring(B.o().SpiritUnreserved), NL)')
rep('local origM = curM()', '''local origM = curM()
W("ORIGSPIRIT<T>", tostring(B.o().Spirit), " unres ", tostring(B.o().SpiritUnreserved), NL)''')
rep('local cu, au = spec:CountAllocNodes()', '''CNT("final")
local cu, au = spec:CountAllocNodes()''')
open(p, 'w', encoding='utf-8', newline='\n').write(s)
print('ok')
