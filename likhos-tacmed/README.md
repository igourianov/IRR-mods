# Likho's TacMed

Rework for adrenaline, food and drink.

## Adrenaline injector

Stamina boost increased from 10% to 75%. Now it's actually useful for covering large distances.

## Food and drink

Made consumables into passive buff to offset arm drain from low ergo guns. Reworked healing.

* Replaced the *body* stamina buff with the *arm* stamina buff (15%).
* Healing scales with how long the item takes to use, from 1 HP for the quickest to 15 HP for the slowest, at about 1 HP per 8 to 10 seconds.
* Fixed *pork pâté* to have the stamina buff it was missing.
* Fixed *beer* to heal instead of draining health.

## Recommended

Pairs well with [Likho's Point and Shoot](https://www.nexusmods.com/incursionredriver/mods/268). Its Adrenaline/Food shortcut injects adrenaline on tap and consumes food or drink on hold, from anywhere in the inventory. That makes the passive buffs here easy to keep up.

## Installation

Extract the zip into `PROJECT QUARANTINE\Test_C\Content\Paks`. You should end up with `PROJECT QUARANTINE\Test_C\Content\Paks\~mods\likhos_tacmed_P.pak`.

The mod doesn't need UE4SS or the IRR mod merger.

## Uninstall

Delete `likhos_tacmed_P.pak`.

## Compatibility

The mod replaces the item definitions of the adrenaline injector (`ID_Adrenaline_Injector`) and every food and drink item.

It conflicts with any other mod that replaces those files, and it needs an update after every game patch that changes them.
