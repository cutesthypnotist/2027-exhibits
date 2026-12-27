Shader "Redisco/Charged/Strands"
{
    Properties
    {
        _GbAx ("Bottle Axis", Vector) = (1, 0, 0, 0)
        _GbMid ("Bottle Center", Vector) = (-1.8, 1.05, 0, 0)
        _GeC ("Earth Grid Center", Vector) = (3.3, 1.15, 0, 0)
        _GeN ("Earth Grid Axis", Vector) = (0.18, 0.9, 0.4, 0)
        _GlowTop ("Aurora Top (km)", Float) = 300
        _Oval ("Auroral Oval", Float) = 0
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
        [Enum(Off, 0, Trains, 2, Curtains, 4)] _Chains ("Strand Mode", Float) = 2
        _ChainShare ("Strand Share", Float) = 1
        _ChainFrame ("Time (1/120 s)", Float) = 0
        _ChainFrac ("Step Start (1/120 s)", Float) = 0
        _ChainEnd ("Step End (1/120 s)", Float) = 1
        _StepDt ("Step Length (s)", Float) = 0.008333333
        _StrandGain ("Strand Brightness", Float) = 0.5
        [ToggleUI] _LineWide ("Full Line Brightness", Float) = 0
        _Bright ("Brightness", Float) = 1
        [Enum(Off, 0, Coherent Seeding, 5, Coherent Seeding and Sync, 6, Coherent Blobs, 7)] _Flock ("Flocking", Float) = 6
        [Enum(Particle Type, 0, Along Field, 1, Angle Around Axis, 2, Shell, 3, Angle Around Source, 5, Aurora Lines, 6, Trapped or Escaping, 7)] _ColorBy ("Color By", Float) = 0
        [ToggleUI] _Shared ("Shared Field", Float) = 1
        _EarthIn ("Earth Inner Brightness", Float) = 0.35
        _EarthOut ("Earth Outer Brightness", Float) = 1.25
        _Liou ("Spawn Edge Taper", Float) = 0
        [ToggleUI] _GridOn ("Density Grid", Float) = 1
        _GridFloor ("Min Particle Light", Float) = 0.5
        _GridHandT ("Grid Threshold (particles per cell)", Float) = 45
        _GridTex ("Density Grid Texture", 2D) = "black" {}
        [ToggleUI] _Outer ("Outer Grid", Float) = 0
        [Enum(Off, 0, On, 1, With Proton Aurora, 2)] _Aurora ("Aurora", Float) = 1
        _AurGain ("Aurora Brightness", Float) = 0.35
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
            Name "Strands"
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
            #include "ChargedGrid.cginc"
            #include "ChargedAurora.cginc"

            #define SEG 31u
            Texture2D<float4> _State;
            float _StepDt, _StrandGain, _Bright;

            struct appdata { float2 uv : TEXCOORD0; UNITY_VERTEX_INPUT_INSTANCE_ID };
            struct v2g { float2 ck : TEXCOORD0; UNITY_VERTEX_OUTPUT_STEREO_EYE_INDEX };
            struct g2f { float4 pos : SV_POSITION; float3 col : TEXCOORD0; nointerpolation float lr : TEXCOORD1; UNITY_VERTEX_OUTPUT_STEREO };

            v2g vert(appdata v)
            {
                v2g o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_INITIALIZE_OUTPUT(v2g, o);
                UNITY_INITIALIZE_OUTPUT_STEREO_EYE_INDEX(o);
                o.ck = v.uv;
                return o;
            }

            struct Member { float3 p; bool ok; float arc; float4 clip; float3 col; };
            Member Read(uint k, uint c, uint m, uint cyc, float fade)
            {
                Member o;
                uint id = CHIdOf(k, c * CH_CHAIN_M + m);
                int2 t = int2(id % CHRowN(), id / CHRowN());
                float4 P = CHLoadP(_State, t), V = CHLoadV(_State, t);
                o.p = P.xyz;
                o.ok = CHIsActive(float(id)) && P.x < 500.0 && V.w <= 0.0 && dot(P.xyz, P.xyz) < 1e6;
                o.arc = 4.0 * length(V.xyz) * _StepDt / float(CH_CHAIN_R) + 1e-4;
                o.clip = float4(0.0, 0.0, 0.0, 1.0); o.col = float3(0.0, 0.0, 0.0);
                [branch] if (o.ok)
                {
                    float u = float(m) / float(CH_CHAIN_M), g = _StrandGain * smoothstep(0.0, 0.15, u) * smoothstep(0.0, 0.15, 1.0 - u) * fade;
                    float h = _Aurora > 0.5 ? AurHeight(P.xyz) : 2.0;
                    [branch] if (h >= 0.0 && h <= 1.0) o.col = AurEmit(h, c * 3u + k + cyc * 104729u) * g;
                    else
                        o.col = CHColorOf(P.w, id, -V.w, P.xyz) * (g * CHEarthGlow(P.w, P.xyz) * GridKeep(P.xyz) * CHEdgeWeight(P.xyz, P.w, -V.w - 0.001, id)
                              * (_Aurora > 0.5 && k == 2u ? 0.15 : 1.0));
                    o.col *= _Bright * CH_RAW * CHPageShare();
                    o.clip = UnityObjectToClipPos(float4(P.xyz, 1.0));
                }
                return o;
            }

            [instance(31)]
            [maxvertexcount(32)]
            void geom(point v2g IN[1], uint iid : SV_GSInstanceID, inout LineStream<g2f> stream)
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(IN[0]);
                uint c = (uint)(IN[0].ck.x + 0.5), k = (uint)(IN[0].ck.y + 0.5), nOut, cyc; float life;
                CHChainOut(c, nOut, life, cyc);
                uint m0 = iid * SEG;
                float fade = 1.0 - smoothstep(0.5, 1.0, life);
                [branch] if (_Chains > 0.5 && m0 + 1u < nOut && fade > 0.0 && CHChainOn(c, k))
                {
                    uint last = min(m0 + SEG, nOut - 1u);
                    Member a = Read(k, c, m0, cyc, fade);
                    bool open = false;
                    g2f o;
                    UNITY_INITIALIZE_OUTPUT(g2f, o);
                    UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                    [loop] for (uint m = m0 + 1u; m <= last; m++)
                    {
                        Member b = Read(k, c, m, cyc, fade);
                        bool seg = a.ok && b.ok && length(b.p - a.p) <= a.arc;
                        if (seg || open)
                        {
                            o.pos = a.clip; o.col = a.col; o.lr = seg ? CHLineRaster(a.clip, b.clip) : 0.0;
                            stream.Append(o);
                            if (!seg) stream.RestartStrip();
                        }
                        open = seg;
                        a = b;
                    }
                    if (open) { o.pos = a.clip; o.col = a.col; o.lr = 0.0; stream.Append(o); }
                }
            }

            float4 frag(g2f i) : SV_Target { return float4(i.col * i.lr, 0.0); }
            ENDCG
        }
    }
}
