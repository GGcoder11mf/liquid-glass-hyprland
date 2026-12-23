// ── 8. focus without a click, when it cannot be a mistake ──
// A window that overlaps no other takes the keyboard as soon as the pointer settles on it. Where windows overlap, a click
// decides as always. A pointer only passing through (on its way to the menu bar, say) changes nothing.
#pragma once
#include "edges.hpp"
#include <hyprland/src/config/values/types/BoolValue.hpp>
#include <hyprland/src/managers/SeatManager.hpp>

namespace Alone {
    static SP<Config::Values::CBoolValue> g_on;
    static SP<CEventLoopTimer>            g_timer;
    static Vector2D                       g_last;
    constexpr auto                        REST = std::chrono::milliseconds(70);

    static CBox frame(PHLWINDOW w) {
        CBox b = w->geometricBox(Desktop::View::IGeometric::GEOMETRIC_CURRENT);
        for (const auto& d : w->presentation().decorations()) {
            if (!(d->getDecorationFlags() & DECORATION_ALLOWS_MOUSE_INPUT)) continue;
            const auto o = g_pDecorationPositioner->getWindowDecorationBox(d.get());
            if (o.y < b.y && o.height > 8) { b.height += b.y - o.y; b.y = o.y; }
        }
        return b;
    }
    static bool shown(PHLWINDOW w) {
        return w && Desktop::View::validMapped(w) && !w->isHidden() && w->m_workspace && w->m_workspace->visible() && !w->backend().traits().overrideRedirect;
    }
    static bool overlapsNone(PHLWINDOW w) {
        const CBox a = frame(w);
        for (const auto& o : Desktop::windowState()->windows()) {
            if (o == w || !shown(o)) continue;
            const CBox b = frame(o);
            // touching edges are fine
            if (std::min(a.x + a.width, b.x + b.width) - std::max(a.x, b.x) > 2 && std::min(a.y + a.height, b.y + b.height) - std::max(a.y, b.y) > 2)
                return false;
        }
        return true;
    }
    static bool busy() {
        return Edges::g_held || !g_pInputManager->m_exclusiveKeyboardLSes.empty() || g_pSessionLockManager->isSessionLocked() || g_pSeatManager->m_seatGrab ||
            (PROTO::data && PROTO::data->dndActive()) || g_layoutManager->dragController()->target();
    }
    static PHLWINDOW wanted(const Vector2D& p) {
        const auto w = Edges::under(p);
        if (!shown(w) || w == Desktop::focusState()->window() || Fullscreen::controller()->isFullscreen(w) || !frame(w).containsPoint(p)) return nullptr;
        const auto m = w->m_monitor.lock();
        if (!m) return nullptr;
        for (const auto layer : {3, 2}) {                                 // overlay, top
            Vector2D c;
            PHLLS    ls;
            if (Desktop::viewState()->hitTest().layerSurfaceAt(p, &m->m_layerSurfaceLayers[layer], &c, &ls)) return nullptr;     // the Dock, a panel…
        }
        return overlapsNone(w) ? w : nullptr;
    }
    static void tick() {
        const auto p    = g_pInputManager->getMouseCoordsInternal();
        const bool rest = p.distance(g_last) < 24;
        g_last          = p;
        if (!g_on->value() || busy()) return;
        const auto w = wanted(p);
        if (!w) return;
        if (!rest) { g_timer->updateTimeout(REST); return; }
        Desktop::focusState()->fullWindowFocus(w, Desktop::FOCUS_REASON_FFM);
    }
    static void moved(const Vector2D& p) {
        if (!g_on || !g_on->value() || g_timer->armed()) return;
        const auto w = Edges::under(p);
        if (!w || w == Desktop::focusState()->window()) return;
        g_last = p;
        g_timer->updateTimeout(REST);
    }
}
