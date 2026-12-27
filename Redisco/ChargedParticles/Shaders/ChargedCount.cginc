#ifndef CHARGED_COUNT
#define CHARGED_COUNT
#include "ChargedGrid.cginc"
#define CNT_W 512.0
#define CNT_H 1152.0
#define CNT_S 0.5
float CntA(float sys) { float x = (sys < 0.5 ? 6.8 : 16.0 * G_RE) / CNT_S; return log(x + sqrt(x * x + 1.0)); }
bool CntOuter(float3 p, out float3 c, out float sys)
{
    sys = length(p - _GeC.xyz) / (16.0 * G_RE) < length(p - _GbMid.xyz) / 6.8 ? 1.0 : 0.0;
    float3 cen, e1, e2, ax, ext; CartFrame(sys, cen, e1, e2, ax, ext);
    float3 d = p - cen, x = float3(dot(d, e1), dot(d, e2), dot(d, ax)) / CNT_S;
    c = (sign(x) * log(abs(x) + sqrt(x * x + 1.0)) / CntA(sys) * 0.5 + 0.5) * 64.0;
    return all(c >= 0.0) && all(c < 64.0);
}
float CntVol(float3 c, float sys)
{
    float A = CntA(sys), a = exp(A / 64.0), e = CNT_S * (a - 1.0 / a);
    float3 h = exp(A * (c / 32.0 - 1.0)); h = 0.5 * (h + 1.0 / h);
    return e * e * e * h.x * h.y * h.z;
}
float2 CntInnerTexel(float3 i, float sys) { return float2(i.x + 64.0 * GMod(i.z, 8.0), i.y + 16.0 * floor(i.z / 8.0) + 64.0 * sys); }
float2 CntOuterTexel(float3 i, float sys) { return float2(i.x + 64.0 * GMod(i.z, 8.0), i.y + 64.0 * floor(i.z / 8.0) + 512.0 * sys + 128.0); }
#ifdef CNT_READ
Texture2D<float> _CountTex;
float CntInnerAt(float3 u, float sys)
{
    float xf = u.x * 64.0 - 0.5, x0 = floor(xf), yf = clamp(u.y * 16.0, 0.5, 15.5) - 0.5, y0 = floor(yf), sf = u.z * 32.0 - 0.5, s0 = floor(sf);
    float2 x = float2(x0, x0 + 1.0), y = float2(y0, min(y0 + 1.0, 15.0)), s = float2(s0, s0 + 1.0); float fs = sf - s0;
    if (sys > 0.5) { x = float2(GMod(x.x, 64.0), GMod(x.y, 64.0)); s = clamp(s, 0.0, 31.0); }
    else { x = clamp(x, 0.0, 63.0); s = float2(GMod(s.x, 32.0), GMod(s.y, 32.0)); }
    float2 n;
    [unroll] for (uint k = 0u; k < 2u; k++)
    {
        float sl = k == 0u ? s.x : s.y;
        float a = _CountTex.Load(int3(CntInnerTexel(float3(x.x, y.x, sl), sys), 0)), b = _CountTex.Load(int3(CntInnerTexel(float3(x.y, y.x, sl), sys), 0));
        float c = _CountTex.Load(int3(CntInnerTexel(float3(x.x, y.y, sl), sys), 0)), d = _CountTex.Load(int3(CntInnerTexel(float3(x.y, y.y, sl), sys), 0));
        float v = lerp(lerp(a, b, xf - x0), lerp(c, d, xf - x0), yf - y0); if (k == 0u) n.x = v; else n.y = v;
    }
    return lerp(n.x, n.y, fs);
}
float CntOuterAt(float3 c, float sys)
{
    float sf = c.z - 0.5, s0 = clamp(floor(sf), 0.0, 63.0), s1 = min(s0 + 1.0, 63.0), f = saturate(sf - s0);
    float2 xy = clamp(c.xy, 0.5, 63.5) - 0.5, x0 = floor(xy), fr = xy - x0, x1 = min(x0 + 1.0, 63.0), n;
    [unroll] for (uint k = 0u; k < 2u; k++)
    {
        float sl = k == 0u ? s0 : s1;
        float a = _CountTex.Load(int3(CntOuterTexel(float3(x0, sl), sys), 0)), b = _CountTex.Load(int3(CntOuterTexel(float3(x1.x, x0.y, sl), sys), 0));
        float d = _CountTex.Load(int3(CntOuterTexel(float3(x0.x, x1.y, sl), sys), 0)), e = _CountTex.Load(int3(CntOuterTexel(float3(x1, sl), sys), 0));
        float v = lerp(lerp(a, b, fr.x), lerp(d, e, fr.x), fr.y); if (k == 0u) n.x = v; else n.y = v;
    }
    return lerp(n.x, n.y, f);
}
float CntAt(float3 p)
{
    float3 u; float sys, n = 0.0;
    [branch] if (GridCoord(p, u, sys)) n = CntInnerAt(u, sys);
    else if (CntOuter(p, u, sys)) n = CntOuterAt(u, sys) * (sys < 0.5 ? 4.99e-4 : 2.33e-3) / CntVol(u, sys);
    return n;
}
#endif
#endif
