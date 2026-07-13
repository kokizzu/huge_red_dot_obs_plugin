local obs = obslua

local ok_ffi, ffi = pcall(require, "ffi")
local bit = require("bit")

local backend = nil
local backend_error = nil
local timer_running = false

local config = {
	enabled = true,
	include_recording = true,
	include_streaming = true,
	corner = "top-right",
	margin = 32,
	dot_size = 96,
	gap = 18,
	text = "REC",
	opacity = 96,
}

local function log(level, message)
	obs.script_log(level, "[huge-red-dot-rec] " .. message)
end

local function safe_call(context, fn)
	local ok, err = pcall(fn)
	if not ok then
		log(obs.LOG_ERROR, context .. ": " .. tostring(err))
	end
end

local function clamp(value, min_value, max_value)
	value = tonumber(value) or min_value
	if value < min_value then
		return min_value
	end
	if value > max_value then
		return max_value
	end
	return value
end

local function watched_active()
	local active = false
	if config.include_recording and obs.obs_frontend_recording_active() then
		active = true
	end
	if config.include_streaming and obs.obs_frontend_streaming_active() then
		active = true
	end
	return active
end

local OverlayBackend = {}
OverlayBackend.__index = OverlayBackend

local X11 = nil
local Xrandr = nil
local Xfixes = nil
local cairo = nil

local function load_library(candidates)
	local last_error = nil
	for _, name in ipairs(candidates) do
		local ok, lib = pcall(ffi.load, name)
		if ok then
			return lib
		end
		last_error = lib
	end
	error(last_error)
end

local function setup_ffi()
	if not ok_ffi then
		error("LuaJIT FFI is not available in this OBS Lua runtime")
	end

	if not rawget(_G, "__huge_red_dot_rec_ffi_loaded") then
		ffi.cdef[[
typedef struct _XDisplay Display;
typedef struct Visual Visual;
typedef unsigned long XID;
typedef unsigned long VisualID;
typedef XID Window;
typedef XID Drawable;
typedef XID Pixmap;
typedef XID Cursor;
typedef XID Colormap;
typedef XID Atom;
typedef XID XserverRegion;
typedef int Bool;
typedef struct {
	Visual *visual;
	VisualID visualid;
	int screen;
	int depth;
	int class;
	unsigned long red_mask;
	unsigned long green_mask;
	unsigned long blue_mask;
	int colormap_size;
	int bits_per_rgb;
} XVisualInfo;
typedef struct {
	Pixmap background_pixmap;
	unsigned long background_pixel;
	Pixmap border_pixmap;
	unsigned long border_pixel;
	int bit_gravity;
	int win_gravity;
	int backing_store;
	unsigned long backing_planes;
	unsigned long backing_pixel;
	Bool save_under;
	long event_mask;
	long do_not_propagate_mask;
	Bool override_redirect;
	Colormap colormap;
	Cursor cursor;
} XSetWindowAttributes;
typedef struct {
	short x;
	short y;
	unsigned short width;
	unsigned short height;
} XRectangle;
typedef unsigned long RROutput;
typedef struct _XRRMonitorInfo {
	Atom name;
	Bool primary;
	Bool automatic;
	int noutput;
	int x;
	int y;
	int width;
	int height;
	int mwidth;
	int mheight;
	RROutput *outputs;
} XRRMonitorInfo;

int XInitThreads(void);
Display *XOpenDisplay(const char *display_name);
int XCloseDisplay(Display *display);
int XDefaultScreen(Display *display);
Window XDefaultRootWindow(Display *display);
int XDisplayWidth(Display *display, int screen_number);
int XDisplayHeight(Display *display, int screen_number);
Visual *XDefaultVisual(Display *display, int screen_number);
int XDefaultDepth(Display *display, int screen_number);
Colormap XDefaultColormap(Display *display, int screen_number);
int XMatchVisualInfo(Display *display, int screen, int depth, int class, XVisualInfo *vinfo_return);
Colormap XCreateColormap(Display *display, Window window, Visual *visual, int alloc);
int XFreeColormap(Display *display, Colormap colormap);
Window XCreateWindow(Display *display, Window parent, int x, int y, unsigned int width, unsigned int height,
	unsigned int border_width, int depth, unsigned int class, Visual *visual, unsigned long valuemask,
	XSetWindowAttributes *attributes);
int XDestroyWindow(Display *display, Window window);
int XMapRaised(Display *display, Window window);
int XRaiseWindow(Display *display, Window window);
int XStoreName(Display *display, Window window, const char *window_name);
int XFlush(Display *display);
int XSync(Display *display, Bool discard);
Atom XInternAtom(Display *display, const char *atom_name, Bool only_if_exists);
int XChangeProperty(Display *display, Window window, Atom property, Atom type, int format, int mode,
	const unsigned char *data, int nelements);

Bool XRRQueryExtension(Display *display, int *event_base_return, int *error_base_return);
XRRMonitorInfo *XRRGetMonitors(Display *display, Window window, Bool get_active, int *nmonitors);
void XRRFreeMonitors(XRRMonitorInfo *monitors);

Bool XFixesQueryExtension(Display *display, int *event_base_return, int *error_base_return);
XserverRegion XFixesCreateRegion(Display *display, XRectangle *rectangles, int nrectangles);
void XFixesDestroyRegion(Display *display, XserverRegion region);
void XFixesSetWindowShapeRegion(Display *display, Window window, int shape_kind, int x_off, int y_off,
	XserverRegion region);

typedef struct _cairo cairo_t;
typedef struct _cairo_surface cairo_surface_t;
typedef struct {
	double x_bearing;
	double y_bearing;
	double width;
	double height;
	double x_advance;
	double y_advance;
} cairo_text_extents_t;
cairo_surface_t *cairo_xlib_surface_create(Display *display, Drawable drawable, Visual *visual, int width, int height);
void cairo_xlib_surface_set_size(cairo_surface_t *surface, int width, int height);
cairo_t *cairo_create(cairo_surface_t *target);
void cairo_destroy(cairo_t *cr);
void cairo_surface_destroy(cairo_surface_t *surface);
void cairo_surface_flush(cairo_surface_t *surface);
void cairo_set_operator(cairo_t *cr, int op);
void cairo_paint(cairo_t *cr);
void cairo_set_source_rgba(cairo_t *cr, double red, double green, double blue, double alpha);
void cairo_arc(cairo_t *cr, double xc, double yc, double radius, double angle1, double angle2);
void cairo_fill(cairo_t *cr);
void cairo_fill_preserve(cairo_t *cr);
void cairo_stroke(cairo_t *cr);
void cairo_stroke_preserve(cairo_t *cr);
void cairo_set_line_width(cairo_t *cr, double width);
void cairo_select_font_face(cairo_t *cr, const char *family, int slant, int weight);
void cairo_set_font_size(cairo_t *cr, double size);
void cairo_text_extents(cairo_t *cr, const char *utf8, cairo_text_extents_t *extents);
void cairo_move_to(cairo_t *cr, double x, double y);
void cairo_text_path(cairo_t *cr, const char *utf8);
]]
		_G.__huge_red_dot_rec_ffi_loaded = true
	end

	X11 = X11 or load_library({"X11", "libX11.so.6"})
	Xrandr = Xrandr or load_library({"Xrandr", "libXrandr.so.2"})
	Xfixes = Xfixes or load_library({"Xfixes", "libXfixes.so.3"})
	cairo = cairo or load_library({"cairo", "libcairo.so.2"})
end

local function indicator_size()
	local dot = clamp(config.dot_size, 32, 256)
	local text = (config.text or "REC"):gsub("%z", "")
	if text == "" then
		text = "REC"
	end
	local font_size = math.floor(dot * 0.78)
	local gap = clamp(config.gap, 0, 96)
	local padding = math.max(10, math.floor(dot * 0.12))
	local text_width = math.ceil(#text * font_size * 0.74)
	local width = dot + gap + text_width + padding * 2
	local height = math.max(dot + padding, font_size + padding * 2)
	return width, height, dot, font_size, gap, padding, text
end

local function monitor_key(monitors)
	local parts = {}
	for i, monitor in ipairs(monitors) do
		parts[i] = table.concat({monitor.x, monitor.y, monitor.width, monitor.height}, ",")
	end
	return table.concat(parts, ";")
end

function OverlayBackend.new()
	setup_ffi()
	X11.XInitThreads()

	local self = setmetatable({}, OverlayBackend)
	self.display = X11.XOpenDisplay(nil)
	if self.display == nil then
		error("cannot open X11 display; this Lua overlay requires an X11 session")
	end

	self.screen = X11.XDefaultScreen(self.display)
	self.root = X11.XDefaultRootWindow(self.display)
	self.windows = {}
	self.last_monitor_key = ""
	self.has_randr = false
	self.has_xfixes = false

	local event_base = ffi.new("int[1]")
	local error_base = ffi.new("int[1]")
	self.has_randr = Xrandr.XRRQueryExtension(self.display, event_base, error_base) ~= 0
	self.has_xfixes = Xfixes.XFixesQueryExtension(self.display, event_base, error_base) ~= 0

	local vinfo = ffi.new("XVisualInfo[1]")
	if X11.XMatchVisualInfo(self.display, self.screen, 32, 4, vinfo) == 0 then
		X11.XCloseDisplay(self.display)
		error("no 32-bit TrueColor X11 visual found; a composited X11 desktop is required")
	end

	self.visual = vinfo[0].visual
	self.depth = vinfo[0].depth
	self.colormap = X11.XCreateColormap(self.display, self.root, self.visual, 0)
	if self.colormap == 0 then
		X11.XCloseDisplay(self.display)
		error("failed to create X11 colormap")
	end

	if not self.has_xfixes then
		log(obs.LOG_WARNING, "XFixes is unavailable; overlay windows may receive mouse clicks")
	end

	return self
end

function OverlayBackend:close()
	self:hide()
	if self.colormap ~= nil and self.colormap ~= 0 then
		X11.XFreeColormap(self.display, self.colormap)
		self.colormap = 0
	end
	if self.display ~= nil then
		X11.XCloseDisplay(self.display)
		self.display = nil
	end
end

function OverlayBackend:read_monitors()
	local monitors = {}

	if self.has_randr then
		local count = ffi.new("int[1]")
		local xmonitors = Xrandr.XRRGetMonitors(self.display, self.root, 1, count)
		if xmonitors ~= nil then
			for i = 0, count[0] - 1 do
				local mon = xmonitors[i]
				if mon.width > 0 and mon.height > 0 then
					table.insert(monitors, {
						x = tonumber(mon.x),
						y = tonumber(mon.y),
						width = tonumber(mon.width),
						height = tonumber(mon.height),
					})
				end
			end
			Xrandr.XRRFreeMonitors(xmonitors)
		end
	end

	if #monitors == 0 then
		table.insert(monitors, {
			x = 0,
			y = 0,
			width = X11.XDisplayWidth(self.display, self.screen),
			height = X11.XDisplayHeight(self.display, self.screen),
		})
	end

	table.sort(monitors, function(a, b)
		if a.y == b.y then
			return a.x < b.x
		end
		return a.y < b.y
	end)

	return monitors
end

function OverlayBackend:position_for_monitor(monitor, width, height)
	local margin = clamp(config.margin, 0, 512)
	local x = monitor.x + margin
	local y = monitor.y + margin

	if config.corner == "top-right" or config.corner == "bottom-right" then
		x = monitor.x + monitor.width - width - margin
	end
	if config.corner == "bottom-left" or config.corner == "bottom-right" then
		y = monitor.y + monitor.height - height - margin
	end

	return math.floor(x), math.floor(y)
end

function OverlayBackend:set_window_properties(window)
	local wm_type = X11.XInternAtom(self.display, "_NET_WM_WINDOW_TYPE", 0)
	local wm_type_notification = X11.XInternAtom(self.display, "_NET_WM_WINDOW_TYPE_NOTIFICATION", 0)
	local wm_state = X11.XInternAtom(self.display, "_NET_WM_STATE", 0)
	local state_above = X11.XInternAtom(self.display, "_NET_WM_STATE_ABOVE", 0)
	local state_sticky = X11.XInternAtom(self.display, "_NET_WM_STATE_STICKY", 0)
	local state_skip_taskbar = X11.XInternAtom(self.display, "_NET_WM_STATE_SKIP_TASKBAR", 0)
	local state_skip_pager = X11.XInternAtom(self.display, "_NET_WM_STATE_SKIP_PAGER", 0)
	local xa_atom = 4
	local prop_replace = 0

	local types = ffi.new("Atom[1]", wm_type_notification)
	X11.XChangeProperty(self.display, window, wm_type, xa_atom, 32, prop_replace, ffi.cast("unsigned char *", types), 1)

	local states = ffi.new("Atom[4]", state_above, state_sticky, state_skip_taskbar, state_skip_pager)
	X11.XChangeProperty(self.display, window, wm_state, xa_atom, 32, prop_replace, ffi.cast("unsigned char *", states), 4)
end

function OverlayBackend:make_clickthrough(window)
	if not self.has_xfixes then
		return
	end

	local region = Xfixes.XFixesCreateRegion(self.display, nil, 0)
	if region ~= 0 then
		Xfixes.XFixesSetWindowShapeRegion(self.display, window, 2, 0, 0, region)
		Xfixes.XFixesDestroyRegion(self.display, region)
	end
end

function OverlayBackend:create_window(monitor)
	local width, height = indicator_size()
	local x, y = self:position_for_monitor(monitor, width, height)

	local attrs = ffi.new("XSetWindowAttributes")
	attrs.background_pixel = 0
	attrs.border_pixel = 0
	attrs.override_redirect = 1
	attrs.colormap = self.colormap

	local mask = bit.bor(bit.lshift(1, 1), bit.lshift(1, 3), bit.lshift(1, 9), bit.lshift(1, 13))
	local window = X11.XCreateWindow(
		self.display,
		self.root,
		x,
		y,
		width,
		height,
		0,
		self.depth,
		1,
		self.visual,
		mask,
		attrs
	)

	if window == 0 then
		error("failed to create X11 overlay window")
	end

	X11.XStoreName(self.display, window, "Huge Red Dot REC")
	self:set_window_properties(window)
	self:make_clickthrough(window)

	local surface = cairo.cairo_xlib_surface_create(self.display, window, self.visual, width, height)
	if surface == nil then
		X11.XDestroyWindow(self.display, window)
		error("failed to create cairo Xlib surface")
	end

	local item = {
		window = window,
		surface = surface,
		width = width,
		height = height,
	}

	X11.XMapRaised(self.display, window)
	self:draw(item)
	X11.XFlush(self.display)

	return item
end

function OverlayBackend:draw(item)
	local width, height, dot, font_size, gap, padding, text = indicator_size()
	item.width = width
	item.height = height
	cairo.cairo_xlib_surface_set_size(item.surface, width, height)

	local cr = cairo.cairo_create(item.surface)
	if cr == nil then
		return
	end

	local alpha = clamp(config.opacity, 20, 100) / 100.0
	local dot_radius = dot / 2.0
	local center_x = padding + dot_radius
	local center_y = height / 2.0
	local text_x = padding + dot + gap

	cairo.cairo_set_operator(cr, 0)
	cairo.cairo_paint(cr)

	cairo.cairo_set_operator(cr, 2)
	cairo.cairo_arc(cr, center_x, center_y, dot_radius - 4, 0, math.pi * 2)
	cairo.cairo_set_source_rgba(cr, 1.0, 0.0, 0.0, alpha)
	cairo.cairo_fill_preserve(cr)
	cairo.cairo_set_source_rgba(cr, 0.0, 0.0, 0.0, math.min(0.9, alpha))
	cairo.cairo_set_line_width(cr, math.max(4, dot * 0.07))
	cairo.cairo_stroke(cr)

	cairo.cairo_select_font_face(cr, "Sans", 0, 1)
	cairo.cairo_set_font_size(cr, font_size)
	local extents = ffi.new("cairo_text_extents_t[1]")
	cairo.cairo_text_extents(cr, text, extents)
	local baseline_y = (height - extents[0].height) / 2.0 - extents[0].y_bearing
	cairo.cairo_move_to(cr, text_x, baseline_y)
	cairo.cairo_text_path(cr, text)
	cairo.cairo_set_source_rgba(cr, 0.0, 0.0, 0.0, math.min(0.95, alpha))
	cairo.cairo_set_line_width(cr, math.max(4, font_size * 0.09))
	cairo.cairo_stroke_preserve(cr)
	cairo.cairo_set_source_rgba(cr, 1.0, 0.0, 0.0, alpha)
	cairo.cairo_fill(cr)

	cairo.cairo_surface_flush(item.surface)
	cairo.cairo_destroy(cr)
end

function OverlayBackend:show()
	local monitors = self:read_monitors()
	local key = monitor_key(monitors) .. "|" .. table.concat({
		config.corner,
		config.margin,
		config.dot_size,
		config.gap,
		config.text,
		config.opacity,
	}, ":")

	if key ~= self.last_monitor_key or #self.windows ~= #monitors then
		self:hide()
		for _, monitor in ipairs(monitors) do
			table.insert(self.windows, self:create_window(monitor))
		end
		self.last_monitor_key = key
	else
		for _, item in ipairs(self.windows) do
			X11.XRaiseWindow(self.display, item.window)
			self:draw(item)
		end
		X11.XFlush(self.display)
	end
end

function OverlayBackend:hide()
	for _, item in ipairs(self.windows) do
		if item.surface ~= nil then
			cairo.cairo_surface_destroy(item.surface)
			item.surface = nil
		end
		if item.window ~= nil and item.window ~= 0 then
			X11.XDestroyWindow(self.display, item.window)
			item.window = 0
		end
	end
	self.windows = {}
	self.last_monitor_key = ""
	if self.display ~= nil then
		X11.XFlush(self.display)
	end
end

local function ensure_backend()
	if backend ~= nil then
		return backend
	end
	if backend_error ~= nil then
		return nil
	end

	local ok, result = pcall(OverlayBackend.new)
	if ok then
		backend = result
		return backend
	end

	backend_error = tostring(result)
	log(obs.LOG_ERROR, backend_error)
	return nil
end

local function set_overlay_visible(visible)
	if not config.enabled then
		visible = false
	end

	if visible then
		local overlay = ensure_backend()
		if overlay ~= nil then
			overlay:show()
		end
	elseif backend ~= nil then
		backend:hide()
	end
end

local function sync_overlay()
	set_overlay_visible(watched_active())
end

local function periodic_refresh()
	safe_call("periodic refresh", function()
		sync_overlay()
	end)
end

function on_event(event)
	safe_call("frontend event", function()
		if event == obs.OBS_FRONTEND_EVENT_RECORDING_STARTING and config.include_recording then
			set_overlay_visible(true)
		elseif event == obs.OBS_FRONTEND_EVENT_STREAMING_STARTING and config.include_streaming then
			set_overlay_visible(true)
		elseif event == obs.OBS_FRONTEND_EVENT_RECORDING_STARTED
			or event == obs.OBS_FRONTEND_EVENT_RECORDING_STOPPED
			or event == obs.OBS_FRONTEND_EVENT_STREAMING_STARTED
			or event == obs.OBS_FRONTEND_EVENT_STREAMING_STOPPED
			or event == obs.OBS_FRONTEND_EVENT_FINISHED_LOADING then
			sync_overlay()
		elseif event == obs.OBS_FRONTEND_EVENT_EXIT then
			set_overlay_visible(false)
		end
	end)
end

function script_description()
	return "Shows a huge desktop red dot with REC text on every X11 monitor while OBS is recording or streaming. The overlay is click-through and is not part of the OBS canvas."
end

function script_defaults(settings)
	obs.obs_data_set_default_bool(settings, "enabled", true)
	obs.obs_data_set_default_bool(settings, "include_recording", true)
	obs.obs_data_set_default_bool(settings, "include_streaming", true)
	obs.obs_data_set_default_string(settings, "corner", "top-right")
	obs.obs_data_set_default_int(settings, "margin", 32)
	obs.obs_data_set_default_int(settings, "dot_size", 96)
	obs.obs_data_set_default_int(settings, "gap", 18)
	obs.obs_data_set_default_string(settings, "text", "REC")
	obs.obs_data_set_default_int(settings, "opacity", 96)
end

function script_properties()
	local props = obs.obs_properties_create()

	obs.obs_properties_add_bool(props, "enabled", "Enabled")
	obs.obs_properties_add_bool(props, "include_recording", "Show while recording")
	obs.obs_properties_add_bool(props, "include_streaming", "Show while streaming")

	local corner = obs.obs_properties_add_list(props, "corner", "Corner", obs.OBS_COMBO_TYPE_LIST, obs.OBS_COMBO_FORMAT_STRING)
	obs.obs_property_list_add_string(corner, "Top right", "top-right")
	obs.obs_property_list_add_string(corner, "Top left", "top-left")
	obs.obs_property_list_add_string(corner, "Bottom right", "bottom-right")
	obs.obs_property_list_add_string(corner, "Bottom left", "bottom-left")

	obs.obs_properties_add_int_slider(props, "margin", "Margin", 0, 512, 1)
	obs.obs_properties_add_int_slider(props, "dot_size", "Dot size", 32, 256, 1)
	obs.obs_properties_add_int_slider(props, "gap", "Dot/text gap", 0, 96, 1)
	obs.obs_properties_add_text(props, "text", "Text", obs.OBS_TEXT_DEFAULT)
	obs.obs_properties_add_int_slider(props, "opacity", "Opacity", 20, 100, 1)

	return props
end

function script_update(settings)
	config.enabled = obs.obs_data_get_bool(settings, "enabled")
	config.include_recording = obs.obs_data_get_bool(settings, "include_recording")
	config.include_streaming = obs.obs_data_get_bool(settings, "include_streaming")
	config.corner = obs.obs_data_get_string(settings, "corner")
	config.margin = obs.obs_data_get_int(settings, "margin")
	config.dot_size = obs.obs_data_get_int(settings, "dot_size")
	config.gap = obs.obs_data_get_int(settings, "gap")
	config.text = obs.obs_data_get_string(settings, "text")
	config.opacity = obs.obs_data_get_int(settings, "opacity")

	if config.corner == "" then
		config.corner = "top-right"
	end
	if config.text == "" then
		config.text = "REC"
	end

	safe_call("settings update", function()
		sync_overlay()
	end)
end

function script_load(settings)
	script_update(settings)
	obs.obs_frontend_add_event_callback(on_event)
	if not timer_running then
		obs.timer_add(periodic_refresh, 1000)
		timer_running = true
	end
	safe_call("script load", function()
		sync_overlay()
	end)
end

function script_unload()
	if timer_running then
		obs.timer_remove(periodic_refresh)
		timer_running = false
	end
	obs.obs_frontend_remove_event_callback(on_event)
	if backend ~= nil then
		backend:close()
		backend = nil
	end
end
