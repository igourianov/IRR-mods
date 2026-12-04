# Keychain

## Intent

A new pak mod, Likho's Keychain, adds a new in-game item: a keychain. It takes one inventory slot and opens into a grid of 3 columns by 2 rows (6 slots) that holds keys, including the HAS keycards, and USB hacking devices only. The hideout vendor sells it for 5000 under the same availability as the Key & Intel Case. Its world model and icon come from existing game assets, so the mod ships no authored meshes or textures.

## Constraints and assumptions

Constraints:

- Game class, property, asset and tag names come from the cooked assets or the UE4SS object dump and are recorded here (project rule). Read 2026-11-29 from game version 1.4.0.4 (repak, UAssetGUI with the 2026-11-18 usmap, `UE4SS_ObjectDump.txt` of 2026-11-18).
- The mod is pak only, like `likhos-rearmed`: no UE4SS Lua. It is built by `tools\build\build.ps1` through `tools\pak\pak.ps1`.
- The game already ships one key case, `ID_Key_Intel_Case` (`/Game/Blueprints/InventorySystem/Items/Containers/Key_Intel_Case/`, `pakchunk6`). The keychain is a copy of it with its own identity, size, grid, accepted items, model, text and price. Its siblings in the same folder:
	- `BP_Key_Intel_Case`: the world actor (`ItemClass`), a `BP_StaticMasterPickup` child whose one `StaticMesh` component shows `SM_Key_Intel_Case`. Its `InventoryComponent.ItemPreset.ItemDefinition` points back at `ID_Key_Intel_Case`.
	- `W_Key_Intel_Case`: the case's container widget (`ItemProperties.ContainerWidget`), a `BaseContainerWidget` holding one `W_SpatialContainer` whose design time size is 8 × 6.
	- `T_Key_Intel_Case_Icon`: the static icon, `ItemAppearance.SnapSettings.ItemIcon`, DXT5, UI group, never streamed.
- `ID_Key_Intel_Case` holds, all as class defaults readable with the usmap:
	- `ItemIdentifier`: `Inventory.Items.Containers.Key Intel Case`.
	- `ItemAppearance`: `Name`, `Abbreviation`, `Description` as base history texts (empty namespace, a GUID key, the English source string); `VendorRow`, a culture invariant text holding the vendor table row name `Key_Intel_Case`; `SnapSettings` with `bUseDefaultItemIcon` true, `ItemIcon`, `ItemRealWorldSize` and `ItemRotationOffset`.
	- `ItemProperties.DefaultDimensions`: `X` (-1, 1) and `Y` (-1, 1), a 2 × 2 item. A key (`ID_Bunker_Large_Safe_key`) overrides no `DefaultDimensions` and is 1 × 1.
	- `ItemStats`: one `U_Weight` entry, 2.
	- `ItemContainers`: one `ItemSpatialContainer_1` (`InventorySpatialContainerSettings`), `ContainerSize` (4, 4), whose `SupportedItems` lists two instances: `UISI_Keys_C_0` (class default `Inventory.Items.Keys`, no override) and `UISI_Intel_C_0`, which overrides its tag list with the intel documents, `Inventory.Items.Quest.Key Cards`, `Inventory.Items.Quest.USB Drive` and `Inventory.Items.Barter.Electronics.USB Hacking Device IGC`, `UICS` and `VLF`.
- Keys are `Inventory.Items.Keys`. It includes the three HAS keycards, `ID_HAS_Small_Key`, `ID_HAS_Medium_Key` and `ID_HAS_Large_Key` (`/Game/Blueprints/InventorySystem/Items/Keys/HAS/`), tagged `Inventory.Items.Keys.HAS.HAS-0226-C`, `-0023-B` and `-0410-A`. Their actors are children of `BP_KeyMaster` (`/Game/Blueprints/InventorySystem/Templates/`), which shows `SM_HAS_Keycard`. USB devices are the three faction `USB Hacking Device` barter items.
- `ID_KeyCardA` (`/Game/Blueprints/InventorySystem/Items/Quest/KeyCardA/`, `Inventory.Items.Quest.Key Cards.Key Card A`) is a quest item that shares the keycard mesh. It is not a HAS keycard.
- The hideout vendor reads `DT_Vendor_Old` (`/Game/Blueprints/InventorySystem/Vendor/`, `pakchunk6`), through `DA_VendorSettings`. `DefaultGame.ini` names a `DT_Vendor1` that no pak holds. A row is keyed by the name in the item's `VendorRow` (`VendorComponent:GetVendorRowFromItemDefinition`) and holds `ItemData.ItemDefinition`, `ItemRarityTag`, stock counts and restock rate, `FactionAvailability` (faction tag, `RequiredLoyaltyLevel`) and `MarketAvailability` (`DefaultMarketPrice`, black market price and sell flags). The `Key_Intel_Case` row: Tier 2, GREYFOR loyalty 25, 3700, stock 6.
- The game renders item icons at runtime: `/Script/Test_C.ItemSnapActor` captures an item into a render target, sized by `ItemRealWorldSize`. Weapons rely on it.
- The game ships the cooked `Keys_And_Keychains` asset pack (`/Game/ThirdParty/Keys_And_Keychains/`, `pakchunk17`): key meshes `SM_gr_key_01` to `_11` and keychain meshes `SM_gr_keych_01` to `_03`, with leather and plastic keychain materials. The game's keys use the key meshes, and `BP_Bunker_General_key` uses `SM_gr_keych_01`. No key uses `SM_gr_keych_02` or `_03`.
- The engine loads a class or asset that exists only in a mod pak, though the asset registry doesn't list it. A new item definition in a mod pak loads with every property intact: tag, texts, vendor row, item class and grid size (checked 2026-11-29).
- The game finds an item's definition by its tag (`/Script/Test_C.InventoryFunctionLibrary:GetItemDefinitionFromTag`), and that lookup returns nothing for a tag the gameplay tag manager doesn't know. An item whose tag isn't registered is still found by name in the vendor search, but the vendor lists it as "Item Name" with no model and refuses the purchase with "not enough inventory space". `ResetVendor` doesn't change that. `BlueprintGameplayTagLibrary:MatchesTag(tag, tag, false)` is true only for a registered tag, which makes a Lua probe of registration (checked 2026-11-29: true for the Key & Intel Case, false for the keychain).
- A tag ini under `Test_C/Config/Tags/` in a mod pak registers nothing in the packaged game (checked 2026-11-29 with that probe).
- `likhos-rebalance`'s pak carries the whole `DefaultGameplayTags.ini`: the game's own with the weapon tags `reclass.json` renames, and redirects from the old tags. A second pak carrying that file replaces one mod's copy with the other's, whichever loads last.
- The IRR Mod Merger (Nexus mod 160, used by 41 mods on 2026-11-29) is the community route for new items. A mod ships `Test_C/Config/DefaultGameplayTags.json` and `Test_C/Content/Blueprints/InventorySystem/Vendor/DT_Vendor.json` in its pak. The player runs `irr-mod-merger.exe`, which needs .NET 8, and it merges every installed mod's files into `pakchunk999-irrmm_P` in the paks folder. The player reruns it whenever a mod is added, and may need the in-game `ResetVendor` command after installing, updating or removing a mod. After a mod is removed and the merger runs again, that mod's items are deleted from the save, and leftover items can break the inventory. A mod-added item brought into a mission, or spawned there, crashes a client without the mod, and is deleted when brought into another player's raid. The merger's page documents no JSON format and points authors at the files of mods that use it.
- CombatStims 1.3 (2026-07-29), a merger mod, shows the format. Its pak is `pakchunk956-CombatStims_P.pak`, installed in `Paks/`, not `~mods`, and carries:
	- `Test_C/Config/GameplayTags.json`: a JSON array of tag strings. The merger's page names the file `DefaultGameplayTags.json` instead.
	- `Test_C/Content/Blueprints/InventorySystem/Vendor/DT_Vendor.json`: an object keyed by vendor row name. Each row holds `definition` (the item definition's `/Game/...` package path), `count`, `rarity` (a number, 2 or 3), `faction` (a lowercase short name; `igc` is GREYFOR), `loyalty`, `cash`, `coins`, `stock_default`, `stock_max` and `restock`. `coins` is the price in the alternative currency the vendor uses in black market mode. `count` is the stack size sold per purchase, which matters for ammo and is 1 for other items. The row has no field for market sell flags.
	- `Test_C/Config/jaq.json` with `*.jaq` filters: jq programs the merger runs over a game asset's UAssetAPI JSON, e.g. appending loot spawn chances to a med box loot preset.
- Ruled out:
	- Keychains in raid loot. The keychain is bought from the hideout vendor only.
	- Quest items, including the `USB Drive` and `Key Card A`. They are not keys.
	- `SM_gr_keych_01` as the model. A dropped keychain would look like the Bunker General Key.
	- Authored meshes or textures. They need an editor cook of a `Test_C` project.
	- A keychain model built from several key meshes on a ring. It needs new components in a cooked Blueprint, which the pak pipeline can't create.
	- Editing `ID_Key_Intel_Case` or any other vanilla item to accept the keychain.
	- Taking over an existing registered tag or asset path that the game doesn't use, to borrow its registration. It risks breaking whatever in the game still refers to it.
	- A tag ini under `Config/Tags/`. The game doesn't load it.
	- `DefaultGameplayTags.ini` and the whole `DT_Vendor_Old` in the keychain pak. Whichever pak loads last decides which tags exist and which vendor rows exist, so it conflicts with `likhos-rebalance`, every merger mod and any mod that replaces the vendor table.

Assumptions, unverified:

1. Registration is all the item lacks: with its tag registered through the merger, the vendor shows the keychain's name and model and sells it.
2. `bUseDefaultItemIcon` false makes the inventory, vendor and tooltip icons a runtime capture of the item's world actor.
3. `W_Key_Intel_Case` sizes its spatial container from the definition's `ContainerSize` at runtime, so the keychain reuses it as is.
4. An item definition with no `DefaultDimensions` override is 1 × 1, as keys are.
5. The chosen keychain mesh has collision, so a dropped keychain rests on the ground and can be picked up.
6. A text whose key isn't in the game's localization shows its source string.
7. The merger's vendor fields map onto a `DT_Vendor_Old` row as: `rarity` the tier number of `ItemRarityTag`, `faction` and `loyalty` the one `FactionAvailability` entry, `cash` the `DefaultMarketPrice`, `stock_default`, `stock_max` and `restock` the stock counts and restock rate.
8. The stash and save files refer to an item by its definition, so a keychain bought and stored survives a restart. Once the mod is removed and the merger runs again, the merger deletes keychains from the save, and the keys inside them with them.

## Scope

Owned:

- `likhos-keychain/`, new: `mod.txt`, `items.json`, `README.md`, `CHANGELOG.md`.
- `tools/pak/pak.ps1`: the items stage and the tag registration and vendor row it stages.

Context only: `tools/build/build.ps1` (packs any folder whose `mod.txt` has `pak=`), `tools/publish/` (the mod has no Nexus page yet, so `publish.config.json` has no entry for it), `likhos-rebalance` and its `DefaultGameplayTags.ini`, the IRR Mod Merger, the game assets above, Point and Shoot's Ctrl+Click case placement.

## Solution

### Edit list

`items.json` maps the `/Game/...` package path of each new item definition to its spec. The keychain is `/Game/Blueprints/InventorySystem/Items/Containers/Likhos_Keychain/ID_Likhos_Keychain`, with:

- `from`: the game item definition it copies, `ID_Key_Intel_Case`.
- `tag`: `Inventory.Items.Containers.Likhos Keychain`.
- `name`, `short_name`, `description`: `Keychain`, `Keychain`, and a one line description.
- `size`: [1, 1], the slots it takes.
- `grid`: [3, 2], columns and rows of its one grid.
- `accepts`: `Inventory.Items.Keys` and the three `USB Hacking Device` tags.
- `weight`: 0.1.
- `mesh`: `SM_gr_keych_02` or `_03`, picked in game during the build. Both are a ring of two keys with a fob.
- `icon`: the runtime capture's `ItemRealWorldSize` and `ItemRotationOffset`, fitted to the mesh in game.
- `price`: 5000, the row's `cash`.
- `coins`: 2, the row's black market price.

The row's `count` is 1. Every other field of the vendor row is the `from` item's: Tier 2, GREYFOR loyalty 25, stock and restock.

### Items stage

`pak.ps1` runs the items stage after the other stages, so no other stage's asset depends on it. For each entry it stages:

- The item definition: a parsed copy of `from` under the new path, its own names taking the new asset's name as clones do. It carries the new tag, the three texts with new localization keys, `VendorRow` set to the new row name, the size, the weight, the grid size and the accepted tags. `accepts` replaces the grid's supported items lists: the keys tag stays on `UISI_Keys_C_0`, the rest goes on `UISI_Intel_C_0`. Icon settings switch to the runtime capture (assumption 2), framed by `icon`. `ItemClass` points at the new world actor. The container widget stays `from`'s.
- The world actor: a copy of `from`'s `ItemClass` under `BP_<name>` next to the definition, whose static mesh is `mesh` and whose inventory preset points at the new definition.
- A vendor row named after the item (`Likhos_Keychain`) in the merger's `DT_Vendor.json`. Its fields are read from `from`'s `DT_Vendor_Old` row and mapped onto the merger's fields (assumption 7), with `definition` the new definition, `cash` the `price`, `coins` the `coins` and `count` 1.
- The tag in the merger's tags file.

The pak carries no `DefaultGameplayTags.ini` and no vendor table asset. The player runs the IRR Mod Merger, which merges the two JSON files with every other installed mod's into `pakchunk999-irrmm_P`.

It fails when the new path or row already exists in the game's paks, the tag is already registered, `from` has no vendor row or isn't a definition with exactly one grid, or `mesh` isn't in the game's paks. Clones and items share the copy logic.

### In game

The hideout vendor sells a Keychain for 5000 to a player at GREYFOR loyalty 25, listed under the same category as the Key & Intel Case, as its tag sits under `Inventory.Items.Containers`. It takes one slot and shows the keychain mesh as its icon. Opening it shows a grid of 3 columns by 2 rows. Keys, including the three HAS keycards, and USB hacking devices go in. Everything else is rejected, including the USB drive, Key Card A, intel documents and other cases. Point and Shoot's Ctrl+Click places a key from a loot container into the keychain before the Key & Intel Case, as the keychain lists the keys tag among fewer tags. Dropped, it lies in the world as the keychain mesh.

### Mod files

`mod.txt` declares `pak="likhos_keychain_P.pak"`, version 1.0.x, `game_build` and `engine_version` as `likhos-rearmed` does. `README.md` describes the item, where to buy it, what it holds, that it requires the IRR Mod Merger and .NET 8, the install steps (pak into `~mods`, run the merger, `ResetVendor` if the vendor doesn't list it), the compatibility notes (a keychain carried into a co-op raid crashes a client without the mod), that it needs a rebuild after every game patch, and the uninstall steps: empty and sell every keychain, remove the pak, run the merger again (assumption 8).

## Tradeoffs

- Copy of the Key & Intel Case over a definition built from nothing: it inherits a working widget, open action, pickup interactions and vendor row shape. The cost is that `DT_Vendor_Old`, `ID_Key_Intel_Case` and `BP_Key_Intel_Case` changes in a patch reach the keychain only on a rebuild.
- A purpose-built items stage over generic property paths on `clone.json`: `items.json` reads as an item spec, and the stage knows texts, tag lists, the vendor row and the actor pairing. The cost is another domain stage in `pak.ps1`, which already has eight.
- Runtime icon capture over an authored icon: no texture tooling. The cost is that the icon depends on the capture framing the small mesh well. If assumption 2 fails, the fallback is a copy of a 128 × 128 DXT5 key icon with its pixel data replaced by an image composed from key icons, which needs a texture stage and an encoder.
- One pack mesh over a composite of key meshes: the model stays within name map and import edits. The cost is that its keys are the pack's, not the keys the keychain holds.
- Vendor only over raid loot: no loot table edits and no second shared asset. The cost is that the item never turns up in raid.
- IRR Mod Merger over a standalone `DefaultGameplayTags.ini` and whole `DT_Vendor_Old`: the keychain coexists with the merger's mods and with vendor table mods, and ships only its own tag and row. The cost is that players need the merger and .NET 8, must rerun it on every install and uninstall, and the merger deletes the mod's items from the save on uninstall.

## Open questions

- The tags file's name: `GameplayTags.json`, as CombatStims ships it, or `DefaultGameplayTags.json`, as the merger's page names it.
- Whether the merger reads mod paks in `~mods`, where `build.ps1` installs every pak mod. CombatStims installs into `Paks/`.
- How `likhos-rebalance`'s whole `DefaultGameplayTags.ini` in `~mods` and the merger's `pakchunk999-irrmm_P` combine. The merger builds its ini from a base: the game's own ini or the highest priority one, Rebalance's included. If the game's, the paks override each other: Rebalance's ini winning leaves the keychain's tag unregistered, the merger's winning undoes Rebalance's weapon reclass. If Rebalance's, the merged ini holds both, as long as it loads over Rebalance's. The merger's output and the registration probe in game, with both installed, answer it.
