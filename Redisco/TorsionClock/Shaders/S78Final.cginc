#ifndef S78_FINAL_INCLUDED
#define S78_FINAL_INCLUDED

#include "ClockCore.cginc"
#include "S75Curve.cginc"

float4 _ClockOffset;

static const float3 FAN_LOG_A = float3(0.0, 0.377688, 1.0), FAN_LOG_B = float3(0.105354, 0.166981, 0.272335);
static const float3 HOUR = float3(1.0, 0.72, 0.28), MINUTE = float3(0.078, 0.562, 1.0), SECOND = float3(0.95, 0.42, 0.38);
static const float3 TWO = float3(0.2784, 0.8392, 0.8118), THREE = float3(0.4196, 0.9216, 0.6), SIX = float3(0.9333, 0.5529, 0.7412);

void S78SetTime()
{
    uint sec; float fraction; ClockLocalTime(sec, fraction);
    fraction += _ClockOffset.y; uint carry = fraction >= 1.0 ? 1u : 0u;
    gSec = ClockMod(sec + (uint)round(max(_ClockOffset.x, 0.0)) + carry, 43200u); gFrac = (fraction - carry) / 43200.0;
}
float S78SecondFade() { return saturate(3.0 - abs(_ClockOffset.z)); }

float4 S78Lay(float3 c, float a)
{
    a = saturate(a);
    return float4(ClockFromDisplay(c / max(a, 1e-4)) * a, a);
}

static const float3 FRAME = float3(0.72, 0.42, 1.0);
float S78Cubic(float3 g) { float3 h = g / FRAME; return h.y * h.y * h.z - h.x * h.x * h.x + h.x * h.z * h.z - h.z * h.z * h.z; }
float4 S78Binary(float3 e1, float3 e2)
{
    float a = S78Cubic(e1), d = S78Cubic(e2), p = S78Cubic(e1 + e2), m = S78Cubic(e1 - e2);
    return float4(a, (p - m) * 0.5 - d, (p + m) * 0.5 - a, d);
}
float S78Discriminant(float4 c) { return 18.0 * c.x * c.y * c.z * c.w - 4.0 * c.y * c.y * c.y * c.w + c.y * c.y * c.z * c.z - 4.0 * c.x * c.z * c.z * c.z - 27.0 * c.x * c.x * c.w * c.w; }
float S78RodDiscriminant(float3 n)
{
    float3 e1 = normalize(cross(n, abs(n.y) < 0.9 ? float3(0, 1, 0) : float3(1, 0, 0)));
    return S78Discriminant(S78Binary(e1, cross(n, e1)));
}

static const float ROUND = 1.45;
bool S78Inside(float3 cam) { return length(cam) < ROUND + 2.5 * _ProjectionParams.y / length(unity_ObjectToWorld._m00_m10_m20); }
float4 S78BodyPos(float4 vertex)
{
    float4 p = UnityObjectToClipPos(vertex);
    if (S78Inside(ClockObjectCamera())) p.z = UNITY_NEAR_CLIP_VALUE * p.w * (UNITY_NEAR_CLIP_VALUE > 0.5 ? 0.99999 : 0.9999);
    return p;
}
float2 S78Globe(float b, float globe) { float r = sqrt(max(globe, 0.0)); return float2(-b - r, -b + r); }
float S78Far(float enter) { return smoothstep(0.0, 0.2, -enter); }

bool S78WrongSide(bool front, float3 cam) { return front == S78Inside(cam); }

#endif
