-- gw.lua <tools> <xml> : why gear-gen 1.0c finds no usable weapon — evaluate trial weapons through the misc calculator
local B = dofile(arg[1] .. "/blib.lua"); B.init()
local fh = io.open(arg[2], "rb"); local x = fh:read("*a"); fh:close()
loadBuildFromXML(x, "g"); B.calc()
local calc = build.calcsTab:GetMiscCalculator()
local o0 = calc({}, true)
print("as loaded: FullDPS", o0.FullDPS, "CombinedDPS", o0.CombinedDPS)
local oE = calc({ repSlotName = "Weapon 1", repItem = nil }, true)
print("Weapon 1 empty: FullDPS", oE.FullDPS)
local function try(tag, lines)
	local ok, item = pcall(function() local it = new("Item"):Item(table.concat(lines, "\n")); return it end)
	if not ok then print(tag, "ITEMERR", item) return end
	local ok2, o = pcall(calc, { repSlotName = "Weapon 1", repItem = item }, true)
	print(tag, "base", item.base and item.base.type, "valid", build.itemsTab:IsItemValidForSlot(item, "Weapon 1"), ok2 and ("FullDPS " .. tostring(o.FullDPS)) or ("CALCERR " .. tostring(o)))
end
try("normal", { "Rarity: NORMAL", "Runeforged Forge Maul" })
try("rare", { "Rarity: RARE", "Gear Gen", "Runeforged Forge Maul", "Item Level: 68", "Crafted: true" })
try("rare+q", { "Rarity: RARE", "Gear Gen", "Runeforged Forge Maul", "Item Level: 68", "Quality: 20", "Crafted: true" })
try("rare+sock", { "Rarity: RARE", "Gear Gen", "Runeforged Forge Maul", "Item Level: 68", "Quality: 20", "Sockets: S S", "Rune: None", "Rune: None", "Crafted: true" })
-- emulate gear-gen STRIP: unequip Weapon 1, rebuild calculator, then trial
build.itemsTab.slots["Weapon 1"]:SetSelItemId(0); build.itemsTab:PopulateSlots(); build.buildFlag = true; B.calc()
calc = build.calcsTab:GetMiscCalculator()
print("after strip: FullDPS", calc({}, true).FullDPS)
local g = build.skillsTab.socketGroupList[1]
print("group1 displaySkillList", #(g.displaySkillList or {}), "mainActiveSkill", g.mainActiveSkill, "includeInFullDPS", tostring(g.includeInFullDPS))
for i, sk in ipairs(g.displaySkillList or {}) do print("  disp", i, sk.activeEffect.grantedEffect.name, "disable", tostring(sk.disableReason)) end
try("normal(after strip)", { "Rarity: NORMAL", "Runeforged Forge Maul" })
try("rare+sock(after strip)", { "Rarity: RARE", "Gear Gen", "Runeforged Forge Maul", "Item Level: 68", "Quality: 20", "Sockets: S S", "Rune: None", "Rune: None", "Crafted: true" })
