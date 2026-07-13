obslua = {
	LOG_ERROR = 1,
	LOG_WARNING = 2,
	LOG_INFO = 3,
	OBS_FRONTEND_EVENT_RECORDING_STARTING = 1,
	OBS_FRONTEND_EVENT_STREAMING_STARTING = 2,
	OBS_FRONTEND_EVENT_RECORDING_STARTED = 3,
	OBS_FRONTEND_EVENT_RECORDING_STOPPED = 4,
	OBS_FRONTEND_EVENT_STREAMING_STARTED = 5,
	OBS_FRONTEND_EVENT_STREAMING_STOPPED = 6,
	OBS_FRONTEND_EVENT_FINISHED_LOADING = 7,
	OBS_FRONTEND_EVENT_EXIT = 8,
	OBS_COMBO_TYPE_LIST = 1,
	OBS_COMBO_FORMAT_STRING = 1,
	OBS_TEXT_DEFAULT = 1,
}

local callbacks = {
	frontend_event = nil,
	timer = nil,
}

function obslua.script_log(level, message)
	if level == obslua.LOG_ERROR then
		error(message)
	end
end

function obslua.obs_frontend_recording_active()
	return false
end

function obslua.obs_frontend_streaming_active()
	return false
end

function obslua.obs_frontend_add_event_callback(callback)
	callbacks.frontend_event = callback
end

function obslua.obs_frontend_remove_event_callback(callback)
	if callbacks.frontend_event == callback then
		callbacks.frontend_event = nil
	end
end

function obslua.timer_add(callback)
	callbacks.timer = callback
end

function obslua.timer_remove(callback)
	if callbacks.timer == callback then
		callbacks.timer = nil
	end
end

function obslua.obs_data_set_default_bool() end
function obslua.obs_data_set_default_string() end
function obslua.obs_data_set_default_int() end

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

function obslua.obs_properties_create()
	return {}
end

function obslua.obs_properties_add_bool() end
function obslua.obs_properties_add_int_slider() end
function obslua.obs_properties_add_text() end

function obslua.obs_properties_add_list()
	return {}
end

function obslua.obs_property_list_add_string() end

dofile("huge-red-dot-rec.lua")

assert(type(script_description()) == "string")
assert(script_description():find("red dot", 1, true))

script_defaults({})
assert(type(script_properties()) == "table")
script_load({})
assert(callbacks.frontend_event ~= nil)
assert(callbacks.timer ~= nil)
script_unload()
assert(callbacks.frontend_event == nil)
assert(callbacks.timer == nil)

print("load-script ok")
