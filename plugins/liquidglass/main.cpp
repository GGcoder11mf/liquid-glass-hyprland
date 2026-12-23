// liquidglass — real liquid glass for shell layer surfaces.
//
// Hyprland's acrylic blur (decoration:blur:variant = 8) refracts the backdrop through a lens whose shape
// is the surface's box + rounding, and it reads one global clarity. That works for windows, but layer
// surfaces are never rounded, and a menu full of text needs more frost than a clear dock. This plugin:
//
//   1. reads a shape from the layer namespace and hands it to the renderer, so the compositor clips,
//      blurs and refracts the layer along the exact corner the shell draws:
//        ":r22"  radius 22 px      ":f40"  40 % of the short side      ":pill"  a capsule
//   2. lets a surface choose its own lens clarity (0 = frosted … 1 = crystal clear), so the bar and Dock
//      can be clear glass while text-heavy panels and windows stay readable:
//        ":clear"  plugin:liquidglass:clear_clarity   (live config value)
//        ":panel"  plugin:liquidglass:panel_clarity   (live config value)
//        ":c35"    a fixed 0.35
//      anything else uses decoration:blur:acrylic:clarity (that is what windows get)
//
//   e.g. namespace "macos-glass-menu:r12:panel"
//
//   3. ":in" — the lens is not the whole surface but the bounding box of the surface's *input region*.
//      A shell can then draw glass and content (icons, labels…) on one surface and move/resize the
//      glass by updating its input region, which lands in the same commit stream as its pixels: no
//      second surface to keep in sync, no layer-surface resize per frame. Used by the Dock.
//      ":px" (with ":in") — the region can still arrive a frame before or after the pixels, because Qt draws in a
//      thread of its own. With this token the lens box is read from the picture itself: the shell writes it into
//      four 8 px cells in the bottom left corner of the surface (shell/shaders/lenscode.frag), which it lets hang
//      off the screen. Glass and content then cannot disagree, whatever the speed. Used by menus and panels.
//      An extra narrow rectangle on top of the region makes the glass swell there (Dock magnification).
//
// The per-surface clarity travels with the surface's blur shape: it is encoded in the sub-1e-2 digits of
// the rounding power (k · 1e-5, imperceptible), and decoded/stripped when the acrylic shader is set up.
#define WLR_USE_UNSTABLE
#include <hyprland/src/plugins/PluginAPI.hpp>
#include <hyprland/src/render/pass/SurfacePassElement.hpp>
#include <hyprland/src/render/gl/blur/Acrylic.hpp>
#include <hyprland/src/render/gl/blur/Material.hpp>
#include <hyprland/src/render/Shader.hpp>
#include <hyprland/src/desktop/view/LayerSurface.hpp>
#include <hyprland/src/output/Monitor.hpp>
#include <hyprland/src/config/ConfigValue.hpp>
#include <hyprland/src/config/values/types/FloatValue.hpp>
#include <GLES3/gl32.h>
#include <algorithm>
#include <chrono>
#include <charconv>
#include <cmath>
#include <string_view>
#include <unordered_map>
#include <hyprland/src/protocols/core/Compositor.hpp>
#include <hyprland/src/layout/LayoutManager.hpp>
#include <hyprland/src/layout/supplementary/DragController.hpp>
#include <hyprland/src/layout/target/Target.hpp>
#include <hyprland/src/managers/input/InputManager.hpp>
#include <hyprland/src/desktop/view/window/Window.hpp>
#include <hyprland/src/ipc/s2/S2.hpp>
#include <hyprland/src/event/EventBus.hpp>
#include <hyprland/src/protocols/core/DataDevice.hpp>
#include <hyprland/src/desktop/state/FocusState.hpp>
#include <hyprland/src/output/Monitor.hpp>
#include <format>
#include <hyprland/src/desktop/state/WindowState.hpp>
#include <hyprland/src/desktop/view/window/WindowMetadata.hpp>
#include <hyprland/src/desktop/view/window/WindowBackend.hpp>
#include <hyprland/src/desktop/view/animationControllers/WindowAnimationController.hpp>
extern "C" {
#include <lauxlib.h>
}

inline HANDLE         PHANDLE      = nullptr;
inline CFunctionHook* g_pCtorHook  = nullptr;
inline CFunctionHook* g_pFinishHook = nullptr;
inline SP<Config::Values::CFloatValue> g_clearClarity, g_panelClarity;

static constexpr float CODE_STEP = 1e-5F;   // clarity code k (1..101) adds k·1e-5 (< 0.0011) to the rounding power

struct SGlassSpec {
    double radius   = -1;   // px, < 0 = no shape
    double radiusF  = -1;   // fraction of the short side (":fNN"), resolved against the lens box
    bool   pill     = false;
    int    clarity  = -1;   // 0..100, < 0 = global
    bool   inRegion = false;
    bool   coded    = false;
};

// ":in" lenses seen this frame, keyed by surface; matched to the blur pass by the surface box size
struct SInLens {
    double surfW = 0, surfH = 0;               // surface box, device px
    double x = 0, y = 0, w = 0, h = 0;          // lens box inside it, device px (top-left origin)
    double radius = 0;                          // device px
    int    clarity = -1;
    float  power = 2.F;
    float  unit  = 1.F;                          // device px per logical px
    double bumpX = 0, bumpH = 0, bumpW = 0;      // swell of the top edge (centre in the surface, height, half width), device px
    unsigned tex = 0;                           // ":px": the surface's texture …
    float    cell = 0;                          // … and the size of a code cell in it, px
    std::chrono::steady_clock::time_point seen;  // last frame this lens was submitted
};
static std::unordered_map<const void*, SInLens> g_inLenses;

static bool parseInt(std::string_view s, int& out) {
    auto [p, ec] = std::from_chars(s.data(), s.data() + s.size(), out);
    return ec == std::errc{} && p == s.data() + s.size() && out >= 0;
}

static SGlassSpec specFor(const std::string& ns, double shortSide) {
    SGlassSpec spec;
    size_t     pos = ns.find(':');
    while (pos != std::string::npos) {
        const size_t     next = ns.find(':', pos + 1);
        std::string_view tok{ns.data() + pos + 1, (next == std::string::npos ? ns.size() : next) - pos - 1};
        int              v = 0;
        if (tok == "pill") {
            spec.radius = shortSide / 2.0;
            spec.pill   = true;
        } else if (tok == "in")
            spec.inRegion = true;
        else if (tok == "px")
            spec.coded = true;
        else if (tok.size() > 1 && tok[0] == 'r' && parseInt(tok.substr(1), v))
            spec.radius = v;
        else if (tok.size() > 1 && tok[0] == 'f' && parseInt(tok.substr(1), v)) {
            spec.radius  = shortSide * v / 100.0;
            spec.radiusF = v / 100.0;
        }
        else if (tok == "clear")
            spec.clarity = (int)std::lround(std::clamp(g_clearClarity->value(), 0.F, 1.F) * 100.F);
        else if (tok == "panel")
            spec.clarity = (int)std::lround(std::clamp(g_panelClarity->value(), 0.F, 1.F) * 100.F);
        else if (tok.size() > 1 && tok[0] == 'c' && parseInt(tok.substr(1), v))
            spec.clarity = std::min(v, 100);
        pos = next;
    }
    return spec;
}

// ── 1. shape (and clarity code) for shell layers ──
typedef void (*origCtor)(void*, const CSurfacePassElement::SRenderData&);
static void hkCtor(void* thisptr, const CSurfacePassElement::SRenderData& data) {
    if (data.pLS && !data.popup) {
        const double shortSide = std::min(data.w, data.h);
        const auto   spec      = specFor(data.pLS->m_namespace, shortSide);
        if (spec.inRegion) {
            // lens = input region extents (surface-local logical px). The surface itself stays square.
            const void* key = data.surface.get();
            if (data.surface) {
                CRegion region = data.surface->m_current.input.copy();
                region.intersect(CBox{0, 0, data.w, data.h});
                const CBox ext = region.getExtents();
                if (spec.coded && data.texture && data.texture->m_texID && data.w > 0) {
                    static auto  PPOWER = CConfigValue<Config::FLOAT>("decoration:rounding_power");
                    const double scale  = data.pMonitor ? data.pMonitor->m_scale : 1.0;
                    g_inLenses[key]     = SInLens{.surfW = data.w * scale, .surfH = data.h * scale, .radius = std::max(spec.radius, 0.0) * scale, .clarity = spec.clarity,
                                                  .power = std::round(*PPOWER * 100.F) / 100.F, .unit = (float)scale, .tex = data.texture->m_texID,
                                                  .cell = (float)(8.0 * data.texture->m_size.x / data.w), .seen = std::chrono::steady_clock::now()};
                } else if (!region.empty() && ext.w > 2 && ext.h > 2) {
                    static auto  PPOWER = CConfigValue<Config::FLOAT>("decoration:rounding_power");
                    const double scale  = data.pMonitor ? data.pMonitor->m_scale : 1.0;
                    const double ss     = std::min(ext.w, ext.h);
                    double       r      = spec.pill ? ss / 2.0 : spec.radiusF >= 0 ? ss * spec.radiusF : std::max(spec.radius, 0.0);
                    r                   = std::min(r, ss / 2.0);
                    SInLens lens{.surfW = data.w * scale, .surfH = data.h * scale, .x = ext.x * scale, .y = ext.y * scale, .w = ext.w * scale, .h = ext.h * scale,
                                 .radius = r * scale, .clarity = spec.clarity,
                                 .power = (r >= ss / 2.0 - 0.5) ? 2.F : std::round(*PPOWER * 100.F) / 100.F};
                    // a second, narrow rectangle standing on the top edge = "the glass swells here": its centre and
                    // height are the swell's, a sixteenth of the swell's width is its width
                    for (const auto& r2 : region.getRects()) {
                        const double w2 = r2.x2 - r2.x1, h2 = r2.y2 - r2.y1;
                        if (r2.y1 == ext.y && w2 < ext.w * 0.6 && h2 < ext.h - 8) {
                            lens.bumpX = (r2.x1 + r2.x2) / 2.0 * scale;
                            lens.bumpH = h2 * scale;
                            lens.bumpW = w2 * 8.0 * scale;
                            lens.y += lens.bumpH;
                            lens.h -= lens.bumpH;
                            const double s2 = std::min(ext.w, ext.h - h2);
                            lens.radius     = (spec.pill ? s2 / 2.0 : spec.radiusF >= 0 ? s2 * spec.radiusF : std::min(std::max(spec.radius, 0.0), s2 / 2.0)) * scale;
                        }
                        break;
                    }
                    lens.seen       = std::chrono::steady_clock::now();
                    g_inLenses[key] = lens;
                } else
                    g_inLenses.erase(key);
            }
        } else if (spec.radius >= 0) {
            static auto  PPOWER = CConfigValue<Config::FLOAT>("decoration:rounding_power");
            const double scale  = data.pMonitor ? data.pMonitor->m_scale : 1.0;
            const bool   pill   = spec.radius >= shortSide / 2.0 - 0.5;
            float        power  = pill ? 2.0F : std::round(*PPOWER * 100.F) / 100.F;   // a capsule's ends are true semicircles
            if (spec.clarity >= 0)
                power += (spec.clarity + 1) * CODE_STEP;
            auto copy          = data;
            copy.dontRound     = false;
            copy.rounding      = (int)std::round(std::min(spec.radius, shortSide / 2.0) * scale) + 1;   // the renderer subtracts 1 "for borders"
            copy.roundingPower = power;
            ((origCtor)g_pCtorHook->m_original)(thisptr, copy);
            return;
        }
    }
    ((origCtor)g_pCtorHook->m_original)(thisptr, data);
}

// our own uniform in shaders/hypr/acrylicfinish.frag (absent from Hyprland's stock shader: then a no-op)
static void setSwell(float x, float halfWidth, float height) {
    GLint prog = 0;
    glGetIntegerv(GL_CURRENT_PROGRAM, &prog);
    static GLint lastProg = -1, loc = -1;
    if (prog != lastProg) {
        lastProg = prog;
        loc      = prog > 0 ? glGetUniformLocation(prog, "lgSwell") : -1;
    }
    if (loc >= 0)
        glUniform3f(loc, x, std::max(halfWidth, 1.F), height);
}

// ":px" lens: hand the surface's own texture to the finish shader (lgCode, lgSurf in acrylicfinish.frag)
static void setCode(unsigned tex, float x, float y, float scale, float cell) {
    GLint prog = 0;
    glGetIntegerv(GL_CURRENT_PROGRAM, &prog);
    static GLint lastProg = -1, locTex = -1, locSurf = -1;
    if (prog != lastProg) {
        lastProg = prog;
        locTex   = prog > 0 ? glGetUniformLocation(prog, "lgCode") : -1;
        locSurf  = prog > 0 ? glGetUniformLocation(prog, "lgSurf") : -1;
    }
    if (locTex < 0 || locSurf < 0)
        return;
    constexpr int UNIT = 7;
    glUniform1i(locTex, UNIT);      // always its own unit, also when unused
    glUniform4f(locSurf, x, y, scale, tex ? cell : 0.F);
    if (!tex)
        return;
    GLint active = GL_TEXTURE0;
    glGetIntegerv(GL_ACTIVE_TEXTURE, &active);
    glActiveTexture(GL_TEXTURE0 + UNIT);
    glBindTexture(GL_TEXTURE_2D, tex);
    glTexParameteri(GL_TEXTURE_2D, GL_TEXTURE_MIN_FILTER, GL_LINEAR);      // no mipmaps: otherwise it reads as black
    glActiveTexture(active);
}

// ── 2. per-surface clarity in the acrylic shader ──
typedef void (*origFinish)(const Render::GL::CAcrylicBlurMaterial*, Render::CRenderContext&, WP<CShader>, const Render::GL::SBlurMaterialContext&);
static void hkFinish(const Render::GL::CAcrylicBlurMaterial* thisptr, Render::CRenderContext& ctx, WP<CShader> shader, const Render::GL::SBlurMaterialContext& context) {
    ((origFinish)g_pFinishHook->m_original)(thisptr, ctx, shader, context);

    const auto& shape = context.blurContext.shape;
    if (!shape || !shader)
        return;
    setSwell(0.F, 1.F, 0.F);
    setCode(0, 0.F, 0.F, 1.F, 0.F);

    // ":in" surface? (match by surface box size; the lens box is relative to it)
    {
        const SInLens* best = nullptr;
        const auto     now  = std::chrono::steady_clock::now();
        std::erase_if(g_inLenses, [&](const auto& e) { return now - e.second.seen > std::chrono::milliseconds(250); });   // closed surfaces
        for (const auto& [k, l] : g_inLenses) {
            if (std::abs(l.surfW - shape->box.w) < 2.0 && std::abs(l.surfH - shape->box.h) < 2.0) {
                best = &l;
                break;
            }
        }
        if (best) {
            const double sx = shape->box.w / std::max(best->surfW, 1.0), sy = shape->box.h / std::max(best->surfH, 1.0);
            if (best->tex) {
                shader->setUniformFloat(SHADER_ACRYLIC_RADIUS, (float)(best->radius * std::min(sx, sy)));
                shader->setUniformFloat(SHADER_ACRYLIC_ROUNDING_POWER, std::max(best->power, 1.F));
                if (best->clarity >= 0)
                    shader->setUniformFloat(SHADER_ACRYLIC_CLARITY, best->clarity / 100.F);
                setCode(best->tex, (float)shape->box.x, (float)shape->box.y, (float)sx * best->unit, best->cell);
                return;
            }
            // the shape box is in the same top-left-origin space as the surface box
            const double y = shape->box.y + best->y * sy;
            shader->setUniformFloat4(SHADER_ACRYLIC_EXTENT, (float)(shape->box.x + best->x * sx), (float)y, (float)(best->w * sx), (float)(best->h * sy));
            shader->setUniformFloat(SHADER_ACRYLIC_RADIUS, (float)(best->radius * std::min(sx, sy)));
            shader->setUniformFloat(SHADER_ACRYLIC_ROUNDING_POWER, std::max(best->power, 1.F));
            if (best->clarity >= 0)
                shader->setUniformFloat(SHADER_ACRYLIC_CLARITY, best->clarity / 100.F);
            setSwell((float)(shape->box.x + best->bumpX * sx), (float)(best->bumpW * sx), (float)(best->bumpH * sy));
            return;
        }
    }

    const float power = shape->roundingPower;
    const float base  = std::round(power * 100.F) / 100.F;
    const int   code  = (int)std::lround((power - base) / CODE_STEP);
    if (code < 1 || code > 101)
        return;
    shader->setUniformFloat(SHADER_ACRYLIC_ROUNDING_POWER, std::max(base, 1.F));
    shader->setUniformFloat(SHADER_ACRYLIC_CLARITY, (code - 1) / 100.F);
}

// ── 3. dragging a window to an edge of the screen ──
// Tells the shell (socket2 "custom" events) which part of the screen the window would fill if it were let go here:
//   macos-snap,<zone>,<address>,<x>,<y>    the zone changed: fill left right tl tr bl br, or empty
//   macos-drop,<zone>,<address>,<x>,<y>    let go
// shell/modules/Snap.qml shows the glass preview, MAC.drop() in windows.lua places the window.
static CHyprSignalListener g_dragMotion, g_dragEnd;
static std::string         g_zone;
static uintptr_t           g_dragged = 0;
static Vector2D            g_dragFrom;

static void tell(const char* what, const Vector2D& p) {
    IPC::Socket2::sock()->postEvent({.event = "custom", .data = std::format("{},{},{:x},{},{}", what, g_zone, g_dragged, (int)p.x, (int)p.y)});
}
static void onDragMotion() {
    const auto& dc = g_layoutManager->dragController();
    const auto  t  = dc->target();
    const auto  w  = t ? t->window() : nullptr;
    if (!w || dc->mode() != MBIND_MOVE || !w->isFloating())
        return;
    const auto pos = g_pInputManager->getMouseCoordsInternal();
    const auto m   = w->m_monitor.lock();
    if (!m)
        return;
    if (g_dragged != (uintptr_t)w.get()) {
        g_dragged  = (uintptr_t)w.get();
        g_dragFrom = pos;
        g_zone.clear();
    }
    const double x = pos.x - m->m_position.x, y = pos.y - m->m_position.y, W = m->m_size.x, H = m->m_size.y;
    const double EDGE = g_zone.empty() ? 5 : 24;              // easy to stay in, hard to hit by accident
    const bool   l = x <= EDGE, r = x >= W - 1 - EDGE, top = y <= EDGE, bottom = y >= H - 1 - EDGE;
    std::string  z;
    if (l || r)
        z = y < H * 0.2 ? (l ? "tl" : "tr") : y > H * 0.8 ? (l ? "bl" : "br") : (l ? "left" : "right");
    else if (top)
        z = x < W * 0.12 ? "tl" : x > W * 0.88 ? "tr" : "fill";
    else if (bottom && (x < W * 0.12 || x > W * 0.88))
        z = x < W * 0.5 ? "bl" : "br";
    if (z != g_zone) {
        g_zone = z;
        tell("macos-snap", pos);
    }
}
static void onDragEnd() {
    if (!g_dragged)
        return;
    const auto pos = g_pInputManager->getMouseCoordsInternal();
    if (!g_zone.empty() || pos.distance(g_dragFrom) > 12)
        tell("macos-drop", pos);
    g_dragged = 0;
    g_zone.clear();
}

// ── 4. dragging files, text or pictures ──
//   macos-carry,shake,<x>,<y>   the pointer is shaken with something in hand: open the shelf (shell/modules/Shelf.qml)
//   macos-carry,top,<x>,<y>     … or rests at the middle of the top edge
//   macos-carry,end,<x>,<y>     let go
static CHyprSignalListener g_mouseMove, g_button, g_sizeOpen, g_sizeClose, g_sizeExit;
static CHyprSignalListener g_keys, g_opened, g_kbFocus, g_newField, g_middle;
static bool                g_carry = false, g_carryTold = false;
static double              g_turnX = 0;
static int                 g_dir = 0, g_turns = 0;
static std::chrono::steady_clock::time_point g_turnAt, g_topAt;

static void carry(const char* what, const Vector2D& p) {
    IPC::Socket2::sock()->postEvent({.event = "custom", .data = std::format("macos-carry,{},{},{}", what, (int)p.x, (int)p.y)});
}
static void onMouse(const Vector2D& pos) {
    if (!PROTO::data || !PROTO::data->dndActive()) {
        if (g_carry) {
            g_carry = false;
            carry("end", pos);
        }
        return;
    }
    const auto now = std::chrono::steady_clock::now();
    if (!g_carry) {
        g_carry = true;
        g_carryTold = false;
        g_dir = g_turns = 0;
        g_turnX = pos.x;
        g_turnAt = g_topAt = now;
    }
    if (g_carryTold)
        return;
    const double dx = pos.x - g_turnX;
    if (g_dir == 0 || dx * g_dir > 0) {          // still the same way: the turning point moves along
        if (g_dir == 0 && std::abs(dx) > 30)
            g_dir = dx > 0 ? 1 : -1;
        if (g_dir != 0)
            g_turnX = pos.x;
    } else if (std::abs(dx) > 45) {              // turned round
        g_turns = now - g_turnAt < std::chrono::milliseconds(420) ? g_turns + 1 : 1;
        g_turnAt = now;
        g_dir = -g_dir;
        g_turnX = pos.x;
    }
    const auto m    = Desktop::focusState()->monitor();
    const bool atTop = m && pos.y - m->m_position.y < 34 && std::abs(pos.x - m->m_position.x - m->m_size.x / 2) < 260;
    if (!atTop)
        g_topAt = now;
    if (g_turns >= 4 || (atTop && now - g_topAt > std::chrono::milliseconds(180))) {
        carry(g_turns >= 4 ? "shake" : "top", pos);
        g_carryTold = true;
        g_turns = 0;
    }
}

// ── 5. windows grow out of their icon and shrink back into it ──
// hl.plugin.liquidglass.icons("class=x,y;class=x,y;…")  where the Dock keeps each app (global logical px, icon centre)
// hl.plugin.liquidglass.from("class", x, y)             the next window of that app comes from here instead (Launchpad)
// hl.plugin.liquidglass.fly(true | false)
// Everything else (timing, curves, the fade) stays Hyprland's own windowsIn / windowsOut.
struct SOrigin { Vector2D at; std::chrono::steady_clock::time_point until; };
static std::unordered_map<std::string, Vector2D> g_icons;
static std::unordered_map<std::string, SOrigin>  g_from;
static bool           g_fly = true;
static CFunctionHook *g_inHook = nullptr, *g_outHook = nullptr;
using SAnimCtx = Animation::SViewAnimationContext;
typedef SAnimCtx (*origAnimate)(const void*);

static std::string lower(std::string s) { std::ranges::transform(s, s.begin(), [](unsigned char c) { return std::tolower(c); }); return s; }

static bool wantsFlight(Desktop::View::CWindow* w) {
    if (!g_fly || !w || w->backend().traits().suggestsNoBorder || w->backend().parent())
        return false;                                                  // dialogs open in the middle, like sheets
    const auto size = w->size(Desktop::View::IGeometric::GEOMETRIC_GOAL);
    return size.x >= 240 && size.y >= 160;
}
static void toIcon(const Vector2D& icon, const Vector2D& pos, const Vector2D& size, Vector2D& outPos, Vector2D& outSize) {
    const double k = 54.0 / std::max(size.x, size.y);                  // same proportions, as big as the icon
    outSize        = size * k;
    outPos         = icon - outSize / 2.0;
}
static bool flying(Desktop::View::CWindow* w, bool open, Vector2D& icon) {
    if (!wantsFlight(w))
        return false;
    const std::string cls = lower(w->metadata().appID());
    if (cls.empty())
        return false;
    if (open) {
        if (const auto f = g_from.find(cls); f != g_from.end()) {
            const auto o = f->second;
            g_from.erase(f);
            if (std::chrono::steady_clock::now() < o.until) {
                icon = o.at;
                return true;
            }
        }
    }
    // a second window of an app that is already there opens and closes where it stands
    for (const auto& o : Desktop::windowState()->windows())
        if (o && o.get() != w && o->mapped() && !o->isHidden() && lower(o->metadata().appID()) == cls)
            return false;
    const auto i = g_icons.find(cls);
    if (i == g_icons.end())
        return false;
    icon = i->second;
    // only on the screen the Dock is on
    const auto m = w->m_monitor.lock();
    return m && icon.x >= m->m_position.x && icon.x <= m->m_position.x + m->m_size.x && icon.y >= m->m_position.y && icon.y <= m->m_position.y + m->m_size.y + 80;
}
static Desktop::View::CWindow* windowOf(const void* controller) {      // CWindowAnimationController: vtable, then its window
    return *reinterpret_cast<Desktop::View::CWindow* const*>(reinterpret_cast<const char*>(controller) + sizeof(void*));
}
static_assert(sizeof(Desktop::View::CWindowAnimationController) == 2 * sizeof(void*));
static SAnimCtx hkAnimateIn(const void* self) {
    auto     ctx = ((origAnimate)g_inHook->m_original)(self);
    Vector2D icon;
    if (flying(windowOf(self), true, icon))
        toIcon(icon, ctx.pos.to, ctx.size.to, ctx.pos.from, ctx.size.from);
    return ctx;
}
static SAnimCtx hkAnimateOut(const void* self) {
    auto       ctx  = ((origAnimate)g_outHook->m_original)(self);
    auto* const w   = windowOf(self);
    Vector2D   icon;
    if (flying(w, false, icon))
        toIcon(icon, ctx.pos.from, ctx.size.from, ctx.pos.to, ctx.size.to);
    return ctx;
}
// Many apps (terminals, GTK) blank their window before it goes away, and Hyprland takes the picture for the closing
// animation after that: only an empty frame would shrink. Keep the last picture for just that moment.
struct SLast { CWLSurfaceResource* surf = nullptr; SP<Render::ITexture> tex; Vector2D size, bufferSize; };
static SLast          g_last;
static CFunctionHook *g_commitHook = nullptr, *g_snapHook1 = nullptr, *g_snapHook2 = nullptr;
typedef void (*origCommit)(CWLSurfaceResource*, SSurfaceState&);
typedef SP<Render::IFramebuffer> (*origSnap1)(void*, PHLWINDOW);
typedef SP<Render::IFramebuffer> (*origSnap2)(void*, PHLWINDOW, Render::eSceneMode);

static void hkCommit(CWLSurfaceResource* self, SSurfaceState& state) {
    const bool blanks = self->m_mapped && state.updated.bits.buffer && !state.buffer && self->m_current.texture;
    if (blanks)
        g_last = {self, self->m_current.texture, self->m_current.size, self->m_current.bufferSize};
    ((origCommit)g_commitHook->m_original)(self, state);
    if (blanks)
        g_last = {};
}
template <typename F>
static SP<Render::IFramebuffer> withLast(const PHLWINDOW& w, F&& take) {
    const auto surf = w && w->wlSurface() ? w->wlSurface()->resource() : nullptr;
    if (!surf || g_last.surf != surf.get() || surf->m_current.texture)
        return take();
    auto&      c    = surf->m_current;
    const auto size = c.size, buf = c.bufferSize;
    c.texture    = g_last.tex;
    c.size       = g_last.size;
    c.bufferSize = g_last.bufferSize;
    auto fb      = take();
    c.texture.reset();
    c.size       = size;
    c.bufferSize = buf;
    return fb;
}
static SP<Render::IFramebuffer> hkSnap1(void* self, PHLWINDOW w) {
    return withLast(w, [&] { return ((origSnap1)g_snapHook1->m_original)(self, w); });
}
static SP<Render::IFramebuffer> hkSnap2(void* self, PHLWINDOW w, Render::eSceneMode mode) {
    return withLast(w, [&] { return ((origSnap2)g_snapHook2->m_original)(self, w, mode); });
}
static int luaIcons(lua_State* L) {
    std::string_view s = luaL_checkstring(L, 1);
    g_icons.clear();
    while (!s.empty()) {
        const auto  end = s.find(';');
        const auto  one = std::string{s.substr(0, end)};
        const auto  eq  = one.rfind('=');
        double      x = 0, y = 0;
        if (eq != std::string::npos && eq > 0 && sscanf(one.c_str() + eq + 1, "%lf,%lf", &x, &y) == 2)
            g_icons[lower(one.substr(0, eq))] = {x, y};
        if (end == std::string_view::npos)
            break;
        s.remove_prefix(end + 1);
    }
    return 0;
}
static int luaFrom(lua_State* L) {
    g_from[lower(luaL_checkstring(L, 1))] = {{luaL_checknumber(L, 2), luaL_checknumber(L, 3)}, std::chrono::steady_clock::now() + std::chrono::seconds(12)};
    return 0;
}
static int luaFly(lua_State* L) {
    g_fly = lua_toboolean(L, 1);
    return 0;
}

#include "cursor.hpp"
#include "edges.hpp"
#include "typing.hpp"
#include "sticky.hpp"
#include "requests.hpp"
#include "alone.hpp"
#include "sizes.hpp"

static CFunctionHook *g_nameHook = nullptr, *g_surfHook = nullptr;
typedef void (*origName)(void*, const std::string&);
typedef void (*origSurf)(void*, SP<Desktop::View::CWLSurface>, const Vector2D&);
static void hkName(void* self, const std::string& wanted) {
    // a Mac shows the double arrow on every edge; hovering and dragging then share one pointer
    static const std::unordered_map<std::string_view, const char*> MAC = {
        {"left_side", "size_hor"}, {"right_side", "size_hor"}, {"e-resize", "size_hor"}, {"w-resize", "size_hor"}, {"ew-resize", "size_hor"},
        {"top_side", "size_ver"}, {"bottom_side", "size_ver"}, {"n-resize", "size_ver"}, {"s-resize", "size_ver"}, {"ns-resize", "size_ver"},
        {"top_left_corner", "size_fdiag"}, {"bottom_right_corner", "size_fdiag"}, {"nw-resize", "size_fdiag"}, {"se-resize", "size_fdiag"}, {"nwse-resize", "size_fdiag"},
        {"top_right_corner", "size_bdiag"}, {"bottom_left_corner", "size_bdiag"}, {"ne-resize", "size_bdiag"}, {"sw-resize", "size_bdiag"}, {"nesw-resize", "size_bdiag"}};
    const auto        it   = MAC.find(wanted);
    const std::string name = it == MAC.end() ? wanted : it->second;
    // the spinning ones move by themselves
    const bool still = name != "wait" && name != "progress" && name != "watch" && name != "left_ptr_watch";
    Morph::to(name, still, [self, name] { ((origName)g_nameHook->m_original)(self, name); });
}
static void hkSurf(void* self, SP<Desktop::View::CWLSurface> surf, const Vector2D& hot) {
    Morph::to("", !!surf, [self, weak = WP<Desktop::View::CWLSurface>(surf), hot] { ((origSurf)g_surfHook->m_original)(self, weak.lock(), hot); });
}
static int luaMorph(lua_State* L) {
    Morph::g_on = lua_toboolean(L, 1);
    return 0;
}

static int luaClicks(lua_State* L) {
    Edges::g_clicks = lua_toboolean(L, 1);
    return 0;
}

static int luaReplacements(lua_State* L) {
    Typing::set(luaL_optstring(L, 1, ""));
    return 0;
}
// insert(text): true if the field took it; otherwise the shell is asked to paste it
static int luaInsert(lua_State* L) {
    const bool ok = Typing::insert(luaL_checkstring(L, 1));
    if (!ok) IPC::Socket2::sock()->postEvent({.event = "custom", .data = "macos-paste"});
    lua_pushboolean(L, ok);
    return 1;
}
static int luaSticky(lua_State* L) { Sticky::set(lua_toboolean(L, 1)); return 0; }
static int luaCaret(lua_State*) {
    CBox b;
    const bool ok = Typing::caret(b);
    IPC::Socket2::sock()->postEvent({.event = "custom", .data = ok ? std::format("macos-caret,{},{},{},{}", (int)b.x, (int)b.y, (int)b.width, (int)b.height) : "macos-caret"});
    return 0;
}

APICALL EXPORT std::string PLUGIN_API_VERSION() { return HYPRLAND_API_VERSION; }

static CFunctionHook* hookByName(const std::string& name, const std::string& demangled, void* dest) {
    for (auto& fn : HyprlandAPI::findFunctionsByName(PHANDLE, name)) {
        if (fn.demangled.find(demangled) == std::string::npos)
            continue;
        auto hook = HyprlandAPI::createFunctionHook(PHANDLE, fn.address, dest);
        if (hook && hook->hook())
            return hook;
        return nullptr;
    }
    return nullptr;
}

APICALL EXPORT PLUGIN_DESCRIPTION_INFO PLUGIN_INIT(HANDLE handle) {
    PHANDLE = handle;
    if (std::string{__hyprland_api_get_hash()} != std::string{__hyprland_api_get_client_hash()})
        throw std::runtime_error("[liquidglass] version mismatch");

    // first: when this fails (another copy is loaded) nothing else may stay behind, or the compositor would call code that is gone
    g_pCtorHook = hookByName("CSurfacePassElement", "CSurfacePassElement::CSurfacePassElement(CSurfacePassElement::SRenderData const&)", (void*)&hkCtor);
    if (!g_pCtorHook)
        throw std::runtime_error("[liquidglass] could not hook CSurfacePassElement");

    g_clearClarity = makeShared<Config::Values::CFloatValue>("plugin:liquidglass:clear_clarity", "Lens clarity of ':clear' layers (bar, dock…)", 1.F,
                                                             Config::Values::SFloatValueOptions{.min = 0.F, .max = 1.F});
    g_panelClarity = makeShared<Config::Values::CFloatValue>("plugin:liquidglass:panel_clarity", "Lens clarity of ':panel' layers (menus, popovers…)", 0.F,
                                                             Config::Values::SFloatValueOptions{.min = 0.F, .max = 1.F});
    HyprlandAPI::addConfigValueV2(PHANDLE, g_clearClarity);
    HyprlandAPI::addConfigValueV2(PHANDLE, g_panelClarity);
    Alone::g_on = makeShared<Config::Values::CBoolValue>("plugin:liquidglass:focus_alone", "Focus a window that overlaps no other when the pointer rests on it", false);
    HyprlandAPI::addConfigValueV2(PHANDLE, Alone::g_on);
    Sizes::g_on = makeShared<Config::Values::CBoolValue>("plugin:liquidglass:keep_sizes", "Windows open at the size they were closed with", true);
    HyprlandAPI::addConfigValueV2(PHANDLE, Sizes::g_on);
    Sizes::load();
    g_sizeOpen  = Event::bus()->m_events.window.openEarly.listen([](PHLWINDOW w) { Sizes::opening(w); });
    g_sizeClose = Event::bus()->m_events.window.close.listen([](PHLWINDOW w) { Sizes::closing(w); });
    g_opened    = Event::bus()->m_events.window.open.listen([](PHLWINDOW w) { Requests::watch(w); });
    Requests::start();
    g_sizeExit  = Event::bus()->m_events.exit.listen([] { Sizes::leaving(); });
    Alone::g_timer = makeShared<CEventLoopTimer>(std::nullopt, [](SP<CEventLoopTimer>, void*) { Alone::tick(); }, nullptr);
    g_pEventLoopManager->addTimer(Alone::g_timer);

    // optional: without it every surface simply uses the global clarity
    g_pFinishHook = hookByName("bindFinish", "CAcrylicBlurMaterial::bindFinish", (void*)&hkFinish);

    // optional too: without them windows zoom in place
    g_inHook  = hookByName("animateIn", "CWindowAnimationController::animateIn", (void*)&hkAnimateIn);
    g_outHook = hookByName("animateOut", "CWindowAnimationController::animateOut", (void*)&hkAnimateOut);
    g_commitHook = hookByName("commitState", "CWLSurfaceResource::commitState", (void*)&hkCommit);
    if (g_commitHook) {
        g_snapHook1 = hookByName("makeSnapshotFB", "CWindow>)", (void*)&hkSnap1);
        g_snapHook2 = hookByName("makeSnapshotFB", "CWindow>, Render::eSceneMode)", (void*)&hkSnap2);
    }
    // optional: without them the pointer swaps pictures, and only the outside of a window edge resizes
    Morph::g_timer = makeShared<CEventLoopTimer>(std::nullopt, [](SP<CEventLoopTimer>, void*) { Morph::tick(); }, nullptr);
    g_pEventLoopManager->addTimer(Morph::g_timer);
    g_nameHook = hookByName("setCursorFromName", "Cursor::CCursorManager::setCursorFromName", (void*)&hkName);
    g_surfHook = hookByName("setCursorSurface", "Cursor::CCursorManager::setCursorSurface", (void*)&hkSurf);
    HyprlandAPI::addLuaFunction(PHANDLE, "liquidglass", "morph", ::luaMorph);
    Edges::g_iconHook  = hookByName("setCursorIconOnBorder", "CInputManager::setCursorIconOnBorder", (void*)&Edges::hkIcon);
    Edges::g_beginHook = hookByName("beginDragTarget", "CLayoutManager::beginDragTarget", (void*)&Edges::hkBegin);
    if (Edges::g_iconHook && Edges::g_beginHook)
        g_button = Event::bus()->m_events.input.mouse.button.listen([](IPointer::SButtonEvent e, Event::SCallbackInfo& info) { Edges::onButton(e, info); });
    // Selections are kept for Look Up and "Speak selection", but a middle click must not paste them (as on a Mac): the app
    // hears that its selection is gone before it hears of the click.
    g_middle = Event::bus()->m_events.input.mouse.button.listen([](IPointer::SButtonEvent e, Event::SCallbackInfo&) {
        if (e.state == WL_POINTER_BUTTON_STATE_RELEASED) Sticky::click();
        if (e.button == BTN_MIDDLE && e.state == WL_POINTER_BUTTON_STATE_PRESSED && g_pSeatManager->m_selection.currentPrimarySelection) g_pSeatManager->setCurrentPrimarySelection(nullptr);
    });

    HyprlandAPI::addLuaFunction(PHANDLE, "liquidglass", "clicks", ::luaClicks);
    HyprlandAPI::addLuaFunction(PHANDLE, "liquidglass", "replacements", ::luaReplacements);
    HyprlandAPI::addLuaFunction(PHANDLE, "liquidglass", "insert", ::luaInsert);
    HyprlandAPI::addLuaFunction(PHANDLE, "liquidglass", "caret", ::luaCaret);
    g_kbFocus = Event::bus()->m_events.input.keyboard.focus.listen([](SP<CWLSurfaceResource> s) { Typing::focus(s); });
    Typing::focus(Desktop::focusState()->surface());
    // Firefox makes its text field object only once it already has the keyboard
    if (PROTO::textInputV3) g_newField = PROTO::textInputV3->m_events.newTextInput.listen([](WP<CTextInputV3>) { if (Typing::g_focus) Typing::focus(Typing::g_focus.lock()); });
    g_keys = Event::bus()->m_events.input.keyboard.key.listen([](IKeyboard::SKeyEvent e, Event::SCallbackInfo& info) { if (info.cancelled) return; Sticky::key(e); Typing::key(e); });
    Sticky::start();
    HyprlandAPI::addLuaFunction(PHANDLE, "liquidglass", "sticky", ::luaSticky);
    HyprlandAPI::addLuaFunction(PHANDLE, "liquidglass", "icons", ::luaIcons);
    HyprlandAPI::addLuaFunction(PHANDLE, "liquidglass", "from", ::luaFrom);
    HyprlandAPI::addLuaFunction(PHANDLE, "liquidglass", "fly", ::luaFly);

    g_dragMotion = g_layoutManager->dragController()->m_events.motion.listen([] { onDragMotion(); });
    g_dragEnd    = g_layoutManager->dragController()->m_events.ended.listen([] { onDragEnd(); });

    g_mouseMove = Event::bus()->m_events.input.mouse.move.listen([](const Vector2D& pos, Event::SCallbackInfo&) { onMouse(pos); Alone::moved(pos); });

    HyprlandAPI::reloadConfig();   // apply plugin:liquidglass:* values the config/shell already set
    return {"liquidglass", "Rounded, per-surface refracting lens for shell layer surfaces", "macos rice", "2.3"};
}

APICALL EXPORT void PLUGIN_EXIT() {
    g_dragMotion.reset();
    g_dragEnd.reset();
    g_mouseMove.reset();
    g_sizeOpen.reset(); g_sizeClose.reset(); g_sizeExit.reset();
    g_button.reset(); g_keys.reset(); g_opened.reset(); g_kbFocus.reset(); g_newField.reset(); g_middle.reset(); Sticky::stop(); Typing::bye(); Requests::g_all.clear();
    if (Morph::running() && Morph::g_finish) Morph::g_finish();
    Morph::stop();
    if (Morph::g_timer && g_pEventLoopManager) g_pEventLoopManager->removeTimer(Morph::g_timer);
    Morph::g_timer.reset();
    if (Alone::g_timer && g_pEventLoopManager) g_pEventLoopManager->removeTimer(Alone::g_timer);
    Alone::g_timer.reset();
}
