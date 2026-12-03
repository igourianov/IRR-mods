# Mag and sight ergonomics

## Intent

Two TODO items for Likho's Rebalance:

1. **Mags.** Rebalance mag ergonomics around the basic 30 round mag as 0, with heavy penalties for 45 rounds and up and a bonus of up to 5 for 10 and 20 round mags.
2. **Sights.** An ergonomics penalty for large sights and a bonus of up to 5 for red dots.

## Constraints and assumptions

* Game ergonomics is the plain sum of the weapon's base and every mounted part's `Ergonomics` stat, mag and sight included. Vanilla mags already carry ergonomics (-2 for most 30 rounders), so this holds for mags. Assumed for sights from the ACOG 4x24, ShortDot, BRAVO4 and ATACR, the only sights with a vanilla value.
* A definition without an ergonomics value has no `U_Ergonomics_C` entry in `ItemStats` at all, not a zero one. Every red dot and every other sight without a vanilla value is such a definition. So is the AUG 30 round mag, which stays at 0 and needs no entry. All of them carry a `U_Weight_C` entry.
* Unverified: the game reads an ergonomics entry added to a definition that had none, the same as a vanilla one.
* Within a tier, items spread by their `U_Weight_C` value as the mod sets it: the lightest gets the tier value, the heaviest 1 below, linear between, rounded to 0.5. The game's weights are used as they are, except for mags and sights whose real weight is published, which the mod sets to that weight rounded to 0.05 kg. Ten items are set by hand outside the spread: the AK-12 Polymer 30 is +1, the AK 5.45 ProMag 30 is 0, the AK 7.62 Star 20 is +3, the AK PMAG Gen M3 7.62 30 is +1, the SKS Star 20 is +1, the SKS Tapco 20 is -5, the AUG 30 is 0, the FAL 20 is +4, the FAL 30 is 0 and the LAMG box 150 is -25.
* A mag's stats are global, while its role differs by weapon (the 20 round FAL mag is the FAL's standard and the RFB's short mag), so tiers follow capacity within a caliber family. A weapon whose standard mag isn't a 30 rounder (or a 20 rounder for full power) runs that mag's bonus by default: the SKS's 10 round mag and the MPX's 25 round mag (`DA_MPX` mounts `DA_MPX_9x19_25Rnd`).
* A mag that is the only one its weapon takes is 0: the SVDS, SCAR-H, P90 and QSZ-92 mags. None of them fits another weapon. The LAMG box 150 is the exception: it is -25 and the LAMG's base absorbs it (see Weapon base).
* Every weapon except the QSZ-92 can mount a red dot (slot tree walk over the gunsmith index, vanilla slots), pistols through the RMR or DeltaPoint mount.
* Ruled out: pistol, shotgun and bolt-action mags with siblings (pistol extended mags, M2 tubes, Saiga 12K, VR80, M700 and SRS-A2 mags) keep vanilla ergonomics.
* Ruled out: iron sights, the CQ carry handle and integral sights get no value. Red dots are the bonus tier over them.
* Ruled out: stopping red dot bonuses from stacking. Offset rails take extra red dots, and by the plain sum each adds its bonus (untested in game). The mod leaves that open to players and the README lists it as a known issue.
* Ruled out for now: a general raise of weapon base ergonomics. Weapon bases stay as they are, apart from the LAMG offset, until the mag and sight values are tested in game. With them, the best builds of six SMGs pass 105 (Vector 110, Rattler and Honey Badger 108, MP5 and MP5K 107.5, MPX 106) and the P90, AKS-74U and PP-19 reach 103 to 105, mostly from the +5 red dot and the short SMG mags. Unknown whether the game clamps at 100.

## Scope

Owned:

* `likhos-rebalance/stats.json`: mag, sight and weapon ergonomics entries, and mag and sight weights where a real one is published.
* `tools/pak/pak.ps1`, stats stage: writing a stat a definition doesn't carry yet.
* `tools/gunsmith/gunsmith.json`: which categories the search skips.
* `tools/gunsmith/gunsmith.ps1`: how the search treats a weapon's only mag.
* `likhos-rebalance/README.md` and `CHANGELOG.md`.

Context only: the gunsmith index and the rest of its search (`gunsmith.ps1` already applies `stats.json` ergonomics to any item, entry or not), `build.ps1`, the weapon presets.

## Solution

### 1. Mag tiers

`stats.json` sets every rifle, SMG, DMR and LMG mag's ergonomics. Recoil is untouched. It also sets each mag whose real empty weight is published to that weight rounded to 0.05 kg, shown below as the new weight with the game's in brackets. The SKS Star 20 matches no identified real mag and is set to 0.20 by hand. Mags with no published real weight keep the game's: AK 5.45 Polymer 45, AK 5.45 drum 95, AK Molot 5.56 45 (no real counterpart), Z111 (the STV-380's factory mag), SCAR-L 30, AUG 42, MP5 X-5 50, PP-19 30, PP-19 F5 50, VAL 10 and 20, FAL 20, 30 and 50, M14 10, AR-10 20, SKS Standard 10 (a fixed internal mag in reality), SVD 10, LAMG box 150 and QSZ-92 15. Hand-set items still count toward a tier's lightest and heaviest weight. Tier values for the lightest item in each tier:

| Tier | Intermediate (5.45, 5.56, 7.62x39, 9x19, .45 ACP) | Full power (7.62x51, 9x39) |
| --- | --- | --- |
| 10 to 13 | +5 | +5 |
| 20 to 25 | +3 | 0 |
| 30 | 0 | -5 |
| 35 | -3 | |
| 42 to 45 | -6 | |
| 50 to 60 | -12 | -18 |
| 75 to 95 | -18 | |
| Only mag of its weapon | 0 | 0 |

Per item, by gun. A mag fits every gun of its group, and the AK 5.45 ProMag 30 and AK 5.45 60 also fit the AK-101, AK-102, AK-103 and AK-104.

| Mag | Weight | Vanilla | New |
| --- | --- | --- | --- |
| **AK-74M, AK-12, AK-105, AKS-74, AKS-74U, RPK-74** | | | |
| AK 5.45 Bakelite 30 | 0.25 (game 0.10) | -2 | -1 |
| AK 5.45 ProMag 30 | 0.20 (game 0.20) | -2 | 0 (set by hand) |
| AK-12 Polymer 30 | 0.20 (game 0.50) | -2 | +1 (set by hand) |
| AK 5.45 Polymer 45 | 0.20 | -4 | -7 |
| AK 5.45 60 | 0.30 (game 0.30) | -5 | -12 |
| AK 5.45 drum 95 | 0.50 | -8 | -18 |
| **AK-101, AK-102** | | | |
| AK 5.56 Black 30 | 0.15 (game 0.10) | -2 | -0.5 |
| AK Molot 5.56 45 | 0.20 | -4 | -7 |
| **AK-103, AK-104, MK-47, STV-380** (the STV-380 takes no 75) | | | |
| AK 7.62 Star 20 | 0.10 | -2 | +3 (set by hand) |
| AK 7.62 Bakelite 30 | 0.25 (game 0.11) | -2 | -1 |
| Z111 7.62 30 | 0.12 | -2 | 0 |
| AK PMAG Gen M3 7.62 30 | 0.20 (game 0.13) | -1.5 | +1 (set by hand) |
| AK Molot 7.62 75 | 0.60 (game 0.65) | -8 | -19 |
| **M4A1, MCX Virtus, Rattler, Honey Badger, SCAR-L, QBZ-97, CQ** | | | |
| AR-15 Colt A2 20 | 0.10 (game 0.08) | -1 | 3 |
| AR-15 Colt A2 30 | 0.10 | -2 | 0 |
| SCAR-L 30 | 0.13 | -2 | -0.5 |
| SureFire MAG5 60 | 0.20 (game 0.40) | -5 | -12 |
| Magpul PMAG 60 (D-60 drum) | 0.60 (game 0.50) | -6 | -13 |
| **AUG A3** | | | |
| AUG 30 | 0.20 (game 0.20) | none | 0 (set by hand, stays without an entry) |
| AUG 42 | 0.13 | -4 | -6 |
| **SKS** | | | |
| SKS Standard 10 | 0.10 | -0.5 | 5 |
| SKS Tapco 20 | 0.15 (game 0.50) | -2 | -5 (set by hand) |
| SKS Star 20 | 0.20 (game 0.50) | -3 | +1 (set by hand) |
| **MP5, MP5K, MP5SD** | | | |
| MP5 KCI 20 | 0.15 (game 0.50) | -1 | 2.5 |
| MP5 30 | 0.20 | -2 | -0.5 |
| MP5 X-5 50 | 0.50 | -4.5 | -12.5 |
| **MPX** | | | |
| MPX 25 | 0.15 | -2 | 2.5 |
| MPX 35 | 0.15 (game 0.20) | -5 | -3 |
| MPX F5 50 | 0.70 (game 0.65) | -12 | -13 |
| **PP-19** | | | |
| PP-19 30 | 0.08 | -1.5 | 0 |
| PP-19 F5 50 | 0.50 | -11 | -12.5 |
| **Vector** | | | |
| Vector 13 | 0.10 (game 0.50) | -0.75 | 5 |
| Vector 30 | 0.20 (game 0.10) | -2 | -0.5 |
| **AS VAL, VSS** | | | |
| VAL 10 | 0.12 | -1 | 5 |
| VAL 20 | 0.20 | -2 | -0.5 |
| **FAL, RFB** (the RFB takes no 50) | | | |
| FAL 20 | 0.10 | -1 | +4 (set by hand) |
| FAL 30 | 0.15 | -2 | 0 (set by hand) |
| FAL 50 | 0.35 | -4.5 | -18 |
| **M14, M305** | | | |
| M14 10 | 0.22 | -1 | 4 |
| M14 20 | 0.20 (game 0.34) | -2.5 | -0.5 |
| M14 X-14 drum 50 | 1.10 (game 0.72) | -11 | -19 |
| **SR-25, Galil ACE** | | | |
| AR-10 20 | 0.45 | -3 | -1 |
| Magpul PMAG 20 LR/SR | 0.15 (game 0.50) | -2 | 0 |
| AR-10 X-25 50 | 1.15 (game 0.60) | -12 | -19 |
| **Single mag guns** | | | |
| SVD 10 (SVDS) | 0.10 | -2 | 0 |
| SCAR-H 20 (SCAR-H) | 0.25 (game 0.10) | -2 | 0 |
| P90 50 (P90) | 0.15 (game 0.35) | -3 | 0 |
| LAMG box 150 (KAC LAMG) | 0.95 | -11 | -25 (set by hand) |
| QSZ-92 15 (QSZ-92) | 0.50 | -1.5 | 0 |

### 2. Sight tiers

`stats.json` sets sight ergonomics by size and magnification, spread by weight the same way. It also sets each sight whose real weight is published to that weight rounded to 0.05 kg, shown as the new weight with the game's in brackets. The OKP-7, OKP-77 and QBZ-97 3x keep the game's weight. The SkeetIR's is the bare monocular without battery or mount. The HHS-1's is the sum of its EXPS3, G33 and STS mount.

| Sight | Weight | Vanilla | New |
| --- | --- | --- | --- |
| **Red dot, reflex, holographic (+5)** | | | |
| Trijicon RMR | 0.05 (game 0.22) | none | 5 |
| Aimpoint ACRO P2 | 0.05 (game 0.06) | none | 5 |
| Leupold DeltaPoint | 0.05 (game 0.10) | none | 5 |
| Aimpoint Micro T1 | 0.10 (game 0.12) | none | 5 |
| Zenitco PK-06 | 0.10 (game 0.45) | none | 5 |
| Trijicon MRO | 0.10 (game 0.12) | none | 5 |
| OKP-77 | 0.20 | none | 4.5 |
| Leupold Carbine Optic | 0.25 (game 0.10) | none | 4.5 |
| OKP-7 | 0.30 | none | 4 |
| EOTech EXPS3 | 0.30 (game 0.25) | none | 4 |
| Vortex UH-1 | 0.35 (game 0.32) | none | 4 |
| **Hybrid and 1x thermal (-3)** | | | |
| Trijicon SkeetIR | 0.25 (game 1.30) | none | -3 |
| EOTech HHS-1 | 0.55 (game 0.50) | none | -4 |
| EOTech CNVDT | 0.60 (game 1.00) | none | -4 |
| **Compact magnified (-5)** | | | |
| Fero-Z 4x24 | 0.30 | none | -5 |
| QBZ-97 3x | 0.30 | none | -5 |
| HAMR 4x24 | 0.35 (game 0.40) | none | -5 |
| BRAVO4 4x30 | 0.40 (game 0.42) | -2 | -5.5 |
| ACOG 4x24 | 0.40 (game 0.42) | -2 | -5.5 |
| PSO-1 4x24 | 0.60 (game 0.40) | none | -6 |
| Elcan 1-4x | 0.65 (game 0.10) | none | -6 |
| **Large magnified (-8)** | | | |
| Vudu 1-6x | 0.55 (game 0.57) | none | -8 |
| ShortDot 1-8x24 | 0.65 (game 0.60) | -2 | -8 |
| Elcan 1.5x/6x | 0.70 (game 0.68) | none | -8.5 |
| ACOG 6x48 | 1.05 (game 0.95) | none | -9 |
| **Long range (-12)** | | | |
| Nightforce ATACR 4-16x42 | 0.85 (game 0.90) | -3 | -12 |

Iron sights and the CQ carry handle keep no value.

### 3. Weapon base

Weapon base ergonomics stay as they are, except for the KAC LAMG: its base is 25 higher to offset its only mag, the -25 box, so a built LAMG lands where it would with a 0 box.

### 4. Pak stats stage

`pak.ps1`'s stats stage writes a stat a definition doesn't carry yet. It adds the `ItemStats` entry and its stat object export, copied from the definition's own Weight entry and object, which every item carries with the same additive shape as Ergonomics, and adds the imports of the stat's class, package and default object. The added object has no properties of its own, the same as the ACOG 4x24's ergonomics object. Only Ergonomics can be added, since another stat may have another shape. A definition that already carries the stat is edited as now. The round trip check covers the new entries like any other edit.

### 5. Gunsmith

`gunsmith.json` no longer skips Sight and caps it at one per build, so best builds take one red dot where one fits, and `-Detail` lists it. Figures leave out extra red dots on offset rails. Mag stays skipped, except for a weapon whose mag slot accepts exactly one mag: `gunsmith.ps1` mounts that mag in every build of the weapon, so its ergonomics counts and `-Detail` lists it. The KAC LAMG's figure therefore includes its -25 box and matches the game, and the other single-mag weapons' figures are unchanged, since their mags are 0. For every other weapon a figure is the figure with a 0 mag: a short mag's bonus, a drum's penalty and the -0.5 to -1 of a heavier standard mag come on top in game.

### 6. Player docs

README "Attachments" states the intent of the mag and sight changes and the weight spread, without per-tier values. "Weapons" says that weapon figures are for builds with a 30 round (or 20 round full power) mag and a red dot. "Compatibility" lists the mag and sight definitions and the KAC LAMG, which it already lists. The changelog's Unreleased section lists both.

## Tradeoffs

* Red dot bonus over red dot as 0: what the TODO asks, and it makes iron sights a real choice to give up. The cost is an asset edit the pak tool doesn't support yet.
* Weight spread over hand-picked values: one rule, no per-item judgement. Items with no published real weight keep the game's, which is uneven in places.
