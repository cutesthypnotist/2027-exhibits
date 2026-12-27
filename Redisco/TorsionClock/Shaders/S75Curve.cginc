#ifndef S75_CURVE_INCLUDED
#define S75_CURVE_INCLUDED

Texture2D<float4> _Table;
float _Flip;
static uint gSec;
static float gFrac;

void ClockSetTime()
{
    uint sec; float fraction; ClockLocalTime(sec, fraction);
    gSec = ClockMod(sec, 43200u); gFrac = fraction / 43200.0;
}

float3 at(float u)
{
    float w = glmod(u, 2.0), side = 1.0;
    if (w >= 1.0) { w -= 1.0; side = _Flip; }
    float f = w * 4096.0, i = floor(f);
    int a = min((int)i, 4095), b = a + 1;
    float3 pa = _Table.Load(int3(a, 0, 0)).xyz, pb = b >= 4096 ? _Flip * _Table.Load(int3(0, 0, 0)).xyz : _Table.Load(int3(b, 0, 0)).xyz;
    return normalize(lerp(pa, pb, f - i)) * side;
}

float param(float k) { return (float)ClockMod((uint)k * gSec, 86400u) / 43200.0 + k * gFrac; }

#endif
