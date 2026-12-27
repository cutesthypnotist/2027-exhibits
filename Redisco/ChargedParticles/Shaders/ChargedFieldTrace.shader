Shader "Redisco/Charged/FieldTrace"
{
    Properties
    {
        _C0 ("Coil 0 Center", Vector) = (-2.8, 1.05, 0, 0)
        _C1 ("Coil 1 Center", Vector) = (-0.8, 1.05, 0, 0)
        _N0 ("Coil 0 Axis", Vector) = (1, 0, 0, 0)
        _N1 ("Coil 1 Axis", Vector) = (1, 0, 0, 0)
        _I ("Coil Current", Float) = 1
        _EC ("Earth Center", Vector) = (3.3, 1.15, 0, 0)
        _EN ("Dipole North Axis", Vector) = (0.18, 0.9, 0.4, 0)
        _DipoleStrength ("Dipole Strength (rad/s)", Float) = 2000
        _DipoleMul ("Dipole Multiplier", Float) = 1
        [ToggleUI] _Shared ("Shared Field", Float) = 1
    }
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Pass
        {
            Name "Trace"
            CGPROGRAM
            #include "UnityCG.cginc"
            #include "ChargedCommon.cginc"
            #pragma vertex vert_img
            #pragma fragment frag
            #pragma target 4.0
            float4 frag(v2f_img i) : SV_Target
            {
                uint2 f = (uint2)i.pos.xy;
                int j = int(f.x) - 80, aj = abs(j);
                uint k = f.y >> 3u, a = f.y & 7u;
                float3 ax = normalize(_C1.xyz - _C0.xyz), e1, e2; CHBasis(ax, e1, e2);
                float ph = (float(a) + 0.5 * float(k)) / 8.0 * 6.28318531, rr = 0.1 * float(k + 1u);
                float3 x = 0.5 * (_C0.xyz + _C1.xyz) + rr * (cos(ph) * e1 + sin(ph) * e2);
                float dir = j >= 0 ? 1.0 : -1.0;
                [loop] for (int s = 0; s < 80; s++)
                {
                    if (s >= aj) break;
                    float3 b1 = normalize(CHSysB(x, 0.0) + 1e-9);
                    float3 b2 = normalize(CHSysB(x + 0.015 * dir * b1, 0.0) + 1e-9);
                    x += 0.03 * dir * b2;
                }
                return float4(x, length(CHSysB(x, 0.0)) / CH_BQ);
            }
            ENDCG
        }
    }
}
