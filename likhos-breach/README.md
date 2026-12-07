# Likho's Breach

Shoot locked doors open with a shotgun slug.

- A 12x70 slug that hits the lock of a door locked with a key has a 50% chance to unlock it.
- The door then swings ajar, the same way the peek action opens it.
- Aim at the lock prompt. Hits elsewhere on the door do nothing.
- Works on doors that take a general key or a room key. Safe keys (L and C) can't be shot open.
- Buckshot and other rounds do nothing.

## Configuration

Settings are in `PROJECT QUARANTINE\Test_C\Binaries\Win64\ue4ss\Mods\likhos-breach\Scripts\config.lua`:

- `unlock_chance`: chance that a slug on the lock unlocks the door, from 0 to 1. Default 0.5.
- `lock_radius`: how close to the lock a slug has to hit, in centimeters. Default 20.
