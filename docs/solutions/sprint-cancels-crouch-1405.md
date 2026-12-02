# Sprint cancels crouch on 1.4.0.5

## Intent

Game 1.4.0.5 (Steam build 27091646) reworked running and sprinting, and Point and Shoot's Sprint cancels crouch feature stopped working. While crouched, the gesture that sprints when standing now gives only the faster crouch walk. The user wants that gesture to stand the player up into a full sprint again, in both run modes.

## Constraints and assumptions

### Decided behavior

- The gesture that stands the player up is the one that starts a sprint when standing in the current run mode:
	- Toggle run off: a double tap of Run.
	- Toggle run on: a hold of Run.
- Every other Run input while crouched keeps its vanilla behavior, the crouch walk: a hold with toggle run off, and with toggle run on a tap, a second tap and a double tap.
- The crouch ends only when a sprint can really start. A gesture made with too little stamina or while standing still leaves the player crouched.
- Releasing Run ends the sprint as in vanilla.
- A cancelled crouch stays cancelled. With hold to crouch, a Crouch key still held when the sprint ends does not crouch the player again. Only a new Crouch press does.

### Game facts

From the UE4SS object dump, the cooked ability assets and in-game tag logs of game 1.4.0.5, Steam build 27091646:

- `IA_Sprint` no longer exists. `IA_Run` carries only `InputTriggerPressed` and `InputTriggerReleased`, so the game has no input trigger left that defines a double tap.
- `SGA_Run_C` derives from `/Script/Test_C.SimpleGameplayAbility_Run`, which derives from `SimpleGameplayAbility_Toggleable`. Its class defaults: `RunWantsTag` is `Character.Abilities.Active.Running.Wants To Run`, `TacSprintWantsTag` is `Character.Abilities.Active.Sprinting.Wants To Sprint`, `RunReleaseGraceTime` is 0.12 s (native default 0.18 s), `HoldForTacSprintTime` is 0.25 s (native default) and `MinStamina` is 10.
- The vanilla sprint of both run modes adds `Wants To Sprint` to the active `SGA_Run_C`. `Running.Is Running` then becomes `Sprinting.Is Sprinting`. Standing still, `Wants To Sprint` is removed in the same frame it is added.
- `SGA_Sprint_C` now derives from `SGA_Run_C`, with `MaxDuration` 0.2 s and `Wants To Sprint` as its trigger tag. A vanilla sprint never activates it.
- Toggle run off and crouched: Run ends on release, and a second press about 0.13 s later starts a new Run. `Wants To Sprint` is never added.
- Toggle run on and standing: a tap starts a Run that stays active. A press of an active Run ends it on a short release, and a held press keeps it running. A hold, from rest or of an active Run, adds `Wants To Sprint` about 0.25 s after the press, and the release ends the sprint and the Run.
- Toggle run on and crouched: a tap starts a Run that stays active until the next short press. A hold keeps Run active while held and ends it on release. No crouched input adds `Wants To Sprint`, so no tag shows that a hold has happened.
- `Running.Is Running` is present only while the character really runs, standing or in a crouch walk. Held Run while standing still or with too little stamina lacks it.
- With Run held in either mode, finishing the active `SGA_Crouch_C` instance stands the player up, and adding `Wants To Sprint` through the containers in `SGA_Sprint_C`'s class defaults then starts a real sprint. Releasing Run ends the sprint and the Run as in vanilla.
- The run mode setting is the `Toggles` map in the player's `FirstPersonCoreComponent:ControllerSettings` (struct `IRRGameplaySettings`), keyed by gameplay tag. Its entry for `Running.Wants To Run`, the Run ability's `RunWantsTag`, is true with toggle run on and false with it off. `FirstPersonCoreFunctionLibrary:GetFirstPersonCoreComponent` returns the component for the pawn.
- Two other readings of the run mode are wrong: `QUA_ControllerSettings:ToggleRun` sits on `QUA_Character`, which is not the player's class, and `IsAbilityToggled` on the active `SGA_Run_C` returns true in both modes.
- `GameplayTagsComponent:OwnedGameplayTags` holds the character's current tags. `IRRBaseCharacter:GetGameplayTagsComponent` and `GetAbilityComponent` return the components.
- `SGA_Crouch_C`'s graph references `Sprinting.Is Sprinting` and `Wants To Sprint` through `GameplayTagsComponent:UpdateGameplayTags`, and ends the crouch through `UnCrouch`.
- `AdvancedMovementComponent:SetSprinting` and `SetTacSprinting` are not called through script, so hooks on them never fire.
- The player's key mapping for Run is the Enhanced Input row `IA_Run`. `keybinds/map.lua`'s key lookup returns its keys, as it does for `IA_HoldBreath`.

### Unverified assumptions

1. Under a low ceiling, finishing the crouch keeps the player crouched until there is room.
2. With hold to crouch, releasing a Crouch key still held through the sprint does not start a new crouch.

### Ruled out

- A pak edit of the Run, Sprint or Crouch abilities. The feature belongs in Point and Shoot, which is a Lua mod with no pak, and not in Rearmed.
- Detecting the gesture from Run's tags alone. With toggle run on, a tap and a hold leave the same tags, so only the key state tells a hold apart.
- Hooking `FirstPersonAutoLowReady:OnAbilityStarted`. That component belongs to the auto low ready feature, which the player can turn off in the gameplay settings.
- Requiring the first tap of a double tap to have started crouched. A Run tapped just before crouching counts as the first tap. The user accepts this for simplicity.

## Scope

Owned:

- `likhos-point-and-shoot/Scripts/pose/sprint_stand.lua`.
- The `IA_Run` entry in `keymap.BINDS` in `likhos-point-and-shoot/Scripts/keybinds/map.lua`.
- The feature's install line in `likhos-point-and-shoot/Scripts/main.lua`.
- The feature's switch in `likhos-point-and-shoot/Scripts/config.lua`.
- The feature's entries in the mod's `README.md` and `CHANGELOG.md`.

Context only:

- `core/input.lua`, `core/triggers.lua`, `core/registry.lua`, `core/player.lua` and the rest of `keybinds/map.lua`, used as they are.
- `actions/point_aim.lua` and `actions/hold_breath.lua`, whose patterns the module follows.
- The game's crouch, run and sprint abilities, which are not modified.

## Solution

`pose/sprint_stand.lua` owns the rule that the run mode's sprint gesture, made while crouched, ends the crouch and starts a sprint. It holds no UObject between calls and hooks no game function. Its only state is what the trigger code keeps for its bind.

`IA_Run` is a vanilla entry in `keymap.BINDS`, like `IA_HoldBreath`: the bind takes its keys from the game's own row, so it follows any rebinding, and it gets no controls menu row and nothing in `IMC_LikhosKeybinds`. The module defines its action through `core/registry.lua`, as `actions/hold_breath.lua` does, and `main.lua` polls the bind only while that action is defined. The mod's `tap_ms` and `double_tap_ms` settings time its hold and double tap, as for every other bind.

The flow:

1. The player presses Run. The game handles the press as in vanilla. The trigger code reports a `double_tap` on a second press inside the double tap window, or a `hold` once the key stays down past the tap window.
2. The module reads the run mode from the `Toggles` entry for `Running.Wants To Run` in the player's first person core component settings, the way `actions/point_aim.lua` reads the aim mode. A `double_tap` with toggle run off, or a `hold` with toggle run on, is the sprint gesture. Any other phase does nothing.
3. A frame later, the module reads the character's current tags. It acts only when `Crouching`, `Running.Wants To Run` and `Running.Is Running` are all present, which covers standing, a Run the game refused, standing still and too little stamina.
4. It finishes the active `SGA_Crouch_C` instance found in the pawn's `GameplayAbilityComponent`, and adds `Wants To Sprint` through the pawn's `GameplayTagsComponent` using the containers in `SGA_Sprint_C`'s class defaults.
5. The game stands the player up and moves them at sprint speed. Releasing Run ends the sprint as in vanilla.

`config.sprint_cancels_crouch` defaults to true. False leaves the module uninstalled, so its action is undefined and its bind unpolled, and the game behaves as in vanilla. Its config comment and the README's Movement and stance bullet describe the gesture per run mode.

The player sees: crouched and moving, the run mode's sprint gesture stands them up into a full sprint. With toggle run off they stand on the second press of the double tap. With toggle run on they stand once the hold registers, as late as a standing hold starts its sprint. Any other Run input while crouched stays a crouch walk. A gesture that cannot start a sprint changes nothing.

## Tradeoffs

- Reading the Run key over reading Run's tags. It is the only way to tell a hold from a tap with toggle run on, and one detection path serves both modes. The cost is polling a game key mapping every frame, and the gesture timing follows the mod's `tap_ms` and `double_tap_ms` rather than the game's own `HoldForTacSprintTime` and release grace. Both defaults, 250 ms and 200 ms, sit close to the game's.
- Reusing the mod's trigger code over a private key poll. The hold and double tap rules are the ones every other bind follows. The cost is that the trigger code reports no hold for a press that was a double tap, so with toggle run on, a tap followed by a hold inside the double tap window does not stand the player up.
- Adding the game's own `Wants To Sprint` tag over calling `AdvancedMovementComponent:SetTacSprinting`. It leaves the sprint's state and end to the game's Run ability. The cost is a dependency on the tag name, which fails safe to a crouch walk after a game patch that renames it.
- Reusing the game's crouch end over forcing the stand through the movement component. It keeps the ability state consistent. Under a low ceiling the player stands only once there is room.
