local dir = arg[1]
local files = {}
for i = 2, #arg do files[#files + 1] = arg[i] end
local B = dofile(dir .. "/blib.lua"); B.init()
for _, p in ipairs(files) do
	local f = io.open(p, "rb"); local xml = f:read("*a"); f:close()
	local ok, err = pcall(function()
		loadBuildFromXML(xml, "x"); B.calc()
		local o = B.o()
		local mo = build.calcsTab.mainEnv.minion and build.calcsTab.mainEnv.minion.output or {}
		print(string.format("ROW %s | combined %.0f hit %.0f ignite %.0f fullDPS %.0f | minion combined %.0f ignite %.0f | life %d", p:sub(-30), o.CombinedDPS or 0, o.TotalDPS or 0, o.IgniteDPS or 0, o.FullDPS or 0, mo.CombinedDPS or 0, mo.IgniteDPS or 0, o.Life or 0))
	end)
	if not ok then print("ROW " .. p:sub(-30) .. " ERROR " .. tostring(err):sub(1, 200)) end
end
