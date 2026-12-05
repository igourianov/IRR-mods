# Player footsteps volume

## Intent

A Point and Shoot setting that lowers the player's own footsteps separately from enemy footsteps. The game's Footsteps slider in the audio settings scales both alike. The setting is a percentage: 100 or nil leaves the game's volume.

The setting changes what the player hears, nothing else. How far enemies hear the player stays vanilla.

## Constraints and assumptions

Recon on game version 1.4.0.5 (Steam build 27091646), from the UE4SS object dump and the cooked `BP_IRR_PlayerCharacter`, `FootstepMap` and `UMS_GameInstance`.

- The game's audio is Wwise. Player footsteps are the event `Player_Footsteps` and enemy footsteps are `Bots_Footsteps`.
- `UMS_GameInstance` applies the Footsteps slider as the global RTPC `MenuSetting_Volume_Footsteps` through `/Script/AkAudio.AkGameplayStatics:SetRTPCValue`. In game the slider scales `Player_Footsteps` and `Bots_Footsteps` alike and leaves breathing alone. Whether the Wwise project maps the RTPC onto the footstep sounds or onto a bus volume is unknown. Only the former would let a per-object override reach one emitter.
- `BP_IRR_PlayerCharacter` has one AkComponent, `AdvancedAk_Player` (`/Script/Test_C.AdvancedAkComponent`, a subclass of `/Script/AkAudio.AkComponent`). Every sound the Blueprint posts plays on it: `Player_Footsteps` (through `AkComponent:PostAkEvent` and through `AkGameplayStatics:PostEvent` on the pawn itself), `Player_Breathing_Loop_start` and `_stop`, `Player_HitReacts_Male01`, `Imp_Dirt` and `GUI_DeathStinger`. The Blueprint also sets the `player_*` RTPCs on it.
- Enemy hearing doesn't depend on any volume. The footstep event handler in `BP_IRR_PlayerCharacter` reports an AI noise tagged `Footsteps` whose range comes from `/Script/Test_C.AdvancedMovementComponent:CalcFootstepSoundRange`. It never reads the event's `VolumeMulti`.
- Ruled out: `AGR_SoundMaster.VolumeMultiplier` (2 on the player). `FootstepMap`, the pawn's `DA_AGR_FootstepConfig`, has an empty `Sounds` map, so that component plays no sound and only spawns particles.
- Ruled out: a dedicated emitter that reposts `Player_Footsteps` on a component of the mod's own. It would mean blanking the vanilla posts and mirroring every surface and stance switch and every player RTPC through hooks on six native functions, and a missed switch would make steps play on the default surface.
- Ruled out: finding an RTPC that only the player footsteps use in the Wwise soundbank. It needs bank parsing and may not exist.
- `AkComponent:SetOutputBusVolume(BusVolume)` scales every voice the component plays, including ones posted later, from 0 (silent) to 1 (unchanged), and holds for the component's lifetime. Values above 1 are left out: whether Wwise amplifies or clips with them is unknown.
- Assumption, unverified: sounds posted from outside the player Blueprint, such as animation notifies and weapon or inventory handling, may also play on `AdvancedAk_Player`. The setting scales whatever plays on it. The in-game test lists what else gets quieter.
- Assumption, unverified: one of the player character's possession events, `BP_IRR_PlayerCharacter_C:ReceivePossessed` or `OnPossessed_Client`, runs on the local machine for the local pawn every time a pawn is possessed (hideout, raid, respawn), alone and in co-op.

## Scope

Owned:

- `likhos-point-and-shoot/Scripts/audio/body.lua`, a new domain folder for sound settings.
- `config.lua`: the `player_body_volume` entry.
- `main.lua`: its install line.
- `likhos-point-and-shoot/README.md` and `CHANGELOG.md`: the setting's entry.

Context only: `core/player.lua` (`M.pawn`, `M.controller`), `lib/hook.lua`, `lib/util.lua`.

## Solution

### Config

`player_body_volume` in `config.lua`, a percentage of the game's volume from 0 to 100. The committed value is nil, so the feature is off by default. Its comment says it also scales the player's breathing, hit reacts and other sounds that play on the player's body, and that the game's Footsteps slider scales player and enemy footsteps alike. nil or 100 leaves the game's volume: `main.lua` doesn't install the module for nil, and the module installs no hooks for 100. Any other value outside 0 to 100, or one that isn't a number, logs one `log.error` saying the volume stays vanilla, and nothing is installed. Values follow the `objective_marker_range` pattern: parsed in `install()`.

### audio/body.lua

It sets the output bus volume of the local player pawn's `AdvancedAkComponent` to `player_body_volume / 100`.

- `install()` checks the config value, hooks the player character's possession through `lib/hook.lua`'s guarded group, and applies the volume to the current pawn right away, so a hot reload takes effect without a respawn.
- On each possession it applies the volume only to the pawn the local PlayerController controls. Teammates' pawns in co-op keep the game's volume.
- It finds the component by class on the pawn, not by the Blueprint variable name, and holds no UObject between calls.
- A missing component or a failed call logs once through the hook group, and that pawn keeps the game's volume.

### Result

In the hideout and in raids, the player hears their own footsteps, breathing and hit reacts at the set percentage, on top of the game's own volume. The game's Footsteps slider still scales player and enemy footsteps alike, and enemies hear the player as before.

## Tradeoffs

- One volume for every sound on the player's emitter, chosen over a dedicated footsteps emitter. It costs separate control of breathing and hit reacts, and buys no hooks on sound calls and no risk of wrong surface sounds.
- The setting is called body volume rather than footsteps volume, since it scales every sound on the player's emitter. The config comment and the README name footsteps first, as what the player is after.
- Changing the config to nil and hot reloading leaves the current pawn at the old volume until the next possession, since an uninstalled module doesn't reset it.

## Open questions

- Overriding `MenuSetting_Volume_Footsteps` on the player's emitter would scale the player's footsteps alone, leaving breathing and hit reacts at the game's volume. It works only if the RTPC is mapped onto the footstep sounds rather than a bus volume, which an in-game test of the override settles.
