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

    g_clearClarity = makeShared<Config::Values::CFloatValue>("plugin:liquidglass:clear_clarity", "Lens clarity of ':clear' layers (bar, dock…)", 1.F,
                                                             Config::Values::SFloatValueOptions{.min = 0.F, .max = 1.F});
    g_panelClarity = makeShared<Config::Values::CFloatValue>("plugin:liquidglass:panel_clarity", "Lens clarity of ':panel' layers (menus, popovers…)", 0.F,
                                                             Config::Values::SFloatValueOptions{.min = 0.F, .max = 1.F});
    HyprlandAPI::addConfigValueV2(PHANDLE, g_clearClarity);
    HyprlandAPI::addConfigValueV2(PHANDLE, g_panelClarity);

    g_pCtorHook = hookByName("CSurfacePassElement", "CSurfacePassElement::CSurfacePassElement(CSurfacePassElement::SRenderData const&)", (void*)&hkCtor);
    if (!g_pCtorHook)
        throw std::runtime_error("[liquidglass] could not hook CSurfacePassElement");
    // optional: without it every surface simply uses the global clarity
    g_pFinishHook = hookByName("bindFinish", "CAcrylicBlurMaterial::bindFinish", (void*)&hkFinish);

    HyprlandAPI::reloadConfig();   // apply plugin:liquidglass:* values the config/shell already set
    return {"liquidglass", "Rounded, per-surface refracting lens for shell layer surfaces", "macos rice", "1.5"};
}

APICALL EXPORT void PLUGIN_EXIT() {}
