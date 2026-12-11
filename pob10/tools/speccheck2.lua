local dir = arg[1]
local spec = dofile("spec.lua")
local fixed = 0
for name in pairs(spec) do local f = io.open("C:/workspace/PoB10-work/specfix/" .. name .. ".lua", "r") if f then f:close(); spec[name] = dofile("C:/workspace/PoB10-work/specfix/" .. name .. ".lua"); fixed = fixed + 1 end end
print("specfix overlays applied", fixed)
local sizes = { Bool=1, Int=4, UInt=4, Int16=2, UInt16=2, Float=4, String=8, Enum=4, ShortKey=8, Key=16, Interval=8 }
local src = io.open("Classes/GGPKData.lua"):read("*a")
local needed = {}
for n in src:gmatch('"Data/Balance/([%w_]+)%.dat"') do needed[n:lower()] = true end
local nNeed, ok, bad, miss, nospec, unk = 0, 0, {}, {}, {}, {}
for name in pairs(needed) do
	nNeed = nNeed + 1
	local f = io.open(dir .. "/" .. name .. ".datc64", "rb")
	if not f then miss[#miss+1] = name else
		local d = f:read("*a"); f:close()
		local b1, b2, b3, b4 = d:byte(1, 4)
		local rows = b1 + b2*256 + b3*65536 + b4*16777216
		local mark = d:find(string.rep(string.char(0xBB), 8), 5, true)
		local actual = rows > 0 and (mark - 5) / rows or -1
		local sp = spec[name]
		if not sp then nospec[#nospec+1] = name else
			local sz = 0
			for _, c in ipairs(sp) do
				if c.list then sz = sz + 16 else
					if not sizes[c.type] then unk[c.type] = true end
					sz = sz + (sizes[c.type] or 0)
				end
			end
			if rows == 0 or sz == actual then ok = ok + 1 else bad[#bad+1] = string.format("%s spec %d actual %s rows %d", name, sz, tostring(actual), rows) end
		end
	end
end
table.sort(bad)
print("needed tables", nNeed, "row size matches", ok, "mismatch", #bad, "missing file", #miss, "no spec", #nospec)
for t in pairs(unk) do print("unknown type", t) end
print("MISSING: " .. table.concat(miss, ", "))
print("NOSPEC: " .. table.concat(nospec, ", "))
for _, b in ipairs(bad) do print("  " .. b) end
