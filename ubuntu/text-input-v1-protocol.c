/* Generated from Wayland unstable text-input-unstable-v1 protocol (v1) for f4ah6o/gpui.
 * Regenerate via scripts/prepare_ubuntu.sh --force. */

#if defined(__linux__) && defined(__has_include)
#if __has_include(<wayland-util.h>)

#include <stdlib.h>
#include <stdint.h>
#include "wayland-util.h"

#ifndef __has_attribute
# define __has_attribute(x) 0
#endif

#if (__has_attribute(visibility) || defined(__GNUC__) && __GNUC__ >= 4)
#define WL_PRIVATE __attribute__ ((visibility("hidden")))
#else
#define WL_PRIVATE
#endif

extern const struct wl_interface wl_seat_interface;
extern const struct wl_interface wl_surface_interface;
extern const struct wl_interface zwp_text_input_v1_interface;

static const struct wl_interface *text_input_unstable_v1_types[] = {
	NULL,
	NULL,
	NULL,
	NULL,
	NULL,
	&wl_seat_interface,
	&wl_surface_interface,
	&wl_seat_interface,
	&wl_surface_interface,
	&zwp_text_input_v1_interface,
};

static const struct wl_message zwp_text_input_v1_requests[] = {
	{ "activate", "oo", text_input_unstable_v1_types + 5 },
	{ "deactivate", "o", text_input_unstable_v1_types + 7 },
	{ "show_input_panel", "", text_input_unstable_v1_types + 0 },
	{ "hide_input_panel", "", text_input_unstable_v1_types + 0 },
	{ "reset", "", text_input_unstable_v1_types + 0 },
	{ "set_surrounding_text", "suu", text_input_unstable_v1_types + 0 },
	{ "set_content_type", "uu", text_input_unstable_v1_types + 0 },
	{ "set_cursor_rectangle", "iiii", text_input_unstable_v1_types + 0 },
	{ "set_preferred_language", "s", text_input_unstable_v1_types + 0 },
	{ "commit_state", "u", text_input_unstable_v1_types + 0 },
	{ "invoke_action", "uu", text_input_unstable_v1_types + 0 },
};

static const struct wl_message zwp_text_input_v1_events[] = {
	{ "enter", "o", text_input_unstable_v1_types + 8 },
	{ "leave", "", text_input_unstable_v1_types + 0 },
	{ "modifiers_map", "a", text_input_unstable_v1_types + 0 },
	{ "input_panel_state", "u", text_input_unstable_v1_types + 0 },
	{ "preedit_string", "uss", text_input_unstable_v1_types + 0 },
	{ "preedit_styling", "uuu", text_input_unstable_v1_types + 0 },
	{ "preedit_cursor", "i", text_input_unstable_v1_types + 0 },
	{ "commit_string", "us", text_input_unstable_v1_types + 0 },
	{ "cursor_position", "ii", text_input_unstable_v1_types + 0 },
	{ "delete_surrounding_text", "iu", text_input_unstable_v1_types + 0 },
	{ "keysym", "uuuuu", text_input_unstable_v1_types + 0 },
	{ "language", "us", text_input_unstable_v1_types + 0 },
	{ "text_direction", "uu", text_input_unstable_v1_types + 0 },
};

WL_PRIVATE const struct wl_interface zwp_text_input_v1_interface = {
	"zwp_text_input_v1", 1,
	11, zwp_text_input_v1_requests,
	13, zwp_text_input_v1_events,
};

static const struct wl_message zwp_text_input_manager_v1_requests[] = {
	{ "create_text_input", "n", text_input_unstable_v1_types + 9 },
};

WL_PRIVATE const struct wl_interface zwp_text_input_manager_v1_interface = {
	"zwp_text_input_manager_v1", 1,
	1, zwp_text_input_manager_v1_requests,
	0, NULL,
};

#else
typedef int gpui_text_input_v1_protocol_unused;
#endif
#else
typedef int gpui_text_input_v1_protocol_unused;
#endif
