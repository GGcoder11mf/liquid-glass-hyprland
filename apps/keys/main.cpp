// A keyboard without keys, for the on-screen one. It copies the layout of the real keyboard, so every key means what it means there.
//   out: {"keys":{"16":["q","Q","",""],…},"layouts":["English (US)"]}   (again whenever the layout is changed)
//   in:  d CODE · u CODE (evdev codes) · g N (layout N of several) · r (let everything go)
#include "vk-client.h"
#include <cstdio>
#include <cstring>
#include <ctime>
#include <poll.h>
#include <set>
#include <string>
#include <sys/mman.h>
#include <unistd.h>
#include <wayland-client.h>
#include <xkbcommon/xkbcommon.h>

static wl_seat* seat; static zwp_virtual_keyboard_manager_v1* mgr; static zwp_virtual_keyboard_v1* vk;
static xkb_context* ctx; static xkb_keymap* map; static xkb_state* state; static uint32_t group; static std::set<int> held; static std::string last;

static std::string esc(const std::string& s) {
    std::string o; char b[8];
    for (unsigned char c : s) if (c == '"' || c == '\\') { o += '\\'; o += c; } else if (c < 32) { snprintf(b, 8, "\\u%04x", c); o += b; } else o += c;
    return o;
}
// what a key types on a level: its character, or for an accent waiting for a letter the accent itself
static std::string says(uint32_t code, uint32_t level) {
    const xkb_keysym_t* s; const auto g = std::min(group, std::max(1u, xkb_keymap_num_layouts_for_key(map, code + 8)) - 1);
    if (xkb_keymap_key_get_syms_by_level(map, code + 8, g, level, &s) != 1) return "";
    char n[64]; if (xkb_keysym_get_name(*s, n, sizeof n) > 0 && !strncmp(n, "dead_", 5)) {
        static const char* const d[][2] = {{"dead_grave", "`"}, {"dead_acute", "´"}, {"dead_circumflex", "^"}, {"dead_tilde", "~"}, {"dead_diaeresis", "¨"}, {"dead_cedilla", "¸"}, {"dead_caron", "ˇ"}, {"dead_macron", "¯"}, {"dead_breve", "˘"}, {"dead_abovering", "˚"}, {"dead_ogonek", "˛"}, {"dead_doubleacute", "˝"}, {"dead_abovedot", "˙"}};
        for (auto& x : d) if (!strcmp(x[0], n)) return x[1];
        return "◌";
    }
    const uint32_t u = xkb_keysym_to_utf32(*s); if (u < 32 || u == 127) return "";
    xkb_keysym_to_utf8(*s, n, sizeof n); return n;
}
static void tell() {
    printf("{\"keys\":{"); bool first = true;
    for (uint32_t c = 2; c < 104; c++) {
        std::string v[4]; bool any = false; for (int l = 0; l < 4; l++) any |= !(v[l] = says(c, l)).empty();
        if (!any) continue;
        printf("%s\"%u\":[\"%s\",\"%s\",\"%s\",\"%s\"]", first ? "" : ",", c, esc(v[0]).c_str(), esc(v[1]).c_str(), esc(v[2]).c_str(), esc(v[3]).c_str()); first = false;
    }
    printf("},\"layouts\":["); for (uint32_t i = 0; i < xkb_keymap_num_layouts(map); i++) printf("%s\"%s\"", i ? "," : "", esc(xkb_keymap_layout_get_name(map, i) ?: "").c_str());
    printf("]}\n"); fflush(stdout);
}
static uint32_t now() { timespec t; clock_gettime(CLOCK_MONOTONIC, &t); return t.tv_sec * 1000 + t.tv_nsec / 1000000; }
static void mods() {
    zwp_virtual_keyboard_v1_modifiers(vk, xkb_state_serialize_mods(state, XKB_STATE_MODS_DEPRESSED), xkb_state_serialize_mods(state, XKB_STATE_MODS_LATCHED), xkb_state_serialize_mods(state, XKB_STATE_MODS_LOCKED), group);
}
static void key(int code, bool down) {
    if (!vk || !state || code < 1 || code > 247 || held.count(code) == down) return;
    if (down) held.insert(code); else held.erase(code);
    zwp_virtual_keyboard_v1_key(vk, now(), code, down ? WL_KEYBOARD_KEY_STATE_PRESSED : WL_KEYBOARD_KEY_STATE_RELEASED);
    xkb_state_update_key(state, code + 8, down ? XKB_KEY_DOWN : XKB_KEY_UP); mods();
}
static void letGo() { while (!held.empty()) key(*held.begin(), false); }
static void onKeymap(void*, wl_keyboard*, uint32_t format, int fd, uint32_t size) {
    if (format == WL_KEYBOARD_KEYMAP_FORMAT_XKB_V1) if (void* p = mmap(nullptr, size, PROT_READ, MAP_PRIVATE, fd, 0); p != MAP_FAILED) {
        const std::string s(static_cast<char*>(p), strnlen(static_cast<char*>(p), size)); munmap(p, size);
        if (s != last) if (auto* m = xkb_keymap_new_from_string(ctx, s.c_str(), XKB_KEYMAP_FORMAT_TEXT_V1, XKB_KEYMAP_COMPILE_NO_FLAGS)) {
            last = s; letGo(); if (state) xkb_state_unref(state); if (map) xkb_keymap_unref(map);
            map = m; state = xkb_state_new(m); if (group >= xkb_keymap_num_layouts(m)) group = 0;
            if (!vk) vk = zwp_virtual_keyboard_manager_v1_create_virtual_keyboard(mgr, seat);
            zwp_virtual_keyboard_v1_keymap(vk, format, fd, size); xkb_state_update_mask(state, 0, 0, 0, 0, 0, group); tell();
        }
    }
    close(fd);
}
static void no(void*, wl_keyboard*, uint32_t, wl_surface*, wl_array*) {}
static void no2(void*, wl_keyboard*, uint32_t, wl_surface*) {}
static void no3(void*, wl_keyboard*, uint32_t, uint32_t, uint32_t, uint32_t) {}
static void no4(void*, wl_keyboard*, uint32_t, uint32_t, uint32_t, uint32_t, uint32_t) {}
static void no5(void*, wl_keyboard*, int32_t, int32_t) {}
static const wl_keyboard_listener kl{onKeymap, no, no2, no3, no4, no5};
static void caps(void*, wl_seat* s, uint32_t c) { static wl_keyboard* k; if ((c & WL_SEAT_CAPABILITY_KEYBOARD) && !k) { k = wl_seat_get_keyboard(s); wl_keyboard_add_listener(k, &kl, nullptr); } }
static void sname(void*, wl_seat*, const char*) {}
static const wl_seat_listener sl{caps, sname};
static void global(void*, wl_registry* r, uint32_t id, const char* i, uint32_t v) {
    if (!strcmp(i, "wl_seat") && !seat) { seat = static_cast<wl_seat*>(wl_registry_bind(r, id, &wl_seat_interface, std::min(v, 5u))); }
    else if (!strcmp(i, zwp_virtual_keyboard_manager_v1_interface.name)) mgr = static_cast<zwp_virtual_keyboard_manager_v1*>(wl_registry_bind(r, id, &zwp_virtual_keyboard_manager_v1_interface, 1));
}
static void gone(void*, wl_registry*, uint32_t) {}
static const wl_registry_listener rl{global, gone};

int main() {
    auto* d = wl_display_connect(nullptr); if (!d) { fprintf(stderr, "no Wayland display\n"); return 1; }
    ctx = xkb_context_new(XKB_CONTEXT_NO_FLAGS); auto* r = wl_display_get_registry(d); wl_registry_add_listener(r, &rl, nullptr); wl_display_roundtrip(d);
    if (!seat || !mgr) { fprintf(stderr, "this desktop has no virtual keyboards\n"); return 1; }
    wl_seat_add_listener(seat, &sl, nullptr); wl_display_roundtrip(d); wl_display_roundtrip(d);
    std::string in; pollfd p[2] = {{wl_display_get_fd(d), POLLIN, 0}, {0, POLLIN, 0}};
    for (;;) {
        while (wl_display_prepare_read(d) != 0) wl_display_dispatch_pending(d);
        wl_display_flush(d);
        if (poll(p, 2, -1) < 0) { wl_display_cancel_read(d); break; }
        if (p[0].revents & POLLIN) wl_display_read_events(d); else wl_display_cancel_read(d);
        if (wl_display_dispatch_pending(d) < 0 || p[0].revents & (POLLHUP | POLLERR)) return 1;
        if (p[1].revents & (POLLIN | POLLHUP)) {
            char b[512]; const auto n = read(0, b, sizeof b); if (n <= 0) break;                 // the panel is gone: so are its keys
            in.append(b, n);
            for (size_t e; (e = in.find('\n')) != std::string::npos; in.erase(0, e + 1)) {
                char c = 0; int v = 0; sscanf(in.c_str(), "%c %d", &c, &v);
                if (c == 'd') key(v, true); else if (c == 'u') key(v, false); else if (c == 'r') letGo();
                else if (c == 'g' && map && v >= 0 && uint32_t(v) < xkb_keymap_num_layouts(map) && uint32_t(v) != group) { group = v; xkb_state_update_mask(state, 0, 0, xkb_state_serialize_mods(state, XKB_STATE_MODS_LOCKED), 0, 0, group); mods(); tell(); }
            }
        }
    }
    letGo(); wl_display_flush(d); wl_display_roundtrip(d); return 0;
}
