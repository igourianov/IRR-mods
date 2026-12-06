# Keychain

## Intent

A new pak mod, Likho's Keychain, adds a new in-game item: a keychain. It takes 2 × 1 inventory slots and opens into a grid of 3 columns by 2 rows (6 slots). It holds the map keys, the HAS keycards and the three USB hacking devices only. It drops in raid wherever keys drop and isn't sold by the hideout vendor. Its world model and icon come from existing game assets, so the mod ships no authored meshes or textures.

## Constraints and assumptions

Constraints:

- Game class, property, asset and tag names come from the cooked assets or the UE4SS object dump and are recorded here (project rule). Read 2026-11-29 from game version 1.4.0.4 (repak, UAssetGUI with the 2026-11-18 usmap, `UE4SS_ObjectDump.txt` of 2026-11-18). Loot presets and tags read 2026-12-05 from 1.4.0.5 (Steam build 27091646).
- The mod is pak only, like `likhos-rearmed`: no UE4SS Lua. It is built by `tools\build\build.ps1` through `tools\pak\pak.ps1`.
- The game already ships one key case, `ID_Key_Intel_Case` (`/Game/Blueprints/InventorySystem/Items/Containers/Key_Intel_Case/`, `pakchunk6`). The keychain is a copy of it with its own identity, size, grid, accepted items, model, text and loot settings. Its siblings in the same folder:
	- `BP_Key_Intel_Case`: the world actor (`ItemClass`), a `BP_StaticMasterPickup` child whose one `StaticMesh` component shows `SM_Key_Intel_Case`. Its `InventoryComponent.ItemPreset.ItemDefinition` points back at `ID_Key_Intel_Case`.
	- `W_Key_Intel_Case`: the case's container widget (`ItemProperties.ContainerWidget`), a `BaseContainerWidget` holding one `W_SpatialContainer` whose design time size is 8 × 6.
	- `T_Key_Intel_Case_Icon`: the static icon, `ItemAppearance.SnapSettings.ItemIcon`, DXT5, UI group, never streamed.
- `ID_Key_Intel_Case` holds, all as class defaults readable with the usmap:
	- `ItemIdentifier`: `Inventory.Items.Containers.Key Intel Case`.
	- `ItemAppearance`: `Name`, `Abbreviation`, `Description` as base history texts (empty namespace, a GUID key, the English source string); `VendorRow`, a culture invariant text holding the vendor table row name `Key_Intel_Case`; `SnapSettings` with `bUseDefaultItemIcon` true, `ItemIcon`, `ItemRealWorldSize` and `ItemRotationOffset`.
	- `ItemProperties.DefaultDimensions`: `X` (-1, 1) and `Y` (-1, 1), a 2 × 2 item. An item with no override, such as a key, is 1 × 1.
	- `ItemStats`: one `U_Weight` entry, 2.
	- `ItemRandomParams.ItemSpawnChances_Container`: 0.
	- `ItemContainers`: one `ItemSpatialContainer_1` (`InventorySpatialContainerSettings`), `ContainerSize` (4, 4), whose `SupportedItems` lists two instances: `UISI_Keys_C_0` (class default `Inventory.Items.Keys`, no override) and `UISI_Intel_C_0`, which overrides its tag list with the intel documents, `Inventory.Items.Quest.Key Cards`, `Inventory.Items.Quest.USB Drive` and `Inventory.Items.Barter.Electronics.USB Hacking Device IGC`, `UICS` and `VLF`.
- A supported items instance (`/Script/Test_C.InventorySupportedItems`) has one property, `SupportedItems`, a tag container that matches child tags. It has no exclusion list.
- Keys (`/Game/Blueprints/InventorySystem/Items/Keys/<Map>/`) are tagged under `Inventory.Items.Keys.Bunker`, `.Delta`, `.Outskirts` and `.Quarry`, and the three HAS keycards (`ID_HAS_Small_Key`, `ID_HAS_Medium_Key`, `ID_HAS_Large_Key`, `/Game/Blueprints/InventorySystem/Items/Keys/HAS/`) under `Inventory.Items.Keys.HAS`. The game's `DefaultGameplayTags.ini` lists `Inventory.Items.Keys.Delta` and `Inventory.Items.Keys.HAS` as tags of their own, and the Bunker, Outskirts and Quarry parents only as parts of their keys' tags. HAS key actors are children of `BP_KeyMaster` (`/Game/Blueprints/InventorySystem/Templates/`), which shows `SM_HAS_Keycard`.
- The USB hacking devices are tagged `Inventory.Items.Barter.Electronics.USB Hacking Device IGC`, `UICS` and `VLF`. Their parent, `Inventory.Items.Barter.Electronics`, also holds 25 other barter items: batteries, cables, radios, a laptop, a generator and others.
- A key definition, e.g. `ID_Quarry_General_Key`, has no `VendorRow`, no `ItemRandomParams` and no `DefaultDimensions` override.
- Keys drop in raid through loot generation settings that weight the tag `Inventory.Items.Keys` in `ItemTypeSpawnWeights`: `DA_LootContainer_Jacket_01` (0.1, beside household items 5, cash 1, marked coins 0.2), `_Jacket_02`, `_Safe_Compact` (0.1), `_Safe_Large` (`/Game/Blueprints/InventorySystem/Presets/Container/Final/`), and the NPC loadout presets `DA_Inventory_AI_Guard_IGC`, `_Patrol_IGC_A`, `_Sniper_IGC`, `_Boss_Monstera`, `_Guard_UICS_Spy`, `_Patrol_UICS_B`, `_Boss_Ngyuen`, `_Guard_VLF`, `_Patrol_VLF_B` and `_Sniper_VLF`. `likhos-rearmed` ships edited NPC loadout presets.
- `ID_KeyCardA` (`/Game/Blueprints/InventorySystem/Items/Quest/KeyCardA/`, `Inventory.Items.Quest.Key Cards.Key Card A`) is a quest item that shares the keycard mesh. It is not a HAS keycard.
- The game renders item icons at runtime: `/Script/Test_C.ItemSnapActor` captures an item into a render target, sized by `ItemRealWorldSize`. Weapons rely on it.
- The game ships the cooked `Keys_And_Keychains` asset pack (`/Game/ThirdParty/Keys_And_Keychains/`, `pakchunk17`): key meshes `SM_gr_key_01` to `_11` and keychain meshes `SM_gr_keych_01` to `_03`, with leather and plastic keychain materials. The game's keys use the key meshes, and `BP_Bunker_General_key` uses `SM_gr_keych_01`. No key uses `SM_gr_keych_02` or `_03`.
- The engine loads a class or asset that exists only in a mod pak, though the asset registry doesn't list it. A new item definition in a mod pak loads with every property intact: tag, texts, vendor row, item class and grid size (checked 2026-11-29).
- The game finds an item's definition by its tag (`/Script/Test_C.InventoryFunctionLibrary:GetItemDefinitionFromTag`), and that lookup returns nothing for a tag the gameplay tag manager doesn't know. `BlueprintGameplayTagLibrary:MatchesTag(tag, tag, false)` is true only for a registered tag, which makes a Lua probe of registration.
- A tag file under `Test_C/Config/Tags/` in a mod pak in `~mods` registers its tags (checked 2026-12-05 on 1.4.0.5). It is read as a standalone config file: entries are plain `GameplayTagList=(Tag="...",DevComment="")` lines under `[/Script/GameplayTags.GameplayTagsList]`, with no `+` prefix. The file name is free, so mods don't overwrite each other's tag files. `pak.ps1` already writes one per mod, `Config/Tags/<mod folder>.ini`, for `likhos-rebalance`'s reclass.
- Co-op peers must have the same inventory tag dictionary, which the game log prints at startup as `LogInventoryHandler: ... inventory tag table <hash> (<count> tags)`. A peer with another dictionary is refused at join, so every player in a co-op session needs the mod.
- Ruled out:
	- The hideout vendor. The keychain isn't sold, so it has no vendor row and `DT_Vendor_Old` is untouched.
	- The IRR Mod Merger. With no vendor row, the tag file is all the item needs registered, so players need no external tool.
	- Weight entries for the keychain's own tag in the loot presets above. Those are whole shared assets: `likhos-rearmed` already ships the NPC loadout presets, so two paks carrying them override each other.
	- Accepting all of `Inventory.Items.Keys`. The keychain's own tag sits under it, so one keychain would fit inside another.
	- Accepting all of `Inventory.Items.Barter.Electronics`. It lets batteries, cables, radios and other electronics in.
	- Quest items, including the `USB Drive` and `Key Card A`. They are not keys.
	- `SM_gr_keych_01` as the model. A dropped keychain would look like the Bunker General Key.
	- Authored meshes or textures. They need an editor cook of a `Test_C` project.
	- A keychain model built from several key meshes on a ring. It needs new components in a cooked Blueprint, which the pak pipeline can't create.
	- Editing `ID_Key_Intel_Case` or any other vanilla item.
	- Taking over an existing registered tag or asset path that the game doesn't use, to borrow its registration. It risks breaking whatever in the game still refers to it.
	- `DefaultGameplayTags.ini` in the keychain pak. Whichever pak carrying it loads last decides which tags exist.

Assumptions, unverified:

1. Registration through the tag file is all the item lacks: with its tag registered, `GetItemDefinitionFromTag` finds the mod-pak definition, and loot generation picks it among the definitions under `Inventory.Items.Keys`, though the asset registry doesn't list it.
2. A roll on `Inventory.Items.Keys` picks the keychain the way it picks a key: with keys' default `ItemRandomParams` and no vendor row, at the rarity keys get. `ItemSpawnChances_Container` 0 is what keeps the Key & Intel Case out of loot.
3. The parent tags `Inventory.Items.Keys.Bunker`, `.Outskirts` and `.Quarry` are registered as implicit parents of their keys' tags, so a supported items list holding them matches those keys.
4. `bUseDefaultItemIcon` false makes the inventory and tooltip icons a runtime capture of the item's world actor.
5. `W_Key_Intel_Case` sizes its spatial container from the definition's `ContainerSize` at runtime, so the keychain reuses it as is.
6. `DefaultDimensions` expresses 2 × 1 (2 columns, 1 row) in the same encoding a 2 × 1 game item uses. The build reads one.
7. The chosen keychain mesh has collision, so a dropped keychain rests on the ground and can be picked up.
8. A text whose key isn't in the game's localization shows its source string.
9. A keychain stored in the stash survives a restart. A save that holds one when the mod is removed loses it and the items inside.

## Scope

Owned:

- `likhos-keychain/`, new: `mod.txt`, `items.json`, `README.md`, `CHANGELOG.md`.
- `tools/pak/pak.ps1`: the items stage, and the mod's tag file as far as the items stage writes into it.

Context only: `tools/build/build.ps1` (packs any folder whose `mod.txt` has `pak=`), `tools/publish/` (the mod has no Nexus page yet, so `publish.config.json` has no entry for it), `pak.ps1`'s reclass stage, which writes `likhos-rebalance`'s tag file, `likhos-rearmed`'s NPC loadout presets, the game assets above.

## Solution

### Edit list

`items.json` maps the `/Game/...` package path of each new item definition to its spec. The keychain is `/Game/Blueprints/InventorySystem/Items/Containers/Likhos_Keychain/ID_Likhos_Keychain`, with:

- `from`: the game item definition it copies, `ID_Key_Intel_Case`.
- `tag`: `Inventory.Items.Keys.Likhos Keychain`, under the tag loot presets roll keys on.
- `name`, `short_name`, `description`: `Keychain`, `Keychain`, and a one line description.
- `size`: [2, 1], columns and rows of the slots it takes.
- `grid`: [3, 2], columns and rows of its one grid.
- `accepts`: `Inventory.Items.Keys.Bunker`, `Inventory.Items.Keys.Delta`, `Inventory.Items.Keys.Outskirts`, `Inventory.Items.Keys.Quarry`, `Inventory.Items.Keys.HAS`, `Inventory.Items.Barter.Electronics.USB Hacking Device IGC`, `Inventory.Items.Barter.Electronics.USB Hacking Device UICS` and `Inventory.Items.Barter.Electronics.USB Hacking Device VLF`.
- `weight`: 0.1.
- `mesh`: `SM_gr_keych_02` or `_03`, picked in game during the build. Both are a ring of two keys with a fob.
- `icon`: the runtime capture's `ItemRealWorldSize` and `ItemRotationOffset`, fitted to the mesh in game.

### Items stage

`pak.ps1` runs the items stage after the other stages, so no other stage's asset depends on it. For each entry it stages:

- The item definition: a parsed copy of `from` under the new path, its own names taking the new asset's name as clones do. It carries the new tag, the three texts with new localization keys, the size, the weight, the grid size and the accepted tags. The grid's supported items match exactly the `accepts` tags: no instance keeps a class default list. `VendorRow` is empty and `ItemRandomParams` is at its class default, as on a key, so the item has no vendor row and isn't kept out of loot. Icon settings switch to the runtime capture (assumption 4), framed by `icon`. `ItemClass` points at the new world actor. The container widget stays `from`'s.
- The world actor: a copy of `from`'s `ItemClass` under `BP_<name>` next to the definition, whose static mesh is `mesh` and whose inventory preset points at the new definition.
- The tag, as a `GameplayTagList` entry in the mod's tag file `Test_C/Config/Tags/<mod folder>.ini`, the same file and format the reclass stage writes.

The pak carries no `DefaultGameplayTags.ini`, no vendor table and no loot preset.

It fails when the new path already exists in the game's paks, the tag is already registered in the game's tag ini, `from` isn't a definition with exactly one grid, or `mesh` isn't in the game's paks. Clones and items share the copy logic.

### In game

Jackets, compact and large safes and the NPCs whose loadouts roll keys drop a Keychain as one of the keys they can drop (assumptions 1 and 2). It takes 2 × 1 slots and shows the keychain mesh as its icon. Opening it shows a grid of 3 columns by 2 rows. Map keys, the three HAS keycards and the three USB hacking devices go in. Everything else is rejected, including another keychain, other electronics, the USB drive, Key Card A, intel documents and other cases. The Key & Intel Case accepts a keychain, as its keys list covers all of `Inventory.Items.Keys`. Dropped, it lies in the world as the keychain mesh.

### Mod files

`mod.txt` declares `pak="likhos_keychain_P.pak"`, version 1.0.x, `game_build` and `engine_version` as `likhos-rearmed` does. `README.md` describes the item, where it drops, what it holds, the install step (pak into `~mods`), the compatibility notes (every player in a co-op session needs the mod, or the game refuses the join), that it needs a rebuild after every game patch, and the uninstall steps: empty every keychain and drop it, then remove the pak (assumption 9).

## Tradeoffs

- Copy of the Key & Intel Case over a definition built from nothing: it inherits a working widget, open action and pickup interactions. The cost is that `ID_Key_Intel_Case` and `BP_Key_Intel_Case` changes in a patch reach the keychain only on a rebuild.
- Tag under `Inventory.Items.Keys` over loot preset edits: the keychain drops wherever keys do with no shared asset in the pak, so it stays compatible with `likhos-rearmed` and other loot mods. The cost is that its drop rate is tied to keys' and can't be tuned, it fits in the Key & Intel Case, and if assumption 1 or 2 fails, the fallback is weight entries in the loot presets, which conflicts with `likhos-rearmed`.
- Map and HAS sub-tags over all of `Inventory.Items.Keys` in `accepts`: no keychain fits in another. The cost is that keys of a future map sit outside the list until it is extended.
- A purpose-built items stage over generic property paths on `clone.json`: `items.json` reads as an item spec, and the stage knows texts, tag lists, the tag file and the actor pairing. The cost is another domain stage in `pak.ps1`, which already has eight.
- Runtime icon capture over an authored icon: no texture tooling. The cost is that the icon depends on the capture framing the small mesh well. If assumption 4 fails, the fallback is a copy of a 128 × 128 DXT5 key icon with its pixel data replaced by an image composed from key icons, which needs a texture stage and an encoder.
- One pack mesh over a composite of key meshes: the model stays within name map and import edits. The cost is that its keys are the pack's, not the keys the keychain holds.
- Raid drop only, without the vendor or the IRR Mod Merger: no external tool and no shared vendor table. The cost is that a player can't buy one and only finds it by luck.
