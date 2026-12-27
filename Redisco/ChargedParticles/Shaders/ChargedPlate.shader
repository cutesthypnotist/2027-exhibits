Shader "Redisco/Charged/Plate"
{
    Properties
    {
        _MainTex ("Previous Frame", 2D) = "black" {}
        _Dep ("Deposit Texture", 2D) = "black" {}
        _PlateNorm ("Profile Normalization", 2D) = "black" {}
        _DtS ("Time Step (s)", Float) = 0.00833
        _Fresh ("Clear", Float) = 1
    }
    CGINCLUDE
    #include "UnityCG.cginc"
    #include "ChargedCommon.cginc"
    #include "ChargedLook.cginc"
    #include "ChargedPlate.cginc"
    Texture2D<float4> _MainTex, _Dep;
    float _DtS, _Fresh;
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
            float4 frag(v2f_img i) : SV_Target
            {
                float u = floor(i.pos.x) / 255.0, zp = 80.0 + 170.0 * u * u; float3 s = float3(0.0, 0.0, 0.0);
                [loop] for (int k = 0; k < 400; k++) { float z = float(k) + 0.5; s += float3(AurY630(z), smoothstep(80.0, 105.0, z), 1.0) * AurDep(z, zp); }
                return float4(s.r > 1e-9 ? 1.0 / max(s.r, 1e-9) : 0.0, s.g > 1e-9 ? 1.0 / max(s.g, 1e-9) : 0.0, 1.0 / max(s.b, 1e-9), 0.0);
            }
            ENDCG
        }
        Pass
        {
            CGPROGRAM
            #pragma target 5.0
            #pragma vertex vert_img
            #pragma fragment frag
            float R(int2 q) { return _MainTex.Load(int3(q.x & 1023, clamp(q.y, 0, 511), 0)).r; }
            float4 frag(v2f_img i) : SV_Target
            {
                int2 q = int2(i.pos.xy);
                float4 D = _Dep.Load(int3(q, 0)); float3 I = float3(0.0, 0.0, 0.0);
                if (_Fresh < 0.5)
                {
                    I = _MainTex.Load(int3(q, 0)).rgb;
                    I.r += min(_DtS, 0.24) * (R(q + int2(1023, 0)) + R(q + int2(1, 0)) + R(q - int2(0, 1)) + R(q + int2(0, 1)) - 4.0 * I.r);
                }
                return float4(D.rgb + (I - D.rgb) * float3(exp(-_DtS / 37.0), exp(-_DtS / 0.75), 0.0), D.a);
            }
            ENDCG
        }
        Pass
        {
            CGPROGRAM
            #pragma target 5.0
            #pragma vertex vert_img
            #pragma fragment frag
            float4 frag(v2f_img i) : SV_Target
            {
                uint2 q = uint2(i.pos.xy); uint k = (q.y >> 7u) * 8u + (q.x >> 8u); int2 c = int2(q.x & 255u, q.y & 127u);
                float z = 80.0 + 10.0 * (float(k) + 0.5);
                float4 D = _Dep.Load(int3(c, 0)) / 16.0;
                float rate = D.b, zp = rate > 1e-9 ? clamp(D.a / max(rate, 1e-9), 80.0, 250.0) : 130.0;
                float qd = rate * AurDep(z, zp) * CHPlateNorm(zp).b;
                float4 n = float4(0.0, 0.0, 0.0, 0.0); if (_Fresh < 0.5) n = _MainTex.Load(int3(q, 0));
                float tA = min(0.14 * exp((z - 110.0) / 13.7), 1.3), LS = CH_AS / max(smoothstep(80.0, 105.0, z), 0.02), tD = max(AurY630(z) / CH_A630, 0.05);
                float aS = qd * 0.6 * tA; n.b = aS + (n.b - aS) * exp(-_DtS / tA);
                float sS = (qd * 0.4 + n.b / tA) / LS; n.g = sS + (n.g - sS) * exp(-_DtS * LS);
                float dS = (qd + 0.062 * CH_AS * n.g) * tD; n.r = dS + (n.r - dS) * exp(-_DtS / tD);
                n.a = qd;
                return n;
            }
            ENDCG
        }
    }
}
