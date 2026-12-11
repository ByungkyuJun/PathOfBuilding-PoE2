-- Stage A: for each real full-gear template, swap every player active skill into the main group and record PoB DPS.
-- luajit stageA.lua <toolsdir> <xmldir> <outdir> <id1> <id2> ...   (run from the 1.0 worktree src)
local dir, xdir, odir = arg[1], arg[2], arg[3]
local B = dofile(dir .. "/blib.lua"); B.init()
local NL = string.char(10)
-- official 1.0 lv20 values not yet in the branch tables (in-memory only)
local function skillByName(name) for id, s in pairs(data.skills) do if s.name == name and id:match("Player$") then return s, id end end end
pcall(function()
	skillByName("Shockburst Rounds").levels[20].baseMultiplier = 1.90
	skillByName("Snipe").statSets[3].levels[20].baseMultiplier = 23.37
	skillByName("Gas Arrow").statSets[2].levels[20].baseMultiplier = 7.79
	skillByName("Stormblast Bolts").statSets[2].levels[20].baseMultiplier = 6.32
end)
-- candidate actives
local cands = {}
for _, gem in pairs(data.gems) do
	local ge = gem.grantedEffect
	if ge and not ge.support and gem.name and not ge.hidden and ge.id and ge.id:match("Player$") then cands[#cands + 1] = { name = gem.name, ge = ge } end
end
table.sort(cands, function(a, b) return a.name < b.name end)
for i = 4, #arg do
	local id = arg[i]
	local f = io.open(xdir .. "/" .. id .. ".xml", "rb"); local xml = f:read("*a"); f:close()
	local out = io.open(odir .. "/" .. id .. ".txt", "w")
	local function W(...) out:write(...); out:flush() end
	local okL, err = pcall(loadBuildFromXML, xml, id)
	if not okL then W("LOADERR ", tostring(err), NL) else
		B.calc()
		local env = build.calcsTab.mainEnv
		local o = B.o()
		local w1 = env.player.weaponData1 and env.player.weaponData1.type or "None"
		local w2 = env.player.weaponData2 and env.player.weaponData2.type or "None"
		local main = build.mainSocketGroup
		local grp = build.skillsTab.socketGroupList[main]
		local sk = env.player.mainSkill
		W(string.format("TEMPLATE\t%s\t%s/%s\tlv %s\tweapon %s / %s\tmain %s\tdps %.0f\tlife %d es %d", id, tostring(build.spec.curClassName), tostring(build.spec.curAscendClassName), tostring(build.characterLevel), w1, w2, tostring(sk.activeEffect.grantedEffect.name), o.TotalDPS or 0, o.Life or 0, o.EnergyShield or 0), NL)
		-- supports + level/quality of the original main gem
		local sups, lvl, qual = {}, 20, 0
		for gi, g in ipairs(grp.gemList) do
			if g.gemData and g.gemData.grantedEffect and g.gemData.grantedEffect.support then sups[#sups + 1] = string.format("%s %d/%d  1", g.nameSpec, g.level or 1, g.quality or 0)
			elseif gi == 1 then lvl, qual = g.level or 20, g.quality or 0 end
		end
		W("SUPPORTS ", table.concat(sups, " | "), "  gem ", lvl, "/", qual, NL)
		local n, t0 = 0, os.clock()
		for _, c in ipairs(cands) do
			local wt = c.ge.weaponTypes
			local usable = true
			if usable then
				local okS = pcall(function()
					build.skillsTab:PasteSocketGroup(string.format("%s %d/%d  1", c.name, lvl, qual) .. (#sups > 0 and (NL .. table.concat(sups, NL)) or ""))
					local list = build.skillsTab.socketGroupList
					list[main] = list[#list]; list[#list] = nil
					build.mainSocketGroup = main
				end)
				if okS and build.skillsTab.socketGroupList[main] and build.skillsTab.socketGroupList[main].gemList[1] then
					local g1 = build.skillsTab.socketGroupList[main].gemList[1]
					local ge = g1 and g1.gemData and g1.gemData.grantedEffect
					local best
					local grp2 = build.skillsTab.socketGroupList[main]
					pcall(B.calc)
					local acts = {}
					for ai, as in ipairs(grp2.displaySkillList or {}) do acts[ai] = as.activeEffect and as.activeEffect.grantedEffect end
					if #acts == 0 then acts[1] = ge end
					for ai, ge2 in ipairs(acts) do
						for si = 1, math.max(1, #((ge2 and ge2.statSets) or {})) do
							if ge2 then g1.statSet = { [ge2.id] = si }; g1.statSetCalcs = { [ge2.id] = si } end
							grp2.mainActiveSkill = ai; grp2.mainActiveSkillCalcs = ai
							if pcall(B.calc) then
								local oo = B.o()
								local ms = build.calcsTab.mainEnv.player.mainSkill
								local mo = ms and ms.minion and ms.minion.output
								local r = { si = si, label = (ge2 and ge2.name or "") .. " / " .. (ge2 and ge2.statSets and ge2.statSets[si] and ge2.statSets[si].label or ""), dps = oo.TotalDPS or 0, avg = oo.AverageDamage or 0, spd = oo.Speed or 0, dot = oo.TotalDot or 0, comb = oo.CombinedDPS or 0, cd = oo.Cooldown or 0, mdps = mo and ((mo.TotalDPS or 0) + (mo.TotalDot or 0)) or 0 }
								r.v = math.max(r.dps, r.dot, r.mdps)
								if not best or r.v > best.v then best = r end
								if r.v > 0 then W(string.format("SET	%s	%s	%.0f	%.0f	%.3f	%.0f	%.0f", c.name, r.label, r.dps, r.avg, r.spd, r.dot, r.mdps), NL) end
							end
						end
					end
					if best and best.v > 0 then
						n = n + 1
						W(string.format("SKILL\t%s\t%.0f\tset %d %s\thit %.0f\tavg %.0f\tspd %.3f\tdot %.0f\tcomb %.0f\tcd %.2f\tminion %.0f", c.name, best.v, best.si, tostring(best.label), best.dps, best.avg, best.spd, best.dot, best.comb, best.cd, best.mdps), NL)
					end
				end
			end
		end
		W("DONE skills ", n, " t=", string.format("%.0f", os.clock() - t0), "s", NL)
	end
	out:close()
end
