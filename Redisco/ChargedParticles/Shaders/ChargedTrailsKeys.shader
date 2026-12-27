Shader "Redisco/Charged/TrailsKeys"
{
    Properties
    {
        _AurAfter ("Afterglow", Float) = 0
        _AurAfterK ("Afterglow Time Scale", Float) = 0.1
        _ChainShare ("Strand Share", Float) = 1
        [Enum(Off, 0, Trains, 2, Curtains, 4)] _Chains ("Strand Mode", Float) = 0
        [ToggleUI] _LineWide ("Full Line Brightness", Float) = 0
        _StateP ("Particle Positions", 2D) = "black" {}
        _StateV ("Particle Velocities", 2D) = "black" {}
        [ToggleUI] _StateSplit ("Split State", Float) = 0
        _State ("Particle State", 2D) = "black" {}
        _K1 ("Key 1", 2D) = "black" {}   _K2 ("Key 2", 2D) = "black" {}   _K3 ("Key 3", 2D) = "black" {}   _K4 ("Key 4", 2D) = "black" {}
        _K5 ("Key 5", 2D) = "black" {}   _K6 ("Key 6", 2D) = "black" {}   _K7 ("Key 7", 2D) = "black" {}   _K8 ("Key 8", 2D) = "black" {}
        _KeyPhase ("Newest Key Age (1/120 s)", Float) = 1
        _KeyLen ("Trail Length (frames)", Float) = 48
        _KeyStep ("Vertex Spacing (frames)", Float) = 8
        _FadeCut ("Fade Cutoff (0 to disable)", Float) = 0
        _ShareTex ("Field Texture", 2D) = "black" {}
        _Count ("Particle Count (x 42,000)", Float) = 0
        [ToggleUI] _CarrierOff ("Use All Particles", Float) = 0
        _TrailShareSet ("Trail Share (0 for automatic)", Float) = 0
        [Enum(RGB, 14, RGBA, 15)] _CMask ("Color Mask", Float) = 14
        _TrGain ("Trail Brightness", Float) = 0.30
        _Bright ("Brightness", Float) = 1
        _NearD ("Near Thinning Distance", Float) = 4
        _NearLod ("Near Thinning", Float) = 1
        _EarthIn ("Earth Inner Brightness", Float) = 0.25
        _EarthOut ("Earth Outer Brightness", Float) = 1.25
        _Liou ("Spawn Edge Taper", Float) = 1
        [Enum(Off, 0, Coherent Seeding, 5, Coherent Seeding and Sync, 6, Coherent Blobs, 7)] _Flock ("Flocking", Float) = 7
        [ToggleUI] _SignGroup ("One Charge per Group", Float) = 0
        [Enum(Particle Type, 0, Along Field, 1, Angle Around Axis, 2, Shell, 3, Angle Around Source, 5, Aurora Lines, 6, Trapped or Escaping, 7)] _ColorBy ("Color By", Float) = 5
        _GlowTop ("Aurora Top (km)", Float) = 300
        _Stria ("Ray Striation", Float) = 0
        _StriaN ("Striation Count", Float) = 120
        _StriaM ("Striation Depth", Float) = 0.8
        [Enum(Off, 0, On, 1, With Proton Aurora, 2)] _Aurora ("Aurora", Float) = 1
        _AurGain ("Aurora Brightness", Float) = 0.35
        _RedWide ("Red Halo", Float) = 0
        [Enum(Off, 0, Aurora, 1, With Belt, 2, With Belt and Bottle, 3)] _SheetOn ("Aurora Sheet", Float) = 0
        _SheetDen ("Sheet Density", 2D) = "black" {}
        _Oval ("Auroral Oval", Float) = 0
        [ToggleUI] _Shared ("Shared Field", Float) = 1
        [Enum(256 per Row, 0, 1517 per Row, 1)] _Layout ("State Layout", Float) = 1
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
            Name "Keyed trails"
            Cull Off ZWrite Off ZTest LEqual
            Blend One One
            ColorMask [_CMask]
            CGPROGRAM
            #pragma target 5.0
            #pragma require geometry tessellation
            #pragma vertex vert
            #pragma hull hull
            #pragma domain dom
            #pragma geometry geom
            #pragma fragment frag
            #include "UnityCG.cginc"
            #include "ChargedCommon.cginc"
            #include "ChargedKeys.cginc"
            #include "ChargedLook.cginc"
            #include "ChargedNear.cginc"

            Texture2D<float4> _State;
            float _TrGain, _Bright, _KeyLen, _KeyStep, _FadeCut;
            float CutAge(uint id) { return _FadeCut > 0.0 ? _KeyLen * (1.0 - sqrt(_FadeCut * (float(CHPcg(id ^ 1597334677u) >> 8u) * (1.0 / 16777216.0)))) : _KeyLen; }

            struct appdata { float2 uv : TEXCOORD0; UNITY_VERTEX_INPUT_INSTANCE_ID };
            struct v2g { float index : TEXCOORD0; UNITY_VERTEX_OUTPUT_STEREO_EYE_INDEX };
            struct pcf_t { float tess[2] : SV_TessFactor; uint mask : TEXCOORD1; };
            struct d2g { float index : TEXCOORD0; float on : TEXCOORD1; UNITY_VERTEX_OUTPUT_STEREO_EYE_INDEX };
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
            void EmitC(inout LineStream<g2f> stream, float4 c, float3 col)
            {
                g2f o;
                UNITY_INITIALIZE_OUTPUT(g2f, o);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                o.pos = c; o.col = col;
                stream.Append(o);
            }
            float3 Light(float3 p, uint id, float typ, float sinPitch, float age, float keep)
            {
                float u = saturate(age / max(_KeyLen, 1.0)), fade = (1.0 - u) * (1.0 - u), g = _TrGain * _Bright;
                float3 c = CHColorOf(typ, id, sinPitch, p) * (fade * g * keep / CHCarrierShare()) * CHEarthGlow(typ, p) * CHEdgeWeight(p, typ, sinPitch - 0.001, id);
                [branch] if (_Aurora > 0.5 && typ > 1.5) c = AurTrail(c, p, id, typ, age, fade, g * CHAutoShare() / CHCarrierShare());
                return c * max(1.0, _FadeCut / max(fade, 1e-5));
            }
            bool Drawn(uint slot, float3 eye)
            {
                uint id = CHKeyId(slot);
                if (!CHKeyCarrier(id) || !CHLineOn(id)) return false;
                int2 c = int2(id % CHRowN(), id / CHRowN());
                float4 P = CHLoadP(_State, c);
                if (!(P.x < 500.0 && dot(P.xyz, P.xyz) < 1e6)) return false;
                float4 V = CHLoadV(_State, c);
                return V.w > 0.0 || (CHNearKeep(id, P.xyz, eye, 1.0) > 0.0 && CHSphereInView(P.xyz, length(V.xyz) * CutAge(id) / 120.0 + 0.05));
            }
            pcf_t pcf(InputPatch<v2g, 1> ip)
            {
                pcf_t o;
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(ip[0]);
                float3 eye = CHEyeObj();
                uint id0 = (uint)(ip[0].index + 0.5) * 32u, mask = 0u;
                [loop] for (uint k = 0u; k < 32u; k++) if (Drawn(id0 + k, eye)) mask |= 1u << k;
                o.mask = mask;
                o.tess[0] = (float)((countbits(mask) + 3u) >> 2);
                o.tess[1] = 3.0;
                return o;
            }
            [domain("isoline")] [partitioning("integer")] [outputtopology("point")] [outputcontrolpoints(1)] [patchconstantfunc("pcf")]
            v2g hull(InputPatch<v2g, 1> ip, uint i : SV_OutputControlPointID) { return ip[0]; }
            [domain("isoline")]
            d2g dom(pcf_t pc, float2 dl : SV_DomainLocation, const OutputPatch<v2g, 1> ip)
            {
                d2g o;
                UNITY_INITIALIZE_OUTPUT(d2g, o);
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(ip[0]);
                UNITY_INITIALIZE_OUTPUT_STEREO_EYE_INDEX(o);
                uint n = countbits(pc.mask), lines = (n + 3u) >> 2;
                uint k = (uint)(dl.y * (float)lines + 0.5) * 4u + (uint)(dl.x * 3.0 + 0.5), lo = 0u;
                [unroll] for (uint st = 16u; st > 0u; st >>= 1u) { uint mid = lo + st; if (mid <= 31u && countbits(pc.mask & ((1u << mid) - 1u)) <= k) lo = mid; }
                o.index = (float)((uint)(ip[0].index + 0.5) * 32u + lo);
                o.on = k < n ? 1.0 : 0.0;
                return o;
            }

            [maxvertexcount(9)]
            void geom(point d2g IN[1], inout LineStream<g2f> stream)
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(IN[0]);
                if (IN[0].on < 0.5) return;
                uint slot = (uint)(IN[0].index + 0.5), id = CHKeyId(slot);
                int3 cs = int3(id % CHRowN(), id / CHRowN(), 0), ck = int3(slot % CHRowN(), slot / CHRowN(), 0);
                float4 P = CHLoadP(_State, cs.xy), V = CHLoadV(_State, cs.xy);
                [branch] if (V.w > 0.0)
                {
                    bool ion = AurIon(id, P.w); float3 up = AurFieldUp(P.xyz) * (AUR_H * CH_RE);
                    float4 a = UnityObjectToClipPos(float4(P.xyz, 1.0)), b = UnityObjectToClipPos(float4(P.xyz + up, 1.0)); float fl = CHLineRaster(a, b);
                    [loop] for (uint q = 0u; q <= 8u; q++) EmitC(stream, lerp(a, b, q / 8.0), AurEmit(q / 8.0, id, P.xyz, ion) * (V.w / CH_FLARE_T * 0.5 * fl / CHCarrierShare()));
                }
                else
                {
                    float lk = CHNearKeep(id, P.xyz, CHEyeObj(), 1.0), typ = P.w, sp = -V.w;
                    CHKey C1 = CHKeyNow(P, V, id, cs), C = C1, A = CHKeyLoad(1u, ck, typ), A0 = CHKeyLoad(2u, ck, typ);
                    bool c1 = false, ca = CHKeyLink(C, A), a0 = CHKeyLink(A, A0);
                    uint i = 0u;
                    float3 x0 = P.xyz;
                    [branch] if (ca) x0 = CHKeyAt(C1, C, A, A0, false, a0, 0.0, _KeyStep);
                    float4 cPrev = UnityObjectToClipPos(float4(x0, 1.0));
                    float3 colPrev = Light(x0, id, typ, sp, 0.0, lk);
                    bool head = false, last = false;
                    float cut = CutAge(id);
                    [loop] for (uint j = 1u; j <= 6u; j++)
                    {
                        float a = _KeyStep * float(j);
                        if (a > _KeyLen + 0.01 || last) break;
                        if (a >= cut) { a = cut; last = true; }
                        [loop] while (a >= A.age && i < 6u && ca)
                        {
                            i++; C1 = C; c1 = ca; C = A; ca = a0; A = A0; A0 = CHKeyLoad(i + 2u, ck, typ); a0 = CHKeyLink(A, A0);
                        }
                        if (!ca) break;
                        float3 p = CHKeyAt(C1, C, A, A0, c1, a0, a, _KeyStep);
                        float4 cq = UnityObjectToClipPos(float4(p, 1.0));
                        float f = CHLineRaster(cPrev, cq);
                        if (!head) { EmitC(stream, cPrev, colPrev * f); head = true; }
                        EmitC(stream, cq, Light(p, id, typ, sp, a, lk) * f);
                        cPrev = cq;
                    }
                }
            }
            float4 frag(g2f i) : SV_Target { return float4(i.col, max(i.col.r, max(i.col.g, i.col.b))) * CH_RAW; }
            ENDCG
        }
    }
}
