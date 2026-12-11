-- DPS share of each alloc mode: remove all nodes of mode k (non-asc) and measure
local dir, xmlPath, outDir, TAG = arg[1], arg[2], arg[3], arg[4]
local B = dofile(dir .. "/blib.lua"); B.init()
local f = io.open(xmlPath, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, TAG)
build.configTab.input.enemyIsBoss = "Pinnacle"
B.calc()
local useFull = (B.o().FullDPS or 0) > 0
local function M(o) if useFull then return o.FullDPS or 0 end return o.CombinedDPS or 0 end
local base = M(B.o())
local calcFunc = build.calcsTab:GetMiscCalculator()
for mode = 0, 2 do
	local rem, k = {}, 0
	for id, n in pairs(build.spec.allocNodes) do
		if (n.allocMode or 0) == mode and not n.ascendancyName and n.type ~= "ClassStart" and n.type ~= "AscendClassStart" then rem[n] = true; k = k + 1 end
	end
	local o = calcFunc({ removeNodes = rem }, useFull, nil, false)
	print(string.format("MODE %d nodes %d\tM without %.0f\tshare %.1f%% (base %.0f)", mode, k, M(o), (1 - M(o) / base) * 100, base))
end
