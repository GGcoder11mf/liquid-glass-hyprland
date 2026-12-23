// ── 9. windows open at the size they were closed with ──
// Per app, on disk, so also after a restart. Two entries per closed window: the exact kind (app + first title) and the app
// itself. A window whose title is new gets the app's size when it is of the same kind: the app's only window, or one that
// asks for the same size as the remembered one did. Dialogs, fixed-size windows and floating videos are left alone.
#pragma once
#include "alone.hpp"
#include <hyprland/src/desktop/rule/windowRule/WindowRuleApplicator.hpp>
#include <hyprland/src/layout/target/WindowTarget.hpp>
#include <hyprland/src/layout/space/Space.hpp>
#include <cstdio>
#include <cstdlib>
#include <fstream>
#include <sstream>
#include <unordered_map>

namespace Sizes {
    struct Entry { int w = 0, h = 0, askW = 0, askH = 0; long used = 0; };
    static SP<Config::Values::CBoolValue>         g_on;
    static std::unordered_map<std::string, Entry> g_all;
    static std::unordered_map<void*, Vector2D>    g_asked;                 // open windows: the size they asked for
    static long                                   g_clock = 0;

    static std::string file() {
        const char* s = getenv("MACOS_STATE");
        const char* h = getenv("HOME");
        return (s && *s ? std::string(s) : std::string(h ? h : "") + "/.local/state/macos") + "/window-sizes";
    }
    static void load() {
        std::ifstream f(file());
        std::string   l;
        while (std::getline(f, l)) {
            std::istringstream i(l);
            Entry              e;
            std::string        k;
            if (i >> e.w >> e.h >> e.askW >> e.askH && std::getline(i >> std::ws, k) && e.w > 50 && e.h > 50) { e.used = ++g_clock; g_all[k] = e; }
        }
    }
    static void save() {
        std::vector<std::pair<std::string, Entry>> v(g_all.begin(), g_all.end());
        std::ranges::sort(v, [](const auto& a, const auto& b) { return a.second.used < b.second.used; });
        if (v.size() > 400) v.erase(v.begin(), v.end() - 400);
        const auto p = file();
        {
            std::ofstream f(p + ".new", std::ios::trunc);
            for (const auto& [k, e] : v) f << e.w << ' ' << e.h << ' ' << e.askW << ' ' << e.askH << ' ' << k << '\n';
            if (!f.good()) return;
        }
        std::rename((p + ".new").c_str(), p.c_str());
    }
    // titles can hold names of documents or pages: only their hash is written down
    static std::string app(PHLWINDOW w) {
        std::string s = w->metadata().initialAppID();
        std::erase_if(s, [](char c) { return c == '\n' || c == '\r'; });
        return s;
    }
    static std::string exact(PHLWINDOW w) { return std::format("{}\t{:x}", app(w), std::hash<std::string>{}(w->metadata().initialTitle())); }
    static bool        ordinary(PHLWINDOW w) {
        if (!w || !g_on || !g_on->value() || app(w).empty() || !w->isFloating() || (w->m_state & Desktop::View::WINDOW_STATE_PINNED)) return false;
        const auto t = w->backend().traits();
        if (t.overrideRedirect || t.modal || w->backend().parent() || w->m_ruleApplicator->dimAround().valueOrDefault()) return false;
        const auto a = w->minSize(), b = w->maxSize();
        return !(a && b && a->x > 1 && a->y > 1 && std::abs(a->x - b->x) < 2 && std::abs(a->y - b->y) < 2);                 // cannot be resized
    }
    static bool alone(PHLWINDOW w) {
        for (const auto& o : Desktop::windowState()->windows())
            if (o != w && Desktop::View::validMapped(o) && app(o) == app(w)) return false;
        return true;
    }
    static void opening(PHLWINDOW w) {
        if (!ordinary(w)) return;
        const auto ask     = w->backend().geometry().box.size().round();
        g_asked[w.get()]   = ask;
        auto& st           = w->m_ruleApplicator->static_;
        auto  it           = g_all.find(exact(w));
        if (it == g_all.end()) {
            it = g_all.find(app(w));
            if (it == g_all.end() || !(alone(w) || (std::abs(it->second.askW - ask.x) < 3 && std::abs(it->second.askH - ask.y) < 3))) return;
        }
        const auto m = w->m_monitor.lock();
        if (!m || !w->m_workspace || !w->m_workspace->space()) return;
        const auto wa = w->m_workspace->space()->workArea(true);
        const auto a  = w->minSize();
        const int  W  = std::max<double>(std::min<double>(it->second.w, wa.w), a ? a->x : 50), H = std::max<double>(std::min<double>(it->second.h, wa.h), a ? a->y : 50);
        st.size       = Math::SExpressionVec2{std::to_string(W), std::to_string(H)};
        // an X11 app also asks for a place, meant for the size it asked for
        if (w->backend().isX11() && !st.position) st.center = true;
    }
    static void closing(PHLWINDOW w) {
        const auto at  = g_asked.find(w.get());
        const auto ask = at == g_asked.end() ? Vector2D{} : at->second;
        if (at != g_asked.end()) g_asked.erase(at);
        if (!ordinary(w) || Fullscreen::controller()->isFullscreen(w)) return;
        const auto s = w->sizeAnimation()->goal().round();
        if (s.x < 60 || s.y < 40) return;
        const Entry e{int(s.x), int(s.y), int(ask.x), int(ask.y), ++g_clock};
        g_all[exact(w)] = e;
        g_all[app(w)]   = e;
        save();
    }
    // shutting down or logging out with windows open counts as closing them
    static void leaving() {
        bool any = false;
        for (const auto& w : Desktop::windowState()->windows()) {
            if (!Desktop::View::validMapped(w) || !ordinary(w) || Fullscreen::controller()->isFullscreen(w)) continue;
            const auto  s   = w->sizeAnimation()->goal().round();
            const auto  at  = g_asked.find(w.get());
            const Entry e{int(s.x), int(s.y), at == g_asked.end() ? 0 : int(at->second.x), at == g_asked.end() ? 0 : int(at->second.y), ++g_clock};
            if (s.x < 60 || s.y < 40) continue;
            g_all[exact(w)] = e; g_all[app(w)] = e; any = true;
        }
        if (any) save();
    }
}
