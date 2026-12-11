# Drop the first aid kit containers from TacMed

## Intent

TacMed turns the IFAK and MFAK into medical pouches that hold other medical items. The feature isn't useful: Quick Heal and Combat Heal already use medical items from the backpack, and the vanilla medical case is a better container for them. The IFAK and MFAK go back to vanilla first aid kits, and everything that exists only to support the pouches goes with them.

## Constraints and assumptions

- A saved item keeps the state it was saved with, `CurrentStats` and storage included, so a definition change doesn't reach items already saved (`docs/modding-findings.md`, Container items).
- **Unverified:** what a pouch saved under an earlier TacMed version becomes once the kits are vanilla again. Its saved `CurrentStats` come from the container definition and carry no uses stat, so it likely loads as a kit that can't treat anything, possibly with its old storage still under its UID. The README covers this case without claiming either outcome.
- Ruled out: migrating saved pouches back to working kits in Point and Shoot (user, 2026-12-11). Players empty and sell their pouches before updating, and the README says so.
- Ruled out: keeping the containers stage in `pak.ps1` as a dormant capability (user, 2026-12-11). No other pak mod uses it, and git keeps it.
- The container item findings in `docs/modding-findings.md` describe game behavior and stay as they are.

## Scope

Owned:
- `likhos-tacmed/containers.json`
- `likhos-tacmed/README.md`, the First aid kits, Uninstall, Compatibility and Known issues sections
- `likhos-tacmed/CHANGELOG.md`
- `likhos-point-and-shoot/Scripts/inventory/container_refresh.lua`
- `likhos-point-and-shoot/Scripts/main.lua`, only where it installs the container refresh
- `likhos-point-and-shoot/README.md`, the TacMed item migration line under Vanilla fixes
- `likhos-point-and-shoot/CHANGELOG.md`
- `tools/pak/pak.ps1`, the containers stage and every mention of `containers.json` in its header and parameter help
- `TODO.md`, the IFAK/MFAK containers item

Context only: TacMed's other edit lists (`stats.json`, `retarget.json`, `clone.json`), which edit the adrenaline injector and food and don't touch the kits. Point and Shoot's medical item selection, which reads medical items from any container.

## Solution

### TacMed

The pak no longer edits `ID_IFAK` or `ID_MFAK`. The mod has no `containers.json`, so the IFAK and MFAK the game loads are the vanilla consumables, with their vanilla uses, treatments and description.

The README has no First aid kits section. Compatibility lists the adrenaline injector and the food and drink items only. Uninstall is deleting `likhos_tacmed_P.pak`, with no step about emptying kits. Known issues holds one entry for players updating from a version with pouches: empty every IFAK and MFAK before updating, since anything left inside is lost, and sell the pouches, since one carried over may not work as a kit. The Point and Shoot migration note is gone.

The changelog entry under `# Unreleased` says the IFAK and MFAK are vanilla first aid kits again, with the same advice to empty and sell pouches before updating.

### Point and Shoot

The mod has no container refresh: no `inventory/container_refresh.lua`, and `main.lua` installs nothing for it. The README's Vanilla fixes list has no TacMed item migration line. The changelog entry under `# Unreleased` says the TacMed kit migration is gone, since TacMed no longer turns kits into pouches.

### pak.ps1

The tool has no containers stage. Its header describes the stages from reclass to defaults without a containers step, and the `ModDir` help lists the edit lists without `containers.json`. A helper used only by the containers stage goes with it. Helpers the other stages share stay.

### TODO

The IFAK/MFAK containers item reads as won't implement, struck through in the file's existing style, with the reason: Quick Heal and Combat Heal use medical items from the backpack, and the medical case already holds them.

### Result

After a build, TacMed's pak carries no IFAK or MFAK asset, and a newly bought or looted IFAK or MFAK is a vanilla first aid kit. Point and Shoot no longer rebuilds medical items in the hideout. `pak.ps1` builds every other pak mod as before.
