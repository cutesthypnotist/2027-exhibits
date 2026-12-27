#ifndef CHARGED_PLATE
#define CHARGED_PLATE
float2 CHPlateUV(float3 d, float3 n)
{
    float3 g1 = CHContFrame(n, float3(0.0, 1.0, 0.0), float3(1.0, 0.0, 0.0)), g2 = cross(n, g1);
    d = normalize(d);
    return float2(atan2(dot(d, g2), dot(d, g1)) / 6.2831853 + 0.5, asin(clamp(dot(d, n), -1.0, 1.0)) / 3.14159265 + 0.5);
}
Texture2D<float4> _PlateNorm; SamplerState sampler_PlateNorm;
float3 CHPlateNorm(float zp) { return _PlateNorm.SampleLevel(sampler_PlateNorm, float2(sqrt(max((zp - 80.0) / 170.0, 0.0)) * (255.0 / 256.0) + 0.5 / 256.0, 0.5), 0).rgb; }
float3 CHPlateCol(float3 e) { return e.r * float3(2.223, 0.0, 0.0) + e.g * float3(0.02465, 0.12416, 0.0) + e.b * float3(0.03166, 0.0, 0.02685); }
#define CH_A630 5.63e-3
#define CH_AS 1.335
#endif
