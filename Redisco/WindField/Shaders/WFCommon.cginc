#ifndef WF_COMMON_INCLUDED
#define WF_COMMON_INCLUDED

static const float WF_PI = 3.14159265;
static const float WF_NC = 32.0;
static const float WF_HC = 1.5;
static const float WF_GAM = 0.5, WF_WUP = 0.488, WF_QIN = 0.00907, WF_DEL = 0.0854, WF_RB = 0.171, WF_DL2 = 0.061, WF_GRAV = 12.0, WF_GROUND = 0.004;

float _Dt, _SimTime, _Strength, _Gust, _TauScale, _WalkAmp, _Swirl, _RcScale, _FrameI, _Sabotage;
float _RowD, _RowB, _ParticleN;
float4 _Kv[12], _Sg[12], _Mp[12];
sampler2D _CoreTex;

uint wf_pcg(uint v) { uint s = v * 747796405u + 2891336453u; uint w = ((s >> ((s >> 28u) + 4u)) ^ s) * 277803737u; return (w >> 22u) ^ w; }
float wf_rnd(int2 t, uint frame, uint salt) { return float(wf_pcg(uint(t.x) + wf_pcg(uint(t.y) + wf_pcg(frame + wf_pcg(salt)))) >> 8u) * (1.0 / 16777216.0); }
int wf_kindOfRow(float row) { return row < _RowD ? 0 : (row < _RowB ? 1 : 2); }
float wf_lifeOf(int2 t, int kind)
{
    float h = wf_rnd(t, 0u, 1u);
    return kind == 0 ? 5.0 + 6.0 * h : (kind == 1 ? 9.0 + 10.0 * h : 12.0 + 8.0 * h);
}

float2 wf_nodeXZ(int i)
{
    i = clamp(i, 0, 31);
    return tex2Dlod(_CoreTex, float4((float(i) + 0.5) / 32.0, 0.5, 0, 0)).xy;
}
void wf_coreAt(float y, out float2 c, out float2 dc)
{
    float u = clamp(y / WF_HC, 0.0, 1.0) * (WF_NC - 1.0);
    int i1 = (int)floor(u); float f = u - float(i1);
    float2 p0 = wf_nodeXZ(i1 - 1), p1 = wf_nodeXZ(i1), p2 = wf_nodeXZ(i1 + 1), p3 = wf_nodeXZ(i1 + 2);
    float f2 = f * f, f3 = f2 * f;
    c = 0.5 * ((2.0 * p1) + (-p0 + p2) * f + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * f2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * f3);
    float2 dcdf = 0.5 * ((-p0 + p2) + 2.0 * (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * f + 3.0 * (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * f2);
    dc = dcdf / (WF_HC / (WF_NC - 1.0));
}

float wf_rcOf(float s) { return _RcScale * (0.05 + 0.15 * pow(clamp(s / WF_HC, 0.0, 1.2), 1.6)); }
float wf_fz(float s) { s = max(s, 0.0); return (1.0 - exp(-s / WF_DEL)) * pow(clamp((WF_HC + 0.05 - s) / 0.195, 0.0, 1.0), 1.5); }
float wf_gz(float s) { s = max(s, 0.0); return (1.0 - exp(-s / WF_DL2)) * pow(clamp((WF_HC + 0.05 - s) / 0.366, 0.0, 1.0), 1.5); }
float wf_psi(float r, float s)
{
    float a = wf_rcOf(s);
    return WF_WUP * a * a * (1.0 - exp(-r * r / (a * a))) * wf_fz(s) + WF_QIN * (1.0 - exp(-r * r / (WF_RB * WF_RB))) * wf_gz(s);
}
float3 wf_turb(float3 p, float t)
{
    float3 u = float3(0, 0, 0);
    [unroll] for (int i = 0; i < 12; i++) u += 2.0 * _Mp[i].x * cos(dot(_Kv[i].xyz, p) + _Mp[i].y + _Mp[i].z * t) * _Sg[i].xyz;
    return u;
}
float3 wf_wind(float3 p, float t)
{
    float y = clamp(p.y, 0.0, WF_HC);
    float2 c, dc; wf_coreAt(y, c, dc);
    float3 T = normalize(float3(dc.x, 1.0, dc.y));
    float3 d = float3(p.x - c.x, 0.0, p.z - c.y);
    float3 rv = d - dot(d, T) * T;
    float r = max(length(rv), 1e-3);
    float3 er = rv / r, et = cross(T, er);
    float a = wf_rcOf(y);
    float e1 = exp(-r * r / (a * a));
    float vth = _Swirl * WF_GAM / (2.0 * WF_PI * r) * (1.0 - e1);
    float vs = 2.0 * WF_WUP * e1 * wf_fz(y) + 2.0 * WF_QIN / (WF_RB * WF_RB) * exp(-r * r / (WF_RB * WF_RB)) * wf_gz(y);
    if ((int)_Sabotage == 1) vs = 0.0;
    float h = 0.01;
    float vr = -(wf_psi(r, y + h) - wf_psi(r, y - h)) / (2.0 * h) / r;
    return _Strength * (vth * et + vr * er + vs * T) + _Gust * wf_turb(p, t);
}

bool wf_isDead(float3 p, float age, float life, int kind)
{
    if ((int)_Sabotage == 2) return false;
    if (age > life || p.y > WF_HC + 0.05 || dot(p.xz, p.xz) > 1.21) return true;
    if (kind == 0)
    {
        float2 c, dc; wf_coreAt(clamp(p.y, 0.0, WF_HC), c, dc);
        float lostR = (p.y < 0.05 && (int)_Sabotage != 6) ? 0.65 : 1.0;
        if (distance(p.xz, c) > lostR) return true;
    }
    return false;
}
float3 wf_spawnPos0(int2 t, int kind)
{
    uint f = (uint)_FrameI;
    float2 r1 = float2(wf_rnd(t, f, 10u), wf_rnd(t, f, 11u)), r2 = float2(wf_rnd(t, f, 12u), wf_rnd(t, f, 13u));
    float2 c0, dc; wf_coreAt(0.0, c0, dc);
    float ang = 6.2831853 * r2.x;
    float3 res = float3(0.0, 0.0, 0.0);
    if (kind == 0)
    {
        if (r1.x < 0.35)
        {
            float rad = sqrt(lerp(0.0025, 0.36, r1.y));
            res = float3(c0.x + rad * cos(ang), WF_GROUND + 0.03 * r2.y, c0.y + rad * sin(ang));
        }
        else
        {
            float y = r1.y * r1.y * 0.92 * WF_HC; float2 c, d2; wf_coreAt(y, c, d2);
            float rad = wf_rcOf(y) * sqrt(r2.y) * 1.3;
            res = float3(c.x + rad * cos(ang), y, c.y + rad * sin(ang));
        }
    }
    else if (kind == 1)
    {
        float rad = sqrt(lerp(0.0009, 0.24, r1.y));
        res = float3(c0.x + rad * cos(ang), WF_GROUND, c0.y + rad * sin(ang));
    }
    else
    {
        float y = lerp(0.75, 1.35, r1.y); float2 c, d2; wf_coreAt(y, c, d2);
        float rad = wf_rcOf(y) * (0.4 + 1.3 * sqrt(r2.y));
        res = float3(c.x + rad * cos(ang), y, c.y + rad * sin(ang));
    }
    return res;
}
float3 wf_spawnPos(int2 t, int kind)
{
    float3 p = wf_spawnPos0(t, kind);
    p.xz *= min(1.0, 0.96 / max(length(p.xz), 1e-3));
    p.y = max(p.y, WF_GROUND);
    return p;
}
float3 wf_debrisVel(float3 p, float3 v, float tau0, int2 t, bool dead)
{
    float3 res = float3(0.0, 0.0, 0.0);
    if (!dead)
    {
        float tau = max(tau0 * _TauScale, 0.004);
        float3 U = wf_wind(p, _SimTime);
        if (p.y <= WF_GROUND + 0.002 && v.y <= 0.0)
        {
            float thr = lerp(0.2, 0.7, wf_rnd(t, 0u, 2u)) * sqrt(_TauScale);
            if ((int)_Sabotage == 4) thr = 0.0;
            if (length(U.xz) > thr) res = float3(0.6 * U.x, 0.4 + 0.8 * wf_rnd(t, (uint)_FrameI, 3u), 0.6 * U.z);
        }
        else
        {
            float3 vT = U + float3(0.0, -WF_GRAV * tau, 0.0);
            res = (int)_Sabotage == 5 ? vT : vT + (v - vT) * exp(-_Dt / tau);
        }
    }
    return res;
}

#endif
