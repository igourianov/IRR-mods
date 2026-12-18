# Modding findings

General findings about modding Incursion Red River that apply beyond one piece of work. Checked on game version 1.4.0.4 (Steam build 26761568), 2026-11-29, unless an entry says otherwise. Verify again after a game patch.

## Pak pipeline

`tools\build\build.ps1` and `tools\pak\pak.ps1` apply all of this. It matters when a new kind of edit is written.

### Paks

- The game loads legacy paks only, with no IoStore. A pak in `Content\Paks\~mods` whose name ends in `_P` overrides whole files from the game's paks. A cooked asset is its `.uasset` plus `.uexp`, so a mod ships both.
- A mod pak matches the game's own paks: repak v0.2.3, format `V11` (`repak info` on a game pak shows it), mount point `../../../`.
- `repak unpack` with a repeated `-i` extracts only the files listed, and without `-i` it extracts everything. One call that lists hundreds of files overruns the Windows command line limit, which PowerShell reports as a `StandardOutputEncoding` error, so calls are batched.
- Source files come from the game's paks only. A deployed mod pak in `~mods` holds files that are already edited.

### UAssetGUI

- Assets are edited as JSON with UAssetGUI v1.1.0: `tojson` and `fromjson` with `VER_UE5_6`. An unedited round trip reproduces the game's bytes, even through PowerShell's `ConvertFrom-Json` and `ConvertTo-Json`. `pak.ps1` checks the round trip for every asset it edits, because a failed one means UAssetGUI can't be trusted with that asset.
- Without a usmap, exports stay raw bytes, and only the name map, import table and export table can be edited. Raw export data refers to names by their name map index, so renaming a name map entry renames every use of it.
- With a usmap, exports parse into properties. The usmap comes from UE4SS's mappings dump and must be regenerated after every game patch. UAssetGUI reads a usmap only from its own mappings folder (`%LOCALAPPDATA%\UAssetGUI\Mappings`), by name. Parsed values hold names as strings, so renaming a name map entry leaves them behind, and each value has to be renamed as well.
- Parallel UAssetGUI instances given the same usmap name often skip it silently. They exit 0 with every export left as `RawExport`, so each instance gets its own copy.
- `fromjson` doesn't add names to the name map. When the JSON uses a name that isn't in the map, it exits 0 and writes no file, so every new name has to be added to the map by hand.
- UAssetGUI is a GUI executable. The call operator doesn't wait for it, so it runs through `Start-Process -PassThru`, and its `ExitCode` reads null unless a handle was taken while it ran.
- Checked on 1.4.0.5 (Steam build 27091646), 2026-12-03: `tojson` on the open world levels `LVL_Quarry`, `LVL_Delta` and `LVL_Outskirts` (`.uexp` of 367, 428 and 216 MB) exits 0 and writes no file. `LVL_Bunker` (`.uexp` of 77 MB) converts, to 552 MB of JSON.
- `UAssetGUI.exe` is a .NET single-file bundle (manifest v6, entries deflate compressed) that holds `UAssetAPI.dll`, `Newtonsoft.Json.dll` and `ZstdSharp.dll`. A .NET 8 console app that references those three, extracted from the bundle, loads the open world levels with the usmap through `new UAsset(path, EngineVersion.VER_UE5_6, new Usmap(usmapPath))`.
- In `LVL_Bunker`, the placed `BP_LootContainer_MedBox_01_C` and `_02_C` actors stay `RawExport` with the usmap, while their components and other placed Blueprint actors, such as `BP_LevelTrigger_Zone_C`, parse.

### Asset structure

- A package holds an object named after itself. A Blueprint package also holds its class `<name>_C` and class default object `Default__<name>_C`. A copy under a new name renames all three, plus the package path.
- Object references are package indexes: `n > 0` is export `n - 1`, `n < 0` is import `-n - 1` and `0` is null.
- A name ending in `_<number>`, where the number has no leading zero, is stored as the base name plus a number, so the name map holds the base: `UISI_Keys_C_0` needs `UISI_Keys_C` in the map. A number with a leading zero stays part of the name, so `SM_gr_keych_02` is stored whole.
- Parsed exports use unversioned properties:
	- Property names are serialized by schema position, while FName values are serialized by name map index.
	- A property flagged `IsZero` is left out of the export, so a value that becomes zero, or stops being zero, flips the flag.
	- A property at its class default is absent from the asset, so editing it means writing it in. UAssetAPI writes properties in schema order, so appending one to an export's data is safe.
	- A struct override replaces the whole inherited struct. Editing one field of an inherited struct copies the template's struct in first.
	- Array elements are named by their index.

### Gameplay tag ini

Checked on 1.4.0.5 (Steam build 27091646), 2026-12-05, against the UE 5.6.1 source and in game.

- `DefaultGameplayTags.ini` lists tags as `+GameplayTagList=(Tag="...",DevComment="")` and redirects as `+GameplayTagRedirects=(OldTagName="...",NewTagName="...")`, under `[/Script/GameplayTags.GameplayTagsSettings]`.
- The engine applies redirects when it loads cooked assets and saves, so every asset and save that names the old tag follows the redirect.
- A redirect applies even while its old tag stays registered. It takes priority over a registered tag of the same name (`GameplayTagsManager.cpp`, `RequestGameplayTag`). Redirects are looked up in one hop.
- The game's own `DefaultGameplayTags.ini` redirects `Dmr.SVDS` to `SniperRifle.SVDS` (under `Inventory.Items.Weapons.`), so a weapon moved to a tag named `Dmr.SVDS` resolves back to `SniperRifle.SVDS`.
- The engine loads every ini in `Test_C/Config/Tags/` as a tag source, a file inside a mod pak in `~mods` included. The file name is free, so mods don't overwrite each other's tag files.
	- A tag file is read as a standalone config file, which takes no `+`/`-` line prefixes: `+GameplayTagList=` is stored under the literal key `+GameplayTagList` and never read. Plain repeated `GameplayTagList=(Tag="...",DevComment="")` and `GameplayTagRedirects=(OldTagName="...",NewTagName="...")` lines each add an entry, under `[/Script/GameplayTags.GameplayTagsList]`.
	- A tag file adds tags and redirects. It can't remove a tag or a redirect another file declares.
- Removing a tag or redirect of `DefaultGameplayTags.ini` without replacing it takes a later layer of the same config hierarchy, whose `-GameplayTagList=` line removes an exact match. The engine fixes those file names, e.g. `Test_C/Config/GeneratedGameplayTags.ini` and `Test_C/Config/Windows/WindowsGameplayTags.ini`, so each is a single slot two mods can't share. The game ships no `BinaryConfig.ini`, so the engine looks for these files at runtime, in mounted paks too. From the source only, not checked in game.

## New assets in a mod pak

- The engine loads a class or asset that exists only in a mod pak, though the game's `AssetRegistry.bin` doesn't list it.
- A new item definition (`IRRItemDefinition`) at a new path in a mod pak loads with every property intact: tag, texts, vendor row, item class and container grids. Loading it isn't enough for the game to use it as an item. See Gameplay tags.

## Gameplay tags

- The game finds an item's definition by its tag, `ItemIdentifier`, through `/Script/Test_C.InventoryFunctionLibrary:GetItemDefinitionFromTag`. It returns nothing for a tag the gameplay tag manager doesn't know, so an item with an unregistered tag isn't usable even though its definition loads.
- How an unregistered item tag shows in the hideout vendor:
	- The item is listed as "Item Name" with no model.
	- Buying it fails with "not enough inventory space", whatever space the player has.
	- The vendor search still finds it by its real name.
	- The `ResetVendor` console command doesn't change any of this.
- A tag file under `Test_C/Config/Tags/` in a mod pak registers its tags and redirects, written without `+` prefixes (see Gameplay tag ini). `likhos-rebalance` moves weapons between classes this way.
- `Test_C/Config/DefaultGameplayTags.ini` in a mod pak replaces the game's whole file. Two paks that each carry it conflict, and the one that loads last decides which tags exist.
- A weapon moved to a new tag through a redirect keeps working in a save made before the move. Checked on 1.4.0.5 (Steam build 27091646), 2026-12-05, with an SVDS saved under `Dmr.SVDS` and loaded under `Dmr.SVD`.
- At startup the game log prints the inventory tag dictionary co-op peers must match, as `LogInventoryHandler: ... inventory tag table <hash> (<count> tags)`. A peer with another dictionary is refused at join. The count was 1576 with the vanilla tag list on 1.4.0.5.

## Items

- An item definition with no `ItemProperties.DefaultDimensions` override takes 1 × 1. Keys have none. `ID_Key_Intel_Case` overrides it with `X` (-1, 1) and `Y` (-1, 1), which is 2 × 2.
- A container's accepted items are the `SupportedItems` instances of each `ItemContainers` entry (`InventorySpatialContainerSettings`). Each instance is a `UISI_*` class that carries a default tag list, and an instance can override that list.
- Container items, checked on 1.4.0.5 (Steam build 27091646), 2026-12-06, with the IFAK and MFAK turned into containers by a pak:
	- At runtime an inventory component's `MainContainers` holds each container item's storage as its own `FMainContainer`, whose `MainContainerUID` is the item's `ItemUID`. Its `ContainerElements` hold one element per entry of the definition's `ItemContainers`.
	- The save keeps each item's state, so a definition change doesn't reach items already saved. An IFAK saved before the pak loads with no storage under its UID and keeps its old `CurrentStats` (weight, uses as `Inventory.Stats.Durability`, usage time).
	- Comparing each item's definition `ItemContainers` count with its storage's `ContainerElements` count flags only the converted items: no weapon, rig, case or other item in a player inventory of 37 main containers and a stash of 144 differed.
	- Rebuilding an item in place fixes it: `InventoryComponent:RemoveItem(item, true, true)` with the item read from `MainContainers`, then `AddDefaultItem` with a Lua table default item (`ItemType` 1, Manual, plus `ItemDefinition` and `Count`), the holder's index from `GetMainContainerIndexByUID`, the old `ContainerIndex`, `SlotIndex` and `bRotated`, and the old `ItemUID`. The item comes back in the same slot under the same UID, with storage built from the current definition, in both the player inventory and the stash. The save keeps it across a restart.
	- A container item spawned after the pak, e.g. bought from the vendor, has its storage from the start.
- Magazines and ammo, checked on 1.4.0.5 (Steam build 27091646), 2026-12-06, in the hideout:
	- A magazine definition (tag under `Inventory.Items.Attachments.Mag.`) has one `ItemContainers` entry of class `U_Ammunition_C`, an `InventoryEquipToContainerSettings`, whose `SupportedItems` list the calibers it takes. The AR-15 magazines list `UISI_556` and `UISI_x300_Blackout`.
	- A magazine's rounds are items in its own storage, the main container under its `ItemUID`. The storage can hold several stacks, e.g. 5.45 PS 3, BP 18, PS 9. Its capacity is that storage's container settings `MaxEquippedCount`: 60 for the PMAG, 30 for the AK-12 magazine, 10 for the SKS magazine. `InventoryFunctionLibrary:GetMagCapacity` can't be called from UE4SS Lua: its out params take no table.
	- Loose rounds are stackable (`MaxStack` 60), tagged `Inventory.Items.Ammunition.Rounds.<caliber>.<type>`, e.g. `556x45.M855`, `x300 Blackout.M62`. A weapon's chambered round is an item in the weapon's own storage.
	- The SKS loads each round with one `InventoryComponent:RequestInternalReload(Bullets, NewMainContainerUID)`, the loose stack and the magazine's storage UID. It splits one round off with `RequestMoveItem` into that storage, merging it into the same type's stack there, and lowers the source with `RequestUpdateItem`. The same call with a detachable magazine's `ItemUID` loads that magazine, and the round is saved like a manual load. In single player it applies before the call returns: a stack's `Count` read from the component's arrays afterwards is already one lower.
	- A round loaded into a magazine merges only into the storage's last stack, and only when that stack is the same type. Otherwise it starts a new stack at the end, so the storage keeps the load order. Checked on 1.4.0.5, 2026-12-15, in the hideout: an AK-12 magazine loaded by hand with 5.45 BP 3, PS 3, BP 3, then given 3 PS by `RequestInternalReload`, held `BP 3, PS 3, BP 3, PS 3` in its `ContainerItems` order. Not checked: whether firing takes rounds by that order.
	- `InventoryFunctionLibrary:PostInventoryAudioEvent(pawn, event)` plays a Wwise event heard in first person, in the hideout and in a raid. The event keeps its own volume and routing, so the SKS round insert played this way follows the Guns volume slider. The SKS round insert is `/Game/WwiseAudio/Events/Default_Work_Unit/Weapons/Firearms/Play_SKS_LoadBullet` (`pakchunk0`).
	- The in-use lock of an item is on its inventory tiles only. Before each round the SKS reload calls `ItemWidget:HandlePickupStateUpdated` with state `Pending` (`EPickupState` 1) on every live `W_InventoryItem_C` tile of the ammo stack, which flashes, can't be moved and has its context actions disabled. The item's `CurrentState`, the component's `PickupState` and the tile's drag and context menu flags stay unchanged. A mod calling it with `Pending` on any item's tiles locks them the same way, and `None` (0) unlocks them.
	- Food and drink heal over time, checked on 1.4.0.5 (Steam build 27091646), 2026-12-07, in the cooked assets:
		- A provision definition's `ItemStats` has a `U_HealOverTime_C` entry whose `StatEffect` is an `SGE_Attribute_Modifier_OverTime_C` export (`/Game/Blueprints/SimpleGameplayAbilitySystem/Effects/SGE_Attribute_Modifier_OverTime`) on `Character.Attributes.Health`. The `ItemStats` entry's own `Value` is -20 on every provision.
		- `Amount` is the total heal: each tick adds `Amount × TickInterval / DurationMagnitude`. The class default is `Amount` 6, `DurationMagnitude` 60, `TickInterval` 10, and no provision overrides `TickInterval`.
		- Vanilla `Amount` / `DurationMagnitude`: beef stew 12 / 180, corn 4 / 120, sardines 10 / 150, soup 2 / 180, squid 13 / 150, tuna mix 9 / 180, pork pâté 8 / 120 (checked 2026-12-11; it has no stamina boost stat), chips 5 / 90, cornflakes 2 / 120, peanut butter 7 / 180, squid chips 4 / 90, condensed milk 1 / 90, milk 3 / 150, misprinted condensed milk 6 (class default) / 120, water 1 / 150, Bia Saigon -2 / 150, Bière Larue -1 / 120.
	- The food and drink stamina buff, checked on 1.4.1.0 (Steam build 27458568), 2026-12-17, in the cooked assets: a provision's `U_StaminaBoost_C` stat entry's `StatEffect` is an `SGE_Stamina_Influence_C` export (`/Game/Blueprints/SimpleGameplayAbilitySystem/Effects/SGE_Stamina_Influence`) holding `Stamina Identifier`, `Influence`, `DigestTime` 10 and `DurationMagnitude`. Every provision's vanilla `DurationMagnitude` equals its heal's (90 to 180), so it is taken as the buff's length in seconds. Not checked in game.
	- When food and drink apply, checked on 1.4.1.0 (Steam build 27458568), 2026-12-17, in the cooked assets:
		- A provision's use action `IA_UseInventoryItem_C` names the first person montage in `Character Montage.FP_Animation`. Its `On Interaction Item Notify` event calls `ApplyEffects` on the montage notify named `Use`, a `PlayMontageNotify` branching point. Beer and Bière Larue also have a `Drop` notify after it. No montage or segment sets a play rate other than 1.
		- The `U_UsageTime_C` stat (`Inventory.Stats.Usage Time`) only formats its value for the item's stat panel through `GetStatValueText`. Every provision's is 5. Neither `IA_UseInventoryItem` nor `SGA_UseItem` names it. Whether native code reads it is not checked.
		- `Use` notify time / montage length in seconds: Bia Saigon `AM_FP_Beer_Eat1` 2.85 / 3.63, Bière Larue `AM_FP_Soda_Can_Eat` 3.35 / 4.23, cornflakes 3.33 / 3.70, chips 6.10 / 6.80, squid chips 5.97 / 6.80, milk 6.01 / 7.13, condensed milk and misprinted condensed milk `AM_FP_Con_Milk_Eat1` 6.51 / 7.67, water 6.63 / 7.37, corn 7.49 / 8.97, pork pâté 7.63 / 8.97, sardines 7.57 / 8.97, soup 7.73 / 8.97, tuna mix 7.51 / 8.97, beef stew 8.01 / 8.97, squid 8.01 / 8.97, peanut butter 8.81 / 9.87.
	- An ammo definition's `ItemStats` carry penetration under config class `U_Penetration_C` and damage under `U_Damage_C`. Armor piercing rounds trade damage for penetration: 5.56 FMJ 22 / 64, M855 32 / 56.
	- `InventoryFunctionLibrary:GetVendorComponent(pc)` returns the hideout's vendor component, and nothing in a raid (Delta). `VendorComponent:GetVendorDefaultItemFromItemIdentifier(tag)` takes the item tag alone and returns the vendor row, `MarketAvailability.DefaultMarketPrice` being the price: 5.45 PS 3, 5.45 BP 12, 5.56 M855 13, 7.62x39 HP 3.
- Magazine reload, checked on 1.4.0.5 (Steam build 27091646), 2026-12-09, in the UE4SS object dump and in game in the hideout:
	- The player reload is the native ability `SimpleGameplayAbility_Reload`, Blueprint class `SGA_Reload_C`. Every weapon actor's `BP_WeaponComponent` holds an instance, the hideout's racks included. Its `ReloadData` holds the plan: `WeaponContainer`, `WeaponMagContainerIndex`, `WeaponMagSlotIndex`, `UnloadMag`, `UnloadContainer`, `bUnloadRotated`, `UnloadSlotIndex` (the target's container index), `UnloadContainerSlot` (the target's slot index), `ToLoadMag`, `ToLoadBullets`, `ToLoadBulletCount`. The plan is filled before the reload's first inventory request and stays after the reload ends.
	- With free rig space a reload is two `InventoryComponent:RequestMoveItem` calls: holster moves the old magazine to the planned cell about 0.1 s before the Mag_Out montage completes, and draw moves the new magazine into the weapon about 0.25 s after.
	- With no free rig cell the plan has no unload target (`UnloadContainer.MainContainerUID` zero, indices -1) and `bEmergencyReload` is true. The old magazine leaves with `RequestDropItem(Count 1, bDropInPlace true, bForceDrop false)` and the draw follows about 0.5 s later. The player's own quick reload also sets `bEmergencyReload` and drops, but keeps an unload target.
	- Requests made by the reload fire Lua hooks. `QUA_Character:ReloadStart` and `ReloadStop`, `OnReloadMontageInterrupted` and the `QuarantineInterface:Notify_Mag*` functions hook but never fire. Sprint doesn't interrupt a reload.
	- `RequestSwapItem` between the weapon's magazine and a rig magazine trades their places, and applies about 0.22 s after the call returns. `ExecutePendingItemSwap` doesn't fire a hook. `CanSwapItems` is callable from Lua with tables for its out params.
	- A `RequestDropItem` pre-hook that sets `Count` to 0 stops the drop. A `RequestMoveItem` of a magazine to the weapon slot it already sits in leaves it there.
	- Checked on 1.4.0.5, 2026-12-15, in game in the hideout with a P90 and the Wartech rig: `RequestSwapItem`'s `bARotated` is item A's rotation in item B's cell. A swap whose `bARotated` doesn't fit the cell takes the weapon's magazine out and drops it on the ground, even when the reload's `RequestDropItem` had its `Count` set to 0. The P90 magazine sits rotated in the Wartech rig (`ContainerItem.bRotated` true): the rig has only vertical 1x2 slots and the magazine is horizontal by default, so every P90 magazine in it is rotated. An an AK-12 swap with `bARotated` false lands in the same rig. `CanSwapItems(ItemA = rig magazine, ItemB = weapon magazine, bARotated false, ...)` returned true for the rotated P90 magazine, and its out tables come back keyed by param name: `{ OutBSlotIndex = 0 }` and `{ bOutBRotated = true }`, the rotation the weapon's magazine needs in the rig cell.
	- Checked on 1.4.1.0, 2026-12-18, in game on Delta as a co-op client: a client's own reload, with a full rig, fires no `InventoryComponent:RequestDropItem`, `RequestMoveItem` or `RequestSwapItem` hook on the client. The reload's inventory requests run on the host only.
- Timed magazine loading, checked on 1.4.1.0 (Steam build 27444198), 2026-12-16, in the UE4SS object dump, the cooked assets and in game on Bunker and in the hideout:
	- Dropping a loose stack on a magazine is one `InventoryComponent:RequestMoveItem(comp, comp, stack, magazine ItemUID, 0, -1, false, true, nil)`. In a raid it starts a timed load operation, `InventoryComponent.MagLoadOperation` (`IRRMagLoadOperation`), for that magazine and stack. The same call from Lua does the same, and so does `TryMoveItem`, which makes it. The operation takes the stack by its UID: `RoundsTotal` is the lesser of the stack's rounds and the magazine's free space, whatever `Count` the passed item carries. There is no `TryStartMagLoad`.
	- `IRRMagLoadOperation` holds `Mode` (`EIRRMagLoadMode` None 0, Load 1, Unload 2), `Serial`, `MagUID`, `MagIdentifier`, `AmmoUID`, `RoundsDone`, `RoundsTotal`, `bWaitingForHands`, `MagRoundsAtStart`, `MagCapacity`, `SecondsPerRound`, `RoundStartServerTime` and `EndReason` (`EIRRMagLoadEndReason` None 0, Completed 1, MagFull 2, MagEmpty 3, AmmoGone 4, NoSpace 5, Cancelled 6, MagMoved 7, Replaced 8, OwnerDead 9, Failed 10). The component also has `IsMagLoadActive`, `IsItemInMagLoad(ItemUID)`, `GetMagLoadTotalProgress`, `GetMagLoadRoundProgress`, `CancelMagLoad` and the delegates `OnMagLoadStarted`, `OnMagLoadProgress` and `OnMagLoadEnded(Operation, Reason)`.
	- The operation runs the ability `InventorySettings.MagLoadAbilityClass`, `SGA_MagLoad_C` (`/Game/Blueprints/SimpleGameplayAbilitySystem/Abilities/`), a Blueprint subclass of the native `SimpleGameplayAbility_LoadMagazine` with no script: `LoadSecondsPerRound` 0.25, `UnloadSecondsPerRound` 0.2, `bPlayHandsAnimation` true, montages `AM_FP_LoadMag_General` and `AM_TP_LoadMag_General`, and `BlockAbilitiesWithTags` running, sprinting, firing, reloading, inspecting, equipment slots and interact. `LoadIntervalScale` 0.75 and `LoadRampRounds` 20 come from the native class default.
	- A raid operation first waits about 2.1 s for the hands (`bWaitingForHands`) while the weapon holsters, then lands a round every `SecondsPerRound`: 0.25 s, shortening each round to 0.1875 s at round 20, so 30 rounds take about 8.5 s. Each round is a one-round `RequestMoveItem` into the magazine and two `RequestUpdateItem`. It ends with `Mode` 0 and `EndReason` Completed once `RoundsTotal` is done, whether that emptied the stack or filled the magazine.
	- A new operation started the frame the previous one completed waits for the hands again, so the weapon draws and holsters between them. A `RequestMoveItem` while an operation runs replaces it at once with a new `Serial`, no hands wait, the per-round time back at 0.25 s and the tile's ring restarted.
	- Lua can write a running operation's fields in solo play. Assigning `AmmoUID` and `RoundsTotal` on the struct read from `comp.MagLoadOperation` changes the live operation, with no whole-struct write needed. The operation takes each round from the stack `AmmoUID` names at that moment, so after a write to another stack the next round is that stack's type. The `Serial` stays, the hands don't wait again and the per-round time keeps ramping. A `RoundsTotal` raised from 7 to 30 ran on to Completed at 30. The tile ring and the HUD follow the new total. The in-use flash stays on the stack the operation started from. A stack that empties before `RoundsTotal` is done ends the operation with `EndReason` AmmoGone at the next round, about 0.2 s later. Not checked: a co-op client, where the write reaches only its replicated copy.
	- The component holds its own ability instance in `InventoryComponent.MagLoadAbility`, reused for every load and unload and never listed in the pawn's `GameplayAbilityComponent.GrantedAbilities`. While it runs, the component grants `SimpleGameplayAbility_StopMagLoad` (`SimpleGameplayAbility_LoadMagazine:StopAbilityClass`), the weapon's own abilities are withdrawn, and `SGA_EquipPrimary_C` draws the weapon again after the end. `GameplayAbilityComponent:TryStartAbilityByClass(SGA_MagLoad_C)` returns false. `TryStartAbility(instance, true)` starts a new instance that holsters nothing and stays active until interrupted. Read from Lua, `GetActiveAbilities()` holds nothing usable and the `ActiveAbilities` property lists them.
	- Lua can run a load operation of its own in solo play, in a raid and in the hideout. Write every field of `comp.MagLoadOperation` field by field (a new `Serial`, `Mode` Load last, `bWaitingForHands` true), then call `comp:OnRep_MagLoadOperation(old)` with the previous operation as a table. That starts the component's ability as on a real load: the weapon holsters, the load progress widget shows, and about 2.1 s later the game clears `bWaitingForHands` itself. `ServerMagLoadHandsReady(Serial)` fires no Lua hook. The component then lands rounds itself on a native timer it sets from `SecondsPerRound` when a round starts, and ends a faked operation with `EndReason` MagMoved when the first round is due. A `SecondsPerRound` of 100000 keeps any round from coming due, and a later write to it doesn't move the timer, so the operation stays in Load until Lua ends it. Rounds loaded meanwhile with `RequestInternalReload`, each followed by a `RoundsDone` write and the OnRep, fill the ring and play the round sound. Writing `Mode` 0 and `EndReason` Completed and calling the OnRep ends it cleanly. `CancelMagLoad`, aiming and right mouse button end it with Cancelled. The weapon draws again either way. The source stack's tile doesn't flash. On a co-op client (checked 2026-12-17 on Quarry) the operation is known to the client alone: the holster, the ring and the widget work, but the server ignores its hands-ready call, so `bWaitingForHands` never clears by itself, and `CancelMagLoad` and right mouse button leave it running with the weapon holstered. A load the server starts meanwhile can take the same `Serial` and then hangs in its hands wait. Clearing `bWaitingForHands` from Lua, and ending with `Mode` 0 and `EndReason` Cancelled, each followed by the OnRep, both work there. A `RequestInternalReload` from a client shows in its inventory about 0.2 s after the call, not within it.
	- Right mouse button, the tile's X and `CancelMagLoad` called from Lua end the operation with `EndReason` Cancelled. The X calls `MagLoadProgressWidget:HandleStopClicked`, and neither it nor right mouse button fires a Lua hook on `CancelMagLoad` or `ServerCancelMagLoad`.
	- In the hideout `RequestMoveItem` and `TryMoveItem` move the rounds within the call and start no operation.
	- A partial move destroys ammo. In the hideout a `TryMoveItem` of a Lua table copy of a stack's `ContainerItem` with `Count` 1 put one round in the magazine and the rest of the stack was gone: four such calls loaded 4 rounds and lost over 100. A `RequestMoveItem` of a copy with `Count` 3 put 3 rounds in. What it left of the source stack wasn't checked.
	- The Unload context menu calls `TryStartMagUnload(Mag)`, which sends `ServerStartMagUnload` and starts an Unload operation at 0.2 s a round.
	- The magazine tile's ring and X are `W_ItemAmmuntionLoad_C` (the tile's `MagLoadProgress`, a `MagLoadProgressWidget`), and the weapon HUD's is `W_ShowMagLoading_C` in `W_WeaponUI`. Both read the operation natively. `MagLoadWidgetBase:ProgressDisplay` (`EIRRMagLoadProgressDisplay` Operation 0, Round 1, MagFill 2) is Operation on the tile rings and MagFill on the HUD. A live tile ring set to MagFill follows the magazine's fill across replaced operations.
	- A running operation flashes its stack's tile in the in-use look. Calling `ItemWidget:HandlePickupStateUpdated` with `Pending` on a tile every frame freezes it dimmed instead of flashing.
	- `InventoryFunctionLibrary:GetMagRoundSound(WorldContextObject, MagIdentifier, bUnload)` returns a magazine's round sound from `InventoryEnhancedUISettings`: `sfx_wea_foley_general_fill_mag` for the AK-12 magazine. The operation plays it itself.
	- `RequestInternalReload` still loads one round at once, in a raid too, outside any operation.
	- A drop on an inventory slot is handled natively: `W_InventorySlot_C:OnDrop` only highlights the slot.
- Keys sit under `Inventory.Items.Keys`, including the three HAS keycards. Quest items, including `Key Card A` and the `USB Drive`, sit under `Inventory.Items.Quest`, and the USB hacking devices sit under `Inventory.Items.Barter.Electronics`.

## Hideout vendor

- The vendor reads `DT_Vendor_Old` (`/Game/Blueprints/InventorySystem/Vendor/`, `pakchunk6`) through `DA_VendorSettings`. `DefaultGame.ini` names a `DT_Vendor1` that no pak holds.
- A row (`IRRVendorDefaultItem`) is keyed by the name in the item's culture invariant `ItemAppearance.VendorRow` text (`VendorComponent:GetVendorRowFromItemDefinition`). It holds `ItemData.ItemDefinition`, `ItemRarityTag`, stock counts and restock rate, `FactionAvailability` (faction tag, `RequiredLoyaltyLevel`) and `MarketAvailability` (`DefaultMarketPrice`, black market price, sell flags).
- The table has rows that log an `invalid row 'None'` DataTable warning in the vanilla game too.
- Medical rows, checked on 1.4.0.5 (Steam build 27091646), 2026-12-03. `ID_Health_Injector` has no row.

	| Item definition | `ItemRarityTag` | `FactionAvailability` | `RequiredLoyaltyLevel` |
	|---|---|---|---|
	| `ID_Bandage` | Tier 1 | GREYFOR | 0 |
	| `ID_Improv_Splint` | Tier 1 | GREYFOR | 0 |
	| `ID_Painkiller` | Tier 1 | BLUEFOR | 0 |
	| `ID_Compression_Bandage` | Tier 1 | BLUEFOR | 0 |
	| `ID_Saline_IV` | Tier 1 | BLUEFOR | 0 |
	| `ID_Aluminium_Splint` | Tier 2 | BLUEFOR | 25 |
	| `ID_CAT_Tourniquet` | Tier 2 | BLUEFOR | 25 |
	| `ID_IFAK` | Tier 2 | BLUEFOR | 25 |
	| `ID_Blood_IV` | Tier 2 | BLUEFOR | 25 |
	| `ID_MFAK` | Tier 3 | BLUEFOR | 50 |
	| `ID_Adrenaline_Injector` | Tier 1 | OPFOR | 0 |
	| `ID_Morphine_Injector` | Tier 2 | OPFOR | 25 |
	| `ID_Revive_Syringe` | Tier 2 | OPFOR | 25 |
- A pak mod that adds a vendor item replaces the whole table. It then conflicts with any other mod that replaces it, and it needs a rebuild after every game patch.

## Maps

Checked on 1.4.0.5 (Steam build 27091646), 2026-12-03.

- Each map has a data asset `MD_<Map>` in `/Game/Blueprints/MissionSystem/DataAssets/Maps/` (`pakchunk0`). It holds `MapTag`, `Faction`, `Difficulty`, `Level` and `LevelName`, weather and infill locations, and no loot settings.
- `MD_*.Faction`: Bunker GREYFOR, Quarry BLUEFOR, Outskirts BLUEFOR, Delta OPFOR.
- Bunker is a single level, `/Game/Maps/Testing/LVL_Bunker` (`pakchunk0`).
- Quarry, Delta and Outskirts are World Partition levels in `/Game/Maps/Gameplay/` (`pakchunk1`, `pakchunk2` and `pakchunk4`), each with a `_Generated_` folder of cells. Their loot containers, `BP_IRRLevelManager_C` and `BP_LevelTrigger_Zone_C` actors are in the persistent `LVL_<Map>.umap`. No cell names a med box or the level manager.

## Loot

Checked on 1.4.0.5 (Steam build 27091646), 2026-12-03.

### Container presets

- A loot container preset (`/Game/Blueprints/InventorySystem/Presets/Container/Final/DA_LootContainer_*`, `pakchunk6`) has `ContainerTags` and `ContainerSlots`. A slot's `LootSettings` references a `LootGenerationSettings` export of the same asset.
- `LootGenerationSettings` in the med box presets sets `bUseCurve`, `ItemCountChanceCurve`, `MinGeneratedItems`, `MaxGeneratedItems`, `ItemTypeSpawnWeights` (tag to float), `RaritySpawnWeights` (rarity tag to float) and `LootConditions`, which references a `LootCondition_DuplicatePolicy` export.
- The presets also hold `DefaultItemsContainers_LEGACY`, with `RandomItemParameters` that name single items in `ItemSpawnChances`.
- `DA_LootContainer_MedBox_01` and `_02` have `ContainerTags` `Loot.Container.Medical`.
- The med box actors `BP_LootContainer_MedBox_01` and `_02` are in `/Game/Environment/Blueprints/Gameplay/LootContainers/` (`pakchunk31`). Each one's `BP_InventoryComponent` sets `ItemsPreset`, and the Blueprint imports `DA_LootContainer_MedBox_01` or `_02` respectively.
- No placed med box in `LVL_Bunker` or `LVL_Quarry` overrides `ItemsPreset` or any loot setting. Their inventory components set only `DefaultContainerList_LEGACY`, `DefaultStorageSetting`, the vendor, reward and gunsmith container settings and `RepMainContainers`. The levels name no `DA_LootContainer_*` asset.
- Placed med boxes, `MedBox_01` + `MedBox_02`: Bunker 14 + 7, Quarry 50 + 42, Delta 52 + 31, Outskirts 35 + 24.

### Medical item definitions

- Medical item definitions (`ID_*` in `/Game/Blueprints/InventorySystem/Items/Medical/`) carry no rarity tag. Item tiers are in `DT_Vendor_Old`, listed under Hideout vendor.
- `ItemRandomParams.ItemSpawnChances_Container` is set on `ID_Revive_Syringe` (0.5), `ID_Saline_IV` (0.5) and `ID_MFAK` (0.25). `ID_Revive_Syringe` also sets `ItemSpawnChances_Attachment` 0.5. The other medical definitions set neither.

### Loot modifiers

- The loot context classes are `BP_LootContext_*` in `/Game/Blueprints/InventorySystem/Objects/LootContext/` and the native `LootContextModifier`. Their fields are `RequiredContainerTags`, `BlockedContainerTags`, `RequiredQueryTags`, `ItemSpawnMultipliers`, `RaritySpawnMultipliers`, `ContainerSpawnCountMultiplier` and `AdditionalLootConditions`. `LootCondition_Faction` has `SupportedFactions`.
- Class defaults of the contexts:

	| Class | `RequiredContainerTags` | Other fields |
	|---|---|---|
	| `BP_LootContext_Night` | `Loot.Container`, `Loot.LooseLoot` | `RequiredQueryTags` `World.Time.Night`, `RaritySpawnMultipliers` Tier 3 2, Tier 4 2 |
	| `BP_LootContext_IncreasedRarity` | `Loot.Container`, `Loot.LooseLoot` | `RaritySpawnMultipliers` Tier 3 1.5, Tier 4 1.5, `ContainerSpawnCountMultiplier` 1.25 |
	| `BP_LootContext_IncreasedFood` | `Loot.Container.Crate`, `Loot.Container.Jacket`, `Loot.LooseLoot` | `ItemSpawnMultipliers` `Inventory.Items.Provisions` 10, `ContainerSpawnCountMultiplier` 1.5 |
	| `BP_LootContext_IncreasedHousehold` | same | `Inventory.Items.Barter.Household Items` 10, 1.5 |
	| `BP_LootContext_IncreasedTools` | same | `Inventory.Items.Barter.Tools` 10, 1.5 |
	| `BP_LootContext_IncreasedCollectibles` | same | `Inventory.Items.Barter.Collectibles` 10, 1.5 |

- A level sets modifiers in two places:
	- Map wide: `StartupGlobalLootModifiers` of the placed `BP_IRRLevelManager_C`.
	- Per zone: `Modifiers` of a `BP_LootModifierComponent_C` on a `BP_LevelTrigger_Zone_C`, whose `ZoneTag` is `Maps.<Map>.<Zone>`.
	- Either holds context instances or inline `LootContextModifier` objects.
- Map wide modifiers:

	| Level | `StartupGlobalLootModifiers` |
	|---|---|
	| `LVL_Bunker` | `LootContextModifier`: required `Loot.LooseLoot`, `Loot.Container`; blocked `Loot.Container.Medical`; `LootCondition_Faction` GREYFOR |
	| `LVL_Quarry` | `BP_LootContext_Night`; `LootContextModifier`: required `Loot.Container.Military`; blocked `Loot.Container.Medical`; `LootCondition_Faction` BLUEFOR |
	| `LVL_Delta` | `BP_LootContext_Night`; `LootContextModifier`: required `Loot.LooseLoot`, `Loot.Container`; blocked `Loot.Container.Medical`; `LootCondition_Faction` OPFOR |
	| `LVL_Outskirts` | `BP_LootContext_Night` |

- Zone modifiers. Contexts are at their class defaults unless fields are listed.

	| Level | Zone | Modifiers |
	|---|---|---|
	| `LVL_Bunker` | Med Bay, Cave | IncreasedRarity |
	| | Food Storage, Industrial Zone | IncreasedFood |
	| | Control Room | `LootContextModifier`: required `Loot.Container.Jacket`, `Loot.Container.Crate`, `Loot.LooseLoot.Generic`; `Inventory.Items.Barter.Collectibles` 10 |
	| `LVL_Quarry` | Military Base | IncreasedRarity |
	| | Factory | `LootContextModifier`: required `Loot.Container.Jacket`, `Loot.Container.Crate`; `Inventory.Items.Barter.Tools` 6; `ContainerSpawnCountMultiplier` 1.5 |
	| | Fishing Village | `LootContextModifier`: required `Loot.Container.Jacket`, `Loot.Container.Crate`; `Inventory.Items.Barter.Household Items` 4, `Inventory.Items.Barter.Collectibles` 4 |
	| `LVL_Delta` | Warehouse | IncreasedRarity |
	| | School | IncreasedCollectibles |
	| | Western Village, Eastern Village | IncreasedFood, IncreasedHousehold |
	| `LVL_Outskirts` | Warehouse Compound | IncreasedRarity |
	| | Bike Shop | IncreasedRarity, IncreasedCollectibles |
	| | Train Station | IncreasedCollectibles |
	| | Gas Station | IncreasedFood, IncreasedTools |
	| | Construction Yard | IncreasedTools |

## NPC loadouts

Checked on 1.4.0.5 (Steam build 27091646), 2026-12-03.

- An NPC loadout preset (`/Game/Blueprints/InventorySystem/Presets/Container/AI/<IGC|UICS|VLF>/DA_Inventory_AI_*`, class `IRRItemsPreset`) fills each of its `ContainerSlots` from a `LootGenerationSettings` export of the same asset. The weapon slot (`ContainerIndex` 0) rolls the weapon from `ItemTypeSpawnWeights` keyed by weapon tag.
- A slot's `PostProcessors` run after it is filled. The weapon slot runs `LootPostProcessor_WeaponAttachmentBuild` and the rig slot `LootPostProcessor_AddWeaponMagToRig`. Both are native. `LootPostProcessor_AddWeaponMagToRig` exposes only `SearchContainerItemTags` and `bOnlySearchEquipToSlots`, and the presets set neither.
- The weapon spawns with its weapon preset's mag. A 300 BLK weapon, i.e. the Honey Badger or the Rattler as Likho's Rebalance rechambers it, has a 300 BLK mag (`DA_AR-15_Colt_A2_Stanag_x300_Blackout_30Rnd`).
- The spare mag `LootPostProcessor_AddWeaponMagToRig` puts in the rig is loaded with 5.56 for a 300 BLK weapon, as seen in game. `ID_AR-15_Colt_A2_Stanag_556x45_30Rnd` is the one AR-15 30Rnd mag item for both calibers. Its ammo container lists `UISI_556` first and `UISI_x300_Blackout` second, and the fill ignores the weapon's chamber and mag well filters. No asset sets the round, so a pak can't fix it without changing every AR-15 NPC's spare mags. Not checked: whether the fill always takes the first round or picks one at random.

## Bullets

Checked on 1.4.0.5 (Steam build 27091646), 2026-12-07, in the UE4SS object dump, the cooked assets and in game on Delta.

- Bullets are EasyBallistics actors: `/Script/EasyBallistics.EBBullet`, subclassed by the native `/Script/Test_C.BaseBullet`, then `/Game/Blueprints/Bullets/BP_MasterBullet.BP_MasterBullet_C`, then one class per round, e.g. `/Game/Blueprints/Bullets/12x70/BP_Bullet_12x70_Slug.BP_Bullet_12x70_Slug_C`.
- Bullet actors are pooled (`EBBullet` `EnablePooling`, `MaxPoolSize`, `Pooled`): one actor is created and then reactivated (`EBBullet:ReactivationBroadcast`) for later shots.
- These register a Lua hook that never fires: `EBBullet:OnImpact` (flags `0x08820C00`, a native Blueprint event), `Spawn`, `SpawnWithExactVelocity`, `OnTrace`, `OnDeactivated`, `Deactivate` and `CollisionFilter`, `WeaponComponent:SpawnBullet`, `SpawnBullet_Server`, `SpawnBullet_Networked`, `K2_SpawnBullet`, `TriggerFire`, `LocalFireWeapon` and `K2_OnBulletImpact`, and `GeneralFunctionLibrary:TryApplyBulletDamage`.
- `/Script/Test_C.WeaponComponent:OnBulletImpact_Server` (flags `0x00A20CC0`, a reliable server RPC) and `OnBulletImpact_MC` fire once per bullet impact, on the shooter's `BP_WeaponComponent_C`. Seen for the player's shots only. Their params are `SpawnTransform`, `HitResult`, `Penetrated`, `EffectiveRange` and `BulletData`, the round's `IRRItemDefinition`, so `BulletData.ItemIdentifier` is the round's tag.
- In their `HitResult`, `Component:Get()` is the hit component and `ImpactPoint` the hit location. `HitObjectHandle.Actor` can't be read from Lua ("unable to retrieve property 'Actor' mapped to ActorInstanceHandle"). `HitObjectHandle.ReferenceObject` is the component on `_Server` and the actor on `_MC`.
- A bullet that goes into an object makes two impacts on it in the same frame, the first with `Penetrated` true and the second false, a few centimeters apart, with the same `SpawnTransform`. One that goes through also makes an impact on whatever is behind.
- The player's weapon component's owner chain is `BP_WeaponComponent_C`, the weapon (e.g. `BP_Saiga-12K_C`, `BP_Benelli_M2_C`), then `BP_IRR_PlayerCharacter_C`.

## Doors

Checked on 1.4.0.5 (Steam build 27091646), 2026-12-07, in the cooked assets (`pakchunk0`) and in game on Delta.

- Every door is `/Game/Blueprints/InteractionSystem/Actors/Door/BP_Door_Master.BP_Door_Master_C` or a child of it. Locked children: `Quarry/BP_Door_Quarry_Locked`, `Delta/BP_Door_Delta_Locked` and `Quarry/BP_Door_Electric`. Placed locked doors in `LVL_Delta` are named after other children too, e.g. `BP_Door_Delta_Open_C_UAID_...` and `BP_Door_Delta_Open_New_C_UAID_...`.
- Door state is gameplay tags on the door's `BP_GameplayTagsComponent` (native `GameplayTagsComponent`, `OwnedGameplayTags`, `UpdateGameplayTags(ToAdd, ToRemove)`): `Interactable.Door.Locked`, `.Open`, `.Peak` and `.Undiscovered`.
- `KeyTag` names the key that opens the door. `BP_Door_Quarry_Locked` and `BP_Door_Electric` set `Inventory.Items.Keys.Quarry.General Key`, `BP_Door_Delta_Locked` sets `Inventory.Items.Keys.Delta.General Key`.
- Components include the mesh `Door`, `DoorSwing` (`DoorSwingComponent`) and the prompt widgets `DoorLockWidget`, `DoorOpenWidget`, `DoorPeekWidget` and `DoorKickWidget`. `DoorLockWidget` sits at the lock. `PeakDoorAngle` is the peek swing angle.
- `BP_Door_Master_C:OnReceiveNotify(InteractingActor, NotifyName)` (`InteractionTargetInterface`) stores the interacting actor and switches on the name:
	- `Unlock Door` removes `Locked` and `Undiscovered`, then runs `UpdateDoorStatus`.
	- `Peak Door` on an undiscovered door removes `Undiscovered` and plays the discover shake. On a door without `Peak` it adds `Peak` and swings it open by `Get Opening Direction` from the interacting actor, with the opening sound. On a peeked door it removes `Peak` and closes it.
	- `Open Door` and `Kick Door` are the other cases.
- Called from Lua, `OnReceiveNotify(pawn, FName("Unlock Door"))` then `OnReceiveNotify(pawn, FName("Peak Door"))` unlocks a door and swings it ajar.
- The vanilla key unlock is the locked door's `BP_Unlock` interaction target (`InteractionTarget`): a Wait option whose finish actions include `IA_NotifyOwner` with `Unlock Door` and `IA_DeactivateTarget`. Key durability is spent by a separate action of that option.
- `IA_DeactivateTarget` calls `ToggleInteractionTarget(false)` on its target. A door unlocked by the notify alone keeps its lock prompt, which offers its no key option. `BP_Unlock:ToggleInteractionTarget(false)` takes the prompt away.
- Key tags (`DefaultGameplayTags.ini`): `Inventory.Items.Keys.<Map>.General Key` (`General Bunker Key` on Bunker), `.Large Safe Key` and `.Compact Safe Key` per map, `Bunker.Elevator Room`, `Bunker.Extraction Room Key` and `HAS.HAS-0023-B`, `HAS-0226-C`, `HAS-0410-A`.

Checked on 1.4.0.5 (Steam build 27091646), 2026-12-13, in the cooked assets and in game on Quarry and Outskirts:

- Only `BP_Door_Quarry_Locked` and its child `BP_Door_Delta_Locked` have the `BP_Unlock` target. The regular classes `BP_Door_Master`, `Quarry/BP_Door_Open`, `Delta/BP_Door_Delta_Open_New` and `_New2` don't, so tagging a regular door `Locked` gives it no key prompt. The Open and Peek targets are disabled by `Interactable.Door.Locked`.
- `BP_Door_Quarry_Locked` (`pakchunk0`) isn't Quarry specific: `LVL_Bunker` places it with a per-instance `KeyTag` (`General Bunker Key`, `Elevator Room`, `Extraction Room Key`). Outskirts' placed regular doors are `BP_Door_Delta_Open_New2_C`.
- `BP_Door_Master`'s class default tags are `Locked`, `Interactable.State.AllowInteraction` and `Undiscovered`.
- Per-class and per-instance door settings on `BP_Door_Master`: `DoorColor`, `DoorMaterialSlotName`, `OpensBothWays?`, `DoorInverted?`, `UseHinge?`, `CheckDoorPhysics?`, `OpeningDirection`, `OpenDoorAngle`, `PeakDoorAngle`, `OpeningSpeed`, `bUseSmartLink`, `DoorOpenSound`, `DoorPeekSound` and `DoorCloseSound`. `BP_Door_Quarry_Locked` sets `DoorInverted?` true and `OpeningSpeed` 1.2.
- Scene components: `DefaultSceneRoot` holds `DoorPivot`, `Collision_Portal` (with `AkPortal`) and the frame mesh. `DoorPivot` holds the leaf mesh `Door`, which holds the `Hinge` physics constraint, the four prompt widgets, `DoorSoundLocation` and `Box`. Classes differ in placement and meshes: Outskirts' `BP_Door_Delta_Open_New2` has `SM_WorkersDoor_Leaf` and an empty frame component `sm_Door_02_02`, while `BP_Door_Quarry_Locked` has a frame mesh `sm_DoorJamb_01_01`. A door of one class spawned at another's transform doesn't fit its frame.
- The swing is set up from the component layout when the door begins play. Leaf and `Hinge` moved after that swing off axis and sink into the floor. Moved during the construction script, the door swings normally.
- A door's level name is `door:GetWorld():GetFName()`, `LVL_<Map>` for every map, World Partition ones included.
- `NotifyOnNewObject` on a placed door fires before the level sets its tags and `KeyTag`. Read 2 s later, they are set.

## Audio

Checked on 1.4.0.5 (Steam build 27091646), 2026-12-12, in the cooked assets, the UE4SS object dump and in game in the hideout:

- The game uses Wwise. Each event's bank is `Test_C/Content/WwiseAudio/Event/<n>/<event>.bnk`, its media `WwiseAudio/Media/<n>/<source id>.wem`, and the bus hierarchy `WwiseAudio/Init.bnk` (`pakchunk0`). Normal busses are not UE assets. Bus ids are FNV-1 32 hashes of the lowercase bus name, so a guessed name can be checked against an id.
- A bank sets the output bus of its sounds through their parent hierarchy, and posting an event from Lua keeps it. Sending a game sound through another bus needs a custom bank.
- The bus tree under `Master Audio Bus` < `_gameMix` includes `SFX` (with `Player`, `Player_Foley`, `Player_Footsteps`, `Player_VC_VO`, `Weapons`, `Explosives`, `Vehicles`, `IObjects`, `Bots`), `Vo`, `UI` (with `UI_Diegetic`), `Music` and `_reverb`. The mission handler's lines send to an unnamed bus under `Vo`, id `4051583239`.
- `/Game/WwiseAudio/Events/Default_Work_Unit/VO/VO_Sfx/VO_Sfx_Radio_Start` and `VO_Sfx_Radio_Stop` are the handler's radio click in and click out, on her bus. The stop event also stops the start click and an unidentified object `730274258` on the game object it is posted on, and layers a 10 s track too quiet to hear.
- A random container can play the same variant on every post in game despite its bank setting random with no repeat. `VO_Sfx_Radio_Start` and `VO_Sfx_Radio_Stop` do, whether posted on one game object or a fresh one per post. A UE4SS mod can't pick or seed the variant.
- A mod can have a Wwise game object of its own: `AkGameplayStatics:GetOrCreateAkComponent(component, {}, FName(name))` with an attach point name the game doesn't use creates an `AkComponent` attached to that component, apart from the pawn's `AdvancedAk_Player`.
- `AkGameObject:PostAkEvent(event, 0, nil)` plays an event from Lua: `nil` leaves the callback delegate unbound. It returns the playing id. `AkGameplayStatics:SpawnAkComponentAtLocation(world_context, event, location, rotator, true, true)` posts on a new component each call, outered to the level's `WorldSettings`.
- `IRRVoiceChatSubsystem:IsTransmitting` follows the push-to-talk key whether or not voice chat is connected, and `IsPushToTalkEnabled` tells push-to-talk from the other voice modes.

## Icons

- The game can render an item's icon at runtime: `/Script/Test_C.ItemSnapActor` captures the item into a render target, sized by `ItemAppearance.SnapSettings.ItemRealWorldSize` and turned by `ItemRotationOffset`. Weapons use it. An item with `bUseDefaultItemIcon` true shows the static `ItemIcon` texture instead.

## Game assets worth reusing

- `/Game/ThirdParty/Keys_And_Keychains/` (`pakchunk17`) holds key meshes `SM_gr_key_01` to `_11`, keychain meshes `SM_gr_keych_01` to `_03` and leather and plastic keychain materials. `BP_Bunker_General_key` uses `SM_gr_keych_01`. Nothing uses `_02` or `_03`.

## IRR Mod Merger

- Nexus mod 160, used by 41 mods on 2026-11-29. It is the community route for mods that add items. It merges every installed mod's input files into `pakchunk999-irrmm_P` in the paks folder, so mods that add tags, vendor rows or loot don't replace each other's copies of the shared files.
- The player runs `irr-mod-merger.exe`, which needs .NET 8, after installing, updating or removing a mod, and may need the in-game `ResetVendor` command afterwards.
- Per its Nexus page: after a mod is removed and the merger runs again, that mod's items are deleted from the save, and leftover items can break the inventory. A mod-added item brought into a mission, or spawned there, crashes a client without the mod, and is deleted when brought into another player's raid.
- Its Nexus page names the input files `Test_C/Config/DefaultGameplayTags.json` and `Test_C/Content/Blueprints/InventorySystem/Vendor/DT_Vendor.json`, documents no format and points authors at mods that use it.

### Input format

From the pak of CombatStims 1.3 (2026-07-29), a merger mod, installed as `Paks/pakchunk956-CombatStims_P.pak`, not in `~mods`:

- `Test_C/Config/GameplayTags.json`: a JSON array of tag strings to add. Not `DefaultGameplayTags.json` as the page says. The format has no way to express a rename or a redirect.
- `Test_C/Content/Blueprints/InventorySystem/Vendor/DT_Vendor.json`: an object keyed by vendor row name. Each row holds `definition` (the item definition's `/Game/...` package path), `count`, `rarity` (the tier number), `faction`, `loyalty`, `cash`, `coins`, `stock_default`, `stock_max` and `restock`. There is no field for market sell flags.
	- `count` is the stack size sold per purchase, which matters for ammo and is 1 for other items.
	- `faction` is a lowercase short name. `igc` is GREYFOR.
	- `cash` is the price. `coins` is the price in the alternative currency the vendor uses in black market mode.
- `Test_C/Config/jaq.json`: a list of `{ "uasset": "Content/...", "filter": "<file>.jaq" }`, each pointing a `Test_C/Config/<file>.jaq` filter at a game asset. A filter is a jq program the merger runs over the asset's UAssetAPI JSON, e.g. appending names to `.NameMap` and entries to a med box preset's loot spawn chances by export and property index.

### Running it

Version 3.7.0, checked on 1.4.0.5 (Steam build 27091646), 2026-12-04:

- On first run it writes `irr-mod-merger.ini` next to the exe: `manual_mode`, `keep_temp_folder`, `log_level`, `log_to_stdout`, `save_jaq_diffs`, `game_folder` (asked through a prompt), `game_version` (`1.2`, `1.3`, `1.4` or `1.4.0.4`, default `1.4.0.4`) and `last_paks_hash`. It writes a log file per run next to the exe.
- It bundles UAssetAPI 1.1, repak 0.2.3 and jaq 3.1.1.
- It requires Windows long path support (`HKLM\SYSTEM\CurrentControlSet\Control\FileSystem\LongPathsEnabled`). When that is off, it restarts itself elevated to turn it on, and exits 1 if the UAC prompt is declined.

Not recorded yet:

- Whether it reads mod paks in `~mods` or only in `Paks/`.
- Whether it reads `GameplayTags.json`, `DefaultGameplayTags.json` or both.
- Which `DefaultGameplayTags.ini` it builds the merged one on: the game's own, or the highest priority one, such as `likhos-rebalance`'s. If the game's, the merged pak and a pak shipping the whole ini override each other.
- The load order between `pakchunk999-irrmm_P` in `Paks/` and a pak in `~mods`.

## UE4SS probes

- A static UFunction is called on its class default object: `StaticFindObject("/Script/Test_C.Default__InventoryFunctionLibrary"):GetItemDefinitionFromTag(tag)`.
- `StaticFindObject("/Script/GameplayTags.Default__BlueprintGameplayTagLibrary"):MatchesTag(tag, tag, false)` is true only for a registered tag. That makes it a check for whether a tag is registered.
- `LoadAsset(path)` loads an asset that isn't loaded yet, a mod pak asset included. `StaticFindObject(path)` only finds one that is already loaded.

Checked on 1.4.0.5 (Steam build 27091646), 2026-12-13, in game:

- `NotifyOnNewObject` on a Blueprint class path also fires for its Blueprint subclasses, and for the class default object, which has no valid `GetWorld()`.
- `Actor:K2_GetComponentsByClass` returns an array with no `ForEach`. `actor.BlueprintCreatedComponents` is a `TArray` property that walks with `ForEach` and holds the components the Blueprint created.
- `StaticMeshComponent:GetStaticMesh` can't be called (UE4SS reports a `TrivialObject`). The `StaticMesh` property reads the mesh.
- A deferred spawn: `Default__GameplayStatics:BeginDeferredActorSpawnFromClass(context, class, transform, 1, nil, 1)` (AlwaysSpawn, MultiplyWithRoot), then `FinishSpawningActor(actor, transform, 1)`. The transform is a Lua table whose `Rotation` is a quaternion computed in Lua. Properties set between the two calls are in place when the construction script runs.
- A Lua hook on a Blueprint's `UserConstructionScript` fires for a deferred spawn inside `FinishSpawningActor`, before the actor begins play.
- `Actor:AddComponentByClass(class, true, transform, false)` adds a component at runtime, which `K2_AttachToComponent` with `KeepRelative` (0) attaches under another component.
