#ifndef CHARGED_COMMON
#define CHARGED_COMMON

#define CH_PI 3.14159265359
#define CH_A 0.6
#define CH_RE 0.42
#define CH_BQ 60.0
#define CH_FLARE_T 0.8
#define CH_SPEED_B 1.3
#define CH_SPEED_E 1.25
#define CH_POOL0 42000.0
#define CH_POOLN 23536.0
#define CH_RAW 0.0625

float4 _C0, _C1, _N0, _N1;
float4 _EC, _EN;
float _I;
float _Sab;
float _Seed;
float _PitchScale;
float _DipoleStrength;
float _DipoleMul;
float CHOM0() { return _DipoleStrength * (_DipoleMul > 0.0 ? _DipoleMul : 1.0); }
float _Layout;
float _Shared;
float _Count;

#define CH_N1 1517u
#define CH_BASE1 342000.0
uint CHRowN() { return _Layout > 0.5 ? CH_N1 : 256u; }
float CHBaseF() { return _Layout > 0.5 ? CH_BASE1 : 65536.0; }
float CHPoolNF() { return CHBaseF() - CH_POOL0; }
bool CHIsPool(float i) { return i >= CH_POOL0 && i < CHBaseF(); }
bool CHIsActive(float i)
{
    float b = CHBaseF();
    bool on = i < b + CH_POOL0 * (_Count - 1.0);
    if (i < b) on = i >= CH_POOL0 || (i < 16000.0 ? i / 16000.0 : (i < 32000.0 ? (i - 16000.0) / 16000.0 : (i - 32000.0) / 10000.0)) < _Count;
    return on;
}
float CHKindOf(uint i)
{
    float k = i < 16000u ? 0.0 : (i < 32000u ? 1.0 : (i < 42000u ? 2.0 : 0.0));
    if (float(i) >= CHBaseF())
    {
        uint e = ((i - (uint)CHBaseF()) / CHRowN()) % 21u;
        k = e < 8u ? 0.0 : (e < 16u ? 1.0 : 2.0);
    }
    return k;
}

float CHMix(float a, float b, float t) { return a * (1.0 - t) + b * t; }
float CHMod(float x, float y) { return x - y * floor(x / y); }

uint CHPcg(uint v)
{
    uint s = v * 747796405u + 2891336453u;
    uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u;
    return (w >> 22u) ^ w;
}

float _CarrierOff, _TrailShareSet;
float CHAutoShare() { float n = CH_POOL0 * _Count; return (_CarrierOff > 0.5 || n <= 1.0001e6) ? 1.0 : 1e6 / n; }
float CHCarrierShare() { float a = CHAutoShare(); return a * min(_TrailShareSet > 0.0 ? _TrailShareSet : 1.0, a); }
bool CHCarrier(uint id) { float s = CHCarrierShare(); return s >= 1.0 || float(CHPcg(id ^ 2654435769u) >> 8u) * (1.0 / 16777216.0) < s; }

Texture2D<float4> _StateP, _StateV;
float _StateSplit;
float4 CHLoadP(Texture2D<float4> t, int2 c) { float4 r; [branch] if (_StateSplit > 0.5) r = _StateP.Load(int3(c, 0)); else r = t.Load(int3(c.x * 2, c.y, 0)); return r; }
float4 CHLoadV(Texture2D<float4> t, int2 c) { float4 r; [branch] if (_StateSplit > 0.5) r = _StateV.Load(int3(c, 0)); else r = t.Load(int3(c.x * 2 + 1, c.y, 0)); return r; }

float4 CHRnd4(uint id, uint salt)
{
    uint a = CHPcg(id ^ CHPcg((uint)_Seed + salt * 2654435769u));
    uint b = CHPcg(a + 2654435769u), c = CHPcg(b + 2654435769u), d = CHPcg(c + 2654435769u);
    return float4(float(a >> 8u), float(b >> 8u), float(c >> 8u), float(d >> 8u)) * (1.0 / 16777216.0);
}

float CHChargeSign(uint id) { return (CHPcg(id ^ 1540483477u) >> 31u) == 0u ? -1.0 : 1.0; }

#define CH_CHAIN_M 960u
#define CH_CHAIN_R 8u
#define CH_CHAIN_CYC 720u
#define CH_SHEET_G 16u
#define CH_SHEET_W 0.2
float _Chains, _ChainShare, _ChainJit, _ChainFrame;
float _ChainFrac, _ChainEnd;

uint CHSheetOf(uint c) { return _Chains > 3.5 ? c / CH_SHEET_G : c; }
uint CHKindNB(uint k) { return k == 2u ? 10000u : 16000u; }

uint CHKindLoc(uint i, uint k)
{
    uint loc = i - k * 16000u, b = (uint)CHBaseF();
    if (i >= b)
    {
        uint rn = CHRowN(), q = i - b, R = q / rn, C = R / 21u, n = k == 2u ? 5u : 8u;
        loc = CHKindNB(k) + (C * n + (R - 21u * C) - k * 8u) * rn + (q - R * rn);
    }
    return loc;
}
uint CHIdOf(uint k, uint loc)
{
    uint nb = CHKindNB(k), id = k * 16000u + loc;
    if (loc >= nb)
    {
        uint rn = CHRowN(), n = k == 2u ? 5u : 8u, q = loc - nb, R = q / rn, C = R / n;
        id = (uint)CHBaseF() + (C * 21u + k * 8u + (R - C * n)) * rn + (q - R * rn);
    }
    return id;
}
bool CHChainOn(uint c, uint k)
{
    uint h = CHSheetOf(c) * 747796405u + k * 2891336453u + 5003u;
    h = ((h >> ((h >> 28u) + 4u)) ^ h) * 277803737u; h = (h >> 22u) ^ h;
    return float(h >> 8u) * (1.0 / 16777216.0) < _ChainShare;
}
bool CHInChain(uint id, float typ, out uint c, out uint m)
{
    bool on = false; c = 0u; m = 0u;
    [branch] if (_Chains > 0.5 && !CHIsPool(float(id)))
    {
        uint k = (uint)(typ + 0.5), loc = CHKindLoc(id, k);
        c = loc / CH_CHAIN_M; m = loc - c * CH_CHAIN_M;
        on = CHChainOn(c, k);
    }
    return on;
}
float _SignGroup;
uint CHSignId(uint id, float typ)
{
    uint c, m, r = id;
    [branch] if (_SignGroup > 0.5) r = (id & 63u) + 7u;
    else if (CHInChain(id, typ, c, m))
    {
        uint k = (uint)(typ + 0.5), lead = (_Chains > 3.5 ? CHSheetOf(c) * CH_SHEET_G : c) * CH_CHAIN_M, nb = CHKindNB(k);
        r = k * 16000u + lead;
        if (lead >= nb) { uint q = lead - nb, per = k == 2u ? 5u : 8u, bl = q / per; r = (uint)CHBaseF() + bl * 21u + k * 8u + (q - per * bl); }
    }
    return r;
}
float CHSign(uint id, float typ) { return CHChargeSign(CHSignId(id, typ)); }
uint CHGroup(uint id, float typ) { uint c, m; bool on = CHInChain(id, typ, c, m); return (on ? CHSheetOf(c) : id) & 63u; }

void CHChainClock(uint c, out uint fc, out uint cyc)
{
    uint t = (uint)_ChainFrame + (uint)(frac(float(CHSheetOf(c)) * 0.6180340) * float(CH_CHAIN_CYC));
    cyc = t / CH_CHAIN_CYC; fc = t - cyc * CH_CHAIN_CYC;
}
void CHChainOut(uint c, out uint nOut, out float life, out uint cyc)
{
    uint fc;
    CHChainClock(c, fc, cyc);
    float e = float(fc) + _ChainEnd, C = float(CH_CHAIN_CYC);
    if (e > C) { e -= C; cyc += 1u; }
    nOut = min((uint)ceil(e * float(CH_CHAIN_R)), CH_CHAIN_M); life = (e - 1.0) / C;
}
float4 CHRndC(uint k, uint salt)
{
    uint a = CHPcg(k ^ CHPcg(salt * 2654435769u + 977u)), b = CHPcg(a + 2654435769u), c = CHPcg(b + 2654435769u), d = CHPcg(c + 2654435769u);
    return float4(float(a >> 8u), float(b >> 8u), float(c >> 8u), float(d >> 8u)) * (1.0 / 16777216.0);
}

void CHBasis(float3 a, out float3 e1, out float3 e2)
{
    float3 h = abs(a.y) < 0.9 ? float3(0.0, 1.0, 0.0) : float3(1.0, 0.0, 0.0);
    e1 = normalize(cross(a, h));
    e2 = cross(a, e1);
}

// Complete elliptic integrals K and E.
// Milne-Thomson (1964), eqs. 17.3.34 and 17.3.36, https://personal.math.ubc.ca/~cbm/aands/
float2 CHEllipKE(float m1)
{
    m1 = clamp(m1, 1e-6, 1.0);
    float l = -log(m1);
    float Kk = (1.38629436112 + m1 * (0.09666344259 + m1 * (0.03590092383 + m1 * (0.03742563713 + m1 * 0.01451196212))))
             + l * (0.5 + m1 * (0.12498593597 + m1 * (0.06880248576 + m1 * (0.03328355346 + m1 * 0.00441787012))));
    float Ee = (1.0 + m1 * (0.44325141463 + m1 * (0.06260601220 + m1 * (0.04757383546 + m1 * 0.01736506451))))
             + l * (m1 * (0.24998368310 + m1 * (0.09200180037 + m1 * (0.04069697526 + m1 * 0.00526449639))));
    return float2(Kk, Ee);
}

#define CH_AW 0.04
// Magnetic field of a current loop.
// Simpson et al. (2001), https://ntrs.nasa.gov/citations/20010038494
float2 CHLoopB(float rho, float zl)
{
    float u = rho - CH_A, d2 = u * u + zl * zl, f = 1.0, rq = rho, zq = zl;
    if (d2 < CH_AW * CH_AW)
    {
        float d = sqrt(d2), k = CH_AW / max(d, 1e-6);
        rq = CH_A + u * k; zq = zl * k; f = d / CH_AW;
    }
    float r2 = rq * rq + zq * zq;
    float al2 = CH_A * CH_A + r2 - 2.0 * CH_A * rq, be2 = CH_A * CH_A + r2 + 2.0 * CH_A * rq;
    float2 ke = CHEllipKE(al2 / be2);
    float c = CH_A / (CH_PI * al2 * sqrt(be2));
    return f * float2(c * zq * ((CH_A * CH_A + r2) * ke.y - al2 * ke.x) * rho / rq, c * ((CH_A * CH_A - r2) * ke.y + al2 * ke.x));
}

float3 CHCoilField(float3 p, float3 c, float3 n)
{
    float3 q = p - c;
    float zl = dot(q, n);
    float3 perp = q - zl * n;
    float rs = max(length(perp), 0.015);
    float2 b = CHLoopB(rs, zl);
    return (b.x / (rs * rs)) * perp + b.y * n;
}

float3 CHBottleB(float3 p)
{
    float3 b = CHCoilField(p, _C0.xyz, _N0.xyz);
    if (_Sab < 2.5 || _Sab > 3.5) b += CHCoilField(p, _C1.xyz, _N1.xyz);
    return _I * b;
}

float3 CHDipoleB(float3 p)
{
    float3 d = p - _EC.xyz;
    float r = max(length(d) / CH_RE, 0.9);
    float3 rh = normalize(d);
    float3 m = -_EN.xyz;
    return (3.0 * dot(m, rh) * rh - m) / (r * r * r);
}

float3 CHSysB(float3 p, float typ)
{
    return _Shared > 0.5 ? CH_BQ * CHBottleB(p) + CHOM0() * CHDipoleB(p) : (typ < 0.5 ? CH_BQ * CHBottleB(p) : CHOM0() * CHDipoleB(p));
}

float3 CHQmB(float3 p, float typ, float sg)
{
    return sg * CHSysB(p, typ);
}

float3 CHRotateExact(float3 v, float3 W, float h)
{
    float w = length(W), c = cos(w * h), sn = sin(w * h);
    float3 b = W / max(w, 1e-12);
    return v * c + cross(v, b) * sn + b * dot(b, v) * (1.0 - c);
}

// Fourth-order integrator.
// Yoshida (1990), https://doi.org/10.1016/0375-9601(90)90092-3, and Schmitz (2026),
// https://doi.org/10.48550/arXiv.2603.06509
void CHYoshida(inout float3 x, inout float3 v, float typ, float sg, float h)
{
    const float G1 = 1.3512071919596578, G2 = -1.7024143839193156;
    x += v * (G1 * 0.5 * h); v = CHRotateExact(v, CHQmB(x, typ, sg), G1 * h);
    x += v * ((G1 + G2) * 0.5 * h); v = CHRotateExact(v, CHQmB(x, typ, sg), G2 * h);
    x += v * ((G1 + G2) * 0.5 * h); v = CHRotateExact(v, CHQmB(x, typ, sg), G1 * h);
    x += v * (G1 * 0.5 * h);
}

struct CHS { float3 x; float3 v; float t; float f; };

CHS CHUnborn(float typ)
{
    CHS s;
    s.x = float3(1000.0, 0.0, 0.0); s.v = float3(0.0, 0.0, 0.0); s.t = typ; s.f = 1e9;
    return s;
}

float _Flock;

float _Pulse, _SheetOn, _Oval, _Caustic, _SimT;
Texture2D<float4> _SheetTab;
float2 CHPrecL() { return _Oval > 0.5 ? float2(6.0, 8.0) : float2(2.4, 3.2); }
float CHPatchOn(float2 q)
{
    uint2 c = (uint2)min(floor(q * float2(48.0, 4.0)), float2(47.0, 3.0));
    uint h = CHPcg(c.x * 73u + c.y * 9781u + 12345u);
    float T = lerp(2.0, 20.0, float(h & 1023u) / 1023.0), x = frac(_SimT / T + float((h >> 10u) & 1023u) / 1023.0);
    return 0.05 + 0.95 * (smoothstep(0.0, 0.08, x) - smoothstep(0.5, 0.58, x));
}
float2 CHPulsePick(float2 q0, float a0, bool keepY)
{
    float2 best = q0; bool got = false;
    [loop] for (uint k = 0u; k < 8u && !got; k++)
    {
        float2 c = frac(q0 + float2(0.6180340, keepY ? 0.0 : 0.4142136) * float(k));
        if (frac(a0 + 0.7548777 * float(k)) < CHPatchOn(c)) { best = c; got = true; }
    }
    return best;
}
float2 CHSheetPick(float4 r)
{
    uint h = CHPcg((uint)(r.x * 16777216.0) ^ ((uint)(r.w * 16777216.0) * 2654435769u));
    float4 t = _SheetTab.Load(int3(h & 511u, (h >> 9u) & 511u, 0));
    float2 q = _Pulse > 0.5 ? t.zw : t.xy;
    return dot(q, q) > 0.0 ? q : r.xy;
}

CHS CHSpawnFrom(float4 r, float4 r2, float typ, float gid)
{
    bool coh = _Flock > 4.5;
    if (_Flock > 6.5)
    {
        uint gk = (uint)(gid * 64.0 + 0.5) * 7u + (uint)(typ + 0.5) + 4001u;
        float4 g4 = CHRndC(gk, 4u);
        r = lerp(CHRndC(gk, 3u), r, 0.04); r2.z = lerp(g4.z, r2.z, 0.04); r2.y = g4.y;
    }
    CHS s;
    s.t = typ; s.f = -0.5;
    float g = r2.x * 2.0 * CH_PI, sg = r2.y < 0.5 ? -1.0 : 1.0;
    if (coh) g = gid * 2.0 * CH_PI;
    if (typ < 0.5)
    {
        float3 ax = normalize(_C1.xyz - _C0.xyz), e1, e2;
        CHBasis(ax, e1, e2);
        float phi = r.x * 2.0 * CH_PI, rad = coh ? CHMix(0.02, 0.35, gid) : 0.2 * sqrt(r.y);
        if (_SheetOn > 2.5) { float2 q = CHSheetPick(float4(r.xy, r.z, r2.w)); phi = q.x * 2.0 * CH_PI; rad = CHMix(0.02, 0.35, q.y); }
        s.x = 0.5 * (_C0.xyz + _C1.xyz) + ax * (r.z - 0.5) * 0.3 + rad * (cos(phi) * e1 + sin(phi) * e2);
        float pa = radians(CHMix(15.0, 88.0, r.w));
        s.v = CH_SPEED_B * (0.75 + 0.5 * r2.z) * (sg * cos(pa) * ax + sin(pa) * (cos(g) * e1 + sin(g) * e2));
    }
    else
    {
        float3 ax = _EN.xyz, e1, e2;
        CHBasis(ax, e1, e2);
        float2 at = float2(r.x, coh ? gid : r.y), Ls = typ < 1.5 ? float2(2.0, 3.2) : CHPrecL();
        [branch] if (typ < 1.5 ? _SheetOn > 1.5 : _SheetOn > 0.5) at = CHSheetPick(r);
        else if (typ > 1.5 && _Pulse > 0.5) at = CHPulsePick(at, r.w, coh);
        float lon = at.x * 2.0 * CH_PI;
        float3 rd = cos(lon) * e1 + sin(lon) * e2, tg = -sin(lon) * e1 + cos(lon) * e2;
        float L = CHMix(Ls.x, Ls.y, at.y), pa;
        if (typ < 1.5) pa = radians(CHMix(40.0, 89.0, r.z));
        else
        {
            float sa = sqrt(1.0 / (L * L * L * sqrt(4.0 - 3.0 / L)));
            pa = asin(sa) * 0.85 * r.z * _PitchScale;
        }
        s.x = _EC.xyz + CH_RE * L * rd;
        s.v = CH_SPEED_E * (0.75 + 0.5 * r2.z) * (sg * cos(pa) * ax + sin(pa) * (cos(g) * rd + sin(g) * tg));
        [branch] if (typ > 1.5 && _Oval > 0.5)
        {
            float h = r2.w, lam = radians(lerp(15.0, 30.0, frac(h * 2.0))) * (h < 0.5 ? -1.0 : 1.0), cl = cos(lam), sl = sin(lam), rq = L * cl * cl;
            float3 pos = _EC.xyz + CH_RE * rq * (cl * rd + sl * ax), bh = normalize(CHDipoleB(pos));
            if (dot(bh, _EC.xyz - pos) < 0.0) bh = -bh;
            float lc2 = sqrt(1.0 + 3.0 * sl * sl) / (rq * rq * rq * sqrt(4.0 - 3.0 / L)), pa2 = asin(sqrt(saturate(lc2))) * 0.85 * r.z * _PitchScale;
            float3 p1 = normalize(cross(bh, float3(0.31, 0.87, 0.38))), p2 = cross(bh, p1);
            s.x = pos; s.v = CH_SPEED_E * (0.75 + 0.5 * r2.z) * (cos(pa2) * bh + sin(pa2) * (cos(g) * p1 + sin(g) * p2));
        }
    }
    return s;
}

CHS CHSpawn(uint id, float typ)
{
    CHS s = CHUnborn(typ);
    [branch] if (!CHIsPool(float(id)))
    {
        float4 r = CHRnd4(id, 1u), r2 = CHRnd4(id, 2u);
        [branch] if (_Caustic > 0.5 && _Flock > 4.5 && id < 32000u && typ < 1.5)
        {
            uint k = (id - (typ < 0.5 ? 0u : 16000u)) >> 6u, row = k / 25u;
            float b = (float(row) + 0.5) / 10.0;
            r.x = (float(k - row * 25u) + 0.5) / 25.0; r2.z = 0.5; r2.y = 0.75;
            if (typ < 0.5) { r.w = b; r.z = 0.5; } else r.z = b;
        }
        s = CHSpawnFrom(r, r2, typ, float(id & 63u) / 64.0);
    }
    return s;
}

CHS CHChainEmit(uint c, float typ, uint cyc, uint m)
{
    uint cs = CHSheetOf(c), key = cs * 3u + (uint)(typ + 0.5) + cyc * 104729u;
    CHS s = CHSpawnFrom(CHRndC(key, 1u), CHRndC(key, 2u), typ, float(cs & 63u) / 64.0);
    [branch] if (_Chains > 3.5)
    {
        float3 ax = typ < 0.5 ? normalize(_C1.xyz - _C0.xyz) : _EN.xyz, e = cross(ax, s.x - (typ < 0.5 ? 0.5 * (_C0.xyz + _C1.xyz) : _EC.xyz));
        float l2 = dot(e, e); e = l2 > 1e-12 ? e / sqrt(max(l2, 1e-12)) : float3(1.0, 0.0, 0.0);
        s.x += e * ((float(c - cs * CH_SHEET_G) - 0.5 * float(CH_SHEET_G - 1u)) * CH_SHEET_W / float(CH_SHEET_G - 1u));
    }
    float u = float(m) / float(CH_CHAIN_M), sp = length(s.v);
    float3 j = float3(0.0, 0.0, 0.0);
    [unroll] for (uint k = 1u; k <= 3u; k++) j += sin(6.2831853 * (float(k) * u + CHRndC(key, 20u + k).xyz)) / float(k);
    s.v = normalize(s.v + _ChainJit * sp * 0.25 * j) * sp;
    return s;
}

CHS CHSpawnPuff(uint id, float puffType, float3 puffPos, float slot, float simT)
{
    uint key = (uint)(slot + 0.5) + 9001u;
    float4 r = CHRnd4(id, 3u);
    [branch] if (_Chains > 0.5) r = CHRndC(key, 3u);
    float4 r2 = CHRnd4(id, 4u);
    CHS s;
    s.t = puffType; s.f = -0.5;
    float ct = r.x * 2.0 - 1.0, ph = r.y * 2.0 * CH_PI, st = sqrt(1.0 - ct * ct);
    s.v = (puffType < 0.5 ? CH_SPEED_B : CH_SPEED_E) * (0.75 + 0.5 * r.z) * float3(st * cos(ph), ct, st * sin(ph));
    s.x = puffPos + (r2.xyz - 0.5) * 0.06;
    [branch] if (_Chains > 0.5)
    {
        float3 j = float3(0.0, 0.0, 0.0); float sp = length(s.v);
        [unroll] for (uint k = 1u; k <= 3u; k++) j += sin(6.2831853 * (float(k) * simT * 0.5 + CHRndC(key, 20u + k).xyz)) / float(k);
        s.v = normalize(s.v + _ChainJit * sp * 0.25 * j) * sp; s.x = puffPos;
    }
    return s;
}

void CHInit(uint idx, bool test, out float4 P, out float4 V)
{
    float typ = CHKindOf(idx);
    float f = CHIsPool(float(idx)) ? 1e9 : ((typ > 1.5 && !test) ? 0.001 + CHRnd4(idx, 6u).x * 3.0 : 1e-6);
    P = float4(1000.0, 0.0, 0.0, typ);
    V = float4(0.0, 0.0, 0.0, f);
}

#endif
