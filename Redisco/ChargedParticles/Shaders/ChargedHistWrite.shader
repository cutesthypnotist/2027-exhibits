Shader "Redisco/Charged/HistWrite"
{
    Properties
    {
        _MainTex ("Particle State", 2D) = "black" {}
        _StateP ("Particle Positions", 2D) = "black" {}
        _StateV ("Particle Velocities", 2D) = "black" {}
        [ToggleUI] _StateSplit ("Split State", Float) = 0
        [Enum(256 per Row, 0, 1517 per Row, 1)] _Layout ("State Layout", Float) = 1
        [ToggleUI] _SignGroup ("One Charge per Group", Float) = 0
        _Back ("Time Offset (s)", Float) = 0
        _C0 ("Coil 0 Center", Vector) = (-2.8, 1.05, 0, 0)
        _C1 ("Coil 1 Center", Vector) = (-0.8, 1.05, 0, 0)
        _N0 ("Coil 0 Axis", Vector) = (1, 0, 0, 0)
        _N1 ("Coil 1 Axis", Vector) = (1, 0, 0, 0)
        _EC ("Earth Center", Vector) = (3.3, 1.15, 0, 0)
        _EN ("Dipole North Axis", Vector) = (0.18, 0.9, 0.4, 0)
        _I ("Coil Current", Float) = 1
        _DipoleStrength ("Dipole Strength (rad/s)", Float) = 2000
        _DipoleMul ("Dipole Multiplier", Float) = 1
        [ToggleUI] _Shared ("Shared Field", Float) = 1
        _Count ("Particle Count (x 42,000)", Float) = 23.8095238
        [Enum(Off, 0, Trains, 2, Curtains, 4)] _Chains ("Strand Mode", Float) = 0
        _ChainShare ("Strand Share", Float) = 1
    }
    SubShader
    {
        Cull Off ZWrite Off ZTest Always
        Pass
        {
            Name "Write"
            CGPROGRAM
            #include "UnityCG.cginc"
            #include "ChargedCommon.cginc"
            #pragma vertex vert_img
            #pragma fragment frag
            #pragma target 4.0
            Texture2D<float4> _MainTex;
            float _Back;
            float4 frag(v2f_img i) : SV_Target
            {
                uint2 px = (uint2)i.pos.xy;
                float4 P = CHLoadP(_MainTex, int2(px));
                [branch] if (_Back > 0.0 && P.x < 500.0)
                {
                    float4 V = CHLoadV(_MainTex, int2(px));
                    if (V.w <= 0.0)
                    {
                        float3 W = CHQmB(P.xyz, P.w, CHSign(px.y * CHRowN() + px.x, P.w));
                        float w = length(W);
                        float3 b = W / max(w, 1e-6), r = cross(W, V.xyz) / max(w * w, 1e-12);
                        P.xyz = w * _Back > 1e-4 ? P.xyz - r + cos(w * _Back) * r + sin(w * _Back) * cross(b, r) - dot(V.xyz, b) * _Back * b : P.xyz - V.xyz * _Back;
                    }
                }
                float3 o = P.w < 0.5 ? float3(-1.8, 1.05, 0.0) : float3(3.3, 1.15, 0.0);
                return P.x > 500.0 ? float4(1000.0, 0.0, 0.0, P.w) : float4(P.xyz - o, P.w);
            }
            ENDCG
        }
    }
}
