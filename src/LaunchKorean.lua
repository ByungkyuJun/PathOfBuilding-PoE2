#@ SimpleGraphic
-- Path of Building
--
-- Korean display launcher: installs the display-only translation layer, then runs the normal launcher.
-- Run it with a SimpleGraphic build that has Hangul glyphs:
--   <patched runtime>\Path{space}of{space}Building-PoE2.exe <this folder>\LaunchKorean.lua
-- Set POB_KO_DISABLE=1 to start in English. Set POB_KO_LOGMISSING=<file> to collect untranslated strings.
--
local localization = LoadModule("Modules/Localization")
localization.Install({
	language = "ko",
	enabled = os.getenv("POB_KO_DISABLE") ~= "1",
})

LoadModule("Launch")
