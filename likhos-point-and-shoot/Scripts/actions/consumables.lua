-- actions/consumables.lua : the Combat Heal and Adrenaline/Food keys.
-- A Combat Heal tap takes the fastest painkiller carried, a hold treats a condition or starts an IV (docs/solutions/medical-rework.md).
-- An Adrenaline/Food tap shares Combat Heal's item search with a single stamina step (docs/solutions/adrenaline-bind.md). Its hold uses a usable food or drink, ranked by how close its heal comes to the missing health (docs/solutions/eat-food-bind.md).
--
-- Combat Heal tap: one painkiller step, whatever the health or an active dose. A new dose refreshes the temporary health pool, so wasting one is the player's choice.
-- Hold steps in order: heavy bleed, bleed, fracture, IV.
-- Fracture goes before the IV: health stays missing while an IV heals, so a later fracture step would wait out every IV carried.
-- An item treats a step through a use context whose actions carry the step's stat tag, so the tag decides, not the item's name.
-- Every medical game name here comes from docs/solutions/combat-heal.md (Recon), except the heal amount path in effect_amount, from the CXXHeaderDump of 2026-11-11. The food ones come from docs/solutions/eat-food-bind.md (Recon).
-- Only reads game state to pick the item. The one call that changes anything is the item's own use.
-- Holds no UObject between calls.

local log       = require("lib.log")
local util      = require("lib.util")
local config    = require("config")
local player    = require("core.player")
local inventory = require("inventory.inventory")
local registry  = require("core.registry")

local M = {}

local MEDICAL       = { "Inventory.Items.Medical." }
local USE_TIME_TAG  = "Inventory.Stats.Usage Time"
-- ItemIdentifier tag prefixes of food and drink, outside MEDICAL.
local PROVISIONS    = { "Inventory.Items.Provisions.Food.", "Inventory.Items.Provisions.Drinks." }
local FOOD_CONTEXT  = "U_UseInventoryItem_C"
-- ItemStats config class of a provision's heal over time (docs/modding-findings.md).
local FOOD_HEAL     = "U_HealOverTime_C"

--- Action stat tag -> the treatment it gives. Heals over time (IVs) serve a hold only.
local TREATMENTS = {
	["Inventory.Stats.Pain Debuff"]      = "painkiller",
	["Inventory.Stats.Stop Heavy Wound"] = "heavy_bleed",
	["Inventory.Stats.Stop Wound"]       = "bleed",
	["Inventory.Stats.Stop Fracture"]    = "fracture",
	["Inventory.Stats.Heal Over Time"]   = "heal",
	-- Adrenaline/Food tap only (docs/solutions/adrenaline-bind.md). Food carries it too but is never a candidate.
	["Inventory.Stats.Stamina Boost"]    = "stamina",
}

--- The hold's condition steps, in order: the pawn's owned tag that makes the step apply.
local CONDITIONS = {
	{ treatment = "heavy_bleed", tag = "Character.Effects.Heavy Wounded" },
	{ treatment = "bleed",       tag = "Character.Effects.Wounded" },
	{ treatment = "fracture",    tag = "Character.Effects.Fractured" },
}

local function tag_set(container)
	local set = {}
	local tags = container.GameplayTags
	for i = 1, #tags do set[tags[i].TagName:ToString()] = true end
	return set
end

--- Treatment -> { context, tag } for the first context giving it, and the number of distinct treatments.
---@return table<string, { context: UObject, tag: string }> by_treatment
---@return integer count
local function item_treatments(definition)
	local by_treatment, count = {}, 0
	local contexts = definition.ItemContexts
	for i = 1, #contexts do
		local context = contexts[i]
		if util.valid(context) then
			local triggered = context.ToTriggerActions
			for j = 1, #triggered do
				local action = triggered[j]
				if util.valid(action) then
					local tags = action.EffectStatTags.GameplayTags
					for k = 1, #tags do
						local tag = tags[k].TagName:ToString()
						local treatment = TREATMENTS[tag]
						if treatment and not by_treatment[treatment] then
							by_treatment[treatment] = { context = context, tag = tag }
							count = count + 1
						end
					end
				end
			end
		end
	end
	return by_treatment, count
end

--- True when rank a sorts before rank b. Ranks are arrays compared element by element.
local function ranks_before(a, b)
	for i = 1, #a do
		if a[i] ~= b[i] then return a[i] < b[i] end
	end
	return false
end

--- The step's best candidate and its context.
---@return table? candidate
---@return UObject? context
--- step.rank(candidate, entry) gives the waste part of the rank: fastest comes before it, fewest uses left after it.
local function pick(candidates, step, pawn)
	local best, best_context, best_rank = nil, nil, nil
	for _, candidate in ipairs(candidates) do
		local entry = candidate.treatments[step.treatment]
		if entry then
			local r = { candidate.time }
			for _, v in ipairs(step.rank(candidate, entry)) do r[#r + 1] = v end
			r[#r + 1] = candidate.uses
			-- No item widget: the bind has none, unlike the context menu.
			if (not best_rank or ranks_before(r, best_rank)) and entry.context:IsValidContext(pawn, nil, candidate.item) then
				best, best_context, best_rank = candidate, entry.context, r
			end
		end
	end
	return best, best_context
end

--- Single-purpose items first, so a multi-purpose kit is kept for what only it covers.
local function by_treatments(candidate)
	return { candidate.count }
end

--- The Amount of the effect behind the definition's stat under tag.
---@return number?
--- It is what an IV heals and what its description declares. The item's own stat value under the same tag can be higher (Saline IV: 65 against 40).
local function effect_amount(definition, tag)
	local stats = definition.ItemStats
	for i = 1, #stats do
		local stat_config = stats[i].StatItemConfig
		if util.valid(stat_config) and stat_config.StatTag.TagName:ToString() == tag then
			local effect = stat_config.StatEffect
			return util.valid(effect) and effect.Amount or nil
		end
	end
	return nil
end

--- The heal rank for this much missing health.
--- A heal covering all missing health beats one falling short. Least overheal among covering heals, least shortfall among short ones.
local function by_coverage(missing)
	return function(candidate, entry)
		local heal = effect_amount(candidate.item.ItemDefinition, entry.tag) or 0
		if heal >= missing then return { 0, heal - missing } end
		return { 1, missing - heal }
	end
end

--- bind names the bind in log lines.
---@return UObject? pawn
---@return UObject? comp
local function resolve(bind)
	local pawn = player.pawn()
	local comp = pawn and player.inventory()
	if not comp then
		log.debug("%s: no pawn or inventory component", bind)
		return nil
	end
	return pawn, comp
end

--- Every medical item with uses left that gives at least one treatment, from the rig and pockets when config.restrict_medical_source is set.
local function collect(comp)
	local candidates = {}
	-- In grid order: a full tie in pick goes to the first candidate collected.
	for item, uses in inventory.usable(comp, MEDICAL, config.restrict_medical_source and inventory.rig_and_pockets(comp) or nil) do
		local treatments, count = item_treatments(item.ItemDefinition)
		if count > 0 then
			candidates[#candidates + 1] = { item = item, time = inventory.stat(item, USE_TIME_TAG) or math.huge, uses = uses, treatments = treatments, count = count }
		end
	end
	return candidates
end

--- Execute the pick of the first step with a usable candidate.
local function run(bind, steps, candidates, pawn)
	for _, step in ipairs(steps) do
		local best, context = pick(candidates, step, pawn)
		if best then
			log.debug("%s: %s: using %s (%.1f s)", bind, step.treatment, best.item.ItemDefinition:GetFullName(), best.time)
			context:Execute(pawn, nil, best.item)
			return
		end
		log.debug("%s: %s: no usable item carried", bind, step.treatment)
	end
	log.debug("%s: nothing to treat", bind)
end

--- Game thread.
local function use(bind, treatment)
	local pawn, comp = resolve(bind)
	if not pawn then return end
	run(bind, { { treatment = treatment, rank = by_treatments } }, collect(comp), pawn)
end

--- Game thread.
local function hold()
	local pawn, comp = resolve("CombatHealHold")
	if not pawn then return end
	local health_comp = pawn:GetHealthComponent()
	local health = util.valid(health_comp) and health_comp.Health or nil
	local ability = pawn:GetAbilityComponent()
	local tags_comp = util.valid(ability) and ability.GameplayTagsComponent or nil
	if not (util.valid(health) and util.valid(tags_comp)) then
		log.debug("CombatHealHold: no health attribute or tags component")
		return
	end

	local owned = tag_set(tags_comp.OwnedGameplayTags)
	local steps = {}
	for _, condition in ipairs(CONDITIONS) do
		if owned[condition.tag] then steps[#steps + 1] = { treatment = condition.treatment, rank = by_treatments } end
	end
	local missing = health:GetCurrentMaxValue() - health:GetBaseValue()
	if missing > 0 then steps[#steps + 1] = { treatment = "heal", rank = by_coverage(missing) } end
	run("CombatHealHold", steps, collect(comp), pawn)
end

--- The total health a provision restores over time, negative for alcohol, 0 with no heal stat.
local function food_heal(definition)
	local stats = definition.ItemStats
	for i = 1, #stats do
		local stat_config = stats[i].StatItemConfig
		if util.valid(stat_config) and util.class_name(stat_config) == FOOD_HEAL then
			local effect = stat_config.StatEffect
			return util.valid(effect) and effect.Amount or 0
		end
	end
	return 0
end

--- Use a usable food or drink item: the one whose heal comes closest to the missing permanent health. Game thread.
local function eat()
	local pawn, comp = resolve("AdrenalineFoodHold")
	if not pawn then return end

	local health_comp = pawn:GetHealthComponent()
	local health = util.valid(health_comp) and health_comp.Health or nil
	local missing = util.valid(health) and health:GetCurrentMaxValue() - health:GetBaseValue() or 0
	local best, best_context, best_heal, best_key = nil, nil, nil, nil
	-- In grid order: a tie goes to the first item.
	for item in inventory.usable(comp, PROVISIONS) do
		local definition = item.ItemDefinition
		local heal = food_heal(definition)
		local key = math.abs(missing - heal)
		if not best_key or key < best_key then
			local contexts = definition.ItemContexts
			for i = 1, #contexts do
				local context = contexts[i]
				-- No item widget: the bind has none, unlike the context menu.
				if util.valid(context) and util.class_name(context) == FOOD_CONTEXT and context:IsValidContext(pawn, nil, item) then
					best, best_context, best_heal, best_key = item, context, heal, key
					break
				end
			end
		end
	end
	if not best then
		log.debug("AdrenalineFoodHold: no usable food or drink")
		return
	end
	log.debug("AdrenalineFoodHold: using %s (heal %g)", best.ItemDefinition:GetFullName(), best_heal)
	best_context:Execute(pawn, nil, best)
end

--- Define the Combat Heal and Adrenaline/Food actions.
function M.install()
	-- Tap for a painkiller, hold to treat a condition or start an IV. The hold fires as the tap window passes, so its item starts without waiting for release.
	registry.define("LikhosCombatHeal", {
		tap  = function() use("CombatHeal", "painkiller") end,
		hold = hold,
	})

	-- Tap to inject adrenaline, hold to eat or drink. The injector's effect replaces an active one, so a tap during a boost restarts it.
	registry.define("LikhosUseAdrenaline", {
		tap  = function() use("AdrenalineFood", "stamina") end,
		hold = eat,
	})
end

return M
