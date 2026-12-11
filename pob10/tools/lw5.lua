-- Facebreaker Titan real build, body armour -> full Loreweave (base mods + 3 ring mods). Saves xml.
local dir, src, dst = arg[1], arg[2], arg[3]
local B = dofile(dir .. "/blib.lua"); B.init()
local NL = string.char(10)
local f = io.open(src, "rb"); local xml = f:read("*a"); f:close()
loadBuildFromXML(xml, "fb"); B.calc()
build.configTab.input.enemyIsBoss = "Pinnacle"; B.calc()
local function line(tag)
	local o = B.o()
	print(string.format("%s dps %.0f avg %.0f spd %.3f life %d str %d spirit %s fire %s cold %s light %s chaos %s", tag, o.TotalDPS or 0, o.AverageDamage or 0, o.Speed or 0, o.Life or 0, o.Str or 0,
		tostring(o.Spirit), tostring(o.FireResist), tostring(o.ColdResist), tostring(o.LightningResist), tostring(o.ChaosResist)))
end
line("BEFORE")
local base = {
	"Adds 4 to 15 Physical Damage to Attacks",
	"+300 to Accuracy Rating",
	"+30 to maximum Mana",
	"10% increased Rarity of Items found",
	"+5% to Quality of all Skills",
	"Your Maximum Resistances are 78%",
}
local sets = {
	{ "LIFE5_ONLY", {} , true },
	{ "FULL", { "Gain 18% of Damage as Extra Chaos Damage", "You and Allies in your Presence have 14% increased Attack Speed" } },
}
local body = build.itemsTab.slots["Body Armour"]
local last
for _, s in ipairs(sets) do
	local t = { "Rarity: Unique", "Loreweave", "Ornate Ringmail", "Quality: 20" }
	if not s[3] then for _, l in ipairs(base) do t[#t + 1] = l end end
	t[#t + 1] = "Attacks have added Physical damage equal to 5% of maximum Life"
	for _, l in ipairs(s[2]) do t[#t + 1] = l end
	build.itemsTab:CreateDisplayItemFromRaw(table.concat(t, NL))
	local it = build.itemsTab.displayItem
	build.itemsTab:AddDisplayItem()
	if last then build.itemsTab:DeleteItem(last) end
	body:SetSelItemId(it.id); build.itemsTab:PopulateSlots(); B.calc()
	line(s[1])
	for _, ml in ipairs(it.explicitModLines) do print("  MODLINE", ml.line, "extra=" .. tostring(ml.extra)) end
	last = it
end
local out = build:SaveDB("code")
local o = io.open(dst, "wb"); o:write(out); o:close()
print("SAVED", #out)
