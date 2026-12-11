# Likho's Breach

Shoot locked doors open with a shotgun slug.

- A 12x70 slug hit on a door lock has a configurable chance to unlock it. Buckshot and other rounds do nothing.
- Aim at the lock prompt. Hits elsewhere on the door do nothing.
- The shot-out door swings ajar, the same way the peek action opens it.
- Works on doors that take a general key, a specific room key or a keycard. Safe doors (L and C keys) can't be shot open.

## Coop

The hit is determined on the host, so only the host needs the mod. It works for every connected player. A client's copy does nothing.

## Configuration

Settings are in `PROJECT QUARANTINE\Test_C\Binaries\Win64\ue4ss\Mods\likhos-breach\Scripts\config.lua`:

- `unlock_chance`: chance that a slug on the lock unlocks the door, from 0 to 1.
- `lock_radius`: how close to the lock a slug has to hit, in centimeters.
