-- Minimal stand-in for busted (not installed here): runs ../spec/System/*_spec.lua from <repo>/src.
-- Only for comparing a baseline checkout with a changed one: prints one line per test.
--   luajit mini_busted.lua <result file> [name filter]
package.path = "../runtime/lua/?.lua;../runtime/lua/?/init.lua;" .. package.path
package.cpath = "../runtime/?.dll;" .. package.cpath
local resultPath, filter = arg[1], arg[2]

local function deepEqual(a, b, seen)
	if a == b then return true end
	if type(a) ~= "table" or type(b) ~= "table" then return false end
	seen = seen or { }
	if seen[a] == b then return true end
	seen[a] = b
	for k, v in pairs(a) do if not deepEqual(v, b[k], seen) then return false end end
	for k in pairs(b) do if a[k] == nil then return false end end
	return true
end

local function show(v)
	if type(v) == "string" then return string.format("%q", #v > 120 and v:sub(1, 120) .. "..." or v) end
	return tostring(v)
end

local checks = {
	equals = function(a, b) return a == b, "expected " .. show(a) .. " got " .. show(b) end,
	same = function(a, b) return deepEqual(a, b), "tables differ: " .. show(a) .. " / " .. show(b) end,
	near = function(a, b, tol) return type(a) == "number" and type(b) == "number" and math.abs(a - b) <= tol, "expected " .. show(a) .. " +-" .. show(tol) .. " got " .. show(b) end,
	["true"] = function(a) return a == true, "expected true got " .. show(a) end,
	["false"] = function(a) return a == false, "expected false got " .. show(a) end,
	truthy = function(a) return a and true or false, "expected truthy got " .. show(a) end,
	falsy = function(a) return not a, "expected falsy got " .. show(a) end,
	["nil"] = function(a) return a == nil, "expected nil got " .. show(a) end,
	table = function(a) return type(a) == "table", "expected table got " .. type(a) end,
	string = function(a) return type(a) == "string", "expected string got " .. type(a) end,
	["function"] = function(a) return type(a) == "function", "expected function got " .. type(a) end,
	matches = function(pattern, text) return type(text) == "string" and text:match(pattern) ~= nil, "no match for " .. show(pattern) .. " in " .. show(text) end,
	error = function(fn, expected)
		local ok, err = pcall(fn)
		if ok then return false, "expected an error" end
		if expected ~= nil and err ~= expected and not (type(err) == "string" and type(expected) == "string" and err:find(expected, 1, true)) then
			return false, "error " .. show(err) .. " is not " .. show(expected)
		end
		return true
	end,
}
checks.equal = checks.equals
checks.errors = checks.error
checks.True, checks.False = checks["true"], checks["false"]

local function chain(words)
	return setmetatable({ }, {
		__index = function(_, key)
			local nextWords = { unpack(words) }
			for word in tostring(key):gmatch("[^_]+") do nextWords[#nextWords + 1] = word end
			return chain(nextWords)
		end,
		__call = function(_, ...)
			if #words == 0 then
				local value, message = ...
				if not value then error(message or "assertion failed!", 2) end
				return ...
			end
			local negate, name = false, nil
			for _, word in ipairs(words) do
				if word == "not" or word == "no" then negate = not negate
				elseif word == "fail" then error("assert.fail", 2)
				elseif checks[word] then name = word end
			end
			if not name then error("mini_busted: unknown assertion " .. table.concat(words, "."), 2) end
			local ok, message = checks[name](...)
			if negate then ok = not ok end
			if not ok then error((negate and "not: " or "") .. tostring(message), 2) end
		end,
	})
end
assert = chain({ })

local results, counts = { }, { pass = 0, fail = 0, skip = 0 }
local stack = { }
local currentFile = ""
local function record(kind, name, detail)
	counts[kind] = counts[kind] + 1
	results[#results + 1] = kind:upper() .. "\t" .. currentFile .. " :: " .. name .. (detail and ("\t" .. tostring(detail):gsub("[\r\n]+", " | "):sub(1, 400)) or "")
end
local function fullName(name)
	local parts = { }
	for _, level in ipairs(stack) do parts[#parts + 1] = level.name end
	parts[#parts + 1] = name
	return table.concat(parts, " / ")
end
function describe(name, body)
	if name:find("#builds", 1, true) then record("skip", fullName(name)) return end
	local level = { name = name, before = { }, after = { }, setup = { }, teardown = { }, broken = nil }
	stack[#stack + 1] = level
	local ok, err = xpcall(body, debug.traceback)
	if ok then
		for _, fn in ipairs(level.teardown) do pcall(fn) end
	else
		record("fail", fullName("(describe body)"), err)
	end
	stack[#stack] = nil
end
context = describe
function before_each(fn) local l = stack[#stack] l.before[#l.before + 1] = fn end
function after_each(fn) local l = stack[#stack] l.after[#l.after + 1] = fn end
function setup(fn)
	local ok, err = xpcall(fn, debug.traceback)
	if not ok then stack[#stack].broken = err end
end
lazy_setup = setup
function teardown(fn) local l = stack[#stack] l.teardown[#l.teardown + 1] = fn end
lazy_teardown = teardown
function pending(name) record("skip", fullName(name)) end
function it(name, body)
	local full = fullName(name)
	if name:find("#builds", 1, true) or (filter and not full:find(filter, 1, true) and not currentFile:find(filter, 1, true)) then record("skip", full) return end
	local ok, err = xpcall(function()
		for _, level in ipairs(stack) do
			if level.broken then error("setup failed: " .. tostring(level.broken), 0) end
			for _, fn in ipairs(level.before) do fn() end
		end
		body()
	end, debug.traceback)
	for i = #stack, 1, -1 do
		for _, fn in ipairs(stack[i].after) do pcall(fn) end
	end
	if ok then record("pass", full) else record("fail", full, err) end
end
test = it

dofile("HeadlessWrapper.lua")

local files = { }
local listing = io.popen('dir /b "..\\spec\\System\\*_spec.lua"')
for line in listing:lines() do files[#files + 1] = (line:gsub("%s+$", "")) end
listing:close()
table.sort(files)
for _, file in ipairs(files) do
	currentFile = file
	local chunk, err = loadfile("../spec/System/" .. file)
	if not chunk then
		record("fail", "(load)", err)
	else
		local ok, runErr = xpcall(chunk, debug.traceback)
		if not ok then record("fail", "(file body)", runErr) end
	end
	io.stderr:write(string.format("%-40s pass=%d fail=%d skip=%d\n", file, counts.pass, counts.fail, counts.skip))
end
local out = io.open(resultPath, "w")
out:write(table.concat(results, "\n"), "\n")
out:close()
print(string.format("[result] pass=%d fail=%d skip=%d files=%d", counts.pass, counts.fail, counts.skip, #files))
