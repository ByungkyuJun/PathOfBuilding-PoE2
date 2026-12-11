package.path = "../runtime/lua/?.lua;../runtime/lua/?/init.lua;" .. package.path
package.cpath = "../runtime/?.dll;" .. package.cpath
dofile("HeadlessWrapper.lua")
-- For every skill level table with baseMultiplier at levels 1..20: is the whole table determined by the two endpoints?
local series = {}
local function take(name, levels)
	if type(levels) ~= "table" or not levels[1] or not levels[20] then return end
	local a, b = levels[1].baseMultiplier, levels[20].baseMultiplier
	if not a or not b or a == b then return end
	local t = {}
	for i = 1, 20 do if not (levels[i] and levels[i].baseMultiplier) then return end t[i] = levels[i].baseMultiplier end
	series[#series + 1] = { name = name, t = t }
end
for id, skill in pairs(data.skills) do
	take(id, skill.levels)
	for i, set in ipairs(skill.statSets or {}) do take(id .. "#" .. i, set.levels) end
end
print("series with baseMultiplier changing over levels 1-20:", #series)
-- candidate reconstructions from the two endpoints
local function round2(x) return math.floor(x * 100 + 0.5) / 100 end
local models = {
	linear = function(a, b, i) return a + (b - a) * (i - 1) / 19 end,
	geometric = function(a, b, i) return a * (b / a) ^ ((i - 1) / 19) end,
}
-- shape model: use the most common normalised shape among all series
local shapeCount, shapeOf = {}, {}
for _, s in ipairs(series) do
	local key = {}
	for i = 1, 20 do key[i] = string.format("%.3f", (s.t[i] - s.t[1]) / (s.t[20] - s.t[1])) end
	local k = table.concat(key, ",")
	shapeCount[k] = (shapeCount[k] or 0) + 1
	shapeOf[s] = k
end
local distinct, best, bestN = 0, nil, 0
for k, n in pairs(shapeCount) do distinct = distinct + 1 if n > bestN then best, bestN = k, n end end
print("distinct normalised shapes (3 decimals):", distinct, "most common shared by", bestN)
local ref = {} for v in best:gmatch("[^,]+") do ref[#ref + 1] = tonumber(v) end
models.commonShape = function(a, b, i) return a + (b - a) * ref[i] end
for name, f in pairs(models) do
	local exactSeries, exactLevels, total, worst = 0, 0, 0, 0
	for _, s in ipairs(series) do
		local all = true
		for i = 2, 19 do
			total = total + 1
			local d = math.abs(round2(f(s.t[1], s.t[20], i)) - s.t[i])
			if d < 0.005 then exactLevels = exactLevels + 1 else all = false end
			local rel = d / s.t[i] if rel > worst then worst = rel end
		end
		if all then exactSeries = exactSeries + 1 end
	end
	print(string.format("%-12s whole table exact: %d/%d   levels exact: %d/%d   worst relative error: %.1f%%", name, exactSeries, #series, exactLevels, total, worst * 100))
end

-- one-parameter family test: m(L)/m(1) = u(L) + r * v(L), r = m(20)/m(1); u, v fitted per level over all series
local n = #series
local fit = {}
for L = 2, 19 do
	local sx, sy, sxx, sxy = 0, 0, 0, 0
	for _, s in ipairs(series) do
		local x, y = s.t[20] / s.t[1], s.t[L] / s.t[1]
		sx, sy, sxx, sxy = sx + x, sy + y, sxx + x * x, sxy + x * y
	end
	local v = (n * sxy - sx * sy) / (n * sxx - sx * sx)
	fit[L] = { u = (sy - v * sx) / n, v = v }
end
local exactSeries, exactLevels, total, worst, off1 = 0, 0, 0, 0, 0
for _, s in ipairs(series) do
	local all = true
	for L = 2, 19 do
		total = total + 1
		local pred = round2(s.t[1] * (fit[L].u + fit[L].v * s.t[20] / s.t[1]))
		local d = math.abs(pred - s.t[L])
		if d < 0.005 then exactLevels = exactLevels + 1 else all = false if d < 0.015 then off1 = off1 + 1 end end
		if d / s.t[L] > worst then worst = d / s.t[L] end
	end
	if all then exactSeries = exactSeries + 1 end
end
print(string.format("affine family whole table exact: %d/%d   levels exact: %d/%d   off by 0.01: %d   worst relative error: %.1f%%", exactSeries, n, exactLevels, total, off1, worst * 100))
-- how many distinct tables share the same two endpoints?
local byEnds, clash = {}, 0
for _, s in ipairs(series) do
	local k = s.t[1] .. "/" .. s.t[20]
	local sig = table.concat(s.t, " ")
	byEnds[k] = byEnds[k] or {}
	byEnds[k][sig] = true
end
local pairsN = 0
for k, sigs in pairs(byEnds) do local c = 0 for _ in pairs(sigs) do c = c + 1 end pairsN = pairsN + 1 if c > 1 then clash = clash + 1 print("same endpoints, different tables:", k, c) end end
print("endpoint pairs:", pairsN, "with more than one distinct table:", clash)
for i = 1, 3 do local s = series[i] print(s.name, table.concat(s.t, " ")) end
