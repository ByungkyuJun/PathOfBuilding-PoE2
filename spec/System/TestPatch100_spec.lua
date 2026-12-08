describe("TestPatch100", function()
	before_each(function()
		newBuild()
	end)

	local function recalc()
		build.configTab:BuildModList()
		runCallback("OnFrame")
		build.buildFlag = true
		runCallback("OnFrame")
		return build.calcsTab.mainOutput, build.calcsTab.mainEnv
	end

	it("uses the 1.0.0 base values", function()
		assert.are.equals(4, data.misc.PoisonDurationBase)
		assert.are.equals(5, data.misc.IgniteDurationBase)
		assert.are.near(0.3, data.misc.BleedPercentBase, 1e-9)
		assert.are.equals(5, data.misc.BleedDurationBase)
		assert.are.equals(8, data.misc.EnemyBleedDurationBase)
		assert.are.equals(20, data.gameConstants["ImpaleMaximumStacks"])
		assert.are.equals(7.5, data.misc.MinionRevivalTimeBase)
		assert.are.equals(15, data.misc.CompanionRevivalTimeBase)
	end)

	it("caps Charm Slots at 6 and shows the extra slots only when the build has them", function()
		local _, env = recalc()
		assert.is_false(build.itemsTab.slots["Charm 4"].shown())

		build.configTab.input.customMods = "+5 Charm Slots"
		recalc()
		assert.is_true(build.itemsTab.slots["Charm 5"].shown())
		assert.is_false(build.itemsTab.slots["Charm 6"].shown())

		build.configTab.input.customMods = "+9 Charm Slots"
		local output = recalc()
		assert.are.equals(6, output.EmptyCharms)
	end)

	it("uses a charm equipped in the fifth slot and keeps it through save and load", function()
		build.configTab.input.customMods = "+5 Charm Slots"
		local item = new("Item"):Item("Rarity: MAGIC\nThawing Charm\nThawing Charm")
		build.itemsTab:AddItem(item, true)
		build.itemsTab.slots["Charm 5"]:SetSelItemId(item.id)
		build.itemsTab.activeItemSet["Charm 5"].active = true
		build.itemsTab.slots["Charm 5"].active = true
		local output, env = recalc()
		assert.is_true(env.charms[item])
		assert.are.equals(4, output.EmptyCharms)

		loadBuildFromXML(build:SaveDB("Charm slots"), "Charm slots")
		assert.is_true(build.itemsTab.slots["Charm 5"].selItemId ~= 0)
	end)

	it("adds Critical Weakness after increases, 1% per stack up to 10 stacks", function()
		build.configTab.input.customMods = "Inflicts Critical Weakness on Hit\n100% increased Critical Hit Chance"
		local before = recalc().PreEffectiveCritChance

		build.configTab.input.conditionEnemyCriticalWeakness = true
		build.configTab.input.enemyCriticalWeaknessStacks = 4
		assert.are.near(before + 4, recalc().PreEffectiveCritChance, 0.011)

		build.configTab.input.enemyCriticalWeaknessStacks = 25
		assert.are.near(before + 10, recalc().PreEffectiveCritChance, 0.011)
	end)

	it("makes Fully Broken Armour cause 25% increased Physical Damage taken from Hits", function()
		build.configTab.input.customMods = "Break Armour equal to 10% of Hit Damage dealt"
		build.configTab.input.conditionEnemyArmourBroken = true
		local _, env = recalc()
		assert.are.equals(25, env.enemyDB:Sum("INC", { flags = ModFlag.Hit }, "PhysicalDamageTaken"))
	end)

	it("uses level tables rebuilt from the 1.0.0 skill damage ranges", function()
		local explosion = data.skills["GlacialLancePlayer"].statSets[2].levels
		assert.are.equals(3.14, explosion[7].baseMultiplier)
		assert.are.equals(7.55, explosion[20].baseMultiplier)
		local twister = data.skills["TwisterPlayer"].levels
		assert.are.equals(0.65, twister[1].baseMultiplier)
		assert.are.equals(1.71, twister[20].baseMultiplier)
		local detonation = data.skills["StormLancePlayer"].statSets[4].levels
		assert.are.equals(1.89, detonation[5].baseMultiplier)
		assert.are.equals(5.31, detonation[20].baseMultiplier)
	end)

	it("uses the 1.0.0 rune values", function()
		local runes = data.itemMods.Runes
		assert.are.equals("Gain 18% of Damage as Extra Fire Damage", runes["Perfect Desert Rune"].wand[1])
		assert.are.equals("Gain 12% of Damage as Extra Cold Damage", runes["Lesser Glacial Rune"].staff[1])
		assert.are.equals("Gain 14% of Damage as Extra Lightning Damage", runes["Storm Rune"].wand[1])
		assert.are.equals("60% increased Spell Damage", runes["Perfect Iron Rune"].wand[1])
		assert.are.equals("Leeches 8% of Physical Damage as Life", runes["Perfect Body Rune"].weapon[1])
		assert.are.equals("+90 to maximum Life", runes["Perfect Body Rune"].armour[1])
		assert.are.equals("Leeches 5% of Physical Damage as Mana", runes["Lesser Mind Rune"].weapon[1])
		assert.are.equals("+140 to Stun Threshold", runes["Perfect Stone Rune"].armour[1])
		assert.are.equals("+140 to Ailment Threshold", runes["Perfect Stone Rune"].armour[2])
		assert.are.equals(5, data.itemBases["Runeforged Sturdy Crossbow"].weapon.CritChanceBase)
		assert.are.equals(13, data.itemBases["Gothic Quarterstaff"].weapon.CritChanceBase)
	end)
end)
