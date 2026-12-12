# PTT static

## Intent

Push-to-talk gives no audible cue. The user wants a short radio static click when their transmission starts and another when it ends, like the click in and out the mission handler's radio lines carry.

## Constraints and assumptions

- Recon, checked on 1.4.0.5 in the cooked assets and the UE4SS object dump (2026-12-12):
	- `pakchunk0` holds two standalone Wwise events beside the handler's voice lines: `/Game/WwiseAudio/Events/Default_Work_Unit/VO/VO_Sfx/VO_Sfx_Radio_Start` and `VO_Sfx_Radio_Stop` in the same folder, each with its own bank (`WwiseAudio/Event/28/VO_Sfx_Radio_Start.bnk`, `WwiseAudio/Event/14/VO_Sfx_Radio_Stop.bnk`).
	- A bank sets its sounds' output bus. Both events send to the bus the handler's lines use (`VO_MissionHandler_01`): an unnamed bus, id `4051583239`, under `Vo` < `_gameMix` < `Master Audio Bus` (`Init.bnk`). A parent container of the clicks carries an effect, presumably the radio filter. Which in-game volume slider scales `Vo` is not known.
	- `VO_Sfx_Radio_Start`'s bank holds a random container of 4 click variants, 0.18 to 0.32 s, with no repeat. `VO_Sfx_Radio_Stop`'s holds 4 others, 0.50 to 0.68 s, the same set `VO_MissionHandler_RadioInterrupt` plays, layered with a 10 s track 24 dB quieter. Before playing, it stops the start click and object `730274258`, which is not in its bank and not identified. Both stops act only on sounds playing from the same Wwise game object the event is posted on.
	- `IRRVoiceChatSubsystem` exposes `IsTransmitting`, `IsPushToTalkEnabled` and `IsConnected`. `IsTransmitting` follows the push-to-talk key whether or not voice chat is connected (`hud/voice_indicator.lua`).
	- A Wwise event asset loads with `LoadAsset` and plays from Lua: `actions/mag_refill.lua` plays `Play_SKS_LoadBullet` through `InventoryFunctionLibrary:PostInventoryAudioEvent(pawn, event)`. `AkGameplayStatics:PostEvent` and `AkAudioEvent:PostOnActor` exist as well.
- Checked in game on 1.4.0.5 (2026-12-12), in the hideout: the events are the handler's click in and click out. Each plays the same one of its variants on every post, whether posted on one game object or on a fresh one per post. The 10 s track is inaudible. Accepted: one click sound.
- Ruled out: `VO_Sfx_Radio_Stop` as the click out. It is too long and aggressive, so `VO_Sfx_Radio_Start` plays at both ends.
- Assumption, unverified: a Wwise event posted from Lua plays on the local machine only, so teammates don't hear the clicks.
- Ruled out: cutting the click out of a handler voice line by posting the line and stopping or seeking it. The standalone events make it unnecessary, and a line's click out sits at its end, after speech.
- The clicks follow the transmission, not the key: they play on `IsTransmitting` going up and down. A transmission that outlasts the key, as with a push-to-talk linger, clicks out when it ends.
- Clicks play whether or not voice chat is connected, alone as in co-op, following the same transmission the voice indicator shows.
- Clicks play only while push-to-talk is the voice mode. With open mic or voice activity `IsTransmitting` flips with speech, and the module plays nothing.
- The clicks play from a Wwise game object of the mod's own, never one the game plays sounds from. On the pawn's `AdvancedAk_Player` emitter, `player_body_volume` would scale the clicks.
- Ruled out: routing the clicks through another bus. The bus comes from the bank, so that needs a custom Wwise soundbank.

## Scope

Owned:
- `likhos-point-and-shoot/Scripts/audio/ptt_static.lua`
- `likhos-point-and-shoot/Scripts/core/player.lua`: the voice chat subsystem accessor.
- `likhos-point-and-shoot/Scripts/hud/voice_indicator.lua`: its use of that accessor.
- `likhos-point-and-shoot/Scripts/main.lua`: requiring, installing and ticking the module.
- `likhos-point-and-shoot/Scripts/config.lua`: the `ptt_static` setting.
- `likhos-point-and-shoot/README.md` and `CHANGELOG.md`.

Context only: the tick loop in `main.lua`, the Wwise post route `actions/mag_refill.lua` uses.

## Solution

- `core/player.lua` has one cached accessor for the game instance's `IRRVoiceChatSubsystem`, cached by path like `player.input_subsystem`. `hud/voice_indicator.lua` and `audio/ptt_static.lua` both read the subsystem through it, and neither keeps its own lookup.
- `audio/ptt_static.lua` owns the clicks. Each tick it reads whether push-to-talk is the voice mode and whether the mic is transmitting, and keeps the last value as a plain flag. It plays `VO_Sfx_Radio_Start` on the rise, and again on the fall unless the transmission was shorter than a minimum the module sets, which ends with no click out. Outside push-to-talk mode the flag follows the game silently, so switching modes plays nothing.
- The event is loaded on first use and found by path afterwards, as `actions/mag_refill.lua` does for its sound. It posts on the local machine on one Wwise game object the module owns, an AkComponent of its own on the local pawn, kept by path and made again for a new pawn. It keeps its bank's routing and volume, the handler's bus included.
- `main.lua` ticks the module from the existing tick loop when `config.ptt_static` is on, and starts the loop for it as it does for the voice indicator.
- `config.lua` has `ptt_static = true` next to the voice indicator settings, with a comment saying what it plays and when.
- The README lists the feature, and the changelog has it under `# Unreleased`.
- Result: pressing the push-to-talk key plays the handler's radio click, releasing it plays it again unless the press was short, in the hideout and in a raid, alone and in co-op.

## Tradeoffs

- The game's own radio clicks over a custom sound: no audio authoring and the clicks match the handler, but the user can't change the sound, and it depends on the events keeping their names.
- Clicks on transmission edges over key edges: they follow any linger and ignore a press the game doesn't act on. In solo, where `IsTransmitting` follows the key with no voice chat behind it, they click with nothing sent.
