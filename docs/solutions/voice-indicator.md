# Voice indicator

## Intent

The game shows no sign of your own voice chat state on your HUD. Teammates see a speaker icon on your nameplate when you talk, but you can't tell whether your push-to-talk key registered or your mic is sending. The user wants a popup, like the magazine check card, that shows just above the health and effects HUD while the mic is transmitting, and that reflects the true voice state: the configured color while voice chat is connected, the vanilla color while it isn't.

## Constraints and assumptions

### Recon

From the UE4SS object dump of 1.4.0.5 (Steam build 27091646), taken 2026-12-02 in the hideout.

- Voice chat runs through `IRRVoiceChatSubsystem` (`/Script/Test_C`), a game instance subsystem. All its functions are native. Those that read the local state:
	- `IsPushToTalkHeld`: the push-to-talk key is held.
	- `IsTransmitting`: the mic is sending.
	- `IsPushToTalkEnabled`, `IsConnected` and `IsLocalPlayerTalking` exist as well.
	- `OnPlayerTalkingChanged` is a multicast delegate on the subsystem.
- The push-to-talk key goes through the input handler `IH_PushToTalk_C` (`/Game/Blueprints/InputSystem/InputHandlers/IH_PushToTalk`), instanced in `DA_IngameInput`, which drives the subsystem's `SetPushToTalkHeld`.
- Other players' nameplates are `WBP_KronosExampleInGamePlayer_C` (`/Game/Blueprints/Gameloop/InGame/WBP_KronosExampleInGamePlayer`), an `IRRInRaidPlayerWidget`, whose `K2_OnPlayerTalkingChanged` shows its `AudioBox`. That box holds `W_IRR_BaseIcon`, a `W_IRR_BaseIcon_C` (`/Game/Blueprints/UICore/Widgets/Base/W_IRR_BaseIcon`) with the properties `IconTexture`, `IconColor` (`SlateColor`), `IconSize`, `IconPadding`, `BorderIcon` and `BorderColor`.
- The HUD is `W_InGame_C` (`/Game/Blueprints/UICore/Widgets/Base/W_InGame`). Its root `Content` overlay holds, among others, its property `W_StaminaAndHealthBars`, a `W_StaminaAndHealthBars_C` holding the effects bar `W_GameplayEffectsBar` and the health and stamina bars, with a `FadeInOut` animation.

Confirmed in game:

- Solo, in raid: voice chat never connects. `GetConnectionState` is `Disconnected` (0) and `IsConnected` and `IsCaptureRunning` are false. `GetStatusText` reads `connection closed (peer limit exceeded), retry in 30s`, and the subsystem retries every 30 seconds.
- `IsTransmitting` follows the push-to-talk key in push-to-talk mode, connected or not: it is true while the key is held, the same as `IsPushToTalkHeld`, even with voice chat disconnected and capture off.
- `IsLocalPlayerTalking` stays false while speaking with capture off.
- The game's settings menu has only the push-to-talk keybind. `AdvancedAudioSettings` still holds `bVoiceActivityDetection` and `bDefaultPushToTalk`, and the subsystem has `SetVoiceActivityDetection`.
- The nameplate template's `IconTexture` is readable at runtime with no nameplate on screen, and a `W_IRR_BaseIcon_C` created from Lua with the template's properties draws the speaker icon.
- The nameplate's icon size is too small to read on the HUD.
- The magazine check card's spot is too high above the health bar.

### Assumptions

Unverified. The build checks each.

- The `Content` overlay takes a new child, and that child shows and hides with the HUD. Inventory, map and menus that hide the HUD hide the icon too.
- Setting `IconColor` on a built `W_IRR_BaseIcon_C` and calling its `PreConstruct` again recolors it on screen.
- In a co-op session, `IsConnected` is true while voice chat is up, and `IsTransmitting` is true while the key is held.
- `W_StaminaAndHealthBars`' slot bottom padding plus its desired height is the top edge of the health and effects HUD, including the effects it currently lists.
- A level load builds a new HUD and the old one lingers off screen until garbage collected. `IsVisible` on a HUD is true only for the one on screen.
- Calling `IsTransmitting` and `IsConnected` every frame costs nothing measurable.

### Ruled out

- A pak edit of `W_InGame`. Point and Shoot is a Lua mod and the HUD changes with game patches.
- A text label instead of an icon. The user picked the vanilla speaker icon.
- The magazine check card's spot. Seen in game, it sits too high above the health bar.
- Placing the icon inside `W_StaminaAndHealthBars`. Its `FadeInOut` animation would fade the icon with the bars.
- Reading the push-to-talk key with `IsPushToTalkHeld`. `IsTransmitting` already follows the key in push-to-talk mode and covers voice activation too.
- Hiding the icon in solo. A held key with voice chat down shows the icon in the vanilla color, so the key still gives feedback.
- Dimming the icon while voice chat is down. The user prefers color to mark the connection.
- Binding to `OnPlayerTalkingChanged`. It reports detected speech, not transmission, and binding a Lua callback to a native multicast delegate needs a UFunction to bind.
- Showing teammates' talking state on the HUD. Their nameplates already do.

## Scope

Owned, all in `likhos-point-and-shoot`:

- `Scripts/hud/voice_indicator.lua`, a new module.
- `Scripts/config.lua`: the `voice_indicator` and `voice_indicator_connected_color` settings.
- `Scripts/main.lua`: installing the module, ticking it from the tick loop and resetting it on level load.
- `Scripts/core/player.lua`: the `hud()` lookup.
- `Scripts/actions/fire_mode.lua`: how it finds the fire mode card on screen. Its card placement, actions and pose stay as they are.
- `README.md`, `CHANGELOG.md` and the minor version in `mod.txt`.

Context only: `lib/util.lua` and `lib/log.lua`, used as they are. `keybinds/menu.lua`, whose widget creation through `WidgetBlueprintLibrary` the module follows. `hud/temp_health.lua`, whose `"#RRGGBB"` parsing the module follows.

## Solution

### hud/voice_indicator.lua

Pops up the speaker icon just above the health and effects HUD while the local player's voice is live.

- The icon has three states, read from `IRRVoiceChatSubsystem`: hidden while `IsTransmitting` is false, in the configured color while `IsTransmitting` and `IsConnected` are both true, and in the template's vanilla color while `IsTransmitting` is true and `IsConnected` is false. In push-to-talk mode it shows while the key is held, and in voice activation mode while the mic sends. With no color configured both shown states look alike.
- `tick()` runs every frame from the main tick loop. It reads the state and acts only when it changes. The icon appears, changes color and disappears at once, with no fade.
- The icon is a `W_IRR_BaseIcon_C` created through `WidgetBlueprintLibrary`, with `IconTexture` and the other icon properties copied from the nameplate template's `W_IRR_BaseIcon`. Its size is the module's own, larger than the nameplate's. The icon applies its properties in `PreConstruct`, so each show sets `IconColor` for the state and runs `PreConstruct` again.
- It sits in the on-screen HUD's `Content` overlay, centered at the bottom. Each time it shows, its bottom padding is set to the top edge of `W_StaminaAndHealthBars` plus a small gap, so it rides just above the effects bar as that grows and shrinks. It is collapsed while voice is off and hit test invisible while on, so it never takes a click.
- The on-screen HUD comes from `player.hud()`. The icon is found as the `W_IRR_BaseIcon_C` among that overlay's children, and created there on the first show. Every state change first collapses the icon last shown, found by its path, whether or not its HUD is still on screen. A shown state then shows the icon on the HUD on screen and keeps its path. So a HUD that a menu hid during a change never brings back an icon in a stale state. After a level load the path resolves only while the old HUD awaits garbage collection, and otherwise hiding does nothing.
- `reset()` runs on level load, so a voice state that is live across a load shows the icon on the new HUD on the next tick.
- The HUD lookup runs only when the voice state changes, never every frame. A missing template or HUD on show leaves no icon visible until the next change. An invalid color logs one error and falls back to the vanilla color. The module logs nothing else.

### core/player.lua

`hud()` returns the `W_InGame_C` on screen, or nil. It keeps the HUD's path between calls, like `input_subsystem()`, and reuses it while that HUD is valid and `IsVisible`. Otherwise it searches the `W_InGame_C` objects for the one that `IsVisible` and keeps its path. An earlier level's HUD outlives its level off screen with its Slate widgets gone, so `IsVisible` is false for it and a level load needs no reset.

### actions/fire_mode.lua

The card a fire mode hold shows is `W_WeaponUI.W_ShowFireMode` of `player.hud()`. The card placement, which moves every built card beside its own HUD's magazine card, is unchanged.

### config.lua

`voice_indicator = true`, with a comment saying it pops up the speaker icon above the health bar while the mic sends. `voice_indicator_connected_color = "#33FF33"`, a bright green, with a comment that `"#RRGGBB"` is the icon color while voice chat is connected, the vanilla color showing while it isn't, and `nil` keeps the vanilla color in both.

### main.lua

Requires `hud.voice_indicator` at load, as it does the other modules it ticks. When `config.voice_indicator` is on, installs it and calls its `tick()` from the tick loop. Calls its `reset()` on level load. The tick loop starts when there are active binds or the indicator is on.

### README.md, CHANGELOG.md, mod.txt

The README's HUD section lists **Voice indicator** with a line on when the icon shows. The changelog's `# Unreleased` gets an entry for it. The minor version goes up by one.

### Result

In raid or hideout, holding push-to-talk, or speaking in voice activation mode, pops up the game's speaker icon at the bottom center, just above the health and effects HUD. With voice chat connected the icon is green. Without it, as in solo where voice chat never connects, it is in the vanilla color. Releasing the key, or falling silent, hides it at once. The icon hides with the HUD in inventory, map and menus.

## Tradeoffs

- A mod widget over the magazine card's own show and fade: it stays up exactly as long as voice is live. The cost is that it doesn't fade like the card.
- Measuring the health HUD's height at each show over a fixed offset: the icon stays just above the effects bar whatever it lists. The cost is that an effect added while the icon is up doesn't move it until the next show.
- Polling every frame over a hook on `SetPushToTalkHeld`: it catches voice activation and connection changes too and needs no hook on a native function. The cost is two native calls per frame.
