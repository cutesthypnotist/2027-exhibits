Shader "Redisco/Charged/GridMarch"
{
    Properties
    {
        _GbAx ("Bottle Axis", Vector) = (1, 0, 0, 0)
        _GbMid ("Bottle Center", Vector) = (-1.8, 1.05, 0, 0)
        _GeC ("Earth Grid Center", Vector) = (3.3, 1.15, 0, 0)
        _GeN ("Earth Grid Axis", Vector) = (0.18, 0.9, 0.4, 0)
        _CartB ("Bottle Box", 2D) = "black" {}
        _OccB ("Bottle Occupancy", 2D) = "black" {}
        _CartE ("Earth Box", 2D) = "black" {}
        _OccE ("Earth Occupancy", 2D) = "black" {}
        _GridTex ("Density Grid Texture", 2D) = "black" {}
        _K ("Grid Opacity", Float) = 0.0000246
        _Bright ("Brightness", Float) = 2.35
        [Enum(Emission and Absorption, 0, Matched to Particles, 1)] _Transfer ("Grid Transfer", Float) = 0
        _PtWorld ("Point Size", Float) = 0.018
        _PtGain ("Point Brightness", Float) = 0.32
        [Enum(Alpha, 1, RGB, 14, RGBA, 15)] _CMaskM ("Color Mask", Float) = 14
        [ToggleUI] _BaseMode ("Base Layer", Float) = 0
        [ToggleUI] _GridOn ("Density Grid", Float) = 1
        _GridFloor ("Min Particle Light", Float) = 0.3
        [ToggleUI] _Outer ("Outer Grid", Float) = 0
        _C0 ("Coil 0 Center", Vector) = (-2.8, 1.05, 0, 0)
        _C1 ("Coil 1 Center", Vector) = (-0.8, 1.05, 0, 0)
        _N0 ("Coil 0 Axis", Vector) = (1, 0, 0, 0)
        _N1 ("Coil 1 Axis", Vector) = (1, 0, 0, 0)
        _CartScale ("Box Scale", Float) = 1
    }
    SubShader
    {
        Tags { "Queue" = "Transparent+402" "RenderType" = "Transparent" "IgnoreProjector" = "True" }
        Pass
        {
            Name "March"
            Cull Front ZWrite Off ZTest Always
            Blend One One
            ColorMask [_CMaskM]
            CGPROGRAM
            #pragma vertex vert
            #pragma fragment frag
            #pragma target 5.0
            #include "UnityCG.cginc"
            #include "ChargedCommon.cginc"
            #include "ChargedLook.cginc"
            #include "ChargedGrid.cginc"

            Texture2D<float4> _CartB, _OccB, _CartE, _OccE;
            float _Transfer, _PtWorld, _PtGain;
            float _K, _Bright, _CartScale;
            #define DS 0.09

            struct appdata { float4 vertex : POSITION; UNITY_VERTEX_INPUT_INSTANCE_ID };
            struct v2f { float4 pos : SV_POSITION; float3 vo : TEXCOORD0; UNITY_VERTEX_OUTPUT_STEREO };
            v2f vert(appdata v)
            {
                v2f o;
                UNITY_SETUP_INSTANCE_ID(v);
                UNITY_INITIALIZE_OUTPUT(v2f, o);
                UNITY_INITIALIZE_VERTEX_OUTPUT_STEREO(o);
                o.pos = UnityObjectToClipPos(v.vertex);
                o.vo = v.vertex.xyz;
                return o;
            }

            float TTorus(float3 o, float3 d, float3 c, float3 n, float t0, float t1)
            {
                float t = t0, hitT = 1e9;
                [loop] for (int i = 0; i < 32; i++)
                {
                    float3 q = o + d * t - c; float h = dot(q, n), sd = length(float2(length(q - n * h) - 0.600, h)) - 0.052;
                    if (sd < 1e-3) { hitT = t; break; }
                    t += sd; if (t > t1) break;
                }
                return hitT;
            }
            float TPost(float3 o, float3 d, float3 base, float r, float top)
            {
                float2 oq = o.xz - base.xz, dq = d.xz; float a = dot(dq, dq), b = dot(oq, dq), c = dot(oq, oq) - r * r, disc = b * b - a * c;
                float t = (-b - sqrt(max(disc, 0.0))) / max(a, 1e-10), y = o.y + d.y * t;
                return (a < 1e-10 || disc < 0.0) ? 1e9 : (t > 0.0 && y > 0.0 && y < top ? t : 1e9);
            }
            float TSphere(float3 o, float3 d, float3 c, float r)
            {
                float3 q = o - c; float b = dot(q, d), disc = b * b - dot(q, q) + r * r;
                float t = -b - sqrt(max(disc, 0.0));
                return disc < 0.0 ? 1e9 : (t > 0.0 ? t : 1e9);
            }
            float PropsHit(float3 o, float3 d, float t0, float t1)
            {
                float t = min(TTorus(o, d, _C0.xyz, _N0.xyz, t0, t1), TTorus(o, d, _C1.xyz, _N1.xyz, t0, t1));
                t = min(t, min(TPost(o, d, _C0.xyz, 0.035, _C0.y - 0.600), TPost(o, d, _C1.xyz, 0.035, _C1.y - 0.600)));
                return min(t, min(TSphere(o, d, _GeC.xyz, G_RE), TPost(o, d, _GeC.xyz, 0.03, _GeC.y - G_RE)));
            }

            float4 CartBox(Texture2D<float4> cart, float3 cn, float3 cc)
            {
                float sf = cc.z - 0.5, s0 = clamp(floor(sf), 0.0, cn.z - 1.0), s1 = min(s0 + 1.0, cn.z - 1.0), f = saturate(sf - s0);
                float2 xy = clamp(cc.xy, float2(0.5, 0.5), cn.xy - 0.5), at = cn.xy * float2(8.0, cn.z / 8.0);
                return lerp(cart.SampleLevel(sampler_linear_clamp, (float2(GMod(s0, 8.0), floor(s0 / 8.0)) * cn.xy + xy) / at, 0),
                            cart.SampleLevel(sampler_linear_clamp, (float2(GMod(s1, 8.0), floor(s1 / 8.0)) * cn.xy + xy) / at, 0), f);
            }

            float3 March(float sys, Texture2D<float4> cart, Texture2D<float4> occT, float3 cn, float3 sc, float rad, float3 o, float3 dir, float px1)
            {
                float3 C = float3(0.0, 0.0, 0.0);
                float3 oc = o - sc;
                float b = dot(oc, dir), disc = b * b - dot(oc, oc) + rad * rad;
                bool go = disc > 0.0;
                float sq = sqrt(max(disc, 0.0)), t0 = max(-b - sq, 0.0), t1 = -b + sq;
                [branch] if (go) { t1 = min(t1, PropsHit(o, dir, t0, t1)); go = t1 > t0; }
                [branch] if (go && sys < 0.5)
                {
                    float3 q = o - _GbMid.xyz; float oz = dot(q, _GbAx.xyz), dz = dot(dir, _GbAx.xyz); float3 qp = q - oz * _GbAx.xyz, dp = dir - dz * _GbAx.xyz;
                    float aa = dot(dp, dp), bb = dot(qp, dp), cc = dot(qp, qp) - G_R * G_R;
                    if (aa > 1e-8) { float dd = bb * bb - aa * cc; go = dd > 0.0; dd = sqrt(max(dd, 0.0)); t0 = max(t0, (-bb - dd) / aa); t1 = min(t1, (-bb + dd) / aa); }
                    else go = go && cc <= 0.0;
                    if (abs(dz) > 1e-8) { float ta = (-G_Z - oz) / dz, tb = (G_Z - oz) / dz; t0 = max(t0, min(ta, tb)); t1 = min(t1, max(ta, tb)); }
                    else go = go && abs(oz) <= G_Z;
                    go = go && t1 > t0;
                }
                [branch] if (go)
                {
                    float3 cen, e1, e2, ax, ext; CartFrame(sys, cen, e1, e2, ax, ext);
                    float k0 = ceil((t0 + b) / DS), k1 = floor((t1 + b) / DS);
                    float T = 1.0;
                    float3 lo0 = float3(dot(o - cen, e1), dot(o - cen, e2), dot(o - cen, ax)), ld = float3(dot(dir, e1), dot(dir, e2), dot(dir, ax));
                    float3 c0 = (lo0 / ext * 0.5 + 0.5) * cn, cd = ld / ext * 0.5 * cn;
                    float3 cdi = 1.0 / lerp(float3(1e-6, 1e-6, 1e-6), cd, step(float3(1e-6, 1e-6, 1e-6), abs(cd)));
                    int3 nb = (int3)(cn / 2.0 + 0.5), lastB = int3(-1, -1, -1); float occ = 0.0;
                    float k = k0;
                    [loop] for (int i = 0; i < 220; i++)
                    {
                        if (k > k1 || T < 0.01) break;
                        float kc = k; k += 1.0;
                        float t = -b + kc * DS;
                        float3 cc = c0 + cd * t;
                        int3 bi = clamp((int3)floor(cc / 2.0), int3(0, 0, 0), nb - 1);
                        if (any(bi != lastB)) { lastB = bi; occ = occT.Load(int3(bi.x + nb.x * bi.z, bi.y, 0)).r; }
                        if (occ <= 0.0)
                        {
                            float3 tx = (lerp(float3(bi) * 2.0, float3(bi) * 2.0 + 2.0, step(0.0, cd)) - cc) * cdi;
                            k = kc + max(1.0, ceil(min(tx.x, min(tx.y, tx.z)) / DS + 1e-4));
                            continue;
                        }
                        if (any(cc < 0.0) || any(cc > cn)) continue;
                        float4 E = CartBox(cart, cn, cc);
                        if (E.a * _CartScale < 1e-6) continue;
                        if (_BaseMode > 0.5)
                        {
                            float px = max(t, 1e-3) * px1, zb = 22.0 * px;
                            C.r += (E.r * 0.2634 * _PtGain * max(min(_PtWorld * _PtWorld, zb * zb), px * px) + E.g * px) * (_CartScale * DS);
                            continue;
                        }
                        if (_Transfer > 0.5) { float zc = max(t, 1e-3) * 22.0 * px1; C += E.rgb * (_CartScale * DS * min(_PtWorld * _PtWorld, zc * zc)); continue; }
                        float a = 1.0 - exp(-_K * _CartScale * E.a * DS);
                        C += T * a * E.rgb / E.a; T *= 1.0 - a;
                    }
                }
                return C;
            }

            float OuterBase(float3 o, float3 dir, float px1)
            {
                #define GO_DS 0.3
                float3 id = 1.0 / (abs(dir) < 1e-6 ? 1e-6 : dir), ta = (GO_C - GO_H - o) * id, tb = (GO_C + GO_H - o) * id, lo = min(ta, tb), hi = max(ta, tb);
                float t0 = max(max(lo.x, max(lo.y, lo.z)), 0.0), t1 = min(hi.x, min(hi.y, hi.z)), s = 0.0;
                t1 = min(t1, PropsHit(o, dir, t0, t1));
                float3 c0 = ((o - GO_C) / GO_H * 0.5 + 0.5) * GO_N, cd = dir / GO_H * 0.5 * GO_N;
                [loop] for (float t = t0 + 0.5 * GO_DS; t < t1; t += GO_DS) s += OuterAt(c0 + cd * t) * t;
                return s * (GO_DS * px1 * _Bright * GO_N.x * GO_N.y * GO_N.z / (8.0 * GO_H.x * GO_H.y * GO_H.z));
            }

            float4 frag(v2f i) : SV_Target
            {
                UNITY_SETUP_STEREO_EYE_INDEX_POST_VERTEX(i);
                float3 o = mul(unity_WorldToObject, float4(_WorldSpaceCameraPos, 1.0)).xyz;
                float3 dir = normalize(i.vo - o);
                float oS = length(float3(unity_ObjectToWorld._m00, unity_ObjectToWorld._m10, unity_ObjectToWorld._m20));
                float zd = max(-dot(UNITY_MATRIX_V[2].xyz, normalize(mul((float3x3)unity_ObjectToWorld, dir))), 0.0);
                float px1 = CHPageShare() * zd / (0.5 * _ScreenParams.y * abs(UNITY_MATRIX_P[1][1]));
                float3 C = March(0.0, _CartB, _OccB, float3(48.0, 48.0, 64.0), _GbMid.xyz, 2.785678, o, dir, px1)
                         + March(1.0, _CartE, _OccE, float3(64.0, 64.0, 64.0), _GeC.xyz, 1.89, o, dir, px1);
                C *= _BaseMode > 0.5 ? _Bright : _Transfer > 0.5 ? 0.2634 * _PtGain * _Bright : _Bright;
                [branch] if (_BaseMode > 0.5) C.r += OuterBase(o, dir, px1);
                clip(max(C.r, max(C.g, C.b)) - 1e-5);
                return float4(C, _BaseMode > 0.5 ? C.r : max(C.r, max(C.g, C.b))) * CH_RAW;
            }
            ENDCG
        }
    }
}
