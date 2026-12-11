-- minimal busted stand-in: luajit minibusted.lua <spec files...>  (cwd = src)
package.path = "../runtime/lua/?.lua;../runtime/lua/?/init.lua;" .. package.path
package.cpath = "../runtime/?.dll;" .. package.cpath
local realAssert = assert
local A = setmetatable({}, { __call = function(_, v, msg) if not v then error(msg or "assertion failed", 2) end return v end })
local function eq(e, a, msg) if e ~= a then error((msg and (msg .. ": ") or "") .. "expected " .. tostring(e) .. ", got " .. tostring(a), 2) end end
A.True = function(v, msg) if v ~= true then error(msg or ("expected true, got " .. tostring(v)), 2) end end
A.False = function(v, msg) if v ~= false then error(msg or ("expected false, got " .. tostring(v)), 2) end end
A.is_true, A.is_false = A.True, A.False
A.is_nil = function(v, msg) if v ~= nil then error(msg or ("expected nil, got " .. tostring(v)), 2) end end
A.is_not_nil = function(v, msg) if v == nil then error(msg or "expected non-nil", 2) end end
A.are = { equals = eq, equal = eq }
A.equals = eq
assert = A
local specs = {} for i = 1, #arg do specs[i] = arg[i] end
dofile("HeadlessWrapper.lua")
local stack, pass, fail = {}, 0, 0
function describe(name, fn) local lvl = { name = name, before = {} }; stack[#stack + 1] = lvl; fn(); stack[#stack] = nil end
function before_each(fn) local l = stack[#stack]; l.before[#l.before + 1] = fn end
function teardown() end
function after_each() end
function it(name, fn)
	local full = {}
	for _, l in ipairs(stack) do full[#full + 1] = l.name end
	full[#full + 1] = name
	local ok, err = xpcall(function() for _, l in ipairs(stack) do for _, b in ipairs(l.before) do b() end end; fn() end, debug.traceback)
	if ok then pass = pass + 1; print("PASS  " .. table.concat(full, " / ")) else fail = fail + 1; print("FAIL  " .. table.concat(full, " / ") .. "\n      " .. tostring(err):gsub("\n", "\n      "):sub(1, 900)) end
end
for i = 1, #specs do dofile(specs[i]) end
print(string.format("\n%d passed, %d failed", pass, fail))
os.exit(fail == 0 and 0 or 1)
