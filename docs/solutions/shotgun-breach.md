# Shotgun Breach

## Intent

A new mod, Likho's Breach, lets the player shoot a key-locked door open with a shotgun slug:

- A 12x70 slug fired by the player that hits a door locked with a key may unlock it, with a configurable chance, 50% by default.
- The hit has to land at the door's lock prompt.
- Doors locked with a Large Safe key or a Compact Safe key ("L and C keys") stay locked.
- On unlock the door swings slightly open, the same way the vanilla peek action opens it.

## Constraints and assumptions

### Constraints

- A Lua mod, `likhos-breach`, shaped like the other Lua mods: `mod.txt`, `Scripts/main.lua`, `Scripts/config.lua`, a domain folder under `Scripts/`, `README.md` and `CHANGELOG.md`. It uses the shared `lib/` modules and names itself `Breach` in log lines.
- Only the 12x70 slug round counts. Buckshot and every other round leave doors alone.
- Only a slug fired by a player counts. An NPC's slug leaves doors alone. NPC shots are not checked in game, which doesn't matter (user).
- Each slug on target rolls once against `unlock_chance`. A failed roll changes nothing, and there is no hit counter.
- The lock prompt sits at the door's lock, so the lock prompt is the target (confirmed by the user).
- Excluded key tags: any tag ending in `.Large Safe Key` or `.Compact Safe Key`, under any map (Bunker, Delta, Outskirts, Quarry).
- A door with no key tag is not key-locked and stays as it is, whatever else locks it.
- The unlock leaves the player's keys alone: no key durability is spent and no key is needed.
- The unlock does what the vanilla key unlock does apart from spending the key: the door's own notify handler, then the lock prompt's target turned off. The peek goes through the same notify handler, so the door's tags, widgets, smart link, sounds and swing stay the game's own. Which way the door swings doesn't matter (user).
- Ruled out: our own line trace from the weapon. The game's weapon component already reports each bullet hit.
- Ruled out: hooking `EBBullet:OnImpact`. Its hook registers but never fires (see Recon).
- Ruled out: a pak edit of the door Blueprints. A Lua hook covers it without replacing game assets that conflict with other mods and go stale on every patch.
- The Lua rules apply: game thread only, no UObject held between calls, `util.valid` on every object and every hook body guarded.

### Recon

Game version 1.4.0.5 (Steam build 27091646). From the UE4SS object dump of 2026-12-02 and the cooked assets in `pakchunk0`, read on 2026-12-07.

Bullets:

- Bullets are EasyBallistics actors: `/Script/EasyBallistics.EBBullet`, subclassed by the native `/Script/Test_C.BaseBullet`, then `/Game/Blueprints/Bullets/BP_MasterBullet.BP_MasterBullet_C`, then one class per round.
- The slug's bullet class is `/Game/Blueprints/Bullets/12x70/BP_Bullet_12x70_Slug.BP_Bullet_12x70_Slug_C`, buckshot's `BP_Bullet_12x70_Buckshot_C` beside it. The slug item is `ID_12x70_Slug`, tagged `Inventory.Items.Ammunition.Rounds.12x70.Slug`.
- `EBBullet` has `EnablePooling`, `MaxPoolSize` and `Pooled`, so a bullet actor may be reused for later shots. In game one slug actor was created and then reactivated (`EBBullet:ReactivationBroadcast`) for each later shot.

Bullet impacts, seen in game on 2026-12-07 with Lua hooks on Delta:

- `EBBullet:OnImpact` (flags `0x08820C00`, a native Blueprint event) never runs through a hook. Neither do `EBBullet:Spawn`, `SpawnWithExactVelocity`, `OnTrace`, `OnDeactivated`, `Deactivate` or `CollisionFilter`, nor `WeaponComponent:SpawnBullet`, `SpawnBullet_Server`, `SpawnBullet_Networked`, `K2_SpawnBullet`, `TriggerFire`, `LocalFireWeapon` or `K2_OnBulletImpact`, nor `GeneralFunctionLibrary:TryApplyBulletDamage`.
- `/Script/Test_C.WeaponComponent:OnBulletImpact_Server` (flags `0x00A20CC0`, a reliable server RPC) and `OnBulletImpact_MC` run once per bullet impact, on the shooter's `BP_WeaponComponent_C`. Their params are `SpawnTransform`, `HitResult`, `Penetrated`, `EffectiveRange` and `BulletData`, an `IRRItemDefinition`, so the round's item definition. A slug's `BulletData` carries `ItemIdentifier` `Inventory.Items.Ammunition.Rounds.12x70.Slug`.
- The player's weapon component's owner chain is `BP_WeaponComponent_C`, the weapon (`BP_Saiga-12K_C`, `BP_Benelli_M2_C`), then `BP_IRR_PlayerCharacter_C`.
- In their `HitResult`, `Component:Get()` is the hit component (the door's `Door` mesh) and `ImpactPoint` the hit location. `HitObjectHandle.Actor` can't be read from Lua. `HitObjectHandle.ReferenceObject` is the component on `_Server` and the door actor on `_MC`.
- A slug that goes into a door makes two impacts on that door in the same frame, the first with `Penetrated` true and the second false, a few centimeters apart and with the same `SpawnTransform`. One that goes through also makes an impact on whatever is behind the door.
- The door's `DoorLockWidget` sat 3 to 5 cm from slug hits aimed at the lock prompt.
- `OnReceiveNotify` with `Unlock Door`, `BP_Unlock`'s `ToggleInteractionTarget(false)`, then `OnReceiveNotify` with `Peak Door`, called from the hook, unlock the door, take the lock prompt away and swing the door ajar.

Doors:

- Every door is `/Game/Blueprints/InteractionSystem/Actors/Door/BP_Door_Master.BP_Door_Master_C` or a child of it. Locked children: `Quarry/BP_Door_Quarry_Locked`, `Delta/BP_Door_Delta_Locked`, `Quarry/BP_Door_Electric`.
- Door state lives in the door's `BP_GameplayTagsComponent` (native `GameplayTagsComponent`, `GetOwnedGameplayTags`, `UpdateGameplayTags(ToAdd, ToRemove)`) as `Interactable.Door.Locked`, `.Open`, `.Peak` and `.Undiscovered`.
- `KeyTag` (a `GameplayTag`) names the key that opens the door. `BP_Door_Quarry_Locked` sets `Inventory.Items.Keys.Quarry.General Key`, `BP_Door_Delta_Locked` sets `Inventory.Items.Keys.Delta.General Key`, `BP_Door_Electric` sets the Quarry general key too.
- Components of `BP_Door_Master_C` include the door mesh `Door`, `DoorSwing` (`DoorSwingComponent`) and the prompt widgets `DoorLockWidget`, `DoorOpenWidget`, `DoorPeekWidget` and `DoorKickWidget`. `PeakDoorAngle` is the peek swing angle.
- `BP_Door_Master_C:OnReceiveNotify(InteractingActor, NotifyName)` implements `InteractionTargetInterface:OnReceiveNotify`. It stores `InteractingActor` as the door's interacting actor and switches on the name:
	- `Unlock Door` removes `Interactable.Door.Locked` and `Interactable.Door.Undiscovered`, then runs `UpdateDoorStatus`.
	- `Peak Door` on an undiscovered door removes `Undiscovered` and plays the discover shake. On a door without `Peak` it adds `Peak`, takes the swing direction from the interacting actor through `Get Opening Direction` and plays the opening sound and swing. On a peeked door it removes `Peak` and closes.
	- `Open Door` and `Kick Door` are the other two cases.
- The vanilla key unlock is the `BP_Unlock` interaction target (`InteractionTarget`) of the locked door children: a Wait option whose finish actions include `IA_NotifyOwner` with `Unlock Door` and `IA_DeactivateTarget`. Key durability is spent by a separate action of that option, not by the notify.
- `IA_DeactivateTarget` calls `ToggleInteractionTarget(false)` on its own target. Without it the lock prompt stays on an unlocked door and offers its no key option (seen in game).

Keys, from `DefaultGameplayTags.ini`: `Inventory.Items.Keys.<Map>.General Key` (`General Bunker Key` on Bunker), `.Large Safe Key` and `.Compact Safe Key` per map, `Bunker.Elevator Room`, `Bunker.Extraction Room Key` and `HAS.HAS-0023-B`, `HAS-0226-C`, `HAS-0410-A`.

### Assumptions (unverified)

- `OnBulletImpact_Server` runs on the machine that owns the door's state. In single player that is the player's own. Co-op can't be tested here.
- `BP_Door_Electric` (the keycard door) is a key door in play and breaches like the others. If it opens some other way, such as power, it is excluded too.
- The same slug's second impact on a door falls within the same-shot window and doesn't roll again. Seen only after a successful roll, where the second impact finds the door unlocked.

## Scope

Owned, all new, under `likhos-breach/`:

- `mod.txt`, `enabled.txt`
- `Scripts/main.lua`
- `Scripts/config.lua`
- `Scripts/world/breach.lua`
- `README.md`
- `CHANGELOG.md`

Context only: `lib/` (`log`, `util`, `hook`), copied in by `build.ps1`, and the game's bullet and door classes. `tools/publish/publish.config.json` is not part of this work, since the Nexus page doesn't exist yet.

## Solution

### Mod shell

`mod.txt` starts at version `1.0.0` with the `[ue4ss]` section the other Lua mods carry. `main.lua` follows Point and Shoot's entry point: it loads the config, sets up logging as `Breach`, honors `enabled`, and runs init as one game-thread action so a hot reload doesn't race the hook. Init installs `world.breach`.

`config.lua` holds `log_level = "info"`, `enabled = true`, `unlock_chance = 0.5`, the chance from 0 to 1 that a slug on target unlocks the door, and `lock_radius = 20`, the distance in centimeters from the lock prompt within which a slug counts.

### Breach

`world/breach.lua` hooks `WeaponComponent:OnBulletImpact_Server` through a `lib/hook` group, so a failure logs once and says that shooting doors does nothing.

Its only state between impacts is the last shot it rolled for, as plain values: the shot's spawn point, the door's name and the time. An impact on the same door from the same spawn point within a fraction of a second is the same slug's second impact and doesn't roll again.

On each impact it reads the params in the hook body and checks, cheapest first:

1. `BulletData`'s `ItemIdentifier` is the slug tag.
2. The hit component's owner is a `BP_Door_Master_C` that holds `Interactable.Door.Locked`.
3. The door's `KeyTag` is set and isn't a Large Safe or Compact Safe key.
4. The weapon component belongs to a player-controlled pawn.
5. The hit's `ImpactPoint` lies within `lock_radius` of `DoorLockWidget`'s world location.
6. The impact isn't the last rolled shot's second impact.
7. A roll against `unlock_chance` succeeds.

When all hold, it calls the door's `OnReceiveNotify` with the shooter's pawn and `Unlock Door`, turns the door's `BP_Unlock` target off as `IA_DeactivateTarget` does, then calls `OnReceiveNotify` with the same pawn and `Peak Door`. It logs the unlock at debug level, naming the door and its key tag, and each failed check from the locked tag on at debug level too. A round other than a slug and a hit on anything but a door return without a log line, since every bullet impact in the game reaches the hook.

### Result

In a raid, a player who fires slugs at the lock of a locked general key door, from any shotgun, sees the door swing ajar as if peeked, with the game's peek sound, on about every second hit by default. From then on it behaves as an unlocked door: Open, Peek and Kick work and the lock prompt is gone. Failed rolls, buckshot, other rounds, hits outside the lock radius, NPC shots and safe-key doors change nothing.

## Tradeoffs

- **Impact hook over our own trace.** The game's own ballistics decide the hit, so penetration, ricochet and spread match what the player sees. The cost is a hook on every bullet impact in the game, NPC shots included, which returns at the first failed check, a tag comparison.
- **The door's notify over writing tags.** `Unlock Door` and `Peak Door` keep every side effect of the vanilla path (widgets, nav link, portal, sounds, swing direction) without the mod knowing them. The cost is a dependency on two literal notify names inside a Blueprint, which a game patch could rename silently. The mod then does nothing, with a debug line.
- **Lock prompt radius over the whole door.** Aiming at the lock is the behavior asked for. A radius too small for slug drop at range makes the door hard to breach. 20 cm takes hits aimed at the prompt, which landed 3 to 5 cm from it in game.
- **A chance roll per slug over a hit counter.** The number of slugs a breach costs varies, 2 on average at 50%, and a door can take several. A counter would need state per door kept across impacts and dropped on level load.
- **No key spent.** Slugs are the cost of the breach, and every general key door on the map can be breached.
