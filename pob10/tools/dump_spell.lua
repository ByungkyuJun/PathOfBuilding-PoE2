package.path = "../runtime/lua/?.lua;../runtime/lua/?/init.lua;" .. package.path
package.cpath = "../runtime/?.dll;" .. package.cpath
local outPath = arg[1]
dofile("HeadlessWrapper.lua")
local out = io.open(outPath, "w")
for id, skill in pairs(data.skills) do
	for si, set in ipairs(skill.statSets or {}) do
		for idx, stat in ipairs(set.stats or {}) do
			if stat:match("damage") and (stat:match("minimum") or stat:match("maximum") or stat:match("per_minute")) and set.levels and set.levels[20] and set.levels[20][idx] then
				local v, a, ip = {}, {}, {}
				for l = 1, 40 do
					local lv = set.levels[l]
					if not lv then break end
					v[l] = tostring(lv[idx]); a[l] = tostring(lv.actorLevel or (skill.levels[l] and skill.levels[l].levelRequirement) or "nil")
					ip[l] = tostring(lv.statInterpolation and lv.statInterpolation[idx] or "nil")
				end
				out:write(table.concat({ id .. "#" .. si, skill.name or "", set.label or "", stat, tostring(idx),
					tostring(set.baseEffectiveness), tostring(set.incrementalEffectiveness), tostring(set.damageIncrementalEffectiveness),
					table.concat(v, " "), table.concat(a, " "), table.concat(ip, " ") }, "\t"), "\n")
			end
		end
	end
end
out:close()
