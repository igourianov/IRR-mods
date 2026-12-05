# Likho's Rebalance as an IRR Mod Merger mod

## Intent

Likho's Rebalance ships its edits as IRR Mod Merger input instead of whole replaced game files, so it coexists with other mods that edit the same item definitions or add gameplay tags, and a game patch that leaves the edited values in place doesn't break it.

## Constraints and assumptions

- The merger's input format and what is known of its behavior are in `docs/modding-findings.md`, IRR Mod Merger. Rebalance's edits map onto it as:
	- `stats.json`, `supported.json` and `retarget.json` edit cooked assets the game already has. Each maps onto a jaq filter over that asset's UAssetAPI JSON.
	- `reclass.json` moves weapons to another class by renaming their tags. The merger's tags input only adds tags, so the reclass is not merger input but a tag file of Rebalance's own (see Reclass).
- Tag files, from the 5.6.1 engine source and checked in game on 2026-12-05:
	- The engine loads every ini in `Test_C/Config/Tags/` as a tag source, a file inside a mod pak included. Any file name works, so each mod has its own file and no two mods' tag files replace each other.
	- A tag file is read as a standalone config file, which takes no `+`/`-` line prefixes: a prefixed key is stored with its prefix and never read. A plain repeated `GameplayTagList=` or `GameplayTagRedirects=` line adds an entry.
	- A tag file adds tags and redirects. It cannot remove a tag or a redirect another file declares.
	- A redirect applies at load even while its old tag stays registered, and it takes priority over a tag of the same name (`GameplayTagsManager.cpp:2174`). Redirects are looked up in one hop.
	- An item saved under a reclassed tag loads under the new one, the SVDS from `Dmr.SVDS` to `Dmr.SVD` included.
- Ruled out: removing the old tags through a later layer of the GameplayTags config hierarchy (`Config/Windows/WindowsGameplayTags.ini`, `Config/GeneratedGameplayTags.ini`). The engine fixes those file names, so each is a single slot that conflicts with any other mod using it.
- Rebalance adds no items, so the merger deleting a removed mod's items from the save doesn't touch it.
- The edit lists stay the source of truth. `tools/gunsmith/gunsmith.ps1` reads them.
- A filter must not depend on positions another mod's filter on the same asset can shift: export, import, name map and array indexes are found by name inside the filter, and new names, imports and exports are appended. CombatStims' filters address by fixed index, so the merger itself doesn't stop a positional filter.
- The other pak mods (`likhos-rearmed`, `likhos-refill`, `likhos-tacmed`) and the stages only they use (`clone`, `loadouts`, `loot`, `materials`, the stamina multipliers) keep shipping staged assets. Ruled out of this work.
- Assumptions, unverified:
	1. The merger applies every installed mod's filters for one asset in turn, each to the previous one's output.
	2. The merger parses exports with a usmap, so a filter sees properties as UAssetGUI with `-Parse` shows them. CombatStims' filters edit parsed properties.
	3. UAssetAPI 1.1 in the merger and the UAssetGUI `tools\` uses write the same JSON shape for the assets Rebalance edits.
	4. The merger reads a mod pak in `~mods`. If it only reads `Paks/`, Rebalance installs there under a `pakchunk<N>-<Name>_P.pak` name like CombatStims.
	5. The merger builds its output from the game's current paks, not from a copy bundled per `game_version`.
	6. A jaq filter run locally over UAssetGUI's JSON of the game asset gives the same asset the merger writes.
	7. The old weapon tags staying registered with no item breaks no game code that lists a class's tags. Vendor and gunsmith classes are checked in game, NPC weapon spawns in a raid are not.

## Scope

Owned:

- `tools/pak/pak.ps1`: the reclass, retarget, stats and supported stages.
- `tools/gunsmith/gunsmith.ps1`: how it reads `reclass.json`.
- `tools/build/build.ps1`: packing and installing a merger mod.
- `tools/publish/publish.ps1`: only if the zip layout or install path changes.
- `likhos-rebalance/`: `reclass.json`, `mod.txt`, `README.md`, `CHANGELOG.md`.
- `.claude/rules/pak-mods.md` and `tools/CLAUDE.md`: the description of merger mods.

Context only: the IRR Mod Merger, CombatStims' pak as the format sample, the rest of `tools/gunsmith/`, the other pak mods, `likhos-debug`'s `dbg_tags` probe.

## Solution

### Merger mod

`mod.txt` marks Rebalance as a merger mod. Its pak holds no cooked assets, only merger input:

- `Test_C/Config/jaq.json` listing one filter per edited asset.
- `Test_C/Config/<asset>.jaq` per edited asset: the asset's retarget, supported and stat edits together, as one filter.
- The reclass tag file (see Reclass), which the game reads itself.

The player installs the pak and runs the merger, which writes the edited assets into `pakchunk999-irrmm_P` with every other merger mod's edits.

### Reclass

A pak mod with `reclass.json` ships `Test_C/Config/Tags/<mod folder>.ini`, e.g. `likhos-rebalance.ini`, in place of a whole `DefaultGameplayTags.ini`. Under `[/Script/GameplayTags.GameplayTagsList]` it lists each moved weapon's new tag and a redirect from its old tag to the new one. The old tag stays registered and no item carries it.

A `reclass.json` entry maps a weapon's `<Class>.<Name>` to its new `<Class>`, keeping the name, or to `<Class>.<Name>` for a new name. A new name is needed when the game already redirects the kept name elsewhere, since that redirect would win: the SVDS moves from `SniperRifle.SVDS` to `Dmr.SVD`, because the game redirects `Dmr.SVDS` to `SniperRifle.SVDS`.

`pak.ps1` checks each entry against the game's `DefaultGameplayTags.ini`: the old tag is registered, the new class is a registered tag, and the new tag is neither registered nor the source of a game redirect. The loadouts stage checks its tags against the game's tag list with the reclass applied. gunsmith takes a weapon's class from the class part of the entry.

### pak.ps1

Each of the four stages has two outputs: the staged asset for a plain pak mod, as now, and a filter for a merger mod. Both come from the same edit list entry, so they cannot drift apart.

A filter expresses the edit, not its result:

- Stats: find the `ItemStats` entry by its stat object's class (`U_<Stat>_C`) and set its value and zero flag. `BleedingChance` goes to the `ChanceToWound` stat's effect. A missing `Ergonomics` entry is added with its stat object and three imports appended, copied from the item's `Weight` entry, as the staged path does.
- Supported: find the slot or supported-items object by export name and set its tag container. `from`, `keep`, `remove` and `add` are resolved at build time against the game's lists into the final tag list.
- Retarget: rename the package import and the imports under it, by name.
- Every name a filter introduces is appended to the name map when absent.

The build checks each filter: it runs it with jaq over UAssetGUI's JSON of the game asset, writes the result with UAssetGUI, and requires it to match the staged asset byte for byte. jaq is downloaded into `tools\` like repak and UAssetGUI.

### build.ps1

Packs a merger mod's pak like a plain pak mod's and installs it where the merger reads it (assumption 4). It doesn't run the merger: that needs the player's merger install and the long path setting, and the merger is run by hand to test in game.

### Player-facing result

- README: Rebalance needs the IRR Mod Merger and .NET 8. Install, update and uninstall each end with running the merger, then `ResetVendor` for the Rattler's vendor ammo display. Compatibility doesn't list `DefaultGameplayTags.ini`: Rebalance adds its tags in its own tag file and coexists with mods that replace or merge the main tag list. A mod that moves the same weapons conflicts with it. A mod that replaces a whole edited item definition still overrides Rebalance's edit of it.
- `mod.txt` drops `game_build` once no whole game file is shipped.

## Tradeoffs

- Merger over whole replaced assets: Rebalance stacks with other mods' edits to the same item definitions and survives game patches that don't move the edited values. The cost is that players need the merger and .NET 8 and must rerun it on every install, update and uninstall, and that a patch which does move a value fails at the player's merger run instead of at our build.
- Filters generated by `pak.ps1` over hand-written ones: 214 stat entries stay in `stats.json`, gunsmith keeps reading it, and the byte comparison with the staged path proves each filter. The cost is a second output per stage in an already large script.
- Edit-shaped filters over a diff of the edited JSON: a diff sets values by position and overwrites what another mod changed in the same asset.
- A tag file of its own over a whole `DefaultGameplayTags.ini`: Rebalance no longer conflicts with the merger or any mod that ships or merges the main tag list. The cost is that the 7 old weapon tags stay registered with no item (assumption 7), the tag dictionary co-op peers must share grows by 7, and the SVDS tag gets a new name.

## Open questions

1. Recon of assumptions 1 to 6 needs a full merger run. It stops at the long path check until `LongPathsEnabled` is turned on as admin.
