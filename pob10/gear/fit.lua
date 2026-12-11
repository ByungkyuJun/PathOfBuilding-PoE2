-- Standalone gear fit: build XML -> result XML + log of per-slot choices and gains.
-- Run from <PoB>/src with the PoB runtime on PATH:
--   luajit fit.lua <toolsdir> <build.xml> <outdir> <tag> [tier] [key=value ...]
-- keys: any gear.fit option (resTarget, chaosResTarget, minEHP, minLife, mainSocketGroup, timeBudget,
--       itemLevel, charLevel, maxPrefix, maxSuffix, quality, socketRule, gemQuality (number|keep), gemLevel, uniques ...)
--       compare=1   also log the human (original) gear stats before stripping
--       boss=<Pinnacle|Uber|None>  set enemyIsBoss before calculating
local toolsDir, xmlPath, outDir, TAG, tierName = arg[1], arg[2], arg[3], arg[4], arg[5] or "final"
local here = debug.getinfo(1, "S").source:sub(2):match("^(.*)[/\\]") or "."
local B = dofile(toolsDir .. "/blib.lua"); B.init()
local G = dofile(here .. "/gear.lua")
local opts = { tier = tierName }
local extra = {}
for i = 6, #arg do
	local k, v = arg[i]:match("^([%w_]+)=(.*)$")
	if k then
		if v == "keep" or v == "nil" then v = false
		elseif v == "true" then v = true
		elseif tonumber(v) then v = tonumber(v) end
		extra[k] = v
	end
end
for k, v in pairs(extra) do if k ~= "compare" and k ~= "boss" then opts[k] = (v ~= false) and v or nil end end
-- explicit "keep" for gem quality / level: override the tier value with nil
local keepKeys = {}
for k, v in pairs(extra) do if v == false then keepKeys[k] = true end end

local logf = io.open(outDir .. "/" .. TAG .. ".log.txt", "w")
opts.logf = logf
local function W(...) logf:write(table.concat({ ... }), "\n"); logf:flush() end
local f = io.open(xmlPath, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, TAG)
if extra.boss then build.configTab.input.enemyIsBoss = extra.boss end
B.calc()
local o = build.calcsTab.mainOutput
local useFull = (opts.mainSocketGroup == nil) and (o.FullDPS or 0) > 0
local function M(o2) if useFull and o2.FullDPS ~= nil then return o2.FullDPS end local mo = build.calcsTab.mainEnv.minion and build.calcsTab.mainEnv.minion.output return math.max(o2.CombinedDPS or 0, mo and mo.CombinedDPS or 0) end
local function D(o2) return string.format("M %.0f\tlife %d\tes %d\tehp %.0f\tres %d/%d/%d/%d\tspirit %d", M(o2), o2.Life or 0, o2.EnergyShield or 0, o2.TotalEHP or 0, o2.FireResist or 0, o2.ColdResist or 0, o2.LightningResist or 0, o2.ChaosResist or 0, o2.SpiritUnreserved or 0) end
local sk = build.calcsTab.mainEnv.player.mainSkill
W("BUILD\t", TAG, "\t", tostring(build.spec.curClassName), "/", tostring(build.spec.curAscendClassName), "\tlv", tostring(build.characterLevel), "\t", sk and sk.activeEffect.grantedEffect.name or "?")
if extra.compare then W("HUMAN\t", D(o)) end
-- validation helpers (relative to the human gear loaded above)
--   minEHPHuman=<f>      minimum EHP = f x human EHP
--   spiritFloorHuman=1   allow unreserved spirit down to the human value when the human build is over-reserved
if extra.minEHPHuman then opts.minEHP = extra.minEHPHuman * (o.TotalEHP or 0); W("MINEHP\t", string.format("%.0f (%.2f x human)", opts.minEHP, extra.minEHPHuman)) end
if extra.spiritFloorHuman then opts.spiritFloor = math.min(0, o.SpiritUnreserved or 0); W("SPIRITFLOOR\t", opts.spiritFloor) end
opts.minEHPHuman, opts.spiritFloorHuman = nil, nil
-- tier overrides set to keep -> nil
if next(keepKeys) then
	local t = G.TIERS[tierName]
	local copy = {}
	for k, v in pairs(t) do copy[k] = v end
	for k in pairs(keepKeys) do copy[k] = nil end
	G.TIERS[tierName .. "_x"] = copy
	opts.tier = tierName .. "_x"
end
local ok, res = xpcall(function() return G.fit(build, opts) end, debug.traceback)
if not ok then W("ERROR ", tostring(res)); logf:close(); os.exit(1) end
B.calc()
W("GEN\t", D(build.calcsTab.mainOutput), string.format("\tt=%.0fs\tevals %d", res.time, res.evals))
local xmlOut = build:SaveDB("code")
local fo = io.open(outDir .. "/" .. TAG .. ".xml", "wb"); fo:write(xmlOut or ""); fo:close()
W("DONE")
logf:close()
