Shader "Redisco/Charged/Trails"
{
    Properties
    {
        _ChainShare ("Strand Share", Float) = 1
        [Enum(Off, 0, Trains, 2, Curtains, 4)] _Chains ("Strand Mode", Float) = 0
        _State ("Particle State", 2D) = "black" {}
        _StateP ("Particle Positions", 2D) = "black" {}
        _StateV ("Particle Velocities", 2D) = "black" {}
        [ToggleUI] _StateSplit ("Split State", Float) = 0
        _GbMid ("Bottle Center", Vector) = (0, 0, 0, 0)
        _GbAx ("Bottle Axis", Vector) = (1, 0, 0, 0)
        _GeC ("Earth Grid Center", Vector) = (0, 0, 0, 0)
        _GeN ("Earth Grid Axis", Vector) = (0, 1, 0, 0)
        _Count ("Particle Count (x 42,000)", Float) = 0
        _TrailShareSet ("Trail Share (0 for automatic)", Float) = 0
        _H0 ("History 0", 2D) = "black" {}   _H1 ("History 1", 2D) = "black" {}   _H2 ("History 2", 2D) = "black" {}   _H3 ("History 3", 2D) = "black" {}
        _H4 ("History 4", 2D) = "black" {}   _H5 ("History 5", 2D) = "black" {}   _H6 ("History 6", 2D) = "black" {}   _H7 ("History 7", 2D) = "black" {}
        _H8 ("History 8", 2D) = "black" {}   _H9 ("History 9", 2D) = "black" {}   _H10 ("History 10", 2D) = "black" {} _H11 ("History 11", 2D) = "black" {}
        _H12 ("History 12", 2D) = "black" {} _H13 ("History 13", 2D) = "black" {} _H14 ("History 14", 2D) = "black" {} _H15 ("History 15", 2D) = "black" {}
        _H16 ("History 16", 2D) = "black" {}
        _TrailLook ("Trail Look Texture", 2D) = "black" {}
        [Enum(RGB, 14, RGBA, 15)] _CMask ("Color Mask", Float) = 14
        _TrGain ("Trail Brightness", Float) = 0.30
        _Bright ("Brightness", Float) = 1
        _FadeAge ("Trail Length (frames)", Float) = 16
        _HistPhase ("Newest Sample Age (1/120 s)", Float) = 0
        _FadeCut ("Fade Cutoff (0 to disable)", Float) = 0.75
        [ToggleUI] _LineWide ("Full Line Brightness", Float) = 0
        _NearD ("Near Thinning Distance", Float) = 4
        _NearLod ("Near Thinning", Float) = 1
        _EarthIn ("Earth Inner Brightness", Float) = 0.25
        _EarthOut ("Earth Outer Brightness", Float) = 1.25
        _Liou ("Spawn Edge Taper", Float) = 1
        _GridKeep ("Unused", Float) = 1
        [Enum(Off, 0, Coherent Seeding, 5, Coherent Seeding and Sync, 6, Coherent Blobs, 7)] _Flock ("Flocking", Float) = 6
        [ToggleUI] _GridOn ("Density Grid", Float) = 1
        _GridFloor ("Min Particle Light", Float) = 0.3
        [ToggleUI] _Outer ("Outer Grid", Float) = 0
        [ToggleUI] _CarrierOff ("Use All Particles", Float) = 0
        [ToggleUI] _Shared ("Shared Field", Float) = 1
        [Enum(256 per Row, 0, 1517 per Row, 1)] _Layout ("State Layout", Float) = 1
        [Enum(Off, 0, On, 1, With Proton Aurora, 2)] _Aurora ("Aurora", Float) = 0
        _AurGain ("Aurora Brightness", Float) = 0.35
        _RedWide ("Red Halo", Float) = 0
        _AurAfter ("Afterglow", Float) = 0
        _AurAfterK ("Afterglow Time Scale", Float) = 0.1
        [Enum(Off, 0, Aurora, 1, With Belt, 2, With Belt and Bottle, 3)] _SheetOn ("Aurora Sheet", Float) = 0
        _SheetDen ("Sheet Density", 2D) = "black" {}
        _Oval ("Auroral Oval", Float) = 0
        [ToggleUI] _SignGroup ("One Charge per Group", Float) = 0
        _GlowTop ("Aurora Top (km)", Float) = 300
        _Stria ("Ray Striation", Float) = 0
        _StriaN ("Striation Count", Float) = 120
        _StriaM ("Striation Depth", Float) = 0.8
        _ShareTex ("Field Texture", 2D) = "black" {}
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
            Name "Trails"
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
            #include "ChargedLook.cginc"
            #include "ChargedGrid.cginc"

            Texture2D<float4> _State;
            Texture2D<float4> _H0, _H1, _H2, _H3, _H4, _H5, _H6, _H7, _H8, _H9, _H10, _H11, _H12, _H13, _H14, _H15, _H16;
            float _TrGain, _FadeAge, _NearD, _NearLod, _Bright, _FadeCut, _HistPhase;
            Texture2D<float4> _TrailLook;
            float3 _VRChatScreenCameraPos;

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

            float4 AgeSample(Texture2D<float4> t, int3 c)
            {
                float4 h = t.Load(c);
                float3 o = h.w < 0.5 ? float3(-1.8, 1.05, 0.0) : float3(3.3, 1.15, 0.0);
                return h.x > 500.0 ? h : float4(h.xyz + o, h.w);
            }

            float4 HistByAge(uint k, int3 c)
            {
                float4 r;
                [forcecase] switch (k)
                {
                    case 1u: r = _H1.Load(c); break;   case 2u: r = _H2.Load(c); break;   case 3u: r = _H3.Load(c); break;   case 4u: r = _H4.Load(c); break;
                    case 5u: r = _H5.Load(c); break;   case 6u: r = _H6.Load(c); break;   case 7u: r = _H7.Load(c); break;   case 8u: r = _H8.Load(c); break;
                    case 9u: r = _H9.Load(c); break;   case 10u: r = _H10.Load(c); break; case 11u: r = _H11.Load(c); break; case 12u: r = _H12.Load(c); break;
                    case 13u: r = _H13.Load(c); break; case 14u: r = _H14.Load(c); break; case 15u: r = _H15.Load(c); break; default: r = _H16.Load(c); break;
                }
                float3 o = r.w < 0.5 ? float3(-1.8, 1.05, 0.0) : float3(3.3, 1.15, 0.0);
                return r.x > 500.0 ? r : float4(r.xyz + o, r.w);
            }

            float NearRamp(float x, float a, float b) { return x <= a ? x : (x >= b ? 0.5 * (a + b) : a + (b * (x - a) - 0.5 * (x * x - a * a)) / (b - a)); }
            float NearKeep(uint id, float3 p, float3 eye)
            {
                float lam = saturate(length(p - eye) / _NearD), keep = 1.0;
                if (_NearLod > 0.5 && !CHIsPool(float(id)) && lam < 1.0)
                {
                    lam = max(lam, 0.1);
                    float a = lam - 0.05, b = lam + 0.05, xr = float(CHPcg(id ^ 2246822519u) >> 8u) * (1.0 / 16777216.0);
                    keep = saturate((b - xr) / (b - a)) / (NearRamp(1.0, a, b) - NearRamp(0.0, a, b));
                }
                return keep;
            }

            float TrailFade(float age) { float u = saturate(age / max(_FadeAge, 1.0)); return (1.0 - u) * (1.0 - u); }
            float CutRank(uint id) { return float(CHPcg(id ^ 2779096485u) >> 8u) * (1.0 / 16777216.0); }
            float CutKeep(uint id, float age)
            {
                float u = saturate(age / max(_FadeAge, 1.0)), p = max(min(1.0, (1.0 - u) * (1.0 - u) / _FadeCut), 0.1), keep = 1.0;
                if (p < 1.0) { float a = p - 0.05, b = p + 0.05; keep = saturate((b - CutRank(id)) / (b - a)) / (NearRamp(1.0, a, b) - NearRamp(0.0, a, b)); }
                return keep;
            }
            float CutAge(uint id) { float x = CutRank(id) - 0.05; return x <= 0.1 ? 1e9 : max(_FadeAge, 1.0) * (1.0 - sqrt(min(_FadeCut * x, 1.0))); }

            void Emit(inout LineStream<g2f> stream, float3 p, float3 col)
            {
                g2f o;
                UNITY_INITIALIZE_OUTPUT(g2f, o);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                o.pos = UnityObjectToClipPos(float4(p, 1.0));
                o.col = col;
                stream.Append(o);
            }
            void EmitC(inout LineStream<g2f> stream, float4 c, float3 col)
            {
                g2f o;
                UNITY_INITIALIZE_OUTPUT(g2f, o);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                o.pos = c;
                o.col = col;
                stream.Append(o);
            }

            float AurTrGain() { return _TrGain * _Bright * CHAutoShare() / CHCarrierShare(); }
            float3 VertexLight(float3 c, float3 p, uint id, float typ, float age)
            {
                float fade = TrailFade(age); float3 r = c * fade;
                [branch] if (_Aurora > 0.5 && typ > 1.5) r = AurTrail(r, p, id, typ, age, fade, AurTrGain());
                return r;
            }

            bool Drawn(uint id, float3 eye)
            {
                if (!CHCarrier(id) || !CHLineOn(id)) return false;
                int3 cs = int3(id % CHRowN(), id / CHRowN(), 0);
                float4 P = CHLoadP(_State, cs.xy);
                if (!(P.x < 500.0 && dot(P.xyz, P.xyz) < 1e6)) return false;
                float4 V = CHLoadV(_State, cs.xy);
                if (V.w > 0.0) return true;
                float4 L = _TrailLook.Load(int3(cs.xy, 0));
                return NearKeep(id, P.xyz, eye) > 0.0 && (max(L.r, max(L.g, L.b)) > 0.0 || (_Aurora > 0.5 && P.w > 1.5)) && CHSphereInView(P.xyz, CHLookReach(L.a));
            }

            pcf_t pcf(InputPatch<v2g, 1> ip)
            {
                pcf_t o;
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(ip[0]);
                float3 eyeW = dot(_VRChatScreenCameraPos, _VRChatScreenCameraPos) > 0.0 ? _VRChatScreenCameraPos : _WorldSpaceCameraPos;
                float3 eye = mul(unity_WorldToObject, float4(eyeW, 1.0)).xyz;
                uint id0 = (uint)(ip[0].index + 0.5) * 32u, mask = 0u;
                [loop] for (uint k = 0u; k < 32u; k++) if (Drawn(id0 + k, eye)) mask |= 1u << k;
                o.mask = mask;
                o.tess[0] = (float)((countbits(mask) + 3u) >> 2);
                o.tess[1] = 3.0;
                return o;
            }

            [domain("isoline")]
            [partitioning("integer")]
            [outputtopology("point")]
            [outputcontrolpoints(1)]
            [patchconstantfunc("pcf")]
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
                uint id = (uint)(IN[0].index + 0.5);
                int3 cs = int3(id % CHRowN(), id / CHRowN(), 0);
                float4 P = CHLoadP(_State, cs.xy);
                float4 V = CHLoadV(_State, cs.xy);
                [branch] if (P.x < 500.0 && dot(P.xyz, P.xyz) < 1e6)
                {
                    [branch] if (V.w > 0.0 && _Aurora > 0.5)
                    {
                        bool ion = AurIon(id, P.w); float3 up = AurFieldUp(P.xyz) * (AUR_H * CH_RE);
                        float fl = CHLineRaster(UnityObjectToClipPos(float4(P.xyz, 1.0)), UnityObjectToClipPos(float4(P.xyz + up, 1.0)));
                        [loop] for (uint k = 0u; k <= 8u; k++) Emit(stream, P.xyz + up * (k / 8.0), AurEmit(k / 8.0, id, P.xyz, ion) * (V.w / CH_FLARE_T * 0.5 * fl / CHCarrierShare()));
                    }
                    else if (V.w > 0.0)
                    {
                        float hh = CHHash11(float(id) * 0.77), lift = 0.05 + 0.32 * hh * hh;
                        float3 n = normalize(P.xyz - _EC.xyz);
                        float fl = CHLineRaster(UnityObjectToClipPos(float4(P.xyz, 1.0)), UnityObjectToClipPos(float4(P.xyz + n * (lift * CH_RE), 1.0)));
                        [unroll] for (int k = 0; k <= 4; k++)
                        {
                            float kk = k / 4.0;
                            Emit(stream, P.xyz + n * (kk * lift * CH_RE), lerp(float3(0.12, 1.0, 0.35), float3(0.95, 0.22, 0.6), kk * smoothstep(0.05, 0.3, lift)) * (V.w / CH_FLARE_T) * (0.5 * fl / CHCarrierShare()));
                        }
                    }
                    else
                    {
                        float3 eyeW = dot(_VRChatScreenCameraPos, _VRChatScreenCameraPos) > 0.0 ? _VRChatScreenCameraPos : _WorldSpaceCameraPos;
                        float3 eye = mul(unity_WorldToObject, float4(eyeW, 1.0)).xyz;
                        float4 L = _TrailLook.Load(int3(cs.xy, 0));
                        float lk = NearKeep(id, P.xyz, eye);
                        float reach = CHLookReach(L.a);
                        [branch] if (lk > 0.0 && (max(L.r, max(L.g, L.b)) > 0.0 || (_Aurora > 0.5 && P.w > 1.5)) && CHSphereInView(P.xyz, reach))
                        {
                            float3 base = L.rgb * (_TrGain * _Bright * lk);
                            float3 prev = P.xyz;
                            float4 cPrev = UnityObjectToClipPos(float4(prev, 1.0));
                            bool cut = _FadeCut > 0.0; float ac = cut ? CutAge(id) : 1e9;
                            float3 colHead = VertexLight(base, P.xyz, id, P.w, 0.0) * (cut ? CutKeep(id, 0.0) : 1.0);
                            float k1 = 1.0, kc = 1.0; float3 h2 = prev;
                            [branch] if (CHLookValid(L.a) >= 2u)
                            {
                                float3 h0 = P.xyz, h1 = AgeSample(_H1, cs).xyz; h2 = AgeSample(_H2, cs).xyz;
                                [branch] if (_HistPhase > 0.0) h0 = AgeSample(_H0, cs).xyz;
                                float l = length(h1 - h0) + length(h2 - h1);
                                kc = clamp(l / max(length(h2 - h0), 1e-6), 1.0, 4.0);
                                k1 = clamp((l + length(h0 - P.xyz)) / max(length(h2 - P.xyz), 1e-6), 1.0, 4.0);
                            }
                            bool head = false, pend = false;
                            uint mv = CHLookValid(L.a), sc = ac < 16.0 + _HistPhase ? (uint)floor(ac - _HistPhase) + 1u : 99u;
                            [loop] for (uint s = 1u; s <= 16u; s++)
                            {
                                bool ok = s <= mv;
                                if (!ok && !pend) break;
                                bool end = ok && s >= sc;
                                uint se = ok ? s : s - 1u;
                                float3 Bq = prev;
                                if (s == 2u) Bq = h2;
                                [branch] if (ok && s != 2u && ((s & 1u) == 0u || s == mv || s + 1u == sc || end)) Bq = HistByAge(s, cs).xyz;
                                float3 q = !ok ? prev : end ? lerp(prev, Bq, saturate(ac - _HistPhase - float(s - 1u))) : Bq;
                                if (ok) prev = Bq;
                                if (ok && !end && (s & 1u) != 0u) { pend = true; continue; }
                                float4 cq = UnityObjectToClipPos(float4(q, 1.0));
                                float f = CHLineRaster(cPrev, cq) * ((s & 1u) != 0u ? 1.0 : head ? kc : k1);
                                if (!head) { EmitC(stream, cPrev, colHead * f); head = true; }
                                EmitC(stream, cq, end ? float3(0.0, 0.0, 0.0) : VertexLight(base, q, id, P.w, float(se) + _HistPhase) * (cut ? CutKeep(id, float(se) + _HistPhase) : 1.0) * f);
                                if (end || !ok) break;
                                cPrev = cq; pend = false;
                            }
                        }
                    }
                }
            }

            float4 frag(g2f i) : SV_Target { return float4(i.col, max(i.col.r, max(i.col.g, i.col.b))) * CH_RAW; }
            ENDCG
        }
    }
}
