#ifndef CHARGED_TRACER
#define CHARGED_TRACER

#define TR_MAX 128u
#define TR_KEYS 121u

float _TrCount;
uint TracerId(uint j) { return min((uint)((float(j) + 0.5) / max(_TrCount, 1.0) * 42000.0), 41999u); }

float PackOct(float3 b)
{
    float2 o = b.xy / (abs(b.x) + abs(b.y) + abs(b.z));
    if (b.z < 0.0) o = (1.0 - abs(o.yx)) * float2(o.x >= 0.0 ? 1.0 : -1.0, o.y >= 0.0 ? 1.0 : -1.0);
    o = floor((o * 0.5 + 0.5) * 4095.0 + 0.5);
    return o.x + 4096.0 * o.y;
}
float3 UnpackOct(float f)
{
    float y = floor(f / 4096.0);
    float2 o = float2(f - 4096.0 * y, y) / 4095.0 * 2.0 - 1.0;
    float3 b = float3(o, 1.0 - abs(o.x) - abs(o.y));
    if (b.z < 0.0) b.xy = (1.0 - abs(b.yx)) * float2(b.x >= 0.0 ? 1.0 : -1.0, b.y >= 0.0 ? 1.0 : -1.0);
    return normalize(b);
}

#endif
