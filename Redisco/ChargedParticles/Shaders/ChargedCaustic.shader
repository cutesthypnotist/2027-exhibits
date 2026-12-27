Shader "Redisco/Charged/Caustic"
{
    Properties
    {
        _ChainShare ("Strand Share", Float) = 1
        [Enum(Off, 0, Trains, 2, Curtains, 4)] _Chains ("Strand Mode", Float) = 0
        _StateP ("Particle Positions", 2D) = "black" {}
        _StateV ("Particle Velocities", 2D) = "black" {}
        [ToggleUI] _StateSplit ("Split State", Float) = 0
        _State ("Particle State", 2D) = "black" {}
        [Enum(256 per Row, 0, 1517 per Row, 1)] _Layout ("State Layout", Float) = 1
        [ToggleUI] _Shared ("Shared Field", Float) = 1
        [Enum(RGB, 14, RGBA, 15)] _CMask ("Color Mask", Float) = 14
        _Bright ("Brightness", Float) = 1
        [Enum(Off, 0, Coherent Seeding, 5, Coherent Seeding and Sync, 6, Coherent Blobs, 7)] _Flock ("Flocking", Float) = 0
        [ToggleUI] _SignGroup ("One Charge per Group", Float) = 0
        _EC ("Earth Center", Vector) = (3.3, 1.15, 0, 0)
        _EN ("Dipole North Axis", Vector) = (0.18, 0.9, 0.4, 0)
        _C0 ("Coil 0 Center", Vector) = (-2.8, 1.05, 0, 0)
        _C1 ("Coil 1 Center", Vector) = (-0.8, 1.05, 0, 0)
        [Enum(Particle Type, 0, Along Field, 1, Angle Around Axis, 2, Shell, 3, Angle Around Source, 5, Aurora Lines, 6, Trapped or Escaping, 7)] _ColorBy ("Color By", Float) = 0
        _GlowTop ("Aurora Top (km)", Float) = 300
        _Stria ("Ray Striation", Float) = 0
        _StriaN ("Striation Count", Float) = 120
        _StriaM ("Striation Depth", Float) = 0.8
        _EarthIn ("Earth Inner Brightness", Float) = 0.3
        _EarthOut ("Earth Outer Brightness", Float) = 1.8
        _ShareTex ("Field Texture", 2D) = "black" {}
        [Enum(Off, 0, On, 1, With Proton Aurora, 2)] _Aurora ("Aurora", Float) = 1
        _AurGain ("Aurora Brightness", Float) = 0.5
        _RedWide ("Red Halo", Float) = 0
        [Enum(Off, 0, Aurora, 1, With Belt, 2, With Belt and Bottle, 3)] _SheetOn ("Aurora Sheet", Float) = 0
        _SheetDen ("Sheet Density", 2D) = "black" {}
        _Oval ("Auroral Oval", Float) = 0
        _CausticGain ("Caustic Brightness", Float) = 60
        _CausticNear ("Near Thinning Distance (0 to disable)", Float) = 0.8
    }
    SubShader
    {
        Tags { "Queue" = "Transparent+402" "RenderType" = "Transparent" "IgnoreProjector" = "True" }
        Pass
        {
            Name "Caustic sheets"
            Cull Off ZWrite Off ZTest LEqual
            Blend One One
            ColorMask [_CMask]
            CGPROGRAM
            #pragma target 5.0
            #pragma require geometry
            #pragma vertex vert
            #pragma geometry geom
            #pragma fragment frag
            #include "UnityCG.cginc"
            #include "ChargedCommon.cginc"
            #include "ChargedLook.cginc"
            #include "ChargedNear.cginc"
            Texture2D<float4> _State;
            float _CausticGain, _Bright, _CausticNear;
            struct appdata { float2 uv : TEXCOORD0; UNITY_VERTEX_INPUT_INSTANCE_ID };
            struct v2g { float index : TEXCOORD0; UNITY_VERTEX_OUTPUT_STEREO_EYE_INDEX };
            struct g2f { float4 pos : SV_POSITION; float3 col : TEXCOORD0; UNITY_VERTEX_OUTPUT_STEREO };
            v2g vert(appdata v)
            {
                v2g o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_INITIALIZE_OUTPUT(v2g, o);
                UNITY_INITIALIZE_OUTPUT_STEREO_EYE_INDEX(o);
                o.index = v.uv.x + 2048.0 * v.uv.y;
                return o;
            }
            [instance(32)]
            [maxvertexcount(6)]
            void geom(point v2g IN[1], uint iid : SV_GSInstanceID, inout TriangleStream<g2f> stream)
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(IN[0]);
                uint n = (uint)(IN[0].index + 0.5) * 32u + iid;
                if (n < 27648u)
                {
                    uint kind = n / 13824u, rem = n - kind * 13824u, g = rem / 216u, cell = rem - g * 216u, b = cell / 24u, a = cell - b * 24u, base = kind * 16000u + g;
                    uint ids[4] = { base + ((a + 25u * b) << 6u), base + ((a + 1u + 25u * b) << 6u), base + ((a + 1u + 25u * (b + 1u)) << 6u), base + ((a + 25u * (b + 1u)) << 6u) };
                    float4 P[4], c[4]; float f[4]; bool ok[4]; float2 s[4];
                    uint q;
                    [unroll] for (q = 0u; q < 4u; q++)
                    {
                        int2 t = int2(ids[q] % CHRowN(), ids[q] / CHRowN());
                        P[q] = CHLoadP(_State, t); f[q] = CHLoadV(_State, t).w;
                        ok[q] = P[q].x < 500.0 && dot(P[q].xyz, P[q].xyz) < 1e6 && f[q] <= 0.0;
                        c[q] = UnityObjectToClipPos(float4(ok[q] ? P[q].xyz : float3(0.0, 0.0, 0.0), 1.0));
                        ok[q] = ok[q] && c[q].w >= 0.02;
                        s[q] = c[q].xy / max(c[q].w, 0.02) * 0.5 * _ScreenParams.xy;
                    }
                    float qq = CHPageShare(); qq *= qq; float3 eye = CHEyeObj();
                    [unroll] for (uint h = 0u; h < 2u; h++)
                    {
                        uint i0 = h, i1 = h + 1u, i2 = 3u;
                        if (ok[i0] && ok[i1] && ok[i2] && length(P[i1].xyz - P[i0].xyz) < 0.3 && length(P[i2].xyz - P[i1].xyz) < 0.3 && length(P[i0].xyz - P[i2].xyz) < 0.3)
                        {
                            float2 e1 = s[i1] - s[i0], e2 = s[i2] - s[i0];
                            float lam = _CausticNear > 0.0 ? saturate(length((P[i0].xyz + P[i1].xyz + P[i2].xyz) / 3.0 - eye) / _CausticNear) : 1.0, near = 1.0;
                            if (lam < 1.0) near = CHRankKeep(float(CHPcg((n * 2u + h) ^ 2246822519u) >> 8u) * (1.0 / 16777216.0), max(lam * lam, 0.1));
                            if (near > 0.0)
                            {
                            float3 col = CHKindColor(P[i0].w, ids[i0], -f[i0]) * CHSeedFade(P[i0].xyz, P[i0].w, ids[i0]) * (near * _CausticGain * _Bright / max(0.5 * abs(e1.x * e2.y - e1.y * e2.x) / qq, 1.0));
                            uint t3[3] = { i0, i1, i2 };
                            [unroll] for (uint k = 0u; k < 3u; k++)
                            {
                                g2f o;
                                UNITY_INITIALIZE_OUTPUT(g2f, o);
                                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                                o.pos = c[t3[k]]; o.col = col;
                                stream.Append(o);
                            }
                            stream.RestartStrip();
                            }
                        }
                    }
                }
            }
            float4 frag(g2f i) : SV_Target { float3 c = max(i.col, 0.0); return float4(c, max(c.r, max(c.g, c.b))) * CH_RAW; }
            ENDCG
        }
    }
}
