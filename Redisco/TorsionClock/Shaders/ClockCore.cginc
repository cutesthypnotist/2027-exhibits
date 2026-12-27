#ifndef CLOCK_CORE_INCLUDED
#define CLOCK_CORE_INCLUDED

#include "UnityCG.cginc"
#include "Packages/com.vrchat.base/ShaderLibrary/VRCTime.cginc"

#define CLOCK_TAU 6.28318530718
#define CLOCK_PAGE float3(1.0, 1.0, -1.0)

float _DebugTimeOn;
float4 _DebugTime;
float _VRChatMirrorMode;

float  glmod(float x, float y)   { return x - y * floor(x / y); }
float2 glmod(float2 x, float2 y) { return x - y * floor(x / y); }
float3 glmod(float3 x, float3 y) { return x - y * floor(x / y); }

uint ClockDiv(uint x, uint m)
{
    uint q = (uint)((float)x * (1.0 / (float)m));
    int r = (int)(x - q * m);
    return r < 0 ? q - 1u : (r >= (int)m ? q + 1u : q);
}
uint ClockMod(uint x, uint m) { return x - ClockDiv(x, m) * m; }

void ClockLocalTime(out uint daySec, out float fraction)
{
    uint h, m, s, ms;
    if (_DebugTimeOn > 0.5)
    {
        float4 d = max(_DebugTime, 0.0);
        h = (uint)d.x; m = (uint)d.y; s = (uint)d.z; ms = (uint)d.w;
    }
    else VRC_GetLocalTime(h, m, s, ms);
    daySec = ClockMod(h, 24u) * 3600u + ClockMod(m, 60u) * 60u + ClockMod(s, 60u);
    fraction = min(ms, 999u) / 1000.0;
}

float ClockMinutes12()
{
    uint sec; float fraction; ClockLocalTime(sec, fraction);
    return (ClockMod(sec, 43200u) + fraction) / 60.0;
}

float3 ClockObjectCamera()
{
    return mul(unity_WorldToObject, float4(_WorldSpaceCameraPos, 1.0)).xyz;
}

float3 ClockHead()
{
#if defined(USING_STEREO_MATRICES)
    return (unity_StereoWorldSpaceCameraPos[0] + unity_StereoWorldSpaceCameraPos[1]) * 0.5;
#else
    return _WorldSpaceCameraPos;
#endif
}
float3 ClockObjectHead() { return mul(unity_WorldToObject, float4(ClockHead(), 1.0)).xyz; }

void ClockUpright(float3 anchorObj, out float3 right, out float3 up)
{
    float3 head = ClockHead();
#if defined(USING_STEREO_MATRICES)
    float4x4 V = unity_StereoMatrixV[0];
#else
    float4x4 V = UNITY_MATRIX_V;
#endif
    bool ortho = UNITY_MATRIX_P._43 == 0.0;
    float3 look = -normalize(V[2].xyz), top = normalize(V[1].xyz);
    float3 centre = mul(unity_ObjectToWorld, float4(0.0, 0.0, 0.0, 1.0)).xyz, anchor = mul(unity_ObjectToWorld, float4(anchorObj, 1.0)).xyz;
    float3 toClock = ortho ? look : normalize(centre - head), z = ortho ? look : normalize(anchor - head);
    float among = ortho ? 0.0 : 1.0 - smoothstep(1.0, 1.3, length(centre - head) / max(length(anchor - centre), 1e-6));
    float2 toward = lerp(toClock.xz, z.xz, among);
    float2 yaw = look.xz - look.y * top.xz; yaw /= max(length(yaw), 1e-4);
    float2 flat = lerp(yaw, toward, smoothstep(0.0, 0.26, length(toward)));
    float3 across = float3(flat.y, 0.0, -flat.x) / max(length(flat), 1e-4);
    across = normalize(across - z * dot(across, z));
    float3 upright = cross(z, across);
    if (dot(cross(V[0].xyz, V[1].xyz), V[2].xyz) > 0.0) across = -across;
    right = normalize(mul((float3x3)unity_WorldToObject, across)); up = normalize(mul((float3x3)unity_WorldToObject, upright));
}

float ClockPixelAngle()
{
    return 2.0 / (abs(UNITY_MATRIX_P._m11) * _ScreenParams.y);
}

float ClockDepth(float3 pObj)
{
    float4 clip = UnityObjectToClipPos(float4(pObj, 1.0));
    return clip.z / clip.w;
}

UNITY_DECLARE_DEPTH_TEXTURE(_CameraDepthTexture);
float4 _CameraDepthTexture_TexelSize;
float ClockSceneT(float4 screenPos, float3 rdObj)
{
    if (_VRChatMirrorMode > 0.5 || _CameraDepthTexture_TexelSize.z < 16.0 || any(abs(_CameraDepthTexture_TexelSize.zw - _ScreenParams.xy) > 0.5)) return 1e9;
    float raw = SAMPLE_DEPTH_TEXTURE_PROJ(_CameraDepthTexture, UNITY_PROJ_COORD(screenPos));
#if UNITY_REVERSED_Z
    if (raw <= 0.0) return 1e9;
#else
    if (raw >= 1.0) return 1e9;
#endif
    float3 rdW = mul((float3x3)unity_ObjectToWorld, rdObj);
    float worldPerObject = length(rdW);
    rdW /= worldPerObject;
    float3 forward = -UNITY_MATRIX_V[2].xyz;
    return LinearEyeDepth(raw) / max(dot(rdW, forward), 1e-4) / worldPerObject;
}

float3 ClockFromDisplay(float3 c)
{
#ifdef UNITY_COLORSPACE_GAMMA
    return c;
#else
    return GammaToLinearSpace(saturate(c));
#endif
}

float ClockDither(float2 pixel)
{
    return frac(52.9829189 * frac(dot(pixel, float2(0.06711056, 0.00583715))));
}

#endif
