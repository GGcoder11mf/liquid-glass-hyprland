#pragma once
// Sticky Keys (System Settings › Accessibility): shortcuts one key at a time. A tapped ⇧ ⌃ ⌥ ⌘ stays down for the next key,
// tapped twice it stays until it is tapped again. The shell is told through "macos-sticky,<held>,<locked>".
#include <hyprland/src/devices/IKeyboard.hpp>
#include <hyprland/src/managers/SeatManager.hpp>
#include <hyprland/src/managers/eventLoop/EventLoopManager.hpp>

namespace Sticky {
    static bool                 g_on = false;
    static uint32_t             g_held = 0, g_locked = 0;                   // xkb modifier bits
    static uint32_t             g_tap = 0;                                  // this one went down, and nothing else since
    static bool                 g_used = false, g_ours = false;
    static WP<IKeyboard>        g_kb;
    static SP<CEventLoopTimer>  g_timer;

    static uint32_t bit(IKeyboard* k, xkb_keysym_t s) {
        const char* n = nullptr;
        switch (s) {
            case XKB_KEY_Shift_L: case XKB_KEY_Shift_R: n = XKB_MOD_NAME_SHIFT; break;
            case XKB_KEY_Control_L: case XKB_KEY_Control_R: n = XKB_MOD_NAME_CTRL; break;
            case XKB_KEY_Alt_L: case XKB_KEY_Meta_L: n = XKB_MOD_NAME_ALT; break;
            case XKB_KEY_Super_L: case XKB_KEY_Super_R: n = XKB_MOD_NAME_LOGO; break;
            default: return 0;
        }
        const auto i = xkb_keymap_mod_get_index(k->m_xkbKeymap, n);
        return i == XKB_MOD_INVALID ? 0 : 1u << i;
    }
    static void tell() {
        const auto k = g_kb.lock();
        std::string s;
        const auto name = [&](uint32_t m) { std::string o; if (!k) return o;
            for (const auto& [n, c] : {std::pair{XKB_MOD_NAME_CTRL, "c"}, {XKB_MOD_NAME_ALT, "a"}, {XKB_MOD_NAME_SHIFT, "s"}, {XKB_MOD_NAME_LOGO, "m"}}) { const auto i = xkb_keymap_mod_get_index(k->m_xkbKeymap, n); if (i != XKB_MOD_INVALID && (m & (1u << i))) o += c; }
            return o; };
        IPC::Socket2::sock()->postEvent({.event = "custom", .data = "macos-sticky," + name(g_held) + "," + name(g_locked)});
    }
    // after the key itself has gone through: put the held ones (back) down, or let go of them
    static uint32_t g_down = 0;                                             // what this file is holding down
    static void apply() {
        const auto k = g_kb.lock();
        if (!k) return;
        const auto want = g_held | g_locked;
        if (want == g_down && (k->m_modifiersState.depressed & want) == want) return;
        const auto m = k->m_modifiersState;
        k->updateModifiers((m.depressed & ~g_down) | want, m.latched, m.locked, m.group);
        g_down = want;
    }
    static void later() { if (g_timer) g_timer->updateTimeout(std::chrono::milliseconds(1)); }
    static void clear() { if (!g_held && !g_locked) return; g_held = g_locked = 0; g_tap = 0; later(); tell(); }

    static void key(const IKeyboard::SKeyEvent& e) {
        if (!g_on) return;
        const auto k = g_pSeatManager->m_keyboard.lock();
        if (!k || !k->m_xkbState || !k->m_xkbKeymap) return;
        if (g_kb != k) { g_kb = k; g_down = 0; }
        const auto sym  = xkb_state_key_get_one_sym(k->m_xkbState, e.keycode + 8);
        const auto m    = bit(k.get(), sym);
        const bool down = e.state == WL_KEYBOARD_KEY_STATE_PRESSED;
        if (m) {
            if (down) { g_tap = g_tap ? 0 : m; return; }                     // two at once: an ordinary shortcut
            if (g_tap == m) {
                if (g_locked & m) g_locked &= ~m;
                else if (g_held & m) { g_held &= ~m; g_locked |= m; }
                else g_held |= m;
                tell();
            }
            g_tap = 0;
            later();                                                         // letting go cleared the bit: the held ones go down again
        } else if (sym == XKB_KEY_Escape && down && (g_held || g_locked)) clear();
        else if (down) { g_tap = 0; g_used = g_held != 0; }
        else {
            if (g_used) { g_used = false; g_held = 0; tell(); }
            later();                                                         // some keyboards report their own state after each key
        }
    }
    static void click() { if (g_on && g_held) { g_held = 0; later(); tell(); } }
    static void set(bool on) { if (g_on == on) return; if (!on) clear(); g_on = on; }
    static void start() { g_timer = makeShared<CEventLoopTimer>(std::nullopt, [](SP<CEventLoopTimer>, void*) { apply(); }, nullptr); g_pEventLoopManager->addTimer(g_timer); }
    static void stop() {
        g_held = g_locked = 0; apply(); g_on = false;
        if (g_timer && g_pEventLoopManager) g_pEventLoopManager->removeTimer(g_timer);
        g_timer.reset();
    }
}
