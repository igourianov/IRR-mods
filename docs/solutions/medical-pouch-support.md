# Medical pouch support

## Intent

Make Point and Shoot work with the medical pouches of Likho's TacMed, which turns the IFAK (2 × 3) and MFAK (4 × 4) into containers through the containers stage of `tools/pak/pak.ps1`:

- Smart Grenade shares Smart Heal's rig-and-pockets selection, so the two binds have one selection function instead of two. The shared selection includes nested containers, which changes nothing for grenades today, since no container that fits the rig or pockets accepts them.
- With TacMed installed, Smart Heal takes its items the same way, so medical items in a pouch on the rig are used. Without TacMed it keeps searching the whole inventory. A config setting forces either rule.
- An IFAK or MFAK saved before TacMed was installed becomes a pouch on the next hideout load, instead of staying a plain kit for good. A pouch saved while TacMed was installed becomes a plain kit again once TacMed is removed, losing its contents.
- TacMed's README tells users without Point and Shoot to sell old kits and buy new ones, and points at Point and Shoot.

## Constraints and assumptions

- Game internals come from `docs/modding-findings.md`, Items, "Container items" (1.4.0.5, Steam build 27091646): an item's storage is the main container under its `ItemUID`, with one `ContainerElements` entry per entry of its definition's `ItemContainers`. The save keeps each item's storage and `CurrentStats`, so a definition change doesn't reach saved items. Removing an item with `RemoveItem(item, true, true)` and adding it back with `AddDefaultItem` in the same holder, grid, slot, rotation and UID rebuilds it from the current definition, in the player inventory and the stash, and the save keeps it.
- A `ContainerItem` passed to a UFunction is read from `MainContainers`, never one a UFunction returned (UE4SS 1217 crash, see `inventory/inventory.lua`). The default item for `AddDefaultItem` is a Lua table.
- Smart Grenade's selection isn't gated on TacMed or the setting: it already took grenades from the rig and pockets only.
- TacMed is installed when the `ID_IFAK` definition has entries in `ItemContainers`. The vanilla definition has none.
- The refresh is limited to items whose `ItemIdentifier` is under `Inventory.Items.Medical.`. It runs in the hideout only, never in a raid, where a respawned item could interrupt a use, a reload or a move in progress. It has no config flag: it acts only on items whose storage doesn't match their definition, which nothing but a TacMed install or removal produces.
- A pouch's contents are discarded when it is converted back to a kit. Moving them to the stash first was ruled out: it needs a free-slot search and a cross-component move through UFunctions (`CanAddItemToMainContainer`, `TryMoveItem`) that are untested.
- A change to a grid's size on a definition that already had the same number of grids isn't detected. Only the grid count is compared.
- Assumptions, unverified until checked in game:
	- A pouch saved while TacMed was installed still loads with its storage after TacMed is removed, so its storage element count differs from the vanilla definition's zero grids. If the game drops the storage on load instead, the reverse conversion has nothing to detect it by and goes back to design.
	- `RemoveItem(item, true, true)` on a pouch removes its storage and the items in it, leaving nothing orphaned in `MainContainers`, and `AddDefaultItem` then builds no storage for a definition without grids. Only the forward direction (no storage to some) was tested.
	- A signal exists, per hideout load, for "the player inventory and the stash are loaded". Candidates, in order: a post hook on `/Script/Test_C.InventoryComponent:LoadInventory` (native, in the 1.4.0.5 object dump), if it fires through ProcessEvent once for each of the two components; otherwise a short poll, started when the hideout's PlayerController arrives, until both components report main containers. Recon at the start of the build settles which.
	- The player's inventory and stash are authoritative locally in the hideout, as they were in the `dbg_refresh` test.

## Scope

Owned:

- `likhos-point-and-shoot/Scripts/inventory/inventory.lua`: the rig-and-pockets selection and the TacMed check.
- `likhos-point-and-shoot/Scripts/actions/smart_grenade.lua` and `actions/consumables.lua`: their use of the selection.
- `likhos-point-and-shoot/Scripts/inventory/container_refresh.lua` (new): the refresh.
- `likhos-point-and-shoot/Scripts/main.lua`: the refresh's install.
- `likhos-point-and-shoot/Scripts/config.lua`: the Smart Heal selection setting.
- `likhos-point-and-shoot/README.md`, `CHANGELOG.md` and `mod.txt` (minor version).
- `likhos-tacmed/README.md`.

Context only: `core/player.lua` (`player.watch`, `player.inventory`), `lib/guid.lua`, `lib/util.lua`, `likhos-debug/Scripts/main.lua` (`dbg_containers`, `dbg_refresh`, the tested refresh, which stays as it is), `tools/pak/pak.ps1` and `likhos-tacmed/containers.json`.

## Solution

### Rig-and-pockets selection

`inventory.lua` owns the set of default container classes that make up the rig and pockets (`U_Rig_C`, armored or not, and `U_Belt_C`), which Smart Grenade owns today. One function returns, for an inventory component, the set of main container UIDs (`guid.str`) holding what the rig and pockets carry:

- a slot with its own grid counts itself, and a slot holding equipment counts the equipped item's storage, as `slot_storage` does today;
- every main container under the `ItemUID` of an item in a container already in the set is in the set too, at any depth.

The set is the `only` argument of `inventory.items` and `inventory.usable`, which keep their contracts.

Users:

- Smart Grenade's three gestures, always.
- Smart Heal's tap (painkiller) and hold (conditions and IV), and the Adrenaline/Food tap (stamina), through `consumables.lua`'s shared candidate collection, when the setting below says so. Otherwise they search the whole inventory, as today.
- The Adrenaline/Food hold (food and drink) always searches the whole inventory.

`config.medical_source` decides the Smart Heal searches:

- `"tacmed"` (default): rig and pockets while TacMed is installed, the whole inventory otherwise;
- `"rig"`: rig and pockets;
- `"inventory"`: the whole inventory.

Its comment in `config.lua` says what each value does and that TacMed is Likho's TacMed. `inventory.lua` answers whether TacMed is installed from the `ID_IFAK` definition (`/Game/Blueprints/InventorySystem/Items/Medical/IFAK/ID_IFAK`). A pak mod can't change between presses, so the answer is computed once per session.

A pouch itself gives no treatment, so it is never a Smart Heal candidate.

### Container refresh

`inventory/container_refresh.lua`, installed by `main.lua` unconditionally.

Trigger: once per hideout load, after the player inventory (`InventoryFunctionLibrary:GetPlayerInventoryComponent`) and the stash (`GetStashInventoryComponent`) are loaded, through the signal the recon settles. The hideout is told by its PlayerController, `BP_HideoutPlayerController_C`, reached through `player.watch`. A hot reload in the hideout runs it again, which finds nothing left to do.

For each of the two components (the stash only when it is a different component from the player's), an item is out of date when all of these hold:

- its definition's `ItemIdentifier` is under `Inventory.Items.Medical.`;
- every entry of its definition's `ItemContainers` is an `InventorySpatialContainerSettings`, so a weapon's attachment grids never match;
- the number of those entries differs from the `ContainerElements` count of the main container under its `ItemUID`, zero when it has none.

Each out-of-date item is rebuilt in place, as `dbg_refresh` does: removed with `RemoveItem(item, true, true)`, which takes its storage and anything in it, then added back with `AddDefaultItem` from a manual default item (`ItemType` 1, its definition, its `Count`) into the holder's index from `GetMainContainerIndexByUID`, its old `ContainerIndex`, `SlotIndex`, `bRotated` and `ItemUID`. Items are found again by UID before each removal, since every rebuild changes `MainContainers`. Each rebuild logs one info line with the item, the direction and, for a pouch, how many items it discarded.

Result: in the hideout, an old IFAK or MFAK opens as a pouch under TacMed, with its quick slot binding intact since the UID is kept, and a pouch is a plain, full kit with vanilla behavior again once TacMed is gone.

### Mod files

- Point and Shoot's README keeps Smart Grenade's description as it is, and says Smart Heal and Adrenaline take items from the rig, the pockets and the containers in them with TacMed installed, naming the setting. It describes the refresh in both directions, including that a pouch's contents are lost when TacMed is removed. The changelog entry sits under `# Unreleased`. `mod.txt`'s minor version is one above the current one.
- TacMed's README lists, under Known issues, that an IFAK or MFAK saved before installing becomes a broken pouch, to be sold and replaced by new ones, and that Likho's Point and Shoot, linked to its Nexus page, fixes it on the next hideout visit. Its uninstall section says to empty pouches first.

## Tradeoffs

- Gating Smart Heal on TacMed keeps vanilla players' backpack medical items in reach, at the cost of a rule that changes with another mod. The setting lets a player pin either rule.
- Discarding a pouch's contents on the way back keeps the reverse direction to the same rebuild as the forward one. A player who removes TacMed without emptying pouches loses what was in them.
- Comparing grid counts reuses the detection that flagged only converted items in a 37 + 144 container test. It misses grid size changes, which no mod makes today.
- Running in Point and Shoot rather than TacMed keeps TacMed a pak-only mod with no UE4SS dependency. The cost is that TacMed users without Point and Shoot have to replace old kits by hand.
