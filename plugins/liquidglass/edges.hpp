// ── 7. window edges: like on a Mac, the last few pixels inside an edge resize too ──
// Hyprland only offers the band outside a window, which is off the screen for a window that fills it, and it always
// resizes from a corner. Here every edge and corner works from both sides, a straight edge moves only that edge, and
// the frame includes the title bar.
#pragma once
#include "cursor.hpp"
#include <hyprland/src/desktop/view/window/WindowPresentation.hpp>
#include <hyprland/src/desktop/state/ViewState.hpp>
#include <hyprland/src/desktop/state/ViewHitTester.hpp>
#include <hyprland/src/managers/SessionLockManager.hpp>
#include <hyprland/src/managers/fullscreen/FullscreenController.hpp>
#include <hyprland/src/render/decorations/DecorationPositioner.hpp>
#include <hyprland/src/render/decorations/IHyprWindowDecoration.hpp>

namespace Edges {
    using namespace Layout;
    constexpr double INSIDE = 4, CORNER = 18;

    // the compositor's own note of which resize cursor it shows
    template <auto M> struct SOpen { friend auto& icon(CInputManager& c) { return c.*M; } };
    template struct SOpen<&CInputManager::m_borderIconDirection>;
    auto& icon(CInputManager& c);

    static bool g_ours = false;                                   // a resize this plugin started

    // CORNER_* bits under the point, 0 = not on an edge; `inside` = in the band Hyprland doesn't handle itself
    static int at(PHLWINDOW w, const Vector2D& p, bool& inside) {
        static auto ON = CConfigValue<Config::INTEGER>("general:resize_on_border");
        static auto EXT = CConfigValue<Config::INTEGER>("general:extend_border_grab_area");
        inside = false;
        if (!*ON || !w || !w->isFloating() || w->backend().traits().overrideRedirect || Fullscreen::controller()->isFullscreen(w) || w->hasPopupAt(p))
            return 0;
        const auto target = w->layoutTarget();
        if (!target) return 0;
        const auto lo = target->minSize(), hi = target->maxSize();
        const bool fixX = lo && hi && hi->x > 1 && lo->x >= hi->x, fixY = lo && hi && hi->y > 1 && lo->y >= hi->y;

        const CBox real  = w->geometricBox(Desktop::View::IGeometric::GEOMETRIC_CURRENT);
        CBox       frame = real;
        bool       bar   = false;
        for (const auto& d : w->presentation().decorations()) {
            if (!(d->getDecorationFlags() & DECORATION_ALLOWS_MOUSE_INPUT)) continue;
            const auto b = g_pDecorationPositioner->getWindowDecorationBox(d.get());
            if (b.y < frame.y && b.height > 8) {
                frame.height += frame.y - b.y;
                frame.y = b.y;
                bar     = true;
            }
        }
        const double out = w->presentation().borderSize() + *EXT;
        const double l = p.x - frame.x, r = frame.x + frame.width - p.x, t = p.y - frame.y, b = frame.y + frame.height - p.y;
        if (l < -out || r < -out || t < -out || b < -out) return 0;
        inside = l >= 0 && r > 0 && t >= 0 && b > 0;
        if (inside && bar && p.y < real.y) return 0;              // the title bar itself: buttons and dragging
        const bool round = inside && !(bar && t < real.y - frame.y + CORNER) && w->presentation().isInCurvedCorner(p.x, p.y);
        const bool onX = l < INSIDE || r <= INSIDE || round, onY = t < INSIDE || b <= INSIDE || round;
        int        e = 0;
        if (l < INSIDE || (onY && l < CORNER)) e |= CORNER_LEFT;
        else if (r <= INSIDE || (onY && r < CORNER)) e |= CORNER_RIGHT;
        if (t < INSIDE || (onX && t < CORNER)) e |= CORNER_TOP;
        else if (b <= INSIDE || (onX && b < CORNER)) e |= CORNER_BOTTOM;
        if (fixX) e &= ~(CORNER_LEFT | CORNER_RIGHT);
        if (fixY) e &= ~(CORNER_TOP | CORNER_BOTTOM);
        return e;
    }
    static PHLWINDOW under(const Vector2D& p) {
        return Desktop::viewState()->hitTest().windowAt(p, Desktop::View::ALLOW_FLOATING | Desktop::View::RESERVED_EXTENTS | Desktop::View::INPUT_EXTENTS);
    }
    static const char* cursor(int e, eBorderIconDirection& d) {
        switch (e) {
            case CORNER_TOP: d = BORDERICON_UP; return "top_side";
            case CORNER_BOTTOM: d = BORDERICON_DOWN; return "bottom_side";
            case CORNER_LEFT: d = BORDERICON_LEFT; return "left_side";
            case CORNER_RIGHT: d = BORDERICON_RIGHT; return "right_side";
            case CORNER_TOPLEFT: d = BORDERICON_UP_LEFT; return "top_left_corner";
            case CORNER_TOPRIGHT: d = BORDERICON_UP_RIGHT; return "top_right_corner";
            case CORNER_BOTTOMLEFT: d = BORDERICON_DOWN_LEFT; return "bottom_left_corner";
            case CORNER_BOTTOMRIGHT: d = BORDERICON_DOWN_RIGHT; return "bottom_right_corner";
        }
        d = BORDERICON_NONE;
        return "";
    }

    static CFunctionHook *g_iconHook = nullptr, *g_beginHook = nullptr;
    typedef void (*origIcon)(void*, PHLWINDOW);
    typedef void (*origBegin)(void*, SP<ITarget>, eMouseBindMode, std::optional<eRectCorner>, bool);

    static bool g_held = false;                                   // a button is down: the pointer keeps its shape
    static bool g_onBar = false;
    static bool onBar(PHLWINDOW w, const Vector2D& p) {
        if (!w || p.y >= w->geometricBox(Desktop::View::IGeometric::GEOMETRIC_CURRENT).y) return false;
        for (const auto& d : w->presentation().decorations())
            if ((d->getDecorationFlags() & DECORATION_ALLOWS_MOUSE_INPUT) && g_pDecorationPositioner->getWindowDecorationBox(d.get()).containsPoint(p)) return true;
        return false;
    }
    static void hkIcon(void* self, PHLWINDOW w) {
        bool       in;
        const auto p = g_pInputManager->getMouseCoordsInternal();
        const int  e = g_held ? 0 : at(w, p, in);
        auto&      now = icon(*g_pInputManager);
        // over the title bar the app would still show its own pointer (a terminal's I-beam): there it is an arrow.
        // Marked as "up", so that Hyprland takes the override back when the pointer leaves the window.
        if (!e && !g_held && onBar(w, p)) {
            if (!g_onBar || now != BORDERICON_UP) Pointer::Cursor::overrideController->setOverride("left_ptr", Pointer::Cursor::CURSOR_OVERRIDE_WINDOW_EDGE);
            now     = BORDERICON_UP;
            g_onBar = true;
            return;
        }
        if (g_onBar && !g_held) {
            g_onBar = false;
            if (now == BORDERICON_UP) {
                now = BORDERICON_NONE;
                Pointer::Cursor::overrideController->unsetOverride(Pointer::Cursor::CURSOR_OVERRIDE_WINDOW_EDGE);
            }
        }
        if (!e) { if (!g_onBar) ((origIcon)g_iconHook->m_original)(self, w); return; }
        eBorderIconDirection d;
        const char*          name = cursor(e, d);
        if (now == d) return;
        now = d;
        Pointer::Cursor::overrideController->setOverride(name, Pointer::Cursor::CURSOR_OVERRIDE_WINDOW_EDGE);
    }
    // a resize from an edge (Hyprland's, or the title bar's) moves that edge only
    static void hkBegin(void* self, SP<ITarget> t, eMouseBindMode mode, std::optional<eRectCorner> c, bool grab) {
        if (mode == MBIND_RESIZE && !c && t && t->window()) {
            bool in;
            if (const int e = at(t->window(), g_pInputManager->getMouseCoordsInternal(), in)) c = (eRectCorner)e;
        }
        ((origBegin)g_beginHook->m_original)(self, t, mode, c, grab);
    }
    static bool g_clicks = false;                                 // tell the shell about every click (to show them in a recording)
    static void onButton(const IPointer::SButtonEvent& ev, Event::SCallbackInfo& info) {
        const bool down = ev.state == WL_POINTER_BUTTON_STATE_PRESSED;
        if (!down && g_ours && ev.button == 272) {
            g_ours = g_held = false;
            g_layoutManager->endDragTarget();
            info.cancelled = true;
            return;
        }
        g_held = down;
        if (down && g_clicks) {
            const auto q = g_pInputManager->getMouseCoordsInternal();
            IPC::Socket2::sock()->postEvent({.event = "custom", .data = std::format("macos-click,{},{},{}", (int)q.x, (int)q.y, ev.button - 272)});
        }
        if (!down || info.cancelled || ev.button != 272 || g_pInputManager->m_lastFocusOnLS || g_pSessionLockManager->isSessionLocked() || g_layoutManager->dragController()->target())
            return;
        const auto p = g_pInputManager->getMouseCoordsInternal();
        const auto w = under(p);
        bool       in;
        const int  e = at(w, p, in);
        if (!e || (e == CORNER_TOP && !in)) { return; }           // above the frame: Hyprland or the title bar starts it
        if (!in && p.y < w->geometricBox(Desktop::View::IGeometric::GEOMETRIC_CURRENT).y) { if (e & CORNER_TOP) return; }
        g_ours = true;
        g_layoutManager->beginDragTarget(w->layoutTarget(), MBIND_RESIZE, (eRectCorner)e, true);
        info.cancelled = true;
    }
}
