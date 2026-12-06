-- config.lua: user editable. Hot reloads with Ctrl+R in the UE4SS console.

return {
	-- "error" | "warn" | "info" | "debug"
	log_level = "info",

	-- Set false to load the mod inert, e.g. to bisect a crash after a game patch.
	enabled = true,

	-- Longest press that counts as a tap, milliseconds. A longer press is a hold.
	tap_ms = 250,

	-- Longest gap after a tap for a second press to count as a double tap, milliseconds.
	-- On a key that also takes a double tap, a single tap waits out this window, so a higher value delays the tap's action.
	double_tap_ms = 200,

	-- Point aim turns on the weapon's tactical device and turns it off when it ends: IR light and laser under NVG, visible laser otherwise.
	-- Applies to vanilla point aim and Point Aim (Hold). Set false to leave the devices alone.
	point_aim_devices = true,

	-- The zoom input unfolds a hybrid sight's magnifier on scroll forward and folds it on scroll back.
	-- Set false for vanilla zoom.
	magnifier_zoom = true,

	-- The weapon returns to low ready as soon as aiming, sprinting, firing or any other action ends.
	-- Needs auto low ready on in the gameplay settings. Set false for the game's own auto low ready.
	low_ready_default = true,

	-- Crouched and moving, sprint stands up into a full sprint: double tap Run with toggle run off, hold Run with toggle run on.
	-- Other Run input keeps the crouch walk. Set false to stay crouched.
	sprint_cancels_crouch = true,

	-- Quest objective markers get a colored ring and show from farther away: bomb and bug placement spots, mission phones, quest items, mission boxes and delivery boxes.
	-- Every interaction marker shows through walls within its range, and F reaches it through them.
	-- Set false for vanilla markers.
	objective_marker = true,
	-- Objective ring color, "#RRGGBB". Set to nil to keep vanilla ring.
	objective_marker_color = "#33B5FF",
	-- Meters at which an objective marker first shows. Set to nil to keep vanilla distance.
	objective_marker_range = 10,

	-- Inventory tiles show uses as whole numbers and condition as a percentage.
	-- Single use items show no count until used. USB hacking devices show uses as a percentage. Equipment slots keep the vanilla bar.
	-- Set false for vanilla decimals.
	whole_uses = true,

	-- Source of medical items for Smart Heal and Adrenaline
	-- true: pockets and rig only
	-- false: whole player inventory
	restrict_medical_source = false,

	-- Refill Magazine: milliseconds to load one round.
	mag_refill_round_ms = 350,
	-- Refill Magazine: which ammo type goes in first when the magazine's caliber has several in the inventory.
	-- "best": the highest penetration first. "worst": the lowest first.
	mag_refill_ammo = "best",

	-- Shift+Click sells an item in the hideout.
	quick_sell = true,

	-- A quick slot whose item is gone rebinds to another item of the same type, partly used first.
	-- Clicking a quick slot in the inventory clears it. A single use item's slot shows how many the inventory holds.
	-- Set false for vanilla, where the slot empties after one use.
	quick_slot_refill = true,

	-- Every in-game clock shows 24 hour time, deploy screen included.
	clock_24h = true,

	-- Painkiller temporary health color on the HUD health bar, "#RRGGBB". The bar's overlay lightens it a little.
	-- Set to nil to keep vanilla color.
	temp_health_color = "#ffaa55",

	-- Volume of the sounds your body makes, percent of the game's volume from 0 to 100: your footsteps, breathing, hit reacts and other sounds that play on your character.
	-- Use it to lower your own footsteps apart from enemy footsteps, which the game's Footsteps slider scales alike. Enemies hear you as before.
	-- Set to nil to keep vanilla volume.
	player_body_volume = nil,

	-- Holding the vanilla Hold Breath key holds breath until release. A tap still toggles.
	-- Set false for toggle only.
	hold_breath = true,

	-- The fire mode card shows in the magazine check card's place. Set false to keep it in the lower right.
	fire_mode_card = true,

	-- Fixes a vanilla controls menu bug: right click on a keybind clears it to None instead of binding the right mouse button.
	-- Set false to keep the vanilla bug.
	keybind_fixes = true,
}
