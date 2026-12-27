Shader "Redisco/Charged/Flock"
{
    Properties
    {
        _State ("Particle State", 2D) = "black" {}
        _StateP ("Particle Positions", 2D) = "black" {}
        _StateV ("Particle Velocities", 2D) = "black" {}
        [ToggleUI] _StateSplit ("Split State", Float) = 0
        _Guard ("Flock Camera Only", Float) = 1
        _C0 ("Coil 0 Center", Vector) = (-2.8, 1.05, 0, 0)
        _C1 ("Coil 1 Center", Vector) = (-0.8, 1.05, 0, 0)
        _N0 ("Coil 0 Axis", Vector) = (1, 0, 0, 0)
        _N1 ("Coil 1 Axis", Vector) = (1, 0, 0, 0)
        _I ("Coil Current", Float) = 1
        _EC ("Earth Center", Vector) = (3.3, 1.15, 0, 0)
        _EN ("Dipole North Axis", Vector) = (0.18, 0.9, 0.4, 0)
        _DipoleStrength ("Dipole Strength (rad/s)", Float) = 2000
        _DipoleMul ("Dipole Multiplier", Float) = 1
        [Enum(256 per Row, 0, 1517 per Row, 1)] _Layout ("State Layout", Float) = 1
        [ToggleUI] _SignGroup ("One Charge per Group", Float) = 0
        [ToggleUI] _Shared ("Shared Field", Float) = 1
        [Enum(Off, 0, Trains, 2, Curtains, 4)] _Chains ("Strand Mode", Float) = 0
        _ChainShare ("Strand Share", Float) = 1
    }
    SubShader
    {
        Tags { "Queue" = "Geometry" "RenderType" = "Opaque" "IgnoreProjector" = "True" }
        Pass
        {
            Name "Scatter"
            Cull Off ZWrite Off ZTest Always
            Blend One One
            CGPROGRAM
            #pragma target 5.0
            #pragma require geometry
            #pragma vertex vert
            #pragma geometry geom
            #pragma fragment frag
            #include "UnityCG.cginc"
            #include "ChargedCommon.cginc"

            Texture2D<float4> _State;
            float _Guard;

            struct appdata { float2 uv : TEXCOORD0; };
            struct v2g { float index : TEXCOORD0; };
            struct g2f { float4 pos : SV_POSITION; float4 val : TEXCOORD0; };

            v2g vert(appdata v) { v2g o; o.index = v.uv.x + 2048.0 * v.uv.y; return o; }

            [instance(32)]
            [maxvertexcount(1)]
            void geom(point v2g IN[1], uint iid : SV_GSInstanceID, inout PointStream<g2f> stream)
            {
                bool own = _Guard < 0.5 || (unity_OrthoParams.w > 0.5 && all(abs(_ScreenParams.xy - float2(256.0, 256.0)) < 0.5));
                uint id = (uint)(IN[0].index + 0.5) * 32u + iid;
                uint col = id % CHRowN(), row = id / CHRowN();
                float4 P = CHLoadP(_State, int2(col, row));
                float4 V = CHLoadV(_State, int2(col, row));
                float3 cf = floor(((P.xyz - (P.w < 0.5 ? 0.5 * (_C0.xyz + _C1.xyz) : _EC.xyz)) / 3.2 + 0.5) * 32.0);
                [branch] if (own && P.x < 500.0 && V.w <= 0.0 && all(cf >= 0.0) && all(cf < 32.0))
                {
                    uint3 g = (uint3)cf;
                    float2 t = float2(g.x + 32u * (g.z & 7u), g.y + 32u * (g.z >> 3u) + (P.w < 0.5 ? 0u : 128u));
                    float2 ndc = (t + 0.5) / 256.0 * 2.0 - 1.0;
                    #if UNITY_UV_STARTS_AT_TOP
                    ndc.y = -ndc.y;
                    #endif
                    float sg = CHSign(id, P.w);
                    float3 W = sg * CHSysB(P.xyz, P.w), b = W / max(length(W), 1e-9), e1 = normalize(cross(b, float3(0.31, 0.87, 0.38))), e2 = cross(b, e1);
                    float3 vp = V.xyz - b * dot(V.xyz, b);
                    float phi = atan2(dot(vp, e2), dot(vp, e1));
                    g2f o;
                    o.pos = float4(ndc, 0.5, 1.0);
                    o.val = float4(cos(phi), sin(phi), 0.0, 1.0);
                    stream.Append(o);
                }
            }

            float4 frag(g2f i) : SV_Target { return i.val; }
            ENDCG
        }
    }
}
