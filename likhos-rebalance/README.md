# Likho's Rebalance

Rebalances weapons and attachments and fixes classification for several guns.

## Classification

*Not included in the public co-op version of this mod.*

* FAL: Rifle -> DMR.
* SVD: Sniper -> DMR.
* VSS: Rifle -> DMR.
* SKS: DMR -> Rifle.
* AKS-74U, Rattler, Honey Badger: Rifle -> SMG.

## Caliber/Ammo

* Rechambered Rattler from 5.56 to 300 BLK.
* Increased bleed chance on 7.62 HP ammo from 10 to 40%.

## Grenades

* Fixed F-1 missing explosion and shrapnel overrides. It now deals the same damage as M67 and RGO.
* Fixed grenades physics to behave like heavy, dense objects. Now they bounce much less, and slide somewhat better.
* Smoke and gas grenades last 60 seconds instead of 20 and build up faster. Now they're actually useful for area denial.

## Recoil and ergonomics

Each attachment type and weapon group has its own role instead of one do-all pick.

### Attachments

* Suppressors only suppress sound. One mounted on a flash hider or brake cancels that device's recoil bonus, so a suppressed build recoils as if it had no muzzle device.
* The SilencerCo Hybrid 46 fits most calibers, so it costs more ergonomics than the dedicated suppressors.
* The AS VAL and VSS can't fire without their integral suppressors, which keep their vanilla stats. Their base recoil is raised instead, so they recoil about like a suppressed 7.62x39 AK and handle better.
* Brakes and compensators reduce recoil much more at a small ergonomics cost. Flash hiders improve ergonomics and slightly reduce recoil. Thread protectors and adapters no longer affect recoil.
* Stocks are rescaled by build. Lightweight and skeletonized stocks give the most ergonomics and the least recoil reduction, heavy padded stocks the opposite.
* Buffer tubes, the SKS SAGE and M14 Troy SASS chassis and the QBZ-97 cheek rest lose their recoil bonuses, since they stacked with the stock mounted on them. Buffer tubes also lose some ergonomics. The cheek rest keeps its ergonomics.
* Foregrips now have better stats spread and variety
* Mags trade capacity for handling. A standard mag is neutral, short mags handle better and extended mags and drums cost more the bigger they are. A weapon's only mag is neutral.
* Red dots handle better than iron sights. Magnified, hybrid and thermal sights cost more the bigger they are.

### Weapons

* Fire rates match the real guns: AK-101 to AK-105 600 rpm, SCAR-L 625 rpm, AK-74M, AKS-74 and QBZ-97 650 rpm, AK-12, AKS-74U and MP5SD 700 rpm, MP5 and PP-19 800 rpm, MP5K and VSS 900 rpm, Vector 1100 rpm.
* AKs recoil more per shot to offset the ARs' higher fire rate. An AK with a brake recoils less than an AR with a flash hider. With suppressors on both, the AR is ahead.
* 7.62x39 AKs recoil more than 5.45 ones. A brake brings them to about AR level.
* 5.56 rifles that fit no brake (M4A1, MCX Virtus, CQ, QBZ-97) recoil less.
* LMGs recoil less than the rifle they're built on and handle worse.
* Bullpups (AUG A3, QBZ-97) have much better ergonomics and handle as well as the best AR. ARs keep the lowest recoil through their stocks.
* The SCAR-L and STV-380 built-in stocks count as mid-range AR and AK stocks. The STV-380 recoils between a braked and a suppressed AK-103 and can't take a brake or a suppressor.
* 7.62x51 and 7.62x54R battle rifles and DMRs have much lower ergonomics and recoil a bit more than a braked 7.62x39 AK. The full auto FAL, M14 and SCAR-H match that per second of fire, the semi-auto ones per shot. The RFB handles about like an AR. The SVDS fits no brake, so it sits between braked and suppressed recoil.
* The MK-47 is an all-around better SKS: it recoils less and handles much better.
* SMGs recoil more than rifles, about as much as a suppressed AK, and reach the best ergonomics in the game. The AKS-74U recoils the most and the MP5SD the least. The PP-19 brake and P90 "flash hider" reduce much less recoil, while the AKS-74U and Honey Badger take rifle brakes and keep a bigger gap between braked and suppressed recoil.

## Versions

The mod comes as two files with the same version:

* **Standard**: the whole mod. Every player in a co-op game needs it, so it can't be used in public co-op.
* **Public co-op**: the whole mod except the weapon classification changes. It leaves the game's item tags untouched, so you can host and join public co-op games with players who don't run the mod.

## Installation

Install only one of the two files. Both use the same pak name, so installing one replaces the other.

Extract the zip into `PROJECT QUARANTINE\Test_C\Content\Paks`. You should end up with `PROJECT QUARANTINE\Test_C\Content\Paks\~mods\likhos_rebalance_P.pak`.

The mod doesn't need UE4SS or the IRR mod merger.

It conflicts with other mods that change weapon or attachment stats or grenades, and with mods that move the same weapons to another class.

## Uninstall

Delete `likhos_rebalance_P.pak`. Weapons, ammo and attachments already in your stash stay there and go back to their vanilla class, caliber and stats.

## Known issues

* With the standard file, every player in co-op needs the same version of the mod. The game refuses a player whose item tags differ from the host's, and the mod changes weapon tags when it moves weapons between classes. Use the public co-op file for public games.
* Vendor/Gunsmith screen shows Rattler as 0/30 ammo. Run the `ResetVendor` console command to fix.
* Some devices are misnamed in the vanilla game. E.g. `P90 flash hider` is actually a muzzle brake / compensator. This mod only changes stats, not names.
* Vanilla does a simple sum of ergonomics and recoil stats when multiple muzzle devices are equipped (e.g. a suppressor over a muzzle brake). The mod works around it for recoil, since a suppressor cancels its mount's recoil bonus, but ergonomics still add up.
* Red dots on offset rails add their bonus on top of the main sight's, so a build with several red dots handles better than intended.
