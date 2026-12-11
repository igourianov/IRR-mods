# Reload mag swap

## Intent

When the rig has no free cell for the weapon's old magazine, a magazine reload puts the old magazine into the cell the new magazine came from, as long as it fits there, instead of dropping it on the ground.

Vanilla holsters the old magazine into free rig space before drawing the new one. With no free space it drops the old magazine. Which magazine the game draws stays the game's choice: it prefers full ones to partly used ones.

## Constraints and assumptions

### Game internals

From the UE4SS object dump of 1.4.0.5 (Steam build 27091646), read 2026-12-09:

- The player reload is the native ability `SimpleGameplayAbility_Reload`, Blueprint class `SGA_Reload_C` (`/Game/Blueprints/SimpleGameplayAbilitySystem/Abilities/SGA_Reload`). Its instance keeps the reload's plan in a `ReloadData` property, plus `bEmergencyReload`, `EquippedWeapon`, `WeaponComponent` and `WeaponData`.
- `ReloadData` holds: `WeaponContainer` (a `MainContainer`), `WeaponMagContainerIndex`, `WeaponMagSlotIndex`, `UnloadMag` (the old magazine), `UnloadContainer` (a `MainContainer`), `bUnloadRotated`, `UnloadSlotIndex`, `UnloadContainerSlot`, `ToLoadMag` (the new magazine), `ToLoadBullets`, `ToLoadBulletCount`.
- The inventory side of the montage runs from native anim notifies: `Notify_HolsterMag` on every `..._Mag_Out` animation, `Notify_DropMag` on every `..._Mag_Out_Quick` animation and `Notify_DrawMag` on every `..._Mag_In` animation.
- `InventoryComponent` has `CanSwapItems(ItemAOwner, ItemA, ItemBOwner, ItemB, bARotated, OutBSlotIndex, bOutBRotated, bIgnorePending)`, `RequestSwapItem(ItemAOwner, ItemBOwner, ItemA, ItemB, bARotated)`, `ExecutePendingItemSwap()`, `RequestMoveItem(ItemOwnerComp, TargetComp, Item, NewMainContainerUID, NewContainerIndex, NewSlotIndex, bIsRotated, bValidate, ReplaceWith)` and `RequestDropItem(TargetComp, ToDropItem, Count, bDropInPlace, bForceDrop)`.
- Weapons with an internal magazine (SKS) and shotguns reload round by round through `RequestInternalReload` (`docs/modding-findings.md`, Magazines and ammo), not through a magazine swap.
- A `ContainerItem` returned by one UFunction crashes the game when passed to another on UE4SS 1217. Items passed to a request are read from `MainContainers`.

Seen in game with debug hooks on 1.4.0.5, 2026-12-09, reloading an AK-12 from a chest rig whose magazine pouches are one sub-grid each, in the hideout:

- The `SGA_Reload_C` instance is a subobject of the weapon's `BP_WeaponComponent`. Every weapon actor has one, the hideout's racks included, so the active reload is the instance whose `ReloadData.UnloadMag` is the magazine a request acts on. Its plan is filled by the time the first inventory request of the reload runs.
- With free rig space, the reload is two `RequestMoveItem` calls on the player's inventory component, each firing a Lua hook: holster moves the old magazine from the weapon to the planned cell, about 0.1 s before the Mag_Out montage completes, and draw moves the new magazine into the weapon's magazine slot about 0.25 s after. `bEmergencyReload` is false. The plan's `UnloadSlotIndex` is the request's container index and `UnloadContainerSlot` its slot index.
- With no free rig cell, the plan has no unload target: `UnloadContainer.MainContainerUID` is zero, its indices are -1, and `bEmergencyReload` is true. The old magazine leaves with `RequestDropItem(Count 1, bDropInPlace true, bForceDrop false)`, then the draw's `RequestMoveItem` runs about 0.5 s later.
- The player's own quick reload also sets `bEmergencyReload` and drops the old magazine the same way, but its plan keeps an unload target in free rig space.
- `QUA_Character:ReloadStart` and `ReloadStop`, `SimpleGameplayAbility_Reload:OnReloadMontageInterrupted` and the `QuarantineInterface:Notify_Mag*` functions hook without error but never fired. `OnReloadMontageCompleted` fires after the Mag_Out montage. Sprint doesn't interrupt a reload.
- `CanSwapItems` is callable from Lua with tables for its out params, and returned true for the weapon's magazine and a rig magazine of the same type.
- `RequestSwapItem` between the weapon's magazine and a rig magazine trades their places, as dragging a rig magazine onto the weapon's loaded magazine slot does. It is deferred: the swap applies about 0.22 s (13 to 15 frames) after the call returns. `ExecutePendingItemSwap` never fired a hook.
- A `RequestDropItem` pre-hook that sets `Count` to 0 stops the drop, and so does one that zeroes the `ToDropItem` UID. A swap requested in that pre-hook applies about 0.23 s later, before the reload's draw request about 0.53 s after the drop. The draw's `RequestMoveItem` of a magazine already in the weapon's magazine slot leaves it there and does nothing else.

### Ruled out

- Internal reloads, shotgun and SKS style, stay vanilla. Only a reload whose plan has both an `UnloadMag` and a `ToLoadMag` is touched.
- A reload whose plan has an unload target stays vanilla: the holster into free rig space and the player's own quick reload, which drops the old magazine on purpose.
- No change to which magazine the game draws.
- An old magazine that doesn't fit the new magazine's cell, e.g. a drum replaced by a 30 round magazine, takes the vanilla drop.
- Moving the new magazine to a temporary cell first doesn't help. A full rig has no free cell to move it to.
- Co-op as a client is not checked here. The swap goes through the same request the inventory screen uses.

## Scope

Owned:

- `likhos-point-and-shoot/Scripts/inventory/reload_swap.lua`: the feature, new.
- `likhos-point-and-shoot/Scripts/config.lua`, `main.lua`, `README.md`, `CHANGELOG.md`, `mod.txt` (minor bump).
- `docs/modding-findings.md`: the verified reload findings, in a Reload section beside Magazines and ammo.

Context only: `SimpleGameplayAbility_Reload` and the anim notifies (game), `inventory/inventory.lua` (item reads), `lib/hook.lua` (hook groups), `actions/mag_refill.lua` (the request patterns the swap follows).

## Solution

### inventory/reload_swap.lua

Installed by `main.lua` when `config.reload_swap` is on. It hooks `InventoryComponent:RequestDropItem` through a `lib/hook.lua` group, so a renamed game function logs once and leaves reloads vanilla.

When the player's inventory component is asked to drop a magazine that sits in a weapon, it finds the reload ability whose plan unloads that magazine. If the plan has no unload target and a magazine to load, and `CanSwapItems` says the old magazine fits the new magazine's cell, it requests the swap of the two magazines with `RequestSwapItem` and stops the drop by setting the request's `Count` to 0. The deferred swap lands before the game's draw, which then finds the new magazine already in the weapon. In every other case it leaves the drop alone.

It holds no UObject between calls.

### Config

`reload_swap = true` in `config.lua`, described as: a reload with a full rig puts the old magazine where the new one was instead of dropping it. Set false for vanilla.

### Result

With a full rig, a reload leaves the old magazine in the pouch the new one came from. The quick reload animation still plays, since the game picked it before the drop. With free rig space, and on the player's own quick reload, reloads are vanilla.

### Docs

`README.md` lists the feature under its inventory features. `CHANGELOG.md` gets the entry under `# Unreleased`. `docs/modding-findings.md` records the verified reload flow: which requests holster, drop and draw make and in which order, the ability's `ReloadData`, the emergency plan with no unload target and the swap request's deferred apply.

## Tradeoffs

- Swapping only when the rig is full over swapping on every reload: the free space case keeps vanilla's working holster, and only the drop is ever stopped. The cost is that a magazine returns to its own pouch only when the rig is full.
- Swapping at the drop over picking the dropped magazine back up after the draw: no magazine on the ground, no world pickup for co-op peers to see, no pickup API to depend on. The cost is reliance on the game's own drop request ignoring a count of 0, and on the deferred swap landing before the draw, with about 0.3 s to spare.
- `Count` 0 over a zeroed item UID to stop the drop: both work, and a count is one scalar param where the UID is the item's identity inside a struct.
