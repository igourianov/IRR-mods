# Likho's Refill

## Intent

Move the in-raid loot changes out of Likho's Rearmed (ammo box) and Likho's TacMed (med boxes) into one pak mod of their own, Likho's Refill. Rearmed keeps only the NPC loadouts and TacMed only the adrenaline stamina boost, so a player can take the loot changes without the other two or the other way round.

## Constraints and assumptions

- Neither Rearmed 3.0 nor TacMed has been published with the loot split. Both changelogs still hold only `# Unreleased`, so moving the loot needs no migration note beyond the release notes those entries already are.
- The loot edits themselves are not redesigned. Refill ships the same values Rearmed and TacMed ship today.
- Ruled out: shipping the loot edits as IRR Mod Merger input (jaq filters over the presets) instead of whole replaced presets. It would avoid conflicts with other loot mods, but how a merger mod combines with a pak that ships whole assets is still unknown (`docs/modding-findings.md`, IRR Mod Merger), and it is a separate piece of work.
- Ruled out: a Nexus entry for Refill in `tools/publish/publish.config.json`. Its first file is uploaded on the Nexus site by hand, and its `file_id` is added then.
- Assumption, unverified: `tools/pak/pak.ps1` and `build.ps1` build a pak mod whose only edit list is `loot.json`. The earlier Refill folder (commit `bf5ac85`) was built that way, but the pak tool has changed since.

## Scope

Owned:

- `likhos-refill/`: `mod.txt`, `loot.json`, `README.md`, `CHANGELOG.md`.
- `likhos-rearmed/`: `loot.json`, `README.md`, `CHANGELOG.md`.
- `likhos-tacmed/`: `loot.json`, `README.md`, `CHANGELOG.md`.
- The mod lists that name every pak mod: the pak mod line in `CLAUDE.md`, the `paths` of `.claude/rules/pak-mods.md` and the mod table in the root `README.md`.

Context only: `tools/pak/pak.ps1` and `tools/build/build.ps1`, which stage, pack and install the pak.

## Solution

### likhos-refill

A pak mod laid out like TacMed.

- `mod.txt`: version 1.0, `pak="likhos_refill_P.pak"`, and the `[game]` section with the same `game_build`, `engine_version` and comment as TacMed's.
- `loot.json`: the loot preset edits of all three containers.
  - `DA_LootContainer_AmmoBox`: no count curve, 2 to 5 generated items, ammunition stacks of 30 to 90 rounds and tier 1 rarity weight 0.65.
  - `DA_LootContainer_MedBox_01` and `_02`: nylon and polyester fabric spawn weight 0.
- `README.md`: title, one line saying in-raid ammo boxes hold more and better ammo and med boxes hold only medical items, then the Ammo boxes section as Rearmed's README words it now, the Med boxes section as TacMed's README words it now, and Installation, Uninstall and Compatibility sections in the same form as the other pak mods, naming `likhos_refill_P.pak` and the three presets.
- `CHANGELOG.md`: `# Unreleased` with one entry saying the mod is split from Likho's Rearmed and Likho's TacMed and holds the ammo box and med box loot.

### likhos-rearmed

Holds the NPC loadouts only.

- No `loot.json`.
- `README.md`: the description line names the faction weapons only. No Ammo boxes section. Compatibility names the eleven loadout presets only.
- `CHANGELOG.md`: the `# Unreleased` entry lists the split into Likho's Rebalance (weapon classes, recoil and ergonomics, ammo changes), Likho's TacMed (adrenaline stamina boost) and Likho's Refill (ammo box and med box loot), with Rearmed holding the NPC loadouts.

### likhos-tacmed

Holds the adrenaline stamina boost only.

- No `loot.json`.
- `README.md`: the description line names the adrenaline injector only. No Med boxes section. Compatibility names `ID_Adrenaline_Injector` only.
- `CHANGELOG.md`: unchanged, `# Unreleased` with "split from Likho's Rearmed".

### Mod lists

- `CLAUDE.md` and `.claude/rules/pak-mods.md` list `likhos-refill` with the other pak mods, so the pak rules load for its files.
- The root `README.md` table has a `likhos-refill` row (Likho's Refill: in-raid ammo box and med box loot, pak mod), and the Rearmed and TacMed rows no longer mention loot.

### Result

`.\tools\build\build.ps1 likhos-refill likhos-rearmed likhos-tacmed` installs three paks into `Content\Paks\~mods`. In game, with all three installed, ammo boxes and med boxes behave as they do now. With only Refill installed, the boxes keep the changes and NPC loadouts and adrenaline are vanilla. With Rearmed and TacMed installed without Refill, the boxes are vanilla.

## Tradeoffs

- One more pak to install, and a player who updates Rearmed or TacMed without adding Refill silently loses the loot changes. Bought with: each mod replaces only the assets its theme needs, so a player can pair Rearmed or TacMed with another loot mod without a conflict.
- Refill replaces three whole presets, like the current mods, so it conflicts with any other mod that replaces them and needs a rebuild after every game patch that changes them.
