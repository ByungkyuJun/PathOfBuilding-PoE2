-- Twister rotation model: 3x Whirling Slash -> 1x Twister (consumes 3-stage whirlwind)
-- luajit tw_rot.lua <toolsdir> <dir with xml> <tag>
local dir, xdir, TAG = arg[1], arg[2], arg[3]
local B = dofile(dir .. "/blib.lua"); B.init()
local NL = string.char(10)
local f = io.open(xdir .. "/" .. TAG .. ".xml", "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, TAG)
local out = io.open(xdir .. "/" .. TAG .. "_rot.txt", "w")
local function W(...) out:write(...); out:flush() end
local INTERVAL = 0.66
local function setTw(sups, slashSups)
	wipeTable(build.skillsTab.socketGroupList)
	local t = { "Twister 20/0  1" }
	for _, n in ipairs(sups) do t[#t + 1] = n .. " 1/0  1" end
	build.skillsTab:PasteSocketGroup(table.concat(t, NL))
	local s = { "Whirling Slash 20/0  1" }
	for _, n in ipairs(slashSups or {}) do s[#s + 1] = n .. " 1/0  1" end
	build.skillsTab:PasteSocketGroup(table.concat(s, NL))
end
local function read(group)
	build.mainSocketGroup = group; B.calc()
	local o = B.o()
	return { avg = o.AverageDamage or 0, spd = o.Speed or 0, dur = o.Duration or 0, dps = o.TotalDPS or 0, crit = o.CritChance or 0, life = o.Life or 0, dex = o.Dex or 0 }
end
local function model(sups, slashSups)
	setTw(sups, slashSups)
	local tw = read(1)
	local sl = read(2)
	build.mainSocketGroup = 1
	local dur = tw.dur > 0 and tw.dur or 3
	local hits = 1 + math.floor(dur / INTERVAL + 1e-9)
	local cycle = 3 / sl.spd + 1 / tw.spd
	local r = { tw = tw, sl = sl, dur = dur, hits = hits, cycle = cycle }
	r.full = (hits * tw.avg + 3 * sl.avg) / cycle      -- every allowed hit lands
	r.one = (1 * tw.avg + 3 * sl.avg) / cycle          -- only the first hit lands
	r.twOnly = hits * tw.avg / cycle
	return r
end
local function show(tag, r, sups)
	W(string.format("%s\tfull %.1f\ttwOnly %.1f\tone %.1f\tcycle %.3f\thits %d\tdur %.2f\ttwAvg %.0f\ttwSpd %.3f\ttwPoB %.0f\tslAvg %.0f\tslSpd %.3f\tcrit %.1f\tlife %d\tdex %d\t%s", tag, r.full, r.twOnly, r.one, r.cycle, r.hits, r.dur, r.tw.avg, r.tw.spd, r.tw.dps, r.sl.avg, r.sl.spd, r.tw.crit, r.tw.life, r.tw.dex, table.concat(sups, ", ")), NL)
end
-- previous supports (optimised for PoB hit x speed)
local prev = {}
do local p = io.open(xdir .. "/" .. TAG .. ".txt"); for line in p:lines() do if line:match("^FINAL\t") then for s in line:match("^FINAL\t[^\t]*\t([^\t]*)"):gmatch("[^,]+") do prev[#prev + 1] = s:gsub("^%s+", ""):gsub("%s+$", "") end end end; p:close() end
show("PREVSUPS", model(prev), prev)
-- support search for the rotation metric (Twister supports only)
local BAN = { ["Hit and Run"] = true, ["Hourglass"] = true }
local pool = {}
for _, gem in pairs(data.gems) do
	local ge = gem.grantedEffect
	if ge and ge.support and gem.name and not (gem.tagString or ""):match("Lineage") and not BAN[gem.name] then pool[#pool + 1] = { name = gem.name, fam = gem.gemFamily or gem.name } end
end
table.sort(pool, function(a, b) return a.name < b.name end)
local base = model({}).full
local singles = {}
for _, p in ipairs(pool) do
	local ok, r = pcall(model, { p.name })
	if ok and r.full > base * 1.005 then singles[#singles + 1] = { name = p.name, fam = p.fam, v = r.full } end
end
table.sort(singles, function(a, b) return a.v > b.v end)
for i = 1, math.min(#singles, 10) do W("SINGLE\t", singles[i].name, string.format("\tx%.3f", singles[i].v / base), NL) end
local chosen, fams, cur = {}, {}, base
for round = 1, 5 do
	local bestV, bestC
	for i = 1, math.min(#singles, 30) do
		local c = singles[i]
		if not fams[c.fam] then
			local s = { unpack(chosen) }; s[#s + 1] = c.name
			local ok, r = pcall(model, s)
			if ok and (not bestV or r.full > bestV) then bestV, bestC = r.full, c end
		end
	end
	if not bestC or bestV <= cur * 1.003 then break end
	chosen[#chosen + 1] = bestC.name; fams[bestC.fam] = true; cur = bestV
end
show("ROTSUPS", model(chosen), chosen)
-- Whirling Slash supports: only attack speed matters for the cycle; try the speed supports
local bestS, bestR = {}, model(chosen)
for _, p in ipairs(pool) do
	local ok, r = pcall(model, chosen, { p.name })
	if ok and r.full > bestR.full * 1.003 then bestS, bestR = { p.name }, r end
end
show("ROTSUPS+SLASH[" .. table.concat(bestS, ",") .. "]", bestR, chosen)
model(chosen, bestS)
local x = build:SaveDB("code")
local g = io.open(xdir .. "/" .. TAG .. "_rot.xml", "wb"); g:write(x or ""); g:close()
out:close()
