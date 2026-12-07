# Likho's TacMed

Rework for medical items.

## Adrenaline

*Adrenaline injector:* buffed stamins boost. Stamina recovers 50% faster and drains 75% slower while effect lasts.

## First aid kits

IFAK and MFAK reworked into containers for medical items that can be placed into your rig for quick access. They no longer treat wounds themselves.
* IFAK 2 × 4
* MFAK 4 × 4

## Installation

Extract the zip into `PROJECT QUARANTINE\Test_C\Content\Paks`. You should end up with `PROJECT QUARANTINE\Test_C\Content\Paks\~mods\likhos_tacmed_P.pak`.

The mod doesn't need UE4SS or the IRR mod merger.

## Uninstall

Empty every IFAK and MFAK first, then delete `likhos_tacmed_P.pak`.

## Compatibility

The mod replaces the item definitions of the adrenaline injector (`ID_Adrenaline_Injector`), the IFAK (`ID_IFAK`) and the MFAK (`ID_MFAK`).

It conflicts with any other mod that replaces those files, and it needs an update after every game patch that changes them.

## Known issues

* Any IFAK or MFAK already in your stash or inventory when you first install the mod becomes a broken pouch: it can't hold anything and no longer treats bleeding. Sell it, and buy or find new ones.
  [Likho's Point and Shoot](https://www.nexusmods.com/incursionredriver/mods/268) fixes this: it will automatically migrate pre-existing kits into working pouches the next time you enter the hideout.
