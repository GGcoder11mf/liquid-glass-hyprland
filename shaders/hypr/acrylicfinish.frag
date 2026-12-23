#version 300 es
#define ALLOW_INCLUDES
#extension GL_ARB_shading_language_include : enable

precision highp float;

in vec2 v_texcoord;
uniform sampler2D tex;
uniform sampler2D sharpTex;

uniform int acrylicEnabled;
uniform vec4 acrylicExtent;
uniform float acrylicRadius;
uniform float acrylicRoundingPower;
uniform float acrylicRefraction;
uniform float acrylicBulb;
uniform float acrylicClarity;
uniform float acrylicAberration;
uniform vec4 acrylicTint;
uniform float acrylicStrength;
uniform int acrylicTransferFunction;
uniform float acrylicLuminanceScale;
uniform float noise;
uniform float brightness;

#include "defines.h"
#if USE_CM
uniform int sourceTF;
uniform int targetTF;
#include "CM.glsl"
#endif

#include "cm_helpers.glsl"
#include "blurFinish.glsl"

layout(location = 0) out vec4 fragColor;

float acrylicLength(vec2 value, float power) {
    value = abs(value);
    return pow(pow(value.x, power) + pow(value.y, power), 1.0 / power);
}

float roundedBoxSDF(vec2 position, vec2 halfSize, float radius, float power) {
    radius = clamp(radius, 0.0, min(halfSize.x, halfSize.y));
    vec2 offset = abs(position) - (halfSize - vec2(radius));
    vec2 outside = max(offset, vec2(0.0));
    float cornerDistance = (outside.x > 0.0 || outside.y > 0.0) ? acrylicLength(outside, power) : 0.0;
    return cornerDistance + min(max(offset.x, offset.y), 0.0) - radius;
}

float smootherstep(float edge0, float edge1, float value) {
    float progress = clamp((value - edge0) / max(edge1 - edge0, 0.0001), 0.0, 1.0);
    return progress * progress * progress * (progress * (progress * 6.0 - 15.0) + 10.0);
}

float nestedRoundedBoxSDF(vec2 position, vec2 halfSize, float radius, float power, float inset) {
    vec2 nestedHalfSize = max(halfSize - vec2(inset), vec2(0.001));
    float nestedRadius = clamp(radius, 0.0, min(nestedHalfSize.x, nestedHalfSize.y));
    return roundedBoxSDF(position, nestedHalfSize, nestedRadius, power);
}

float roundedProfileDepth(vec2 position, vec2 halfSize, float radius, float power, float width, float boundarySdf) {
    if (boundarySdf >= 0.0)
        return 0.0;

    if (nestedRoundedBoxSDF(position, halfSize, radius, power, width) <= 0.0)
        return width;

    float lower = 0.0;
    float upper = width;
    for (int i = 0; i < 8; ++i) {
        float middle = (lower + upper) * 0.5;
        if (nestedRoundedBoxSDF(position, halfSize, radius, power, middle) <= 0.0)
            lower = middle;
        else
            upper = middle;
    }

    return (lower + upper) * 0.5;
}

vec2 roundedProfileNormal(vec2 position, vec2 halfSize, float radius, float power, float inset) {
    vec2 nestedHalfSize = max(halfSize - vec2(inset), vec2(0.001));
    float nestedRadius = clamp(radius, 0.0, min(nestedHalfSize.x, nestedHalfSize.y));
    vec2 corner = max(abs(position) - (nestedHalfSize - vec2(nestedRadius)), vec2(0.0));
    vec2 gradient;

    if (corner.x > 0.0001 || corner.y > 0.0001) {
        if (power <= 1.0001)
            gradient = vec2(corner.x > 0.0001 ? 1.0 : 0.0, corner.y > 0.0001 ? 1.0 : 0.0);
        else
            gradient = pow(corner, vec2(power - 1.0));
    } else {
        vec2 edgeDistance = nestedHalfSize - abs(position);
        gradient = edgeDistance.x < edgeDistance.y ? vec2(1.0, 0.0) : vec2(0.0, 1.0);
    }

    gradient *= sign(position);
    return gradient / max(length(gradient), 0.0001);
}

float availableTextureTravel(vec2 origin, vec2 direction, vec2 minimumUV, vec2 maximumUV) {
    float travel = 1e10;

    if (direction.x > 0.000001)
        travel = min(travel, (maximumUV.x - origin.x) / direction.x);
    else if (direction.x < -0.000001)
        travel = min(travel, (minimumUV.x - origin.x) / direction.x);

    if (direction.y > 0.000001)
        travel = min(travel, (maximumUV.y - origin.y) / direction.y);
    else if (direction.y < -0.000001)
        travel = min(travel, (minimumUV.y - origin.y) / direction.y);

    return max(travel, 0.0);
}

// ── macos rice: Liquid Glass ────────────────────────────────────────────────────────────────
// A glass slab: flat top, convex bezel. Every fragment's ray is refracted (Snell, n = 1.5) at the bezel's
// surface normal and travels through the slab, so the edge bends, magnifies and folds the backdrop while
// the flat centre stays clear. Red / green / blue travel slightly different distances (dispersion).
//   acrylicRefraction  glass thickness, px                    acrylicBulb   bezel width, px
//   acrylicClarity     0 frosted … 1 crystal clear           acrylicAberration  dispersion
// Swell of the lens' top edge (set by the liquidglass plugin): x = centre, y = half width, z = height, px.
uniform vec3 lgSwell;
// Lens box written into the surface's own picture (plugin ":px", shell/shaders/lenscode.frag): glass and content
// always belong to the same frame. lgSurf: surface origin, px per unit, cell size (0 = not used).
uniform sampler2D lgCode;
uniform vec4 lgSurf;
float lgAmount = 1.0;
float lgCell(int i, out float extra) {
    vec4 c = floor(texelFetch(lgCode, ivec2(int((float(i) + 0.5) * lgSurf.w), textureSize(lgCode, 0).y - int(0.5 * lgSurf.w)), 0) * 255.0 + 0.5);
    extra = c.b;
    return (c.r * 256.0 + c.g) / 8.0 * lgSurf.z;
}
// A panel can be several separate pieces of glass (Control Center): the first box then goes round all of them and says how
// many follow; every pixel belongs to the piece it is nearest to.
float lgCorner = -1.0, lgPow = 2.0;
vec4 lgLens() {
    if (lgSurf.w <= 0.0)
        return acrylicExtent;
    float amount, check, count, unused;
    vec4 b = vec4(lgCell(0, amount), lgCell(1, check), lgCell(2, count), lgCell(3, unused));
    b.xy += lgSurf.xy;
    lgAmount = abs(check - 102.0) < 1.5 ? amount / 255.0 : 0.0;
    int n = int(count + 0.5);
    if (lgAmount <= 0.0 || n == 0 || n > 40)
        return b;
    vec2 p = gl_FragCoord.xy;
    if (any(lessThan(p, b.xy - 3.0)) || any(greaterThan(p, b.xy + b.zw + 3.0))) {
        lgAmount = 0.0;
        return b;
    }
    float best = 1e9;
    vec4  hit  = b;
    lgAmount   = 0.0;
    for (int j = 1; j <= n; ++j) {
        float am, ck, un, rad;
        vec4  c = vec4(lgCell(4 * j, am), lgCell(4 * j + 1, ck), lgCell(4 * j + 2, un), lgCell(4 * j + 3, rad));
        if (am < 0.5 || abs(ck - 102.0) > 1.5 || c.z < 1.0)
            continue;
        c.xy += lgSurf.xy;
        vec2  h  = c.zw * 0.5;
        float mh = min(h.x, h.y), cr = rad > 254.0 ? mh : min(rad * lgSurf.z, mh), pw = cr >= mh - 0.5 ? 2.0 : clamp(acrylicRoundingPower, 1.0, 10.0);
        float d  = roundedBoxSDF(p - c.xy - h, h, cr, pw);
        if (d < best) {
            best = d; hit = c; lgAmount = am / 255.0; lgCorner = cr; lgPow = pw;
        }
    }
    return hit;
}
float lgShape = 1.0;       // 1 on the glass, 0 beside it: no grain, no dimming there (it showed as a halo around menus)
float lgHump(float x) {
    float d = abs(x - lgSwell.x) / max(lgSwell.y, 1.0);
    return d < 1.0 ? lgSwell.z * 0.5 * (cos(3.14159265 * d) + 1.0) : 0.0;
}
float lgLuma(vec3 c) { return dot(c, vec3(0.2126, 0.7152, 0.0722)); }

vec4 applyAcrylic(vec4 blurred) {
    float effect = clamp(acrylicStrength, 0.0, 1.0);
    if (effect <= 0.0)
        return blurred;

    vec4  lens        = lgLens();
    vec2  halfSize    = max(lens.zw * 0.5, vec2(0.5));
    vec2  center      = lens.xy + halfSize;
    vec2  position    = gl_FragCoord.xy - center;
    // the swell stretches the slab upwards: measure in the un-stretched slab, tilt the normal back later
    float hump = 0.0, humpSlope = 0.0;
    if (lgSwell.z > 0.5) {
        hump        = lgHump(gl_FragCoord.x);
        humpSlope   = (lgHump(gl_FragCoord.x + 1.0) - lgHump(gl_FragCoord.x - 1.0)) * 0.5;
        float k     = clamp((halfSize.y - position.y) / (2.0 * halfSize.y + hump), 0.0, 1.0);   // 0 bottom … 1 top (y runs down)
        position.y += hump * k * k * (3.0 - 2.0 * k);
        humpSlope  *= k;
    }
    float power       = lgCorner >= 0.0 ? lgPow : clamp(acrylicRoundingPower, 1.0, 10.0);
    float minHalf     = min(halfSize.x, halfSize.y);
    float radius      = clamp(lgCorner >= 0.0 ? lgCorner : acrylicRadius, 0.0, minHalf);
    // bezel ≈ a quarter of the short side, capped by acrylicBulb (px)
    float bezel       = clamp(min(acrylicBulb, 0.52 * minHalf), 2.0, max(minHalf * 0.92, 2.0));

    float sdf   = roundedBoxSDF(position, halfSize, radius, power);
    float aa    = max(fwidth(sdf), 0.75);
    float shape = (1.0 - smoothstep(-aa, aa, sdf)) * lgAmount;
    vec2  tdx   = dFdx(v_texcoord);
    vec2  tdy   = dFdy(v_texcoord);
    // outside the lens (e.g. icons drawn on an ":in" surface next to its glass) the backdrop stays sharp
    vec4  sOut  = texture(sharpTex, v_texcoord);
    sOut.rgb /= max(1.0, brightness);           // blurPrepare has already brightened it
    vec4  plain = fromLinear(vec4(toLinearRGB(sOut.rgb / max(sOut.a, 0.001), acrylicTransferFunction) * blurred.a, blurred.a), acrylicTransferFunction);
    lgShape = shape;
    if (shape <= 0.0)
        return plain;

    float depth   = roundedProfileDepth(position, halfSize, radius, power, bezel, sdf);   // px in from the rim
    float t       = clamp(depth / bezel, 0.0, 1.0);                                       // 0 rim … 1 flat top
    vec2  outward = roundedProfileNormal(position, halfSize, radius, power, depth);

    outward = normalize(outward + vec2(-humpSlope * outward.y, 0.0) * step(outward.y, 0.0) + vec2(1e-5));
    // Convex bezel h(t) = (1 - u^p)^(1/p), u = 1 - t, p = 2.6 (between a circle and Apple's squircle):
    // vertical at the rim, tangent to the flat top. N is the true surface normal, T the ray refracted
    // into glass (n = 1.5); crossing a slab of thickness Z moves it sideways by Z * tan(angle).
    const float P = 2.6;
    float u     = 1.0 - t;
    float slope = min(pow(u, P - 1.0) * pow(max(1.0 - pow(u, P), 1e-4), 1.0 / P - 1.0), 10.0);
    vec3  N     = normalize(vec3(outward * slope, 1.0));
    vec3  T     = refract(vec3(0.0, 0.0, -1.0), N, 1.0 / 1.5);
    float bend  = length(T.xy) / max(-T.z, 0.25);                                         // 0 centre … ~0.9 rim

    // The glass is thick enough that the outer third of the bezel folds the image over (you see the
    // inside of the pane mirrored in its edge), the way a real glass slab does. The centre is untouched.
    vec2  sourceSize = vec2(textureSize(tex, 0));
    vec2  halfTexel  = 0.5 / sourceSize;
    vec2  maxUV      = vec2(1.0) - halfTexel;
    float Z          = min(max(acrylicRefraction, 0.0), 2.4 * bezel);
    float shiftPx    = min(Z * bend, minHalf * 1.2) * effect;
    vec2  dir        = -outward;
    vec2  shiftUV    = (dir.x * tdx + dir.y * tdy) * shiftPx;
    float disp       = clamp(acrylicAberration, 0.0, 0.25) * 1.5;
    vec2  uvG        = clamp(v_texcoord + shiftUV, halfTexel, maxUV);
    vec2  uvR        = clamp(v_texcoord + shiftUV * (1.0 + disp), halfTexel, maxUV);
    vec2  uvB        = clamp(v_texcoord + shiftUV * (1.0 - disp), halfTexel, maxUV);

    float outA = blurred.a;
    // frosted backdrop (blurred), bent like the sharp one
    vec4  fz   = texture(tex, uvG);
    vec3  frost = toLinearRGB(fz.rgb / max(fz.a, 0.001), acrylicTransferFunction);
    // clarity 0 (Launchpad, Mission Control, Reduce Transparency): deep frost, a wide spiral over the blurred copy
    if (acrylicClarity < 0.005) {
        vec3 sum = vec3(0.0);
        for (int i = 0; i < 40; ++i) {
            float a  = float(i) * 2.399963;
            vec4  s0 = texture(tex, clamp(uvG + (cos(a) * tdx + sin(a) * tdy) * sqrt(float(i) + 0.5) * 9.0, halfTexel, maxUV));
            sum += toLinearRGB(s0.rgb / max(s0.a, 0.001), acrylicTransferFunction);
        }
        frost = sum / 40.0;
    }
    // sharp backdrop, per-channel (dispersion)
    vec4  sR = texture(sharpTex, uvR);
    vec4  sG = texture(sharpTex, uvG);
    vec4  sB = texture(sharpTex, uvB);
    vec3  sharp = vec3(toLinearRGB(sR.rgb / max(sR.a, 0.001), acrylicTransferFunction).r,
                       toLinearRGB(sG.rgb / max(sG.a, 0.001), acrylicTransferFunction).g,
                       toLinearRGB(sB.rgb / max(sB.a, 0.001), acrylicTransferFunction).b);
    // the steep bezel scatters a little more light than the flat top
    // The curved rim is always clear (that is where you see the lens work); clarity only sets how sharp the
    // flat centre, which carries the text, is. 0 = fully frosted (Reduce Transparency).
    float c0      = clamp(acrylicClarity, 0.0, 1.0);
    float clarity = c0 < 0.005 ? 0.0 : mix(1.0, c0, smoothstep(0.15, 0.85, t));
    vec3  col     = mix(frost, sharp, clarity * effect);

    // body tint (Beer–Lambert; thicker at the bezel)
    vec3  tintLin = acrylicTint.rgb;
    float thick   = mix(1.0, 0.45, t);
    float transm  = exp(-acrylicTint.a * effect * thick);
    col = col * transm + tintLin * (1.0 - transm);

    // adaptivity (Liquid Glass keeps its content legible): frosted glass (menus, panels) compresses the
    // backdrop's range towards the appearance — darker over bright content in dark mode, lighter over dark
    // content in light mode — while keeping its hue. Clear glass (bar, Dock) is left alone. The appearance
    // comes from the acrylic tint the shell sets (dark tint = dark mode).
    {
        float scaleL  = max(acrylicLuminanceScale, 0.001);
        bool  darkUI  = lgLuma(acrylicTint.rgb / scaleL) < 0.3;
        // independent of how sharp the glass is: anything below fully clear carries text and gets it;
        // the rim keeps more of the backdrop's light so the bent image stays visible
        float adapt   = (1.0 - smoothstep(0.80, 0.99, clamp(acrylicClarity, 0.0, 1.0))) * mix(0.45, 1.0, smoothstep(0.0, 0.8, t)) * effect;
        float bl      = lgLuma(col) / scaleL;
        if (darkUI) {
            float target = 0.14;                                    // linear ≈ sRGB 0.41: white text keeps 5.5:1 (Apple stays near 0.45)
            float k      = min(1.0, target / max(bl, 1e-4));
            col *= mix(1.0, k, adapt * 0.9);
        } else {
            float floorL = 0.50;
            float lift   = clamp((floorL - bl) / floorL, 0.0, 1.0);
            col = mix(col, vec3(scaleL * 0.93), adapt * lift * 0.75);
        }
    }

    // light, measured on Apple's own macOS Tahoe screenshots (Control Center, rim brightness every 30 degrees): a line one
    // point wide all the way round that ADDS light in gamma space, so it takes the hue of what is behind the glass. It is
    // brightest up-left (155 deg), almost as bright where the light leaves (322 deg), faint at the two other corners; inside
    // it a glow of 6 % that is gone after five points. gl_FragCoord.y runs down here.
    float px       = -sdf;                                                     // px in from the outline
    float lobes    = 0.08 + 0.19 * pow(max(dot(outward, vec2(-0.906, -0.423)), 0.0), 1.5) + 0.16 * pow(max(dot(outward, vec2(0.788, 0.616)), 0.0), 1.5);
    float hairline = 1.0 - smoothstep(0.3, 1.1, px);
    float line     = smoothstep(0.3, 1.1, px) * (1.0 - smoothstep(1.6, 2.7, px));
    float glow     = smoothstep(0.3, 1.1, px) * pow(1.0 - clamp(px / 6.5, 0.0, 1.0), 1.5);
    float lum      = max(acrylicLuminanceScale, 0.001);
    float bright   = clamp(lgLuma(col) / lum, 0.0, 1.0);
    vec3  gam      = pow(max(col / lum, vec3(0.0)), vec3(1.0 / 2.2)) + vec3((line * lobes + glow * 0.055) * effect * mix(1.0, 0.7, bright));
    col = pow(gam, vec3(2.2)) * lum;
    // the thin dark line that cuts the pane out of its background (much weaker in Apple's render than one would think)
    bool darkGlass = lgLuma(acrylicTint.rgb) / lum < 0.3;
    col *= 1.0 - hairline * (darkGlass ? 0.42 : 0.22) * effect;

    vec4 glass = fromLinear(vec4(max(col, vec3(0.0)) * outA, outA), acrylicTransferFunction);
    return mix(plain, glass, shape);
}

void main() {
    vec4 color = texture(tex, v_texcoord);
    if (acrylicEnabled != 0)
        color = applyAcrylic(color);

    fragColor = blurFinish(color, v_texcoord, noise * lgShape, mix(1.0, brightness, lgShape)
#if USE_CM
                           ,
                           sourceTF, targetTF, convertMatrix, srcTFRange, dstTFRange
#endif
    );
}
