Shader "Redisco/Charged/Sheet"
{
    Properties
    {
        _MainTex ("Source Texture", 2D) = "black" {}
        _W ("Charge Density", 2D) = "black" {}
        _P ("Stream Function", 2D) = "black" {}
        _Init ("Reset", Float) = 0
        _DtS ("Time Step (s)", Float) = 0.00833
        _TabSeed ("Table Seed", Float) = 1
        _SimT ("Time (s)", Float) = 0
    }
    CGINCLUDE
    #include "UnityCG.cginc"
    #include "ChargedCommon.cginc"
    Texture2D<float4> _MainTex, _W, _P; SamplerState sampler_MainTex;
    float _Init, _DtS, _TabSeed;
    #define SHW 2048
    #define SHH 64
    float WAt(int2 c) { return _W.Load(int3((c.x + SHW) & (SHW - 1), clamp(c.y, 0, SHH - 1), 0)).r; }
    float Band(int2 c)
    {
        float s = 0.0;
        [loop] for (uint j = 0u; j < 32u; j++)
        {
            uint h = j * 747796405u + 2891336453u; h = ((h >> ((h >> 28u) + 4u)) ^ h) * 277803737u; h = (h >> 22u) ^ h;
            s += cos(6.2831853 * (float(((8u + 4u * j) * (uint)c.x) & (SHW - 1u)) / 2048.0 + float(h >> 8u) / 16777216.0));
        }
        float y = (float(c.y) + 0.5 - 0.5 * 64.0 - 0.06 * s) / 3.0;
        return exp(-y * y);
    }
    ENDCG
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Pass
        {
            CGPROGRAM
            #pragma target 5.0
            #pragma vertex vert_img
            #pragma fragment frag
            float4 frag(v2f_img i) : SV_Target { return float4(Band(int2(i.pos.xy)), 0.0, 0.0, 1.0); }
            ENDCG
        }
        Pass
        {
            CGPROGRAM
            #pragma target 5.0
            #pragma vertex vert_img
            #pragma fragment frag
            float PAt(int2 c) { return c.y < 0 || c.y >= SHH || _Init > 0.5 ? 0.0 : _MainTex.Load(int3((c.x + SHW) & (SHW - 1), clamp(c.y, 0, SHH - 1), 0)).r; }
            float Relax(int2 c, float p, float around) { return p + 1.85 * (0.25 * (around + WAt(c)) - p); }
            float Red(int2 c) { return c.y < 0 || c.y >= SHH ? 0.0 : Relax(c, PAt(c), PAt(c + int2(1, 0)) + PAt(c - int2(1, 0)) + PAt(c + int2(0, 1)) + PAt(c - int2(0, 1))); }
            float4 frag(v2f_img i) : SV_Target
            {
                int2 c = int2(i.pos.xy); float o;
                [branch] if (((c.x + c.y) & 1) == 0) o = Red(c);
                else o = Relax(c, PAt(c), Red(c + int2(1, 0)) + Red(c - int2(1, 0)) + Red(c + int2(0, 1)) + Red(c - int2(0, 1)));
                return float4(o, 0.0, 0.0, 1.0);
            }
            ENDCG
        }
        Pass
        {
            CGPROGRAM
            #pragma target 5.0
            #pragma vertex vert_img
            #pragma fragment frag
            float PAt(int2 c) { return c.y < 0 || c.y >= SHH ? 0.0 : _P.Load(int3((c.x + SHW) & (SHW - 1), clamp(c.y, 0, SHH - 1), 0)).r; }
            float4 frag(v2f_img i) : SV_Target
            {
                int2 c = int2(i.pos.xy);
                float2 u = 4.0 * float2(0.5 * (PAt(c + int2(0, 1)) - PAt(c - int2(0, 1))), -0.5 * (PAt(c + int2(1, 0)) - PAt(c - int2(1, 0))));
                float2 d = -(u + float2(6.0, 0.0)) * _DtS;
                float yy = clamp(float(c.y) + d.y, 0.0, 63.0), fy = floor(yy), fx = floor(d.x), ax = d.x - fx, ay = yy - fy;
                int2 i0 = int2(c.x + int(fx), int(fy));
                float w = lerp(lerp(WAt(i0), WAt(i0 + int2(1, 0)), ax), lerp(WAt(i0 + int2(0, 1)), WAt(i0 + int2(1, 1)), ax), ay);
                return float4(lerp(w, Band(c), 1.0 - exp(-_DtS / 8.0)), 0.0, 0.0, 1.0);
            }
            ENDCG
        }
        Pass
        {
            CGPROGRAM
            #pragma target 5.0
            #pragma vertex vert_img
            #pragma fragment frag
            float4 R4(uint a) { uint b = CHPcg(a + 2654435769u), c = CHPcg(b + 2654435769u), d = CHPcg(c + 2654435769u); return float4(float(a >> 8u), float(b >> 8u), float(c >> 8u), float(d >> 8u)) * (1.0 / 16777216.0); }
            float2 Pick(float4 r, bool pulse)
            {
                float2 best = r.xy, res = r.xy; float bn = -1.0; bool got = false;
                [loop] for (int k = 0; k < 16; k++)
                {
                    if (!got)
                    {
                        float2 q = frac(r.xy + float2(0.6180340, 0.4142136) * float(k));
                        float nq = _MainTex.SampleLevel(sampler_MainTex, q, 0).r * (pulse ? CHPatchOn(q) : 1.0);
                        if (frac(r.w + 0.7548777 * float(k)) < nq) { res = q; got = true; }
                        if (nq > bn) { bn = nq; best = q; }
                    }
                }
                return got ? res : best;
            }
            float4 frag(v2f_img i) : SV_Target
            {
                uint2 c = uint2(i.pos.xy); uint a = CHPcg((c.x + 512u * c.y) ^ CHPcg((uint)_TabSeed + 977u));
                return float4(Pick(R4(a), false), Pick(R4(CHPcg(a ^ 1540483477u)), true));
            }
            ENDCG
        }
    }
}
