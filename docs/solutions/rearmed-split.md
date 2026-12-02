# Rearmed split

## Intent

Split Likho's Rearmed into separate thematic pak mods, so players can install each theme on its own:

- **Likho's Rebalance**: weapon classification, weapon and attachment recoil and ergonomics, the Rattler 300 BLK rechamber and the 7.62x39 HP bleed chance.
- **Likho's Rearmed**: NPC loadouts only. It keeps its folder, pak name and Nexus page.
- **Likho's Refill**: in-raid ammo box and med box loot.
- **Likho's TacMed**: the adrenaline injector's stamina boost.

## Constraints and assumptions

- A mod pak replaces whole files. Two paks that ship the same asset or `DefaultGameplayTags.ini` conflict, and only one pak's copy is used. The four mods' asset sets are disjoint, so the mods load in any order and in any combination:
  - Rebalance: `DefaultGameplayTags.ini`, the weapon and attachment `ID_*` definitions in its `stats.json`, `ID_Sig_Sauer_MCX_Rattler`, `DA_Sig_Sauer_MCX_Rattler` and `ID_762x39_HP`.
  - Rearmed: the 11 `DA_Inventory_AI_*` presets.
  - Refill: `DA_LootContainer_AmmoBox`, `DA_LootContainer_MedBox_01` and `DA_LootContainer_MedBox_02`.
  - TacMed: `ID_Adrenaline_Injector`.
- The Rattler rechamber and the Rattler's recoil and ergonomics stats both edit `ID_Sig_Sauer_MCX_Rattler`, so they stay in one mod.
- Rearmed's loadouts name every weapon by its vanilla tag, e.g. `Rifle.AKS-74U`, `SniperRifle.SVDS`, `Dmr.SKS`. Rearmed works without Rebalance, and Rebalance's tag redirects remap those tags when it is installed.
  - Unverified: the redirects reach the weapon weight map keys of cooked NPC presets. `docs/modding-findings.md` says redirects reach every cooked asset. An earlier design (`npc-weapon-pools.md`) assumed they might not, and avoided depending on them. Checked in game with Rebalance and Rearmed both installed: IGC patrols spawn the AKS-74U, IGC snipers the SVDS and VSS, VLF guards the SKS and VLF snipers the FAL. If the redirects don't reach the presets, these weapons drop out of NPC pools when Rebalance is installed, and the design goes back to a hard dependency on Rebalance.
- Ruled out: Rearmed depending on Rebalance and writing the reclassed tags. Rearmed couldn't be installed alone, and `pak.ps1` would need to read another mod's `reclass.json`.
- Existing saves hold weapons under the reclassed tags. A player who updates Rearmed without installing Rebalance gets the same result as uninstalling Rearmed today: stash items go back to their vanilla class, caliber and stats, as the current Rearmed README states.
- Only Rebalance changes item tags, so the co-op requirement that every player has the same version applies to Rebalance.
- Nexus pages for Rebalance, Refill and TacMed are created by the user by hand. Their `mod_id` and `file_id` go into `publish.config.json` once the pages exist. Until then, those mods build but can't be published.
- Solution docs that mention Rearmed as the owner of balance, loot or adrenaline stay as written.

## Scope

Owned:

- `likhos-rearmed/`: `mod.txt`, `loadouts.json`, `README.md` and `CHANGELOG.md`. Its other edit lists go.
- `likhos-rebalance/`, `likhos-refill/`, `likhos-tacmed/`: new mod folders.
- `tools/publish/publish.config.json`: entries for the new mods, once their Nexus IDs exist.
- `tools/gunsmith/gunsmith.ps1`: its default mod and help text.
- `tools/pak/pak.ps1`: the loadouts stage's comment on tags. Its behavior stays the same.
- The lines in `CLAUDE.md`, `README.md` (the mod table) and `docs/modding-findings.md` that name Rearmed as the pak mod example, the reclass owner or gunsmith's default.

Context only: `tools/build/build.ps1` and `tools/publish/publish.ps1`. They already handle any number of pak mods, each with only some edit lists.

## Solution

### Mod folders

Each mod is a pak mod laid out like the current `likhos-rearmed`. Its `mod.txt` names its pak, and its `[game]` section carries the current `game_build` and `engine_version` with Rearmed's comment.

| Mod | Folder | Pak | Edit lists |
|---|---|---|---|
| Likho's Rebalance | `likhos-rebalance` | `likhos_rebalance_P.pak` | `reclass.json`, `retarget.json`, `supported.json`, `stats.json` |
| Likho's Rearmed | `likhos-rearmed` | `likhos_rearmed_P.pak` | `loadouts.json` |
| Likho's Refill | `likhos-refill` | `likhos_refill_P.pak` | `loot.json` |
| Likho's TacMed | `likhos-tacmed` | `likhos_tacmed_P.pak` | `stats.json` |

- Rebalance's `reclass.json`, `retarget.json` and `supported.json` are Rearmed's current files. Its `stats.json` is Rearmed's current one without `ID_Adrenaline_Injector`.
- TacMed's `stats.json` holds the `ID_Adrenaline_Injector` entry only.
- Refill's `loot.json` is Rearmed's current one.
- Rearmed's `loadouts.json` gives each preset the same weapons and weights as now. Pool keys and selections use vanilla tags, so a weapon Rebalance moves is selected by name where the current file selects it by its new class.
- The new mods start at version `1.0.0`.
- Rearmed's major version goes up by one with minor reset to 0, keeping the patch number: `2.2.108` becomes `3.0.108`.

### READMEs

Each README follows Rearmed's current structure: an intro line, the feature sections, Installation, Uninstall, Compatibility with the replaced files, and Known issues where any apply. Each mod's feature sections are Rearmed's current sections for its theme:

- Rebalance: Classification, Caliber/Ammo, Recoil and ergonomics. Known issues: co-op version requirement, the Rattler vendor ammo count, misnamed devices and stacked muzzle device ergonomics.
- Rearmed: NPC loadouts. It names the moved weapons by their Rebalance class or vanilla class as fits, and says the loadouts work with or without Rebalance. A short note says the balance, loot and adrenaline changes moved to Rebalance, Refill and TacMed.
- Refill: Ammo boxes and the med box part of Medical balance.
- TacMed: the adrenaline part of Medical balance.

### Changelogs

- Rearmed's `CHANGELOG.md` keeps its history. Its `# Unreleased` entry says what moved to which mod and that installing all four mods keeps the previous behavior.
- Each new mod's `CHANGELOG.md` starts with a `# Unreleased` entry saying it was split from Likho's Rearmed.

### Tools

- Gunsmith applies `likhos-rebalance`'s edits by default.
- `publish.config.json` lists each mod that has a Nexus page.

### Result

Building all four mods installs four paks into `~mods`. Together they change the game exactly as Rearmed does now. Each pak installed alone applies only its own theme.

## Tradeoffs

- **Vanilla tags in Rearmed over a dependency on Rebalance.** Rearmed works on its own, but it depends on the tag redirects reaching NPC presets when both are installed, which is still unverified.
- **Rearmed keeps the loadouts and its Nexus page.** Rearmed's current users keep their mod page, but on update they lose balance, loot and adrenaline unless they install the three new mods. The changelog and README have to say so clearly.
- **Four mods over one.** Each game patch means rebuilding and republishing up to four mods instead of one.
