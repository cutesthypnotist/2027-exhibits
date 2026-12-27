#ifndef CHARGED_TONE_INCLUDED
#define CHARGED_TONE_INCLUDED
#if defined(UNITY_STEREO_INSTANCING_ENABLED) || defined(UNITY_STEREO_MULTIVIEW_ENABLED)
Texture2DArray _ChargedBG, _ChargedP;
#else
Texture2D _ChargedBG, _ChargedP;
#endif
#if defined(UNITY_STEREO_INSTANCING_ENABLED) || defined(UNITY_STEREO_MULTIVIEW_ENABLED)
#define TEXEL(t, xy) t.Load(int4(int2(xy), unity_StereoEyeIndex, 0))
#else
#define TEXEL(t, xy) t.Load(int3(int2(xy), 0))
#endif
float _ToneK, _ToneMode, _ToneW;
float3 Enc(float3 x) { return float3(LinearToGammaSpaceExact(x.r), LinearToGammaSpaceExact(x.g), LinearToGammaSpaceExact(x.b)); }
float3 Dec(float3 x) { return float3(GammaToLinearSpaceExact(x.r), GammaToLinearSpaceExact(x.g), GammaToLinearSpaceExact(x.b)); }
float3 ToneLight(float4 pa)
{
    float3 P = pa.rgb; float m = max(P.r, max(P.g, P.b));
    float3 T = m > 1e-5 ? P / max(m, 1e-5) * (1.0 - exp(-_ToneK * m)) : float3(0.0, 0.0, 0.0);
    if (_ToneMode > 3.5)
    {
        float3 x = P * _ToneK; float a = max(x.r, max(x.g, x.b));
        T = saturate(x / max(a, 1e-6) * pow(max(log(1.0 + a) / log(1.0 + _ToneW), 0.0), 1.0 / 2.2));
    }
    else if (_ToneMode > 2.5)
    {
        float b1 = max(pa.a * _ToneK, 1e-5); T = P * (_ToneK * log(1.0 + b1) / (b1 * log(1.0 + _ToneW)));
        float L = min(dot(T, float3(0.2126, 0.7152, 0.0722)), 1.0), mt = max(T.r, max(T.g, T.b));
        if (mt > 1.0) T = lerp(float3(L, L, L), T, (1.0 - L) / max(mt - L, 1e-5));
    }
    else if (_ToneMode > 1.5)
    {
        float d = max(pa.a, m);
        T = pow(saturate(P / max(d, 1e-6) * min(log(1.0 + _ToneK * d) / log(1.0 + _ToneK * _ToneW), 1.0)), 1.0 / 2.2);
    }
    else if (_ToneMode < 0.5) T = P;
    return T;
}
float3 ToneOver(float3 b, float3 T) { return Dec(max(_ToneMode < 0.5 ? max(b, min(b + T, 1.0)) : T + b * (1.0 - T), 0.0)); }
float3 ToneLine(float2 xy, float3 l)
{
    float3 b = Enc(max(TEXEL(_ChargedBG, xy).rgb, 0.0)), T = ToneLight(max(TEXEL(_ChargedP, xy), 0.0) * 16.0);
    float3 c = ToneOver(b, T);
    return saturate((ToneOver(max(b, min(b + l, 1.0)), T) - c) / max(1.0 - c, 1e-4));
}
#endif
