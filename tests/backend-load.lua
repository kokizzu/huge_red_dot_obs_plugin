local logged_errors = {}

obslua = {
	LOG_ERROR = 1,
	LOG_WARNING = 2,
	LOG_INFO = 3,
	OBS_COMBO_TYPE_LIST = 1,
	OBS_COMBO_FORMAT_STRING = 1,
	OBS_TEXT_DEFAULT = 1,
}

function obslua.script_log(level, message)
	if level == obslua.LOG_ERROR then
		table.insert(logged_errors, message)
	end
end

function obslua.obs_frontend_recording_active()
	return true
end

function obslua.obs_frontend_streaming_active()
	return false
end

function obslua.obs_data_get_bool(_, key)
	return key == "enabled" or key == "include_recording" or key == "include_streaming"
end

function obslua.obs_data_get_string(_, key)
	if key == "corner" then
		return "top-right"
	end
	if key == "text" then
		return "REC"
	end
	return ""
end

function obslua.obs_data_get_int(_, key)
	local values = {
		margin = 32,
		dot_size = 96,
		gap = 18,
		opacity = 96,
	}
	return values[key] or 0
end

dofile("huge-red-dot-rec.lua")
script_update({})

local message = table.concat(logged_errors, "\n")
assert(message:find("cannot open X11 display", 1, true), message)

print("backend-load ok")
