# Likho's TacMed

Rework for adrenaline, food items and first aid kits.

## Adrenaline injector

Now it's actually useful for covering large open areas.

* Stamina boost increased to 75% from 10%.
* Duration reduced to 1 minute from 3.

## Food and drink

Made consumables into passive buff to offset arm drain from low ergo guns. Reworked healing.

* Replaced the *body* stamina buff with the *arm* stamina buff (15%), lasting 3 minutes for every item.
* Healing scales with how long the item takes to use, from 1 HP for the quickest to 15 HP for the slowest, at about 1 HP per 8 to 10 seconds.
* Fixed the item card lying about its usage time (was hardcoded to 5 seconds).
* Fixed *pork pâté* to have the stamina buff it was missing.
* Fixed *beer* to heal instead of draining health.

## First aid kits

*Not included in the public co-op version of this mod.*

Reworked the IFAK and MFAK into pouches for medical items that can be placed into your rig for quick access. They no longer treat wounds themselves.

* IFAK 2 × 4
* MFAK 4 × 4

## Recommended

Pairs well with [Likho's Point and Shoot](https://www.nexusmods.com/incursionredriver/mods/268). Its Adrenaline/Food shortcut injects adrenaline on tap and consumes food or drink on hold, from anywhere in the inventory. That makes the passive buffs here easy to keep up.

## Versions

The mod comes as two files with the same version:

* **Standard**: the whole mod. Every player in a co-op game needs it, so it can't be used in public co-op.
* **Public co-op**: the whole mod except the first aid kit pouches. You can host and join public co-op games with players who don't run the mod.

## Installation

Install only one of the two files. Both use the same pak name, so installing one replaces the other.

Extract the zip into `PROJECT QUARANTINE\Test_C\Content\Paks`. You should end up with `PROJECT QUARANTINE\Test_C\Content\Paks\~mods\likhos_tacmed_P.pak`.

The mod doesn't need UE4SS or the IRR mod merger.

It conflicts with other mods that change the adrenaline injector, food and drink or, with the standard file, the IFAK and MFAK.

## Uninstall

With the standard file, empty every IFAK and MFAK and sell them first. Anything left inside is lost, and a pouch you keep may not work as a first aid kit. The same goes for switching to the public co-op file.

Then delete `likhos_tacmed_P.pak`.

## Known issues

* With the standard file, any IFAK or MFAK you already own becomes a broken pouch: it can't hold anything and no longer treats wounds. Sell it, and buy or find new ones.
* A pouch you keep after removing the standard file may not work as a first aid kit. Sell it too.
* With the standard file, every player in co-op needs it. The game refuses a player without it. Use the public co-op file for public games.
