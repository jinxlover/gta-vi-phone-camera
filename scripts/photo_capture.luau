--!nonstrict
-- Phone Camera 1.3.1 (VISE, scripts\photo_capture.luau). Everything for the phone's camera in one mod. Before 2026-12-26 these were five:
-- Photo Capture, Selfie Faces, Photo Shoot, the phone's camera in a vehicle, and Driving Selfies.
--   1. PHOTOS TO DISCORD   plugins\photo-capture.asi sends them; here are its on/off row and the word on screen.
--   2. SELFIE FACES        14 more after the phone's own 7.
--   3. IN A VEHICLE        the phone's camera works there too, with plugins\phone-in-car.asi.
--   4. DRIVING SELFIES     without the phone: hold D-pad right.
--   5. PHOTO SHOOT         you pose, the camera floats. Square starts it.
-- The file keeps the name photo_capture, because the plugin reads this script's saved choice (scripts\.data\photo_capture.json).
-- Buttons come from plugins\pad-raw.asi (PlayStation pads) or the mod loader's own reading (Xbox pads).
local UI = require("ui_kit")
UI.mods_pad = {}   -- LB + RB together is the weapon wheel: the Mods page opens from the keyboard only
local J = vise.joaat
local SHARED = { selfie = false, shoot = false }      -- what the parts tell each other: the vehicle view is turned to the face; a photo shoot is on
local UNLOAD = {}
vise.on_tick(function(dt) pcall(UI.tick, dt) end)

-- { what it says, Jason's dictionary and clip, Lucia's }
local BASE = "face@face_human@gen_male@moods@base"
local function own(label, clip) return { label, "face@face_human@jason@selfies@loop", "ja_" .. clip .. "_loop", "face@face_human@lucia@selfies@loop", "lu_" .. clip .. "_loop" } end
local function both(label, dict, clip) return { label, dict, clip, dict, clip } end
local FACES = {
	own("Wink", "wink_01"),
	{ "Grillz", "face@face_human@jason@faceposes", "ja_show_grill_loop_1", "face@face_human@lucia@faceposes", "lu_show_grill_loop_1" },
	own("Hyped", "excited_01"),
	both("Screaming", "face@face_human@gen_male@faceposes", "open_jaw_smile_loop_1"),
	{ "Kiss", "face@face_human@jason@faceposes", "ja_open_kiss_loop", "face@face_human@lucia@faceposes", "lu_open_kiss_loop_01" },
	both("Crybaby", "face@face_human@gen_baby@moods@base", "gb_crying_base_01"),
	both("Puking", "face@face_human@gen_male@items@vomiting@loop@puke", "vomiting_puke_loop"),
	both("Electrocuted", BASE, "gm_electrocuted_base_01"),
	both("Panic", BASE, "gm_panic_base_01"),
	both("Terrified", BASE, "gm_scared_base_01"),
	both("Stoned", BASE, "gm_stoned_base_01"),
	both("Headbanger", BASE, "gm_dancingheadbanging_base_01"),
	both("Furious", BASE, "gm_furious_base_01"),
	both("Zombie", BASE, "gm_dead_base_02"),
}

-- ==================== 1. photos to Discord ====================
do
local ok, was = pcall(vise.storage.get, "enabled")
local enabled = not (ok and was == false)
pcall(vise.storage.set, "enabled", enabled)

local SAY = {
	posted = "Photo posted to Discord",
	no_address = "Photo not posted: Photo Capture has no Discord address yet",
	bad_address = "Photo not posted: Discord turned the address down",
	failed = "Photo not posted: it could not be read or sent",
}
local told_address = false -- the missing or refused address is said once, not at every photo
if vise.events and vise.events.on then
	pcall(vise.events.on, "photo.capture", function(e)
		local s = type(e) == "table" and SAY[e.state] or nil
		if s == nil then return end
		if e.state == "no_address" or e.state == "bad_address" then
			if told_address then return end
			told_address = true
		else
			told_address = false
		end
		pcall(UI.notify, s)
	end)
end

UI.register("Photo Capture", function()
	enabled = not enabled
	pcall(vise.storage.set, "enabled", enabled)
	pcall(UI.notify, if enabled then "Photo Capture on" else "Photo Capture off")
end, { desc = "Posts the photos you take with the phone to Discord." })
vise.log("photo-capture: switch " .. (if enabled then "on" else "off"))
end

-- ==================== 2. selfie faces ====================
do
-- The phone's selfie camera has 7 expressions on D-pad left and right. This puts 14 more after them: keep pressing right and you get to them.
-- The phone counts to 7 and starts over; its own 7 are lap one, these are laps two and three, so its counter never gets out of step.
-- Every face is one of the game's own (anim.rpf, face@face_human@...), played with PED::PLAY_FACIAL_ANIM(ped, clip, dictionary).
local function nat(n, s, ...) local ok, a, b, c = pcall(vise.native.call, n, s, ...) if ok then return a, b, c end return nil end
local function say(s) vise.log("selfie-faces: " .. s) end
local SELFIE = 14                       -- the phone's state with the camera turned round
local NATIVE = 7                        -- how many the phone has itself
local LEFT, RIGHT, UP, DOWN, R2, R3 = 4, 8, 1, 2, 2048, 8192

local LAPS = 1 + #FACES / NATIVE
assert(#FACES % NATIVE == 0, "whole laps only")

local raw, raw_at, now = 0, -9, 0
local sony = false
local pad_down = vise.input and vise.input.pad_is_down
local XBOX = { [LEFT] = "DPAD_LEFT", [RIGHT] = "DPAD_RIGHT", [UP] = "DPAD_UP", [DOWN] = "DPAD_DOWN", [R2] = "RT" }
if vise.events and vise.events.on then
	pcall(vise.events.on, "pad.raw", function(e) if type(e) == "table" then raw, raw_at = tonumber(e.b) or 0, now if raw ~= 0 then sony = true end end end)
end
local key = vise.input and vise.input.is_key_down
local function held(bit, vk)
	if now - raw_at < 3 and bit32.band(raw, bit) ~= 0 then return true end
	-- an Xbox pad: the mod loader's own reading, as long as pad-raw never told of a button
	if not sony and pad_down and XBOX[bit] then local ok, v = pcall(pad_down, XBOX[bit]) if ok and v == true then return true end end
	if key then local ok, v = pcall(key, vk) return ok and v == true end
	return false
end

local at = 1            -- 1..7 the phone's own, 8.. ours
local on, asked = false, {}
local again = {}        -- when to put the face on once more: the phone sets its own a moment after the button
local caption = 0
local was = { l = true, r = true, u = true, d = true, shot = true }
local who = nil         -- 2 Jason's column, 4 Lucia's
local function column(me)
	-- whoever has the clip: asked of the game by model name, found once per session of the camera
	local m = tostring(nat("ENTITY::GET_ENTITY_MODEL", "h->u64", me))
	for _, n in ipairs({ "cs_lucia", "player_lucia", "lucia", "player_one", "mp_lucia" }) do if m == tostring(vise.mm3_64(n)) then return 4 end end
	return if nat("PED::IS_PED_MALE", "h->b", me) == false then 4 else 2
end
local function wear(me)
	local f = FACES[at - NATIVE]
	if f == nil then return end
	local d = J(f[who])
	if nat("STREAMING::HAS_ANIM_DICT_LOADED", "u32->b", d) ~= true then nat("STREAMING::REQUEST_ANIM_DICT", "u32->", d) return false end
	nat("PED::PLAY_FACIAL_ANIM", "h,u32,u32->", me, J(f[who + 1]), d)
	return true
end
-- in a vehicle the head turns wherever the ordinary camera behind you points: keep that one straight ahead, and the face is in the picture
local function face_camera(me)
	if nat("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", me, false, false, false) == true then nat("CAMERA::_CUT_GAMEPLAY_CAM_TO_RELATIVE_HEADING_AND_PITCH", "f32,f32->", 0.0, 0.0) end
end
local function plan(...) again = {} for _, s in ipairs({ ... }) do table.insert(again, now + s) end end
local function leave(why)
	if not on then return end
	on, again, caption = false, {}, 0
	for d in pairs(asked) do nat("STREAMING::REMOVE_ANIM_DICT", "u32->", d) end
	asked = {}
	say("closed: " .. why)
end
local function step(dt)
	now += dt
	local me = nat("PLAYER::PLAYER_PED_ID", "->h")
	if type(me) ~= "string" or not vise.native.handle_valid(me) then return leave("nobody there") end
	local state = nat("MOBILE::_GET_MOBILE_PHONE_STATE_FOR_PED", "h->i32", me)
	if state ~= SELFIE and not (SHARED.selfie and on and state == 13)      -- in a vehicle the view is still the selfie, though the game dropped the pose
	 then
		if on then
			-- the phone keeps its place when the camera is only turned round; so does this
			if at > NATIVE then nat("PED::CLEAR_FACIAL_IDLE_ANIM_OVERRIDE", "h->", me) end
			leave("state " .. tostring(state))
		end
		if state ~= 13 then at = 1 end      -- camera closed: the phone starts at its first face again, so does this
		return
	end
	if not on then
		on = true
		who = column(me)
		for _, f in ipairs(FACES) do local d = J(f[who]) if not asked[d] then asked[d] = true nat("STREAMING::REQUEST_ANIM_DICT", "u32->", d) end end
		was = { l = true, r = true, u = true, d = true, shot = true }
		if at > NATIVE then plan(0.2, 0.6, 1.1, 1.7, 2.4, 3.2) end
		say("open, " .. (if who == 4 then "Lucia" else "Jason") .. ", at " .. at)
	end
	face_camera(me)
	local l, r, u, d = held(LEFT, 0x25), held(RIGHT, 0x27), held(UP, 0x26), held(DOWN, 0x28)
	local shot = held(R2, 0x01)
	local moved = 0
	if r and not was.r then moved = 1 elseif l and not was.l then moved = -1 end
	if moved ~= 0 then
		at = (at - 1 + moved) % (NATIVE * LAPS) + 1
		caption = 2.2
		if at > NATIVE then plan(0.08, 0.35, 0.8) else again = {} end
		say("face " .. at .. (if at > NATIVE then " " .. FACES[at - NATIVE][1] else ""))
	elseif at > NATIVE and ((u and not was.u) or (d and not was.d)) then plan(0.1, 0.5, 1.1) end      -- a new pose may bring its own face
	if shot and not was.shot then      -- the phone puts its own face back when it takes the photo
		caption = 0
		if at > NATIVE then plan(0.02, 0.15, 0.4, 0.9, 1.6, 2.4) end
	end
	was.l, was.r, was.u, was.d, was.shot = l, r, u, d, shot
	caption = math.max(0, caption - dt)
	if again[1] ~= nil and now >= again[1] then
		if wear(me) == false then again[1] = now + 0.1 else table.remove(again, 1) end
	end
end
local bad = 0
vise.on_tick(function(dt)
	local ok, err = pcall(step, math.min(tonumber(dt) or 0.016, 0.25))
	if not ok then bad += 1 if bad <= 3 then say("error: " .. tostring(err)) end end
end)
UI.hud(function()
	if not on or caption <= 0 then return end
	local a = math.clamp(caption / 0.4, 0, 1)
	local name = if at > NATIVE then FACES[at - NATIVE][1] else nil
	local text = if name then string.upper(name) .. "  " .. at .. "/" .. NATIVE * LAPS else at .. "/" .. NATIVE * LAPS
	pcall(function()
		local w = UI.draw.width()
		UI.draw.text(text, w / 2 + 2, 962, { size = 34, face = "bold", align = "center", color = { 0, 0, 0, 0.6 * a } })
		UI.draw.text(text, w / 2, 960, { size = 34, face = "bold", align = "center", color = { 255, 255, 255, a } })
	end)
end)
table.insert(UNLOAD, function() leave("unloaded") end)
say("ready, " .. #FACES .. " more faces")
end

-- ==================== 3. the phone's camera in a vehicle ====================
do
local function nat(n, s, ...) local ok, a, b, c = pcall(vise.native.call, n, s, ...) if ok then return a, b, c end return nil end
local function say(s) vise.log("phone-cam: " .. s) end
local R2, R3 = 2048, 8192
local FLIP, SHOT, REST = 3, 7, 50      -- what the phone script looks for (see phone-in-car.cpp), and what it leaves behind
local raw, raw_at, now = 0, -9, 0
local sony = false      -- an Xbox pad is read by the mod loader itself, as long as pad-raw never told of a button
local pad_down, pad_axis = vise.input and vise.input.pad_is_down, vise.input and vise.input.pad_axis
if vise.events and vise.events.on then
	pcall(vise.events.on, "pad.raw", function(e) if type(e) == "table" then raw, raw_at = tonumber(e.b) or 0, now if raw ~= 0 then sony = true end end end)
end
local key = vise.input and vise.input.is_key_down
local function held(bit, vk)
	if not sony and pad_down then local ok, v = pcall(pad_down, bit == R3 and "RS" or "RT") if ok and v == true then return true end end
	if now - raw_at < 3 and bit32.band(raw, bit) ~= 0 then return true end
	if key then local ok, v = pcall(key, vk) return ok and v == true end
	return false
end
local ax, ay = 0, 0
if vise.events and vise.events.on then
	pcall(vise.events.on, "pad.raw", function(e) if type(e) == "table" then ax, ay = (tonumber(e.x) or 0) / 127, (tonumber(e.y) or 0) / 127 end end)
end
local function vk(k) if key then local ok, v = pcall(key, k) return ok and v == true end return false end
local function stick()
	local x, y = 0, 0
	if sony or ax ~= 0 or ay ~= 0 then if now - raw_at < 1.5 then x, y = ax, ay end
	elseif pad_axis then
		local ok, a = pcall(pad_axis, "RX") local fine, b = pcall(pad_axis, "RY")
		if ok and fine and type(a) == "number" and type(b) == "number" then x, y = a, -b end
	end
	if vk(0x4A) then x = -0.8 elseif vk(0x4C) then x = 0.8 end
	if vk(0x49) then y = -0.8 elseif vk(0x4B) then y = 0.8 end
	return x * math.abs(x), y * math.abs(y)
end
local C = nil      -- { cam, car, pose, yaw, up, hx, hy, hz }
local function drop(why)
	if C == nil then return end
	local cam = C.cam
	C = nil
	nat("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", false, false, 0, true, false, 0)
	if nat("CAMERA::DOES_CAM_EXIST", "i32->b", cam) then
		nat("CAMERA::SET_CAM_ACTIVE", "i32,b->", cam, false)
		nat("CAMERA::DESTROY_CAM", "i32,b->", cam, false)
	end
	say("camera given back: " .. why)
end
local function head(me, car)
	local i = nat("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", "h,u32->i32", me, J("skel_head"))
	if type(i) ~= "number" or i < 0 then return nil end
	local x, y, z = nat("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", me, i)
	if type(x) ~= "number" then return nil end
	return nat("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS", "h,v3->v3", car, x, y, z)
end
local function hold(me, car, pose, dt)
	if C ~= nil and not vise.native.handle_valid(C.car) then drop("another vehicle") end
	local hx, hy, hz = head(me, car)
	if type(hx) ~= "number" then return drop("no head to be seen") end
	if C == nil then
		local x, y, z = nat("ENTITY::GET_ENTITY_COORDS", "h,b->v3", me, true)
		local cam = nat("CAMERA::CREATE_CAMERA_WITH_PARAMS", "u32,v3,v3,f32,b,i32->i32", J("DEFAULT_SCRIPTED_CAMERA"), x, y, z, 0.0, 0.0, 0.0, if pose == 14 then 58.0 else 60.0, true, 2)
		if type(cam) ~= "number" or cam == 0 then return end
		C = { cam = cam, car = car, pose = 0, yaw = 0, up = 0, seen = now, hx = hx, hy = hy, hz = hz }
		nat("CAMERA::SET_CAM_NEAR_CLIP", "i32,f32->", cam, 0.05)
		nat("CAMERA::SET_CAM_ACTIVE", "i32,b->", cam, true)
		nat("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", true, false, 0, true, false, 0)
		say(string.format("holding the camera, pose %d, head at %.2f %.2f %.2f", pose, hx, hy, hz))
	end
	if C.pose ~= pose then      -- just opened, or turned round: the usual view for that side (the selfie's keeps the phone out of the picture)
		C.pose, C.car = pose, car
		C.yaw, C.up = if pose == 14 then -0.29 else 0, if pose == 14 then 0.12 else 0
		nat("CAMERA::SET_CAM_FOV", "i32,f32->", C.cam, if pose == 14 then 58.0 else 60.0)
	end
	if now - C.seen > 0.5 then      -- the game may take the picture back when the phone turns
		C.seen = now
		if nat("CAMERA::IS_CAM_RENDERING", "i32->b", C.cam) == false then
			nat("CAMERA::SET_CAM_ACTIVE", "i32,b->", C.cam, true)
			nat("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", true, false, 0, true, false, 0)
			say("took the picture again")
		end
	end
	local k = math.min(1, dt * 8)
	C.hx += (hx - C.hx) * k C.hy += (hy - C.hy) * k C.hz += (hz - C.hz) * k
	local sx, sy = stick()
	if pose == 14 then
		C.yaw = math.clamp(C.yaw + sx * dt * 1.6, -1.1, 1.1)
		C.up = math.clamp(C.up + sy * dt * 1.2, -0.35, 0.7)
		local d = 0.66
		local px, py, pz = C.hx + math.sin(C.yaw) * math.cos(C.up) * d, C.hy + math.cos(C.yaw) * math.cos(C.up) * d, C.hz + 0.06 + math.sin(C.up) * d
		nat("CAMERA::ATTACH_CAM_TO_ENTITY", "i32,h,v3,b->", C.cam, car, px, py, pz, true)
		nat("CAMERA::POINT_CAM_AT_ENTITY", "i32,h,v3,b->", C.cam, car, C.hx, C.hy, C.hz + 0.05, true)
	else
		C.yaw = math.clamp(C.yaw + sx * dt * 2.0, -2.6, 2.6)
		C.up = math.clamp(C.up - sy * dt * 1.6, -1.1, 1.1)
		local dx, dy, dz = math.sin(C.yaw) * math.cos(C.up), math.cos(C.yaw) * math.cos(C.up), math.sin(C.up)
		local px, py, pz = C.hx + dx * 0.24, C.hy + dy * 0.24, C.hz + 0.08 + dz * 0.1
		nat("CAMERA::ATTACH_CAM_TO_ENTITY", "i32,h,v3,b->", C.cam, car, px, py, pz, true)
		nat("CAMERA::POINT_CAM_AT_ENTITY", "i32,h,v3,b->", C.cam, car, px + dx * 10, py + dy * 10, pz + dz * 10, true)
	end
end
local was_flip, was_shot, last = true, true, nil
local WAIT = 0.35                      -- how long the phone gets to hear a press itself
local hears = nil                      -- does the phone hear the buttons itself here? nil: not known yet. Asked anew in every vehicle.
local side, asked, sent, ride = 13, nil, nil, nil      -- the side you want; the press the phone may still hear; when ours was passed on; the vehicle
local pressed = -9                     -- your last press
local function turn(to)
	if side == to then return end
	side = to
	SHARED.selfie = to == 14
end
local function pass_on(me) sent, asked = now, nil nat("PED::SET_PED_ACCURACY", "h,i32->", me, FLIP) end
local function turned(me, was, state)      -- the phone's pose changed between the two sides
	if asked ~= nil then
		hears = true
		say(string.format("the phone heard the press itself after %.2f s", now - asked))
		asked = nil
	elseif sent ~= nil and now - sent < 2 and state ~= side then
		-- the game dropped the pose, or the phone heard the press later than WAIT: the view stays where you put it, and the next press waits longer
		hears, WAIT = nil, math.min(1, WAIT * 1.7)
		say(string.format("turned back by itself %.2f s after the press was passed on; the view stays, the next press waits %.2f s", now - sent, WAIT))
		sent = nil
	elseif state ~= side then
		if state == 14 and now - pressed > 1.5 then turn(14) elseif state == 13 then say("the game dropped the selfie pose, the view stays on the face") end
	end
end
local function step(dt)
	dt = math.min(tonumber(dt) or 0.016, 0.25)
	now += dt
	local me = nat("PLAYER::PLAYER_PED_ID", "->h")
	if type(me) ~= "string" or not vise.native.handle_valid(me) then return drop("nobody there") end
	local state = nat("MOBILE::_GET_MOBILE_PHONE_STATE_FOR_PED", "h->i32", me)
	local on = (state == 13 or state == 14) and nat("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", me, false, false, true) == true
	if state ~= last then
		local was = last
		last = state
		if on then
			say("camera, pose " .. tostring(state))
			if was == 13 or was == 14 then turned(me, was, state) else asked, sent = nil, nil turn(state) end
		end
	end
	local flip, shot = on and not SHARED.shoot and held(R3, 0x43), on and held(R2, 0x01)
	if on then
		if flip and not was_flip then
			turn(if side == 14 then 13 else 14)
			say("flip, to " .. (if side == 14 then "selfie" else "rear"))
			pressed = now
			if state ~= side then      -- (the pose may be there already, when the game dropped it before)
				if hears == nil then asked = now elseif hears == false then pass_on(me) end
			end
		elseif shot and not was_shot then
			say("photo")
			nat("PED::SET_PED_ACCURACY", "h,i32->", me, SHOT)
		end
		if asked ~= nil and now - asked >= WAIT then
			hears = false
			say("the phone didn't hear the press, passing it on")
			pass_on(me)
		end
	end
	if on then
		local car = nat("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", me, false)
		if type(car) == "string" and vise.native.handle_valid(car) then
			if ride ~= car then ride, hears = car, nil end
			if SHARED.shoot then drop("a photo shoot") else hold(me, car, side, dt) end
		else drop("no vehicle") end
	else drop("the phone's camera is closed") asked, sent = nil, nil turn(13) end
	was_flip, was_shot = if on then flip else true, if on then shot else true
end
local failed = 0
vise.on_tick(function(dt)      -- an error here must not stop the other parts
	local ok, err = pcall(step, dt)
	if not ok then failed += 1 if failed <= 3 then say("error: " .. tostring(err)) end pcall(drop, "an error") end
end)
table.insert(UNLOAD, function() drop("unloaded") end)
say("ready")
end

-- ==================== 4. driving selfies ====================
do
local HOLD = 0.5
local function nat(n, s, ...) local ok, a, b, c = pcall(vise.native.call, n, s, ...) if ok then return a, b, c end return nil end
local function valid(h) return h ~= nil and vise.native.handle_valid(h) end
local function say(s) vise.log("selfie: " .. s) end
local ok_on, was_on = pcall(vise.storage.get, "driving")
local enabled = not (ok_on and was_on == false)
local raw, raw_at, now = 0, -9, 0
if vise.events and vise.events.on then pcall(vise.events.on, "pad.raw", function(e) if type(e) == "table" then raw, raw_at = tonumber(e.b) or 0, now end end) end
local PAD = { J("INPUT_GAME_MENU_RIGHT"), J("INPUT_SCRIPT_PAD_RIGHT"), J("INPUT_FRONTEND_RIGHT") }
local QUIET = {}
for _, n in ipairs({ "VEH_HEADLIGHT", "VEH_NEXT_RADIO", "VEH_PREV_RADIO", "VEH_RADIO_WHEEL", "VEH_CIN_CAM", "NEXT_CAMERA", "SELECT_NEXT_WEAPON", "SELECT_PREV_WEAPON", "HUD_SPECIAL", "PHONE" }) do table.insert(QUIET, J("INPUT_" .. n)) end
local S = nil                      -- { cam, car, me }
local shot, flash = nil, 0         -- the photo being made; the white flash
local since, used, down_was = nil, false, false

local function stop(why)
	if S == nil then return end
	local cam = S.cam
	S = nil
	nat("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", false, true, 250, true, false, 0)
	if nat("CAMERA::DOES_CAM_EXIST", "i32->b", cam) then
		nat("CAMERA::SET_CAM_ACTIVE", "i32,b->", cam, false)
		nat("CAMERA::DESTROY_CAM", "i32,b->", cam, false)
	end
	say("off: " .. why)
end
local function head_of(me)
	local i = nat("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", "h,u32->i32", me, J("skel_head"))
	if type(i) ~= "number" or i < 0 then return nil end
	return nat("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", me, i)
end
local function start(me, car)
	local x, y, z = head_of(me)
	if type(x) ~= "number" then say("no head to look at") return end
	local ox, oy, oz = nat("ENTITY::GET_OFFSET_FROM_ENTITY_GIVEN_WORLD_COORDS", "h,v3->v3", car, x, y, z)
	if type(ox) ~= "number" then say("no place in the car") return end
	-- an arm's length ahead, a little up and towards the middle of the car
	local cx, cy, cz = ox + (if ox < -0.1 then 0.2 elseif ox > 0.1 then -0.2 else 0.18), oy + 0.68, oz + 0.12
	local cam = nat("CAMERA::CREATE_CAMERA_WITH_PARAMS", "u32,v3,v3,f32,b,i32->i32", J("DEFAULT_SCRIPTED_CAMERA"), x, y, z, 0.0, 0.0, 0.0, 62.0, true, 2)
	if type(cam) ~= "number" or cam == 0 then say("no camera") return end
	S = { cam = cam, car = car, me = me }
	nat("CAMERA::SET_CAM_NEAR_CLIP", "i32,f32->", cam, 0.05)
	nat("CAMERA::ATTACH_CAM_TO_ENTITY", "i32,h,v3,b->", cam, car, cx, cy, cz, true)
	nat("CAMERA::POINT_CAM_AT_ENTITY", "i32,h,v3,b->", cam, car, ox, oy, oz + 0.05, true)
	nat("CAMERA::SET_CAM_ACTIVE", "i32,b->", cam, true)
	nat("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", true, true, 250, true, false, 0)
	say(string.format("on: head at %.2f %.2f %.2f in the car", ox, oy, oz))
	pcall(UI.notify, "Selfie: tap D-pad right for a photo, hold it to stop")
end
local function photo_tick()
	if shot == nil then return end
	if shot.step == "take" then
		local s = nat("GRAPHICS::GET_STATUS_OF_TAKE_HIGH_QUALITY_PHOTO", "->i32")
		if s ~= shot.last then shot.last = s; say("taking: " .. tostring(s)) end
		if s == 0 then
			shot.step, shot.last = "save", nil
			say("saving: " .. tostring(nat("GRAPHICS::SAVE_HIGH_QUALITY_PHOTO", "->b")))
		elseif s == 2 or now - shot.t > 6 then say("the photo failed") pcall(UI.notify, "That photo didn't work") shot = nil end
	elseif shot.step == "save" then
		local s = nat("GRAPHICS::GET_STATUS_OF_SAVE_HIGH_QUALITY_PHOTO", "->i32")
		if s ~= shot.last then shot.last = s; say("save: " .. tostring(s)) end
		if s == 0 or s == 2 or now - shot.t > 12 then
			pcall(UI.notify, if s == 0 then "Selfie saved" else "The selfie wasn't saved")
			shot = nil
		end
	end
end
local function snap()
	if shot ~= nil then return end
	flash = 1
	local ok = nat("GRAPHICS::BEGIN_TAKE_HIGH_QUALITY_PHOTO", "->b")
	say("photo: " .. tostring(ok))
	shot = { t = now, step = "take" }
end
-- the phone is out: the D-pad belongs to it (its own camera works in a vehicle now)
local function phone_out() local m = nat("PLAYER::PLAYER_PED_ID", "->h") local v = if valid(m) then nat("MOBILE::_GET_MOBILE_PHONE_STATE_FOR_PED", "h->i32", m) else nil return type(v) == "number" and v >= 0 end
local function away()
	return SHARED.shoot or phone_out() or UI.busy() or nat("ANIMSCENE::_IS_CUTSCENE_PLAYING", "->b") == true or nat("CAMERA::IS_SCREEN_FADED_IN", "->b") == false
end
local function step(dt)
	now += dt
	flash = math.max(0, flash - dt * 4)
	photo_tick()
	local me = nat("PLAYER::PLAYER_PED_ID", "->h")
	local car = nil
	if enabled and valid(me) and nat("ENTITY::IS_ENTITY_DEAD", "h->b", me) ~= true and nat("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", me, false, false, false) == true then
		car = nat("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", me, false)
	end
	if not valid(car) or away() then
		if S ~= nil then stop("out of the car, or something else needs the screen") end
		since = nil
		return
	end
	if S ~= nil then
		for _, a in ipairs(QUIET) do nat("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, a, false) end
	end
	local down = now - raw_at < 3 and bit32.band(raw, 8) ~= 0
	for _, a in ipairs(PAD) do
		if S ~= nil then nat("PAD::ENABLE_CONTROL_ACTION", "i32,u32,b->", 0, a, true) end
		down = down or nat("PAD::IS_CONTROL_PRESSED", "i32,u32->b", 0, a) == true
	end
	if down then
		if since == nil then since, used = now, false end
		if not used and now - since >= HOLD then
			used = true
			if S == nil then start(me, car) else stop("held again") end
		end
	else
		if since ~= nil and not used and S ~= nil then snap() end
		since = nil
	end
end
local failed = 0
vise.on_tick(function(dt)
	local ok, err = pcall(step, math.min(tonumber(dt) or 0.016, 0.25))
	if not ok then failed += 1 if failed <= 3 then say("error: " .. tostring(err)) end pcall(stop, "an error") end
end)
UI.hud(function()
	if flash > 0.02 then pcall(function() UI.draw.rect(0, 0, UI.draw.width(), 1080, { 255, 255, 255, flash * 0.8 }) end) end
end)
table.insert(UNLOAD, function() stop("unloaded") end)
UI.register("Driving selfies", function()
	enabled = not enabled
	pcall(vise.storage.set, "driving", enabled)
	pcall(UI.notify, if enabled then "Driving selfies on" else "Driving selfies off")
end, { desc = "In a car or on a bike: hold D-pad right for the selfie camera, tap it for a photo, hold it to stop." })
say("ready")
end

-- ==================== 5. photo shoot ====================
do
local pi, sin, cos, abs, max, min, floor = math.pi, math.sin, math.cos, math.abs, math.max, math.min, math.floor
local function nat(n, s, ...) local ok, a, b, c = pcall(vise.native.call, n, s, ...) if ok then return a, b, c end return nil end
local function say(...) vise.log("photo-shoot: " .. string.format(...)) end
local function valid(h) return type(h) == "string" and vise.native.handle_valid(h) == true end
local function same(a, b) return a ~= nil and b ~= nil and tostring(a) == tostring(b) end
local function clamp(v, a, b) return max(a, min(b, v)) end

local BODY = {      -- where the body is in each pose, from the game's own animations: right, ahead, up of the middle, in metres. pelvis, chest, head, hands, knees, ankles
	hood_lean = { { "ambient@scenarios@vehicle@exterior@car@lean@backonhood@male_a@average@base", "base", { { -0, -0.47, -0.04 }, { -0, -0.54, 0.14 }, { -0.02, -0.43, 0.51 }, { 0.12, -0.36, 0.17 }, { -0.13, -0.3, 0.18 }, { -0.11, -0.26, -0.45 }, { 0.13, -0.22, -0.45 }, { -0.11, -0.13, -0.85 }, { 0.07, -0.32, -0.85 } } },
		{ "ambient@scenarios@vehicle@exterior@car@lean@backonhood@female_a@average@base", "base", { { -0, -0.42, -0.13 }, { -0.01, -0.46, 0.05 }, { -0.01, -0.43, 0.44 }, { -0.03, -0.23, -0.14 }, { 0.07, -0.24, -0.17 }, { -0.09, -0.14, -0.53 }, { 0.1, -0.15, -0.52 }, { -0.06, -0.02, -0.92 }, { -0.01, -0.2, -0.92 } } } },
	side_lean = { { "ambient@scenarios@vehicle@exterior@car@lean@backonsidepanel@male_a@average@base", "base", { { -0.01, -0.34, 0.04 }, { -0.01, -0.4, 0.22 }, { 0.02, -0.38, 0.61 }, { 0.01, -0.14, 0.04 }, { 0.03, -0.12, -0.03 }, { -0.11, -0.21, -0.43 }, { 0.12, -0.27, -0.43 }, { -0.11, -0.19, -0.84 }, { 0.09, -0.34, -0.84 } } },
		{ "ambient@scenarios@vehicle@exterior@car@lean@backonsidepanel@female_a@average@base", "base", { { 0, -0.31, -0.1 }, { -0.02, -0.39, 0.07 }, { -0.01, -0.41, 0.46 }, { 0.05, -0.24, 0.15 }, { -0.11, -0.21, 0.18 }, { -0.08, -0.09, -0.53 }, { 0.07, -0.11, -0.52 }, { -0.03, -0.28, -0.9 }, { 0.02, -0.01, -0.92 } } } },
	roof_lean = { { "ambient@scenarios@vehicle@exterior@car@lean@overroof@male_a@average@base", "base", { { -0.01, 0.16, 0.05 }, { -0, 0.25, 0.22 }, { -0.02, 0.49, 0.54 }, { 0.01, 0.67, 0.42 }, { 0.02, 0.77, 0.43 }, { -0.1, 0.1, -0.42 }, { 0.16, 0.19, -0.42 }, { -0.09, 0.03, -0.83 }, { 0.18, 0.13, -0.83 } } },
		{ "ambient@scenarios@vehicle@exterior@car@lean@overroof@female_a@average@base", "base", { { -0, 0.29, -0.04 }, { 0.01, 0.37, 0.13 }, { 0.02, 0.53, 0.5 }, { 0.08, 0.83, 0.45 }, { 0.04, 0.75, 0.37 }, { -0.06, 0.26, -0.51 }, { 0.17, 0.39, -0.5 }, { -0.01, 0.19, -0.92 }, { 0.1, 0.1, -0.79 } } } },
	bed_lean = { { "ambient@scenarios@vehicle@exterior@truck@lean@truckbedsides@male_a@average@base", "base", { { 0.01, 0.23, 0.03 }, { 0.02, 0.29, 0.21 }, { 0.01, 0.5, 0.55 }, { -0.06, 0.64, 0.43 }, { 0.03, 0.66, 0.46 }, { -0.1, 0.17, -0.44 }, { 0.14, 0.2, -0.45 }, { -0.1, 0.05, -0.83 }, { 0.15, 0.03, -0.83 } } },
		{ "ambient@scenarios@vehicle@exterior@truck@lean@truckbedsides@female_a@average@base", "base", { { 0, 0.22, -0.02 }, { 0.01, 0.28, 0.16 }, { 0.02, 0.43, 0.54 }, { -0.11, 0.61, 0.45 }, { 0.04, 0.6, 0.47 }, { -0.03, 0.21, -0.51 }, { 0.16, 0.17, -0.47 }, { -0, 0.15, -0.92 }, { -0.02, -0.03, -0.78 } } } },
	hood_sit = { { "ambient@scenarios@vehicle@exterior@car@sit@onhood@male_a@average@base", "base", { { -0, 0, 0.12 }, { 0.01, -0.02, 0.31 }, { -0.01, 0.19, 0.64 }, { -0.02, 0.54, 0.32 }, { -0, 0.51, 0.37 }, { -0.25, 0.36, 0.29 }, { 0.24, 0.37, 0.29 }, { -0.23, 0.5, -0.1 }, { 0.22, 0.51, -0.1 } } },
		{ "ambient@scenarios@vehicle@exterior@car@sit@onhood@female_a@average@base", "base", { { 0.03, -0.09, 0.02 }, { 0.09, -0.07, 0.2 }, { 0.06, -0.02, 0.6 }, { -0.28, 0.24, 0.31 }, { 0.22, 0.05, -0.12 }, { -0.29, 0.02, 0.31 }, { -0.11, 0.37, -0.15 }, { -0.28, 0.12, -0.09 }, { -0.11, 0.52, -0.53 } } } },
	trunk_sit = { { "ambient@scenarios@vehicle@exterior@car@sit@ontrunk@male_a@average@base", "base", { { -0, -0.11, 0.31 }, { -0.01, -0.02, 0.47 }, { -0.02, 0.33, 0.68 }, { -0.03, 0.35, 0.18 }, { 0.06, 0.35, 0.19 }, { -0.2, 0.28, 0.12 }, { 0.21, 0.27, 0.12 }, { -0.2, 0.34, -0.29 }, { 0.22, 0.33, -0.29 } } },
		{ "ambient@scenarios@vehicle@exterior@car@sit@ontrunk@female_a@average@base", "base", { { -0.02, 0, 0.24 }, { -0, 0.02, 0.43 }, { 0.05, 0.16, 0.8 }, { -0.16, 0.15, 0.27 }, { 0.25, 0.03, 0.11 }, { -0.24, 0.4, 0.09 }, { 0.19, 0.4, 0.09 }, { -0.24, 0.51, -0.31 }, { 0.18, 0.51, -0.31 } } } },
	hood_lie = { { "ambient@scenarios@vehicle@exterior@car@lying@onhood@female_a@average@base", "base", { { -0, 0.01, 0.11 }, { -0, -0.18, 0.15 }, { -0.03, -0.52, 0.37 }, { -0.13, -0.61, 0.3 }, { 0.06, -0.62, 0.3 }, { -0.07, 0.48, 0.02 }, { 0.18, 0.47, 0.11 }, { -0.04, 0.87, -0.11 }, { -0.12, 0.74, 0.01 } } },
		{ "ambient@scenarios@vehicle@exterior@car@lying@onhood@female_a@average@base", "base", { { -0, 0.01, 0.11 }, { -0, -0.18, 0.15 }, { -0.03, -0.52, 0.37 }, { -0.13, -0.61, 0.3 }, { 0.06, -0.62, 0.3 }, { -0.07, 0.48, 0.02 }, { 0.18, 0.47, 0.11 }, { -0.04, 0.87, -0.11 }, { -0.12, 0.74, 0.01 } } } },
	truck_lie = { { "ambient@scenarios@vehicle@exterior@truck@lying@onhood@female_a@average@base", "base", { { 0, -0.04, 0.12 }, { 0.01, -0.22, 0.15 }, { 0, -0.58, 0.33 }, { -0.13, -0.17, 0.26 }, { 0.13, -0.16, 0.27 }, { -0.08, 0.38, 0.34 }, { 0.11, 0.45, 0.09 }, { -0.12, 0.65, 0.03 }, { 0.11, 0.84, -0.05 } } },
		{ "ambient@scenarios@vehicle@exterior@truck@lying@onhood@female_a@average@base", "base", { { 0, -0.04, 0.12 }, { 0.01, -0.22, 0.15 }, { 0, -0.58, 0.33 }, { -0.13, -0.17, 0.26 }, { 0.13, -0.16, 0.27 }, { -0.08, 0.38, 0.34 }, { 0.11, 0.45, 0.09 }, { -0.12, 0.65, 0.03 }, { 0.11, 0.84, -0.05 } } } },
	arms = { { "ambient@scenarios@stand@armscrossed@male_a@average@base", "base", { { -0.07, -0.04, 0.05 }, { -0.07, -0.06, 0.24 }, { -0.09, -0.01, 0.63 }, { 0.08, 0.1, 0.27 }, { -0.15, 0.15, 0.32 }, { -0.14, -0.01, -0.42 }, { 0.09, -0.04, -0.43 }, { -0.12, -0.07, -0.84 }, { 0.09, -0.11, -0.83 } } },
		{ "ambient@scenarios@stand@armscrossed@female_a@average@base", "base", { { -0.02, 0, -0.04 }, { -0.03, -0.02, 0.15 }, { -0.03, -0.01, 0.55 }, { 0.07, 0.12, 0.15 }, { -0.1, 0.21, 0.21 }, { -0.11, 0.08, -0.52 }, { 0.05, 0.01, -0.51 }, { -0.08, -0.04, -0.92 }, { 0.01, -0.03, -0.92 } } } },
	arms2 = { { "ambient@scenarios@stand@armscrossed@gangvibe@male_a@average@base", "base", { { -0, 0.01, 0.04 }, { 0, -0.04, 0.22 }, { -0.01, 0.02, 0.61 }, { 0.13, 0.15, 0.23 }, { -0.13, 0.21, 0.24 }, { -0.15, 0.03, -0.43 }, { 0.15, 0.04, -0.43 }, { -0.19, -0.06, -0.83 }, { 0.19, -0.04, -0.83 } } },
		{ "ambient@scenarios@stand@armscrossed@female_b@average@base", "base", { { 0.05, -0.03, -0.05 }, { 0.05, -0.04, 0.14 }, { 0.04, -0.04, 0.54 }, { 0.05, 0.15, 0.14 }, { -0.13, 0.1, 0.18 }, { -0.14, 0.02, -0.51 }, { 0.11, -0.03, -0.52 }, { -0.13, 0.01, -0.92 }, { 0.08, -0.13, -0.92 } } } },
}
-- { what it says, how it is fitted, body, from which sides, what it is for }
local FITS = {
	{ "LEANING BACK", "lean", "hood_lean", { "front", "rear" } },
	{ "AGAINST THE SIDE", "lean", "side_lean", { "left", "right" } },
	{ "LEANING ON THE SEAT", "lean", "hood_lean", { "left", "right" }, "bike" },
	{ "SITTING ON THE HOOD", "rest", "hood_sit", { "front" } },
	{ "LYING ON THE HOOD", "rest", "hood_lie", { "front" } },
	{ "SPLAYED OUT", "rest", "truck_lie", { "front" } },
	{ "SITTING ON THE BACK", "rest", "trunk_sit", { "rear" } },
	{ "SITTING SIDEWAYS", "rest", "trunk_sit", { "left", "right" }, "bike" },
	{ "ARMS ON THE ROOF", "roof", "roof_lean", { "left", "right" } },
	{ "ARMS ON THE SIDE", "roof", "bed_lean", { "left", "right" } },
}
local N = "scripted@non_interactive_events@"
-- Standing free: { what it says, Jason's { set, clip, length, from, to }, Lucia's }. The photo clips hold still in the middle: from and to are that part.
local FREE = {
	{ "ARMS CROSSED", BODY.arms[1], BODY.arms[2] },
	{ "ARMS CROSSED 2", BODY.arms2[1], BODY.arms2[2] },
	{ "RELAXED", { N .. "influencer@pose_for_photo@chill@stand@1m_1f", "action_ped_00", nil, 20.23, 7.4, 9.0 }, { N .. "pose_for_photo@solo@1f1m", "photo_solo_1f1m_influencer_v1_ped_00", nil, 5.8, 1.8, 3.4 } },
	{ "FLEX", { N .. "influencer@pose_for_photo@flex@stand@1m_1f", "action_ped_00", nil, 25.17, 12.5, 14.1 }, { N .. "influencer@pose_for_photo@trendy@stand@1f_1m", "action_ped_00", nil, 17.43, 7.8, 9.4 }, "TRENDY" },
	{ "INFLUENCER", { N .. "pose_for_photo@solo@1m1f", "photo_solo_1m1f_influencer_ped_00", nil, 7.93, 3.1, 4.7 }, { N .. "pose_for_photo@solo@1f1m", "photo_solo_1f1m_upscale_v1_ped_00", nil, 5.93, 2.3, 3.9 } },
	{ "HIP HOP", { N .. "pose_for_photo@solo@1m1f", "photo_solo_1m1f_hiphop_v2_ped_00", nil, 13.33, 3.6, 5.2 }, { N .. "pose_for_photo@solo@1f1m", "photo_solo_1f1m_tourist_v2_ped_00", nil, 13.9, 3.2, 4.8 }, "TOURIST" },
	{ "TOUGH", { N .. "pose_for_photo@solo@1m1f", "photo_solo_1m1f_hiphop_v3_ped_00", nil, 20.77, 5.0, 6.6 }, { N .. "pose_for_photo@solo@1f1m", "photo_solo_1f1m_tourist_v1_ped_00", nil, 10.83, 2.0, 3.6 }, "CASUAL" },
	{ "SMART", { N .. "pose_for_photo@solo@1m1f", "photo_solo_1m1f_upscale_v2_ped_00", nil, 13.33, 2.2, 3.8 }, { N .. "pose_for_photo@solo@1f1m", "photo_solo_1f1m_upscale_v2_ped_00", nil, 6.93, 1.2, 2.8 } },
}
-- With the partner: { name, Jason's { set, clip, length, from, to }, Lucia's, where Lucia stands: right of Jason, ahead of him, turned by; where the camera goes: degrees to his left from
-- straight ahead; true = the heads stay as they are (they touch, a turned head would go through the other) }. The first seven are the game's own clips for two, placed as those clips say
-- (their mover tracks); in the others each has a pose of their own, as far apart as the elbows need. Seen on the real models: `partner poses`.
local T, Q = N .. "interaction@couples@tame@stand", N .. "pose_for_photo@pair@2m1f"
local PAIRS = {
	{ "LEG UP", { Q, "loop_couplestourist_02_2m1f_ped_02" }, { Q, "loop_couplestourist_02_2m1f_ped_01" }, 0.373, 0.108, 94.75, 0 },
	{ "LEANING IN", { T, "stand_var_03_loop_ped_01" }, { T, "stand_var_03_loop_ped_00" }, 0.345, 0.079, 44.9, 0, true },
	{ "WRAPPED UP", { T, "stand_var_01_loop_ped_01" }, { T, "stand_var_01_loop_ped_00" }, 0.040, 0.225, -4.75, 0, true },
	{ "HOLDING EACH OTHER", { T, "stand_var_02_loop_ped_01" }, { T, "stand_var_02_loop_ped_00" }, -0.026, 0.244, -176.0, 75 },
	{ "HAND IN HAND", { T, "stand_var_04_idle_ped_01", nil, 17.2, 12.1, 13.3 }, { T, "stand_var_04_idle_ped_00", nil, 17.2, 12.1, 13.3 }, 0.020, 0.504, -174.4, 75 },
	{ "HUG", { N .. "interaction@prototype@close_goodbye@warm-embrace@generic@stand@1m_1f", "action_ped_00", nil, 7.87, 4.4, 5.6 }, { N .. "interaction@prototype@close_goodbye@warm-embrace@generic@stand@1m_1f", "action_ped_01", nil, 7.87, 4.4, 5.6 }, 0.001, 0.635, 180.0, 65, true },
	{ "FOREHEAD KISS", { T, "stand_var_02_idle_ped_01", nil, 17.17, 9.5, 11.1 }, { T, "stand_var_02_idle_ped_00", nil, 17.17, 9.5, 11.1 }, -0.026, 0.244, -176.0, -70, true },
	{ "ARMS CROSSED", FREE[1][2], FREE[1][3], 0.673, 0.095, 16, 8 },
	{ "ARMS CROSSED 2", FREE[2][2], FREE[2][3], 0.713, 0.100, 16, 8 },
	{ "SHOWING OFF", FREE[4][2], FREE[4][3], -0.772, 0.109, -16, -8 },
	{ "INFLUENCERS", FREE[5][2], FREE[5][3], 0.654, 0.092, 16, -62 },
	{ "TOUGH", FREE[7][2], FREE[7][3], 0.663, 0.093, 16, 8 },
	{ "SMART", FREE[8][2], FREE[8][3], 0.614, 0.086, 16, 8 },
}
-- how thick the body is around those places
local R_PELVIS, R_CHEST, R_HEAD, R_THIGH, R_KNEE, R_HEEL, R_HAND = 0.13, 0.13, 0.11, 0.085, 0.065, 0.10, 0.035
local SEAT = 0.11                      -- from the middle of the hips down to what one sits on

-- ===== vectors: { x, y, z } =====
local function add(a, b, k) k = k or 1 return { a[1] + b[1] * k, a[2] + b[2] * k, a[3] + b[3] * k } end
local function dot(a, b) return a[1] * b[1] + a[2] * b[2] + a[3] * b[3] end
local function sub(a, b) return { a[1] - b[1], a[2] - b[2], a[3] - b[3] } end
local function len(a) return math.sqrt(dot(a, a)) end
local function unit(a) local l = len(a) if l < 1e-6 then return { 0, 0, 1 } end return { a[1] / l, a[2] / l, a[3] / l } end
local function cross(a, b) return { a[2] * b[3] - a[3] * b[2], a[3] * b[1] - a[1] * b[3], a[1] * b[2] - a[2] * b[1] } end
-- A person's own directions F: r right, f ahead, u up, o the middle. A place in them, in the world:
local function at(F, x, y, z) return add(add(add(F.o, F.r, x), F.f, y), F.u, z) end
local function coords(e)
	local x, y, z = nat("ENTITY::GET_ENTITY_COORDS", "h,b->v3", e, true)
	if type(x) ~= "number" then return nil end
	return { x, y, z }
end
local function bone(e, name)
	local i = nat("ENTITY::GET_ENTITY_BONE_INDEX_BY_NAME", "h,u32->i32", e, J(name))
	if type(i) ~= "number" or i < 0 then return nil end
	local x, y, z = nat("ENTITY::GET_WORLD_POSITION_OF_ENTITY_BONE", "h,i32->v3", e, i)
	if type(x) ~= "number" then return nil end
	return { x, y, z }
end

-- ===== rays =====
local VEHICLES, WORLD = 2, 1 + 16
local r_hit, r_end, r_nrm, r_ent = buffer.create(64), buffer.create(64), buffer.create(64), buffer.create(16)
local me = nil
local rays = 0
local function ray(a, b, what)         -- the place it hits, and what
	rays = rays + 1
	local id = nat("SHAPETEST::START_EXPENSIVE_SYNCHRONOUS_SHAPE_TEST_LOS_PROBE", "v3,v3,i32,h,i32->i32", a[1], a[2], a[3], b[1], b[2], b[3], what, me, 4)
	if type(id) ~= "number" or id == 0 then return nil end
	buffer.fill(r_hit, 0, 0) buffer.fill(r_ent, 0, 0)
	nat("SHAPETEST::GET_SHAPE_TEST_RESULT", "i32,buf,buf,buf,buf,b->i32", id, r_hit, r_end, r_nrm, r_ent, false)
	if buffer.readi32(r_hit, 0) == 0 then return nil end
	return { buffer.readf32(r_end, 0), buffer.readf32(r_end, 4), buffer.readf32(r_end, 8) }, buffer.readstring(r_ent, 0, 16)
end
local function ground(p, up, down)     -- the height of the floor under a place
	local h = ray({ p[1], p[2], p[3] + (up or 0.6) }, { p[1], p[2], p[3] - (down or 1.6) }, WORLD)
	if h == nil then return nil end
	return h[3]
end

-- ===== a vehicle, felt out =====
-- V: { h, o, r, f, u, lo, hi (its box, in its own directions), bike }
local d_lo, d_hi = buffer.create(64), buffer.create(64)
local function look_at(h)
	local function off(x, y, z) local a, b, c = nat("ENTITY::GET_OFFSET_FROM_ENTITY_IN_WORLD_COORDS", "h,v3->v3", h, x, y, z) if type(a) ~= "number" then return nil end return { a, b, c } end
	local o, r, f, u = off(0, 0, 0), off(1, 0, 0), off(0, 1, 0), off(0, 0, 1)
	if not (o and r and f and u) then return nil end
	local V = { h = h, o = o, r = unit(sub(r, o)), f = unit(sub(f, o)), u = unit(sub(u, o)) }
	buffer.fill(d_lo, 0, 0) buffer.fill(d_hi, 0, 0)
	nat("MISC::GET_MODEL_DIMENSIONS", "u64,buf,buf->", nat("ENTITY::GET_ENTITY_MODEL", "h->u64", h), d_lo, d_hi)
	V.lo = { buffer.readf32(d_lo, 0), buffer.readf32(d_lo, 4), buffer.readf32(d_lo, 8) }
	V.hi = { buffer.readf32(d_hi, 0), buffer.readf32(d_hi, 4), buffer.readf32(d_hi, 8) }
	for i = 1, 3 do local s = V.hi[i] - V.lo[i] if s ~= s or s < 0.2 or s > 40 then V.lo, V.hi = { -1.2, -3, -0.8 }, { 1.2, 3, 1.4 } V.guess = true break end end
	V.bike = V.hi[1] - V.lo[1] < 1.25 and V.hi[2] - V.lo[2] < 3.2
	return V
end
local SIDES = { front = { 0, 1 }, rear = { 0, -1 }, right = { 1, 0 }, left = { -1, 0 } }
-- The body as places with a thickness: hips, thighs, knees, heels, chest, head, hands
local function flesh(B)
	local p, c, hd, lh, rh, lk, rk, lf, rf = B[1], B[2], B[3], B[4], B[5], B[6], B[7], B[8], B[9]
	local out = { hips = p, chest = c, head = hd, list = {} }
	local function put(kind, x, y, z, r) table.insert(out.list, { kind = kind, x = x, y = y, z = z, r = r }) end
	put("hips", p[1] - 0.10, p[2], p[3], R_PELVIS) put("hips", p[1] + 0.10, p[2], p[3], R_PELVIS)
	put("chest", c[1] - 0.12, c[2], c[3], R_CHEST) put("chest", c[1] + 0.12, c[2], c[3], R_CHEST)
	put("head", hd[1], hd[2], hd[3] + 0.04, R_HEAD)
	for s, k in ipairs({ lk, rk }) do
		local x = p[1] + (s * 2 - 3) * 0.09
		for _, t in ipairs({ 0.35, 0.68 }) do put("thigh", x + (k[1] - x) * t, p[2] + (k[2] - p[2]) * t, p[3] - 0.04 + (k[3] - p[3] + 0.04) * t, R_THIGH) end
		put("knee", k[1], k[2], k[3], R_KNEE)
	end
	put("foot", lf[1], lf[2], lf[3], R_HEEL) put("foot", rf[1], rf[2], rf[3], R_HEEL)
	put("hand", lh[1], lh[2], lh[3], R_HAND) put("hand", rh[1], rh[2], rh[3], R_HAND)
	return out
end
-- Is there room for a person here, apart from the vehicle itself?
local function room(V, F, B, low, high)
	-- from the vehicle outwards: a wall may start right in front of them
	local from, away = B.hips[2] < 0 and -0.6 or 0.7, B.hips[2] < 0 and 0.5 or -0.4
	for _, z in ipairs({ low, high }) do
		if ray(at(F, 0, from, z), at(F, 0, away, z), WORLD) ~= nil then return false end
	end
	for _, z in ipairs({ low, high }) do
		for _, d in ipairs({ { 0.42, 0.12 }, { -0.42, 0.12 }, { 0, 0.55 } }) do
			local hit, who = ray(at(F, 0, 0.05, z), at(F, d[1], d[2], z), WORLD + VEHICLES)
			if hit ~= nil and not same(who, V.h) then return false end
		end
	end
	return ray(at(F, 0, 0, low), at(F, 0, 0, high + 0.35), WORLD) == nil
end
-- Thin things that stick out (a handlebar, a mirror, a rack) slip between the places felt from outside. So: sideways through the back, the hips and the head,
-- 5 cm and more under the skin on the side of the vehicle.
local function clear(V, F, B, facing)
	local side = facing and 1 or -1
	for _, part in ipairs({ { B.hips, R_PELVIS, 0.2 }, { B.chest, R_CHEST, 0.22 }, { B.head, R_HEAD, 0.09 } }) do
		local p, r, w = part[1], part[2], part[3]
		for _, y in ipairs({ side * (r - 0.05), 0 }) do
			for z = -r + 0.05, r - 0.05 + 1e-6, 0.03 do
				local hit, who = ray(at(F, p[1] - w, p[2] + y, p[3] + z), at(F, p[1] + w, p[2] + y, p[3] + z), VEHICLES)
				if hit ~= nil and same(who, V.h) then return false end
			end
		end
	end
	return true
end
local function spots(from, to, step) local t, x = {}, from while x <= to + 1e-6 do table.insert(t, x) x = x + step end return t end
-- Standing people stand upright, however the car stands.
local function upright(V, side)
	local s = SIDES[side]
	local out = add({ V.r[1] * s[1], V.r[2] * s[1], V.r[3] * s[1] }, V.f, s[2])
	out = unit({ out[1], out[2], 0 })
	return out, { out[2], -out[1], 0 }
end

-- Standing with the back to it, or facing it with the arms on top.
-- plan: the places along the vehicle to try. stand: one of them, better than best or not.
local function plan(V, side)
	if side == "front" or side == "rear" then return V.bike and {} or { 0, 0.25, -0.25, 0.4, -0.4 } end
	local l = V.hi[2] - V.lo[2]
	return V.bike and spots(V.lo[2] + l * 0.2, V.hi[2] - l * 0.4, 0.08) or spots(V.lo[2] + l * 0.12, V.hi[2] - l * 0.12, 0.2)
end
local function stand(V, fit, side, sole, a, best)
	local B = flesh(fit.body)
	local facing = fit.how == "roof"
	local out, right = upright(V, side)
	local reach = side == "front" and V.hi[2] or side == "rear" and -V.lo[2] or side == "right" and V.hi[1] or -V.lo[1]
	do
		local mid = V.o
		if side == "front" or side == "rear" then mid = add(mid, V.r, a) else mid = add(mid, V.f, a) end
		local far = add(mid, out, reach + 0.55)
		local g = ground(far, 1.2, 2.6)
		for pass = 1, 2 do
			if g == nil then break end
			local F = { r = right, f = out, u = { 0, 0, 1 }, o = { mid[1], mid[2], g + sole - fit.foot } }
			if facing then F.f = { -out[1], -out[2], 0 } F.r = { -right[1], -right[2], 0 } end
			local need, met = nil, {}
			for i, b in ipairs(B.list) do
				-- how far out the metal is at this height
				local z, x = b.z, b.x
				local s = nil
				for _, k in ipairs(b.r >= 0.08 and { 0, -0.65, 0.65 } or { 0 }) do      -- the body is round: its middle, and a little under and over that
					local p = at(F, x, 0, z + k * b.r)
					local hit, who = ray(add(p, out, reach + 1.2), add(p, out, -0.2), VEHICLES)
					if hit ~= nil and same(who, V.h) then
						local d = dot(sub(hit, F.o), out) - (k ~= 0 and 0.24 * b.r or 0)
						s = max(s or -9, d)
					end
				end
				if s ~= nil then
					met[i] = s
					local n = facing and s + b.y + b.r or s - b.y + b.r
					if not (facing and b.kind == "hand") and (need == nil or n > need) then need = n end
				end
			end
			if need == nil then break end
			local ok, gap = true, 9
			if facing then      -- step back until the hands lie on top
				local try = nil
				for back = 0, 0.24, 0.04 do
					local worst = 0
					for _, b in ipairs(B.list) do if b.kind == "hand" then
						local p = add(at(F, b.x, b.y, 0), out, need + back)
						local top, who = ray(add(p, { 0, 0, 1 }, b.z + 0.7), add(p, { 0, 0, 1 }, b.z - 0.35), VEHICLES)
						local d = 9
						if top ~= nil and same(who, V.h) then d = abs((p[3] + b.z - b.r) - top[3]) end
						worst = max(worst, d)
					end end
					if worst <= 0.045 and (try == nil or worst < try.w - 0.01) then try = { b = back, w = worst } end
				end
				if try == nil then ok = false else need, gap = need + try.b, try.w end
			else
				local hips, sides = 9, { 9, 9 }
				for i, b in ipairs(B.list) do if met[i] ~= nil and (b.kind == "hips" or b.kind == "chest" or b.kind == "thigh") then
					local d = need + b.y - b.r - met[i]
					gap = min(gap, d)
					if b.kind ~= "chest" then hips = min(hips, d) end
					local k = b.x < (b.kind == "chest" and B.chest[1] or B.hips[1]) and 1 or 2
					sides[k] = min(sides[k], d)
				end end
				ok = gap <= 0.04 and hips <= 0.07 and sides[1] <= 0.06 and sides[2] <= 0.06      -- something behind both sides of the back, not a corner or a gap
			end
			if not ok then break end
			F.o = add(F.o, out, need)
			local g2 = ground(F.o, 0.4, 1.6)
			local f1, f2 = B.list[#B.list - 3], B.list[#B.list - 2]
			local gl, gr = ground(at(F, f1.x, f1.y, 0), 0.4, 1.6), ground(at(F, f2.x, f2.y, 0), 0.4, 1.6)
			if g2 == nil or gl == nil or gr == nil or abs(gl - gr) > 0.10 then break end
			local low = (gl + gr) / 2
			if abs(low - g) > 0.015 and pass == 1 then g = low      -- the floor is not level: once more with the right height
			else
				if abs(low - g) > 0.03 then break end
				-- in reach of the middle of the vehicle's side, and nothing in the way
				local score = gap + abs(a) * (V.bike and 0.02 or 0.012)
				if (best == nil or score < best.score) and clear(V, F, B, facing) and room(V, F, B, -0.3, 0.55) then best = { F = F, score = score, gap = gap, side = side } end
				break
			end
		end
	end
	return best
end

-- Sitting or lying on it: the body is lowered onto the shape from above.
local TILT = { sit = { 0 }, lie = { 0, -0.06, 0.06, -0.12, 0.12 } }
-- First the shape under the pose (shared by all poses on that side), then: one row of places at a time.
local function rest(V, fit, side, jobs, take)
	local B = flesh(fit.body)
	local s = SIDES[side]
	local out = unit(add({ V.r[1] * s[1], V.r[2] * s[1], V.r[3] * s[1] }, V.f, s[2]))
	local right = cross(out, V.u)
	if V.u[3] < 0.94 then return nil end      -- it lies on its side, or on a steep hill
	local lie = string.find(fit.name, "SITTING") == nil
	local edge = side == "front" and V.hi[2] or side == "rear" and -V.lo[2] or side == "right" and V.hi[1] or -V.lo[1]
	V.tops = V.tops or {}
	V.tops[side] = V.tops[side] or {}
	local tops = V.tops[side]
	local base = { r = right, f = out, u = V.u, o = V.o }
	local function top(x, y)      -- the height of the vehicle there, felt once per 5 cm
		local ix, iy = floor(x / 0.05 + 0.5), floor(y / 0.05 + 0.5)
		local k = ix * 1000 + iy
		if tops[k] == nil then
			local hit, who = ray(at(base, ix * 0.05, iy * 0.05, V.hi[3] + 0.6), at(base, ix * 0.05, iy * 0.05, V.lo[3]), VEHICLES)
			tops[k] = hit ~= nil and same(who, V.h) and dot(sub(hit, V.o), V.u) or false
		end
		return tops[k]
	end
	local middle = V.bike and spots(V.lo[2] + (V.hi[2] - V.lo[2]) * 0.2, V.hi[2] - (V.hi[2] - V.lo[2]) * 0.35, 0.1) or { 0 }
	if side == "front" or side == "rear" then middle = { 0 } end
	for _, m in ipairs(middle) do
		-- sideways along the vehicle, for a seat
		local shift = (side == "right" and -m) or (side == "left" and m) or 0
		for y0 = edge, max(edge - (lie and 2.4 or 1.4), -0.4), -0.05 do table.insert(jobs, function()
			local best = take()
			for _, tilt in ipairs(lie and TILT.lie or TILT.sit) do
				local ct, st = cos(tilt), sin(tilt)
				local z, pts, free = nil, {}, {}      -- free: feet with nothing of the vehicle under them
				for i, b in ipairs(B.list) do
					local y, h = b.y * ct - b.z * st, b.y * st + b.z * ct
					local r = b.kind == "hips" and SEAT or b.kind == "foot" and 0.085 or b.r
					local t = top(shift + b.x, y0 + y)
					if r >= 0.1 then for _, k in ipairs({ -0.65, 0.65 }) do      -- the body is round
						local t2 = top(shift + b.x, y0 + y + k * r)
						if t2 then t = max(t or -9, t2 - 0.24 * r) end
					end end
					pts[i] = { k = b.kind, t = t, h = h, r = r, y = y, x = b.x }
					if t then z = max(z or -9, t - h + r) end
				end
				if z ~= nil then
					local hips, chest, head, score, feet = 0, 0, 0, 0, 0
					for _, p in ipairs(pts) do
						local d = p.t and z + p.h - p.r - p.t or 9
						if p.k == "hips" then hips = max(hips, d)
						elseif p.k == "chest" then chest = max(chest, d)
						elseif p.k == "head" then head = max(head, d)
						-- a foot rests on something
						elseif p.k == "foot" and p.t and d > 0.09 then
							if fit.hang then table.insert(free, p) else feet = max(feet, d) end
						elseif p.k == "foot" and not p.t and fit.hang then table.insert(free, p)
						elseif p.k == "foot" and not p.t and not fit.hang then feet = 9 end
					end
					local ok = hips <= 0.03 and feet <= 0.09
					if lie then ok = ok and chest <= 0.06 and head <= 0.14 and feet <= 0.09 else
						-- there must be a seat, not a rail: something under the back of the hips as well, and not too steep
						local t0, t1 = top(shift, y0 + B.hips[2] - 0.10), top(shift, y0 + B.hips[2] + 0.05)
						ok = ok and t0 and t1 and abs(t0 - t1) < 0.06
					end
					if ok then
						score = hips + chest * (lie and 1 or 0) + head * (lie and 0.5 or 0) + abs(tilt) * 0.3 + abs(m) * 0.03
						if best == nil or score < best.score - 0.002 then
							local F = { r = right, f = add({ out[1] * ct, out[2] * ct, out[3] * ct }, V.u, st), u = add({ V.u[1] * ct, V.u[2] * ct, V.u[3] * ct }, out, -st) }
							F.o = at(base, shift, y0, z)
							local g = ground(F.o, 0.1, 3)
							for _, p in ipairs(free) do      -- those must stand on the ground: feet in the air look wrong
								local foot = at(base, shift + p.x, y0 + p.y, z + p.h - p.r)
								local under = ground(foot, 0.3, 0.3)
								if under == nil or abs(foot[3] - under) > 0.06 then g = nil end
							end
							if g ~= nil and F.o[3] - g > 0.35 and F.o[3] - g < 1.75 and ray(at(F, 0, 0, 0.35), at(F, 0, 0, 1.15), WORLD) == nil then
								best = { F = F, score = score, gap = hips, side = side, feet = feet }
							end
						end
					end
				end
			end
			take(best)
		end) end
	end
end
for _, f in ipairs(FITS) do if f[3] == "trunk_sit" then f.hang = true end end

-- Everything that fits this vehicle, best place of each. As a list of small jobs, a few a frame; the last one hands the result over.
local function search(V, col, from, sole)
	local found, jobs = {}, {}
	for _, f in ipairs(FITS) do
		if (f[5] == "bike") == V.bike then
			local B = BODY[f[3]][col]
			local fit = { name = f[1], how = f[2], body = B[3], hang = f.hang, foot = min(B[3][8][3], B[3][9][3]) }
			local got = {}
			for _, side in ipairs(f[4]) do
				if fit.how == "rest" then rest(V, fit, side, jobs, function(b) if b ~= nil then got[side] = b end return got[side] end)
				else for _, a in ipairs(plan(V, side)) do table.insert(jobs, function() got[side] = stand(V, fit, side, sole, a, got[side]) end) end end
			end
			table.insert(jobs, function()
				local best = nil
				for _, side in ipairs(f[4]) do
					local g = got[side]
					if g ~= nil then
						local far = len(sub(g.F.o, from))
						if best == nil or far < best.far then best = g best.far = far end      -- the side you stand at
					end
				end
				for _, o in ipairs(found) do if o.how == "roof" and fit.how == "roof" then return end end
				if best ~= nil then
					best.name, best.how, best.set, best.clip, best.body, best.V = fit.name, fit.how, B[1], B[2], B[3], V
					table.insert(found, best)
				end
			end)
		end
	end
	return jobs, found
end

-- ===== buttons =====
local UP, DOWN, CIRCLE, SQUARE, L1, R1, R2, L3, R3 = 1, 2, 32, 64, 256, 512, 2048, 4096, 8192
local raw, raw_at, now, rx, ry = 0, -9, 0, 0, 0
local sony = false      -- pad-raw has a PlayStation pad: it also reports "nothing held" once a second without one
if vise.events and vise.events.on then
	pcall(vise.events.on, "pad.raw", function(e)
		if type(e) ~= "table" then return end
		raw, raw_at, rx, ry = tonumber(e.b) or 0, now, (tonumber(e.x) or 0) / 127, (tonumber(e.y) or 0) / 127
		if raw ~= 0 or rx ~= 0 or ry ~= 0 then sony = true end
	end)
end
local key = vise.input and vise.input.is_key_down
local function vk(k) if key then local ok, v = pcall(key, k) return ok and v == true end return false end
local KEYS = { [UP] = 0x26, [DOWN] = 0x28, [CIRCLE] = 0x08, [SQUARE] = 0x50, [L1] = 0x51, [R1] = 0x45, [R2] = 0x01, [L3] = 0x5A, [R3] = 0x58 }      -- arrows up and down, Backspace, P, Q, E, left mouse button, Z, X
-- An Xbox pad (or no pad-raw.asi): the mod loader's own reading, only as long as pad-raw never told of a button or stick.
local pad_down, pad_axis = vise.input and vise.input.pad_is_down, vise.input and vise.input.pad_axis
local XBOX = { [UP] = "DPAD_UP", [DOWN] = "DPAD_DOWN", [CIRCLE] = "B", [SQUARE] = "X", [L1] = "LB", [R1] = "RB", [R2] = "RT", [L3] = "LS", [R3] = "RS" }
local function xb(b) if not sony and pad_down and b then local ok, v = pcall(pad_down, b) return ok and v == true end return false end
local function axis(a) if not sony and pad_axis then local ok, v = pcall(pad_axis, a) if ok and type(v) == "number" then return v end end return 0 end
local function held(bit) return (now - raw_at < 3 and bit32.band(raw, bit) ~= 0) or xb(XBOX[bit]) or vk(KEYS[bit]) end
local before = {}
local function tapped(bit) local h, b = held(bit), before[bit] before[bit] = h return h and b == false end
local function names(t) local o = {} for _, n in ipairs(t) do table.insert(o, type(n) == "number" and n or J(n)) end return o end
local WALK = { x = names({ "INPUT_MOVE_LR", "INPUT_FRONTEND_AXIS_X", "INPUT_SCRIPT_LEFT_AXIS_X" }), y = names({ "INPUT_MOVE_UD", "INPUT_FRONTEND_AXIS_Y", "INPUT_SCRIPT_LEFT_AXIS_Y" }) }
local function stick(list)
	local best = 0
	for _, a in ipairs(list) do local v = nat("PAD::GET_CONTROL_NORMAL", "i32,u32->f32", 0, a) if type(v) == "number" and abs(v) > abs(best) then best = v end end
	if abs(best) < 0.15 then return 0 end
	return best * abs(best)
end
-- What the game and the phone would do with these buttons themselves. The controller is read directly, so blocking them here takes nothing from us.
local SQUARES = { 0x0DFBE25B, 0x207C4592, 0x26A18F47, 0x28CA46BF, 0x39336A4F, 0x424BD2D2, 0x44CD301B, 0x4AF4D473, 0x6C1D0DCA, 0x71D60860, 0x7B247722, 0x7F8D09B8, 0x83809060, 0x9FB6CB2D, 0xA9F2F468, 0xAB8C1145, 0xB2F377E8, 0xC2B9058A, 0xC70BFBB8, 0xE30CD707, 0xE3BF959B, 0xEA150E72, 0xFBD7B3E6, 0xFEDBB790 }
local QUIET = names({ "INPUT_FRONTEND_LEFT", "INPUT_FRONTEND_RIGHT", "INPUT_FRONTEND_UP", "INPUT_FRONTEND_DOWN", "INPUT_SCRIPT_PAD_LEFT", "INPUT_SCRIPT_PAD_RIGHT", "INPUT_SCRIPT_PAD_UP", "INPUT_SCRIPT_PAD_DOWN",
	"INPUT_CELLPHONE_LEFT", "INPUT_CELLPHONE_RIGHT", "INPUT_CELLPHONE_UP", "INPUT_CELLPHONE_DOWN", "INPUT_SNIPER_ZOOM_IN_SECONDARY", "INPUT_SNIPER_ZOOM_OUT_SECONDARY", 0xF72F6DE8, 0xDEB34313, 0x548B5C3F, 0x0F39B3D4,
	"INPUT_LOOK_LR", "INPUT_LOOK_UD", "INPUT_FRONTEND_RS", "INPUT_FRONTEND_LS", "INPUT_FRONTEND_LB", "INPUT_FRONTEND_RB", 0xAD7FCC5B, 0x65F9EC5B, 0xCBD5B26E, 0xE885EF16, 0xE624C062, 0x110AD1D2, 0x17BEC168, 0x91E9231C })
local function quiet(list) for _, a in ipairs(list) do nat("PAD::DISABLE_CONTROL_ACTION", "i32,u32,b->", 0, a, false) end end
-- With the phone gone these would be a punch and a dodge.
local OWN = { 0x07B8BEAF, 0x07CE1E61, 0x0D1CAC3E, 0x2277FAE9, 0x462CDB2C, 0x53296B75, 0x80C76958, 0x8440EEED, 0x8CC9CD42, 0x931F4D4D, 0x9469BE68, 0xC64F875D, 0xCBA22A8F,
	0x0522B243, 0x0AE69619, 0x20A15217, 0x308588E6, 0x3B24C470, 0x4E42696E, 0x514CDF47, 0x5B48F938, 0x6340FADA, 0x8E90C7BB, 0xB006F331, 0xB28318C0, 0xB872A5B8, 0xBD4D8186, 0xCFD5FC77, 0xD10A3A36, 0xDB096B85, 0xE2473BF0, 0xE9094BA0, 0xF1142FE4 }

-- ===== the shoot =====
local S = nil           -- { me, col, list, i, pose, cam, p, yaw, pitch, fov, home, ... }
local caption, caption_for, hint_for = "", 0, 0
local clip_buffer = buffer.create(0xA0)
local function play(who, set, clip, from, blend, loop, legs)
	local b = clip_buffer
	buffer.fill(b, 0, 0)
	buffer.writeu32(b, 0x08, J(set)) buffer.writeu32(b, 0x0C, J(clip))
	buffer.writef32(b, 0x10, from) buffer.writef32(b, 0x14, 1) buffer.writef32(b, 0x18, 1)
	buffer.writef32(b, 0x20, blend) buffer.writef32(b, 0x24, 0.2) buffer.writei32(b, 0x28, -1)
	if loop then buffer.writeu32(b, 0x38, 1) end
	if not legs then buffer.writeu32(b, 0x48, 1) end      -- sitting or lying: the game must not pull the feet down to the floor
	buffer.writei32(b, 0x50, -1)
	nat("TASK::PLAY_ENTITY_SCRIPTED_ANIM", "h,sbuf->", who, b)
end
local function delete_ped(h)
	if not valid(h) then return end
	nat("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", h, true, true)
	local b = buffer.create(16)
	buffer.writestring(b, 0, h, 16)
	nat("PED::DELETE_PED", "buf->", b)
end
local people = buffer.create(64)
local function nearby()
	local found = {}
	buffer.fill(people, 0, 0)
	nat("PED::GET_PED_NEARBY_PEDS", "h,buf,i32->", me, people, -1)
	local a = buffer.readu32(people, 4) * 4294967296 + buffer.readu32(people, 0)
	if a < 65536 then return found end
	local head = vise.memory.read(a, 48)
	local n = head and buffer.readu32(head, 16) or 0
	if n < 1 or n > 256 then return found end
	local items = vise.memory.read(a + 40, n * 16)
	if items then for i = 0, n - 1 do
		local h = buffer.readstring(items, i * 16, 16)
		if valid(h) then table.insert(found, h) end
	end end
	return found
end
-- Somebody asked for who only comes when the shoot is over: taken away again. Each entry is one person; the first to come is the first that was asked for.
local late = {}
local function too_late(D) table.insert(late, { model = D.model, c = D.c, known = D.known, till = now + 8 }) end
local function sweep()
	if #late == 0 then return end
	local here = nearby()
	for i = #late, 1, -1 do
		local L, gone = late[i], false
		for _, h in ipairs(here) do
			if not L.known[tostring(h)] and valid(h) and string.upper(tostring(nat("ENTITY::GET_ENTITY_MODEL", "h->u64", h))) == string.upper(tostring(L.model)) then
				local c = coords(h)
				if c ~= nil and len(sub(c, L.c)) < 3 then
					for _, o in ipairs(late) do o.known[tostring(h)] = true end
					if S ~= nil then for _, o in ipairs({ S.double or false, S.other or false }) do if o then o.known[tostring(h)] = true end end end
					nat("ENTITY::SET_ENTITY_VISIBLE", "h,b->", h, false)
					delete_ped(h) gone = true say("somebody came too late: gone again") break
				end
			end
		end
		if gone or now > L.till then table.remove(late, i) end
	end
end
-- A double of the player in the same clothes, made out of sight. D: { step, h, coll, req, t }; step "ready" or "failed" at the end.
local function double_start(who)
	local D = { step = "making", t = now, known = {}, model = nat("ENTITY::GET_ENTITY_MODEL", "h->u64", who) }
	local c = coords(me)
	D.coll = nat("MISC::_REQUEST_OUTFIT_COLLECTION", "->i32")
	if type(D.coll) ~= "number" then D.coll = nil end
	if D.model == nil or c == nil or D.coll == nil or nat("MISC::_COPY_PED_OUTFIT_TO_COLLECTION", "h,i32->b", who, D.coll) ~= true then D.step = "failed" say("no double: the clothes can't be read") return D end
	D.known[tostring(me)], D.known[tostring(who)] = true, true
	for _, h in ipairs(nearby()) do D.known[tostring(h)] = true end
	D.c = c
	if nat("VISE::_CREATE_PED", "u64,v3,f32->i32", D.model, c[1], c[2], c[3] + 0.6, 0.0) ~= 1 then D.step = "failed" say("no double: the game refused to make one") end
	return D
end
local function double_tick(D)
	if D.step == "making" then
		for _, h in ipairs(nearby()) do
			if not D.known[tostring(h)] and string.upper(tostring(nat("ENTITY::GET_ENTITY_MODEL", "h->u64", h))) == string.upper(tostring(D.model)) then
				local c = coords(h)
				if c ~= nil and len(sub(c, D.c)) < 3 then D.h = h break end
			end
		end
		if D.h == nil then
			if now - D.t > 4 then D.step = "failed" say("no double: it never came") end
			return
		end
		nat("ENTITY::SET_ENTITY_VISIBLE", "h,b->", D.h, false)
		nat("ENTITY::SET_ENTITY_AS_MISSION_ENTITY", "h,b,b->", D.h, true, true)
		nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", D.h, true)
		nat("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", D.h, false, false, false)
		nat("ENTITY::SET_ENTITY_INVINCIBLE", "h,b->", D.h, true)
		nat("PED::SET_BLOCKING_OF_NON_TEMPORARY_EVENTS", "h,b->", D.h, true)
		D.step, D.t = "dressing", now
		if nat("VISE::_LOAD_OUTFIT_COLLECTION", "i32->b", D.coll) ~= true then D.step = "failed" say("no double: the clothes won't load") end
	elseif D.step == "dressing" then
		D.req = D.req or nat("MISC::_GET_APPEARANCE_OF_OUTFIT_COLLECTION", "i32->h", D.coll)
		if D.req ~= nil and nat("MISC::_HAS_OUTFIT_REQUEST_LOADED", "h->b", D.req) == true then
			nat("INVENTORY::_APPLY_INVENTORY_ITEM_TO_PED", "h,h,b->b", D.h, D.req, false)
			D.step, D.t = "settling", now
		elseif now - D.t > 6 then D.step = "failed" say("no double: the clothes didn't load in time") end
	elseif D.step == "settling" and now - D.t > 0.35 then D.step = "ready" say("the double is dressed, %.1f s", now - S.began) end
end
local function double_end(D)
	if D.coll ~= nil then nat("MISC::_RELEASE_OUTFIT_COLLECTION", "i32->", D.coll) D.coll = nil end
	if D.h ~= nil then delete_ped(D.h) D.h = nil elseif D.step == "making" then too_late(D) end
end
-- What the player holds or carries is not hidden with them: the phone would hang in the air.
local SLOTS = { 0xE4B1CF68, 0xC9843C43, 0xE7D84DD3, 0x831E3BE5, 0x44E9A7F9, 0x6378D9B9 }      -- right hand, left hand, and four places on the back
local function hide(who, list, whose)
	nat("ENTITY::SET_ENTITY_VISIBLE", "h,b->", who, false)
	local held_now = { nat("ENTITY::_GET_ENTITY_ATTACHED_TO_PED_RIGHT_HAND", "h->h", who) or false, nat("ENTITY::_GET_ENTITY_ATTACHED_TO_PED_LEFT_HAND", "h->h", who) or false }
	for _, k in ipairs(SLOTS) do table.insert(held_now, nat("ENTITY::_GET_ENTITY_ATTACHED_AT_SLOT", "h,u32->h", who, k) or false) end
	for _, h in ipairs(held_now) do
		if valid(h) then
			if list[tostring(h)] == nil then say("hidden with the %s: model %s", whose, tostring(nat("ENTITY::GET_ENTITY_MODEL", "h->u64", h))) end
			list[tostring(h)] = h nat("ENTITY::SET_ENTITY_VISIBLE", "h,b->", h, false) end
	end
end
local function unseen() hide(S.me, S.unseen, "player") end
local function show_partner(s)      -- the real one is seen again, with what they hold
	if s.mate_unseen == nil then return end
	if valid(s.mate) then nat("ENTITY::SET_ENTITY_VISIBLE", "h,b->", s.mate, true) end
	for _, h in pairs(s.mate_unseen) do if valid(h) then nat("ENTITY::SET_ENTITY_VISIBLE", "h,b->", h, true) end end
	s.mate_unseen = nil
end
-- The partner when they are around: alive, seen, the other one of the two. While they are away the game keeps them at 4000, 4000, 2500, so the distance matters.
local function partner()
	local h = nat("PLAYER::_GET_PARTNER_PED", "->h")
	if not valid(h) or same(h, me) then return nil, "there is none" end
	local a, b = coords(me), coords(h)
	if a == nil or b == nil then return nil, "no place" end
	local away = len(sub(a, b))
	if away > 30 then return nil, string.format("%.0f m away", away) end
	if string.upper(tostring(nat("ENTITY::GET_ENTITY_MODEL", "h->u64", h))) == string.upper(tostring(nat("ENTITY::GET_ENTITY_MODEL", "h->u64", me))) then return nil, "looks like the player" end
	if nat("ENTITY::IS_ENTITY_DEAD", "h->b", h) == true or nat("PED::IS_PED_RAGDOLL", "h->b", h) == true then return nil, "is down" end
	if nat("ENTITY::IS_ENTITY_VISIBLE", "h->b", h) == false then return nil, "the game hides them" end
	say("the partner is %.1f m away and joins", away)
	return h
end
local function put(F, V)      -- fastens the person to the vehicle at this place, turned this way
	local o = sub(F.o, V.o)
	local function row(a) return dot(a, F.r), dot(a, F.f), dot(a, F.u) end
	local r00, r01, r02 = row(V.r)
	local r10, r11, r12 = row(V.f)
	local r20, r21, r22 = row(V.u)
	local ax, ay, az = math.asin(clamp(r21, -1, 1)), math.atan2(-r20, r22), math.atan2(-r01, r11)
	nat("ENTITY::ATTACH_ENTITY_TO_ENTITY", "h,h,i32,v3,v3,b,b,b,b,i32->", S.body, V.h, -1, dot(o, V.r), dot(o, V.f), dot(o, V.u), ax, ay, az, false, false, false, true, 2)
end
local function let_go()      -- off the vehicle, back on the feet at the place where it began
	if S.on then nat("ENTITY::DETACH_ENTITY", "h,b,b->", S.body, false, true) S.on = false
		if S.unseen ~= nil then nat("ENTITY::SET_ENTITY_COLLISION", "h,b,b,b->", S.body, false, false, false) end      -- a double never pushes anything
	 end
end
local function home()
	let_go()
	nat("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", S.body, S.home[1], S.home[2], S.home[3], false, false, false, 0.0)
	nat("ENTITY::SET_ENTITY_HEADING", "h,f32->", S.body, S.heading)
end
local function stop(why)
	if S == nil then return end
	local s = S
	pcall(function()
		if s.unseen ~= nil then
			if valid(s.me) then
				nat("ENTITY::SET_ENTITY_VISIBLE", "h,b->", s.me, true)
				nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", s.me, false)
				nat("ENTITY::SET_ENTITY_HEADING", "h,f32->", s.me, s.heading)
			end
			for _, h in pairs(s.unseen) do if valid(h) then nat("ENTITY::SET_ENTITY_VISIBLE", "h,b->", h, true) end end
		elseif s.riding == nil and valid(s.me) then
			nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", s.me, false)
			if s.pose ~= nil then
				local dead = nat("ENTITY::IS_ENTITY_DEAD", "h->b", s.me) == true or nat("PED::IS_PED_RAGDOLL", "h->b", s.me) == true
				if dead then let_go() else home() nat("TASK::CLEAR_PED_TASKS", "h,b,b->", s.me, true, false) end
			end
		end
	end)
	pcall(show_partner, s)
	if s.face ~= nil and same(s.body, s.me) and valid(s.me) then nat("PED::CLEAR_FACIAL_IDLE_ANIM_OVERRIDE", "h->", s.me) end
	if s.double ~= nil then pcall(double_end, s.double) end
	if s.other ~= nil then pcall(double_end, s.other) end
	S = nil
	if s.cam ~= nil then
		nat("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", false, false, 0, true, false, 0)
		nat("CAMERA::SET_CAM_ACTIVE", "i32,b->", s.cam, false)
		nat("CAMERA::DESTROY_CAM", "i32,b->", s.cam, false)
	end
	for d in pairs(s.asked) do nat("STREAMING::REMOVE_ANIM_DICT", "u32->", d) end
	SHARED.shoot = false
	caption_for = 0
	say("over: %s", why)
end
-- A picture of the pose from the front, with nothing between.
local function frame_it()
	local F, p = nil, S.poses[S.i]
	local c, f
	if S.riding ~= nil then
		local V = look_at(S.riding)
		c = coords(S.me)
		f = V and unit({ V.f[1] * 0.8 + V.r[1] * 0.6, V.f[2] * 0.8 + V.r[2] * 0.6, 0 }) or { 0, 1, 0 }
		c = add(c, { 0, 0, 1 }, 0.25)
	else
		F = p.F
		c, f = at(F, 0, 0, 0.35), F.f
		if p.how == "roof" then f = { -f[1], -f[2], 0 } end
		f = unit({ f[1], f[2], 0 })
	end
	local wish = S.riding ~= nil and 4.2 or p.two and 3.1 or p.how == "free" and 2.7 or 3.2
	local best = nil
	for _, turn in ipairs(p.two and { 0, 0.3, -0.3, 0.7, -0.7, 1.2, -1.2 } or { 0.35, -0.35, 0, 0.9, -0.9, 1.5, -1.5 }) do
		local d = { f[1] * cos(turn) - f[2] * sin(turn), f[1] * sin(turn) + f[2] * cos(turn), 0.10 }
		d = unit(d)
		local hit = ray(add(c, d, 0.3), add(c, d, wish + 0.3), WORLD + VEHICLES)
		local free = wish
		if hit ~= nil then free = len(sub(hit, c)) - 0.3 end
		if best == nil or free > best.free + 0.4 then best = { d = d, free = free } end
		if free >= wish then break end
	end
	S.p = add(c, best.d, max(0.7, best.free))
	local v = unit(sub(c, S.p))
	S.yaw, S.pitch = math.atan2(-v[1], v[2]), math.asin(clamp(v[3], -1, 1)) - 0.06
	S.around = coords(S.body)
end
-- Room for two: the one who plays stays where they are, the other needs level floor and nothing in between. If need be the pair is turned round, the camera with them.
local function room_for_two(p)
	if p.spot ~= nil then return p.spot ~= false end
	local c, t = S.home, p.two
	local floor_z = ground(c, 0.3, 1.8)
	p.spot = false
	if floor_z == nil then return false end
	for _, g in ipairs({ 0, 0.8, -0.8, 1.6, -1.6, 2.4, -2.4, math.pi }) do
		local a = S.heading + g - t.cam      -- the way Jason faces
		local k = S.col == 1 and 1 or -1
		local o = { c[1] + k * (t.x * cos(a) - t.y * sin(a)), c[2] + k * (t.x * sin(a) + t.y * cos(a)), c[3] }
		local z = ground(o, 0.3, 1.8)
		if z ~= nil and abs(z - floor_z) <= 0.12 then
			o[3] = c[3] + z - floor_z
			local way, fine = sub(o, c), true
			way = unit({ way[1], way[2], 0 })
			for _, up in ipairs({ -0.55, 0, 0.45 }) do
				if ray({ c[1], c[2], c[3] + up }, { o[1] + way[1] * 0.4, o[2] + way[2] * 0.4, o[3] + up }, WORLD + VEHICLES) ~= nil then fine = false break end
			end
			if fine then
				local h = S.heading + g
				p.spot = { o = o, h = S.col == 1 and a + t.turn or a, mine = S.col == 1 and a or a + t.turn, g = g }
				p.F = { o = { (c[1] + o[1]) / 2, (c[2] + o[2]) / 2, (c[3] + o[3]) / 2 }, f = { -sin(h), cos(h), 0 }, r = { cos(h), sin(h), 0 }, u = { 0, 0, 1 } }
				return true
			end
		end
	end
	say("%s: no room for two here", p.name)
	return false
end
local function next_pose(from)      -- the next one that has room, or nil
	for k = 1, #S.poses do
		local i = (from + k - 1) % #S.poses + 1
		if S.poses[i].two == nil or room_for_two(S.poses[i]) then return i end
	end
	return nil
end
local function act(p, blend)      -- the pose begins, for both in the same frame
	play(S.body, p.set, p.clip, p.from, blend, p.till == nil, true)
	if p.two then play(S.other.h, p.two.set, p.two.clip, p.two.from, blend, p.till == nil, true) end
end
local function show_pose(i)      -- a cut to the next pose: nobody is seen sliding there
	local p = S.poses[i]
	S.i, S.pose, S.t0, S.checks, S.shift = i, p, now, 0, { 0, 0, 0 }
	let_go()
	if p.how == "free" then
		home()
		nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", S.body, true)
		if p.two then
			local o, w = S.other.h, p.spot
			nat("ENTITY::SET_ENTITY_HEADING", "h,f32->", S.body, w.mine)
			nat("ENTITY::SET_ENTITY_COORDS_NO_OFFSET", "h,v3,b,b,b,f32->", o, w.o[1], w.o[2], w.o[3], false, false, false, 0.0)
			nat("ENTITY::SET_ENTITY_HEADING", "h,f32->", o, w.h)
		end
		act(p, 0)
	else
		nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", S.body, false)      -- it is fastened instead
		nat("ENTITY::SET_ENTITY_NO_COLLISION_ENTITY", "h,h,b->", S.body, p.V.h, false)
		play(S.body, p.set, p.clip, 0, 0, true, p.how ~= "rest")
		put(p.F, p.V)
		S.on = true
	end
	S.again = 0
	caption, caption_for = p.name .. "  " .. i .. "/" .. #S.poses, 2.6
	if S.other ~= nil and S.other.step == "ready" then nat("ENTITY::SET_ENTITY_VISIBLE", "h,b->", S.other.h, p.two ~= nil) end
	-- the camera stays where it is, unless the pose is somewhere else, turned round, or for one more or one fewer
	if S.place == nil or len(sub(S.place, p.F.o)) > (p.two and 0.5 or 0.8) or S.was_two ~= (p.two ~= nil) or (p.two and S.was_turned ~= p.spot.g) then frame_it() end
	S.place, S.was_two, S.was_turned = p.F.o, p.two ~= nil, p.two and p.spot.g
	say("pose %d of %d: %s%s", i, #S.poses, p.name, p.side and string.format(", %s, %.0f mm from touching", p.side, (p.gap or 0) * 1000) or "")
end
-- The real hips against where they should be. A wrong place is put right; one that can't be is taken out, so nobody is ever left hanging in the air.
local function check()
	local p = S.pose
	if S.riding ~= nil or p == nil or S.checks >= 4 or now - S.t0 < 0.06 + S.checks * 0.12 then return end
	S.checks = S.checks + 1
	if nat("ENTITY::IS_ENTITY_PLAYING_ANIM", "h,u32,u32,i32->b", S.body, J(p.set), J(p.clip), 1) ~= true then return end
	local real, head = bone(S.body, "skel_pelvis"), bone(S.body, "skel_head")
	if real == nil or head == nil then return end
	if p.how == "free" then return end
	local want, want_head = at(p.F, p.body[1][1], p.body[1][2], p.body[1][3]), at(p.F, p.body[3][1], p.body[3][2], p.body[3][3])
	local e = sub(want, real)
	local lean = len(sub(sub(want_head, want), sub(head, real)))
	for i, n in ipairs({ "skel_l_hand", "skel_r_hand" }) do      -- the hands show whether the body faces the right way; they move a little by themselves
		local h, b = bone(S.body, n), p.body[3 + i]
		if h ~= nil then lean = max(lean, len(sub(sub(at(p.F, b[1], b[2], b[3]), want), sub(h, real))) - 0.12) end
	end
	if S.checks <= 2 or len(e) > 0.03 then say("check %d: hips off by %.0f mm (up %.0f), upper body by %.0f mm", S.checks, len(e) * 1000, e[3] * 1000, lean * 1000) end
	if S.checks < 4 then
		if len(e) > 0.012 and len(e) < 0.25 then      -- further off means turned or a different pose: that can't be put right
			S.shift = add(S.shift, e)
			put({ o = add(p.F.o, S.shift), r = p.F.r, f = p.F.f, u = p.F.u }, p.V)
		end
	elseif len(e) > 0.06 or lean > 0.22 then
		say("%s doesn't sit right on this one, left out", p.name)
		table.remove(S.poses, S.i)
		show_pose(clamp(S.i, 1, #S.poses))
	end
end
local clean, loaded
function clean(p)      -- keeps the clips of a pose loaded
	local d = J(p.set)
	if not S.asked[d] then S.asked[d] = true nat("STREAMING::REQUEST_ANIM_DICT", "u32->", d) end
	if p.two then clean(p.two) end
end
function loaded(p) return nat("STREAMING::HAS_ANIM_DICT_LOADED", "u32->b", J(p.set)) == true and (p.two == nil or loaded(p.two)) end
-- the vehicle you stand at
local near = buffer.create(64)
local function beside()
	local c = coords(me)
	if c == nil then return nil end
	local seen, best = {}, nil
	local function try(h)
		if not valid(h) or seen[tostring(h)] then return end
		seen[tostring(h)] = true
		if (nat("ENTITY::GET_ENTITY_SPEED", "h->f32", h) or 0) > 0.3 or nat("ENTITY::IS_ENTITY_DEAD", "h->b", h) == true then return end
		local V = look_at(h)
		if V == nil then return end
		local d = sub(c, V.o)
		local x, y = abs(dot(d, V.r)), abs(dot(d, V.f))
		local ox, oy = max(0, x - max(V.hi[1], -V.lo[1])), max(0, y - max(V.hi[2], -V.lo[2]))
		V.away = math.sqrt(ox * ox + oy * oy)
		if V.away <= 3.5 and abs(d[3]) < 3 and (best == nil or V.away < best.away) then best = V end
	end
	buffer.fill(near, 0, 0)
	nat("PED::GET_PED_NEARBY_VEHICLES", "h,buf->", me, near)
	local a = buffer.readu32(near, 4) * 4294967296 + buffer.readu32(near, 0)
	if a >= 65536 then
		local head = vise.memory.read(a, 48)
		local n = head and buffer.readu32(head, 16) or 0
		if n > 0 and n <= 256 then
			local items = vise.memory.read(a + 40, n * 16)
			if items then for i = 0, min(n, 24) - 1 do try(buffer.readstring(items, i * 16, 16)) end end
		end
	end
	return best
end
local function start(riding)
	local c = coords(me)
	if c == nil then return end
	before = {}
	local col = nat("PED::IS_PED_MALE", "h->b", me) == false and 2 or 1
	S = { me = me, body = me, col = col, poses = {}, i = 1, asked = {}, home = c, heading = nat("ENTITY::GET_ENTITY_HEADING", "h->f32", me) or 0, fov = 48, began = now, riding = riding, health = nat("ENTITY::GET_ENTITY_HEALTH", "h->i32", me) }
	SHARED.shoot = true      -- the vehicle camera keeps off while this is on
	local cam = nat("CAMERA::CREATE_CAMERA_WITH_PARAMS", "u32,v3,v3,f32,b,i32->i32", J("DEFAULT_SCRIPTED_CAMERA"), c[1], c[2], c[3] + 1, 0.0, 0.0, 0.0, S.fov, true, 2)
	if type(cam) ~= "number" or cam == 0 then return stop("no camera") end
	S.cam = cam
	nat("CAMERA::SET_CAM_NEAR_CLIP", "i32,f32->", cam, 0.05)
	if riding ~= nil then
		S.poses = { { name = "AS YOU SIT", how = "ride" } }
		S.ready = true
		say("started, sitting in or on a vehicle")
		return frame_it()
	end
	local h = S.heading
	local F = { o = c, f = { -sin(h), cos(h), 0 }, r = { cos(h), sin(h), 0 }, u = { 0, 0, 1 } }
	for _, f in ipairs(FREE) do
		local x = f[col + 1]
		local p = { name = col == 2 and f[4] or f[1], how = "free", set = x[1], clip = x[2], F = F, from = 0 }
		if x[5] ~= nil then p.from, p.till = x[5] / x[4], x[6] - x[5] end
		table.insert(S.poses, p)
	end
	for _, p in ipairs(S.poses) do clean(p) end
	S.solo = S.poses
	S.double = double_start(me)
	local why
	S.mate, why = partner()
	if S.mate ~= nil then
		S.duo, S.with = {}, true      -- with the partner unless they are sent away
		for _, q in ipairs(PAIRS) do
			local m, o = q[col + 1], q[4 - col]
			local p = { name = q[1], how = "free", set = m[1], clip = m[2], F = F, from = 0, keep = q[8],
				two = { set = o[1], clip = o[2], from = 0, x = q[4], y = q[5], turn = math.rad(q[6]), cam = math.rad(q[7]) } }
			if m[5] ~= nil then
				p.from, p.till = m[5] / m[4], math.min(m[6] - m[5], o[6] - o[5])
				p.two.from = o[5] / o[4]
			end
			clean(p)
			table.insert(S.duo, p)
		end
	else say("no partner in this one: %s", why) end
	-- how high the ankles are over the floor, in these shoes
	local floor_z, l, r = ground(c, 0.3, 1.6), bone(me, "skel_l_foot"), bone(me, "skel_r_foot")
	local sole = 0.085
	if floor_z ~= nil and l ~= nil and r ~= nil then sole = clamp(min(l[3], r[3]) - floor_z, 0.06, 0.13) end
	local V = beside()
	if V ~= nil then
		S.V = V
		say("a %s %.1f m away, %.2f x %.2f x %.2f m%s, ankles at %.3f m", V.bike and "bike" or "vehicle", V.away, V.hi[1] - V.lo[1], V.hi[2] - V.lo[2], V.hi[3] - V.lo[3], V.guess and " (guessed)" or "", sole)
		rays = 0
		S.search, S.found = search(V, col, c, sole)
		S.job = 0
	else say("no vehicle near, %d poses", #S.poses) end
end
local shot = nil
local function own_photo()      -- only when the phone put itself away: the same call the phone uses
	if shot ~= nil then return end
	say("own photo: %s", tostring(nat("GRAPHICS::BEGIN_TAKE_HIGH_QUALITY_PHOTO", "->b")))
	shot = { t = now, step = 1 }
end
local function photo_tick()
	if shot == nil then return end
	if shot.step == 1 then
		local s = nat("GRAPHICS::GET_STATUS_OF_TAKE_HIGH_QUALITY_PHOTO", "->i32")
		if s == 0 then shot.step = 2 say("saving: %s", tostring(nat("GRAPHICS::SAVE_HIGH_QUALITY_PHOTO", "->b")))
		elseif s == 2 or now - shot.t > 6 then say("the photo failed (%s)", tostring(s)) caption, caption_for = "THAT PHOTO DIDN'T WORK", 2 shot = nil end
	else
		local s = nat("GRAPHICS::GET_STATUS_OF_SAVE_HIGH_QUALITY_PHOTO", "->i32")
		if s == 0 or s == 2 or now - shot.t > 12 then say("saved: %s", tostring(s)) caption, caption_for = s == 0 and "PHOTO SAVED" or "THE PHOTO WASN'T SAVED", 2 shot = nil end
	end
end
-- Head and eyes to the camera: the game's own look-at, with the same numbers its scripts fill in (48391B87:A9F1). No person in it (0x10 stays empty) = a place in the world.
-- At 0x24: 32 as the game's scripts have it, and 64. Without 64 the head stays put in clips that carry the mark LookIkControl, all "photo" poses among them
-- (read in the program at 47BF95 and 47C19C, 2026-12-26; seen in the game: he looked in the leaning and arms-crossed poses, not in the photo ones).
-- A request lasts 0.6 s and is sent again every 0.1 s, so the look follows the camera and lets go by itself.
local look_buffer = buffer.create(128)
local LOOK = { [0x30] = 2, [0x34] = 1, [0x38] = 1, [0x3C] = 1, [0x44] = 3, [0x48] = 2, [0x4C] = 2, [0x50] = 3, [0x5C] = 3, [0x60] = 2, [0x64] = 3, [0x68] = 3 }
local function look()
	local click = tapped(R3)
	if click and S.pose ~= nil and S.pose.keep then caption, caption_for = "NOT IN THIS POSE", 2
	elseif click then
		S.look = not S.look
		S.looked_at = nil
		caption, caption_for = S.look and "LOOKING AT THE CAMERA" or "LOOKING AWAY", 2
		say("looking at the camera: %s", tostring(S.look))
	end
	if not S.look or (S.pose ~= nil and S.pose.keep) or (S.looked_at ~= nil and now - S.looked_at < 0.1) then return end
	S.looked_at = now
	local b = look_buffer
	buffer.fill(b, 0, 0)
	buffer.writef32(b, 0x00, S.p[1]) buffer.writef32(b, 0x04, S.p[2]) buffer.writef32(b, 0x08, S.p[3])
	buffer.writei32(b, 0x20, -1) buffer.writeu32(b, 0x24, 32 + 64) buffer.writei32(b, 0x2C, 600)
	for at, v in pairs(LOOK) do buffer.writeu32(b, at, v) end
	nat("IK::_INVERSE_KINEMATICS_REQUEST_LOOK_AT", "h,buf->", S.body, b)
	if S.pose ~= nil and S.pose.two then nat("IK::_INVERSE_KINEMATICS_REQUEST_LOOK_AT", "h,buf->", S.other.h, b) end
end
-- The faces of the selfie camera, on whoever poses. Square: the next one, after the last one their own again.
-- Nobody knows whether the game repeats a face clip by itself, so it is put on again just before it would end.
local SHORT = { Screaming = 1.5, Kiss = 1.42, Puking = 1.42 }      -- seconds; all others last 5 or more
local OWN_FACE = { { "face@face_human@jason@moods@base", "ja_normal_base_01" }, { "face@face_human@lucia@moods@base", "lu_normal_base_01" } }
local function face_soon(...) S.wear = {} for _, s in ipairs({ ... }) do table.insert(S.wear, now + s) end end
local function face_tick()
	if tapped(SQUARE) and now - S.began > 0.5 then
		S.face = ((S.face or 0) + 1) % (#FACES + 1)
		S.hint = now - 5
		caption, caption_for = S.face == 0 and "OWN FACE" or string.upper(FACES[S.face][1]) .. "  " .. S.face .. "/" .. #FACES, 2.2
		say("face %d", S.face)
		face_soon(0, 0.3)
	end
	if S.face == nil or S.wear == nil or S.wear[1] == nil or now < S.wear[1] then return end
	local f = FACES[S.face]
	local function wear(who, col)      -- false: its clips aren't here yet
		local set, clip = OWN_FACE[col][1], OWN_FACE[col][2]
		if f ~= nil then set, clip = f[col * 2], f[col * 2 + 1] end
		clean({ set = set })
		if not loaded({ set = set }) then return false end
		if who ~= nil then nat("PED::PLAY_FACIAL_ANIM", "h,u32,u32->", who, J(clip), J(set)) end
		return true
	end
	local two = S.pose ~= nil and S.pose.two ~= nil
	if not wear(nil, S.col) or (two and not wear(nil, 3 - S.col)) then S.wear[1] = now + 0.1 return end
	wear(S.body, S.col)
	if two then wear(S.other.h, 3 - S.col) end
	table.remove(S.wear, 1)
	if #S.wear == 0 and f ~= nil then face_soon((SHORT[f[1]] or 5) - 0.15) end
end
local function fly(dt)      -- the floating camera
	local c = coords(S.body)
	if c == nil then return end
	if S.around ~= nil and S.riding ~= nil then S.p = add(S.p, sub(c, S.around)) end      -- it goes along with a moving vehicle
	S.around = c
	local lx, ly = stick(WALK.x), stick(WALK.y)
	if vk(0x41) then lx = -0.8 elseif vk(0x44) then lx = 0.8 end
	if vk(0x57) then ly = -0.8 elseif vk(0x53) then ly = 0.8 end
	local ax, ay = 0, 0
	if sony then if now - raw_at < 1.5 then ax, ay = rx * abs(rx), ry * abs(ry) end
	else local x, y = axis("RX"), -axis("RY") ax, ay = x * abs(x), y * abs(y) end
	if vk(0x4A) then ax = -0.8 elseif vk(0x4C) then ax = 0.8 end
	if vk(0x49) then ay = -0.8 elseif vk(0x4B) then ay = 0.8 end
	local zoom = S.fov / 50
	S.yaw = S.yaw - ax * dt * 1.9 * zoom
	S.pitch = clamp(S.pitch - ay * dt * 1.5 * zoom, -1.35, 1.35)
	if held(UP) then S.fov = max(14, S.fov - dt * 24) elseif held(DOWN) then S.fov = min(75, S.fov + dt * 24) end
	local lift = (held(R1) and 1 or 0) - (held(L1) and 1 or 0)
	local d = add(add({ 0, 0, lift * 0.8 }, { cos(S.yaw), sin(S.yaw), 0 }, lx), { -sin(S.yaw), cos(S.yaw), 0 }, -ly)
	local l = len(d)
	if l > 0.02 then
		local want = add(S.p, d, dt * 1.7)
		local way = unit(d)
		-- walls, floor and metal stop it; it stays within 12 m and doesn't go into the person
		for _, axis in ipairs({ d, { d[1], 0, 0 }, { 0, d[2], 0 }, { 0, 0, d[3] } }) do
			if len(axis) > 0.02 then
				way = unit(axis)
				want = add(S.p, axis, dt * 1.7)
				local from, chest = len(sub(S.p, c)), len(sub(want, add(c, { 0, 0, 1 }, 0.3)))
				local clear_of_two = true
				if S.pose ~= nil and S.pose.two then
					local q = add(S.pose.spot.o, { 0, 0, 1 }, 0.3)
					local d2 = len(sub(want, q))
					clear_of_two = d2 > 0.45 or d2 > len(sub(S.p, q))
				end
				if clear_of_two and ray(S.p, add(want, way, 0.22), WORLD + VEHICLES) == nil and (len(sub(want, c)) < 12 or len(sub(want, c)) < from) and (chest > 0.45 or chest > len(sub(S.p, add(c, { 0, 0, 1 }, 0.3)))) then S.p = want break end
			end
		end
	end
	nat("CAMERA::SET_CAM_COORD", "i32,v3,b->", S.cam, S.p[1], S.p[2], S.p[3], true)
	nat("CAMERA::SET_CAM_ROT", "i32,v3,i32,b->", S.cam, S.pitch, 0.0, S.yaw, 2, true)
	nat("CAMERA::SET_CAM_FOV", "i32,f32->", S.cam, S.fov)
	if not S.live or nat("CAMERA::IS_CAM_RENDERING", "i32->b", S.cam) == false then
		nat("CAMERA::SET_CAM_ACTIVE", "i32,b->", S.cam, true)
		nat("CAMERA::RENDER_SCRIPT_CAMS", "b,b,i32,b,b,i32->", true, false, 0, true, false, 0)
		S.lost = (S.lost or -1) + 1
		if S.lost > 0 and S.lost < 4 then say("took the picture again") end
		S.live = now
	end
end
local opened = nil      -- since when the phone's camera is up
local circle_at = -9
local function step(dt)
	now = now + dt
	caption_for, hint_for = max(0, caption_for - dt), max(0, hint_for - dt)
	photo_tick()
	me = nat("PLAYER::PLAYER_PED_ID", "->h")
	if not valid(me) then return stop("nobody there") end
	sweep()
	local state = nat("MOBILE::_GET_MOBILE_PHONE_STATE_FOR_PED", "h->i32", me)
	local camera = state == 13
	local inside = nat("PED::IS_PED_IN_ANY_VEHICLE", "h,b,b,b->b", me, false, false, false) == true
	if held(CIRCLE) then circle_at = now end
	if S == nil then
		if not camera then opened = nil hint_for = 0 before[SQUARE] = true return end
		if opened == nil then opened, hint_for = now, 7 before[SQUARE] = true end
		quiet(SQUARES)
		if now - opened > 0.6 and tapped(SQUARE) then
			hint_for = 0
			local car = nil
			if inside then car = nat("PED::GET_VEHICLE_PED_IS_USING", "h,b->h", me, false) if not valid(car) then return end end
			start(car)
		end
		return
	end
	if S.me ~= me and not same(S.me, me) then return stop("somebody else now") end
	quiet(QUIET) quiet(SQUARES)
	if S.own then quiet(OWN) end
	if nat("ENTITY::IS_ENTITY_DEAD", "h->b", me) == true or nat("PED::IS_PED_RAGDOLL", "h->b", me) == true then return stop("knocked down") end
	local hp = nat("ENTITY::GET_ENTITY_HEALTH", "h->i32", me)
	if type(hp) == "number" and type(S.health) == "number" and hp < S.health - 1 then return stop("hurt") end
	S.health = hp
	if nat("ANIMSCENE::_IS_CUTSCENE_PLAYING", "->b") == true then return stop("a cutscene") end
	if inside ~= (S.riding ~= nil) then return stop(inside and "got in" or "got out") end
	if not camera then
		if now - circle_at < 1.2 then return stop("closed") end
		if state == 14 then return stop("selfie camera") end
		if not S.own then
			S.gone = (S.gone or 0) + dt
			if S.gone > 0.35 then
				if S.pose == nil then return stop("the phone is away") end
				S.own = true
				say("the phone put itself away (state %s): the shoot goes on, with its own photo call", tostring(state))
			end
		end
	else S.gone, S.own = 0, false end
	if S.own and now - circle_at < 0.2 then return stop("closed") end
	if S.V ~= nil and S.on and (not valid(S.V.h) or (nat("ENTITY::GET_ENTITY_SPEED", "h->f32", S.V.h) or 0) > 1) then return stop("the vehicle left") end
	if S.double ~= nil and S.double.step ~= "ready" and S.double.step ~= "failed" then double_tick(S.double) end
	if S.mate ~= nil and S.other == nil and not S.mate_failed and (S.double == nil or S.double.step ~= "making") then      -- one after the other: two made in the same place would push each other
		if valid(S.mate) then S.other = double_start(S.mate) else S.mate_failed = true end
	end
	if S.other ~= nil then
		if S.other.step ~= "ready" and S.other.step ~= "failed" then double_tick(S.other) end
		if S.other.step == "failed" or (S.other.step == "ready" and not valid(S.other.h)) then
			say("the partner can't be in this one")
			local had = S.pose ~= nil and S.pose.two ~= nil
			double_end(S.other)
			show_partner(S)
			S.other, S.mate_failed, S.with, S.duo, S.want = nil, true, false, nil, nil
			S.poses = S.solo
			caption, caption_for = S.col == 1 and "LUCIA CAN'T JOIN RIGHT NOW" or "JASON CAN'T JOIN RIGHT NOW", 3
			if had then show_pose(1) end
		end
	end
	if S.mate_unseen ~= nil and valid(S.mate) then hide(S.mate, S.mate_unseen, "partner") end
	if S.unseen ~= nil then
		unseen()
		if not valid(S.body) then return stop("the double is gone") end
	end
	-- the search goes on for a few frames; the poses that need nothing are ready first
	if S.search ~= nil then
		local limit, tries = rays + 140, 0
		while S.job < #S.search and rays < limit and tries < 30 do
			S.job, tries = S.job + 1, tries + 1
			local ok, err = pcall(S.search[S.job])
			if not ok then say("error in the search: %s", tostring(err)) S.job = #S.search end
		end
		if S.job >= #S.search then
			S.search = nil
			local n = 0
			for _, p in ipairs(S.found or {}) do clean(p) n = n + 1 table.insert(S.poses, n, p) say("fits: %s, %s, gap %.0f mm", p.name, p.side, p.gap * 1000) end
			say("%d poses fit this vehicle (%d rays, %.2f s)", n, rays, now - S.began)
		end
		return
	end
	if S.pose == nil and S.riding == nil then      -- the first one, as soon as its clip is here
		if S.double ~= nil then
			if S.double.step == "failed" then double_end(S.double) S.double = nil S.began = now
			elseif S.double.step ~= "ready" then return end
		end
		if S.mate ~= nil and not S.mate_failed and now - S.began < 14 then      -- both come into the picture together
			if S.other == nil or S.other.step ~= "ready" then return end
			local all = true
			for _, p in ipairs(S.duo) do if not loaded(p) then all = false break end end
			if not all then return end
		end
		local first = 1
		if S.other ~= nil and S.other.step == "ready" and S.with then
			S.poses = S.duo
			first = loaded(S.duo[1]) and next_pose(0) or nil
			if first == nil then
				S.poses, S.with, first = S.solo, false, 1
				caption, caption_for = "NO ROOM FOR TWO HERE", 3
			end
		else S.with = false end
		if loaded(S.poses[first]) then
			if S.mate ~= nil and not S.mate_failed then S.mate_unseen = {} hide(S.mate, S.mate_unseen, "partner") end
			if S.double ~= nil then      -- the change-over, all in this frame
				S.body, S.unseen = S.double.h, {}
				nat("ENTITY::FREEZE_ENTITY_POSITION", "h,b->", S.me, true)
				unseen()
				nat("ENTITY::SET_ENTITY_VISIBLE", "h,b->", S.body, true)
			end
			local told = caption_for > 0 and caption or nil
			show_pose(first)
			if told then caption, caption_for = told, 3 end
			fly(dt) elseif now - S.began > 18 then return stop("the pose didn't load") end
		return
	end
	look()
	face_tick()
	-- the left stick's click: the next pose. D-pad left/right stays the phone's own filter.
	-- With the partner around: held down, it sends them away, or calls them back.
	if S.duo == nil or S.other == nil then
		if tapped(L3) and #S.poses > 1 then S.want = (S.want or S.i) % #S.poses + 1 end
	else
		local h, b = held(L3), before[L3]
		before[L3] = h
		if h and b == false then S.pressed = now end
		if h and S.pressed ~= nil and now - S.pressed > 0.45 then
			S.pressed = nil
			S.last = S.last or {}
			S.last[S.with] = S.i
			S.poses = S.with and S.solo or S.duo
			local i = (S.last[not S.with] or 1) - 1
			i = next_pose(i)
			if i == nil then      -- only for two: no room any more
				S.poses, S.want = S.solo, nil
				caption, caption_for = "NO ROOM FOR TWO HERE", 3
			else
				S.with, S.want = not S.with, i
				S.hint = now
				say(S.with and "the partner is back" or "on your own now")
			end
		elseif not h and S.pressed ~= nil then
			S.pressed = nil
			S.want = next_pose(S.want or S.i) or S.i
		end
	end
	if S.want ~= nil and loaded(S.poses[S.want]) then local w = S.want S.want = nil show_pose(w) if S.face ~= nil then face_soon(0.02, 0.2) end end
	if tapped(R2) then
		caption_for, S.hint = 0, -99
		if S.face ~= nil and S.riding ~= nil then face_soon(0.02, 0.15, 0.4, 0.9) end      -- the phone puts its own face on the player at a photo
		say("photo, phone %s", tostring(state))
		if S.own then own_photo() end
	end
	if S.riding == nil then
		check()
		local p = S.pose
		if p.till ~= nil and now - S.t0 > p.till - 0.1 then S.t0 = now act(p, 0.45) S.checks = 9 if S.face ~= nil then face_soon(0.02) end
		elseif now - S.t0 > 0.8 and now - (S.looked or 0) > 0.5 then
			S.looked = now
			if nat("ENTITY::IS_ENTITY_PLAYING_ANIM", "h,u32,u32,i32->b", S.body, J(p.set), J(p.clip), 1) ~= true
				or (p.two and nat("ENTITY::IS_ENTITY_PLAYING_ANIM", "h,u32,u32,i32->b", S.other.h, J(p.two.set), J(p.two.clip), 1) ~= true) then
				S.again = S.again + 1
				if S.again > 4 then return stop("the game won't keep the pose") end
				say("the pose was dropped, once more")
				if p.two then act(p, 0.1) else play(S.body, p.set, p.clip, p.from or 0, 0.1, p.till == nil, p.how ~= "rest") end
			end
		end
	end
	if S.hint == nil then S.hint = now end
	fly(dt)
	if S.seen == nil and now - S.live > 0.5 then      -- is it really our camera that is on the screen?
		S.seen = true
		local x, y, z = nat("CAMERA::GET_FINAL_RENDERED_CAM_COORD", "->v3")
		if type(x) == "number" then say("phone state %s, the picture is taken %.2f m from the floating camera", tostring(state), len(sub({ x, y, z }, S.p))) end
	end
end
local bad = 0
vise.on_tick(function(dt)
	local ok, err = pcall(step, min(tonumber(dt) or 0.016, 0.25))
	if not ok then
		bad = bad + 1
		if bad <= 5 then say("error: %s", tostring(err)) end
		pcall(stop, "an error")
	end
end)
local Draw = UI.draw
local function words(text, x, y, size, a, align)
	Draw.text(text, x + 2, y + 2, { size = size, face = "bold", align = align, color = { 0, 0, 0, 0.6 * a } })
	Draw.text(text, x, y, { size = size, face = "bold", align = align, color = { 255, 255, 255, a } })
end
-- buttons in a row, each with its word. Pictures: square, L3, R3 and the same three of an Xbox pad.
local function row(list, y, a)
	local pics, w = Draw.picture("photo_capture/buttons.png"), -36
	for _, b in ipairs(list) do w = w + 54 + Draw.measure(b[2], 28, "bold") + 36 end
	local x = Draw.width() / 2 - w / 2
	for _, b in ipairs(list) do
		local n = b[1] + (sony and 0 or 3)
		if pics then Draw.image(pics, x, y, 42, 42, { 255, 255, 255, a }, { n / 6, 0, (n + 1) / 6, 1 }) end
		words(b[2], x + 54, y + 6, 28, a, "left")
		x = x + 54 + Draw.measure(b[2], 28, "bold") + 36
	end
end
UI.hud(function()
	pcall(function()
		if S ~= nil and caption_for > 0 then words(caption, Draw.width() / 2, 900, 34, clamp(caption_for / 0.4, 0, 1), "center") end
		if S ~= nil and S.hint ~= nil and now - S.hint < 7 then
			local a = clamp((7 - (now - S.hint)) / 0.5, 0, 1)
			if S.riding ~= nil then row({ { 0, "Face" }, { 2, "Look" } }, 960, a) elseif S.duo ~= nil and S.other ~= nil then
				row({ { 1, "Pose" }, { 1, S.with and "Hold: solo" or S.col == 1 and "Hold: with Lucia" or "Hold: with Jason" }, { 0, "Face" }, { 2, "Look" } }, 960, a)
			else row({ { 1, "Pose" }, { 0, "Face" }, { 2, "Look" } }, 960, a) end
		end
		if S == nil and opened ~= nil and hint_for > 0 then
			local a = clamp(hint_for / 0.5, 0, 1)
			row({ { 0, "Photo shoot" } }, 896, a)
		end
	end)
end)
table.insert(UNLOAD, function() stop("unloaded") end)
say("ready")
end

vise.on_unload(function() for _, f in ipairs(UNLOAD) do pcall(f) end end)
