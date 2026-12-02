# Likho's Refill

In-raid ammo boxes hold more and better ammo, and med boxes hold only medical items.

## Ammo boxes

In-raid ammo boxes now make it easier to find the ammo type your equipped gun uses. They hold more ammo and lean towards better rounds.

* 2-5 stacks per box instead of 1-3.
* 30-90 rounds per stack instead of 10-40. Stacks cap at 60, so any roll above 60 gives a full stack.
* Tier 1 rounds (5.56 FMJ, 9x19 PSO, 5.45 PS, 12ga buckshot, 7.62x39 HP) roll about a third less often, effectively making higher tiers more common.

## Med boxes

* In-raid med boxes hold only medical items. Nylon and polyester fabric no longer take up loot slots, so more medical items spawn.

## Installation

Extract the zip into `PROJECT QUARANTINE\Test_C\Content\Paks`. You should end up with `PROJECT QUARANTINE\Test_C\Content\Paks\~mods\likhos_refill_P.pak`.

The mod doesn't need UE4SS.

## Uninstall

Delete `likhos_refill_P.pak`.

## Compatibility

The mod replaces the loot presets of the ammo box and the two med boxes (`DA_LootContainer_AmmoBox`, `DA_LootContainer_MedBox_01`, `DA_LootContainer_MedBox_02`).

It conflicts with any other mod that replaces those files, and it needs an update after every game patch that changes them.
