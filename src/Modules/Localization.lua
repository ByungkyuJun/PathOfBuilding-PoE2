-- Path of Building
--
-- Module: Localization
-- Display-only translation layer. Text is translated at the moment it is drawn or measured;
-- build data, the modifier parser, calculations and save files stay in English.
-- Needs a SimpleGraphic build that can draw non-ASCII glyphs (see docs/AICoach/PLAN.md, section 11).
-- The hook design follows Hansihoo/poe2_Assistant (MIT); tables are generated from poe2db.tw.
--
local type = type
local pairs = pairs
local ipairs = ipairs
local t_insert = table.insert
local t_concat = table.concat
local s_find = string.find
local s_sub = string.sub

local localization = {
	language = "en",
	enabled = false,
	installed = false,
	exact = { },
	numeric = { },
	patterns = { },
	stats = { exact = 0, numeric = 0, pattern = 0, miss = 0 },
}

local rawDrawString
local rawDrawStringWidth

local CACHE_LIMIT = 30000
local cache = { }
local cacheSize = 0

local missing -- [text] = true, only while missing-string logging is on
local missingPath

-- Splits "+12.5 to (10-20)" into "+# to (#-#)" and { "12.5", "10", "20" }.
-- A number is digits, optional ",digits" groups, optional ".digits". The sign is NOT part of it.
-- tools/gen_locale.py must use the same rule (NUM_RE).
local function splitNumbers(text)
	if not s_find(text, "%d") then
		return text, nil
	end
	local out, values = { }, { }
	local pos, len = 1, #text
	while pos <= len do
		local startPos, endPos = s_find(text, "%d+", pos)
		if not startPos then
			t_insert(out, s_sub(text, pos))
			break
		end
		t_insert(out, s_sub(text, pos, startPos - 1))
		while true do
			local _, groupEnd = s_find(text, "^,%d+", endPos + 1)
			if not groupEnd then
				break
			end
			endPos = groupEnd
		end
		local _, fracEnd = s_find(text, "^%.%d+", endPos + 1)
		if fracEnd then
			endPos = fracEnd
		end
		t_insert(values, s_sub(text, startPos, endPos))
		t_insert(out, "#")
		pos = endPos + 1
	end
	return t_concat(out), values
end
localization.SplitNumbers = splitNumbers

local function stripEscapes(text)
	return (text:gsub("%^x%x%x%x%x%x%x", ""):gsub("%^%d", ""))
end

local function leadingEscapes(text)
	local pos = 1
	while true do
		local _, endPos = s_find(text, "^%^x%x%x%x%x%x%x", pos)
		if not endPos then
			_, endPos = s_find(text, "^%^%d", pos)
		end
		if not endPos then
			break
		end
		pos = endPos + 1
	end
	return s_sub(text, 1, pos - 1), s_sub(text, pos)
end

local function translateNumeric(text)
	local key, values = splitNumbers(text)
	if not values then
		return
	end
	local entry = localization.numeric[key]
	if not entry then
		return
	end
	local order = entry.values
	local used = 0
	return (entry.replace:gsub("#", function()
		used = used + 1
		return values[order and order[used] or used] or "#"
	end))
end

local function translatePlain(text)
	local translated = localization.exact[text]
	if translated then
		localization.stats.exact = localization.stats.exact + 1
		return translated
	end
	translated = translateNumeric(text)
	if translated then
		localization.stats.numeric = localization.stats.numeric + 1
		return translated
	end
	for _, rule in ipairs(localization.patterns) do
		if rule.tr then
			-- Captures are themselves looked up (skill names, item names) before being put back.
			local caps = { text:match(rule[1]) }
			if caps[1] then
				for index, cap in ipairs(caps) do
					caps[index] = localization.exact[cap] or translateNumeric(cap) or cap
				end
				localization.stats.pattern = localization.stats.pattern + 1
				return (rule[2]:gsub("%%(%d)", function(index)
					return caps[tonumber(index)] or ""
				end))
			end
		else
			local replaced, count = text:gsub(rule[1], rule[2], 1)
			if count > 0 then
				localization.stats.pattern = localization.stats.pattern + 1
				return replaced
			end
		end
	end
end

local function translateLine(line)
	if line == "" then
		return line
	end
	local translated = translatePlain(line)
	if translated then
		return translated
	end
	-- "^7Text", "^xFFFFFFText": keep the leading colour codes, translate the rest.
	local prefix, rest = leadingEscapes(line)
	if prefix ~= "" then
		translated = translatePlain(rest)
		if translated then
			return prefix .. translated
		end
	end
	-- Colour codes in the middle of the line: look the line up without them.
	if s_find(rest, "^", 1, true) then
		translated = translatePlain(stripEscapes(rest))
		if translated then
			return prefix .. translated
		end
	end
	-- PoB data sometimes carries trailing spaces ("Melee Damage ").
	local trimmed = rest:match("^(.-)%s+$")
	if trimmed and trimmed ~= "" then
		translated = translatePlain(trimmed)
		if translated then
			return prefix .. translated
		end
	end
	-- "Label:" / "Label: " forms of a known label.
	local body, tail = rest:match("^(.-)(:%s*)$")
	if body and body ~= "" then
		translated = translatePlain(body)
		if translated then
			return prefix .. translated .. tail
		end
	end
	localization.stats.miss = localization.stats.miss + 1
	if missing and not missing[rest] and s_find(rest, "%a%a%a") then
		missing[rest] = true
	end
	return line
end

function localization.Translate(text)
	if not localization.enabled or type(text) ~= "string" then
		return text
	end
	local cached = cache[text]
	if cached ~= nil then
		return cached
	end
	local translated
	if s_find(text, "[\128-\255]") then
		-- Already non-ASCII (user text, Korean UI): leave it alone.
		translated = text
	elseif s_find(text, "\n", 1, true) then
		translated = translateLine(text)
		if translated == text then
			translated = text:gsub("[^\n]+", translateLine)
		end
	else
		translated = translateLine(text)
	end
	if cacheSize >= CACHE_LIMIT then
		cache = { }
		cacheSize = 0
	end
	cache[text] = translated
	cacheSize = cacheSize + 1
	return translated
end

local function mergeLocale(locale, name)
	if type(locale) ~= "table" then
		return 0, 0
	end
	local exactCount, numericCount = 0, 0
	for source, translated in pairs(locale.exact or { }) do
		localization.exact[source] = translated
		exactCount = exactCount + 1
	end
	for source, entry in pairs(locale.numeric or { }) do
		localization.numeric[source] = type(entry) == "string" and { replace = entry } or entry
		numericCount = numericCount + 1
	end
	for _, rule in ipairs(locale.patterns or { }) do
		t_insert(localization.patterns, rule)
	end
	if ConPrintf then
		ConPrintf("[Localization] loaded %s: exact=%d numeric=%d patterns=%d", name, exactCount, numericCount, #(locale.patterns or { }))
	end
	return exactCount, numericCount
end

-- Later files win: Claude's fill-ins first, then official poe2db data over them, then the
-- hand-written UI strings, and the user's own fixes last.
local function loadLocale(language)
	for _, suffix in ipairs({ "_claude_generated", "_poe2db_generated", "", "_user" }) do
		local name = "Modules/Localization/" .. language .. suffix
		local file = io.open((GetScriptPath and GetScriptPath() or ".") .. "/" .. name .. ".lua", "r")
		if file then
			file:close()
			local ok, locale = pcall(LoadModule, name)
			if ok then
				mergeLocale(locale, name)
			elseif ConPrintf then
				ConPrintf("[Localization] FAILED to load %s: %s", name, tostring(locale))
			end
		elseif ConPrintf then
			ConPrintf("[Localization] not found: %s", name)
		end
	end
end

function localization.SetEnabled(enabled)
	localization.enabled = enabled and true or false
	cache = { }
	cacheSize = 0
end

---Writes every string that was drawn but not translated (only when POB_KO_LOGMISSING names a file).
function localization.DumpMissing()
	if not (missing and missingPath) then
		return
	end
	local list = { }
	for text in pairs(missing) do
		t_insert(list, text)
	end
	table.sort(list)
	local file = io.open(missingPath, "w")
	if file then
		file:write(t_concat(list, "\n"), "\n")
		file:close()
	end
	return #list
end

function localization.Install(options)
	options = options or { }
	localization.language = options.language or localization.language
	localization.enabled = options.enabled ~= false
	if not localization.localeLoaded then
		loadLocale(localization.language)
		localization.localeLoaded = true
	end
	missingPath = os.getenv("POB_KO_LOGMISSING")
	if missingPath and missingPath ~= "" then
		missing = { }
	end
	if localization.installed then
		return localization
	end

	rawDrawString = DrawString
	rawDrawStringWidth = DrawStringWidth

	-- Tooltips and popups wrap long lines BEFORE drawing them (main:WrapString), so the pieces would
	-- never match a table entry. Translate the whole line first, then let PoB wrap the Korean text.
	-- `main` does not exist yet when this module is installed, so the hook is attached on first use.
	local function hookWrap()
		local mainObject = rawget(_G, "main")
		if type(mainObject) == "table" and type(mainObject.WrapString) == "function" then
			local rawWrap = mainObject.WrapString
			mainObject.WrapString = function(self, str, height, width)
				return rawWrap(self, localization.Translate(str), height, width)
			end
			localization.wrapHooked = true
			if ConPrintf then
				ConPrintf("[Localization] main:WrapString hooked")
			end
		end
	end

	function DrawString(left, top, align, height, font, text)
		if not localization.wrapHooked then
			hookWrap()
		end
		return rawDrawString(left, top, align, height, font, localization.Translate(text))
	end

	-- Measured with the translated text so labels, buttons and tooltips size to what is drawn.
	-- DrawStringCursorIndex is left alone: edit fields hold the user's own text.
	function DrawStringWidth(height, font, text)
		return rawDrawStringWidth(height, font, localization.Translate(text))
	end

	_G.Localization = localization
	localization.installed = true
	if ConPrintf then
		ConPrintf("[Localization] installed language=%s enabled=%s", localization.language, tostring(localization.enabled))
	end
	return localization
end

return localization
