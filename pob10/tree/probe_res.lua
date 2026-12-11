-- list the human tree: notables / keystones by alloc mode, and each one's DPS & EHP loss when removed (with its exclusive branch)
local dir, xmlPath, outDir, TAG = arg[1], arg[2], arg[3], arg[4]
local B = dofile(dir .. "/blib.lua"); B.init()
local f = io.open(xmlPath, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, TAG)
build.configTab.input.enemyIsBoss = "Pinnacle"
B.calc()
local spec = build.spec
local useFull = (B.o().FullDPS or 0) > 0
local function M(o) if useFull then return o.FullDPS or 0 end return math.max(o.CombinedDPS or 0, o.Minion and o.Minion.CombinedDPS or 0) end
local base, baseE = M(B.o()), B.o().TotalEHP or 0
local calcFunc = build.calcsTab:GetMiscCalculator()
local rows = {}
for id, n in pairs(spec.allocNodes) do
	if (n.type == "Notable" or n.type == "Keystone") and not n.ascendancyName then
		local rem = {}
		for _, d in ipairs(n.depends or { n }) do rem[d] = true end
		rem[n] = true
		local o = calcFunc({ removeNodes = rem }, useFull, nil, false)
		local k = 0 for _ in pairs(rem) do k = k + 1 end
		rows[#rows + 1] = { sp = o.SpiritUnreserved, mx = o.Spirit, txt = table.concat(n.sd or {}, " | "), name = n.dn or n.name, mode = n.allocMode or 0, k = k, dl = (base - M(o)) / base * 100, el = (baseE - (o.TotalEHP or 0)) / math.max(baseE, 1) * 100, typ = n.type }
	end
end
table.sort(rows, function(a, b) return a.dl > b.dl end)
print(string.format("BASE M %.0f ehp %.0f unres %s max %s", base, baseE, tostring(B.o().SpiritUnreserved), tostring(B.o().Spirit)))
for _, r in ipairs(rows) do print(string.format("HUMAN\t%s\t%s\tmode %d\tbranch %d\tdpsLoss %.1f%%\tehpLoss %.1f%%\tunres %s max %s\t%s", r.name, r.typ, r.mode, r.k, r.dl, r.el, tostring(r.sp), tostring(r.mx), r.txt)) end
