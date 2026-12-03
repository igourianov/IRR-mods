# Likho's Rearmed

Gives each NPC faction weapons that fit it + ammo economy.

## NPC loadouts

Each faction's NPCs now carry weapons that fit the faction. Within each role, pricier weapons spawn less often.

Guards are the heavier tier. They carry only full rifles and LMGs. Patrols carry lighter weapons such as SMGs and shotguns, and some UICS and VLF patrols carry only a pistol.

* IGC: mostly 5.45x39 platform.
  * Patrols: AKS-74U, Vityaz and Saiga.
  * Guards: AK rifles, AS Val and RPK.
  * Snipers: SVD and VSS.
* UICS: mostly M4 and the MP5 family, low chance of exotic NATO weapons.
  * Patrols: MP5 family, MPX, P90, Vector and shotguns.
  * Guards: M4A1, AUG, SCAR-L, MCX Virtus and KAC LAMG.
  * Snipers: M14, RFB and SCAR-H.
* VLF: 7.62x39 rifles and Chinese 5.56 rifles.
  * Patrols: QBZ-97 and CQ.
  * Guards: STV-380, SKS, AK-103 and AK-104.
  * Snipers: M305 and FAL.

The loadouts work with or without Likho's Rebalance, which moves some of these weapons to another weapon class.

## Ammo boxes

In-raid ammo boxes now make it easier to find the ammo type your equipped gun uses. They hold more ammo and lean towards better rounds.

* 2-5 stacks per box instead of 1-3.
* 30-90 rounds per stack instead of 10-40. Stacks cap at 60, so any roll above 60 gives a full stack.
* Tier 1 rounds (5.56 FMJ, 9x19 PSO, 5.45 PS, 12ga buckshot, 7.62x39 HP) roll about a third less often, effectively making higher tiers more common.

## Installation

Extract the zip into `PROJECT QUARANTINE\Test_C\Content\Paks`. You should end up with `PROJECT QUARANTINE\Test_C\Content\Paks\~mods\likhos_rearmed_P.pak`.

The mod doesn't need UE4SS.

## Uninstall

Delete `likhos_rearmed_P.pak`.

## Compatibility

The mod replaces eleven NPC loadout presets (`DA_Inventory_AI_*`): IGC patrol A, guard and sniper, UICS patrol A, patrol B, guard and sniper, VLF patrol A, patrol B, guard and sniper. It also replaces the loot preset of the ammo box (`DA_LootContainer_AmmoBox`).

It conflicts with any other mod that replaces those files, and it needs an update after every game patch that changes them.
