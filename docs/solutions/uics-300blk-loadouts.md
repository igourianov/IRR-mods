# UICS 300 BLK loadouts

## Intent

Bring the Honey Badger and the MCX Rattler back into the UICS NPC weapon rotation in Likho's Rearmed. They were dropped because NPCs carrying them spawned with 5.56 mags and had no usable ammo. They come back only if NPCs carrying them spawn with ammo their weapon fires.

## Constraints and assumptions

- Rearmed is a pak only mod and works with or without Likho's Rebalance. The Honey Badger is chambered in 300 BLK in vanilla. The Rattler is 5.56 in vanilla and 300 BLK with Rebalance, which filters its chamber and mag well to 300 BLK the way the vanilla Honey Badger does.
- Loadouts name vanilla weapon tags: `Rifle.Honey Badger` and `Rifle.Sig Sauer MCX Rattler`. Rebalance's redirects move them to `Smg.*` at load.
- The ammo failure was observed under the loot format before the 2026-11-04 game update, when the rig container's `bTryAddWeaponMags` added the mags. Since that update, the weapon slot's `LootPostProcessor_WeaponAttachmentBuild` builds the weapon and the rig slot's `LootPostProcessor_AddWeaponMagToRig` adds the rig mags. Both are native and the presets set none of their properties.
- Verified in game on 1.4.0.5: a UICS NPC carrying a 300 BLK weapon spawns with a 300 BLK mag in the weapon and a 5.56 spare mag in its rig. The weapon comes from its preset, whose mag is the 300 BLK preset (`DA_AR-15_Colt_A2_Stanag_x300_Blackout_30Rnd`). The spare mag is a new `ID_AR-15_Colt_A2_Stanag_556x45_30Rnd`, the one AR-15 30Rnd mag item for both calibers. Its ammo container lists `UISI_556` first and `UISI_x300_Blackout` second, and the native fill takes 5.56 regardless of the weapon's chamber and mag well filters.
- Ruled out: reordering the mag's supported rounds. Every M4 and other AR-15 NPC would then carry 300 BLK spare mags.
- Ruled out: a separate 300 BLK mag item. A new item needs its tag registered in `DefaultGameplayTags.ini`, which Rebalance owns and Rearmed must work without.

## Scope

Owned:

- `likhos-rearmed/loadouts.json`: the UICS pool and preset selections.
- `likhos-rearmed/README.md` and `CHANGELOG.md`.

Context only: the loadouts stage of `tools/pak/pak.ps1`, which turns the pool into each preset's weapon weights, and Rebalance's Rattler conversion (`likhos-rebalance/supported.json`, `retarget.json`, `reclass.json`).

## Solution

### loadouts.json

The UICS pool lists `Rifle.Honey Badger` and `Rifle.Sig Sauer MCX Rattler` at weight 1 each, the same as the other exotic NATO weapons (MCX Virtus, Vector, P90). `DA_Inventory_AI_Patrol_UICS_A`'s selection names both weapons explicitly, so UICS patrols carry them next to the SMGs. `DA_Inventory_AI_Guard_UICS` keeps its `Rifle` selection, which takes both through their vanilla tags, so UICS guards carry them too.

### README

The UICS patrols and guards lines list the Honey Badger and the Rattler.

### Result

UICS patrols and guards sometimes carry a Honey Badger or a Rattler, with loaded 300 BLK mags in the weapon and the rig when the weapon is 300 BLK, and 5.56 for a vanilla Rattler without Rebalance.

## Tradeoffs

- **Patrols and guards both carry them.** Guards keep selecting rifles by class, so a UICS rifle added to the pool later reaches them without editing their selection. The cost is that guards carry two weapons Rebalance classes as SMGs, and that patrols carry two weapons vanilla classes as rifles, both blurring the README's guards carry rifles, patrols carry SMGs split for these two weapons.

## Open questions

- Unverified: the spare mag always holds 5.56, rather than a random round among the mag's supported ones that came up 5.56 this time.
- How to handle the 5.56 spare mag. Candidates: accept it, so the NPC has the 30 rounds in its weapon and the player loots a spare AR-15 mag; or a UE4SS fix that reloads an NPC's rig mags with its weapon's round after spawn, which Rearmed as a pak only mod can't hold.

## Recon

From the cooked presets and the UE4SS object dump of game 1.4.0.5, 2026-12-03.

- Vanilla `DA_Inventory_AI_Guard_UICS` weights the Rattler 0.2 in its weapon slot (`ContainerIndex` 0). Neither vanilla UICS preset lists the Honey Badger.
- In both UICS presets, slot 0 references a `LootPostProcessor_WeaponAttachmentBuild` and the rig slot (`ContainerIndex` 4) a `LootPostProcessor_AddWeaponMagToRig`. The class exposes `SearchContainerItemTags` and `bOnlySearchEquipToSlots` and nothing that names a mag or a round.
