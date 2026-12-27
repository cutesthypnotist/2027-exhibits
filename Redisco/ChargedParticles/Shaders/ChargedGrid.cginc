#ifndef CHARGED_GRID
#define CHARGED_GRID

float4 _GbMid, _GbAx, _GeC, _GeN;
float _GridFloor;
float _GridOn;
float _GridHandT;
float _BaseMode;
float _Outer;
Texture2D<float4> _GridTex;
SamplerState sampler_linear_clamp;

#define G_Z 2.6
#define G_R 1.0
#define G_LMAX 4.5
#define G_LAT 1.22173
#define G_RE 0.42

float GMod(float x, float y) { return x - y * floor(x / y); }

void GFrame(float3 a, float3 u, float3 r, out float3 e1, out float3 e2)
{
    float3 k = cross(u, a); float c = dot(u, a);
    e1 = normalize(r * c + cross(k, r) + k * (dot(k, r) / max(1.0 + c, 1e-4))); e2 = cross(a, e1);
}

bool GridCoord(float3 p, out float3 u, out float sys)
{
    float3 e1, e2, q = p - _GbMid.xyz;
    float z = dot(q, _GbAx.xyz); float3 rv = q - z * _GbAx.xyz; float r2 = dot(rv, rv);
    u = float3(0.0, 0.0, 0.0); sys = 0.0;
    bool inside = false;
    if (abs(z) < G_Z && r2 < G_R * G_R)
    {
        GFrame(_GbAx.xyz, float3(1.0, 0.0, 0.0), float3(0.0, 1.0, 0.0), e1, e2);
        u = float3(z / (2.0 * G_Z) + 0.5, r2 / (G_R * G_R), atan2(dot(rv, e2), dot(rv, e1)) / 6.2831853 + 0.5);
        inside = true;
    }
    else
    {
        float3 d = (p - _GeC.xyz) / G_RE; float r = length(d);
        if (r >= 1.0)
        {
            float sl = dot(d, _GeN.xyz) / r, L = r / max(1.0 - sl * sl, 1e-6), lat = asin(clamp(sl, -1.0, 1.0));
            if (L < G_LMAX && abs(lat) < G_LAT)
            {
                GFrame(_GeN.xyz, float3(0.0, 1.0, 0.0), float3(1.0, 0.0, 0.0), e1, e2);
                u = float3(atan2(dot(d, e2), dot(d, e1)) / 6.2831853 + 0.5, (L - 1.0) / (G_LMAX - 1.0), lat / (2.0 * G_LAT) + 0.5); sys = 1.0;
                inside = true;
            }
        }
    }
    return inside;
}

float2 GridTexel(float2 uv, float slice, float sys) { return float2(uv.x * 64.0 + 64.0 * GMod(slice, 8.0), uv.y * 16.0 + 16.0 * floor(slice / 8.0) + 64.0 * sys); }

float4 GridSlice(float x, float y, float slice, float sys)
{
    float xf = x - 0.5, x0 = floor(xf), fx = xf - x0, yc = clamp(y, 0.5, 16.0 - 0.5);
    float xa = sys > 0.5 ? GMod(x0, 64.0) : clamp(x0, 0.0, 63.0), xb = sys > 0.5 ? GMod(x0 + 1.0, 64.0) : clamp(x0 + 1.0, 0.0, 63.0);
    float2 ta = GridTexel(float2((xa + 0.5) / 64.0, yc / 16.0), slice, sys), tb = GridTexel(float2((xb + 0.5) / 64.0, yc / 16.0), slice, sys);
    return lerp(_GridTex.SampleLevel(sampler_linear_clamp, ta / float2(512.0, 128.0), 0), _GridTex.SampleLevel(sampler_linear_clamp, tb / float2(512.0, 128.0), 0), fx);
}

float4 GridAt(float3 u, float sys)
{
    float sf = u.z * 32.0 - 0.5, s0 = floor(sf), f = sf - s0, s1 = s0 + 1.0;
    if (sys < 0.5) { s0 = GMod(s0, 32.0); s1 = GMod(s1, 32.0); }
    else { s0 = clamp(s0, 0.0, 31.0); s1 = clamp(s1, 0.0, 31.0); f = saturate(f); }
    return lerp(GridSlice(u.x * 64.0, u.y * 16.0, s0, sys), GridSlice(u.x * 64.0, u.y * 16.0, s1, sys), f);
}

float GridEdge(float3 u, float sys)
{
    float e = sys < 0.5 ? smoothstep(0.0, 2.0 / 64.0, min(u.x, 1.0 - u.x)) * smoothstep(0.0, 2.0 / 16.0, 1.0 - u.y)
                        : smoothstep(0.0, 2.0 / 16.0, 1.0 - u.y) * smoothstep(0.0, 2.0 / 32.0, min(u.z, 1.0 - u.z));
    return _Outer > 0.5 ? 1.0 : e;
}

float CellVol(float3 u, float sys)
{
    float L = 1.0 + u.y * (G_LMAX - 1.0), cl = cos((u.z - 0.5) * 2.0 * G_LAT);
    return sys < 0.5 ? 3.14159265 * G_R * G_R / 512.0 * (2.0 * G_Z / 64.0)
                     : G_RE * G_RE * G_RE * L * L * pow(max(cl, 0.0), 7.0) * ((G_LMAX - 1.0) / 16.0) * (2.0 * G_LAT / 32.0) * (6.2831853 / 64.0);
}

float GridHand(float n) { return _GridHandT > 0.0 ? smoothstep(0.5 * _GridHandT, _GridHandT, n) : 1.0; }

#define GO_C float3(0.71, 1.1, 0.0)
#define GO_H float3(9.4, 6.9, 6.9)
#define GO_N float3(64.0, 32.0, 32.0)
float2 OuterTile(float2 xy, float slice) { return xy + float2(64.0 * GMod(slice, 8.0), 32.0 * floor(slice / 8.0)); }
float OuterAt(float3 c)
{
    float sf = c.z - 0.5, s0 = clamp(floor(sf), 0.0, 31.0), s1 = min(s0 + 1.0, 31.0); float2 xy = clamp(c.xy, 0.5, GO_N.xy - 0.5);
    return lerp(_GridTex.SampleLevel(sampler_linear_clamp, OuterTile(xy, s0) / float2(512.0, 128.0), 0).b, _GridTex.SampleLevel(sampler_linear_clamp, OuterTile(xy, s1) / float2(512.0, 128.0), 0).b, saturate(sf - s0));
}

float4 GridEmit(float3 u, float sys)
{
    float4 g = GridAt(u, sys);
    if (_BaseMode > 0.5) g.b = 0.0;
    return g.a < 1e-4 ? float4(0.0, 0.0, 0.0, 0.0) : g * (GridEdge(u, sys) * (_BaseMode > 0.5 ? 1.0 : GridHand(g.a) * (1.0 - _GridFloor)) / max(CellVol(u, sys), 1e-12));
}

void CartFrame(float sys, out float3 cen, out float3 e1, out float3 e2, out float3 ax, out float3 ext)
{
    if (sys < 0.5) { cen = _GbMid.xyz; ax = _GbAx.xyz; GFrame(_GbAx.xyz, float3(1.0, 0.0, 0.0), float3(0.0, 1.0, 0.0), e1, e2); ext = float3(G_R, G_R, G_Z); }
    else { cen = _GeC.xyz; ax = _GeN.xyz; GFrame(_GeN.xyz, float3(0.0, 1.0, 0.0), float3(1.0, 0.0, 0.0), e1, e2); ext = float3(G_LMAX * G_RE, G_LMAX * G_RE, G_LMAX * G_RE); }
}

float GridKeep(float3 p)
{
    float h = 0.0; float3 u; float sys;
    [branch] if (_GridOn > 0.5 && GridCoord(p, u, sys))
    {
        h = GridEdge(u, sys);
        [branch] if (_GridHandT > 0.0) h *= GridHand(GridAt(u, sys).a);
    }
    return 1.0 - h * (1.0 - _GridFloor);
}

float GridNearRamp(float x, float a, float b) { return x <= a ? x : (x >= b ? 0.5 * (a + b) : a + (b * (x - a) - 0.5 * (x * x - a * a)) / (b - a)); }
float GridThinKeep(uint id, float lam)
{
    float k = 1.0;
    if (lam < 1.0)
    {
        lam = max(lam, 0.1);
        float a = lam - 0.05, b = lam + 0.05, xr = float(CHPcg(id ^ 3266489917u) >> 8u) * (1.0 / 16777216.0);
        k = saturate((b - xr) / (b - a)) / (GridNearRamp(1.0, a, b) - GridNearRamp(0.0, a, b));
    }
    return k;
}

#endif
