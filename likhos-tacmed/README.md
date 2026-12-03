# Likho's TacMed

Makes the adrenaline injector a real stamina boost and fills in-raid med boxes with medical items only.

## Adrenaline

* Adrenaline injector: stamina boost raised from 10% to 50%. Stamina recovers 50% faster and drains 50% slower for the 3 minutes the effect lasts. Food and drinks keep their vanilla stamina boosts.

## Med boxes

* In-raid med boxes hold only medical items. Nylon and polyester fabric no longer take up loot slots, so more medical items spawn.

## Installation

Extract the zip into `PROJECT QUARANTINE\Test_C\Content\Paks`. You should end up with `PROJECT QUARANTINE\Test_C\Content\Paks\~mods\likhos_tacmed_P.pak`.

The mod doesn't need UE4SS.

## Uninstall

Delete `likhos_tacmed_P.pak`.

## Compatibility

The mod replaces the item definition of the adrenaline injector (`ID_Adrenaline_Injector`) and the loot presets of the two med boxes (`DA_LootContainer_MedBox_01`, `DA_LootContainer_MedBox_02`).

It conflicts with any other mod that replaces those files, and it needs an update after every game patch that changes them.
