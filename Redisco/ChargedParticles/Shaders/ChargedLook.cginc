#ifndef CHARGED_LOOK
#define CHARGED_LOOK
#include "ChargedAurora.cginc"

float3 PitchColor(float s) { return lerp(float3(1.0, 0.42, 0.12), float3(0.22, 0.65, 1.0), smoothstep(0.30, 0.85, s)); }

float _EarthIn, _EarthOut, _Liou, _GridKeep;

float CHHash11(float q) { q = frac(q * 0.1031); q *= q + 33.33; q *= q + q; return frac(q); }
float CHTaper(float x, float a, float b, float t) { return smoothstep(a, a + t, x) * (1.0 - smoothstep(b - t, b, x)); }

float3 CHKindColor(float typ, uint id, float sinPitch)
{
    float3 col;
    if (_Flock > 4.5) col = (0.5 + 0.5 * cos(6.2831853 * (float(CHGroup(id, typ)) / 64.0 + float3(0.0, 0.33, 0.67)))) * 0.6;
    else if (typ < 0.5) col = PitchColor(sinPitch) * 0.65;
    else col = (CHSign(id, typ) < 0.0 ? float3(0.25, 0.70, 1.0) : float3(1.0, 0.72, 0.22)) * 0.55;
    return col;
}

float _ColorBy, _GlowTop, _Stria, _StriaN, _StriaM;
#ifndef CHARGED_KEYS
Texture2D<float4> _ShareTex;
#endif
float CHTrapQ(float typ, float3 p, float sinPitch)
{
    float s2 = saturate(sinPitch), q; s2 *= s2;
    if (typ > 0.5)
    {
        float3 d = (p - _EC.xyz) / CH_RE; float r = max(length(d), 1.0), sl = dot(d, _EN.xyz) / r, L = max(r / max(1.0 - sl * sl, 1e-4), 1.0);
        q = s2 * sqrt(1.0 + 3.0 * (1.0 - 1.0 / L)) * (r * r * r) / sqrt(1.0 + 3.0 * sl * sl);
    }
    else
    {
        float3 ax = _C1.xyz - _C0.xyz; float h = 0.5 * length(ax), z = dot(p - 0.5 * (_C0.xyz + _C1.xyz), ax) / max(2.0 * h, 1e-6), A2 = CH_A * CH_A;
        float a0 = A2 / (A2 + (z + h) * (z + h)), a1 = A2 / (A2 + (z - h) * (z - h)), c = A2 / (A2 + 4.0 * h * h);
        q = s2 * (1.0 + c * sqrt(c)) / max(a0 * sqrt(a0) + a1 * sqrt(a1), 1e-9);
    }
    return q;
}
float CHGlowZ(uint id, float sinPitch, float typ, float3 p)
{
    float s = clamp(sinPitch, 0.01, 1.0), lnR = log(3.8);
    if (typ > 0.5)
    {
        float3 d = p - _EC.xyz; float r = length(d), sl = dot(d, _EN.xyz) / max(r, 1e-6), L = max(r / (CH_RE * max(1.0 - sl * sl, 1e-4)), 1.05);
        lnR = log(L * L * L * sqrt(4.0 - 3.0 / L));
    }
    float zp = AurPeak(AurKeV(id));
    return zp + (_GlowTop - zp) * clamp(-log(s * s) / lnR, 0.0, 1.5);
}
float3 CHHsv(float h, float s, float v) { float3 k = saturate(abs(frac(h + float3(0.0, 2.0, 1.0) / 3.0) * 6.0 - 3.0) - 1.0); return v * lerp(float3(1.0, 1.0, 1.0), k, s); }
float3 CHContFrame(float3 a, float3 u, float3 r) { float3 k = cross(u, a); float c = dot(u, a); return normalize(r * c + cross(k, r) + k * (dot(k, r) / max(1.0 + c, 1e-4))); }
float3 CHSweep(float f) { return CHHsv(lerp(0.86, 0.40, saturate(f)), 0.8, 0.62); }
float3 CHWheel(float a) { return CHHsv(frac(a / 6.2831853), 0.75, 0.6); }
float3 CHColorAt(float typ, uint id, float sinPitch, float3 p)
{
    bool earth = typ > 0.5;
    float3 mid = 0.5 * (_C0.xyz + _C1.xyz), ax = normalize(_C1.xyz - _C0.xyz), n = earth ? _EN.xyz : ax, d = p - (earth ? _EC.xyz : mid);
    float r = max(length(d), 1e-6), along = dot(d, n), sl = clamp(along / r, -1.0, 1.0);
    float3 b1 = CHContFrame(ax, float3(1.0, 0.0, 0.0), float3(0.0, 1.0, 0.0)), g1 = CHContFrame(_EN.xyz, float3(0.0, 1.0, 0.0), float3(1.0, 0.0, 0.0)), b2 = cross(ax, b1), g2 = cross(_EN.xyz, g1);
    float3 col = CHKindColor(typ, id, sinPitch);
    if (_ColorBy > 6.5) col = lerp(float3(1.0, 0.36, 0.16), float3(0.18, 0.62, 1.0), smoothstep(0.85, 1.15, CHTrapQ(typ, p, sinPitch))) * 0.62;
    else if (_ColorBy > 5.5) col = AurHue(CHGlowZ(id, sinPitch, typ, p));
    else if (_ColorBy > 4.5)
    {
        float sh = _ShareTex.Load(int3(id % CHRowN(), id / CHRowN(), 0)).r;
        float3 db = p - mid, de = p - _EC.xyz;
        float2 ve = normalize(float2(dot(de, g1), dot(de, g2)) + float2(1e-9, 0.0)), vb = normalize(float2(dot(db, b1), dot(db, b2)) + float2(1e-9, 0.0)), hv = lerp(ve, vb, sh);
        if (dot(hv, hv) <= 1e-6) hv = sh > 0.5 ? vb : ve;
        col = CHWheel(atan2(hv.y, hv.x));
    }
    else if (_ColorBy > 2.5) col = CHSweep(earth ? (r / CH_RE / max(1.0 - sl * sl, 0.05) - 1.6) / 2.0 : length(d - along * n) / 0.35);
    if (_Stria > 0.5)
    {
        float ang = earth ? atan2(dot(d, g2), dot(d, g1)) : atan2(dot(d, b2), dot(d, b1)), q;
        if (earth) q = ang * _StriaN / 6.2831853 + _StriaN * (r / CH_RE / max(1.0 - sl * sl, 1e-4)) / 40.0;
        else
        {
            float h = 0.5 * length(_C1.xyz - _C0.xyz), A2 = CH_A * CH_A, a0 = A2 / (A2 + (along + h) * (along + h)), a1 = A2 / (A2 + (along - h) * (along - h)), c = A2 / (A2 + h * h);
            q = ang * _StriaN / 6.2831853 + 15.0 * (max(r * r - along * along, 0.0) * (a0 * sqrt(a0) + a1 * sqrt(a1)) / (2.0 * c * sqrt(c)));
        }
        col *= 1.0 + _StriaM * cos(6.2831853 * frac(q));
    }
    return col;
}
float3 CHColorOf(float typ, uint id, float sinPitch, float3 p)
{
    float3 col = CHKindColor(typ, id, sinPitch);
    [branch] if (_ColorBy > 2.5 || _Stria > 0.5) col = CHColorAt(typ, id, sinPitch, p);
    else if (_ColorBy > 0.5)
    {
        bool earth = typ > 0.5;
        float3 n = earth ? _EN.xyz : normalize(_C1.xyz - _C0.xyz), d = p - (earth ? _EC.xyz : 0.5 * (_C0.xyz + _C1.xyz));
        float r = max(length(d), 1e-6), along = dot(d, n);
        if (_ColorBy < 1.5) col = CHHsv(lerp(0.86, 0.40, saturate(0.5 + (earth ? asin(clamp(along / r, -1.0, 1.0)) / 1.6 : along / 1.1))), 0.8, 0.62);
        else
        {
            float3 e1 = earth ? CHContFrame(n, float3(0.0, 1.0, 0.0), float3(1.0, 0.0, 0.0)) : CHContFrame(n, float3(1.0, 0.0, 0.0), float3(0.0, 1.0, 0.0));
            col = CHHsv(frac(atan2(dot(d, cross(n, e1)), dot(d, e1)) / 6.2831853), 0.75, 0.6);
        }
    }
    return col;
}

float CHEarthGlow(float typ, float3 p) { return typ < 0.5 ? 1.0 : lerp(_EarthIn, _EarthOut, smoothstep(1.4, 3.2, length(p - _EC.xyz) / CH_RE)); }

float4 _SeedFade;
float CHSeedFade(float3 p, float typ, uint id)
{
    float T = abs(_SeedFade.y), w = 1.0; uint c, m;
    [branch] if (T > 0.0 && !CHIsPool(float(id)) && !CHInChain(id, typ, c, m))
    {
        float ph = frac(_SeedFade.x + float(id & 63u) / 64.0) * T, a = max(_SeedFade.z, 1e-4), b = max(_SeedFade.w, 1e-4);
        w = smoothstep(0.0, a, T - ph) * smoothstep(0.0, b, ph) / (1.0 - 0.5 * (a + b) / T);
        if (typ < 0.5 && _SeedFade.y > 0.0)
        {
            float3 ax = _C1.xyz - _C0.xyz; float h = 0.5 * length(ax);
            w = lerp(w, 1.0, smoothstep(h, h + 0.3, abs(dot(p - 0.5 * (_C0.xyz + _C1.xyz), ax)) / max(2.0 * h, 1e-6)));
        }
    }
    return w;
}

float CHEdgeWeight(float3 p, float typ, float sinPitch, uint id)
{
    float w;
    if (typ < 0.5)
    {
        w = max(1.0 - smoothstep(6.8 - 1.5, 6.8, length(p - 0.5 * (_C0.xyz + _C1.xyz))), _Shared > 0.5 ? 1.0 - smoothstep((16.0 - 3.5) * CH_RE, 16.0 * CH_RE, length(p - _EC.xyz)) : 0.0);
    }
    else
    {
        float3 d = (p - _EC.xyz) / CH_RE;
        float r = max(length(d), 1e-6);
        w = 1.0 - smoothstep(16.0 - 3.5, 16.0, r);
        float sl = dot(d, _EN.xyz) / r, cl2 = max(1.0 - sl * sl, 1e-6), L = r / cl2;
        if (_Liou > 0.5 && !CHIsPool(float(id)))
        {
            if (typ < 1.5)
            {
                float s2 = sinPitch * sinPitch * cl2 * cl2 * cl2 / sqrt(1.0 + 3.0 * sl * sl);
                float a0 = degrees(asin(sqrt(saturate(s2))));
                w *= CHTaper(L, 2.0, 3.2, 0.3) * CHTaper(a0, 40.0, 89.0, 8.0) / ((1.0 - 0.3 / 1.2) * (1.0 - 8.0 / 49.0));
            }
            else { float2 Ls = CHPrecL(); w *= CHTaper(L, Ls.x, Ls.y, 0.2) / (1.0 - 0.2 / (Ls.y - Ls.x)); }
        }
    }
    return w * CHSeedFade(p, typ, id);
}

float3 ToLinear(float3 c)
{
    #ifdef UNITY_COLORSPACE_GAMMA
    return c;
    #else
    return GammaToLinearSpace(c);
    #endif
}

float CHLookReach(float a) { float la = abs(a); return la - 8.0 * floor(la / 8.0) + 0.07; }
uint CHLookValid(float a) { return (uint)floor(abs(a) / 8.0); }

float _LineWide;
float CHLineRaster(float4 a, float4 b)
{
    if (_LineWide > 0.5) return 1.0;
    if (a.w <= 1e-5 || b.w <= 1e-5) return 0.9003 / 1.4;
    float2 d = (b.xy / b.w - a.xy / a.w) * _ScreenParams.xy;
    float l = length(d);
    return l > 1e-6 ? max(abs(d.x), abs(d.y)) / (1.4 * l) : 1.0 / 1.4;
}

float _LineStyle;
float CHLineGain(float s, float bRel, float clock)
{
    if (_LineStyle < 0.5) return 1.0;
    float g = clamp(0.35 * log(2.0 * log(max(bRel, 0.0) + 1.0) + 1.0) / log(2.0 * log(2.0) + 1.0) + 0.1, 0.05, 2.5);
    return g * (0.25 + 1.6 * smoothstep(0.35, 0.5, 1.0 - abs(frac((s - 0.25 * clock) / 0.18) * 2.0 - 1.0)));
}

float _CHAllLines;
float CHPageShare() { return _CHAllLines > 0.5 ? 1.0 : clamp(0.5 * _ScreenParams.y * abs(UNITY_MATRIX_P[1][1]) / 2332.0, 0.1, 1.0); }
bool CHLineOn(uint id) { return float(CHPcg(id ^ 374761393u) >> 8u) * (1.0 / 16777216.0) < CHPageShare(); }

bool CHSphereInView(float3 p, float r)
{
    float4 w = float4(mul(unity_ObjectToWorld, float4(p, 1.0)).xyz, 1.0);
    float rs = r * length(float3(unity_ObjectToWorld._m00, unity_ObjectToWorld._m10, unity_ObjectToWorld._m20));
    float4x4 M = UNITY_MATRIX_VP;
    float4 a = M[3] + M[0], b = M[3] - M[0], c = M[3] + M[1], d = M[3] - M[1];
    return dot(a, w) >= -rs * length(a.xyz) && dot(b, w) >= -rs * length(b.xyz) && dot(c, w) >= -rs * length(c.xyz) && dot(d, w) >= -rs * length(d.xyz)
        && dot(M[3], w) >= -rs * length(M[3].xyz);
}

#endif
