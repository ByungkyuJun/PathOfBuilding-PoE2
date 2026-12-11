-- probe_unparsed.lua <toolsdir> [out.tsv]
-- Lists item / jewel / rune modifiers none of whose lines PoB parses (G.modParses, same test as
-- tools/modparse_check.lua). These give zero gain in a PoB calculation, so gear.lua drops them from the
-- candidate lists. Lines that look damage-related are flagged DPS? so they can be proposed for parsing.
local dir, outp = arg[1], arg[2]
local B = dofile(dir .. "/blib.lua"); B.init()
local here = debug.getinfo(1, "S").source:sub(2):match("^(.*)[/\\]") or "."
local G = dofile(here .. "/gear.lua")
local dpsWords = { "[Dd]amage", "[Ss]peed", "[Cc]ritical", "[Ss]urpass", "[Ll]evel of", "[Pp]enetrat", "[Ee]xposure",
	"[Ww]ither", "[Ss]hock", "[Ii]gnite", "[Pp]oison", "[Bb]leed", "[Pp]rojectile", "[Aa]rea of [Ee]ffect", "[Mm]inion",
	"[Aa]ccuracy", "[Cc]ooldown", "[Ee]xtra", "[Ss]trike", "[Rr]age", "[Cc]ombo", "[Ff]renzy", "[Pp]ower [Cc]harge" }
local function dpsLike(t) for _, w in ipairs(dpsWords) do if t:match(w) then return true end end return false end
local rows, n, bad = {}, 0, 0
local function scan(label, tbl, affixOnly)
	local ids = {}
	for id in pairs(tbl) do ids[#ids + 1] = id end
	table.sort(ids)
	local nl, bl = 0, 0
	for _, id in ipairs(ids) do
		local m = tbl[id]
		if type(m) == "table" and (not affixOnly or m.type == "Prefix" or m.type == "Suffix") then
			nl = nl + 1
			if not G.modParses(m) then
				bl = bl + 1
				local txt = {}
				for _, l in ipairs(m) do if type(l) == "string" then txt[#txt + 1] = l end end
				local t = table.concat(txt, " / ")
				rows[#rows + 1] = { label, id, m.type or "", tostring(m.level or ""), dpsLike(t) and "DPS?" or "", t, table.concat(m.weightKey or {}, ",") }
			end
		end
	end
	print(string.format("%-8s mods %5d  unparsed (no line parses) %5d  (%.1f%%)", label, nl, bl, nl > 0 and bl / nl * 100 or 0))
end
scan("Item", data.itemMods.Item, true)
scan("Jewel", data.itemMods.Jewel, true)
local runes = {}
for name, byType in pairs(data.itemMods.Runes or {}) do for t, r in pairs(byType) do runes[name .. " [" .. t .. "]"] = r end end
scan("Rune", runes, false)
local f = outp and io.open(outp, "wb")
local nd = 0
for _, r in ipairs(rows) do
	if r[5] == "DPS?" then nd = nd + 1 end
	if f then f:write(table.concat(r, "\t"), "\n") end
end
if f then f:close() end
print("DPS-looking unparsed:", nd)
-- one sample per distinct text (numbers stripped) among the DPS-looking ones
local seen, out = {}, {}
for _, r in ipairs(rows) do
	if r[5] == "DPS?" then
		local k = r[1] .. "|" .. r[6]:gsub("%(?%-?[%d%.]+%-?[%d%.]*%)?", "#")
		if not seen[k] then seen[k] = true; out[#out + 1] = r[1] .. "\t" .. r[3] .. "\t" .. r[2] .. "\t" .. r[6] .. "\t" .. r[7] end
	end
end
print("distinct DPS-looking unparsed texts:", #out)
for _, l in ipairs(out) do print("  " .. l:sub(1, 220)) end
