#ifndef CHARGED_NEAR
#define CHARGED_NEAR
#ifndef CH_NEAR_D
#define CH_NEAR_D _NearD
#endif
float3 _VRChatScreenCameraPos;
float _NearD, _NearLod;
float3 CHEyeObj()
{
    float3 e = dot(_VRChatScreenCameraPos, _VRChatScreenCameraPos) > 0.0 ? _VRChatScreenCameraPos : _WorldSpaceCameraPos;
    return mul(unity_WorldToObject, float4(e, 1.0)).xyz;
}
float CHNearRamp(float x, float a, float b) { return x <= a ? x : (x >= b ? 0.5 * (a + b) : a + (b * (x - a) - 0.5 * (x * x - a * a)) / (b - a)); }
float CHRankKeep(float xr, float lam)
{
    float a = lam - 0.05, b = lam + 0.05;
    return saturate((b - xr) / (b - a)) / (CHNearRamp(1.0, a, b) - CHNearRamp(0.0, a, b));
}
float CHShareKeep(float xr, float lam)
{
    lam = min(lam, 1.25); float a = 0.8 * lam, b = 1.2 * lam;
    return saturate((b - xr) / (b - a)) / (CHNearRamp(1.0, a, b) - CHNearRamp(0.0, a, b));
}
float CHNearKeep(uint id, float3 p, float3 eye, float k)
{
    float lam = saturate(length(p - eye) / CH_NEAR_D), keep = 1.0;
    if (_NearLod > 0.5 && !CHIsPool(float(id)) && lam < 1.0)
        keep = CHRankKeep(float(CHPcg(id ^ 2246822519u) >> 8u) * (1.0 / 16777216.0), max(k > 1.5 ? lam * lam : lam, 0.1));
    return keep;
}
#endif
