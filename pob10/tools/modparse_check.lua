io.stdout:setvbuf("no")
package.path = arg[1] .. "/?.lua;" .. package.path
local B = require("blib"); B.init()
local function check(label, tbl)
	local n, bad, samples = 0, 0, {}
	for id, m in pairs(tbl) do
		for _, line in ipairs(m) do
			if type(line) == "string" then
				n = n + 1
				local l = line:gsub("%((%-?[%d%.]+)%-(%-?[%d%.]+)%)", "%2")
				local list, extra = modLib.parseMod(l)
				if not list or extra then bad = bad + 1; if #samples < 6 then samples[#samples + 1] = line end end
			end
		end
	end
	print(string.format("PARSE %-14s lines %5d unparsed %5d (%.1f%%)", label, n, bad, n > 0 and bad / n * 100 or 0))
	for _, s in ipairs(samples) do print("      e.g. " .. s:sub(1, 110)) end
end
check("ModItem", data.itemMods.Item)
check("ModJewel", data.itemMods.Jewel)
check("ModCorrupted", data.itemMods.Corruption or {})
local runes = {}
for name, byType in pairs(data.itemMods.Runes or {}) do for t, r in pairs(byType) do runes[name .. t] = r end end
check("Runes", runes)
