# Likho's Rebalance

Rebalances weapons and attachments and fixes classification for several guns.

## Classification

Not included in the public co-op version of this mod.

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

* AK fire rates match the real guns: AK-101 to AK-105 600 rpm, AK-74M and AKS-74 650 rpm, AK-12 and AKS-74U 700 rpm.
* AKs recoil more per shot to offset the ARs' higher fire rate. An AK with a brake recoils less than an AR with a flash hider. With suppressors on both, the AR is ahead.
* 7.62x39 AKs recoil more than 5.45 ones. A brake brings them to about AR level.
* 5.56 rifles that fit no brake (M4A1, MCX Virtus, CQ, QBZ-97) recoil less.
* LMGs recoil less than the rifle they're built on and handle worse.
* Bullpups (AUG A3, QBZ-97) have much better ergonomics and handle as well as the best AR. ARs keep the lowest recoil through their stocks.
* The SCAR-L and STV-380 built-in stocks count as mid-range AR and AK stocks. The STV-380 recoils between a braked and a suppressed AK-103 and can't take a brake or a suppressor.
* 7.62x51 and 7.62x54R battle rifles and DMRs have much lower ergonomics and recoil a bit more than a braked 7.62x39 AK. The full auto FAL, M14 and SCAR-H match that per second of fire, the semi-auto ones per shot. The RFB handles about like an AR. The SVDS fits no brake, so it sits between braked and suppressed recoil.
* The MK-47 is an all-around better SKS: it recoils less and handles much better.
* SMGs recoil more than rifles, about as much as a suppressed AK, and reach the best ergonomics in the game. The AKS-74U recoils the most and the Vector the least. The PP-19 brake and P90 "flash hider" reduce much less recoil, while the AKS-74U and Honey Badger take rifle brakes and keep a bigger gap between braked and suppressed recoil.

## Versions

The mod comes as two files with the same version:

* **Standard**: the whole mod. Every player in a co-op game needs it, so it can't be used in public co-op.
* **Public co-op**: the whole mod except the weapon classification changes. It leaves the game's item tags untouched, so you can host and join public co-op games with players who don't run the mod.

## Installation

Install only one of the two files. Both use the same pak name, so installing one replaces the other.

Extract the zip into `PROJECT QUARANTINE\Test_C\Content\Paks`. You should end up with `PROJECT QUARANTINE\Test_C\Content\Paks\~mods\likhos_rebalance_P.pak`.

The mod doesn't need UE4SS or the IRR mod merger.

## Uninstall

Delete `likhos_rebalance_P.pak`. Weapons, ammo and attachments already in your stash stay there and go back to their vanilla class, caliber and stats.

## Compatibility

The mod moves weapons between classes through its own tag file, `Config/Tags/likhos-rebalance.ini`, so it works alongside mods that replace or merge `DefaultGameplayTags.ini`. It conflicts with any mod that moves the same weapons to another class.

The mod replaces these game files:

- The Rattler's item definition and preset (`ID_Sig_Sauer_MCX_Rattler`, `DA_Sig_Sauer_MCX_Rattler`)
- The item definition of the 7.62x39 HP round (`ID_762x39_HP`)
- The F-1 grenade's explosive (`BP_F-1_Hand_Grenade_Explosive`)
- The three grenade master Blueprints (`BP_MasterExplosive_InstantDamage`, `BP_MasterExplosive_AreaEffect`, `BP_MasterExplosive_Flash_Bang`)
- The smoke and gas grenades' explosives (`BP_RGD_Smoke_Grenade_Explosive`, `BP_RGR_Gas_Grenade_Explosive`)
- The item definitions (`ID_*` under `Items/Attachments`) of:
  - Every muzzle device except the AUG RAT Worx adapter, the M14 National Match brake and the AS VAL and VSS integral suppressors
  - Buffer tubes, AR, MCX, AK and FAL stocks, the SKS SAGE and M14 Troy SASS chassis and the QBZ-97 cheek rest
  - The Stark SE3, Troy Modular Combat Grip, Magpul MOE RVG and every M-LOK foregrip
  - Every rifle, SMG, DMR and LMG mag except the AUG 30 round mag, and the QSZ-92 mag
  - Every sight except iron sights and the CQ carry handle
- The item definitions of these weapons (`ID_*` under `Items/Weapons`): AK-74M, AK-12, AK-105, AK-101, AK-102, AKS-74, AK-103, AK-104, M4A1, MCX Virtus, CQ, QBZ-97, AUG A3, SCAR-L, STV-380, MK-47, SKS, FAL, M14, SCAR-H, SR-25, Galil ACE, M305, RFB, SVDS, AKS-74U, PP-19 Vityaz, P90, MPX, Vector, MP5, MP5K, MP5SD, Honey Badger, KAC LAMG, RPK-74, RIA VR80, AS VAL and VSS

It conflicts with any other mod that replaces those files, and it needs an update after every game patch that changes them.

## Known issues

* With the standard file, every player in co-op needs the same version of the mod. The game refuses a player whose item tags differ from the host's, and the mod changes weapon tags when it moves weapons between classes. Use the public co-op file for public games.
* Vendor/Gunsmith screen shows Rattler as 0/30 ammo. Run the `ResetVendor` console command to fix.
* Some devices are misnamed in the vanilla game. E.g. `P90 flash hider` is actually a muzzle brake / compensator. This mod only changes stats, not names.
* Vanilla does a simple sum of ergonomics and recoil stats when multiple muzzle devices are equipped (e.g. a suppressor over a muzzle brake). The mod works around it for recoil, since a suppressor cancels its mount's recoil bonus, but ergonomics still add up.
* Red dots on offset rails add their bonus on top of the main sight's, so a build with several red dots handles better than intended.
