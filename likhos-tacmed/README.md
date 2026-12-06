# Likho's TacMed

Makes the adrenaline injector a real stamina boost, and turns the IFAK and MFAK into medical pouches.

## Adrenaline

* Adrenaline injector: stamina boost raised from 10% to 50%. Stamina recovers 50% faster and drains 50% slower for the 3 minutes the effect lasts. Food and drinks keep their vanilla stamina boosts.

## First aid kits

* IFAK: no longer treats bleeding. It opens into a 2 × 3 pouch that holds medical items, except first aid kits. It keeps its 2 × 1 size and weight.
* MFAK: no longer treats bleeding or fractures. It opens into a 4 × 4 pouch that holds medical items, except first aid kits. It keeps its 2 × 2 size and weight.
* Both still fit vest medical slots and the Medical Case, and still drop and sell as before.
* An IFAK or MFAK already in your stash or inventory stays a plain first aid kit. Only new ones are pouches.

## Installation

Extract the zip into `PROJECT QUARANTINE\Test_C\Content\Paks`. You should end up with `PROJECT QUARANTINE\Test_C\Content\Paks\~mods\likhos_tacmed_P.pak`.

The mod doesn't need UE4SS.

## Uninstall

Empty every IFAK and MFAK first, then delete `likhos_tacmed_P.pak`.

## Compatibility

The mod replaces the item definitions of the adrenaline injector (`ID_Adrenaline_Injector`), the IFAK (`ID_IFAK`) and the MFAK (`ID_MFAK`).

It conflicts with any other mod that replaces those files, and it needs an update after every game patch that changes them.
