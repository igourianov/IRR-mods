# Keybind row fixes

## Intent

Fix two vanilla bugs on the controls page's keybinding rows, which affect vanilla and Point and Shoot rows alike:

- Right click on a row binds Right Mouse Button to it at once. The player wants right click to clear the row to None.
- Cancel on the "Keybinding Conflict" dialog leaves the row showing the rejected key, so the key looks assigned. The player wants Cancel to visibly keep the row's old key.

## Constraints and assumptions

### UE4SS hooks

- `RegisterHook` on a Blueprint function, any path not starting with `/Script/`, runs its first callback after the function body and ignores the second (`ue4ss/Docs/lua-api/global-functions/registerhook.md`). A Blueprint function's params cannot be changed before its body runs, and a Blueprint hook gets one callback, after the body.
- A native function (`/Script/` path) gets a callback before its body. Writing its params there takes effect, as `hud/clock.lua` does.

### Recon

From `UE4SS_ObjectDump.txt` and the Kismet bytecode of `WB_KeyBindingButton` (`pakchunk10-Windows.pak`, `Test_C/Content/ThirdParty/UltimateShooterKit/UltimateMenu/UserInterface/MenuElements/WB_KeyBindingButton`, read with UAssetGUI `tojson`).

- `WB_SingleSettingBar_C` rows hold a `WB_KeybindingGenerator_C`, which holds the key button `WB_KeyBindingButton_C` (`/Game/ThirdParty/UltimateShooterKit/UltimateMenu/UserInterface/MenuElements/WB_KeyBindingButton.WB_KeyBindingButton_C`). Point and Shoot's cloned rows use the same class, so one hook covers every row.
- `WB_KeyBindingButton_C` members used here: `KeyBindingButton` (the inner button widget) and `ReceivedKey` (FKey).
- Idle and listening states. Left click on the idle row hits `KeyBindingButton`, whose `OnButtonClicked` event broadcasts `OnClicked` and calls `KeyBindingButton.SetIsEnabled(false)`. A disabled `KeyBindingButton` is the listening state. `ApplyNewKeybind` calls `SetIsEnabled(true)`, back to idle.
- `OnMouseButtonDown(MyGeometry, MouseEvent)` calls `ReceiveInput(PointerEvent_GetEffectingButton(MouseEvent))` with no state check. While listening, the disabled button lets every mouse button through, which is how mouse buttons get bound. While idle, the enabled button consumes left click only, so right click reaches `ReceiveInput` and is taken as the new key. This is the right click bug.
- `ReceiveInput(PressedKey)` stores `ReceivedKey = PressedKey`, then calls the native `/Script/IRRCoreUI.IRRSettingKeyBindingLibrary:FindKeyBindingConflicts(WorldContextObject, Key, MappingName, SlotIndex, IgnoredMappingNames, OutConflicts)` with itself as `WorldContextObject` and `ReceivedKey` as `Key`. Nothing between the two touches the button state. With no conflict it then calls `ApplyNewKeybind(self.ReceivedKey)`, reading the member again. With a conflict it opens a `W_IRR_RequestBoxText_C` request box with buttons `[Cancel, Continue]` and `OnKeybindConflictCallback(Index)` as its callback. Nothing is mapped until the callback.
- `OnKeybindConflictCallback(Index)`: `Index == 1` (Continue) calls `ApplyNewKeybind(ReceivedKey)`. Any other index calls `FindInputActionKey(false)` for the row's current key and `ApplyNewKeybind` with it.
- `ApplyNewKeybind(InArgs_NewKey)` calls `EnhancedInputUserSettings.MapPlayerKey` with `InArgs_NewKey` on slot 0 and `SaveSettings`, then sets the button text from `Key_GetDisplayName(self.ReceivedKey)`, not from `InArgs_NewKey`. On Cancel the old key is mapped back but the text shows the rejected key. This is the Cancel bug.
- `Reset_Keybinding_Name` re-reads the row's key through `FindInputActionKey` and sets the button text from it.

### Confirmed in game

- A call to `FindKeyBindingConflicts` whose `WorldContextObject` is a key button is that button's key input from `ReceiveInput`.
- `FindKeyBindingConflicts` reports no conflict for the None key, so a clear goes straight to `ApplyNewKeybind` without a dialog, even when other rows are already None.
- An FKey caches its key details in a member reflection does not see, so the None key written into `ReceivedKey` is a whole None key, and the row shows "None".
- `MapPlayerKey` with the None key saves the mapping as None. The row stays None after the controls page is reopened.
- `OnKeybindConflictCallback`'s `Index` reads correctly in the hook after its body: 0 for Cancel, 1 for Continue.
- Vanilla's Cancel path restores the mapping. Only the text was wrong.

### Ruled out

- Continue clearing the conflicting rows to None. Continue keeps vanilla's duplicate binding.
- Gamepad rows and gamepad input.
- Patching the Blueprint asset in a pak. A Lua hook in Point and Shoot needs no pak and survives an asset change that keeps the function names.
- Undoing an RMB bind after `ReceiveInput` has run. By then the RMB is saved or the conflict dialog is open.

## Scope

Owned:

- `likhos-point-and-shoot/Scripts/keybinds/key_button.lua`.
- `likhos-point-and-shoot/Scripts/main.lua`, the install call under its config flag.
- `likhos-point-and-shoot/Scripts/config.lua`, the `keybind_fixes` flag.
- `likhos-point-and-shoot/README.md` and `CHANGELOG.md` (`# Unreleased`), the feature's user facing description, framed as fixes of vanilla bugs.

Context only: `keybinds/menu.lua` (clones the rows, unchanged), `lib/hook.lua` (hook groups and deferred install, reused as is).

## Solution

### keybinds/key_button.lua

Owns the fixes to the vanilla key button `WB_KeyBindingButton_C`. Holds no UObject between calls. Uses one `lib.hook` group. `M.install()` installs both hooks, the Blueprint one deferred until its class loads, the way `keybinds/menu.lua` installs its own.

- **Right click clears.** A hook before the native `FindKeyBindingConflicts`. When its `WorldContextObject` is a key button whose `KeyBindingButton` is enabled (idle) and its `Key` is Right Mouse Button, the call comes from a right click on an idle row. The hook replaces the `Key` param and the button's `ReceivedKey` with the None key. Vanilla's `ReceiveInput` then finds no conflict and calls `ApplyNewKeybind` with None, which maps None, saves, and labels the row "None". Right click on a listening row still binds Right Mouse Button, so Aim and other RMB binds stay assignable.
- **Cancel shows the kept key.** A hook after `OnKeybindConflictCallback`. When its index is not Continue's, it calls the row's `Reset_Keybinding_Name`, so the text shows the key that is actually mapped.

### main.lua and config.lua

`config.keybind_fixes`, default `true`, commented as a fix of the vanilla controls menu bugs. Set false to keep them. `main.lua` installs `keybinds.key_button` when it is set.

### Result the player sees

- Right click on any controls row sets it to None and saves. No conflict dialog appears. The game no longer reacts to the old key for that action.
- Left click, then right click still binds Right Mouse Button.
- Entering a key used elsewhere, then Cancel: the row shows its previous key, and the previous key still drives the action.
- Continue behaves as vanilla: both rows hold the key.

## Tradeoffs

- Intercepting at the native conflict check over intercepting the click. The click and `ReceiveInput` are Blueprint functions, which UE4SS hooks only after their body. The conflict check is the first native call after the key is stored and before anything is mapped or shown. The cost is depending on vanilla's call order inside `ReceiveInput`: a patch that moves the conflict check after the mapping breaks the fix.
- Reusing vanilla's `ApplyNewKeybind` for the clear over mapping None ourselves. Vanilla maps, saves, re-enables and labels the row. The cost is that the clear goes through the conflict check with the None key, which has to report no conflict.
- The fix lives in Point and Shoot behind a flag rather than a separate mod. Players of the mod get it by default. It is not available without Point and Shoot.
