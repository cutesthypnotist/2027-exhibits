#ifndef CHARGED_AURORA
#define CHARGED_AURORA

#define AUR_H 0.35
float _Aurora, _AurGain;
float _RedWide, _AurAfter, _AurAfterK;
Texture2D<float4> _SheetDen; SamplerState sampler_SheetDen;

float AurPeak(float E) { float x = log(E) / log(10.0); return x >= 0.0 ? ((-14.87 * x + 59.559) * x - 97.178) * x + 156.183 : 156.183 - 118.8 * x; }
float AurDep(float z, float zp) { float sg = max((z < zp ? 0.2 : 0.5) * (zp - 80.0), 2.0); return exp(-0.5 * (z - zp) * (z - zp) / (sg * sg)); }
float AurY630(float z)
{
    return z < 150.0 ? 0.008 * exp((z - 150.0) / 20.0) : (z < 200.0 ? lerp(0.008, 0.06, (z - 150.0) / 50.0) : (z < 250.0 ? lerp(0.06, 0.22, (z - 200.0) / 50.0)
         : (z < 300.0 ? lerp(0.22, 0.47, (z - 250.0) / 50.0) : lerp(0.47, 0.71, saturate((z - 300.0) / 100.0)))));
}
float3 AurLines(float z)
{
    return 0.0155 * float3(0.254, 0.0, 1.732) + 0.093 * smoothstep(80.0, 105.0, z) * float3(0.265, 1.335, 0.0) + 1.5 * AurY630(z) * float3(1.482, 0.0, 0.0) + 0.06 * float3(0.462, 0.0, 0.0);
}
float3 AurRed(float z) { return 1.5 * AurY630(z) * float3(1.482, 0.0, 0.0); }
float AurPeakP(float E)
{
    float x = log(E) / log(10.0);
    return x < 1.0 ? 132.0 - 12.0 * x : (x < 1.4771 ? lerp(120.0, 115.0, (x - 1.0) / 0.4771) : lerp(115.0, 109.0, saturate((x - 1.4771) / 0.5229)));
}
void AurLines3(float z, bool ion, out float3 pr, out float3 gr, out float3 rd)
{
    pr = 0.0155 * float3(0.254, 0.0, 1.732) + 0.06 * float3(0.462, 0.0, 0.0) + (ion ? 0.0028 * float3(0.0, 0.351, 0.664) + 0.0084 * float3(0.462, 0.0, 0.0) : float3(0.0, 0.0, 0.0));
    gr = (ion ? 0.0146 : 0.093) * smoothstep(80.0, 105.0, z) * float3(0.265, 1.335, 0.0);
    rd = AurRed(z);
}
float3 AurHue(float z) { float3 e = AurLines(z); return e / max(max(e.r, e.g), max(e.b, 1e-6)) * 0.62; }
float AurKeV(uint id)
{
    uint a = CHPcg(id ^ 3405691582u), b = CHPcg(a + 2654435769u);
    float u1 = max(float(a >> 8u) / 16777216.0, 1e-6), u2 = max(float(b >> 8u) / 16777216.0, 1e-6);
    return clamp(-2.0 * (log(u1) + log(u2)), 0.1, 100.0);
}
float AurHeight(float3 p) { return (length(p - _EC.xyz) / CH_RE - 1.0) / AUR_H; }
float3 AurEmit(float h, uint id) { float z = h * 400.0; return AurLines(z) * (AurDep(z, AurPeak(AurKeV(id))) * _AurGain); }
float AurSheetE(float3 p)
{
    float e = 1.0;
    [branch] if (_SheetOn > 0.5)
    {
        float3 e1, e2, d = p - _EC.xyz; CHBasis(_EN.xyz, e1, e2);
        float r = length(d), sl = dot(d, _EN.xyz) / max(r, 1e-6), L = r / (CH_RE * max(1.0 - sl * sl, 1e-4)); float2 Ls = CHPrecL();
        e = 0.25 + 1.75 * _SheetDen.SampleLevel(sampler_SheetDen, float2(frac(atan2(dot(d, e2), dot(d, e1)) / 6.2831853), saturate((L - Ls.x) / (Ls.y - Ls.x))), 0).r;
    }
    return e;
}
bool AurIon(uint id, float typ) { return _Aurora > 1.5 && CHSign(id, typ) > 0.0; }
float AurDepAt(float z, float E, bool ion) { return AurDep(z, ion ? AurPeakP(E) : AurPeak(E)); }
float3 AurEmit(float h, uint id, float3 p, bool ion)
{
    float z = h * 400.0; float3 a, b, c; AurLines3(z, ion, a, b, c);
    return (a + b + (_RedWide > 0.5 ? float3(0.0, 0.0, 0.0) : c)) * (AurDepAt(z, AurKeV(id) * AurSheetE(p), ion) * _AurGain);
}
float3 AurAfter(float h, uint id, float3 p, bool ion, float age)
{
    float z = h * 400.0, a = max(age, 0.0); float3 pr, gr, rd; AurLines3(z, ion, pr, gr, rd);
    float3 s = pr * exp(-a / max(0.001 * _AurAfterK, 1e-5)) + gr * exp(-a / max(0.75 * _AurAfterK, 1e-5)) + (_RedWide > 0.5 ? float3(0.0, 0.0, 0.0) : rd * exp(-a / max(37.0 * _AurAfterK, 1e-5)));
    return s * (AurDepAt(z, AurKeV(id) * AurSheetE(p), ion) * _AurGain);
}
float3 AurTrail(float3 c, float3 p, uint id, float typ, float age, float fade, float gain)
{
    float h = AurHeight(p); bool ion = AurIon(id, typ);
    return h >= 0.0 && h <= 1.0 ? (_AurAfter > 0.5 ? AurAfter(h, id, p, ion, age / 120.0) : AurEmit(h, id, p, ion) * fade) * gain : c * 0.15;
}
float3 AurFieldUp(float3 p)
{
    float3 rh = normalize(p - _EC.xyz), m = -_EN.xyz, b = normalize(3.0 * dot(m, rh) * rh - m);
    return dot(b, rh) < 0.0 ? -b : b;
}

#endif
