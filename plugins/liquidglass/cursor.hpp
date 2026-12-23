// ── 6. the pointer: one drop that changes shape, instead of pictures that swap ──
// Every cursor of the theme is a light silhouette with dark ink in it. Both are turned into distance fields (how far
// is this point from the outline?), and in-between shapes come from blending the fields, so an arrow flows into a
// resize handle, an I-beam or a hand. The hotspot never moves, and the shapes do not slide. The last frame is the theme's own cursor again.
#pragma once
#include <hyprland/src/pointer/PointerManager.hpp>
#include <hyprland/src/pointer/cursor/CursorManager.hpp>
#include <hyprland/src/pointer/cursor/CursorShapeOverrideController.hpp>
#include <hyprland/src/managers/eventLoop/EventLoopManager.hpp>
#include <hyprland/src/managers/eventLoop/EventLoopTimer.hpp>
#include <hyprland/src/protocols/core/Seat.hpp>
#include <hyprland/src/render/Renderer.hpp>
#include <hyprland/src/state/MonitorState.hpp>
#include <array>
#include <cstring>
#include <memory>
#include <vector>

namespace Morph {
    using Clock = std::chrono::steady_clock;
    constexpr double MS = 240;

    struct SShape {
        int                               r = 0, n = 0;          // the hotspot sits at (r, r) of an n × n picture
        float                             scale = 1;
        std::vector<float>                body, ink;             // signed distance in px, negative inside
        std::vector<std::array<float, 4>> px;                    // premultiplied r g b a
        float                             hx = 0, hy = 0;        // the hotspot in the theme's own picture
    };
    using PShape = std::shared_ptr<SShape>;

    static void edt1(const float* f, float* d, int n, int* v, float* z) {
        int k = 0;
        v[0] = 0; z[0] = -1e20f; z[1] = 1e20f;
        for (int q = 1; q < n; ++q) {
            float s;
            do {
                const int p = v[k];
                s = ((f[q] + (float)q * q) - (f[p] + (float)p * p)) / (2.F * (q - p));
            } while (s <= z[k] && --k > -1);
            ++k;
            v[k] = q; z[k] = s; z[k + 1] = 1e20f;
        }
        for (int q = 0, j = 0; q < n; ++q) {
            while (z[j + 1] < q) ++j;
            d[q] = (float)(q - v[j]) * (q - v[j]) + f[v[j]];
        }
    }
    static void edt(std::vector<float>& g, int n) {
        std::vector<float> f(n), d(n), z(n + 1);
        std::vector<int>   v(n);
        for (int x = 0; x < n; ++x) {
            for (int y = 0; y < n; ++y) f[y] = g[y * n + x];
            edt1(f.data(), d.data(), n, v.data(), z.data());
            for (int y = 0; y < n; ++y) g[y * n + x] = d[y];
        }
        for (int y = 0; y < n; ++y) {
            edt1(&g[y * n], d.data(), n, v.data(), z.data());
            std::copy(d.begin(), d.end(), g.begin() + y * n);
        }
    }
    // coverage 0…1 → signed distance, keeping the sub-pixel position of soft edges
    static std::vector<float> field(const std::vector<float>& cov, int n) {
        std::vector<float> out(n * n), in(n * n), res(n * n);
        bool               any = false;
        for (int i = 0; i < n * n; ++i) {
            const float a = cov[i];
            any |= a > 0.5F;
            out[i] = a >= 1 ? 0 : a <= 0 ? 1e10F : std::pow(std::max(0.F, 0.5F - a), 2.F);
            in[i]  = a >= 1 ? 1e10F : a <= 0 ? 0 : std::pow(std::max(0.F, a - 0.5F), 2.F);
        }
        if (!any) {
            std::ranges::fill(res, 12.F);
            return res;
        }
        edt(out, n);
        edt(in, n);
        for (int i = 0; i < n * n; ++i) res[i] = std::min(std::sqrt(out[i]) - std::sqrt(in[i]), 40.F);
        return res;
    }

    static std::unordered_map<uint64_t, PShape> g_cache;

    static PShape shape(const uint8_t* data, int w, int h, int stride, Vector2D hot, float scale) {
        if (!data || w < 4 || h < 4 || w > 256 || h > 256 || stride < w * 4)
            return nullptr;
        uint64_t key = 1469598103934665603ULL;
        auto     mix = [&](uint64_t v) { key = (key ^ v) * 1099511628211ULL; };
        mix(w); mix(h); mix((int)std::round(hot.x * 8)); mix((int)std::round(hot.y * 8)); mix((int)(scale * 100));
        for (int y = 0; y < h; ++y)
            for (int x = 0; x < w; ++x) {
                uint32_t p;
                memcpy(&p, data + y * stride + x * 4, 4);
                mix(p);
            }
        if (const auto it = g_cache.find(key); it != g_cache.end())
            return it->second;

        auto s   = std::make_shared<SShape>();
        s->scale = scale;
        s->r     = (int)std::ceil(32 * std::max(1.F, scale));
        const int n = s->n = 2 * s->r;
        s->px.assign(n * n, {0, 0, 0, 0});
        std::vector<float> body(n * n), ink(n * n);
        const int          ox = s->r - (int)std::round(hot.x), oy = s->r - (int)std::round(hot.y);
        float              mass = 0;
        for (int y = 0; y < h; ++y)
            for (int x = 0; x < w; ++x) {
                const int X = x + ox, Y = y + oy;
                if (X < 0 || Y < 0 || X >= n || Y >= n) continue;
                const uint8_t* p = data + y * stride + x * 4;
                const float    b = p[0] / 255.F, g = p[1] / 255.F, r = p[2] / 255.F, a = p[3] / 255.F;
                const int      i = Y * n + X;
                s->px[i]          = {r, g, b, a};
                // the theme's soft shadow is not part of the shape: black at low alpha
                const float light = a > 0.01F ? std::min(1.F, (0.3F * r + 0.59F * g + 0.11F * b) / a) : 0;
                const float solid = std::clamp((a - 0.36F * (1 - light)) / (1 - 0.36F * (1 - light)), 0.F, 1.F);
                body[i]           = solid;
                ink[i]            = solid * std::clamp((0.75F - light) / 0.5F, 0.F, 1.F);
                mass += solid;
            }
        if (mass < 6)
            return nullptr;                                      // an empty picture: the cursor is hidden
        s->hx = std::round(hot.x);
        s->hy = std::round(hot.y);
        s->body = field(body, n);
        s->ink  = field(ink, n);
        if (g_cache.size() > 64)
            g_cache.clear();
        return g_cache[key] = s;
    }

    static PShape onScreen() {                                    // what the pointer looks like right now
        const auto& cur = Pointer::mgr()->currentCursorImage();
        const auto  hot = cur.hotspot * cur.scale;
        if (const auto surf = cur.surface.lock(); surf && surf->resource()) {
            const auto res = surf->resource();
            if (!res->m_role || res->m_role->role() != SURFACE_ROLE_CURSOR) return nullptr;
            const auto& data = CCursorSurfaceRole::cursorPixelData(res);
            const auto  sz   = res->m_current.bufferSize;
            if (sz.x < 1 || sz.y < 1 || data.size() < (size_t)(sz.x * sz.y * 4)) return nullptr;
            const float scale = std::max(1, (int)res->m_current.scale);
            return shape(data.data(), sz.x, sz.y, data.size() / (size_t)sz.y, cur.hotspot * scale, scale);
        }
        if (!cur.pBuffer) return nullptr;
        const auto shm = cur.pBuffer->shm();
        auto [ptr, fmt, len] = cur.pBuffer->beginDataPtr(0);
        auto s = ptr && len ? shape(ptr, cur.pBuffer->size.x, cur.pBuffer->size.y, shm.stride > 0 ? shm.stride : (int)cur.pBuffer->size.x * 4, hot, cur.scale) : nullptr;
        cur.pBuffer->endDataPtr();
        return s;
    }

    static bool                        g_on = true;
    static PShape                      g_a, g_b;
    static Clock::time_point           g_start;
    static SP<Aquamarine::IBuffer>     g_frame;                   // the in-between picture on screen
    static std::function<void()>       g_finish;
    static std::string                 g_target;
    static SP<CEventLoopTimer>         g_timer;

    static float at(const std::vector<float>& f, int n, float x, float y) {
        x = std::clamp(x, 0.F, n - 1.001F);
        y = std::clamp(y, 0.F, n - 1.001F);
        const int   X = (int)x, Y = (int)y;
        const float u = x - X, v = y - Y, *p = &f[Y * n + X];
        return (p[0] * (1 - u) + p[1] * u) * (1 - v) + (p[n] * (1 - u) + p[n + 1] * u) * v;
    }
    static std::array<float, 4> colour(const SShape& s, float x, float y) {
        if (x < 0 || y < 0 || x > s.n - 1.001F || y > s.n - 1.001F) return {0, 0, 0, 0};
        const int            X = (int)x, Y = (int)y;
        const float          u = x - X, v = y - Y;
        const auto*          p = &s.px[Y * s.n + X];
        std::array<float, 4> c;
        for (int i = 0; i < 4; ++i)
            c[i] = (p[0][i] * (1 - u) + p[1][i] * u) * (1 - v) + (p[s.n][i] * (1 - u) + p[s.n + 1][i] * u) * v;
        return c;
    }
    static float smooth(float a, float b, float x) {
        x = std::clamp((x - a) / (b - a), 0.F, 1.F);
        return x * x * (3 - 2 * x);
    }

    // The screen's pointer plane keeps its old place until it is told again, now with the new hotspot
    static void settle() {
        for (const auto& m : State::monitorState()->monitors()) {
            if (!m->m_enabled || !m->m_output || m->m_transform != WL_OUTPUT_TRANSFORM_NORMAL) continue;
            const auto p = Pointer::mgr()->position() - m->m_position;
            if (p.x < 0 || p.y < 0 || p.x >= m->m_size.x || p.y >= m->m_size.y) continue;
            m->m_output->moveCursor(p * m->m_scale, true);
        }
    }
    static void draw(float t) {
        const auto &A = *g_a, &B = *g_b;
        const float e = 1 - std::pow(1 - t, 2.3F), q = A.scale / B.scale;     // q: px of A per px of B
        const int   n = B.n, r = B.r;
        // Both shapes stay where they belong around the hotspot: the old one melts towards it, the new one grows out of it.
        // Sliding one onto the other looked as if the pointer itself moved.
        // The picture is cut so that its hotspot is hardly further in than in the theme's pictures: should the screen show
        // the new picture one refresh before the new place, nothing jumps.
        const int   ox = std::clamp(r - (int)std::ceil(std::max(A.hx / q, B.hx)) - 2, 0, r), oy = std::clamp(r - (int)std::ceil(std::max(A.hy / q, B.hy)) - 2, 0, r);
        const float drop = 1.5F * B.scale * std::sin(M_PI * e);              // it draws together like a drop half way
        const float wa = 1 - smooth(0, 0.22F, e), wb = smooth(0.90F, 1, e);
        std::vector<uint8_t> out(n * n * 4);
        auto body = [&](float x, float y) {
            return (at(A.body, A.n, x * q + A.r, y * q + A.r) / q) * (1 - e) + at(B.body, n, x + r, y + r) * e - drop;
        };
        for (int j = 0; j < n; ++j)
            for (int i = 0; i < n; ++i) {
                const float x = i + ox - r, y = j + oy - r;
                const float s = body(x, y);
                if (s > 5 * B.scale && wa <= 0 && wb <= 0) continue;
                const float axp = x * q + A.r, ayp = y * q + A.r, bxp = x + r, byp = y + r;
                const float k   = (at(A.ink, A.n, axp, ayp) / q) * (1 - e) + at(B.ink, n, bxp, byp) * e - drop;
                const float cs = std::clamp(0.5F - s, 0.F, 1.F), ck = std::min(cs, std::clamp(0.5F - k, 0.F, 1.F));
                const float sh = 0.30F * (1 - smooth(-1.F, 2.6F * B.scale, body(x, y - B.scale))) * (1 - cs);
                const float white = cs - ck;                                  // premultiplied: ink is black
                std::array<float, 4> c{white + 0.07F * ck, white + 0.07F * ck, white + 0.07F * ck, cs + sh};
                if (wa > 0) { const auto o = colour(A, axp, ayp); for (int m = 0; m < 4; ++m) c[m] += (o[m] - c[m]) * wa; }
                if (wb > 0) { const auto o = colour(B, bxp, byp); for (int m = 0; m < 4; ++m) c[m] += (o[m] - c[m]) * wb; }
                uint8_t* p = &out[(j * n + i) * 4];
                auto     b8 = [&](float v) { return (uint8_t)std::lround(std::clamp(v, 0.F, std::min(1.F, c[3])) * 255); };
                p[0] = b8(c[2]); p[1] = b8(c[1]); p[2] = b8(c[0]); p[3] = (uint8_t)std::lround(std::clamp(c[3], 0.F, 1.F) * 255);
            }
        g_frame = makeShared<Pointer::Cursor::CCursorBuffer>(out.data(), Vector2D{(double)n, (double)n}, Vector2D{(double)(r - ox), (double)(r - oy)});
        Pointer::mgr()->setCursorBuffer(g_frame, Vector2D{(r - ox) / B.scale, (r - oy) / B.scale}, B.scale);
        settle();
    }

    static void stop() {
        g_frame.reset();
        g_finish = nullptr;
        g_target.clear();
        if (g_timer) g_timer->updateTimeout(std::nullopt);
    }
    static bool running() { return g_frame && Pointer::mgr()->currentCursorImage().pBuffer == g_frame; }
    static std::chrono::microseconds step() {
        const auto m = g_pHyprRenderer->m_mostHzMonitor.lock();
        return std::chrono::microseconds((int)(1e6 / std::clamp(m ? m->m_refreshRate : 60.F, 50.F, 170.F)));
    }
    static void tick() {
        if (!running()) return stop();                            // someone else set or hid the cursor meanwhile
        const double t = std::chrono::duration<double, std::milli>(Clock::now() - g_start).count() / MS;
        if (t >= 1) {
            const auto done = g_finish;
            stop();
            if (done) done();
            settle();
            return;
        }
        draw(t);
        g_timer->updateTimeout(step());
    }
    // `set` puts the new cursor on screen the normal way; `target` names it so that a repeat doesn't start over
    static void to(const std::string& target, bool allowed, const std::function<void()>& set) {
        const bool again = !target.empty() && running() && target == g_target;
        const auto from  = g_on && g_timer && !again ? onScreen() : nullptr;
        const auto keep  = g_frame;
        const auto left  = g_start;
        set();
        if (again && keep) {                                      // same goal: carry on where it was
            g_start = left;
            draw(std::min(1., std::chrono::duration<double, std::milli>(Clock::now() - g_start).count() / MS));
            g_timer->updateTimeout(step());
            return;
        }
        stop();
        if (!from || !allowed) return;
        const auto next = onScreen();
        if (!next || next == from) return;
        g_a = from; g_b = next; g_target = target; g_finish = set;
        g_start = Clock::now();
        draw(0);
        g_timer->updateTimeout(step());
    }
}
