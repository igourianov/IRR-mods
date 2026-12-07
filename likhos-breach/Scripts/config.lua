-- config.lua: user editable. Hot reloads with Ctrl+R in the UE4SS console.

return {
	-- Log verbosity: "error" | "warn" | "info" | "debug"
	log_level = "info",

	-- Runs the mod. Set false to load it inert, e.g. to bisect a crash after a game patch
	enabled = true,

	-- Chance that a slug hitting the lock unlocks the door, from 0 (never) to 1 (always)
	unlock_chance = 0.65,

	-- How close to the lock a slug has to hit to count, centimeters
	lock_radius = 10,
}
