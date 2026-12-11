local dir, outPath = arg[1], arg[2]
local B = dofile(dir .. "/blib.lua"); B.init()
local out = io.open(outPath, "w")
local function W(...) out:write(...); out:flush() end
local TREE = "Minions deal 200% increased Damage\nMinions have 20% increased Attack and Cast Speed"
local SCEPTRE = "Rarity: Rare\nRef Sceptre\nRattling Sceptre\n+4 to Level of all Minion Skills\nAllies in your Presence deal 80% increased Damage\n"
local function sweep(kind, gemName)
	local rows = {}
	for id in pairs(data.spectres) do
		local md = data.minions[id]
		local okKind = (kind == "beast" and md.monsterCategory == "Beast") or (kind == "spectre")
		if okKind then
			local ok, err = pcall(function()
				B.new(90); B.item(SCEPTRE); B.custom(TREE)
				if kind == "beast" then build.beastList = { id } else build.spectreList = { id } end
				B.skills(gemName .. " 20/0  1")
				local gi = build.skillsTab.socketGroupList[1].gemList[1]
				gi.skillMinion = id; gi.skillMinionCalcs = id; B.calc()
				local m = build.calcsTab.mainEnv.player.mainSkill.minion
				if not m then return end
				local n = #(m.activeSkillList or {})
				local best, bestName, life = 0, "", 0
				for i = 1, math.max(n, 1) do
					gi.skillMinionSkill = i; gi.skillMinionSkillCalcs = i; B.calc()
					local mm = build.calcsTab.mainEnv.player.mainSkill.minion
					local o = mm.output or {}
					local v = (o.TotalDPS or 0) + (o.TotalDot or 0)
					life = o.Life or 0
					if v > best then best = v; bestName = mm.mainSkill and mm.mainSkill.activeEffect.grantedEffect.name or "?" end
				end
				local po = B.o()
				rows[#rows + 1] = { name = md.name, id = id, v = best, skill = bestName, life = life, res = (po.Spirit or 0) - (po.SpiritUnreserved or 0), comp = md.companionReservation, spec = md.spectreReservation, rec = md.extraFlags and (md.extraFlags.recommendedBeast or md.extraFlags.recommendedSpectre) }
			end)
			if not ok then W("#ERR ", tostring(md.name), " ", tostring(err):sub(1, 120), "\n") end
		end
	end
	table.sort(rows, function(a, b) return a.v > b.v end)
	W("== ", kind, " via ", gemName, " rows ", #rows, "\n")
	for i = 1, math.min(#rows, 30) do local r = rows[i]; W(string.format("%s\t%s\tdps %.0f\tlife %.0f\tspiritReserved %.0f\tcompRes %s specRes %s\trec %s\t%s\n", r.name, r.skill, r.v, r.life, r.res, tostring(r.comp), tostring(r.spec), tostring(r.rec), r.id)) end
end
sweep("beast", "Tamed Companion")
sweep("spectre", "Summon Spectre")
out:close()
