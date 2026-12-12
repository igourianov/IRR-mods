-- audio/ptt_static.lua : the handler's radio click plays when push-to-talk starts transmitting and again when it stops.
-- Design: docs/solutions/ptt-static.md
--
-- Every game name here comes from docs/modding-findings.md (Audio).
-- Holds no UObject between calls: the emitter is kept by path.

local util   = require("lib.util")
local player = require("core.player")

local M = {}

-- The handler's click in, played at both ends: her click out, VO_Sfx_Radio_Stop, is too long and harsh.
local CLICK = "/Game/WwiseAudio/Events/Default_Work_Unit/VO/VO_Sfx/VO_Sfx_Radio_Start.VO_Sfx_Radio_Start"
local STATICS = "/Script/AkAudio.Default__AkGameplayStatics"
-- Names the module's own AkComponent on the pawn, apart from the pawn's AdvancedAk_Player, so player_body_volume doesn't scale the clicks.
local ATTACH_POINT = "LikhosPttStatic"
-- A transmission shorter than this ends with no click out.
local MIN_CLICK_OUT_MS = 500

-- The mic's transmitting state last seen. Plain value.
local transmitting = false
-- os.clock() of the click in of the transmission under way, nil when it played none.
local started_at = nil
-- Path of the AkComponent the clicks play on, reused while it sits on the current pawn.
local emitter_path = nil

---@return UObject?
local function emitter(pawn)
	local found = emitter_path and StaticFindObject(emitter_path)
	local owner = util.valid(found) and found:GetOwner() or nil
	if util.valid(owner) and owner:GetFullName() == pawn:GetFullName() then return found end
	local root = pawn.RootComponent
	if not util.valid(root) then return nil end
	found = StaticFindObject(STATICS):GetOrCreateAkComponent(root, {}, FName(ATTACH_POINT))
	emitter_path = util.valid(found) and util.path(found) or nil
	return emitter_path and found or nil
end

-- The event's random container plays the same variant on every post in game, on one game object or a fresh one per post, although its bank sets random with no repeat.
local function play()
	local event = StaticFindObject(CLICK)
	if not util.valid(event) then
		LoadAsset(CLICK)
		event = StaticFindObject(CLICK)
	end
	local pawn = player.pawn()
	local target = pawn and emitter(pawn)
	if not (util.valid(event) and target) then return end
	-- Takes no callback: nil leaves the delegate unbound.
	target:PostAkEvent(event, 0, nil)
end

function M.tick()
	local voice = player.voice_chat()
	if not voice then return end
	local now = voice:IsTransmitting()
	if now == transmitting then return end
	transmitting = now
	if now then
		-- With open mic or voice activity IsTransmitting flips with speech, so the flag follows it silently.
		if not voice:IsPushToTalkEnabled() then return end
		play()
		started_at = os.clock()
		return
	end
	if started_at and (os.clock() - started_at) * 1000 >= MIN_CLICK_OUT_MS then play() end
	started_at = nil
end

return M
