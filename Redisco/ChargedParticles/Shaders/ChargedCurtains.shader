Shader "Redisco/Charged/Curtains"
{
    Properties
    {
        _GlowTop ("Aurora Top (km)", Float) = 300
        _ShareTex ("Field Texture", 2D) = "black" {}
        _Stria ("Ray Striation", Float) = 0
        _StriaM ("Striation Depth", Float) = 0.8
        _StriaN ("Striation Count", Float) = 120
        _State ("Particle State", 2D) = "black" {}
        _StateP ("Particle Positions", 2D) = "black" {}
        _StateV ("Particle Velocities", 2D) = "black" {}
        [ToggleUI] _StateSplit ("Split State", Float) = 0
        [Enum(256 per Row, 0, 1517 per Row, 1)] _Layout ("State Layout", Float) = 1
        [ToggleUI] _SignGroup ("One Charge per Group", Float) = 0
        _Count ("Particle Count (x 42,000)", Float) = 47.61905
        [Enum(Off, 0, Trains, 2, Curtains, 4)] _Chains ("Strand Mode", Float) = 4
        _ChainShare ("Strand Share", Float) = 1
        _ChainFrame ("Time (1/120 s)", Float) = 0
        _ChainFrac ("Step Start (1/120 s)", Float) = 0
        _ChainEnd ("Step End (1/120 s)", Float) = 1
        _StepDt ("Step Length (s)", Float) = 0.008333333
        _StrandGain ("Strand Brightness", Float) = 0.5
        _Bright ("Brightness", Float) = 1
        _SheetFill ("Max Quad Area (px)", Float) = 40
        [Enum(Off, 0, Coherent Seeding, 5, Coherent Seeding and Sync, 6, Coherent Blobs, 7)] _Flock ("Flocking", Float) = 6
        [Enum(Particle Type, 0, Along Field, 1, Angle Around Axis, 2, Shell, 3, Angle Around Source, 5, Aurora Lines, 6, Trapped or Escaping, 7)] _ColorBy ("Color By", Float) = 0
        _EarthIn ("Earth Inner Brightness", Float) = 0.35
        _EarthOut ("Earth Outer Brightness", Float) = 1.25
        _EC ("Earth Center", Vector) = (3.3, 1.15, 0, 0)
        _EN ("Dipole North Axis", Vector) = (0.18, 0.9, 0.4, 0)
        _C0 ("Coil 0 Center", Vector) = (-2.8, 1.05, 0, 0)
        _C1 ("Coil 1 Center", Vector) = (-0.8, 1.05, 0, 0)
    }
    SubShader
    {
        Tags { "Queue" = "Transparent+402" "RenderType" = "Transparent" "IgnoreProjector" = "True" }
        Pass
        {
            Name "Curtains"
            Blend One One
            ColorMask RGB
            ZWrite Off
            Cull Off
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

            #define COLS 5u
            #define ROWS 6u
            Texture2D<float4> _State;
            float _StepDt, _StrandGain, _Bright, _SheetFill;

            struct appdata { float2 uv : TEXCOORD0; UNITY_VERTEX_INPUT_INSTANCE_ID };
            struct v2g { float2 ck : TEXCOORD0; UNITY_VERTEX_OUTPUT_STEREO_EYE_INDEX };
            struct g2f { float4 pos : SV_POSITION; nointerpolation float3 col : TEXCOORD0; UNITY_VERTEX_OUTPUT_STEREO };

            v2g vert(appdata v)
            {
                v2g o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_INITIALIZE_OUTPUT(v2g, o);
                UNITY_INITIALIZE_OUTPUT_STEREO_EYE_INDEX(o);
                o.ck = v.uv;
                return o;
            }

            struct Member { float4 P, clip; float2 scr; float arc, age; uint past; bool ok; };
            Member Read(uint k, uint c, uint m)
            {
                Member o;
                uint id = CHIdOf(k, c * CH_CHAIN_M + m);
                int2 t = int2(id % CHRowN(), id / CHRowN());
                float4 V = CHLoadV(_State, t);
                o.P = CHLoadP(_State, t);
                o.arc = 8.0 * (length(V.xyz) * _StepDt / float(CH_CHAIN_R) + 1e-4); o.age = -V.w;
                o.ok = CHIsActive(float(id)) && o.P.x < 500.0 && V.w <= 0.0 && dot(o.P.xyz, o.P.xyz) < 1e6;
                o.clip = o.ok ? UnityObjectToClipPos(float4(o.P.xyz, 1.0)) : float4(0.0, 0.0, 0.0, 1.0);
                o.ok = o.ok && o.clip.w >= 0.02;
                o.scr = o.clip.xy / max(o.clip.w, 0.02) * (2332.0 / float2(UNITY_MATRIX_P._m00, UNITY_MATRIX_P._m11));
                o.past = (o.clip.x < -o.clip.w ? 1u : 0u) | (o.clip.x > o.clip.w ? 2u : 0u) | (o.clip.y < -o.clip.w ? 4u : 0u) | (o.clip.y > o.clip.w ? 8u : 0u);
                return o;
            }

            [instance(32)]
            [maxvertexcount(72)]
            void geom(point v2g IN[1], uint iid : SV_GSInstanceID, inout TriangleStream<g2f> stream)
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(IN[0]);
                uint c = (uint)(IN[0].ck.x + 0.5), k = (uint)(IN[0].ck.y + 0.5), nOut, cyc; float life;
                CHChainOut(c, nOut, life, cyc);
                uint cs = c % CH_SHEET_G, c0 = c - cs % COLS, m0 = ((cs % COLS) * 32u + iid) * ROWS;
                float fade = 1.0 - smoothstep(0.5, 1.0, life);
                [branch] if (_Chains > 3.5 && cs != CH_SHEET_G - 1u && m0 + 1u < nOut && fade > 0.0 && CHChainOn(c, k))
                {
                    uint last = min(m0 + ROWS, nOut - 1u), q;
                    const float dx = 8.0 * (CH_SHEET_W / float(CH_SHEET_G - 1u) + 1e-4);
                    Member none = (Member)0, A[COLS + 1u] = { none, none, none, none, none, none }, D[COLS + 1u] = { none, none, none, none, none, none };
                    [unroll] for (q = 0u; q <= COLS; q++) A[q] = Read(k, c0 + q, m0);
                    g2f o;
                    UNITY_INITIALIZE_OUTPUT(g2f, o);
                    UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                    [loop] for (uint m = m0 + 1u; m <= last; m++)
                    {
                        [unroll] for (q = 0u; q <= COLS; q++) D[q] = Read(k, c0 + q, m);
                        float u = float(m - 1u) / float(CH_CHAIN_M), taper = _StrandGain * smoothstep(0.0, 0.15, u) * smoothstep(0.0, 0.15, 1.0 - u) * fade;
                        bool open = false;
                        [unroll] for (q = 0u; q < COLS; q++)
                        {
                            bool quad = A[q].ok && A[q + 1u].ok && D[q].ok && D[q + 1u].ok && (A[q].past & A[q + 1u].past & D[q].past & D[q + 1u].past) == 0u
                                && length(D[q].P.xyz - A[q].P.xyz) <= A[q].arc && length(D[q + 1u].P.xyz - A[q + 1u].P.xyz) <= A[q].arc
                                && length(A[q + 1u].P.xyz - A[q].P.xyz) <= dx && length(D[q + 1u].P.xyz - D[q].P.xyz) <= dx;
                            [branch] if (quad)
                            {
                                float2 d1 = D[q + 1u].scr - A[q].scr, d2 = D[q].scr - A[q + 1u].scr;
                                float area = max(0.5 * abs(d1.x * d2.y - d1.y * d2.x), 1.0), share = 1.0; uint id = CHIdOf(k, (c0 + q) * CH_CHAIN_M + m - 1u);
                                if (_SheetFill > 0.0) share = CHShareKeep(float(CHPcg(id ^ 2246822519u) >> 8u) * (1.0 / 16777216.0), _SheetFill / area);
                                quad = share > 0.0;
                                [branch] if (quad) o.col = CHColorOf(A[q].P.w, id, A[q].age, A[q].P.xyz) * (CHEarthGlow(A[q].P.w, A[q].P.xyz) * taper * _Bright * CH_RAW * share / area);
                            }
                            [branch] if (quad || open)
                            {
                                o.pos = A[q].clip; stream.Append(o);
                                o.pos = D[q].clip; stream.Append(o);
                                if (!quad) stream.RestartStrip();
                            }
                            open = quad;
                        }
                        if (open)
                        {
                            o.pos = A[COLS].clip; stream.Append(o);
                            o.pos = D[COLS].clip; stream.Append(o);
                            stream.RestartStrip();
                        }
                        [unroll] for (q = 0u; q <= COLS; q++) A[q] = D[q];
                    }
                }
            }

            float4 frag(g2f i) : SV_Target { return float4(i.col, 0.0); }
            ENDCG
        }
    }
}
