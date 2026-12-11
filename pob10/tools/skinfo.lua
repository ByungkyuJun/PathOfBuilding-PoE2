-- Print usage facts (cast time, cooldown, description, stat-set labels) for named skills.
local dir = arg[1]
local B = dofile(dir .. "/blib.lua"); B.init()
local want = {}
for i = 2, #arg do want[arg[i]] = true end
for _, gem in pairs(data.gems) do
	local ge = gem.grantedEffect
	if ge and want[gem.name] and ge.id:match("Player$") then
		local effs = { ge }
		for _, e in ipairs(gem.additionalGrantedEffects or {}) do effs[#effs + 1] = e end
		print("==== " .. gem.name)
		for _, e in ipairs(effs) do
			local lv = e.levels and e.levels[20] or {}
			print(string.format("  effect %s (%s) castTime=%s cooldown=%s storedUses=%s", tostring(e.name), tostring(e.id), tostring(e.castTime), tostring(lv.cooldown), tostring(lv.storedUses)))
			print("    desc: " .. tostring(e.description):gsub("%s+", " "):sub(1, 420))
			for si, ss in ipairs(e.statSets or {}) do
				local l20 = ss.levels and ss.levels[20] or {}
				local cs = {}
				for _, c in ipairs(ss.constantStats or {}) do
					local n = tostring(c[1])
					if n:find("channel") or n:find("stage") or n:find("consume") or n:find("cooldown") or n:find("time") or n:find("duration") or n:find("requires") or n:find("maximum") or n:find("frozen") or n:find("charge") then cs[#cs + 1] = n .. "=" .. tostring(c[2]) end
				end
				print(string.format("    set %d %s baseMult=%s | %s", si, tostring(ss.label), tostring(l20.baseMultiplier), table.concat(cs, "; "):sub(1, 500)))
			end
		end
	end
end
