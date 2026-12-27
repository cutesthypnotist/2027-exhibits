Shader "Redisco/Charged/Helix"
{
    Properties
    {
        _TubeR ("Tube Radius", Float) = 0.0045
        _StateP ("Particle Positions", 2D) = "black" {}
        _StateV ("Particle Velocities", 2D) = "black" {}
        [ToggleUI] _StateSplit ("Split State", Float) = 0
        _State ("Particle State", 2D) = "black" {}
        _K1 ("Key 1", 2D) = "black" {}   _K2 ("Key 2", 2D) = "black" {}   _K3 ("Key 3", 2D) = "black" {}   _K4 ("Key 4", 2D) = "black" {}
        _K5 ("Key 5", 2D) = "black" {}   _K6 ("Key 6", 2D) = "black" {}   _K7 ("Key 7", 2D) = "black" {}   _K8 ("Key 8", 2D) = "black" {}
        _KeyPhase ("Newest Key Age (1/120 s)", Float) = 1
        _KeyLen ("Trail Length (frames)", Float) = 60
        _PickTex ("Trail Type Texture", 2D) = "black" {}
        _ShareTex ("Field Texture", 2D) = "black" {}
        _Count ("Particle Count (x 42,000)", Float) = 23.8095
        [ToggleUI] _CarrierOff ("Use All Particles", Float) = 0
        _TrailShareSet ("Trail Share (0 for automatic)", Float) = 0
        [Enum(RGB, 14, RGBA, 15)] _CMask ("Color Mask", Float) = 14
        _TrGain ("Trail Brightness", Float) = 0.30
        _Bright ("Brightness", Float) = 1
        _NearD ("Unused", Float) = 4
        _HelixNear ("Near Thinning Distance", Float) = 2.5
        _NearLod ("Near Thinning", Float) = 1
        _EarthIn ("Earth Inner Brightness", Float) = 0.3
        _EarthOut ("Earth Outer Brightness", Float) = 1.8
        _Liou ("Spawn Edge Taper", Float) = 1
        [Enum(Off, 0, Coherent Seeding, 5, Coherent Seeding and Sync, 6, Coherent Blobs, 7)] _Flock ("Flocking", Float) = 0
        [ToggleUI] _SignGroup ("One Charge per Group", Float) = 0
        [Enum(Off, 0, Trains, 2, Curtains, 4)] _Chains ("Strand Mode", Float) = 0
        _ChainShare ("Strand Share", Float) = 0
        [Enum(Particle Type, 0, Along Field, 1, Angle Around Axis, 2, Shell, 3, Angle Around Source, 5, Aurora Lines, 6, Trapped or Escaping, 7)] _ColorBy ("Color By", Float) = 7
        _GlowTop ("Aurora Top (km)", Float) = 300
        _Stria ("Ray Striation", Float) = 0
        _StriaN ("Striation Count", Float) = 120
        _StriaM ("Striation Depth", Float) = 0.8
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
            Name "Helices"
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
            float _HelixNear;
            #define CH_NEAR_D _HelixNear
            #include "ChargedNear.cginc"
            #include "ChargedPickTex.cginc"
            Texture2D<float4> _State;
            float _TrGain, _Bright, _KeyLen, _TubeR;
            float3 CamObj() { return mul(unity_WorldToObject, float4(_WorldSpaceCameraPos, 1.0)).xyz; }
            bool Drawn(uint slot, float3 eye)
            {
                uint id = CHKeyId(slot); bool on = false;
                [branch] if (CHKeyCarrier(id) && CHPickOf(id) == 254u)
                {
                    int2 c = int2(id % CHRowN(), id / CHRowN()); float3 p = CHLoadP(_State, c).xyz;
                    on = CHNearKeep(id, p, eye, 2.0) > 0.0 && CHSphereInView(p, length(CHLoadV(_State, c).xyz) * _KeyLen / 120.0 + 0.15);
                }
                return on;
            }
            #include "ChargedPick.cginc"
            struct g2f
            {
                float4 pos : SV_POSITION; float3 wp : TEXCOORD0;
                nointerpolation float3 B : TEXCOORD1; nointerpolation float3 D : TEXCOORD2; nointerpolation float3 bb : TEXCOORD3; nointerpolation float3 u : TEXCOORD4; nointerpolation float3 col : TEXCOORD5;
                nointerpolation float4 m : TEXCOORD6;
                UNITY_VERTEX_OUTPUT_STEREO
            };
            [instance(8)]
            [maxvertexcount(4)]
            void geom(point d2g IN[1], uint j : SV_GSInstanceID, inout TriangleStream<g2f> stream)
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(IN[0]);
                if (IN[0].on < 0.5 || (j > 0u && _KeyPhase + CH_KEY_STEP * (float(j) - 1.0) >= _KeyLen)) return;
                uint slot = (uint)(IN[0].index + 0.5), id = CHKeyId(slot);
                int3 cs = int3(id % CHRowN(), id / CHRowN(), 0), ck = int3(slot % CHRowN(), slot / CHRowN(), 0);
                float4 P = CHLoadP(_State, cs.xy), V = CHLoadV(_State, cs.xy);
                CHKey A, B = CHKeyLoad(j + 1u, ck, P.w);
                [branch] if (j == 0u) A = CHKeyNow(P, V, id, cs); else A = CHKeyLoad(j, ck, P.w);
                bool ok = CHKeyLink(A, B);
                [branch] if (ok && j > 0u)
                {
                    CHKey C = CHKeyNow(P, V, id, cs);
                    [loop] for (uint q = 1u; q <= j; q++) { CHKey N = CHKeyLoad(q, ck, P.w); if (!CHKeyLink(C, N)) { ok = false; break; } C = N; }
                }
                float3 bb = normalize(A.b + B.b), pa = B.r - bb * dot(B.r, bb), pc = A.r - bb * dot(A.r, bb); float est, th = CHKeyTurn(A, B, bb, est), rho = 0.5 * (length(pa) + length(pc));
                [branch] if (ok && rho >= 1e-6)
                {
                    float3 mid = 0.5 * (A.R + B.R), vd = normalize(mid - CamObj()), ch = A.R - B.R, ap = ch - vd * dot(ch, vd); float la = length(ap), rr = (rho + _TubeR) * 1.15 + 0.002;
                    float3 ax = la > 1e-6 ? ap / max(la, 1e-6) : normalize(cross(vd, abs(vd.y) < 0.9 ? float3(0.0, 1.0, 0.0) : float3(1.0, 0.0, 0.0))), side = cross(vd, ax);
                    float3 col = CHColorOf(P.w, id, -V.w, B.R) * CHEarthGlow(P.w, B.R) * (_TrGain * _Bright * CHPageShare() / CHCarrierShare() * CHEdgeWeight(B.R, P.w, -V.w - 0.001, id) * CHNearKeep(id, P.xyz, CHEyeObj(), 2.0));
                    [unroll] for (uint k = 0u; k < 4u; k++)
                    {
                        g2f o;
                        UNITY_INITIALIZE_OUTPUT(g2f, o);
                        UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                        o.wp = mid + ax * (((k & 1u) ? 0.5 : -0.5) * (la + 2.0 * rr)) + side * ((k & 2u) ? rr : -rr);
                        o.pos = UnityObjectToClipPos(float4(o.wp, 1.0));
                        o.B = B.R; o.D = ch; o.bb = bb; o.u = pa / max(length(pa), 1e-9); o.col = col; o.m = float4(rho, th, B.age, A.age);
                        stream.Append(o);
                    }
                }
            }
            float Stroke(float t, float lam, float dist, float gPix, float4 m)
            {
                float pw = t * gPix, hw = max(_TubeR, 0.5 * pw), cov = 1.0 - smoothstep(hw, hw + pw, dist);
                float u = saturate(lerp(m.z, m.w, lam) / max(_KeyLen, 1.0)), x = saturate(dist / hw);
                return cov * sqrt(1.0 - x * x) / (0.785398 * max(2.0 * hw / pw, 1.0)) * (1.0 - u) * (1.0 - u);
            }
            float4 frag(g2f i) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(i);
                float3 cam = CamObj(), v = i.wp - cam, e = normalize(v), o = cam - i.B; float rho = i.m.x, th = i.m.y, k = 0.0;
                float gPix = max(length(fwidth(i.wp)) / max(length(v), 1e-4), 1e-9), lo = saturate((i.m.z - _KeyLen) / max(i.m.z - i.m.w, 1e-3));
                float dPar = dot(i.D, i.bb); float3 dPerp = i.D - i.bb * dPar;
                [branch] if (abs(dPar) > 0.02 * (length(i.D) + rho))
                {
                    float l0 = dot(o, i.bb) / dPar, l1 = dot(e, i.bb) / dPar;
                    float3 q0 = o - i.bb * dot(o, i.bb) - l0 * dPerp, q1 = e - i.bb * dot(e, i.bb) - l1 * dPerp, w = cross(i.bb, i.u);
                    float a2 = dot(q1, q1), b2 = 2.0 * dot(q0, q1), c2 = dot(q0, q0) - rho * rho, disc = b2 * b2 - 4.0 * a2 * c2;
                    if (disc > 0.0 && a2 > 1e-12)
                    {
                        float sq = sqrt(disc), slope = rho * th / dPar, n = sqrt(1.0 + slope * slope);
                        [unroll] for (uint r = 0u; r < 2u; r++)
                        {
                            float t = (-b2 + (r == 0u ? -sq : sq)) / (2.0 * a2), lam = l0 + t * l1;
                            if (t > 0.0 && lam >= lo && lam <= 1.0)
                            {
                                float3 Q = q0 + t * q1; float dl = atan2(dot(Q, w), dot(Q, i.u)) - lam * th;
                                dl -= 6.2831853 * floor(dl / 6.2831853 + 0.5);
                                k += Stroke(t, lam, rho * abs(dl) / n, gPix, i.m);
                            }
                        }
                    }
                }
                else
                {
                    float den = dot(e, i.bb), t = abs(den) > 1e-4 ? -dot(o, i.bb) / den : -1.0;
                    if (t > 0.0)
                    {
                        float3 q = o + t * e; q -= i.bb * dot(q, i.bb);
                        float dl2 = dot(dPerp, dPerp), lam = dl2 > 1e-12 ? clamp(dot(q, dPerp) / max(dl2, 1e-12), lo, 1.0) : 0.5;
                        k = Stroke(t, lam, abs(length(q - lam * dPerp) - rho), gPix, i.m);
                    }
                }
                clip(k - 1e-5);
                float3 c = max(i.col * k, 0.0);
                return float4(c, max(c.r, max(c.g, c.b))) * CH_RAW;
            }
            ENDCG
        }
    }
}
