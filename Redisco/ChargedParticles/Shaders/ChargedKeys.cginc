#ifndef CHARGED_KEYS
#define CHARGED_KEYS
#define CH_KEY_STEP 8.0
#define CH_KEY_N 9u
uint CHKeyStride() { return CH_POOL0 * _Count > 1.302e6 ? 2u : 1u; }
uint CHKeyRank(uint id) { return CHPcg(id ^ 2654435769u) >> 8u; }
uint CHKeyId(uint slot)
{
    uint a = slot * 2u;
    return CHKeyStride() < 2u ? slot : (CHKeyRank(a + 1u) < CHKeyRank(a) ? a + 1u : a);
}
bool CHKeyIn(uint id) { return id < CHRowN() * CHRowN(); }
bool CHKeyCarrier(uint id)
{
    float s = CHCarrierShare();
    if (CHKeyStride() > 1u) s = 1.0 - sqrt(saturate(1.0 - 2.0 * s));
    return CHKeyIn(id) && (s >= 1.0 || float(CHKeyRank(id)) * (1.0 / 16777216.0) < s);
}
float3 CHKeyOrigin(float typ) { return typ < 0.5 ? float3(-1.8, 1.05, 0.0) : float3(3.3, 1.15, 0.0); }

struct CHKey { float3 R; float w; float3 r; float3 b; bool ok; float age; };

CHKey CHKeyOf(float4 P, float4 V, float3 W)
{
    CHKey k;
    k.R = P.xyz; k.w = 0.0; k.r = float3(0.0, 0.0, 0.0); k.b = float3(0.0, 0.0, 1.0); k.age = 0.0; k.ok = P.x < 500.0;
    if (k.ok && V.w <= 0.0) { k.w = max(length(W), 1e-6); k.r = cross(W, V.xyz) / (k.w * k.w); k.R = P.xyz - k.r; k.b = W / k.w; }
    return k;
}

#ifdef CH_KEY_WRITE
uint CHOct12(float3 b)
{
    float2 o = b.xy / (abs(b.x) + abs(b.y) + abs(b.z));
    if (b.z < 0.0) o = (1.0 - abs(o.yx)) * float2(o.x >= 0.0 ? 1.0 : -1.0, o.y >= 0.0 ? 1.0 : -1.0);
    uint2 u = (uint2)floor((o * 0.5 + 0.5) * 4095.0 + 0.5);
    return u.x | (u.y << 12u);
}
uint3 CHFix16(float3 x) { return (uint3)floor(saturate(x / 16.0 + 0.5) * 65535.0 + 0.5); }
uint CHHalfRN(float v)
{
    uint a = asuint(v) & 0x7FFFFFFFu, nrm = min((a + 0xC8000FFFu + ((a >> 13) & 1u)) >> 13, 0x7C00u);
    return a < 0x38800000u ? (uint)round(asfloat(a) * 16777216.0) : nrm;
}
int4 CHKeyPack(CHKey k, float typ)
{
    float3 d = k.R - CHKeyOrigin(typ); float rl = length(k.r);
    uint3 q = CHFix16(d); uint rh = CHHalfRN(rl), wh = CHHalfRN(k.w);
    uint4 u = uint4(q.x | (q.y << 16u), q.z | (wh << 16u), CHOct12(rl > 1e-9 ? k.r / rl : k.b.yzx) | ((rh >> 8u) << 24u), CHOct12(k.b) | ((rh & 255u) << 24u));
    if (!k.ok || max(abs(d.x), max(abs(d.y), abs(d.z))) > 7.99) u = uint4(4294967295u, 4294967295u, 4294967295u, 4294967295u);
    return asint(u);
}
#else
Texture2D<int4> _K1, _K2, _K3, _K4, _K5, _K6, _K7, _K8;
Texture2D<float4> _ShareTex;
float _KeyPhase;
float3 CHUnOct12(uint v)
{
    float2 o = float2(v & 4095u, (v >> 12u) & 4095u) * (2.0 / 4095.0) - 1.0;
    float3 b = float3(o, 1.0 - abs(o.x) - abs(o.y));
    if (b.z < 0.0) b.xy = (1.0 - abs(b.yx)) * float2(b.x >= 0.0 ? 1.0 : -1.0, b.y >= 0.0 ? 1.0 : -1.0);
    return normalize(b);
}
CHKey CHKeyLoad(uint i, int3 c, float typ)
{
    int4 s;
    [forcecase] switch (i)
    {
        case 1u: s = _K1.Load(c); break; case 2u: s = _K2.Load(c); break; case 3u: s = _K3.Load(c); break; case 4u: s = _K4.Load(c); break;
        case 5u: s = _K5.Load(c); break; case 6u: s = _K6.Load(c); break; case 7u: s = _K7.Load(c); break; default: s = _K8.Load(c); break;
    }
    uint4 u = asuint(s); CHKey k;
    k.ok = u.x != 4294967295u;
    k.R = CHKeyOrigin(typ) + (float3(u.x & 65535u, u.x >> 16u, u.y & 65535u) * (1.0 / 65535.0) - 0.5) * 16.0;
    k.w = f16tof32(u.y >> 16u);
    k.r = f16tof32(((u.z >> 24u) << 8u) | (u.w >> 24u)) * CHUnOct12(u.z & 16777215u);
    k.b = CHUnOct12(u.w & 16777215u);
    k.age = _KeyPhase + CH_KEY_STEP * float(i - 1u);
    return k;
}
CHKey CHKeyNow(float4 P, float4 V, uint id, int3 c)
 { return CHKeyOf(P, V, CHSign(id, P.w) * _ShareTex.Load(c).yzw); }
bool CHKeyLink(CHKey C, CHKey A) { return C.ok && A.ok && length(C.R - A.R) < 0.02 + 1.2 * 1.25 * 1.3 * (A.age - C.age) / 120.0; }
void CHKeyCentre(CHKey C1, CHKey C, CHKey A, CHKey A0, bool c1, bool a0, float a, out float3 R, out float3 mA, out float3 mC, out float f)
{
    float h = A.age - C.age; f = saturate((A.age - a) / h); float f2 = f * f, f3 = f2 * f; float3 chord = (C.R - A.R) / h;
    mA = a0 ? (C.R - A0.R) / (A0.age - C.age) : chord; mC = c1 ? (C1.R - A.R) / (A.age - C1.age) : chord;
    R = (2.0 * f3 - 3.0 * f2 + 1.0) * A.R + (f3 - 2.0 * f2 + f) * h * mA + (3.0 * f2 - 2.0 * f3) * C.R + (f3 - f2) * h * mC;
}
float3 CHTurn(float3 v, float3 b, float ang) { float c, s; sincos(ang, s, c); return v * c + cross(b, v) * s + b * (dot(b, v) * (1.0 - c)); }
float CHKeyTurn(CHKey C, CHKey A, float3 bb, out float est)
{
    float3 pa = A.r - bb * dot(A.r, bb), pc = C.r - bb * dot(C.r, bb); float D = (A.age - C.age) / 120.0;
    float meas = dot(pa, pa) * dot(pc, pc) > 1e-24 ? atan2(dot(bb, cross(pa, pc)), dot(pa, pc)) : 0.0;
    est = -0.5 * (A.w + C.w) * D;
    return meas + 6.2831853 * floor((est - meas) / 6.2831853 + 0.5);
}
float3 CHKeyAt(CHKey C1, CHKey C, CHKey A, CHKey A0, bool c1, bool a0, float a, float win)
{
    float3 R, mA, mC, bb = normalize(A.b + C.b); float f, est; CHKeyCentre(C1, C, A, A0, c1, a0, a, R, mA, mC, f);
    float h = A.age - C.age, D = h / 120.0, f2 = f * f, f3 = f2 * f, th = CHKeyTurn(C, A, bb, est);
    float ph = -(f3 - 2.0 * f2 + f) * A.w * D + (3.0 * f2 - 2.0 * f3) * th - (f3 - f2) * C.w * D;
    float3 r = lerp(CHTurn(A.r, bb, ph), CHTurn(C.r, bb, ph - th), f2 * (3.0 - 2.0 * f));
    float x = 0.5 * lerp(A.w, C.w, f) * D / h * win;
    float3 X = R + (x > 1e-3 ? sin(x) / max(x, 1e-3) : 1.0) * r;
    float sx = max(1.0 - saturate((abs(est) - 0.4) / 0.4), saturate((abs(th - est) - 0.3) / 0.3) * (1.0 - saturate(abs(est) - 2.0)));
    [branch] if (sx > 0.0)
    {
        float fr = 1.0 / 120.0;
        float3 v0 = A.w * fr * cross(A.r, A.b) + dot(mA, A.b) * A.b, v1 = C.w * fr * cross(C.r, C.b) + dot(mC, C.b) * C.b;
        float3 Xh = (2.0 * f3 - 3.0 * f2 + 1.0) * (A.R + A.r) + (f3 - 2.0 * f2 + f) * h * v0 + (3.0 * f2 - 2.0 * f3) * (C.R + C.r) + (f3 - f2) * h * v1;
        X = lerp(X, Xh, sx * sx * (3.0 - 2.0 * sx));
    }
    return X;
}
#endif
#endif
