-- config.lua: user editable. Hot reloads with Ctrl+R in the UE4SS console.
-- A true/false flag with no value list turns on the feature it describes. Set false for vanilla.

return {
	-- Log verbosity: "error" | "warn" | "info" | "debug"
	log_level = "info",

	-- Runs the mod. Set false to load it inert, e.g. to bisect a crash after a game patch
	enabled = true,

	-- Longest press that counts as a tap, milliseconds. A longer press is a hold
	tap_ms = 250,

	-- Longest gap after a tap for a second press to count as a double tap, milliseconds
	-- On a key that also takes a double tap, a single tap waits out this window, so a higher value delays the tap's action
	double_tap_ms = 200,

	-- Point aim, vanilla and Point Aim (Hold), turns on the tactical devices armed in the Point Aim Device Menu that suit your vision: visible laser or white light without NVG, IR laser and IR light under NVG
	point_aim_devices = true,

	-- Scroll forward unfolds a hybrid sight's magnifier, scroll back folds it
	magnifier_zoom = true,

	-- The weapon returns to low ready as soon as aiming, sprinting, firing or any other action ends. Needs auto low ready on in the gameplay settings
	low_ready_default = true,

	-- Sprint while crouched and moving stands up into a full sprint: double tap Run with toggle run off, hold Run with toggle run on
	sprint_cancels_crouch = true,

	-- Quest objective markers get a colored ring and show from farther away: bomb and bug placement spots, mission phones, quest items, mission boxes and delivery boxes
	-- Every interaction marker shows through walls within its range, and F reaches it through them
	objective_marker = true,
	-- Objective ring color
	-- "#RRGGBB": the color
	-- nil: pale grey
	objective_marker_color = "#33B5FF",
	-- Meters at which an objective marker first shows
	-- nil: vanilla distance
	objective_marker_range = 10,

	-- Inventory tiles show uses as whole numbers and condition as a percentage. Single use items show no count until used
	whole_uses = true,

	-- Source of medical items for Combat Heal and Adrenaline
	-- true: pockets and rig only
	-- false: whole player inventory
	restrict_medical_source = false,

	-- Refill Magazine: milliseconds to load one round
	mag_refill_round_ms = 350,
	-- Refill Magazine: source of loose ammo
	-- true: pockets and rig only
	-- false: whole player inventory
	restrict_ammo_source = true,
	-- Refill Magazine: how ammo types go in when the magazine's caliber has several available
	-- "best": the highest penetration first
	-- "worst": the lowest first
	-- "mix_even": mixed in equal shares
	-- "mix_ratio": mixed in proportion to the loose rounds of each type
	---@type "best"|"worst"|"mix_even"|"mix_ratio"
	mag_refill_ammo = "mix_even",

	-- A reload with a full rig puts the old magazine where the new one was instead of dropping it, when it fits there
	reload_swap = true,

	-- Shift+Click sells an item in the hideout
	quick_sell = true,
	-- Sell leaves the item context menu, where it sits next to Repair. With quick_sell on, Shift+Click still sells
	hide_sell_menu = false,

	-- An emptied quick slot rebinds to another item of the same type, partly used first. A single use item's slot shows how many the inventory holds. Click a quick slot in the inventory to clear it
	quick_slot_refill = true,

	-- In-game clocks show 24 hour time, deploy screen included
	clock_24h = true,

	-- Painkiller temporary health color on the HUD health bar. The bar's overlay lightens it a little
	-- "#RRGGBB": the color
	-- nil: vanilla color
	temp_health_color = "#ffaa55",

	-- The speaker icon pops up above the health bar while the mic sends
	voice_indicator = true,
	-- Speaker icon color while voice chat is connected. While it is not, as in solo, the icon keeps the vanilla color
	-- "#RRGGBB": the color
	-- nil: vanilla color
	voice_indicator_connected_color = "#33FF33",

	-- The handler's radio click plays when push-to-talk starts and stops sending, whether or not voice chat is connected
	ptt_static = true,

	-- Volume of the sounds your body makes: footsteps, breathing, hit reacts and other sounds that play on your character
	-- Lowers your own footsteps apart from enemy footsteps, which the game's Footsteps slider scales alike. Enemies hear you as before
	-- 0 to 100: percent of the game's volume
	-- nil: vanilla volume
	player_body_volume = 60,

	-- Holding the Hold Breath key holds breath until release. A tap still toggles
	hold_breath = true,

	-- The fire mode card shows in the magazine check card's place instead of the lower right
	fire_mode_card = true,

	-- Right click on a keybind in the controls menu clears it to None instead of binding the right mouse button
	keybind_fixes = true,
}
