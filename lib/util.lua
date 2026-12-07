-- util.lua : small helpers.
local log = require("lib.log")
local M = {}

-- UE4SS's Types.lua declares no class for a struct read from a property. Such a value is valid only while the struct it was read from lives (see guid.copy).
---@alias StructValue table

--- pcall wrapper that logs and swallows. Returns ok, result.
function M.safe(context, fn, ...)
	local ok, res = pcall(fn, ...)
	if not ok then
		log.error("%s failed: %s", context, tostring(res))
		return false, nil
	end
	return true, res
end

--- The mod's config table, with config_local.lua's keys applied.
--- require("config") returns this same table, so every module sees the merged values once this has run.
--- A key set to nil in config_local.lua doesn't exist in its table and can't clear a default. Set it to false instead.
function M.load_config()
	local config = require("config")
	-- Checked first so a missing file is skipped while a syntax error in a present one still raises.
	if not package.searchpath("config_local", package.path) then return config end
	for k, v in pairs(require("config_local")) do config[k] = v end
	return config
end

--- UObject validity: UE4SS returns an invalid-object stub rather than nil.
function M.valid(obj)
	return obj ~= nil and obj.IsValid ~= nil and obj:IsValid()
end

--- Object path for StaticFindObject: the full name without its class prefix.
function M.path(obj)
	return obj:GetFullName():match("^%S+ (.+)$")
end

--- The component of actor whose class is at class_path, or nil when actor is invalid, the class isn't loaded or actor has none.
function M.component(actor, class_path)
	local class = StaticFindObject(class_path)
	if not (M.valid(actor) and M.valid(class)) then return nil end
	local comp = actor:GetComponentByClass(class)
	return M.valid(comp) and comp or nil
end

--- The short name of obj's class, the form FindAllOf and FindFirstOf take.
function M.class_name(obj)
	return obj:GetClass():GetFName():ToString()
end

local function srgb_to_linear(byte)
	local c = byte / 255
	if c <= 0.04045 then return c / 12.92 end
	return ((c + 0.055) / 1.055) ^ 2.4
end

--- A "#RRGGBB" color, the leading # optional, as a linear color { R, G, B }, the form a widget or material tint takes. Nil when hex isn't one.
function M.parse_color(hex)
	local r, g, b = tostring(hex):match("^#?(%x%x)(%x%x)(%x%x)$")
	if not r then return nil end
	return { R = srgb_to_linear(tonumber(r, 16)), G = srgb_to_linear(tonumber(g, 16)), B = srgb_to_linear(tonumber(b, 16)) }
end

--- The first valid object of tarray for which pred(obj) is true, or nil.
function M.find(tarray, pred)
	local found = nil
	tarray:ForEach(function(_, elem)
		local obj = elem:get()
		if M.valid(obj) and pred(obj) then
			found = obj
			return true
		end
	end)
	return found
end

return M
