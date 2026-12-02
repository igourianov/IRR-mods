# IFAK container

## Intent

The IFAK stops being a consumable and becomes a medical pouch: it no longer treats bleeding, and it opens into a 3 × 2 grid that accepts only medical items.

## Constraints and assumptions

- Game internals below were read from the cooked assets of game version 1.4.0.4 (Steam build 26761568) with the usmap, 2026-12-01.
- `ID_IFAK` (`/Game/Blueprints/InventorySystem/Items/Medical/IFAK/`, `pakchunk6`) is an `IRRItemDefinition` with tag `Inventory.Items.Medical.IFAK`, item class `BP_IFAK_C`, a 2 × 1 footprint, weight 0.2, stats for weight, uses (`U_Content`, 4), usage time and the two treatments (`U_StopWound`, `U_StopHeavyWound`), and one `U_UseInventoryItem` context ("Stop Bleeding") whose two actions apply a tourniquet and a compression bandage.
- `ID_Medical_Case` (`/Game/Blueprints/InventorySystem/Items/Containers/Medical_Case/`) is the game's medical container. Every container item definition (Medical, Ammo, Key Intel cases) has the same shape:
	- `ItemContainers` holds one `InventorySpatialContainerSettings` export with `ContainerSize` and a `SupportedItems` instance of a `UISI_*` class.
	- `ItemProperties` sets `ContainerWidget` (a per-case widget, `W_Medical_Case_C`) and `DefaultContext` to a `U_OpenItem` export, and `ItemContexts` holds a second `U_OpenItem` export.
	- `ItemRandomParams.ItemSpawnChances_Container` is `"+0"`.
	- The only stat is weight.
- `UISI_Medicals` (`.../InventorySupportedItems/General/VestSlots/`) lists `Inventory.Items.Medical`. The IFAK's own tag sits under it, so an unedited list would let an IFAK hold another IFAK.
- The edit is applied at build time to the game's own assets, like every other `likhos-rearmed` edit, so it follows a game patch on rebuild. A committed, hand-edited asset was ruled out because it goes stale after a patch.
- The IFAK keeps its 2 × 1 footprint and 0.2 weight. A larger footprint or heavier pouch was ruled out.
- The IFAK keeps its tag, vendor row and loot presence. `DefaultGameplayTags.ini`, `DT_Vendor_Old` and loot presets are untouched.
- Point and Shoot needs no change. `inventory.items` already walks nested storage, so Smart Heal and quick slots reach medical items inside an IFAK. An IFAK with no use action gives no treatment, so Smart Heal skips the IFAK itself.
- Assumptions, unverified until checked in game:
	- `BP_IFAK_C` works as the item class of a container item. Every item class carries an `InventoryComponent`, and `ID_IFAK` and `ID_Medical_Case` import the same container settings from their class defaults.
	- `W_Medical_Case_C` renders a 3 × 2 container correctly. Each case has its own widget, so the widget may assume its case's size.
	- An IFAK already in a save opens as an empty container after the update.

## Scope

Owned:

- `tools/pak/pak.ps1`: the containers stage.
- `likhos-rearmed/containers.json`: the IFAK entry.
- `likhos-rearmed/README.md`, `CHANGELOG.md` and `mod.txt` (minor version).

Context only: `ID_IFAK`, `ID_Medical_Case` and `UISI_Medicals` in the game paks; `tools/build/build.ps1`, which runs `pak.ps1` and packs its stage directory; Point and Shoot's `inventory/inventory.lua` and `actions/consumables.lua`.

## Solution

### Edit list

`containers.json` maps an item definition's package path to an entry that turns it into a container item:

- `from`: the package path of a container item definition used as the template.
- `size`: the grid as `[width, height]`.
- `supported`: an optional edit of the template's supported-items instance, with the same `keep`, `remove` and `add` semantics as `supported.json`'s edits on a supported-items object.
- `description`: optional replacement for `ItemAppearance.Description`.

The IFAK entry names `ID_Medical_Case` as template, size `[3, 2]`, removes `Inventory.Items.Medical.IFAK` from the accepted tags and describes the IFAK as a pouch for medical supplies.

### Containers stage

A stage of `pak.ps1` that runs after the supported stage. For each entry it reads the template and the item definition from the game paks with the usmap, and stages at the item's path an asset built from the template:

- From the template: the container settings, the supported-items instance, the open contexts, `ContainerWidget`, `DefaultContext`, `ItemRandomParams` and the weight stat object.
- From the item: `ItemIdentifier`, `ItemClass`, `ItemAppearance`, `ItemProperties.DefaultDimensions` and the weight value.
- From the entry: `ContainerSize`, the supported tags (template list with the entry's edit applied, written as an instance override) and the description.

The staged asset's package names, name map and import table are the item's: it loads as the item's package, and references only the template's shared classes (container settings, `UISI_*`, `U_OpenItem`, widget), never the template's own package or class. Every name the carried values need is in the name map, since `fromjson` silently writes nothing otherwise.

An asset listed in `containers.json` and in another stage's edit list fails the build, as the loadouts, loot and materials stages do.

The stage reuses `Read-Assets`, `Save-Asset` and `Set-Supported`'s tag logic, and logs one line per item like the other stages.

### In game

An IFAK shows the same icon, name and footprint as before. Its context menu offers Open instead of Stop Bleeding, and its tooltip shows weight only. Opening it shows a 3 × 2 grid that takes any medical item except an IFAK. Filled IFAKs still fit vest medical slots and the Medical Case, since both accept `Inventory.Items.Medical`.

### Mod files

`likhos-rearmed`'s README lists the IFAK change under Medical balance and `ID_IFAK` under Compatibility. The changelog entry sits under `# Unreleased`. `mod.txt`'s minor version is one above the last release's.

## Tradeoffs

- Building the IFAK from the Medical Case template, rather than grafting a container onto the IFAK's own asset, keeps the stage to property and import edits: the template already has every export a container needs, so no export is added or removed. The cost is that anything on the IFAK not listed under "From the item" is dropped. Today that is only the use context and the treatment and uses stats, which the intent drops anyway.
- `containers.json` is generic, so another item can become a container with one more entry. It costs a stage in `pak.ps1` instead of a one-off.
- The IFAK keeps its 2 × 1 footprint and holds 6 cells, so carrying one gains 4 cells of medical-only space.
- Reusing `W_Medical_Case_C` avoids a new widget asset. It may need replacing if it doesn't fit a 3 × 2 grid.

## Open questions

- How the containers stage relates to the unbuilt items stage of `docs/solutions/keychain.md`. Both copy a container template's grid, open contexts and widget to another path and set its size and accepted tags. The items stage writes a new item whose identity comes from its edit list, the containers stage an existing item whose identity comes from that item's asset. Either two stages share one container copy routine in `pak.ps1`, or one stage covers both with a mode per entry.
