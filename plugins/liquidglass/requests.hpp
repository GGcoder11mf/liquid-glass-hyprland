// ── 10. the buttons apps draw themselves ──
// Firefox, GTK apps and others have their own minimise and zoom buttons. Hyprland drops the first request, and the second
// would fill the screen edge to edge. Both do the same as our title bars instead (MAC.minimize, MAC.zoom in windows.lua).
#pragma once
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/desktop/state/WindowState.hpp>
#include <hyprland/src/managers/eventLoop/EventLoopManager.hpp>
#include <hyprland/src/plugins/PluginAPI.hpp>
#include <format>
#include <vector>

namespace Requests {
    struct SOne { PHLWINDOWREF window; CHyprSignalListener listener; };
    static std::vector<SOne> g_all;

    static void ask(PHLWINDOWREF ref, const char* what) {
        g_pEventLoopManager->doLater([ref, what] {                    // not from inside the app's own message
            const auto w = ref.lock();
            if (w && Desktop::View::validMapped(w)) HyprlandAPI::invokeHyprctlCommand("eval", std::format("MAC.{}(MAC.by_address('{:x}'))", what, (uintptr_t)w.get()));
        });
    }
    static void watch(PHLWINDOW w) {
        std::erase_if(g_all, [&](const auto& o) { return o.window.expired() || o.window.lock() == w; });
        const PHLWINDOWREF ref = w;
        g_all.push_back({ref, w->backend().m_events.stateRequest.listen([ref](const auto& r) {
            if (r.minimized.value_or(false)) ask(ref, "minimize");
            else if (r.maximized.has_value()) ask(ref, "zoom");
        })});
    }
    static void start() { for (const auto& w : Desktop::windowState()->windows()) if (Desktop::View::validMapped(w)) watch(w); }
}
