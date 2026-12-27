Shader "Redisco/Charged/Puncture"
{
    Properties
    {        _SC ("Section Center", Vector) = (0.25, 1.1, 0, 0)
        _SN ("Section Normal", Vector) = (0, 0, 1, 0)
        _SE1 ("Section X Axis", Vector) = (1, 0, 0, 0)
        _SE2 ("Section Y Axis", Vector) = (0, 1, 0, 0)
        _SView ("Section Half Width", Float) = 4.75
        _PunctGain ("Crossing Brightness", Float) = 1
        _DtS ("Time Step (s)", Float) = 0.0083333
        _PrevP ("Previous Positions", 2D) = "black" {}
        _PrevV ("Previous Velocities", 2D) = "black" {}
        _StateP ("Particle Positions", 2D) = "black" {}
        _StateV ("Particle Velocities", 2D) = "black" {}
        [ToggleUI] _StateSplit ("Split State", Float) = 0
        _State ("Particle State", 2D) = "black" {}
        _ShareTex ("Field Texture", 2D) = "black" {}
        [Enum(256 per Row, 0, 1517 per Row, 1)] _Layout ("State Layout", Float) = 1
        _Count ("Particle Count (x 42,000)", Float) = 23.8095
        [Enum(Particle Type, 0, Along Field, 1, Angle Around Axis, 2, Shell, 3, Angle Around Source, 5, Aurora Lines, 6, Trapped or Escaping, 7)] _ColorBy ("Color By", Float) = 3
        _GlowTop ("Aurora Top (km)", Float) = 300
        _Stria ("Ray Striation", Float) = 0
        _StriaN ("Striation Count", Float) = 120
        _StriaM ("Striation Depth", Float) = 0.8
        _EarthIn ("Earth Inner Brightness", Float) = 0.3
        _EarthOut ("Earth Outer Brightness", Float) = 1.8
        [Enum(Off, 0, Coherent Seeding, 5, Coherent Seeding and Sync, 6, Coherent Blobs, 7)] _Flock ("Flocking", Float) = 0
        [ToggleUI] _SignGroup ("One Charge per Group", Float) = 0
        [Enum(Off, 0, Trains, 2, Curtains, 4)] _Chains ("Strand Mode", Float) = 0
        _ChainShare ("Strand Share", Float) = 0
        [ToggleUI] _Shared ("Shared Field", Float) = 1
        _EC ("Earth Center", Vector) = (3.3, 1.15, 0, 0)
        _EN ("Dipole North Axis", Vector) = (0.18, 0.9, 0.4, 0)
        _C0 ("Coil 0 Center", Vector) = (-2.8, 1.05, 0, 0)
        _C1 ("Coil 1 Center", Vector) = (-0.8, 1.05, 0, 0)
    }
    SubShader
    {
        Tags { "Queue" = "Geometry" "RenderType" = "Opaque" "IgnoreProjector" = "True" }
        Pass
        {
            Name "Punctures"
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
            #include "ChargedLook.cginc"
            #define SEC_SIZE float2(2200.0, 836.0)
            Texture2D<float4> _State, _PrevP, _PrevV;
            float4 _SC, _SN, _SE1, _SE2;
            float _SView, _PunctGain, _DtS;
            struct appdata { float2 uv : TEXCOORD0; };
            struct v2g { float index : TEXCOORD0; };
            struct g2f { float4 pos : SV_POSITION; float2 d : TEXCOORD0; nointerpolation float3 col : TEXCOORD1; };
            v2g vert(appdata v) { v2g o; o.index = v.uv.x + 2048.0 * v.uv.y; return o; }
            [instance(32)]
            [maxvertexcount(3)]
            void geom(point v2g IN[1], uint iid : SV_GSInstanceID, inout TriangleStream<g2f> stream)
            {
                bool own = unity_OrthoParams.w > 0.5 && all(abs(_ScreenParams.xy - SEC_SIZE) < 0.5);
                uint id = (uint)(IN[0].index + 0.5) * 32u + iid; int3 c = int3(id % CHRowN(), id / CHRowN(), 0);
                [branch] if (own)
                {
                    float4 P1 = CHLoadP(_State, c.xy), P0 = _PrevP.Load(c); float s0 = dot(P0.xyz - _SC.xyz, _SN.xyz), s1 = dot(P1.xyz - _SC.xyz, _SN.xyz);
                    [branch] if (P1.x <= 500.0 && P0.x <= 500.0 && s0 * s1 <= 0.0 && s0 != s1)
                    {
                        float4 V1 = CHLoadV(_State, c.xy), V0 = _PrevV.Load(c); float3 m0 = V0.xyz * _DtS, m1 = V1.xyz * _DtS;
                        [branch] if (V1.w <= 0.0 && V0.w <= 0.0 && length(P1.xyz - P0.xyz) <= 2.0 * max(length(m0), length(m1)) + 1e-3)
                        {
                            float ta = 0.0, tb = 1.0, sa = s0, sb = s1, t = s0 / (s0 - s1); float3 H = P0.xyz;
                            [unroll] for (uint k = 0u; k < 4u; k++)
                            {
                                float t2 = t * t, t3 = t2 * t;
                                H = (2.0 * t3 - 3.0 * t2 + 1.0) * P0.xyz + (t3 - 2.0 * t2 + t) * m0 + (3.0 * t2 - 2.0 * t3) * P1.xyz + (t3 - t2) * m1;
                                float st = dot(H - _SC.xyz, _SN.xyz), den = sa - sb;
                                if (st * sa > 0.0) { ta = t; sa = st; } else { tb = t; sb = st; }
                                den = sa - sb; t = ta + (tb - ta) * sa / (den > 1e-12 ? den : 1e-12);
                            }
                            float3 q = H - _SC.xyz; float2 at = float2(dot(q, _SE1.xyz), dot(q, _SE2.xyz)) / (_SView * float2(1.0, SEC_SIZE.y / SEC_SIZE.x));
                            float3 col = max(CHColorOf(P1.w, id, -V1.w, H) * CHEarthGlow(P1.w, H) * _PunctGain, 0.0);
                            [branch] if (all(abs(at) < 1.01))
                            {
                                [unroll] for (uint j = 0u; j < 3u; j++)
                                {
                                    float2 d = j == 0u ? float2(0.0, 2.0) : float2(j == 1u ? -1.7320508 : 1.7320508, -1.0), ndc = at + d * 4.0 / SEC_SIZE;
                                    #if UNITY_UV_STARTS_AT_TOP
                                    ndc.y = -ndc.y;
                                    #endif
                                    g2f o;
                                    o.pos = float4(ndc, 0.5, 1.0); o.d = d; o.col = col;
                                    stream.Append(o);
                                }
                            }
                        }
                    }
                }
            }
            float4 frag(g2f i) : SV_Target
            {
                float r2 = dot(i.d, i.d);
                clip(1.0 - r2);
                return float4(i.col * exp(-2.8 * r2), 0.0);
            }
            ENDCG
        }
    }
}
