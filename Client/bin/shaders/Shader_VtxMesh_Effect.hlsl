#include "EngineShaderDefine.hlsli"
#include "EngineShaderCommon.hlsli"
#include "EngineShaderSceneTexture.hlsli"
#include "EngineShaderVertex.hlsli"

Texture2D g_EffectMap;      // sprite image, or the beam's core line (306/31)
Texture2D g_EffectGlowMap;  // beam outer band (104/30)
Texture2D g_EffectFlowMap;  // beam streak panned along its length (306/5)
float g_EffectTime;
float4 g_EffectColor;
float4 g_EffectGlowColor;   // bullets: the enemy ball's rim
Texture2D g_BulletPatternMap;
Texture2D g_BulletLightningMap; // enemy ball: one of 036/0..5, branching lightning (alpha)
Texture2D g_SlashColorMap;  // TSC 006/0, smoke
Texture2D g_SlashMaskMap;   // TSM 008/1, fine streaks (alpha)
Texture2D g_SlashNormalMap; // TSN 004/2, refraction normals
Texture2D g_SlashArcMap0;   // 007/3
Texture2D g_SlashArcMap1;   // 007/4
Texture2D g_SlashArcMap2;   // 007/6
Texture2D g_SlashArcLineMap;// 007/5
float4 g_SlashArc;
                            // z: wear, w: noise seed

typedef VTXMESH VS_IN;
struct VS_OUT
{
    float4 position : SV_POSITION;
    float2 uv : TEXCOORD0;
    float3 tint : TEXCOORD1;
    float opacity : TEXCOORD2;
    float along : TEXCOORD3;
};

VS_OUT VS_Main(VS_IN input)
{
    BEGIN_OBJECT_WORLD(input);
    VS_OUT output;
    output.position = Node_ObjectToClip(input.position);
    output.uv = input.texcoord;
    output.tint = input.normal;
    output.opacity = input.texcoord1.x;
    output.along = input.texcoord1.y;
    return output;
}

VS_OUT VS_Mesh(VS_IN input)
{
    BEGIN_OBJECT_WORLD(input);
    VS_OUT output;
    output.position = Node_ObjectToClip(input.position);
    output.uv = input.texcoord;
    output.tint = g_EffectColor.rgb;
    output.opacity = g_EffectColor.a * input.color.r;
    output.along = 0.f;
    return output;
}

float BeamAcross(VS_OUT input)
{
    float width = lerp(0.15f, 1.f, saturate(input.along / 1.2f));
    return 0.5f + (input.uv.y - 0.5f) / width;
}

float4 PS_LaserBeam(VS_OUT input) : SV_TARGET0
{
    float v = BeamAcross(input);
    clip(0.5f - abs(v - 0.5f));
    float core = g_EffectMap.Sample(LinearClampSampler, float2(v, 0.5f)).a;
    float band = g_EffectGlowMap.Sample(LinearClampSampler, float2(v, 0.5f)).a;
    float flow = g_EffectFlowMap.Sample(LinearWrapSampler,
        float2(v, input.along * 0.35f - g_EffectTime * 6.f)).a;
    float3 hot = input.tint * core * (0.85f + 0.3f * flow);
    float3 warm = float3(1.6f, 0.62f, 0.16f) * band * (0.45f + 0.55f * flow);
    return float4((hot + warm) * input.opacity, 0.f);
}

float4 PS_Additive(VS_OUT input) : SV_TARGET0
{
    float4 color = g_EffectMap.Sample(LinearClampSampler, input.uv);
    return float4(color.rgb * color.a * input.tint * input.opacity, 0.f);
}

float4 PS_AdditiveScene(VS_OUT input) : SV_TARGET0
{
    return Node_EffectToLinear(PS_Additive(input));
}

float4 PS_AdditiveWrap(VS_OUT input) : SV_TARGET0
{
    float4 color = g_EffectMap.Sample(LinearWrapSampler, input.uv);
    return Node_EffectToLinear(float4(color.rgb * color.a * input.tint * input.opacity, 0.f));
}

float2 Sizzle(float2 pixel)
{
    float2 p = pixel / 40.f;
    float2 a = g_EffectMap.Sample(LinearWrapSampler, p + float2(0.f, g_EffectTime * 3.f)).xy * 2.f - 1.f;
    float2 b = g_EffectMap.Sample(LinearWrapSampler, p * 2.6f - float2(g_EffectTime * 2.3f, 0.f)).xy * 2.f - 1.f;
    return a + b * 0.6f;
}

float SoftBeam_Shape(VS_OUT input, float wobble)
{
    float across = input.uv.y * 2.f - 1.f + wobble;
    float ends = smoothstep(0.f, 0.01f, input.uv.x) * (1.f - smoothstep(0.55f, 1.f, input.uv.x));
    return exp(-6.f * across * across) * ends * input.opacity;
}

float4 PS_SoftBeam(VS_OUT input) : SV_TARGET0
{
    float2 sizzle = Sizzle(input.position.xy);
    return Node_EffectToLinear(float4(input.tint * SoftBeam_Shape(input, sizzle.x * 0.25f) * max(1.f + sizzle.y * 0.5f, 0.f), 0.f));
}

float4 PS_SoftBeamBlend(VS_OUT input) : SV_TARGET0
{
    float2 sizzle = Sizzle(input.position.xy);
    float alpha = saturate(SoftBeam_Shape(input, sizzle.x * 0.25f) * (1.f + sizzle.y * 0.3f));
    clip(alpha - 0.004f);
    return Node_EffectToLinear(float4(input.tint, alpha));
}

float4 PS_RingHaze(VS_OUT input) : SV_TARGET0
{
    float across = input.uv.y * 2.f - 1.f;
    float weight = exp(-6.f * across * across) * input.tint.r;
    clip(weight - 0.01f);
    float2 flow = float2(g_EffectTime * 1.3f, -g_EffectTime * 4.f);
    float2 broad = g_EffectMap.Sample(LinearWrapSampler, input.uv * float2(2.f, 1.2f) + flow).xy * 2.f - 1.f;
    float2 fine = g_EffectMap.Sample(LinearWrapSampler, input.uv * 5.f - flow * 1.7f).xy * 2.f - 1.f;
    const float height = Node_ScreenSize().y;
    float2 source = Node_ScreenUV(input.position.xy + (broad + fine * 0.8f) * (0.03f * height) * weight);
    return float4(g_SceneTexture.Sample(LinearClampSampler, source).rgb, saturate(weight * 4.f));
}

static const float RoarRingInner = 0.62f;
static const float RoarRingCrest = 0.47f;
float4 PS_RoarRing(VS_OUT input) : SV_TARGET0
{
    float x = (input.uv.y - RoarRingCrest) * 2.f;
    float angle = input.uv.x * TWO_PI;
    float radius = lerp(RoarRingInner, 1.f, input.uv.y) * 0.5f;
    float band = g_EffectMap.Sample(LinearClampSampler, 0.5f + float2(cos(angle), sin(angle)) * radius).a;
    float strength = band * input.tint.r;
    clip(strength - 0.005f);
    float2 grow = float2(ddx(input.uv.y), ddy(input.uv.y));
    float2 outward = grow / max(length(grow), 1e-6f);
    const float height = Node_ScreenSize().y;
    float2 shift = outward * (-x * strength) * (0.04f * height);
    float2 split = outward * strength * (0.012f * height);
    float r = g_SceneTexture.Sample(LinearClampSampler, Node_ScreenUV(input.position.xy + shift + split)).r;
    float g = g_SceneTexture.Sample(LinearClampSampler, Node_ScreenUV(input.position.xy + shift)).g;
    float b = g_SceneTexture.Sample(LinearClampSampler, Node_ScreenUV(input.position.xy + shift - split)).b;
    return float4(r, g, b, saturate(band * 3.f) * saturate(input.tint.r * 4.f));
}

float4 PS_Lightning(VS_OUT input) : SV_TARGET0
{
    float bolt = g_EffectMap.Sample(LinearClampSampler, input.uv).a;
    return Node_EffectToLinear(float4(input.tint * bolt * input.opacity, 0.f));
}

float4 PS_AlphaBlend(VS_OUT input) : SV_TARGET0
{
    float4 color = g_EffectMap.Sample(LinearClampSampler, input.uv);
    float alpha = color.a * input.opacity;
    clip(alpha - 0.004f);
    return float4(color.rgb * input.tint, alpha);
}

float4 PS_EvadeStreak(VS_OUT input) : SV_TARGET0
{
    float4 color = g_EffectMap.Sample(LinearClampSampler, input.uv);
    float side = saturate((0.5f - abs(input.uv.x - 0.5f)) / 0.22f);
    side = side * side * (3.f - 2.f * side);
    float ends = smoothstep(0.f, 0.08f, input.uv.y) * (1.f - smoothstep(0.7f, 1.f, input.uv.y));
    float shape = color.a * side * ends;
    clip(shape * input.opacity - 0.003f);
    float3 gold = float3(2.4f, 1.1f, 0.38f);
    float3 white = float3(2.25f, 2.15f, 1.9f);
    float3 glow = lerp(gold, white, side * side);
    float3 source = lerp(float3(0.72f, 0.67f, 0.55f), color.rgb, 0.35f);
    return float4(source * glow * shape * input.opacity, 0.f);
}

float4 PS_SlashDistortion(VS_OUT input) : SV_TARGET0
{
    float strength = input.tint.r * input.opacity;
    clip(strength - 0.01f);
    float2 base = g_SlashNormalMap.Sample(LinearWrapSampler, input.uv).xy * 2.f - 1.f;
    float2 flow = float2(0.f, g_EffectTime * 1.5f);
    float2 blotch = g_SlashNormalMap.Sample(LinearWrapSampler, input.uv * 40.f + flow).xy * 2.f - 1.f;
    float2 grain = g_SlashNormalMap.Sample(LinearWrapSampler, input.uv * 95.f - flow * 1.7f).xy * 2.f - 1.f;
    float streak = g_SlashMaskMap.Sample(LinearClampSampler, input.uv).a;
    float2 noise = (blotch * 2.5f + grain * 1.5f) * (0.4f + 0.6f * streak);
    float2 normal = base + noise;
    // The shift is a fraction of the screen height so it reads the same at any resolution.
    const float height = Node_ScreenSize().y;
    float2 source = Node_ScreenUV(input.position.xy + normal * (0.1f * height) * strength);
    float3 scene = g_SceneTexture.Sample(LinearClampSampler, source).rgb;
    float smudge = saturate(length(noise) * strength) * input.tint.g;
    return float4(scene * (1.f - smudge), 1.f);
}

struct GLASS_OUT
{
    float4 position : SV_POSITION;
    float2 uv : TEXCOORD0;
    float3 normal : TEXCOORD1;  // view space
    float opacity : TEXCOORD2;
};

static const float3 GlassGold = float3(1.f, 0.82f, 0.48f);

GLASS_OUT VS_Glass(VS_IN input)
{
    BEGIN_OBJECT_WORLD(input);
    GLASS_OUT output;
    output.position = Node_ObjectToClip(input.position);
    output.uv = input.texcoord;
    output.normal = mul(float4(Node_ObjectToWorldDirection(input.normal), 0.f), g_ViewMatrix).xyz;
    output.opacity = g_EffectColor.a * input.color.r;
    return output;
}

GLASS_OUT VS_GlassShell(VS_IN input)
{
    input.position += float3(input.normal.x, 0.f, input.normal.z) * g_EffectColor.b;
    return VS_Glass(input);
}

float Glass_Contour(float c, float width)
{
    float f = abs(frac(c) - 0.5f) * 2.f;
    return saturate(1.f - (f - width) / (fwidth(f) * 1.5f + 1e-4f));
}

float Glass_Cluster(float s, float v)
{
    float2 broad = g_SlashNormalMap.Sample(LinearWrapSampler, float2(v * 0.5f + 0.61f, s * 2.5f)).xy;
    return saturate((dot(broad, float2(0.6f, 0.4f)) - 0.47f) * 5.f);
}

float Glass_White(float s, float v, out float key)
{
    float2 drift = float2(0.f, g_EffectTime * 0.3f);
    float2 big = g_SlashNormalMap.Sample(LinearWrapSampler, float2(v * 1.2f, s * 6.f) + drift).xy;
    float2 fine = g_SlashNormalMap.Sample(LinearWrapSampler, float2(v * 3.f + 0.37f, s * 15.f) - drift).xy;
    float density = (0.25f + 0.75f * v) * Glass_Cluster(s, v);
    float creases = max(Glass_Contour(big.x + 0.5f * fine.y, 0.06f), Glass_Contour(fine.x + 0.3f * big.y, 0.05f) * 0.7f);
    float faces = saturate((big.x * 0.55f + fine.y * 0.45f - 0.6f) * 25.f);
    float rim = saturate((v - 0.8f) / 0.08f) * saturate((1.f - v) / 0.03f) *
        (0.3f + 0.7f * saturate((big.y * 0.5f + fine.x * 0.5f - 0.45f) * 7.f));
    float white = saturate(max(rim, max(creases, faces) * density));
    key = saturate((big.x * 0.55f + fine.y * 0.45f - 0.3f) / 0.4f) * 0.65f + white * 0.25f + v * 0.1f;
    return white;
}

float4 Glass_Shade(GLASS_OUT input)
{
    const float height = Node_ScreenSize().y;
    float s = input.uv.x;
    float v = input.uv.y;
    float3 n = normalize(input.normal);

    float2 bend = n.xy * float2(1.f, -1.f);
    bend *= min(1.f, 0.6f / (length(bend) + 1e-4f));
    float2 ripple = g_SlashNormalMap.Sample(LinearWrapSampler, float2(v * 1.5f, s * 5.f + g_EffectTime * 0.5f)).xy * 2.f - 1.f;
    float2 shift = (bend * 0.08f + ripple * 0.015f) * height * g_EffectColor.g * input.opacity;
    float3 scene = g_SceneTexture.Sample(LinearClampSampler, Node_ScreenUV(input.position.xy + shift)).rgb;

    float grey = Node_Luminance(scene);
    float sheen = pow(1.f - abs(n.z), 3.f) * 0.25f;
    float3 glass = lerp(scene, grey.xxx, 0.35f) * 0.9f + Node_SrgbToLinearHdr((0.05f + sheen).xxx);
    float key;
    glass = lerp(glass, Node_SrgbToLinearHdr(lerp(1.f, GlassGold, 0.2f)), saturate(Glass_White(s, v, key) * g_EffectColor.r));

    float worn = key + 0.05f - g_EffectColor.b * 1.05f;     // > 0 where glass is left
    glass = lerp(glass, Node_SrgbToLinearHdr(lerp(1.f, GlassGold, 0.6f)),
        saturate(1.f - worn / 0.1f) * saturate(g_EffectColor.b * 20.f) * 0.8f);
    float edge = saturate(v / 0.05f) * saturate((1.f - v) / 0.02f);
    return float4(glass, edge * saturate(worn / 0.04f));
}

// One pass in RENDERGROUP::DISTORTION: the flying wave over the scene copy.
float4 PS_GlassWave(GLASS_OUT input) : SV_TARGET0
{
    float4 glass = Glass_Shade(input);
    float3 behind = g_SceneTexture.Load(int3(input.position.xy, 0)).rgb;
    return float4(lerp(behind, glass.rgb, saturate(input.opacity) * glass.a), 1.f);
}

float4 PS_GlassGlow(GLASS_OUT input) : SV_TARGET0
{
    float s = input.uv.x;
    float v = saturate(input.uv.y);
    float glow = sqrt(sin(PI * v)) * (0.3f + 0.7f * smoothstep(0.4f, 0.9f, v)) * (0.6f + 0.4f * Glass_Cluster(s, v));
    return Node_EffectToLinear(float4(lerp(1.f, GlassGold, 0.45f) * glow * glow * g_EffectColor.r * saturate(input.opacity), 0.f));
}

static const float SlashArcSpan = 1.9f;

struct ARC_OUT
{
    float4 position : SV_POSITION;
    float2 uv : TEXCOORD0;
    float opacity : TEXCOORD1;
};

ARC_OUT VS_SlashArc(VS_IN input)
{
    BEGIN_OBJECT_WORLD(input);
    ARC_OUT output;
    output.position = Node_ObjectToClip(input.position);
    float c = cos(g_SlashArc.x);
    float s = sin(g_SlashArc.x);
    float2 p = input.position.xz;
    float2 q = float2(c * p.x - s * p.y, s * p.x + c * p.y);
    output.uv = 0.5f + float2(q.x, -q.y) / SlashArcSpan;
    output.opacity = g_EffectColor.a * input.color.r;
    return output;
}

float4 PS_SlashArc(ARC_OUT input) : SV_TARGET0
{
    float arc = g_SlashArc.y < 0.5f ? g_SlashArcMap0.Sample(LinearClampSampler, input.uv).a
        : g_SlashArcMap1.Sample(LinearClampSampler, input.uv).a;
    float haze = g_SlashArcMap2.Sample(LinearClampSampler, input.uv).a * 0.15f;
    // Angle with its seam pointing down the image, where neither torn arc reaches.
    float2 d = float2(input.uv.x - 0.5f, 0.5f - input.uv.y);
    float2 polar = float2(atan2(-d.x, d.y) / TWO_PI, length(d));
    float seed = g_SlashArc.w;
    float2 noise = g_SlashNormalMap.Sample(LinearWrapSampler, polar * float2(2.f, 3.f) + float2(seed, seed * 0.7f)).xy;
    float key = saturate((dot(noise, float2(0.6f, 0.4f)) - 0.5f) * 2.2f + 0.5f);
    float tear = arc * (0.25f + 1.5f * key);
    float wear = g_SlashArc.z;
    float soft = saturate((wear - 0.3f) / 0.5f);
    float sheet = smoothstep(wear, wear + 0.12f + 0.35f * soft, tear);
    float edge = saturate((tear - wear) / 0.03f) * (1.f - saturate((tear - wear - 0.03f) / 0.08f)) * (1.f - soft);
    float2 fine = g_SlashNormalMap.Sample(LinearWrapSampler, polar * 6.f + float2(seed * 1.3f, 0.f)).xy;
    float crack = Glass_Contour(fine.x * 2.f + fine.y, 0.03f) * sheet * 0.7f;
    float alpha = saturate(max(max(sheet, edge), haze) * input.opacity);
    clip(alpha - 0.004f);

    const float height = Node_ScreenSize().y;
    float2 shift = (noise * 2.f - 1.f) * (0.03f * height) * g_EffectColor.r * sheet;
    float3 scene = g_SceneTexture.Sample(LinearClampSampler, Node_ScreenUV(input.position.xy + shift)).rgb;
    float3 color = scene * (1.f - sheet * g_EffectColor.g * (1.f - soft) - haze) + Node_SrgbToLinearHdr(
        float3(0.85f, 0.74f, 0.6f) * sheet * soft * 0.35f +
        float3(1.f, 1.f, 0.97f) * saturate(edge + crack) * g_EffectColor.b);
    return float4(color, alpha);
}

float4 PS_SlashArcLine(ARC_OUT input) : SV_TARGET0
{
    float2 c = input.uv - 0.5f;
    float lines = g_SlashArcLineMap.Sample(LinearClampSampler, 0.5f + c * 0.74f).a +
        0.6f * g_SlashArcLineMap.Sample(LinearClampSampler, 0.5f + c * 0.78f).a +
        0.45f * g_SlashArcLineMap.Sample(LinearClampSampler, 0.5f + c * 0.7f).a;
    float2 polar = float2(atan2(-c.x, -c.y) / TWO_PI, length(c));
    float shimmer = g_SlashNormalMap.Sample(LinearWrapSampler, polar * float2(3.f, 4.f) + float2(g_EffectTime * 0.6f, 0.f)).x;
    float haze = g_SlashArcMap2.Sample(LinearClampSampler, 0.5f + c * 0.8f).a * (0.5f + shimmer) * g_SlashArc.y;
    float3 light = float3(1.f, 1.f, 0.97f) * lines * g_EffectColor.r + lerp(float3(0.85f, 0.9f, 1.f), GlassGold, 0.25f) * haze;
    return Node_EffectToLinear(float4(light * saturate(input.opacity), 0.f));
}

static const float BulletStretch = 1.7f;
static const float BulletGlowReach = BulletStretch;
// The blue lightning around the enemy ball reaches a little past its rim.
static const float BulletLightningReach = 1.3f;

struct BULLET_OUT
{
    float4 position : SV_POSITION;
    float2 disc : TEXCOORD0;
    float2 flight : TEXCOORD1;
    nointerpolation float time : TEXCOORD2;
};

#ifdef MESH_INSTANCED
#define BULLET_TIME(input) input.instanceParams.x
#else
#define BULLET_TIME(input) g_EffectTime
#endif

BULLET_OUT BulletSprite(VS_IN input, float reach)
{
    BEGIN_OBJECT_WORLD(input);
    BULLET_OUT output;
    output.time = BULLET_TIME(input);
    float4x4 worldView = mul(OBJECT_WORLD, g_ViewMatrix);
    output.position = Node_ObjectToClip(input.position * reach);
    float3 offset = mul(float4(input.position, 0.f), worldView).xyz;
    output.disc = offset.xy / length(offset) * reach;
    output.flight = normalize(mul(float4(0.f, 0.f, 1.f, 0.f), worldView).xyz).xy;
    return output;
}

BULLET_OUT VS_Bullet(VS_IN input)
{
    return BulletSprite(input, 1.f);
}

BULLET_OUT VS_BulletGlow(VS_IN input)
{
    return BulletSprite(input, BulletGlowReach);
}

BULLET_OUT VS_BulletLightning(VS_IN input)
{
    return BulletSprite(input, BulletLightningReach);
}

float BulletDisc(BULLET_OUT input, out float2 uv)
{
    uv = 0.5f + float2(0.5f, -0.5f) * input.disc;
    return g_EffectMap.Sample(LinearClampSampler, uv).a;
}

float4 PS_Bullet(BULLET_OUT input) : SV_TARGET0
{
    float2 uv;
    float a = BulletDisc(input, uv);
    float r = length(input.disc);
    float outside = step(0.9f, r);
    float rim = max(max(saturate((a - 0.34f) / 0.28f), smoothstep(0.76f, 0.82f, r)), outside);
    float mottle = g_BulletPatternMap.Sample(LinearWrapSampler, uv * 1.2f + float2(0.07f, 0.11f) * input.time).a;
    float3 inside = lerp(float3(0.26f, 0.07f, 0.2f), g_EffectColor.rgb, smoothstep(0.05f, 0.45f, mottle));
    float alpha = lerp(lerp(g_EffectColor.a, g_EffectGlowColor.a, rim), a / 0.62f * g_EffectGlowColor.a, outside);
    clip(alpha - 0.004f);
    return float4(lerp(inside, g_EffectGlowColor.rgb, rim), alpha);
}

float4 PS_BulletSolid(BULLET_OUT input) : SV_TARGET0
{
    float2 uv;
    float a = BulletDisc(input, uv);
    float r = length(input.disc);
    float outside = step(0.92f, r);
    float rim = max(smoothstep(0.67f, 0.73f, r), outside);
    float curl = g_BulletPatternMap.Sample(LinearWrapSampler, uv * 0.9f + float2(0.05f, -0.04f) * input.time).a;
    float3 inside = lerp(g_EffectColor.rgb, g_EffectGlowColor.rgb * 0.85f, smoothstep(0.08f, 0.4f, curl) * 0.85f);
    float alpha = lerp(lerp(g_EffectColor.a, g_EffectGlowColor.a, rim), a / 0.62f * g_EffectGlowColor.a, outside);
    clip(alpha - 0.004f);
    return float4(lerp(inside, g_EffectGlowColor.rgb, rim), alpha);
}

float4 PS_BulletLightning(BULLET_OUT input) : SV_TARGET0
{
    float2 c = input.disc / BulletLightningReach;
    float s, co;
    sincos(input.time * 2.5f, s, co);
    c = float2(c.x * co - c.y * s, c.x * s + c.y * co);
    float bolt = g_BulletLightningMap.Sample(LinearClampSampler, 0.5f + 0.5f * c).a;
    return float4(g_EffectColor.rgb * bolt * g_EffectColor.a, 0.f);
}

float4 PS_BulletGlow(BULLET_OUT input) : SV_TARGET0
{
    float len = length(input.flight);
    float2 axis = len > 1e-4f ? input.flight / len : float2(0.f, 1.f);
    float2 p = float2(dot(input.disc, float2(axis.y, -axis.x)), dot(input.disc, axis) / lerp(1.f, BulletStretch, len));
    float core = g_EffectMap.Sample(LinearClampSampler, 0.5f + 0.5f * p).a;
    return float4(g_EffectColor.rgb * core * g_EffectColor.a, 0.f);
}

technique11 DefaultTechnique
{
    pass LaserBeam
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_Additive, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_LaserBeam();
    }
    pass Additive
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_Additive, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_Additive();
    }
    pass AdditiveWrap
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_Additive, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_AdditiveWrap();
    }
    pass SoftBeam
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_Additive, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_SoftBeam();
    }
    pass SoftBeamBlend
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_AlphaBlend, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_SoftBeamBlend();
    }
    pass RingHaze
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_AlphaBlend, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_RingHaze();
    }
    pass RoarRing
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_AlphaBlend, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_RoarRing();
    }
    pass Lightning
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_Additive, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_Lightning();
    }
    pass AlphaBlend
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_AlphaBlend, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_AlphaBlend();
    }
    pass EvadeStreak
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_Additive, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_EvadeStreak();
    }
    pass SlashDistortion
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Mesh();
        PixelShader = compile ps_5_0 PS_SlashDistortion();
    }
    pass GlassWave
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_Default, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Glass();
        PixelShader = compile ps_5_0 PS_GlassWave();
    }
    pass GlassGlow
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_Additive, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_GlassShell();
        PixelShader = compile ps_5_0 PS_GlassGlow();
    }
    pass SlashArc
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_AlphaBlend, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_SlashArc();
        PixelShader = compile ps_5_0 PS_SlashArc();
    }
    pass SlashArcLine
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_Additive, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_SlashArc();
        PixelShader = compile ps_5_0 PS_SlashArcLine();
    }
    pass Bullet
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_AlphaBlend, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Bullet();
        PixelShader = compile ps_5_0 PS_Bullet();
    }
    pass BulletSolid
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_Default, 0);
        SetBlendState(BS_AlphaBlend, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Bullet();
        PixelShader = compile ps_5_0 PS_BulletSolid();
    }
    pass BulletLightning
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_Additive, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_BulletLightning();
        PixelShader = compile ps_5_0 PS_BulletLightning();
    }
    pass BulletGlow
    {
        SetRasterizerState(RS_Default);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_Additive, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_BulletGlow();
        PixelShader = compile ps_5_0 PS_BulletGlow();
    }
    pass AdditiveScene
    {
        SetRasterizerState(RS_CullNone);
        SetDepthStencilState(DSS_TestNoWrite, 0);
        SetBlendState(BS_Additive, float4(0.f, 0.f, 0.f, 0.f), 0xffffffff);
        VertexShader = compile vs_5_0 VS_Main();
        PixelShader = compile ps_5_0 PS_AdditiveScene();
    }
}
