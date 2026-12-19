# Flashlight beams

## Intent

The game's weapon flashlights are weak and throw a single soft blob of light. The user wants the flood part to be somewhat wider and reach somewhat further, plus a distinct hot spot in the middle. Each flashlight can have its own beam. The IR illuminators of the PEQ-15 and the NGAL get better beams the same way.

## Constraints and assumptions

Game version 1.4.1.0 (Steam build 27458568), from the cooked assets and the UE4SS object dump, 2026-12-18.

* Every flashlight and IR illuminator is a Blueprint with two parts: one `SpotLightComponent` named `SpotLight` (cone, range, IES profile, light function) and one `BP_FlashlightComponent` whose `LightSettings` hold the white and the infrared intensity.
* The beam's shape comes from the IES profile, not the cone. Both profiles in use fade out well inside the cone, so a wider cone alone changes nothing visible.

| Light | Cone, half angle | IES profile | Half brightness at | 5% brightness at | Range | Intensity |
| --- | --- | --- | --- | --- | --- | --- |
| Inforce APLc | 50° | `LEDBeam1` | 5.6° | 16° | 70 m | 200 lm |
| Inforce WMLx | 85° | `LEDBeam3` | 9.9° | 23° | 100 m | 400 lm |
| Streamlight TLR-1 HL | 50° | `LEDBeam1` | 5.6° | 16° | 70 m | 1000 lm |
| SureFire Mini Scout | 30° | `LEDBeam1` | 5.6° | 16° | 40 m | 200 lm |
| MP5 ICS handguard | 30° | `LEDBeam1` | 5.6° | 16° | 20 m | 200 lm |
| PEQ-15 and NGAL illuminators | 30° | `LEDBeam1` | 5.6° | 16° | 20 m | 100 lm infrared, no white |

* The real lights' published figures, looked up 2026-12-18. Beam angles aren't published. The APLc's candela isn't either, so it is estimated from its lumens. The SureFire's in-game model is 15.4 cm long, the size of an M600 and not of the M300 its name refers to. The versions of the M600 and the TLR-1 HL are picked so that the M600 is the stronger of the two. The game doesn't say which real light the MP5 handguard is, so SureFire's single battery MP5 forend stands in for it.

| Light | Real model | Lumens | Candela |
| --- | --- | --- | --- |
| Streamlight TLR-1 HL | older 800 lm version | 800 | 15000 |
| Inforce WMLx | Gen 2 | 800 | 10000 |
| SureFire Mini Scout | M600DF, rechargeable battery | 1500 | 16000 |
| MP5 ICS handguard | SureFire 328LMF-B | 500 | 7600 |
| Inforce APLc | AC-05-1 | 200 | 3000, estimated |

* Infrared has no real lumens or candela. L3Harris rates the illuminators at up to 45 mW (PEQ-15) and 90 mW (NGAL) on high power, both with a spread adjustable to about 3° half angle at the widest. No range is published.
* The game sells the PEQ-15 for 730 and the NGAL for 800, at the same tier, faction and loyalty level. Ruled out: raising the NGAL's price to match its stronger illuminator, since that replaces the whole vendor table and conflicts with every other mod that does.
* An intensity in lumens is spread over the cone, so the same value gets dimmer as the cone widens.
* An IES profile is a 256 x 1 texture over 0 to 180°, about 0.7° per texel. That is fine enough for a hot spot a few degrees wide. Its pixels are stored inline in the asset.
* The game's project settings turn auto exposure off, so a brighter light isn't compensated for and can blow out nearby surfaces.
* NPC weapons use the same flashlight Blueprints, so NPC lights change too.
* The mod adds no gameplay tags, so one pak works in public co-op. Each player sees the beams of their own install.
* No other pak mod in this repo edits these Blueprints. `likhos-rebalance` edits the flashlights' item definitions, which are separate files.
* A new IES profile that exists only in the mod pak loads and renders, seen in game.
* The lasers of the PEQ-15 and the NGAL are out of scope.
* Ruled out: a second spot light for the hot spot. It costs a second shadow casting light per flashlight, and the shape can be had from one profile.
* Ruled out: a Lua mod that sets the lights at runtime. It would have to catch every weapon spawn, and it can't create an IES profile.

Unverified assumptions:

* The game sets the light's intensity from `LightSettings` when the light turns on, so `Intensity` on the `SpotLight` has no effect in game.
* The game shows an illuminator at its infrared intensity under night vision only, and at its white intensity of zero otherwise.
* The light function material (`MI_FlashlightFunction_Normal`) adds nothing the beam needs. It only scales the light across the cone, and the lowest quality preset sets `r.LightFunctionQuality=0`.
* AI spotting of flashlights depends on whether the light is on, not on its brightness, cone or range.

## Scope

* `likhos-hotspot/`: a new pak mod, Likho's Hotspot, with `mod.txt`, `lights.json`, `README.md` and `CHANGELOG.md`.
* `tools/pak/pak.ps1`: the `lights` stage and its header entry.
* `.claude/rules/pak-mods.md`: the new mod's folder in `paths`.

Context only: the other pak stages, `build.ps1`, `publish.ps1`. Publishing to Nexus is separate work, since the mod page doesn't exist yet.

## Solution

### lights.json

One entry per Blueprint, all five flashlights and both IR illuminators listed. Each entry describes its beam in terms that can be judged in game:

* hot spot: half angle and peak brightness in candela, left out for a light without one
* flood: half angle and brightness in candela
* range in metres

All entries hold every value of their beam, so each light is tuned on its own. Defaults give every flashlight a wider and further reaching flood than vanilla and a visible hot spot. Brightness keeps the real lights' proportions: each hot spot has twice the real candela, and each flood holds what is left of twice the real lumens. So the SureFire is the strongest, the TLR-1 HL comes second and the APLc is the weakest. The WMLx has the widest flood, as in the game, and the MP5 handguard stays the shortest ranged.

An illuminator is an even flood with no hot spot, wider than vanilla and reaching further. Both have the same range. The NGAL's is twice as bright as the PEQ-15's, as the real ones' power is.

### The lights stage in pak.ps1

Turns each entry into two staged assets:

* An IES profile of its own, built from the game's `LEDBeam1` under a new name in the mod's own content folder. Its curve is a bright core that falls off smoothly to an even flood, which fades to nothing at the flood's edge. Without a hot spot it is the flood alone.
* The flashlight Blueprint, pointing at that profile, with the cone just wider than the flood's edge so the cone never cuts the beam, the range from the entry, the intensity that gives the peak brightness asked for and no light function material. That intensity is the infrared one on an illuminator and the white one on a flashlight. The `SpotLight`'s own intensity is kept in step with it.

Everything else in the Blueprint stays as the game has it, the other intensity and the lasers included. The stage uses the existing cached reads, round trip check and queued writes. It fails with the entry's name on a Blueprint without a `SpotLight` and a flashlight component, on a missing value, on an unknown key at the top level of the entry and on a hot spot wider or dimmer than its flood.

### In game

Turning on a weapon flashlight lights a wide, even flood around a distinct bright spot in the centre, reaching further than before. Swapping flashlights visibly changes the beam. Under night vision the PEQ-15 and NGAL illuminators light a wide, even area without a bright centre at distances where vanilla shows nothing, and without night vision they stay invisible. The game's controls, the Tactical Device bind of Point and Shoot and the lasers work as before.

## Tradeoffs

* One shaped light over two lights: no extra rendering cost, but the hot spot and the flood share one range, shadow and colour.
* A pak over Lua: works without UE4SS and for every weapon, NPC weapons included, but each tuning step needs a build and a game restart, and the mod has to be rebuilt after every game patch.
* A separate mod over part of Rebalance: players can take it alone, at the cost of one more mod to rebuild and publish.
* An NGAL true to its real power over one that fits its price: it is clearly better than the PEQ-15 for about 10% more money.
* An illuminator flood wider than the real ones and without a hot spot: it lights evenly, at the cost of realism and of a centre dimmer than vanilla's.
* Twice the real brightness over the exact figures: at the real candela the TLR-1 HL, the MP5 handguard and the APLc would have a dimmer centre than in vanilla.
* Brightness in candela over lumens: an entry's hot spot and flood can be tuned apart and don't shift when an angle changes, but the numbers don't match the lumens printed on the real lights.
* Brighter lights in NPC hands can dazzle the player more than vanilla ones.
