# CLAUDE.md

UE4SS Lua mods for **Incursion Red River** (UE 5.6, Steam, no anti-cheat).

## Layout

- `likhos-<name>/`: one mod, with `mod.txt`, `Scripts/` and `README.md`. Only `main.lua`, `config.lua` and the gitignored `config_local.lua` sit at the root of `Scripts/`. Every other module lives in a domain folder under it and is required by its dotted path, e.g. `require("actions.devices")`.
  A mod's `README.bbcode` (gitignored) is regenerated from `README.md` before publishing. Never edit it; edit `README.md` only.
- `lib/`: Lua modules shared by every Lua mod (`log`, `util`, `guid`, `hook`). `build.ps1` and `publish.ps1` copy them into each mod's `Scripts/lib/`, required as `require("lib.log")`, so a mod never has its own `Scripts/lib/` folder. Each mod names itself for log lines with `log.setup("<Name>", config.log_level)`.
- A pak mod (`likhos-rebalance`, `likhos-rearmed`, `likhos-refill`, `likhos-tacmed`) has `pak=` in `mod.txt`. Details are in `.claude/rules/pak-mods.md`.
- `tools/`: one folder per repo tool (`build/`, `publish/`, `pak/`, `gunsmith/`, `clear-keybinds/`), each holding the script and its configs. The scripts resolve paths from their own location, so they run from any directory. The tools `pak.ps1` downloads (`repak/`, `UAssetGUI/`) and local backups in `tools/` are gitignored.
- `docs/solutions/`: solution docs written by the solarch skill, one per piece of work, each holding its design and its own recon.

## Do not fabricate game internals

Class names, UFunction names and property paths must come from a UE4SS dump, Live View or the cooked assets. Findings that hold beyond one piece of work live in `docs/modding-findings.md`, each checked against a stated game version. Read it before work that touches game internals. A solution doc keeps the recon its own work rests on, but it is not a discovery document: don't mine solution docs for game internals or cite one as a finding's source. If a name is unknown, leave the `TODO_` placeholder and say so. A plausible-looking wrong name costs hours of debugging.

## Commands

Behavior details, config files and further switches are in `tools/CLAUDE.md`. Read it before running a tool with anything beyond the commands below.

### tools/build/build.ps1

```powershell
.\tools\build\build.ps1                          # build and deploy every mod folder that has mod.txt
.\tools\build\build.ps1 likhos-point-and-shoot   # one mod
.\tools\build\build.ps1 likhos-point-and-shoot,likhos-rearmed   # several mods
```

### tools/publish/publish.ps1

```powershell
.\tools\publish\publish.ps1 likhos-point-and-shoot -DryRun   # pack dist\<mod>.zip, print the Nexus requests, upload nothing
.\tools\publish\publish.ps1 likhos-point-and-shoot           # pack and upload as a new version of the mod's Nexus file
```

Publishes the version currently in `mod.txt`. It does not bump it. Run `build.ps1` first.

### tools/gunsmith/gunsmith.ps1

Use it to check weapon and attachment balance: it prints each weapon's lowest-recoil build (loud and suppressed) and best-ergonomics build, with a pak mod's edits applied.

```powershell
.\tools\gunsmith\gunsmith.ps1                        # every weapon with likhos-rebalance's edits
```

### tools/clear-keybinds/clear-keybinds.ps1

Use it when a mod key mapping is renamed or removed, when a saved key mapping needs to go, or when a key, including a default one, needs clearing. It edits `EnhancedInputUserSettings.sav` directly and backs it up first. Run it without switches to list first and tell the user what it would remove. The game must be closed.

```powershell
.\tools\clear-keybinds\clear-keybinds.ps1                        # list saved mappings, mark unused Likhos* ones, then the game defaults not overridden
```

## Mod version

`mod.txt` holds `version="major.minor.patch"`.

- Patch is the build number. `build.ps1` increments it on every build of a changed mod. Never reset it and never edit it by hand.
- A new feature bumps minor by 1 by hand in `mod.txt`, keeping the patch number as is: `1.1.32` becomes `1.2.32`. A fix for a vanilla game bug counts as a new feature. Fixes and tweaks to the mod's own behavior leave minor alone.
- Major changes only when the user asks.

## Changelog

- New entries go under a `# Unreleased` heading at the top of the mod's `CHANGELOG.md`, never under a version number. Every debug build bumps the patch, so a number written during work goes stale.
- Before publishing, rename `# Unreleased` to the version in `mod.txt` after the last build. `publish.ps1` refuses a heading that is not a bare version, so an unrenamed `# Unreleased` stops the publish.

## Game version

The human readable game version, used in changelog entries (`1.4.0.4`), is `ProjectVersion` in the game's `DefaultGame.ini` inside `pakchunk0`. The exe carries no version.

```powershell
.\tools\repak\repak.exe get "<game dir>\Test_C\Content\Paks\pakchunk0-Windows.pak" Test_C/Config/DefaultGame.ini | Select-String ProjectVersion
```

The game's patch notes are online at https://pompeiic.github.io/irr-patch-notes/patches.json, newest build first. Each entry has the build, date, title, notes in markdown and flags for the saves the patch wipes. The URL is `PatchManifestURL` in the same `DefaultGame.ini`.

## Local config

A mod's `Scripts/config.lua` holds the shipped defaults. Personal settings go in `Scripts/config_local.lua` beside it, a gitignored table of only the keys to override, which `util.load_config()` writes over `config.lua`'s. Build deploys it and publish leaves it out of the zip. A `nil` there can't clear a default, so use `false`.

## Log level

A mod's `Scripts/config.lua` is committed with `log_level = "info"`. For a test in game set `"debug"` in `config_local.lua` instead, unless the user asks to commit another level.

