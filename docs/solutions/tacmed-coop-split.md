# TacMed first aid kit containers and public co-op version

## Intent

TacMed turns the IFAK and MFAK into medical pouches again. The feature was dropped in 1.5.49 because it caused issues in co-op when some players didn't have the mod, so the mod ships as two files, like Likho's Rebalance:

- **Standard**: the whole mod, with the pouches. The game refuses a co-op player who doesn't run it.
- **Public co-op**: the mod as it is in 1.6.54, with vanilla first aid kits.

## Constraints and assumptions

- The current game is 1.4.1.0. The container feature last shipped for 1.4.0.5.
- An item definition becomes a container by building it from an existing container item definition, `ID_Medical_Case`. That asset already has every export a container needs, so none is added or removed.
- A saved item keeps the state it was saved with (`docs/modding-findings.md`, Items). A kit saved before the standard file is installed loads as a pouch with no storage, and a pouch saved before the standard file is removed doesn't return as a working kit.
- The game refuses a co-op peer whose gameplay tag list differs from the host's. The pouches need no new tag, so on their own they wouldn't trigger that.
- Both files use the pak name `likhos_tacmed_P.pak`, so installing one replaces the other.
- Publishing the standard version needs a second file on the TacMed Nexus page. The user uploads its placeholder, since `publish.ps1` only adds versions to an existing file.
- Ruled out: rebuilding kits saved before the standard file into working pouches from Point and Shoot. Players sell their old kits.
- **Unverified:** the pouches work in co-op when every player runs the standard file. The known issues all involved a player without the mod.
- **Unverified:** a tag that no asset uses changes the tag list the game compares. The game log's `inventory tag table <hash> (<count> tags)` line shows it: both values differ between the standard and the co-op pak. The logged count was 1576 on 1.4.0.5, more than the game's `Inventory` tags alone, so the list isn't limited to those.
- **Unverified:** `ID_IFAK`, `ID_MFAK` and `ID_Medical_Case` have the same structure in 1.4.1.0 as in 1.4.0.5. The build fails on a mismatch. The medical item tags in 1.4.1.0 match the list the pouches accept.

## Scope

Owned:

- `likhos-tacmed/containers.json`
- `likhos-tacmed/README.md`, `CHANGELOG.md` and `mod.txt`
- `tools/pak/pak.ps1`: the containers stage, the marker tag, the choice of files left out of the coop pak and the header and parameter help that describe both
- `tools/publish/publish.config.json`: the `likhos-tacmed` entry
- `tools/CLAUDE.md` and `.claude/rules/pak-mods.md`: the lines on which mods get a coop pak and what it leaves out
- `TODO.md`: the IFAK/MFAK containers item

Context only: TacMed's `stats.json`, `retarget.json` and `clone.json`, which don't touch the kits. `build.ps1` and `publish.ps1`, which already handle a coop pak for any pak mod. `likhos-rebalance`, the other mod with a coop pak.

## Solution

### Pouches

`containers.json` maps an item definition to the container definition it is built from, its grid size, its accepted tags and its description. It has two entries, both built from `ID_Medical_Case`:

| Item | Grid |
|---|---|
| IFAK | 2 × 4 |
| MFAK | 4 × 4 |

Both accept every medical item except the IFAK and MFAK, so pouches don't nest. Each keeps its tag, item class, name, icon, footprint, loot chances and weight. It opens like a case and no longer treats wounds.

### pak.ps1

The containers stage reads `containers.json` and stages each item as a container with the identity of the original item. It is the stage that commit `c3f1bb5` took out, and it shares the asset, retarget and supported-tags helpers with the other stages. An item listed in `containers.json` and in another edit list fails the build.

A mod that stages container items also registers one marker tag, named after the mod, in its tag file. No asset uses the tag. It sits outside `Inventory.Items`, so the game never looks for an item under it. Its only effect is that the game matches the standard pak's players with each other and refuses everyone else.

Two kinds of staged files are standard only: the tag file and the container items. A mod that stages any of them gets a coop pak in `dist\coop\`, packed from the same stage without those files. The stage left for inspection is the standard pak's. `build.ps1 -Coop` installs the coop pak, as for Rebalance.

Rebalance's two paks are the same as without this work. TacMed's coop pak holds the same files as a TacMed pak built without `containers.json`.

### Publishing

The `likhos-tacmed` entry has `coop_file_id`, `description` and `coop_description`. The existing Nexus file is the public co-op version and the new one is the standard version. One publish run uploads both under the same version. The first release is the exception: it reuses the live version 1.6.54, so it is forced and posts no changelog to Nexus.

### Mod files

- The README has a First aid kits section, marked as not included in the public co-op version, and a Versions section like Rebalance's. Installation says to install only one of the two files.
- Uninstall says to empty every pouch before deleting the standard pak or switching to the co-op one, since anything left inside is lost.
- Known issues covers kits owned before the standard file was installed, which become pouches that hold nothing and need to be sold. It also says every co-op player needs the standard file, and that the game refuses a player without it.
- The changelog entry tells existing users that their file is the public co-op version, unchanged, and that the new standard file has the pouches.
- `mod.txt`'s version is 1.6.54, the version live on Nexus. The public co-op file's content is the same as that release's, and both files carry one version.
- The `TODO.md` item is done.

## Tradeoffs

- The existing Nexus file stays the public co-op version, unlike Rebalance, so current users keep their kits working. The cost is that they have to switch files to get the pouches.
- What the coop pak leaves out follows from the kind of edit, not from a per-mod setting. It needs no configuration, but a future container mod can't keep its containers in a coop pak.
- The marker tag comes with any container item, with no setting of its own. The cost is that the standard file can't be used in public co-op at all, even in a game where nobody carries a kit.
- The containers stage returns to `pak.ps1` for one mod, about 115 lines.
