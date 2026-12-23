// input: drive the TEST compositor's pointer and keyboard. stdin, one per line:
//   X Y | click | rclick | press | release | wheel N | sleep MS | key NAME | keydown NAME | keyup NAME | type TEXT
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <unistd.h>
#include <sys/mman.h>
#include <wayland-client.h>
#include <xkbcommon/xkbcommon.h>
#include "vp.h"
#include "vk.h"
static struct zwlr_virtual_pointer_manager_v1 *pm; static struct zwp_virtual_keyboard_manager_v1 *km; static struct wl_seat *seat;
static void reg(void *d, struct wl_registry *r, uint32_t n, const char *i, uint32_t v) {
    if (!strcmp(i, zwlr_virtual_pointer_manager_v1_interface.name)) pm = wl_registry_bind(r, n, &zwlr_virtual_pointer_manager_v1_interface, 1);
    else if (!strcmp(i, zwp_virtual_keyboard_manager_v1_interface.name)) km = wl_registry_bind(r, n, &zwp_virtual_keyboard_manager_v1_interface, 1);
    else if (!strcmp(i, wl_seat_interface.name)) seat = wl_registry_bind(r, n, &wl_seat_interface, 1);
}
static void rem(void *d, struct wl_registry *r, uint32_t n) {}
static const struct wl_registry_listener L = { reg, rem };
static struct wl_display *d; static struct zwlr_virtual_pointer_v1 *p; static struct zwp_virtual_keyboard_v1 *kb; static struct xkb_keymap *map; static struct xkb_state *st;
static uint32_t now(void) { struct timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1000 + t.tv_nsec / 1000000; }
static void ms(int a) { wl_display_flush(d); struct timespec t = { a / 1000, (a % 1000) * 1000000L }; nanosleep(&t, NULL); }
static void btn(int b, int s) { zwlr_virtual_pointer_v1_button(p, now(), b, s); zwlr_virtual_pointer_v1_frame(p); wl_display_flush(d); }
static void raw(uint32_t c, int down) {
    zwp_virtual_keyboard_v1_key(kb, now(), c - 8, down); xkb_state_update_key(st, c, down ? XKB_KEY_DOWN : XKB_KEY_UP);
    zwp_virtual_keyboard_v1_modifiers(kb, xkb_state_serialize_mods(st, XKB_STATE_MODS_DEPRESSED), xkb_state_serialize_mods(st, XKB_STATE_MODS_LATCHED), xkb_state_serialize_mods(st, XKB_STATE_MODS_LOCKED), 0); ms(12);
}
static int find(xkb_keysym_t s, uint32_t *c, int *shift) {
    for (uint32_t k = xkb_keymap_min_keycode(map); k <= xkb_keymap_max_keycode(map); k++) for (int l = 0; l < 2; l++) {
        const xkb_keysym_t *o; int n = xkb_keymap_key_get_syms_by_level(map, k, 0, l, &o);
        for (int i = 0; i < n; i++) if (o[i] == s) { *c = k; *shift = l; return 1; }
    }
    return 0;
}
int main(void) {
    d = wl_display_connect(NULL); if (!d) return 1;
    struct wl_registry *r = wl_display_get_registry(d); wl_registry_add_listener(r, &L, NULL); wl_display_roundtrip(d);
    if (!pm || !km) return fprintf(stderr, "no virtual input\n"), 1;
    p = zwlr_virtual_pointer_manager_v1_create_virtual_pointer(pm, seat); kb = zwp_virtual_keyboard_manager_v1_create_virtual_keyboard(km, seat);
    struct xkb_rule_names rn = { .layout = "us" }; map = xkb_keymap_new_from_names(xkb_context_new(0), &rn, 0); st = xkb_state_new(map);
    char *s = xkb_keymap_get_as_string(map, XKB_KEYMAP_FORMAT_TEXT_V1); int fd = memfd_create("k", 0); if (write(fd, s, strlen(s) + 1) < 0) return 1;
    zwp_virtual_keyboard_v1_keymap(kb, WL_KEYBOARD_KEYMAP_FORMAT_XKB_V1, fd, strlen(s) + 1); wl_display_roundtrip(d);
    char l[512], w[64]; int a, b; uint32_t sh, c; int up; find(XKB_KEY_Shift_L, &sh, &up);
    while (fgets(l, sizeof l, stdin)) {
        l[strcspn(l, "\n")] = 0;
        if (sscanf(l, "sleep %d", &a) == 1) ms(a);
        else if (!strcmp(l, "click")) { btn(0x110, 1); ms(40); btn(0x110, 0); ms(20); }
        else if (!strcmp(l, "rclick")) { btn(0x111, 1); ms(40); btn(0x111, 0); ms(20); }
        else if (!strcmp(l, "press")) { btn(0x110, 1); ms(20); }
        else if (!strcmp(l, "release")) { btn(0x110, 0); ms(20); }
        else if (sscanf(l, "wheel %d", &a) == 1) { int n = a < 0 ? -a : a, dir = a < 0 ? -1 : 1; while (n--) { zwlr_virtual_pointer_v1_axis_source(p, 0); zwlr_virtual_pointer_v1_axis_discrete(p, now(), 0, wl_fixed_from_int(dir * 15), dir); zwlr_virtual_pointer_v1_frame(p); ms(30); } }
        else if (sscanf(l, "key%63s %511s", w, w + 0) >= 0 && !strncmp(l, "key", 3)) {
            char *n = strchr(l, ' '); if (!n) continue; int only = !strncmp(l, "keydown", 7) ? 1 : !strncmp(l, "keyup", 5) ? 2 : 3;
            if (!find(xkb_keysym_from_name(n + 1, 0), &c, &up)) { fprintf(stderr, "unknown %s\n", n + 1); continue; }
            if (only & 1) raw(c, 1); if (only & 2) raw(c, 0);
        } else if (!strncmp(l, "type ", 5)) for (char *q = l + 5; *q; q++) { if (!find(xkb_utf32_to_keysym(*q), &c, &up)) continue; if (up) raw(sh, 1); raw(c, 1); raw(c, 0); if (up) raw(sh, 0); }
        else if (sscanf(l, "%d %d", &a, &b) == 2) { zwlr_virtual_pointer_v1_motion_absolute(p, now(), a, b, 1920, 1080); zwlr_virtual_pointer_v1_frame(p); ms(8); }
    }
    wl_display_roundtrip(d); return 0;
}
